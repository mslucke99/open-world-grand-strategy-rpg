class_name Towers extends RefCounted
## The people who keep the wall, at the foot of what they keep, with its name on a board. See Posts.
const REACH := 46.0
const CUT := {"smiths": "beard", "tanners": "bald", "widows": "scarf", "weavers": "braid", "old": "bald", "temple": "bald", "band": "cap", "watch": "short"}
const COAT := {"watch": "", "smiths": "#4b5a6b", "weavers": "#6a4a8c", "bakers": "#cbb98a", "masons": "#a08050", "wagoners": "#3f7a52", "surgeons": "#a33a3a", "butchers": "#8a4038", "fishers": "#4a6a78", "tanners": "#7a5a38",
	"house": "#2f3e5c", "temple": "#d9cfb8", "away": "#8a6a2c", "widows": "#35323a", "club": "#3a3f3a", "lanes": "#54483a", "poor": "#7a7264", "band": "#a8452e", "old": "#6d6a5c"}
var f: Node3D
var town: Town
var node: Node3D
var folk := {}               # post -> [Actor]
var places := {}             # post -> where they stand
var _t := 0.0

func _init(field: Node3D) -> void: f = field

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	var w: World = f.world
	var here: Vector2 = f.flat(f.player.position)
	var near: Town = null
	if f.dungeon == null and f.live == null: for id in f.towns: # one wall at a time
		var x: Town = f.towns[id]
		if is_instance_valid(x) and x.ramparts and x.t.battle < 0 and absf(x.t.pos.distance_to(here) - x.wall_r) < 90.0: near = x
	if near != town or town and not is_instance_valid(node):
		clear()
		if near: _build(near)
	if town == null: return
	for p in Posts.all(w, town.t):
		var close: bool = f.player.position.distance_to(places[p.id]) < REACH
		if close and not folk.has(p.id): _enter(p)
		elif not close and folk.has(p.id) and f.player.position.distance_to(places[p.id]) > REACH + 12.0 and not f.talk.on(): _leave(p.id)

func clear() -> void:
	for id in folk.keys(): _leave(id)
	if is_instance_valid(node): node.queue_free()
	node = null
	town = null
	places = {}
func _leave(id: int) -> void:
	for u in folk[id]: if is_instance_valid(u) and not u.dead: f.remove(u)
	folk.erase(id)

func _inward(p: Dictionary) -> Vector3: # which way the town is
	return -(town.gates[p.q] - town._org).slide(Vector3.UP).normalized() if p.kind == "gate" else -town.ramparts.spans[p.q].dir

func _place(p: Dictionary) -> Vector3: # clear ground close behind the wall
	var foot: Vector3 = town.gates[p.q] if p.kind == "gate" else town._org + town.ramparts.spans[p.q].pos
	var into := _inward(p)
	var along := into.cross(Vector3.UP)
	for d in [3.4, 4.6, 6.0, 7.5]: for s in ([7.5, -7.5, 9.5, -9.5] if p.kind == "gate" else [0.0, 3.0, -3.0, 6.0, -6.0]):
		var q: Vector3 = foot + into * d + along * s
		if not [Vector3.ZERO, Vector3(1.3, 0, 0), Vector3(-1.3, 0, 0), Vector3(0, 0, 1.3), Vector3(0, 0, -1.3)].any(func(o): return f.solid(q + o + Vector3.UP * 0.6)): return f.at(f.flat(q))
	return f.at(f.flat(foot + into * 4.0))

func _build(x: Town) -> void:
	town = x
	node = Node3D.new()
	f.outdoors.add_child(node)
	node.position = town._org
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = town.t.id
	for p in Posts.all(f.world, town.t):
		var at: Vector3 = _place(p)
		places[p.id] = at
		var into := _inward(p)
		var along := into.cross(Vector3.UP)
		var o: Vector3 = at - town._org
		var yaw := atan2(into.x, into.z)
		# The board, with its back to the wall
		var s: Vector3 = o - into * 1.2 + along * 1.5
		for k in [-1, 1]: b.cyl(s + along * k * 0.72, 0.05, 0.05, 1.95, Dressing.WOOD, 5)
		b.box(s + Vector3.UP * 1.62, Vector3(1.72, 0.52, 0.07), Dressing.WOOD.lightened(0.16), Vector3(0, yaw, 0))
		b.box(s + Vector3.UP * 1.94, Vector3(1.9, 0.08, 0.2), Dressing.WOOD.darkened(0.2), Vector3(0, yaw, 0))
		var l := Label3D.new()
		l.text = Posts.cap(p.name)
		l.font_size = 40
		l.pixel_size = minf(0.0052, 1.55 / (maxf(p.name.length(), 6.0) * 21.0))
		l.outline_size = 0
		l.modulate = Color("#2a221a")
		l.double_sided = false
		l.position = s + Vector3.UP * 1.62 + into * 0.05
		l.rotation.y = yaw
		l.visibility_range_end = 34.0
		node.add_child(l)
		# And what they have about them
		Dressing.brazier(b, o - along * 1.4 - into * 0.4, 0.8)
		match p.k:
			"poor", "weavers", "surgeons": Dressing.washing(b, o - into * 1.5 - along * 1.9, o - into * 1.5 - along * 4.6, r)
			"tanners": for k in 4: Wares.pot(b, o + along * (0.9 + k * 0.42) - into * 0.9, Color("#a8603c").darkened(0.08 * k), 1.0)
			"bakers", "wagoners": Dressing.sacks(b, o - along * 2.5 - into * 0.6, yaw)
			"smiths": b.box(o - along * 2.5 + Vector3.UP * 0.25, Vector3(0.5, 0.5, 0.5), Dressing.WOOD).box(o - along * 2.5 + Vector3.UP * 0.62, Vector3(0.3, 0.24, 0.72), Color("#3a3d42"), Vector3(0, yaw, 0))
			_: Dressing.barrel(b, o - along * 2.5 - into * 0.6, 0.9)
		if p.k in ["old", "widows", "club", "band", "house"]: for k in 2: # chairs, brought from home, and none of them a pair
			var c: Vector3 = o + along * (0.8 + k * 1.1) + into * 0.5
			b.box(c + Vector3.UP * 0.44, Vector3(0.46, 0.06, 0.46), Dressing.WOOD.lightened(0.1 * k), Vector3(0, yaw + k, 0)).box(c + Vector3.UP * 0.75 - Basis(Vector3.UP, yaw + k) * Vector3(0, 0, 0.21), Vector3(0.46, 0.6, 0.05), Dressing.WOOD.lightened(0.1 * k), Vector3(0, yaw + k, 0))
			for z in 4: b.cyl(c + Basis(Vector3.UP, yaw + k) * Vector3([-0.19, 0.19][z % 2], 0, [-0.19, 0.19][z / 2]), 0.025, 0.025, 0.44, Dressing.WOOD, 4)
		if not Posts.scar_of(town.t, p.id).is_empty(): # new stone in an old wall
			for k in 5: b.box(o - into * 1.9 + along * (k - 2) * 0.6 + Vector3.UP * (0.3 + 0.4 * (k % 3)), Vector3(0.58, 0.4, 0.3), Color("#c9bfa6").darkened(0.05 * k), Vector3(0, yaw, 0))
	node.add_child(b.node())

func _enter(p: Dictionary) -> void:
	var w: World = f.world
	var t: Dictionary = town.t
	var into := _inward(p)
	var along := into.cross(Vector3.UP)
	folk[p.id] = []
	var n := 1 if Posts.hands(w, t, p) < 0.55 else 2 if Posts.hands(w, t, p) < 1.0 else 3
	for i in n:
		var u: Actor = f.spawn("militia", t.owner, f.at(f.flat(places[p.id] + along * [0.0, 1.5, -0.8][i] + into * [0.0, 0.4, 0.9][i])))
		var h := posmod(hash([t.id, p.id, i]), 1000)
		var woman: bool = p.k in ["widows", "weavers"] or h % 2 == 0 and not p.k in ["old", "watch"]
		var coat: Color = w.nation(t.owner).color.darkened(0.3) if p.k == "watch" else Color(COAT[p.k])
		Cast.dress(u, {"as": "f" if woman else "m", "age": 66 + h % 9 if p.k == "old" else 24 + h % 34, "coat": coat.lightened(0.06 * i).to_html(), "trim": "#8a7b5c", "skin": h % 4, "hair": h / 4 % 4, "outfit": "apron" if p.k in ["smiths", "bakers", "butchers", "tanners"] else "plain",
			"cut": ["long", "braid", "scarf"][h % 3] if woman else CUT.get(p.k, "short") if i == 0 else ["short", "beard", "cap"][h % 3]})
		u.calm = true
		u.post = u.position
		u.title = "%s of %s" % [keeper(p).get_slice(" ", 0), p.name] if i == 0 else ""
		u.rotation.y = atan2(-into.x, -into.z) + [0.0, 0.7, -0.6][i]
		u.hands = ["lean", "tuck", "rub"][h % 3] if i == 0 else ["sit", "mend", "tuck"][h % 3] if not t.has("siege") else "lean"
		folk[p.id].append(u)

func keeper(p: Dictionary) -> String: return Chamber.person(f.world, ["post", town.t.id, p.id])
func spots() -> Array:
	if town == null or f.talk.on() or f.player.mounted: return []
	var out := []
	for id in folk:
		if folk[id].is_empty() or not is_instance_valid(folk[id][0]) or folk[id][0].dead: continue
		var u: Actor = folk[id][0]
		if u.position.distance_squared_to(f.player.position) < 7.5: out.append({"pos": u.position, "r": 2.7, "label": "%s (%s)" % [Posts.cap(Posts.one(f.world, town.t, id).name), keeper(Posts.one(f.world, town.t, id))], "do": talk.bind(id)})
	return out

func talk(id: int) -> void:
	var w: World = f.world
	var t: Dictionary = town.t
	if not World.daylight(w.s.hour) and not t.has("siege"): Marks.again(w, "wall", t.id)
	var p := Posts.one(w, t, id)
	var b := Posts.book()
	var h: Dictionary = G.hero.h
	var foe: bool = w.at_war(t.owner, G.nation())
	var out: int = Siege.leader(w.besiegers(t.id)).get("nation", -1)
	var m := Posts.mood(w, t, p, out)
	var how := "siege" if t.has("siege") else "glad" if m > 1.04 else "sour" if m < 0.84 else "plain"
	var need := Posts.want(w, t, p) if not foe else {}
	var can: bool = h.gold >= need.get("gold", 0) and h.influence >= need.get("influence", 0) and h.get("grain", 0) >= need.get("grain", 0)
	var pick: Array = b.greet[how]
	var names := {"keeper": keeper(p), "greet": pick[posmod(hash([id, int(w.s.hour / 9.0)]), pick.size())], "habit": p.habit, "why": Posts.why(w, t, p, out), "named": b.named.get(p.name, ""), "scar": Posts.scar_of(t, id),
		"ask": need.get("ask", ""), "do": need.get("say", ""), "after": need.get("after", "")}
	names.ask = String(names.ask).format({"next": Posts.one(w, t, (id + 2) % 8).name.trim_prefix("the ").trim_prefix("The ")})
	f.talk.begin("post", Content.file("scenes/post"), {"keeper": folk[id][0]}, places[id], {
		"learn": func(): Posts.learn(w, t, id, G.nation()),
		"help": _help.bind(id, need),
		"sour": func():
			Posts.learn(w, t, id, G.nation())
			if not G.nation() in Siege.fort(w, t).known: t.fort.known.append(G.nation())
			G.say("%s has %s. And %s will not stop anybody from finding it." % [t.name, Siege.FLAWS[t.fort.flaw].text, p.who], Color.KHAKI)},
		Callable(), {"names": names, "facts": {"named": names.named != "", "scar": names.scar != "", "want": not need.is_empty(), "can": can, "foe": foe, "sour": m < 0.86}})

func _help(id: int, need: Dictionary) -> void:
	var w: World = f.world
	var t: Dictionary = town.t
	var p := Posts.one(w, t, id)
	var h: Dictionary = G.hero.h
	h.gold -= need.get("gold", 0)
	h.influence -= need.get("influence", 0)
	if need.has("grain"): h["grain"] = h.get("grain", 0) - need.grain
	Posts.lift(w, t, id, 0.2, need.did)
	Posts.own(w, t, id)["helped"] = w.s.hour
	if p.k in Posts.HOME and t.type == 2: Quarters.like(w, t.id, Posts.HOME[p.k], 5.0)
	if t.has("siege"): Ring.stand(t, 0.05)
	G.say("%s at %s: %s." % [Posts.cap(p.who), p.name, Posts.word(Posts.mood(w, t, p))], Color.LIGHT_GREEN)
	if need.has("hours"): G.pass_time(need.hours)
	G.save_soon()
