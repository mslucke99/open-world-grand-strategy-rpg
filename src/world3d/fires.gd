class_name Fires extends RefCounted
## Night in a host of your own side. Each of its larger companies has a fire, and there is room at it. Ten small scenes, no markers: whoever sits down hears something, now and then
## what is wrong with tomorrow's plan. A company you have sat with, or promised to stand beside, stands better for it.
const SCENES := ["boots", "quarrel", "letters", "plan", "across", "glove", "deed", "age", "watch", "home"]
const REACH := 90.0
const AT := 21.0
var f: Node3D
var host := -1
var node: Node3D
var seats: Array = []        # [{at, pos, folk}]
var _t := 0.0

func _init(field: Node3D) -> void: f = field
static func dark(h: float) -> bool: return fmod(h, 24.0) >= 18.5 or fmod(h, 24.0) < 4.5

func tick(dt: float) -> void:
	if f.player.hands == "sit": # the rest of you is standing still, listening
		if f.talk.on(): f.player._busy(0.0)
		else:
			f.player.hands = ""
			f.player.model.position.y = 0.0
			for k in ["leg_l", "leg_r"]: f.player.model.get_node(k).rotation.x = 0.0
	_t -= dt
	if _t > 0.0: return
	_t = 0.7
	var w: World = f.world
	var a := {}
	var least := REACH
	if f.dungeon == null and f.live == null and dark(w.s.hour):
		for id in f.camps:
			var x := w.army(id)
			if not x.is_empty() and x.nation == G.nation() and not f.camps[id].moving and not x.get("patrol", false) and x.pos.distance_to(f.flat(f.player.position)) < least:
				a = x
				least = x.pos.distance_to(f.flat(f.player.position))
	if a.is_empty():
		if host >= 0: clear()
	elif a.id != host and (host < 0 or w.army(host).is_empty() or least < 25.0): _build(a)

func clear() -> void:
	for q in seats: for u in q.folk: if is_instance_valid(u) and not u.dead: f.remove(u)
	if is_instance_valid(node): node.queue_free()
	seats = []
	host = -1

func _build(a: Dictionary) -> void:
	clear()
	host = a.id
	Companies.settle(f.world, a)
	node = Node3D.new()
	f.outdoors.add_child(node)
	var i := 0
	var turn: float = a.id * 1.3
	for c in Companies.biggest(a, 8):
		if c.at == Companies.NONE or i >= 5: continue
		var p := Vector2.INF
		for tries in 9: # somewhere flat and dry
			var q: Vector2 = a.pos + Vector2.from_angle(turn + (i + tries * 0.37) * TAU / 5.0) * (AT + tries)
			if f.land.ground(q.x, q.y) > 1.2 and f.land.river_at(q, 5.0).is_empty():
				p = q
				break
		if p == Vector2.INF: continue
		var mid: Vector3 = f.at(p)
		var b := MB.new()
		for k in 7: b.ball(Vector3(cos(k * 0.9), 0.05, sin(k * 0.9)) * 0.52, 0.13, Color("#6d675e"), 0.0, 5)
		for k in 3: b.cyl(Vector3(0, 0.05, 0), 0.05, 0.04, 0.62, Dressing.WOOD.darkened(0.35), 5)
		var m := b.node()
		node.add_child(m)
		m.position = mid
		f.ambience.flame(node, mid + Vector3.UP * 0.08, 0.7)
		var l := OmniLight3D.new()
		l.position = mid + Vector3.UP * 0.9
		l.light_color = Color(1.0, 0.62, 0.32)
		l.omni_range = 9.0
		l.light_energy = 1.7
		node.add_child(l)
		var folk := []
		var col: Color = f.world.nation(a.nation).color.darkened(0.18)
		for k in 3 + i % 2:
			var who := person(a, c, k)
			var u: Actor = f.spawn("militia", a.nation, f.at(p + Vector2.from_angle(k * TAU / (4.0 + i % 2) + 0.6) * 1.75))
			Cast.dress(u, {"age": who.age, "coat": col.lerp(Color("#6d6152"), 0.25 * (k % 3)).to_html(), "trim": "#54483a", "cut": ["short", "beard", "bald", "short", "braid"][posmod(hash(who.name), 5)], "skin": posmod(hash([who.name, 1]), 4), "hair": posmod(hash([who.name, 2]), 4)})
			u.calm = true
			u.title = "%s, %s" % [who.name, Companies.name_of(f.world, c.at)]
			u.post = u.position
			u.hands = ["sit", "sit", "mend", "sit", "sleep"][(k + i) % 5] if k < 3 else "sit"
			u.rotation.y = atan2(u.position.x - mid.x, u.position.z - mid.z)
			folk.append(u)
		seats.append({"at": c.at, "pos": mid, "folk": folk, "free": f.at(p + Vector2.from_angle((3.0 + i % 2) * TAU / (4.0 + i % 2) + 0.6) * 1.75)}) # there is always one place left
		i += 1

func person(a: Dictionary, c: Dictionary, k: int) -> Dictionary: return Companies.living(f.world, c.at, posmod(hash([a.id, c.at]), 60) + k)
func _due(a: Dictionary, at: int) -> String: # which of the ten it is tonight: each company goes through them in its own order
	var night := int((f.world.s.hour + 6.0) / 24.0)
	var k: String = SCENES[posmod(hash([f.world.s.seed, a.id, at]) + night, SCENES.size())]
	if k == "plan" and a.get("target", -1) < 0: k = "home"
	return k

func spots() -> Array:
	if host < 0 or f.talk.on() or f.player.mounted: return []
	var a: Dictionary = f.world.army(host)
	if a.is_empty(): return []
	var out := []
	for q in seats:
		if q.pos.distance_squared_to(f.player.position) > 14.0: continue
		var c := Companies.of(a, q.at)
		if c.is_empty() or c.get("sat", -99.0) > f.world.s.hour - 14.0: continue
		out.append({"pos": q.pos, "r": 3.7, "label": "Sit down with the %s company" % Companies.name_of(f.world, q.at), "do": sit.bind(q)})
	return out

func sit(q: Dictionary) -> void:
	var w: World = f.world
	var a: Dictionary = w.army(host)
	var c := Companies.of(a, q.at)
	if c.is_empty(): return
	var k := _due(a, q.at)
	c["sat"] = w.s.hour
	var p := [person(a, c, 0), person(a, c, 1)]
	var deed := Deeds.untold(G.hero.h)
	var names := {"one": p[0].name.get_slice(" ", 0), "two": p[1].name.get_slice(" ", 0), "a": Companies.name_of(w, q.at), "deed": Deeds.text(deed[0]) if not deed.is_empty() else "", "target": "", "flaw": ""}
	var t: Dictionary = w.s.setts[a.target] if a.get("target", -1) >= 0 else {}
	if not t.is_empty():
		names.target = t.name
		names.flaw = "There's %s." % Siege.FLAWS[Siege.fort(w, t).flaw].text
	var who := {"one": q.folk[0], "two": q.folk[1]}
	var acts := {
		"sat": func(): Morale.lift(a, 0.015),
		"kind": func(): Morale.lift(a, 0.03),
		"joke": func(): Morale.lift(a, 0.06), # a joke against yourself steadies them more than a victory does
		"stand": func():
			for x in a.companies: x.erase("beside")
			c["beside"] = w.s.hour,
		"flaw": func():
			var fort := Siege.fort(w, t)
			if not a.nation in fort.known: fort.known.append(a.nation)
			G.say("%s has %s. The %s know it now." % [t.name, Siege.FLAWS[fort.flaw].text, a.name], Color.LIGHT_GREEN),
		"cook": func(): c["cook"] = true,
		"watch": func():
			Morale.lift(a, 0.05)
			G.hero.h["watches"] = G.hero.h.get("watches", 0) + 1}
	f.player.position = q.free
	f.player.rotation.y = atan2(f.player.position.x - q.pos.x, f.player.position.z - q.pos.z)
	f.player.vel = Vector3.ZERO
	f.player.hands = "sit"
	f.talk.begin("fire_" + k, Content.file("scenes/fire_" + k), who, q.pos, acts, func(_how: String):

		if k == "deed" and not deed.is_empty(): deed[0].told = true
		G.did_tell("fire", names.a) if Content.file("lines/told").has("fire") else null,
		{"names": names, "facts": {"tomorrow": a.state in ["siege", "muster", "march"], "deed": not deed.is_empty(), "been": q.at < 0 and Companies.place(w, q.at).get("met", false) or q.at >= 0 and w.s.setts[q.at].get("visited", false)}})
