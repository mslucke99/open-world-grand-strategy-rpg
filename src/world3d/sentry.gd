class_name Sentry extends RefCounted
## The soldiers of the night, where the Roster has put them. You may find them by the dogs, which sit down at a distance and look. They ask what they always ask. Say "I am", and
## all that comes after it, and they lie down, and you have the rest of the night. The words are in scenes/sentry, and who they are in content/sentries.
const HOWS := {"no": 1, "yes": 2, "bed": 3}
var f: Node3D
var out := {}                # number on the tag -> Actor
var _t := 0.0
var _night := -1
var _dog := false
var _still := false
var staying := {}            # the one whose place you have taken, until it is light
var hound: MeshInstance3D

func _init(field: Node3D) -> void: f = field

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	var w: World = f.world
	Roster.tick(w)
	var q := Roster.rec(w)
	if q.is_empty() or f.dungeon: return
	if q.posts.is_empty() or World.daylight(w.s.hour): return _dawn()
	if _night != Almanac.days(w) and fmod(w.s.hour, 24.0) >= Roster.DUSK:
		_night = Almanac.days(w)
		_dog = false
		_still = false
	var here: Vector2 = f.flat(f.player.position)
	for p in q.posts:
		var d: float = p.pos.distance_to(here)
		if out.has(p.n) and (not is_instance_valid(out[p.n]) or d > 330.0): _drop(p.n)
		if d < 260.0 and not out.has(p.n): _enter(p)
		if f.live or f.in_danger or f.player.dead or not f.talk.quiet() or not f.talk.line.is_empty(): continue
		if d < 620.0 and d > 130.0 and not _dog and not p.met:
			_dog = true
			_sit(here, (p.pos - here).normalized())
			f.talk.aside("There is a dog, sitting. It is looking %s, and it is not barking." % _way(p.pos - here))
		elif d < 95.0 and not _still and not p.met:
			_still = true
			f.talk.aside("There are no crickets here.")
		elif d < 7.0 and not p.met and not f.player.mounted: begin(p)
		elif d < 9.0 and not p.met and f.player.mounted and f.player.vel.length() < 0.5: begin(p)

func _sit(here: Vector2, way: Vector2) -> void: # somebody's dog, a little way ahead, looking at what you cannot see yet
	if is_instance_valid(hound): hound.queue_free()
	hound = MeshInstance3D.new()
	hound.mesh = Critters.mesh("dog", _night % 3)
	f.outdoors.add_child(hound)
	hound.position = f.at(here + way * 9.0 + way.orthogonal() * 2.6)
	hound.rotation = Vector3(0.30, atan2(-way.x, -way.y), 0) # sitting
	var it := hound
	f.get_tree().create_timer(75.0).timeout.connect(func(): if is_instance_valid(it): it.queue_free())
static func _way(v: Vector2) -> String: return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(v.angle() / (PI / 4.0)), 8)]
func _drop(n: int) -> void:
	if is_instance_valid(out[n]) and not out[n].dead: f.remove(out[n])
	out.erase(n)

static func look(p: Dictionary) -> Dictionary:
	var x := Roster.person(p)
	return {"as": x.get("as", "m"), "skin": p.who % 4, "hair": p.who % 3, "cut": x.cut, "coat": ["#6d737a", "#727066", "#64707a", "#777a7d"][p.who % 4], "trim": "#4a3f36", "hat": "old", "age": x.age, "iris": "#7f8f98", "grey": clampf((x.age - 40) / 25.0, 0.1, 0.9)}
func _enter(p: Dictionary) -> void:
	var a: Actor = f.spawn("militia", -1, f.at(p.pos))
	Cast.dress(a, look(p))
	a.calm = true
	a.slot = 1
	a.stride = 1.2
	a.post = a.position
	a.title = Roster.person(p).name if p.met else "Somebody in old mail"
	a.rotation.y = posmod(hash([p.n]), 628) / 100.0
	a.set_meta("cast", "harrow") # no breath in the cold
	a.set_meta("watch", p.n)
	if p.how == "bed": a.hands = "lie"
	elif p.how == "yes": a.hands = "pull"
	out[p.n] = a

func begin(p: Dictionary) -> void:
	var w: World = f.world
	var x := Roster.person(p)
	p.met = true
	Eight.hear(w, G.hero.h, "relief", w.nearest_sett(p.pos).name)
	var real: Dictionary = w.s.setts[p.real]
	var gone: bool = not p.other and real.get("last_deed", "") == "burned the lower town"
	var told: Array = ["The one about the horse. It'd like it again.", "All of it, up to when I was nine.", "Nothing much.", "About a cake, mostly."]
	var names := {"soldier": x.name if p.other else "The soldier", "name": x.name, "home": p.home, "real": real.name, "asks": x.home, "there": x.there, "gone": x.gone, "changed": x.changed, "talk1": x.talk[0], "talk2": x.talk[-1], "no": x.no,
		"stands": Roster.stands(w, p), "left": Companies.count(Roster.left(w), true).capitalize() if Roster.left(w) < 100 else str(Roster.left(w)), "told": told[p.n % told.size()]}
	names.soldier = "The soldier"
	var facts := {"home_gone": gone, "home_changed": p.other, "near_home": real.pos.distance_to(p.pos) < w.far(900.0), "second": x.talk.size() > 1, "whistled": p.get("whistled", false)}
	f.talk.begin("sentry", Content.file("scenes/sentry"), {"soldier": out.get(p.n)}, f.at(p.pos), {
		"yes": _answer.bind(p, "yes"), "no": _answer.bind(p, "no"), "bed": _bed.bind(p), "stay": func(): staying = p, "told": func(): G.did_tell("watch", real.name) if Content.file("lines/told").has("watch") else null, "lied": func(): p["lied"] = true},
		func(_how: String) -> void: _said(p), {"names": names, "facts": facts})

func _answer(p: Dictionary, how: String) -> void: Roster.answer(f.world, p, how)
func _bed(p: Dictionary) -> void:
	Roster.answer(f.world, p, "bed")
	for i in 8: f.get_tree().create_timer(0.6 + i * 1.6).timeout.connect(func(): if is_instance_valid(f): f.soundscape.call_out("bell", f.player.position + Vector3(0, 8, -70), 0.55, 900.0))
func _said(p: Dictionary) -> void:
	if is_instance_valid(out.get(p.n)): out[p.n].title = Roster.person(p).name
	var tags: Array = G.hero.h.get_or_add("met_watch", [])
	if tags.is_empty() or tags[-1].n != p.n: tags.append({"n": p.n, "h": f.world.s.hour, "name": Roster.person(p).name, "home": p.home, "how": p.how})
	G.save_soon()

func whistle() -> void: # after dark, that calls the next watch
	if World.daylight(f.world.s.hour) or not f.talk.quiet(): return
	for p in Roster.rec(f.world).get("posts", []):
		if out.has(p.n) and is_instance_valid(out[p.n]) and p.how == "" and p.pos.distance_to(f.flat(f.player.position)) < 60.0:
			out[p.n].gaze = f.player.position + Vector3(0, 1.6, 0)
			out[p.n].rotation.y = atan2(out[p.n].position.x - f.player.position.x, out[p.n].position.z - f.player.position.z)
			p["whistled"] = true
			f.talk.aside("Somebody has turned round to look at you. They are standing very straight.")
			return

func _dawn() -> void: # the sun has reached them
	for n in out.keys():
		var a: Variant = out[n]
		if is_instance_valid(a) and not a.dead:
			var body: Actor = a
			if body.hands in ["pull", "lie"]: _boots(body.position, 1 if body.hands == "pull" else 2)
			var tw := f.create_tween()
			for g in body.model.find_children("*", "GeometryInstance3D", true, false): tw.parallel().tween_property(g, "transparency", 1.0, 1.8)
			tw.finished.connect(func(): if is_instance_valid(body): f.remove(body))
	out.clear()
	if staying.is_empty(): return
	var p := staying
	staying = {}
	if p.pos.distance_to(f.flat(f.player.position)) > 40.0: return
	f.talk.aside("It gets light. There are two boots there, side by side, very neat." if p.how == "bed" else "It gets light. There is a boot.")
	if p.how == "bed":
		G.hero.h["stood"] = G.hero.h.get("stood", 0) + 1
		for id in Powers.heard(f.world, "stood"): G.power_done(id)
		f.world.s.get_or_add("nights", []).append({"h": f.world.s.hour, "pos": p.pos, "who": "you", "what": "a night in the open, in %s's place" % Roster.person(p).name})
func _boots(p: Vector3, n: int) -> void:
	var b := MB.new()
	for i in n:
		var x := i * 0.16
		b.box(Vector3(x, 0.05, -0.05), Vector3(0.10, 0.09, 0.27), Color("#4b382a"), Vector3(0, 0.3 * (1 - i), 0)).cyl(Vector3(x + 0.012, 0.06, 0.04), 0.065, 0.082, 0.30, Color("#574131"), 8, Vector3(0.10, 0.3 * (1 - i), 0))
	var m := b.node()
	m.position = p
	f.outdoors.add_child(m)
	f.get_tree().create_timer(160.0).timeout.connect(func(): if is_instance_valid(m): m.queue_free())
