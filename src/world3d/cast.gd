class_name Cast extends RefCounted
## The people made by hand, where they are to be found. Each has a day of their own; you come up to them and talk, and what is said is in their file. See People.
const CUTS := {"short": Models.Cut.SHORT, "beard": Models.Cut.BEARD, "bald": Models.Cut.BALD, "long": Models.Cut.LONG, "braid": Models.Cut.BRAID, "scarf": Models.Cut.SCARF, "cap": Models.Cut.CAP}
var f: Node3D
var there := {}             # id -> Actor
var away := {}              # those who are wanted somewhere else just now
var props := {}             # id -> what they have about them
var _t := 0.0

func _init(field: Node3D) -> void: f = field

## Makes this actor look like that. look: {as, skin, hair, cut, coat, trim, outfit, hat, age, tall, iris, wide, tool}
static func dress(a: Actor, look: Dictionary) -> void:
	var coat := _dye(a, look.get("coat", "#6b5b48"))
	var trim := _dye(a, look.get("trim", "#9a7b45"))
	var cut: int = CUTS.get(look.get("cut", "short"), Models.Cut.SHORT)
	var skin: int = int(look.get("skin", 0))
	var hair: int = int(look.get("hair", 0))
	if is_instance_valid(a.model): a.model.free()
	a.model = Models.person("civ", coat, trim, look.get("outfit", "plain"), Models.looks(skin, hair, cut))
	a.model.scale = Vector3.ONE * float(look.get("tall", 1.0))
	a.add_child(a.model)
	var spec := {"age": int(look.get("age", 30)), "trim": trim, "wide": look.get("wide", 1.0), "hat": look.get("hat", "")}
	if look.has("iris"): spec["iris"] = Color(look.iris)
	if look.has("grey"): spec["hair"] = Models.GREY.lerp(Models.HAIR[hair % 4], 1.0 - float(look.grey))
	Carved.on(a.model, spec)
	if look.has("parts"): Parts.wear(a.model, look.parts, paint(look, coat, trim))

## What colour each slot of somebody's parts is.
static func paint(look: Dictionary, coat: Color, trim: Color) -> Dictionary:
	var skin: Color = Models.SKINS[int(look.get("skin", 0)) % Models.SKINS.size()]
	var hair: Color = Models.HAIR[int(look.get("hair", 0)) % Models.HAIR.size()]
	if look.has("grey"): hair = Models.GREY.lerp(hair, 1.0 - float(look.grey))
	return {"skin": skin, "hair": hair, "lip": skin.lerp(Color(0.66, 0.26, 0.22), 0.34), "blush": skin.lerp(Color(0.80, 0.36, 0.28), 0.09),
		"iris": Color(look.get("iris", "#4d3d29")), "coat": coat, "cloak": coat.lightened(0.14), "trim": trim,
		"hose": Color(0.25, 0.25, 0.27), "steel": Models.STEEL.darkened(0.14), "leather": Models.LEATHER.lightened(0.05)}

static func _dye(a: Actor, what: String) -> Color: # a colour, or whose colours: "own" is the walled town's realm, "foe" the realm the fair is in
	if not what in ["own", "foe"]: return Color(what)
	var w: World = a.field.world
	var s := People.stage(w)
	return Color("#5f666c") if s.has("none") else w.nation(w.s.setts[s.wall if what == "own" else s.fair].home).color.lerp(Color("#3a3a3c"), 0.42)

# ---------------------------------------------------------------- where they are to be found
func tick(dt: float) -> void:
	_homecoming(dt)
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	var w: World = f.world
	if f.dungeon or f.live or Shore.here(w): return
	var here: Vector2 = f.flat(f.player.position)
	for id in Powers.near(w, here): G.power_done(id)
	for id in there.keys():
		if body(id): continue
		there.erase(id)
		_tidy(id)
	for id in People.settle(w):
		var q := People.rec(w, id)
		if away.has(id): # they are wanted somewhere else today
			if there.has(id): _home(id)
			continue
		if q.has("none") or f.talk.on() and f.talk.involves(id): continue # nobody goes home in the middle of a sentence
		var at_: String = People.where(w, id) if q.state == "here" and w.s.setts[q.sid].battle < 0 else ""
		if at_ == "fair" and not is_instance_valid(f.fairground.node): at_ = ""
		if at_ == "" or at_ != "fair" and (not f.towns.has(q.sid) or w.s.setts[q.sid].pos.distance_to(here) > World.radius(w.s.setts[q.sid]) + 120.0):
			if there.has(id): _home(id)
			continue
		var s := spot(id, at_)
		if s.is_empty(): continue
		if not there.has(id):
			if here.distance_to(f.flat(s.pos)) > 170.0: continue
			_enter(id, s, at_)
		var a: Actor = there[id]
		if a.get_meta("at", "") != at_:
			_tidy(id)
			a.set_meta("at", at_)
			a.hands = ""
			a.post = s.pos
		elif a.moving < 0.2 and a.position.distance_to(s.pos) < 1.2:
			if a.hands == "" and not a.gazing: a.hands = _habit(id, at_)
			if not a.gazing: a.rotation.y = lerp_angle(a.rotation.y, atan2(-s.face.x, -s.face.z), 0.3)
			_furnish(id, at_, s)

func body(id: String) -> Actor: # whoever is standing there, if they still are: the ground is swept when you are moved
	var a: Variant = there.get(id)
	return a if a != null and is_instance_valid(a) and not a.dead else null

func _habit(id: String, at_: String) -> String:
	if at_ == "fair": return People.file(id).fair.get("hands", "")
	for d in People.file(id).get("day", []): if d.at == at_: return d.get("hands", "")
	return ""

func _enter(id: String, s: Dictionary, at_: String) -> void:
	var file := People.file(id)
	var a: Actor = f.spawn("militia", -1, s.pos)
	dress(a, file.look)
	a.calm = true
	a.slot = 1
	a.stride = 1.5
	a.post = s.pos
	a.rotation.y = atan2(-s.face.x, -s.face.z)
	a.title = file.name if People.rec(f.world, id).met > 0 else file.get("stranger", file.name)
	a.set_meta("cast", id)
	a.set_meta("at", at_)
	there[id] = a

func _home(id: String) -> void:
	_tidy(id)
	if body(id): f.remove(body(id))
	there.erase(id)
func _tidy(id: String) -> void:
	if props.has(id) and is_instance_valid(props[id]): props[id].queue_free()
	props.erase(id)

## A place in a town by what it is called in the files: river_gate, gate, square, inn, shop, hall, school, lane, lamp, wall. {pos, face}, or {} when there is none.
func spot(id: String, what: String) -> Dictionary:
	if what == "fair":
		var g: Fairground = f.fairground
		var at_: Array = People.file(id).fair.at
		var p: Vector2 = g.here(at_[0], at_[1])
		var to: Vector2 = (g.here(at_[0], 0.0) - p).normalized() if at_[0] < 40 else (g.here(at_[0], -6.0) - p).normalized()
		return {"pos": f.at(p), "face": _v(to)}
	var sid: int = People.rec(f.world, id).sid
	var town: Town = f.towns.get(sid)
	if town == null or town.plan == null: return {}
	var o: Vector3 = town._org
	var n := posmod(hash([id, what]), 997)
	var out := {}
	match what:
		"river_gate", "gate":
			if town.gates.is_empty(): return {}
			var g: int = People.stage(f.world).get("gate", 0) if what == "river_gate" and People.stage(f.world).get("wall", -1) == sid else n % 4
			var gate: Vector3 = town.gates[g % town.gates.size()]
			var dir := (gate - o).slide(Vector3.UP).normalized()
			out = {"pos": gate - dir * 3.4 + dir.cross(Vector3.UP) * 3.4, "face": dir.lerp(dir.cross(Vector3.UP), -0.35).normalized(), "gate": gate, "dir": dir}
		"inn", "shop", "hall", "school":
			var kind: String = {"inn": "tavern", "shop": "merchant", "hall": "hall", "school": "trainer"}[what]
			for s in town.services: if s.kind == kind:
				var side := Vector3(s.face).cross(Vector3.UP) * (2.1 if n % 2 else -2.1)
				out = {"pos": (s.pos if not s.has("room") else o + Vector3(town.plan.seats[kind].pos.x, 0, town.plan.seats[kind].pos.y) - s.face * 7.0) + side, "face": -s.face}
		"lamp":
			if town.ramparts and not town.ramparts.lamps.is_empty():
				var l: Dictionary = town.ramparts.lamps[n % town.ramparts.lamps.size()]
				out = {"pos": o + l.foot, "face": l.foot.normalized()}
		"lane":
			var lanes: Array = town.plan.ways.filter(func(q): return q.rank in [1, 2] and q.pts.size() > 2)
			if not lanes.is_empty():
				var q: Dictionary = lanes[n % lanes.size()]
				var i: int = q.pts.size() / 2
				var along: Vector2 = (q.pts[i] - q.pts[i - 1]).normalized()
				out = {"pos": o + _v(q.pts[i] + along.orthogonal() * maxf(q.half - 0.6, 0.6)), "face": -_v(along.orthogonal())}
		_:
			var a := n * 0.61
			out = {"pos": o + _v(Vector2.from_angle(a) * town.plan.sq * 0.62), "face": -_v(Vector2.from_angle(a))}
	if out.is_empty(): return {}
	var p: Vector3 = f.resolve(out.pos, 0.5)
	out.pos = Vector3(p.x, f.ground(p.x, p.z), p.z)
	return out
static func _v(q: Vector2) -> Vector3: return Vector3(q.x, 0, q.y)

func _furnish(id: String, at_: String, s: Dictionary) -> void: # what somebody has round them says as much as they do
	if props.has(id) or at_ != "river_gate": return
	for a in f.actors: # the day guard moves out into the road: the box is hers at night
		if a.calm and a != body(id) and a.leader == null and a.side >= 0 and a.position.distance_to(s.pos) < 3.4:
			a.position += s.dir * 6.5
			a.post = a.position
	var b := MB.new()
	var side: Vector3 = s.dir.cross(Vector3.UP)
	var o: Vector3 = s.pos
	var put := func(q: Vector3) -> Vector3: return Vector3(q.x, f.ground(o.x + q.x, o.z + q.z) - o.y, q.z)
	var bar: Vector3 = put.call(s.dir * 1.15)                                      # the bar of the gate, on its trestles until it is wanted
	var turn := atan2(side.x, side.z)
	b.box(bar + Vector3.UP * 0.92, Vector3(0.20, 0.17, 3.0), Models.WOOD, Vector3(0, turn, 0))
	b.box(bar + Vector3.UP * 1.008, Vector3(0.14, 0.012, 0.34), Models.WOOD.lightened(0.34), Vector3(0, turn, 0)) # where it has been worn shiny
	for k in [-1, 1]:
		for j in [-1, 1]: b.box(bar + side * k * 1.1 + s.dir * j * 0.14 + Vector3.UP * 0.42, Vector3(0.09, 0.90, 0.09), Models.WOOD.darkened(0.2), Vector3(j * 0.22, turn, 0))
	var fire: Vector3 = put.call(-side * 1.5 - s.dir * 0.4)
	for k in 3: b.cyl(fire + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.24, 0.025, 0.025, 0.62, Models.STEEL.darkened(0.45), 4)
	b.cyl(fire + Vector3.UP * 0.56, 0.20, 0.31, 0.26, Models.STEEL.darkened(0.5), 9)
	for k in 5: b.box(fire + Vector3(cos(k * 1.3) * 0.12, 0.82, sin(k * 1.3) * 0.12), Vector3(0.09, 0.08, 0.20), Color(0.95, 0.42, 0.12).lerp(Color(0.2, 0.1, 0.08), 0.3 * (k % 3)), Vector3(0.2 * k, k, 0))
	var box: Vector3 = put.call(side * 1.35 - s.dir * 0.9)                         # and a small box that nobody has moved for two years
	b.box(box + Vector3.UP * 0.12, Vector3(0.44, 0.22, 0.28), Color(0.36, 0.24, 0.16), Vector3(0, turn + 0.3, 0))
	b.box(box + Vector3(0.05, 0.236, 0.02), Vector3(0.30, 0.012, 0.05), Color(0.70, 0.20, 0.24), Vector3(0, turn + 0.9, 0))
	var stool: Vector3 = put.call(-side * 0.7 - s.dir * 1.3)
	b.cyl(stool + Vector3.UP * 0.40, 0.21, 0.22, 0.05, Models.WOOD.lightened(0.05), 8)
	for k in 3: b.cyl(stool + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.15, 0.025, 0.025, 0.42, Models.WOOD, 4)
	var n := b.node()
	n.position = o
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.62, 0.30)
	lamp.light_energy = 1.7
	lamp.omni_range = 9.0
	lamp.position = fire + Vector3.UP * 1.25
	n.add_child(lamp)
	f.outdoors.add_child(n)
	props[id] = n

var _back := 4.0
func _homecoming(dt: float) -> void: # somebody in this place remembers something you did a long way from here
	_back -= dt
	if _back > 0.0: return
	_back = 2.0
	if f.live or f.in_danger or f.dungeon or f.player.mounted or not f.talk.quiet() or not f.talk.line.is_empty() or not f.world.s.has("turns") or not World.daylight(f.world.s.hour): return
	var here: Vector2 = f.flat(f.player.position)
	var at_ := Companies.NONE
	for sid in f.towns: if f.world.s.setts[sid].pos.distance_to(here) < World.radius(f.world.s.setts[sid]): at_ = sid
	for h in f.world.s.get("hamlets", []): if h.pos.distance_to(here) < 30.0: at_ = Companies.key(h)
	if at_ == Companies.NONE: return
	var says := Turns.meet(f.world, at_)
	if says != "": f.talk.aside(says)

func spots() -> Array:
	if f.talk.on(): return []
	var out := []
	for id in there:
		var a := body(id)
		if a == null or not a.model.visible or a.position.distance_squared_to(f.player.position) > 40.0: continue
		out.append({"pos": a.position, "r": 2.9, "label": "Talk to " + (People.file(id).name if People.rec(f.world, id).met > 0 else People.file(id).get("stranger", People.file(id).name)), "do": speak.bind(id)})
	return out

# ---------------------------------------------------------------- talking to them
const MOST := 5              # things to say at once
func speak(id: String) -> void:
	if body(id) == null: return
	var w: World = f.world
	var q := People.rec(w, id)
	var file := People.file(id)
	var facts := People.facts(w, id, G.hero.h)
	for k in ["gold", "grain"]: facts[k] = G.hero.h.get(k, 0)
	facts["mounted"] = f.player.mounted
	var hello := Lines.choose(w, file.hello, facts)
	var first: Array = [[id, file.get("again", ["Hello."])[posmod(q.met, file.get("again", ["Hello."]).size())]]]
	if not hello.is_empty():
		Lines.note(w, hello.id)
		first = hello.then if hello.has("then") else [[id, hello.say]]
	q.met += 1
	var who := {id: id}
	var data := {"who": who, "start": "hello", "leave": "off", "beats": {"hello": first.duplicate() + [{"to": "ask"}], "ask": [], "off": [[id, file.get("off", "Right you are.")]], "bye": [[id, file.get("bye", "Go well.")]]}}
	var acts := {"whet": _whet, "girl_book": func(): Library.note(f.world, G.hero.h, "the_captains_girl")}
	var list := []
	for s in file.get("scenes", []):
		if not q.did.has("scene_" + s.id) and Lines.fits(s.get("if", {}), facts):
			list.append({"say": s.ask, "do": "scene_" + s.id, "aloud": s.get("aloud", true)})
			acts["scene_" + s.id] = func(): (func(): play(s.id, id)).call_deferred()
	for t in file.get("talk", []):
		if list.size() >= MOST: break
		if q.did.has("talk_" + t.id) and not t.get("again", false) or not Lines.fits(t.get("if", {}), facts): continue
		data.beats["t_" + t.id] = [{"act": "said_" + t.id}] + t.then + [{"to": "ask"}]
		acts["said_" + t.id] = func(): q.did["talk_" + t.id] = w.s.hour
		list.append({"say": t.ask, "to": "t_" + t.id, "id": t.id, "aloud": t.get("aloud", true)})
		for s in t.then: if s is Array and not s[0] in ["*", "you", id] and People.made(s[0]): who[s[0]] = s[0]
	for k in file.get("beats", {}): data.beats[k] = file.beats[k]
	acts.merge(_power(id))
	data.beats.ask = [{"choose": list, "secs": 15.0, "silent": "bye"}] if not list.is_empty() else []
	if list.is_empty(): data.beats.erase("bye")
	var people := {}
	for k in who: if body(k): people[k] = body(k)
	there[id].hands = there[id].hands if file.get("works_on", false) else ""
	f.talk.begin(id, data, people, there[id].position, acts, func(_how: String) -> void: G.save_soon())

func _power(id: String) -> Dictionary: # what may come of talking to somebody who speaks for others
	var p := Powers.of_face(id)
	if p.is_empty(): return {}
	var w: World = f.world
	return {
		"power_take": func():
			var cost := Powers.take(w, p.id)
			for k in cost: G.hero.h[k] = maxi(int(G.hero.h.get(k, 0)) - cost[k], 0)
			if Powers.rec(w, p.id).stage == "asked": G.say(Powers.what(w, p.id) + ". It is in your journal.", Color.WHEAT)
			else: G.gain_influence(4.0),
		"power_thanks": func(): Powers.thanked(w, p.id),
		"power_gift": func():
			var got := Powers.gift(w, p.id)
			G.hero.h.gold = maxi(G.hero.h.gold + int(got.get("gold", 0)), 0)
			G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + got.get("honour", 0)
			G.say(got.say, Color.GOLD)}

func _whet() -> void: # an edge that a good smith puts on for nothing
	G.hero.h["keen"] = f.world.s.hour + 72.0
	G.hero.refresh(f.world)
	Sfx.play("set")

func play(scene: String, id := "") -> void: # one that is written out in full
	var data: Dictionary = Content.file("scenes/" + scene)
	var people := {}
	for r in data.who:
		var x: Variant = data.who[r]
		if x is String and body(x): people[r] = body(x)
	if id != "" and people.is_empty(): return
	var a: Actor = people.values()[0] if not people.is_empty() else f.player
	var stagehand := Stagehand.new(f, scene, id, a.position)
	f.talk.begin(scene, data, people, a.position, stagehand.acts(), func(how: String) -> void:
		stagehand.over()
		if id != "" and how != "cut": People.rec(f.world, id).did["scene_" + scene] = f.world.s.hour
		G.save_soon())
	stagehand.talk = f.talk
