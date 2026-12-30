class_name Occasion extends RefCounted
## Puts up whatever a scene file describes: the tables, the lamps, who is standing where. It does so where Story says, when you are near enough to see it, and takes it away
## afterwards. {"set": {r, yaw, fires, lamps, tables, chairs, stools, crowd, cast, lantern_hills}, "does": {name: what it changes}} besides what Talk reads.
var f: Node3D
var day := {}                # the entry in story.json that is up now
var data := {}
var node: Node3D
var here := Vector2.ZERO     # the middle of it, on the map
var yaw := 0.0
var folk := {}               # role -> Actor
var rest: Array = []
var said := false            # it has begun
var facts := {}              # what the scene has learnt along the way
var special := {}            # name -> Callable, from whoever knows more than a file does
var beat := ""               # where in the scene the talk was begun
var ended: Callable
var _t := 0.0
var _call := {}

func _init(field: Node3D) -> void: f = field
func on() -> bool: return not day.is_empty()

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.4
	var w: World = f.world
	if f.dungeon or Shore.here(w) and not Tale.on(w): return
	if Tale.on(w): for q in Story.tick(w): _tell(q)
	var me: Vector2 = f.flat(f.player.position)
	if on():
		var gone: bool = here.distance_to(me) > (330.0 if not said else 150.0) or Tale.on(w) and Story.at(w, day.id).get("state", "") == "missed" and not f.talk.on()
		if f.live or gone and not f.talk.on(): return clear()
		if not said and folk.values().any(func(a): return typeof(a) == TYPE_OBJECT and not is_instance_valid(a)): return clear() # the ground was swept. It goes up again
		if day.has("till") and said and not f.talk.on() and not Tale.did(w, day.till) and here.distance_to(me) > 13.0: said = false # you have not said yes yet
		if day.has("btw") and said and not f.talk.on(): # it can be begun again, or it has moved on somewhere else
			var moved: bool = Between.rec(w, day.btw).get("moved", false)
			if moved and (here.distance_to(me) > 42.0 or here.distance_to(me) > 15.0 and (here - me).dot(_ahead()) < 0.0): return clear() # they have gone home behind your back
			if not moved and here.distance_to(me) > 13.0: said = false
		if day.has("fate") and not f.talk.on():
			var over: bool = not OldTales.spots(w).any(func(s): return s.scene == day.scene)
			if over and (not said or here.distance_to(me) > 42.0 or here.distance_to(me) > 15.0 and (here - me).dot(_ahead()) < 0.0): return clear()
			if said and not over and here.distance_to(me) > 13.0: said = false
			if over: return
		if said and not day.has("fate") and not day.has("btw") and not f.talk.on() and here.distance_to(me) > 15.0 and (here - me).dot(_ahead()) < 0.0 \
				and not OldTales.near(w, me).is_empty() and not Story.open(w).any(func(q): return q.id == day.id): return clear() # somebody else is waiting for the square
		if day.has("hamlet") and said and not f.talk.on():
			var done: bool = f.world.s.hamlets[day.hamlet].has("folk")
			if done and (here.distance_to(me) > 42.0 or here.distance_to(me) > 15.0 and (here - me).dot(_ahead()) < 0.0): return clear()
			if not done and here.distance_to(me) > 13.0: said = false
		if not said and me.distance_to(here) < data.get("near", 6.5) and _still(): begin()
		return
	if f.live or f.in_danger or f.player.dead or f.talk.on(): return
	for q in Story.open(w) if Tale.on(w) else []:
		var rec := Story.at(w, q.id)
		if q.scene == "" or q.has("hours") and not Story.ready(w, q): continue
		if q.get("at", "") == "ride": rec.pos = Ride.where(w)
		if q.get("at", "") == "you":
			if _still() and not f.player.mounted and _open_ground(me): _bring(q, me)
			if on(): return
			continue
		if rec.pos.distance_to(me) < 240.0: build(q, rec.pos)
		if on(): return
	for q in OldTales.near(w, me): return build(q, q.pos, OldTales.facts(w, Fate.by_id(w, q.fate)))
	for q in Marks.spots(w): if q.pos.distance_to(me) < 200.0: return build(q, q.pos)
	if not Between.on(w): return
	for q in Between.near(w, me): # and whatever the county has going on
		Between.rec(w, q.btw)["moved"] = false
		return build(q, q.pos)

func _bring(q: Dictionary, me: Vector2) -> void: # it comes to you, as soon as you are anywhere that it could stand
	var r: float = Content.file("scenes/" + q.scene).get("set", {}).get("r", 5.0)
	var rec := Story.at(f.world, q.id)
	rec["looked"] = rec.get("looked", 0) + 1 # in rough country it makes do, after a while
	var o := _room(me + _ahead() * (r + 7.0), r, 40, 1.1 + 0.07 * rec.looked)
	if o != Vector2.INF and o.distance_to(me) < 60.0: build(q, o)
func make_way(p: Vector3) -> Vector3: # whoever lives here walks round it
	if day.is_empty() or node == null: return p
	var r: float = data.get("set", {}).get("r", 5.0) + 1.2
	var d: Vector2 = f.flat(p) - here
	return p if d.length() > r else f.at(here + (d.normalized() if d.length() > 0.1 else Vector2(sin(yaw), cos(yaw)).orthogonal()) * (r + 0.6))
func _still() -> bool: return f.live == null and not f.in_danger and not f.player.dead and f.talk.quiet() and f.talk.line.is_empty() and not G.ui.panel.visible and not f.player.mounted
func _open_ground(p: Vector2) -> bool: return not f.in_room(f.player.position) and f.world.s.setts.all(func(t): return t.pos.distance_to(p) > World.radius(t) + 30.0)
func _ahead() -> Vector2: return Vector2(-sin(f.player.yaw), -cos(f.player.yaw))
func _tell(q: Dictionary) -> void:
	if not q.has("call"): return
	var rec := Story.at(f.world, q.id)
	G.say(String(q.call).format(Story.names(f.world, rec.pos)), Color.WHEAT)
	if q.get("at", "") != "you": G.ui.map_dirty = true

# ---------------------------------------------------------------- putting it up
func build(q: Dictionary, at_: Vector2, more := {}) -> void:
	clear()
	day = q
	data = q.script if q.has("script") else Content.file("scenes/" + q.scene)
	facts = more
	var set_: Dictionary = data.get("set", {})
	var r: float = set_.get("r", 5.0)
	here = _room(at_, r, 90, INF, 0.0 if q.get("at", "") == "ride" else 1.6 if q.has("btw") or q.has("fate") or Story.at(f.world, q.id).get("sid", -1) >= 0 else 4.0) if q.get("at", "") != "you" else at_
	yaw = set_.yaw if set_.has("yaw") else atan2(at_.x - here.x, at_.y - here.y) if at_.distance_to(here) > 3.0 else posmod(hash([q.id, f.world.s.seed]), 628) / 100.0
	if (q.has("btw") or q.has("fate")) and not set_.has("yaw"): yaw = _way_in(yaw, data.get("near", 6.5) + 6.0)
	if q.id.begins_with("eight_") or q.id in ["hinge", "cellar"]: yaw = f.gatehouse.facing(q, here, yaw)
	if q.get("at", "") == "you": yaw = atan2(f.flat(f.player.position).x - here.x, f.flat(f.player.position).y - here.y)
	var sea := Vector2.ZERO
	if q.get("at", "") == "harbour": # with your back to the town, and the water in front of you
		sea = f.world.s.setts[Story.at(f.world, q.id).sid].pos.direction_to(at_)
		var p := at_ - sea * 20.0
		for i in 90:
			if f.land.ground(p.x, p.y) < 0.4: break
			p += sea
		here = p - sea * 9.0
		yaw = atan2(-sea.x, -sea.y)
	if q.has("fixed"): # somebody has already decided where
		here = at_
		yaw = q.fixed
	if q.id == "row": special = f.crossing.acts()
	node = Node3D.new()
	f.outdoors.add_child(node)
	var b := MB.new()
	for x in set_.get("tables", []): table(b, _p(x[0], x[1]), yaw + deg_to_rad(x[3] if x.size() > 3 else 0.0), x[2])
	for x in set_.get("chairs", []): chair(b, _p(x[0], x[1]), yaw + deg_to_rad(x[2]), x.size() > 3)
	for x in set_.get("benches", []): _bench(b, _p(x[0], x[1]), yaw + deg_to_rad(x[3] if x.size() > 3 else 0.0), x[2])
	for x in set_.get("stools", []): b.cyl(_p(x[0], x[1]), 0.17, 0.19, 0.42, Dressing.WOOD, 7)
	for x in set_.get("fires", []): fire(b, _p(x[0], x[1]) + Vector3.UP * (1.7 if set_.get("props", []).any(func(q): return q[0] == "basket" and q[1] == x[0]) else 0.0), x[2] if x.size() > 2 else 0.7)
	for i in set_.get("lamps", []).size(): lamp(b, set_.lamps[i], i)
	for x in set_.get("candles", []): _candle(b, _p(x[0], x[1]) + Vector3.UP * x[2])
	for x in set_.get("props", []): _prop(b, x)
	node.add_child(b.node())
	for role in set_.get("cast", {}): folk[role] = _some(set_.cast[role], role)
	for x in set_.get("crowd", []): _crowd(x)
	if sea != Vector2.ZERO: f.crossing.dress(self, sea)
	if q.id == "last_night": f.last.dress(self)
	if q.id.begins_with("eight_"): f.gatehouse.dress(self)
	if data.has("arrive"): G.say(String(data.arrive).format(Story.names(_tale(), here)), Color.WHEAT)
	for id in folk: if People.made(id) and folk[id]: f.cast.away[id] = true

func _tale() -> World: return Soundings.tale(f.world) # the world this is told in, on whichever shore you hear it
func _p(x: float, z: float) -> Vector3: return f.at(here + Vector2(x, z).rotated(-yaw))
func _room(o: Vector2, r: float, tries := 90, steep := INF, middle := 0.0) -> Vector2: # somewhere flat with nothing standing on it, as near as there is. "middle": how wide a thing stands at o itself
	var best := o if steep == INF else Vector2.INF
	var top := INF
	for i in tries:
		var p := o + Vector2.from_angle(i * 2.399) * sqrt(i) * 5.2
		var g: float = f.land.ground(p.x, p.y)
		if g < 0.8 or not f.land.river_at(p, r + 1.0).is_empty(): continue
		var bad := maxf(r * 0.7 + middle - p.distance_to(o), 0.0) * 1.5 if middle > 0.0 else 0.0
		var rough := 0.0
		for k in 13:
			var c: Vector2 = p + Vector2.from_angle(k * 0.7) * r * [1.0, 0.55, 0.25][k % 3]
			var stand: Vector3 = f.at(c)
			if f.solid(stand + Vector3.UP * 0.6): bad += 4.0
			elif f.resolve(stand, 0.5).distance_squared_to(stand) > 0.01: bad += 2.0
			rough = maxf(rough, absf(f.land.ground(c.x, c.y) - g))
			bad += absf(f.land.ground(c.x, c.y) - g) * 1.4
		if rough > steep * maxf(r / 5.0, 1.0): continue
		var score := bad + p.distance_to(o) * 0.05
		if score < top:
			top = score
			best = p
	return best

func _way_in(want: float, far: float) -> float: # turned so that whoever comes can see it. As near to "want" as that can be done
	var best := want
	var top := INF
	for i in 16:
		var y := want + ((i + 1) >> 1) * (1 if i % 2 == 1 else -1) * TAU / 16.0
		var bad := absf(angle_difference(want, y)) * 0.6
		for d in range(1, int(far)):
			for s: float in [-1.5, 0.0, 1.5]:
				var p: Vector3 = f.at(here + Vector2(s, d).rotated(-y))
				if f.solid(p + Vector3.UP * 0.6): bad += 1.0
				elif f.resolve(p, 0.4).distance_squared_to(p) > 0.01: bad += 0.7
		if bad < top:
			top = bad
			best = y
	return best

static func table(b: MB, c: Vector3, y: float, long: float) -> void:
	var t := Basis(Vector3.UP, y)
	b.box(c + Vector3.UP * 0.76, Vector3(long, 0.07, 0.92), Color("#6b4a30"), Vector3(0, y, 0))
	b.box(c + Vector3.UP * 0.80, Vector3(long * 0.96, 0.012, 0.5), Color("#d9cfb8"), Vector3(0, y, 0))
	var n := maxi(int(long / 2.4), 1)
	for i in n + 1: for z in [-0.34, 0.34]: b.box(c + t * Vector3(lerpf(-0.5, 0.5, float(i) / n) * (long - 0.3), 0.37, z), Vector3(0.08, 0.76, 0.08), Color("#5a3d28"), Vector3(0, y, 0))
	for i in int(long / 0.75): # what is on it
		var x := -long * 0.5 + 0.45 + i * 0.75
		if i % 3 == 0: b.cyl(c + t * Vector3(x, 0.81, 0.06 * (i % 2)), 0.15, 0.13, 0.07, Color("#b98d55"), 9)
		else: b.cyl(c + t * Vector3(x, 0.81, 0.24 if i % 2 else -0.24), 0.045, 0.05, 0.11, Color("#8a7a5c"), 7)
static func chair(b: MB, c: Vector3, y: float, empty := false) -> void:
	var t := Basis(Vector3.UP, y)
	var wood := Color("#5a3d28") if not empty else Color("#7a5a38")
	b.box(c + Vector3.UP * 0.46, Vector3(0.48, 0.06, 0.46), wood, Vector3(0, y, 0))
	b.box(c + t * Vector3(0, 0.86, 0.21), Vector3(0.48, 0.74, 0.05), wood, Vector3(0, y, 0))
	for x in [-0.2, 0.2]: for z in [-0.18, 0.18]: b.box(c + t * Vector3(x, 0.22, z), Vector3(0.05, 0.46, 0.05), wood, Vector3(0, y, 0))
	if empty: b.box(c + Vector3.UP * 0.51, Vector3(0.40, 0.06, 0.38), Color("#8a3a32"), Vector3(0, y, 0)) # somebody has put a cushion on it
static func _bench(b: MB, c: Vector3, y: float, long: float) -> void:
	b.box(c + Vector3.UP * 0.45, Vector3(long, 0.06, 0.32), Color("#6b4a30"), Vector3(0, y, 0))
	for i in maxi(int(long / 1.6), 1) + 1: b.box(c + Basis(Vector3.UP, y) * Vector3(lerpf(-0.46, 0.46, float(i) / maxi(int(long / 1.6), 1)) * long, 0.22, 0), Vector3(0.07, 0.44, 0.28), Color("#5a3d28"), Vector3(0, y, 0))
func fire(b: MB, c: Vector3, s: float) -> void:
	for k in 7: b.ball(c + Vector3(cos(k * 0.9), 0.05, sin(k * 0.9)) * 0.52 * maxf(s, 0.6), 0.13, Color("#6d675e"), 0.0, 5)
	for k in 3: b.cyl(c + Vector3(0, 0.05, 0), 0.05, 0.04, 0.62 * s, Dressing.WOOD.darkened(0.35), 5)
	f.ambience.flame(node, c + Vector3.UP * 0.08, s)
	light(c + Vector3.UP * 0.9, 9.0, 1.6)
func _candle(b: MB, p: Vector3) -> void: # tallow, and a small flame that keeps still
	b.cyl(p, 0.025, 0.022, 0.16, Color("#e6dcc0"), 6)
	var g := MeshInstance3D.new()
	_lit()
	g.mesh = _wick
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = p + Vector3.UP * 0.20
	node.add_child(g)
func light(p: Vector3, far: float, k: float, to: Node3D = null) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color(1.0, 0.64, 0.34)
	l.omni_range = far
	l.light_energy = k
	(to if to else node).add_child(l)
func lamp(b: MB, x: Array, i: int) -> void: # [x, z, height]. Nought is one set down on the ground
	var p := _p(x[0], x[1])
	var h: float = x[2] if x.size() > 2 else 0.0
	if h > 0.6: b.cyl(p, 0.035, 0.03, h, Dressing.WOOD.darkened(0.2), 5)
	var to := node
	if x.size() > 3: # it is not lit yet. "light_up" is when it is
		to = Node3D.new()
		to.visible = false
		node.add_child(to)
		to.add_to_group("unlit")
	_lantern(to, p + Vector3.UP * (h + 0.13))
	if i < 4: light(p + Vector3.UP * (h + 0.35), 7.0 if to == node else 14.0, 1.1 if to == node else 2.2, to)
func light_up() -> void: for n in node.get_children(): if n.is_in_group("unlit"): n.visible = true
func _prop(b: MB, x: Array) -> void: # ["barrel", x, z, turn]
	var p := _p(x[1], x[2])
	var y := yaw + deg_to_rad(x[3] if x.size() > 3 else 0.0)
	match x[0]:
		"barrel": Dressing.barrel(b, p)
		"crate": Dressing.crate(b, p, y)
		"sacks": Dressing.sacks(b, p, y)
		"cart": Dressing.cart(b, p, y, 1)
		"hay": Dressing.hay(b, p)
		"carpet": b.box(p + Vector3.UP * 0.05, Vector3(5.0, 0.05, 3.4), Color("#7a2f33"), Vector3(0, y, 0))
		"desk":
			b.box(p + Vector3.UP * 0.5, Vector3(1.3, 1.0, 0.6), Color("#4f3624"), Vector3(0, y, 0))
			b.box(p + Vector3.UP * 1.03, Vector3(0.5, 0.05, 0.4), Color("#efe6cf"), Vector3(0.1, y, 0))
		"bed":
			b.box(p + Vector3.UP * 0.26, Vector3(0.9, 0.3, 2.0), Color("#6b4a30"), Vector3(0, y, 0))
			b.box(p + Vector3.UP * 0.46, Vector3(0.86, 0.16, 1.5), Color("#8d6b5a"), Vector3(0, y, 0))
		"stone":
			b.cyl(p, 0.75, 0.55, 1.1, Color("#7d786e"), 7)
		"tent": b.cyl(p, 1.7, 0.05, 2.3, Color("#b9ab8c"), 7)
		"ship": _ship(b, p, y)
		"goat", "foal": # one of them is standing up, and the other is not
			var t := Basis(Vector3.UP, y)
			var low: float = 0.0 if x[0] == "goat" else -0.10
			if low < 0.0: b.cyl(p + Vector3.DOWN * 0.1, 1.5, 1.1, 0.38, Color("#a99a5a"), 11) # where it has turned round and round
			var hide := Color("#d9d2c0") if x[0] == "goat" else Color("#8a5f3c")
			b.box(p + t * Vector3(0, 0.62 + low, 0), Vector3(0.34, 0.36, 0.86), hide, Vector3(0, y, 0))
			b.box(p + t * Vector3(0, 0.90 + low, 0.50), Vector3(0.18, 0.36, 0.22), hide, Vector3(0.5, y, 0))
			b.box(p + t * Vector3(0, 1.02 + low, 0.70), Vector3(0.16, 0.18, 0.34), hide.lightened(0.05), Vector3(0.25, y, 0))
			for s: float in [-0.11, 0.11]:
				if x[0] == "goat":
					b.cyl(p + t * Vector3(s * 0.6, 1.10, 0.60), 0.03, 0.01, 0.24, Color("#6a5a48"), 5, Vector3(-0.5, y, 0))
					for z: float in [-0.32, 0.32]: b.box(p + t * Vector3(s, 0.22, z), Vector3(0.08, 0.46, 0.08), hide.darkened(0.2), Vector3(0, y, 0))
				else:
					b.box(p + t * Vector3(s * 0.7, 1.16 + low, 0.58), Vector3(0.05, 0.14, 0.04), hide, Vector3(0, y, 0))
					for z: float in [-0.30, 0.34]: b.box(p + t * Vector3(s * 2.6, 0.32, z), Vector3(0.42, 0.07, 0.08), hide.darkened(0.25), Vector3(0, y + s * 3.0, 0))
			b.box(p + t * Vector3(0, 0.76 + low, -0.48), Vector3(0.06, 0.20, 0.08), hide.darkened(0.3), Vector3(-0.4, y, 0))
		"basket": # an iron one, on the stump of a tower
			b.cyl(p, 1.9, 1.7, 1.3, Color("#8b877c"), 9)
			for k in 5: b.box(p + Vector3(sin(k * 1.3) * 1.5, 1.4, cos(k * 1.3) * 1.5), Vector3(0.6, 0.4 + (k % 3) * 0.25, 0.5), Color("#97938a"), Vector3(0, k * 1.3, 0))
			for k in 8: b.cyl(p + Vector3(sin(k * PI / 4) * 0.5, 1.3, cos(k * PI / 4) * 0.5), 0.03, 0.03, 0.9, Color("#5b5e63"), 4, Vector3(cos(k * PI / 4) * 0.25, 0, -sin(k * PI / 4) * 0.25))
			for k in 6: b.box(p + Vector3(0, 1.45 + k * 0.10, 0), Vector3(0.75, 0.10, 0.12), Color("#7a5a38"), Vector3(0, k * 1.1, 0))
		"box": # with eleven seals on it
			var t := Basis(Vector3.UP, y)
			b.box(p + Vector3.UP * 0.20, Vector3(0.78, 0.38, 0.46), Color("#5a2a2c"), Vector3(0, y, 0))
			b.box(p + Vector3.UP * 0.41, Vector3(0.82, 0.05, 0.50), Color("#3c1c1e"), Vector3(0, y, 0))
			for k in 11: b.cyl(p + t * Vector3(-0.35 + 0.07 * k, 0.17 + 0.09 * (k % 3), 0.23), 0.028, 0.028, 0.02, Color("#c9a54a"), 7, Vector3(PI / 2, y, 0))
		"anvil":
			b.cyl(p, 0.30, 0.34, 0.55, Color("#5a4230"), 9)
			b.box(p + Vector3.UP * 0.68, Vector3(0.62, 0.20, 0.24), Color("#4b4e52"), Vector3(0, y, 0))
			b.box(p + Vector3.UP * 0.58, Vector3(0.26, 0.14, 0.18), Color("#43464a"), Vector3(0, y, 0))
		"wreath":
			for k in 9: b.ball(p + Vector3(sin(k * TAU / 9) * 0.34, 0.10, cos(k * TAU / 9) * 0.34), 0.12, [Color("#4e7040"), Color("#5d7f45"), Color("#c9b45a")][k % 3], 0.8, 6)
		"basketwork": # with eggs in it
			b.cyl(p, 0.24, 0.32, 0.30, Color("#a5824a"), 10)
			for k in 7: b.ball(p + Vector3(sin(k * 2.4) * 0.05 * k * 0.6, 0.31, cos(k * 2.4) * 0.05 * k * 0.6), 0.06, Color("#efe6d2") if x[1] < 0.0 else Color("#c99f72"), 1.2, 6)
		"duck":
			b.ball(p + Vector3.UP * 0.20, 0.17, Color("#e8e4d8"), 0.8, 8)
			b.ball(p + Basis(Vector3.UP, y) * Vector3(0, 0.40, 0.14), 0.085, Color("#3d6b4a"), 1.0, 8)
			b.box(p + Basis(Vector3.UP, y) * Vector3(0, 0.39, 0.25), Vector3(0.07, 0.03, 0.11), Color("#d99a3a"), Vector3(0, y, 0))
			b.cyl(p + Vector3(0.05, 0, 0), 0.014, 0.014, 0.12, Color("#d99a3a"), 4)
		"stone": b.ball(p + Vector3.UP * 0.14, 0.42, Color("#8f8c84"), 0.6, 7)
		"perch": # a tree with one good branch
			b.cyl(p + Basis(Vector3.UP, y) * Vector3(0, 0, -0.55), 0.28, 0.20, 4.8, Color("#5f4934"), 8)
			b.cyl(p + Basis(Vector3.UP, y) * Vector3(-0.9, 2.12, 0.0), 0.10, 0.10, 0.24, Color("#5f4934"), 6)
			b.box(p + Vector3.UP * 2.14, Vector3(2.0, 0.18, 0.26), Color("#66503a"), Vector3(0, y, 0))
			for k in 6: b.ball(p + Vector3(sin(k * 1.1) * 1.0, 5.4 + (k % 3) * 0.5, cos(k * 1.1) * 1.0 - 0.4), 1.05, Color("#4f7a3c").lightened((k % 3) * 0.05), 0.85, 7)
		"easel": # and what is on it
			var t := Basis(Vector3.UP, y)
			for s: float in [-0.5, 0.5]: b.cyl(p + t * Vector3(s, 0, 0), 0.03, 0.03, 1.9, Dressing.WOOD, 5)
			b.box(p + t * Vector3(0, 1.25, 0.05), Vector3(1.3, 1.0, 0.05), Color("#26384a"), Vector3(0, y, 0))
			b.box(p + t * Vector3(0, 0.92, 0.08), Vector3(1.24, 0.32, 0.03), Color("#e8edf0"), Vector3(0, y, 0))
			b.box(p + t * Vector3(0, 1.22, 0.10), Vector3(0.44, 0.22, 0.03), Color("#f6f4ec"), Vector3(0, y, 0))
			b.box(p + t * Vector3(0.24, 1.42, 0.10), Vector3(0.12, 0.28, 0.03), Color("#f6f4ec"), Vector3(0, y, -0.3))
			for s: float in [-0.16, -0.08, 0.10, 0.18]: b.box(p + t * Vector3(s, 1.04, 0.10), Vector3(0.035, 0.22, 0.03), Color("#f6f4ec"), Vector3(0, y, 0))
			for s: float in [0.24, 0.36]: b.box(p + t * Vector3(s, 1.62, 0.10), Vector3(0.025, 0.18, 0.03), Color("#c9b48a"), Vector3(0, y, 0.4 if s < 0.3 else -0.5))
		"pole": # across a path
			var t := Basis(Vector3.UP, y)
			for s: float in [-1.5, 1.5]: b.cyl(p + t * Vector3(s, 0, 0), 0.06, 0.05, 1.0, Dressing.WOOD, 6)
			for k in 6: b.box(p + t * Vector3((k - 2.5) * 0.52, 0.92, 0), Vector3(0.52, 0.08, 0.08), Color("#c9463a") if k % 2 else Color("#efe9da"), Vector3(0, y, 0))
		"scarecrow":
			var t := Basis(Vector3.UP, y)
			b.cyl(p, 0.05, 0.05, 1.9, Dressing.WOOD, 5)
			b.box(p + t * Vector3(0, 1.38, 0), Vector3(1.6, 0.07, 0.07), Dressing.WOOD, Vector3(0, y, 0))
			b.box(p + t * Vector3(0, 1.10, 0), Vector3(0.52, 0.80, 0.30), Color("#7a2438"), Vector3(0, y, 0))
			for s: float in [-0.52, 0.52]: b.box(p + t * Vector3(s, 1.38, 0), Vector3(0.56, 0.20, 0.22), Color("#7a2438"), Vector3(0, y, 0))
			for k in 4: b.box(p + t * Vector3(0, 0.86 + k * 0.16, 0.16), Vector3(0.05, 0.05, 0.03), Color("#d6b25a"), Vector3(0, y, 0))
			b.ball(p + Vector3.UP * 1.78, 0.20, Color("#d8c48a"), 1.1, 8)
			b.cyl(p + Vector3.UP * 1.90, 0.34, 0.30, 0.04, Color("#b08d4a"), 9)
			b.cyl(p + Vector3.UP * 1.93, 0.18, 0.12, 0.22, Color("#b08d4a"), 9)
		"rubble": for k in 11: b.box(p + Vector3(sin(k * 2.4) * 0.12 * k, 0.12 + (0.22 if k < 4 else 0.0), cos(k * 2.4) * 0.10 * k), Vector3(0.42, 0.26, 0.32), Color("#8d8a80").darkened((k % 3) * 0.06), Vector3(0, k * 0.9, 0))
		"pail":
			b.cyl(p, 0.17, 0.21, 0.34, Color("#8a8d90"), 10)
			b.cyl(p + Vector3.UP * 0.31, 0.19, 0.19, 0.03, Color("#f4f1e8"), 10)
		"chess": # on a crate, in the middle of a game
			Dressing.crate(b, p, y)
			var t := Basis(Vector3.UP, y)
			var top := p + Vector3.UP * (0.58)
			b.box(top, Vector3(0.58, 0.035, 0.58), Color("#5a3d28"), Vector3(0, y, 0))
			for i in 8: for j in 8: if (i + j) % 2: b.box(top + t * Vector3((i - 3.5) * 0.065, 0.02, (j - 3.5) * 0.065), Vector3(0.065, 0.006, 0.065), Color("#d8c49a"), Vector3(0, y, 0))
			for q in [[4, 0, 1, 1], [3, 0, 0, 1], [5, 1, 0, 1], [6, 1, 0, 1], [1, 2, 0, 1], [2, 3, 0, 1], [3, 7, 1, 0], [2, 6, 0, 0], [5, 6, 0, 0], [6, 6, 0, 0], [4, 5, 0, 0], [1, 4, 0, 0], [6, 4, 0, 0]]:
				var c := top + t * Vector3((q[0] - 3.5) * 0.065, 0.02, (q[1] - 3.5) * 0.065)
				b.cyl(c, 0.022, 0.010, 0.10 if q[2] else 0.06, Color("#efe3c6") if q[3] else Color("#2e2622"), 6)
		"grating": # at the foot of a wall, for the rain
			var t := Basis(Vector3.UP, y)
			for k in 45: # against whatever wall there is
				if not f.solid(p + t * Vector3(0, 1.0, -0.2)): p += t * Vector3(0, 0, -0.2)
			p.y = f.at(f.flat(p)).y
			b.box(p + t * Vector3(0, 0.92, -0.05), Vector3(1.7, 0.24, 0.5), Color("#8a857a"), Vector3(0, y, 0))
			for k in [-0.72, 0.72]: b.box(p + t * Vector3(k, 0.35, -0.05), Vector3(0.26, 1.0, 0.46), Color("#77736a"), Vector3(0, y, 0))
			b.box(p + t * Vector3(0, 0.38, -0.02), Vector3(1.2, 0.86, 0.2), Color("#0f0d0c"), Vector3(0, y, 0))
			for k in 6: b.cyl(p + t * Vector3((k - 2.5) * 0.2, -0.05, 0.10), 0.026, 0.026, 0.9, Color("#4a4640"), 5)
			light(p + t * Vector3(0, 0.4, 0.45), 2.4, 0.6)
		"gate_off": # on two trestles, with one hinge on it that is new
			var t := Basis(Vector3.UP, y)
			for k in [-0.85, 0.85]:
				b.box(p + t * Vector3(k, 0.58, 0), Vector3(0.12, 0.10, 1.7), Color("#7a5a38"), Vector3(0, y, 0))
				for z in [-0.7, 0.7]: b.box(p + t * Vector3(k, 0.29, z), Vector3(0.09, 0.6, 0.09), Color("#7a5a38"), Vector3(0, y, 0))
			for i in 7: b.box(p + t * Vector3(0, 0.69, (i - 3) * 0.29), Vector3(3.1, 0.11, 0.27), Color("#5f4128").lightened((i % 3) * 0.04), Vector3(0, y, 0))
			for k in [-1.0, 1.0]: b.box(p + t * Vector3(k, 0.77, 0), Vector3(0.2, 0.06, 2.0), Color("#4a3322"), Vector3(0, y, 0))
			b.box(p + t * Vector3(-1.05, 0.82, 0.7), Vector3(1.0, 0.05, 0.16), Color("#6d6e72"), Vector3(0, y, 0))
			b.box(p + t * Vector3(-0.85, 0.83, -0.7), Vector3(1.6, 0.07, 0.30), Color("#a7abb0"), Vector3(0, y, 0))
		"truce": # a white cloth on a stick
			b.cyl(p, 0.03, 0.025, 2.1, Dressing.WOOD, 5)
			b.box(p + Basis(Vector3.UP, y) * Vector3(0.36, 1.82, 0), Vector3(0.70, 0.46, 0.025), Color("#e9e4d6"), Vector3(0, y, 0.06))
		"bundle": # a blanket, rolled up and tied, and a bowl with a plate on it
			b.box(p + Vector3.UP * 0.13, Vector3(0.62, 0.24, 0.26), Color("#82868a"), Vector3(0, y, 0))
			for k in [-0.18, 0.18]: b.box(p + Basis(Vector3.UP, y) * Vector3(k, 0.13, 0), Vector3(0.035, 0.26, 0.28), Color("#5a3d28"), Vector3(0, y, 0))
			b.cyl(p + Basis(Vector3.UP, y) * Vector3(0.0, 0.25, 0), 0.08, 0.12, 0.08, Color("#b98d55"), 9)
			b.cyl(p + Basis(Vector3.UP, y) * Vector3(0.0, 0.33, 0), 0.13, 0.13, 0.015, Color("#cdbf9f"), 9)
		_: if not OldSights.prop(b, x, p, y): f.gatehouse.prop(self, b, x, p, y)

static func _ship(b: MB, p: Vector3, y: float) -> void: # eighty feet of her, on trestles, a long way from any water
	var t := Basis(Vector3.UP, y)
	var wood := Color("#7a5c3e")
	var at_ := func(u: float, side: float, k: float) -> Vector3: # u: stern -1 to stem 1. k: keel 0, bilge 1, rail 2
		var wide: float = 2.9 * (1.0 - pow(absf(u), 2.6)) * [0.06, 0.80, 1.0][int(k)]
		var high: float = [0.0, 1.15, 2.7][int(k)] + pow(absf(u), 3.0) * [0.9, 1.1, 1.5][int(k)]
		return p + t * Vector3(u * 11.6, 1.35 + high, wide * side)
	for i in 14:
		var u0 := -1.0 + i / 7.0
		var u1 := u0 + 1.0 / 7.0
		for side: float in [-1.0, 1.0]:
			for k in 2:
				var tone := wood.darkened(0.10 * (i % 2) + (0.18 if k == 0 else 0.0))
				var q := [at_.call(u0, side, k), at_.call(u1, side, k), at_.call(u1, side, k + 1), at_.call(u0, side, k + 1)]
				var in_ := p + t * Vector3(u0 * 11.0, 3.0, 0)
				for v in [[0, 1, 2], [0, 2, 3]]:
					b.tri(q[v[0]], q[v[1]], q[v[2]], in_, tone)
					if k == 1: b.tri(q[v[0]], q[v[1]], q[v[2]], in_ + t * Vector3(0, 0, 40.0 * side), tone.lightened(0.08)) # the inside of the rail
		var d0: Vector3 = at_.call(u0, -1.0, 2) - Vector3.UP * 0.7
		var d1: Vector3 = at_.call(u1, -1.0, 2) - Vector3.UP * 0.7
		var e0: Vector3 = at_.call(u0, 1.0, 2) - Vector3.UP * 0.7
		var e1: Vector3 = at_.call(u1, 1.0, 2) - Vector3.UP * 0.7
		b.tri(d0, d1, e1, p, Color("#a08458"))
		b.tri(d0, e1, e0, p, Color("#a08458"))
	for u: float in [-6.5, -2.2, 2.2, 6.5]: # trestles
		b.box(p + t * Vector3(u, 1.24, 0), Vector3(0.3, 0.24, 4.2), Color("#5d4a35"), Vector3(0, y, 0))
		for z: float in [-1.7, 1.7]: b.box(p + t * Vector3(u, 0.6, z), Vector3(0.22, 1.3, 0.22), Color("#5d4a35"), Vector3(0, y, 0))
	b.cyl(p + t * Vector3(0.8, 2.9, 0), 0.24, 0.14, 11.5, Color("#8a7048"), 8)
	b.box(p + t * Vector3(0.8, 11.6, 0), Vector3(0.18, 0.18, 7.6), Color("#8a7048"), Vector3(0, y, 0))
	b.box(p + t * Vector3(0.8, 11.3, 0), Vector3(0.5, 0.46, 7.0), Color("#d9cfb4"), Vector3(0, y, 0)) # furled. There is no hurry
	for side: float in [-1.0, 1.0]: # an eye. It was the first thing they made
		b.ball(p + t * Vector3(8.6, 3.75, 1.42 * side), 0.36, Color("#efe8d6"), 0.7)
		b.ball(p + t * Vector3(8.7, 3.75, 1.66 * side), 0.17, Color("#26303a"))
func _coat(what: String, r: RandomNumberGenerator) -> Dictionary: # {coat, trim}
	var w: World = f.world
	var nat: int = w.s.player_nation
	match what:
		"ours": return {"coat": w.nation(nat).color.darkened(0.25).to_html(), "trim": "#54483a"} if nat >= 0 else {"coat": "#6d6152", "trim": "#54483a"}
		"foe":
			var some: Array = w.s.nations.filter(func(n): return n.id != nat and w.at_war(n.id, nat))
			return {"coat": (some[0].color if not some.is_empty() else Color("#6a3a3a")).darkened(0.25).to_html(), "trim": "#4a4038"}
		"eight": # whoever is outside the wall
			var q := EightDays.rec(w)
			return {"coat": (w.nation(q.atk).color if q.has("atk") else Color("#6f7378")).lerp(Color("#6f7378"), 0.45).darkened(0.12 + r.randf() * 0.12).to_html(), "trim": "#30343a", "hat": ["kettle", "cap", ""][r.randi() % 3]}
		"host": return {"coat": ["#6d737a", "#727066", "#64707a", "#777a7d"][r.randi() % 4], "trim": "#4a3f36", "hat": "old"}
		"white": return {"coat": ["#e6e1d3", "#ded8c8", "#eae6da"][r.randi() % 3], "trim": "#b9ae94"}
		"riders": return {"coat": ["#7a4a2c", "#8a5a34", "#5a3f30", "#94683a"][r.randi() % 4], "trim": "#d3b26a", "hat": ["", "fur", ""][r.randi() % 3]}
		"forest": return {"coat": ["#4c5a3a", "#5a6646", "#3f4c38"][r.randi() % 3], "trim": "#8a7a50"}
		"court": return {"coat": ["#2f3440", "#3a3340", "#33302c"][r.randi() % 3], "trim": "#c9bfa4"}
		"children": return {"coat": ["#7a5a44", "#5a6a72", "#8a7046", "#6a4a4a"][r.randi() % 4], "trim": "#d8cdb4"}
	return {"coat": Color("#6f6455").lerp(Color(["#5b6a72", "#7a5344", "#5d6a48"][r.randi() % 3]), r.randf()).to_html(), "trim": "#54483a"}
func _some(x: Dictionary, role := "") -> Actor:
	if not _wanted(x): return null
	var p: Vector3 = _p(x.at[0], x.at[1])
	var a: Actor = f.spawn("militia", -1, p)
	var id: String = x.get("person", role)
	var look: Dictionary = {}
	if People.made(id): look = People.file(id).look.duplicate()
	look.merge(x.get("look", {}), true)
	if x.has("looks"): look.merge(x.looks.get(facts.get("waits", ""), {}), true)
	if look.has("dress"): look.merge(_coat(look.dress, RandomNumberGenerator.new()), true)
	if look.is_empty(): look = {"age": 40, "cut": "short", "coat": "#6d6152", "trim": "#54483a"}
	Cast.dress(a, look)
	if look.has("size"): a.model.scale *= look.size

	if x.get("mounted", false): a.saddle(Models.person("horse", Color(["#6b4a30", "#8a6a48", "#4a3a30", "#a08a6a"][posmod(int(p.x * 7.0), 4)]), Color("#c9a25a"), "", posmod(int(p.z), 2)))
	a.calm = true
	a.slot = 1
	a.title = String(x.get("title", People.file(id).name if People.made(id) else "")).format(Story.names(_tale(), here))
	a.post = p
	a.hands = x.get("hands", "")
	var to: Vector3 = _p(x.face[0], x.face[1]) if x.has("face") else _p(0, 0)
	a.rotation.y = atan2(p.x - to.x, p.z - to.z)
	a.set_meta("cast", "harrow" if look.get("dress", "") == "host" else id)
	if x.get("later", false): a.model.visible = false
	a.lift = x.get("up", 0.0) # they are standing on something
	return a
func _wanted(x: Dictionary) -> bool: # "if": something that has been done, "not": or has not
	if x.has("here") and not People.here(_tale(), x.here): return false
	if x.has("fact") and float(facts.get(x.fact[0], 0)) < float(x.fact[1]): return false
	return not x.has("if") or Story.known(_tale(), x["if"]) != x.get("not", false)
func _show(role: String) -> void:
	if folk.get(role) and is_instance_valid(folk[role]): folk[role].model.visible = true
func _crowd(x: Dictionary) -> void:
	if not _wanted(x): return
	_gather(x)
func _gather(x: Dictionary) -> void: # {n, ring: [radius, from, to] or row: [x, z, dx, dz], hands, dress, face, size}
	var r := RandomNumberGenerator.new()
	r.seed = hash([day.id, x.get("n", 1), x.get("dress", ""), x.get("ring", x.get("row", []))])
	for i in int(x.n):
		var at_ := Vector2.ZERO
		var k: float = float(i) / maxf(x.n - 1.0, 1.0)
		if x.has("ring"): at_ = Vector2.from_angle(deg_to_rad(lerpf(x.ring[1], x.ring[2], k)) + r.randf_range(-0.05, 0.05)) * (x.ring[0] + r.randf_range(-0.25, 0.45))
		else: at_ = Vector2(x.row[0] + x.row[2] * i, x.row[1] + x.row[3] * i) + Vector2(r.randf_range(-0.12, 0.12), r.randf_range(-0.12, 0.12)) * x.get("loose", 1.0)
		var woman := r.randf() < 0.5
		var look := {"as": "f" if woman else "m", "age": r.randi_range(x.get("age", [18, 70])[0], x.get("age", [18, 70])[1]), "skin": r.randi() % 4, "hair": r.randi() % 4, "cut": (["long", "braid", "scarf", "short"] if woman else ["short", "beard", "bald", "short", "cap"])[r.randi() % 4]}
		look.merge(_coat(x.get("dress", "any"), r), true)
		if x.has("size"): look["size"] = x.size + r.randf_range(-0.05, 0.05)
		var hands: Array = x.get("hands", [""])
		var a := _some({"at": [at_.x, at_.y], "face": x.get("face", [at_.x + x.row[3], at_.y - x.row[2]] if x.has("row") and x.get("side", 1) > 0 else [0, 0]), "look": look, "hands": hands[r.randi() % hands.size()], "mounted": x.get("mounted", false)})
		if x.get("walks", false):
			a.stride = 1.3
			a.post = a.position + Vector3(sin(yaw + PI * 0.5), 0, cos(yaw + PI * 0.5)) * 90.0
		if x.get("lantern", false) and i % 2 == 0: _carry(a)
		if x.get("fights", false): a.set_meta("fights", true)
		rest.append(a)
func _carry(a: Actor) -> void: _lantern(a.model, Vector3(-0.36, 0.72, -0.16)) # in the hand that is free
static var _glass: StandardMaterial3D
static var _pane: BoxMesh
static var _wick: SphereMesh
static func _lit() -> void:
	if _glass != null: return
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color("#ffd79a")
	_glass.emission_enabled = true
	_glass.emission = Color("#ffb45a")
	_glass.emission_energy_multiplier = 1.7
	_pane = BoxMesh.new()
	_pane.size = Vector3(0.12, 0.16, 0.12)
	_pane.material = _glass
	_wick = SphereMesh.new()
	_wick.radius = 0.022
	_wick.height = 0.085
	_wick.radial_segments = 6
	_wick.rings = 4
	_wick.material = _glass
static func _lantern(to: Node3D, p: Vector3) -> void:
	_lit()
	var b := MB.new()
	b.box(Vector3(0, 0.10, 0), Vector3(0.17, 0.03, 0.17), Color("#3d3a36")).box(Vector3(0, -0.09, 0), Vector3(0.16, 0.03, 0.16), Color("#3d3a36"))
	for x in [-1, 1]: for z in [-1, 1]: b.box(Vector3(x * 0.066, 0, z * 0.066), Vector3(0.018, 0.18, 0.018), Color("#3d3a36"))
	var m := b.node()
	var g := MeshInstance3D.new()
	g.mesh = _pane
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(g)
	m.position = p
	to.add_child(m)

func clear() -> void:
	for id in folk: if People.made(id): f.cast.away.erase(id)
	for a in folk.values() + rest: if a != null and is_instance_valid(a) and not a.dead: f.remove(a)
	folk = {}
	rest = []
	if is_instance_valid(node): node.queue_free()
	if day.get("id", "").begins_with("eight_"): f.gatehouse.clear()
	node = null
	day = {}
	data = {}
	said = false
	ended = Callable()
	special = {}

# ---------------------------------------------------------------- and what is said there
func begin(from := "") -> void: # from a beat in the middle of it, with everybody still where they were
	said = true
	var scene := data
	if from != "":
		scene = data.duplicate()
		scene["start"] = from
	beat = scene.get("start", "")
	var w := _tale()
	var pos := here
	var all_facts := Story.facts(w)
	all_facts.merge({"honour": G.hero.h.get("honour", 0.0), "level": G.hero.h.level, "unsworn": Unsworn.now(G.hero.h), "home": not w.nearest_sett(here).is_empty() and w.nearest_sett(here).owner == w.s.player_nation}, true)
	for k in Eight.lines(): all_facts["heard_" + k.k] = Eight.heard(G.hero.h, k.k)
	all_facts.merge(facts, true)
	var called := Story.names(w, here)
	if day.has("btw"): called.merge(Between.names(w, day.btw), true)
	if day.has("fate"):
		var q := Fate.by_id(f.world, day.fate)
		called.merge(OldTales.names(f.world, q), true)
		all_facts.merge(OldTales.facts(f.world, q), true)
	if day.has("names"): called.merge(day.names, true)
	if day.has("facts"): all_facts.merge(day.facts, true)
	if day.id == "last_night":
		all_facts.merge(f.last.facts(), true)
		called.merge(f.last.names(), true)
	if data.get("names_dead", false):
		var some := Story.dead(w, here)
		all_facts["any_dead"] = some.size() == 5
		for i in some.size(): called["dead%d" % (i + 1)] = some[i]
	var acts := special.duplicate()
	for k in data.get("does", {}): acts[k] = does.bind(data.does[k], pos)
	for role in folk: acts["show_" + role] = _show.bind(role)
	acts.merge({"part": _part, "light_up": light_up, "ride_on": _ride_on, "walk_down": func(): f.last.fetch(), "battle": _battle, "night_goes": _night_goes, "carry_on": func(): said = true, "boots": func(): f.sentry._boots(f.at(pos), 2), "eight": func(): _toll(8), "sit": func(): f.player.hands = "sit", "stand": func(): f.player.hands = ""}, false)
	if day.has("fate"): acts.merge(f.sights.acts(self), true)
	var who := folk.duplicate()
	if day.id.begins_with("eight_"):
		if day.id in ["eight_door", "eight_passage"]: EightDays.rec(w)["busy"] = true
		var more: Dictionary = f.gatehouse.acts()
		for k in more:
			var had: Callable = acts.get(k, Callable())
			acts[k] = func():
				if had.is_valid(): had.call()
				more[k].call()
	f.talk.begin(day.scene, scene, who, f.at(here), acts, _over.bind(day.duplicate()), {"names": called, "facts": all_facts})
	if folk.is_empty(): f.talk.point = f.at(here) + Vector3.UP
func does(x: Dictionary, pos: Vector2) -> void:
	if day.has("btw"): _between(x)
	if x.has("fate"):
		Destinies.did(Fate.by_id(f.world, day.fate), x.fate, String(x.get("title", "")).format(OldTales.names(f.world, Fate.by_id(f.world, day.fate))))
		if x.has("deed"): G.did_tell(x.deed)
		if f.talk.on(): f.talk._more.merge(OldTales.facts(f.world, Fate.by_id(f.world, day.fate)), true)
		return
	if x.has("give"): Marks.give(f.world, f.world.s.hamlets[day.hamlet], x.give)
	var got := Story.apply(_tale(), x, pos, G.hero.h)
	if got.has("gold"):
		G.hero.h.gold = maxi(G.hero.h.gold + int(got.gold), 0)
		if absf(got.gold) >= 20: G.say("%+d gold" % int(got.gold), Color.GOLD)
	if got.has("inf"): G.say("%+d influence" % roundi(G.gain_influence(got.inf)), Color.GOLD if got.inf > 0 else Color.WHEAT)
	if got.has("say"): G.say(String(got.say).format(Story.names(f.world, pos)), Color.WHEAT)
	if got.has("deed"): G.did_tell(got.deed)
	if got.has("battle"): fight(got.battle.who, Actor.MONSTER)
	if got.has("hours"): Curtain.over(G.ui, String(got.get("title", "")).format(Story.names(f.world, pos)), func(): G.pass_time(got.hours))
	if got.has("until"): Curtain.over(G.ui, String(got.get("title", "")).format(Story.names(f.world, pos)), func(): G.pass_time(fposmod(got.until - fmod(f.world.s.hour, 24.0), 24.0)))
	if f.talk.on(): f.talk._more.merge(Story.facts(_tale()), true) # it is so now, for the rest of this conversation
func _between(x: Dictionary) -> void:
	var w: World = f.world
	if x.has("note"): Between.note(w, day.btw, x.note)
	if x.has("next"): Between.on_to(w, day.btw, x.next)
	if not x.has("end"): return
	var got := Between.finish(w, day.btw, x.end)
	if got.gold != 0:
		G.hero.h.gold = maxi(G.hero.h.gold + int(got.gold), 0)
		G.say("%+d gold" % int(got.gold), Color.GOLD)
	for k in ["honour", "dread"]: if got[k] != 0.0: G.hero.h[k] = G.hero.h.get(k, 0.0) + got[k]
	for s in got.say: G.say(s, Color.WHEAT)
	G.did_tell("between_" + day.btw)
	G.ui.map_dirty = true
	G.save_soon()
func _part(role := "") -> void: # everybody goes home
	for a in rest: if is_instance_valid(a): a.post = a.position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 60.0
func _ride_on() -> void: # four days in the middle of eleven thousand horses. You can get off anywhere
	var w: World = f.world
	Curtain.over(G.ui, "The Ride", func() -> void:
		if f.talk.on(): f.talk.stop("")
		G.pass_time(minf(30.0, maxf(4.0, (Almanac.FEASTS[Ride.on(w)][0] + 4.0 - fmod(Story.now(w), 96.0)) * 24.0 - 3.0) if Ride.on(w) != "" else 4.0))
		var to := w.nearest_sett(Ride.where(w) if Ride.on(w) != "" else here, func(t): return not w.at_war(t.owner, w.s.player_nation) and t.battle < 0 and not t.has("siege"))
		if not to.is_empty(): f.place_player(G._beyond(to))
		G.say("You get off near %s. You have been called four different names, and answered to all of them." % to.get("name", "somewhere"), Color.WHEAT))
func _night_goes() -> void: Curtain.over(G.ui, "", func(): G.pass_time(fposmod(5.6 - fmod(f.world.s.hour, 24.0), 24.0)))
func fight(who: Array, side: int, from := 7.0) -> Array: # they come from the far side of it
	if f.talk.on(): f.talk.stop("")
	var out := []
	for i in who.size():
		var p := _p((i - (who.size() - 1) * 0.5) * 2.2, -from)
		var u: Actor = f.spawn(who[i], side, p, f.foe_power())
		u.aggro = 40.0
		out.append(u)
	return out
func _battle() -> void: # you would not be told
	var who: Array = rest.filter(func(a): return is_instance_valid(a)).slice(0, 9)
	var at_: Array = who.map(func(a): return a.position)
	for a in who:
		rest.erase(a)
		f.remove(a)
	if f.talk.on(): f.talk.stop("")
	var foes: Array = DB.POIS.barrow.foes
	for i in at_.size():
		var u: Actor = f.spawn(foes[i % foes.size()], Actor.MONSTER, at_[i], f.foe_power())
		u.aggro = 40.0
	if folk.get("orsane") and is_instance_valid(folk.orsane): f.talk.fade("orsane")
func _toll(n: int) -> void: for i in n: f.get_tree().create_timer(0.3 + i * 1.5).timeout.connect(func(): if is_instance_valid(f): f.soundscape.call_out("bell", f.player.position + Vector3(0, 10, -60), 0.7, 700.0))
func _over(how: String, q: Dictionary) -> void:
	f.player.hands = ""
	if q.id == "last_night": return f.last.over()
	if q.id in ["eight_door", "eight_passage"]: EightDays.rec(f.world)["busy"] = false
	if how == "cut" and not q.get("once", false): # something interrupted it. It can be begun again
		said = false
		return
	if q.has("till") and not Tale.did(f.world, q.till): return # it will keep
	if q.has("btw"): return Between.passed(f.world, q.btw)
	if q.has("fate"): return G.save_soon()
	if Story.at(f.world, q.id).has("state"): Story.finish(f.world, q.id)
	if ended.is_valid(): ended.call(how)
	G.save_soon()
