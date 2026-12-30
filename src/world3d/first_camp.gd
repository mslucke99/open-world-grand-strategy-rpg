class_name FirstCamp extends RefCounted
## The first night of the war, on a hillside outside the town the fair was at. Somebody goes round with a list, and you say whose side you are on, or that you are on
## nobody's. Then an old sergeant asks who takes first watch. world.s.fair.camp = where it is, while world.s.fair.stage is "night". The words are in scenes/first_camp.
const FIRES := [Vector2(0, 0), Vector2(19, -13), Vector2(-20, -9), Vector2(30, 14), Vector2(-9, 25), Vector2(-33, 13), Vector2(13, 36), Vector2(47, -4), Vector2(-45, -13)]
var f: Node3D
var node: Node3D
var folk := {}
var rest: Array = []
var asked := false
var over := false
var _t := 0.0
var _line := 0.0

func _init(field: Node3D) -> void: f = field

## Somewhere dry and level behind the town, or a good way down the road when the town has gone.
static func find(w: World) -> Vector2:
	var q := Fair.rec(w)
	var t: Dictionary = w.s.setts[q.sid]
	var foe := w.nearest_sett(t.pos, func(x): return x.owner == q.foe and x.id != t.id)
	var away: Vector2 = (t.pos - foe.pos).normalized() if not foe.is_empty() else Vector2.DOWN
	var far: float = World.radius(t) + (95.0 if q.won else 320.0)
	var best: Vector2 = t.pos + away * far
	var top := INF
	for i in 40:
		var p: Vector2 = t.pos + away.rotated((i % 9 - 4) * 0.22) * (far + (i / 9) * 26.0)
		var bad := 0.0
		for o in FIRES:
			var g: Vector2 = p + o
			if w.land.has_road(g.x, g.y): bad += 1.5
			if w.land.ground(g.x, g.y) < 1.0 or not w.land.river_at(g, 4.0).is_empty(): bad += 5.0
			bad += absf(w.land.ground(g.x, g.y) - w.land.ground(p.x, p.y)) * 0.4
		if bad < top:
			top = bad
			best = p
	return best

func tick(dt: float) -> void:
	_line -= dt
	if _line <= 0.0:
		_line = 1.5
		if Unsworn.now(G.hero.h) and f.live == null and f.dungeon == null and not f.player.dead: G.cross_border()
	var q := Fair.rec(f.world)
	if q.get("stage", "") != "night" or not q.has("camp"):
		if node: clear()
		return
	_t -= dt
	if folk.has("clerk") and is_instance_valid(folk.clerk) and folk.clerk.moving > 0.3: folk.clerk.gaze = Vector3.INF
	if _t > 0.0: return
	_t = 0.4
	if f.dungeon or f.live: return
	if node == null or not is_instance_valid(node) or not is_instance_valid(folk.get("old")): _build(q)
	if asked or not f.talk.quiet() or f.player.dead: return
	if f.flat(f.player.position).distance_to(q.camp) < 6.5: begin()

func clear() -> void:
	for a in folk.values() + rest: if is_instance_valid(a) and not a.dead: f.remove(a)
	folk = {}
	rest = []
	if is_instance_valid(node): node.queue_free()
	node = null
	asked = false
	over = false

func _some(pos: Vector2, look: Dictionary, title: String, hands: String, face: Vector2, side := -1) -> Actor:
	var a: Actor = f.spawn("militia", side, f.at(pos))
	Cast.dress(a, look)
	a.calm = true
	a.slot = 1
	a.title = title
	a.post = a.position
	a.hands = hands
	a.rotation.y = atan2(pos.x - face.x, pos.y - face.y)
	return a

func _build(q: Dictionary) -> void:
	clear()
	node = Node3D.new()
	f.outdoors.add_child(node)
	var w: World = f.world
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "first camp"])
	var b := MB.new()
	for i in FIRES.size():
		var c: Vector2 = q.camp + FIRES[i]
		var mid: Vector3 = f.at(c)
		for k in 7: b.ball(mid + Vector3(cos(k * 0.9), 0.05, sin(k * 0.9)) * 0.52, 0.13, Color("#6d675e"), 0.0, 5)
		for k in 3: b.cyl(mid + Vector3(0, 0.05, 0), 0.05, 0.04, 0.62, Dressing.WOOD.darkened(0.35), 5)
		f.ambience.flame(node, mid + Vector3.UP * 0.08, 0.7)
		if i < 5:
			var l := OmniLight3D.new()
			l.position = mid + Vector3.UP * 0.9
			l.light_color = Color(1.0, 0.62, 0.32)
			l.omni_range = 9.0
			l.light_energy = 1.7 if i == 0 else 1.3
			node.add_child(l)
		if i == 0: continue
		var ours: bool = i % 3 != 2 # people who have only one coat each
		for k in 2 + (i + 1) % 3:
			var p: Vector2 = c + Vector2.from_angle(k * TAU / 4.3 + i) * 1.8
			var col: Color = w.nation(q.host).color.darkened(0.2).lerp(Color("#6d6152"), r.randf_range(0.1, 0.6)) if ours else Color("#6f6455").lerp(Color("#5b6a72"), r.randf())
			rest.append(_some(p, {"age": r.randi_range(18, 60), "skin": r.randi() % 4, "hair": r.randi() % 4, "cut": ["short", "beard", "long", "scarf", "braid", "bald"][r.randi() % 6], "coat": col.to_html(), "trim": "#54483a"}, "", ["sit", "sit", "sleep", "sit", "mend"][(k + i) % 5], c))
	var c: Vector2 = q.camp
	for k in 3: # one pan has been saved
		b.cyl(f.at(c + Vector2(0.95 + k * 0.05, 0.62)) + Vector3.UP * (0.05 + k * 0.07), 0.17 - k * 0.02, 0.19 - k * 0.02, 0.06, Color("#4a4642"), 10)
	b.box(f.at(c + Vector2(-2.5, 0.9)) + Vector3.UP * 0.16, Vector3(1.7, 0.26, 0.28), Dressing.WOOD.darkened(0.15), Vector3(0, 0.5, 0))
	node.add_child(b.node())
	var foe: bool = Fair.offers(w)[1] == q.foe
	var them: Color = w.nation(Fair.offers(w)[1]).color.darkened(0.3)
	folk["old"] = _some(c + Vector2(-1.75, 0.35), {"age": 61, "skin": 0, "cut": "beard", "grey": 0.85, "coat": w.nation(q.host).color.darkened(0.32).to_html(), "trim": "#7a6a48", "hat": "cap"}, "The sergeant", "sit", c)
	folk["cook"] = _some(c + Vector2(0.75, -1.65), {"age": 44, "skin": 1, "hair": 2, "cut": "bald", "wide": 1.18, "coat": "#8a7a62", "trim": "#d9cfb8"}, "The cook", "sit", c)
	folk["rider"] = _some(c + Vector2(1.8, 0.25), {"age": 35, "as": "f", "skin": 2, "hair": 2, "cut": "long", "coat": them.to_html(), "trim": "#c9b68a"}, "Somebody in a good coat" if not foe else "Somebody in the wrong coat", "sit", c)
	folk["young"] = _some(c + Vector2(-0.95, -1.6), {"age": 19, "skin": 0, "hair": 3, "cut": "short", "coat": "#6d6152", "trim": "#4f4537"}, "", "sit", c)
	var look: Dictionary = People.file("linnet").look if People.here(w, "linnet") else {"as": "f", "skin": 1, "hair": 1, "cut": "braid", "coat": "#3d4152", "trim": "#d8d0bc", "age": 24}
	folk["clerk"] = _some(c + FIRES[1] * 0.55, look, "Linnet Sorrel" if People.here(w, "linnet") else "The under-clerk", "write", c + FIRES[1])
	folk.clerk.stride = 1.9

func begin() -> void:
	asked = true
	var w: World = f.world
	var q := Fair.rec(w)
	var c: Vector2 = q.camp
	f.player.set_mounted(false)
	f.player.position = f.at(c + Vector2(0.15, 1.95))
	f.player.yaw = 0.0
	f.player.rotation.y = 0.0
	f.player.vel = Vector3.ZERO
	f.player.hands = "sit"
	var two := Fair.offers(w)
	var some: Array = q.dead.map(func(id): return Folk.person(w, id)).filter(func(p): return not p.is_empty())
	var living: Array = Folk.town(w, q.sid).people.filter(func(p): return p.state == "here" and p.age > 17)
	var pick := func(i: int, other: String) -> String: return living[(i * 7) % living.size()].name if living.size() > 3 else other
	var names := {"a": w.nation(two[0]).name, "b": w.nation(two[1]).name, "fair": w.s.setts[q.sid].name, "clerk": "Linnet" if People.here(w, "linnet") else "The under-clerk", "old": pick.call(1, "Ned Marlow"), "young": pick.call(2, "Kit").get_slice(" ", 0),
		"rider": "The {b} rider".format({"b": w.nation(two[1]).adj}), "lost": some[0].name if not some.is_empty() else "Wat Hollis"}
	var facts := {"held": q.won and not q.has("signed"), "signed": q.has("signed"), "foe_rider": two[1] == q.foe, "did_wagon": "wagon" in q.acts, "did_child": "child" in q.acts, "did_gate": "gate" in q.acts, "met_ford": w.s.has("ford"), "noon_" + q.get("noon", "x"): true}
	var who := {"old": folk.old, "cook": folk.cook, "rider": folk.rider, "young": folk.young, "clerk": folk.clerk}
	var acts := {"comes": _comes, "goes": _goes, "lie": _lie, "sleep": _sleep, "a": _sign.bind(two[0]), "b": _sign.bind(two[1]), "nobody": _sign.bind(-1),
		"tell": _tell}
	f.talk.begin("first_camp", Content.file("scenes/first_camp"), who, f.at(c), acts, func(how: String) -> void:
		f.player.hands = ""
		if how != "" and not over: _sleep(), {"names": names, "facts": facts})
	f.talk.point = f.at(c)

func _tell() -> void:
	G.hero.h["watches"] = G.hero.h.get("watches", 0) + 1
	G.hero.h["watched"] = f.world.s.hour
	f.world.s.get_or_add("nights", []).append({"h": f.world.s.hour, "pos": Fair.rec(f.world).camp, "who": "you", "what": "the day of the fair"})
func _comes() -> void: folk.clerk.post = f.at(Fair.rec(f.world).camp + Vector2(1.55, 1.75))
func _goes() -> void: folk.clerk.post = f.at(Fair.rec(f.world).camp + FIRES[2] * 0.88)
func _lie() -> void: for k in ["old", "rider", "young"] + (["cook"] if f.talk.on() and f.talk.tale.beat == "mine" else []): if is_instance_valid(folk.get(k)): folk[k].hands = "sleep"
func _sign(nat: int) -> void:
	Fair.rec(f.world)["pledged"] = nat
	Sfx.play("pin")
func _sleep() -> void:
	if over: return
	over = true
	var q := Fair.rec(f.world)
	Curtain.over(G.ui, "The first morning", func() -> void:
		f.player.hands = ""
		if f.talk.on(): f.talk.stop("")
		clear()
		q["pledged"] = q.get("pledged", -1)
		G.first_pledge(q.pledged)
		q.stage = "after"
		G.fair_morning())
