class_name Hinge extends RefCounted
## A moment the battle turns on, with you standing next to it. It is always something that is really happening, there is no list and no prompt, and there is a clock you can see:
## a space getting wider, a man with an axe, somebody walking very carefully. You choose with your feet. Most battles have none, and none has more than two.
const MOST := 2
var L: LiveBattle
var kind := ""
var spot := Vector3.INF
var t := 0.0
var q := {}                  # what this one is keeping count of
var past: Array = []         # those that have been: [{kind, chose}]
var _props: Array = []
var _people: Array = []
static var sure := ""        # for tests: this one, as soon as it can be

func _init(battle: LiveBattle) -> void: L = battle
func busy() -> bool: return kind != ""
func words(k: String) -> Dictionary: return Content.file("battles")[k]
func one(x: Variant) -> String: return x.pick_random() if x is Array else x
func place(at: int) -> String: return Companies.name_of(G.world, at) if at != Companies.NONE else "the day-rate"
func near(p: Vector3, r: float) -> bool: return L.f.player.position.distance_to(p) < r and not L.f.player.dead
func _may(k: String) -> bool:
	if busy() or past.size() >= MOST or L.my_side < 0 or L.my_side > 1 or past.any(func(x): return x.kind == k): return false
	return sure == k or sure == ""

func _begin(k: String, for_: float, p: Vector3) -> void: # the noise goes out from under you, and somebody shouts your name
	kind = k
	t = for_
	spot = p
	L.f.soundscape.hush = 0.22
	L.f.get_tree().create_timer(2.6).timeout.connect(func(): if is_instance_valid(L.f) and not L.quiet(): L.f.soundscape.hush = 1.0)
func _end(chose: String, more := {}) -> void:
	var foe: int = L.nat(1 - L.my_side)
	var theirs: Array = L.pulse.lanes[1 - L.my_side].filter(func(x): return x.at != Companies.NONE)
	past.append({"kind": kind, "chose": chose})
	Turns.note(G.world, kind, chose, {"nat": foe, "foe": theirs[0].at if not theirs.is_empty() else Companies.NONE}.merged(more, true))
	kind = ""
	for n in _props: if is_instance_valid(n): n.queue_free()
	_props = []
	L.f.soundscape.hush = 1.0 if not L.quiet() else 0.5
	G.save_soon()
func clear() -> void:
	for n in _props: if is_instance_valid(n): n.queue_free()
	for a in _people: if is_instance_valid(a) and not a.dead and a.expires < 0.0: a.expires = 12.0
	_props = []
	_people = []
	kind = ""

func find(pushing: bool) -> void: # called when a lull begins, and when it ends
	if pushing: _gap()
	else: _shirt()
func look() -> void: pass
func down(_body: Actor, _s: int, _a: Dictionary) -> bool: return false
func tick(dt: float) -> void:
	if not busy(): return
	t -= dt * Pulse.brisk
	call("_%s_on" % kind, dt)

# ---------------------------------------------------------------- the gap
func _gap() -> void: # a company that is nearly gone, beside one that is holding
	var s := L.my_side
	if not _may("gap") or L.pulse.lanes[s].size() < 2: return
	var a := -1
	for i in L.pulse.lanes[s].size():
		var x: Dictionary = L.pulse.lanes[s][i]
		if x.at != Companies.NONE and L.hit(x.army, x.at) > x.n0 * (0.3 if sure == "" else 0.05) and (a < 0 or L.hit(x.army, x.at) > L.hit(L.pulse.lanes[s][a].army, L.pulse.lanes[s][a].at)): a = i
	if a < 0: return
	var b := a + 1 if a + 1 < L.pulse.lanes[s].size() else a - 1
	if L.pulse.lanes[s][b].at == Companies.NONE or L.pulse.people(s, b).size() < 2: return
	q = {"a": L.pulse.lanes[s][a], "b": L.pulse.lanes[s][b], "stood": 0.0, "with": 0.0, "b_at": L.pulse.lane_of(s, b), "s": s}
	_begin("gap", 27.0, L.pulse.lane_of(s, a))
	for u in L.pulse.people(s, a).slice(1): u.nerve = 0.05 # they have had all they can take
	var w := words("gap")
	var names := {"name": G.hero.h.name, "a": place(q.a.at), "b": place(q.b.at)}
	L.f.talk.remark("Somebody", one(w.open).format(names), Color("#e8d9b0"))
	L.f.get_tree().create_timer(3.4).timeout.connect(func(): if is_instance_valid(L.f) and kind == "gap": L.f.talk.aside(String(w.see).format(names)))
	var boy: Actor = L.f.spawn("militia", L.nat(s), spot, 0.8)
	Cast.dress(boy, {"age": 16, "coat": G.world.nation(L.nat(s)).color.darkened(0.2).to_html(), "trim": "#6b5b48", "cut": "short", "tall": 0.9, "hat": "kettle"})
	var p := Companies.living(G.world, q.a.at, 3)
	boy.title = "%s, sixteen, %s" % [p.name, place(q.a.at)]
	boy.grit = 0.9
	boy.post = spot
	boy.aggro = 5.0
	boy.in_battle = true
	boy.max_hp *= 2.2
	boy.hp = boy.max_hp
	_people.append(boy)
	q["boy"] = boy
	for i in 4: # and they have seen it too
		if L.reserve(1 - s) <= 0: break
		L._spawn(1 - s, false)
		var u: Actor = L.units[1 - s].back()
		u.position = L.f.at(L.f.flat(spot + L._approach * (19.0 if s == 1 else -19.0) + L._approach.cross(Vector3.UP) * (i - 1.5) * 2.2))
func _gap_on(dt: float) -> void:
	if near(spot, 7.5): q.stood += dt * Pulse.brisk
	elif near(q.b_at, 7.5): q.with += dt * Pulse.brisk
	if t > 0.0: return
	var names := {"a": place(q.a.at), "b": place(q.b.at)}
	var chose: String = "stood" if q.stood >= 9.0 else "pulled" if q.with >= 9.0 else "neither"
	match chose:
		"stood": L.spare(q.a.army, q.a.at, 0.65)
		"pulled":
			L.spare(q.b.army, q.b.at, 1.0)
			L.strike(q.s, q.a.army, q.a.at, q.a.n0 * 0.4)
			for u in L.units[q.s]: if is_instance_valid(u) and u.company == q.b: u.nerve = 0.9
		"neither":
			L.strike(q.s, q.a.army, q.a.at, q.a.n0 * 0.3)
			L.strike(q.s, q.b.army, q.b.at, q.b.n0 * 0.3)
			for u in L.units[q.s]: if is_instance_valid(u) and u.company == q.b: u.nerve = minf(u.nerve, 0.35)
	L.f.talk.aside(String(words("gap")[chose]).format(names))
	_end(chose, {"a": q.a.at, "b": q.b.at, "n": roundi(L.hit(q.a.army, q.a.at))})

# ---------------------------------------------------------------- the white shirt
func _shirt() -> void: # some of theirs have had enough, and some of yours were told to take nobody
	var s := L.my_side
	if not _may("shirt") or L.pulse.n < 2 and sure == "" or L.units[1 - s].size() < 5 or L.pulse.down(1 - s) < 4 and sure == "": return
	var hard := {}
	var w := G.world
	for x in L.pulse.lanes[s]:
		var a := w.army(x.army)
		var c := Companies.of(a, x.at)
		if x.at != Companies.NONE and not c.is_empty() and (Companies.mood(w, a, c) in ["taken", "bereaved"] or sure == "shirt"): hard = x
	if hard.is_empty(): return
	L.pulse.t = maxf(L.pulse.t, 32.0)
	_begin("shirt", 27.0, L.f.at(L.f.flat(L.center + L._approach * (6.0 if s == 0 else -6.0))))
	q = {"a": hard, "s": s, "they": [], "ours": [], "between": 0.0, "struck": false}
	var out := L._approach * (-1.0 if s == 0 else 1.0) # the way they come from
	for i in 4:
		var u: Actor = L.f.spawn("militia", L.nat(1 - s), L.f.at(L.f.flat(spot + out * 13.0 + out.cross(Vector3.UP) * (i - 1.5) * 1.3)))
		Cast.dress(u, {"age": [19, 33, 24, 41][i], "coat": w.nation(L.nat(1 - s)).color.darkened(0.25).to_html(), "trim": "#6b5b48", "cut": ["short", "beard", "bald", "short"][i], "skin": i % 3})
		u.calm = true
		u.hands = "up"
		u.mien = "afraid"
		u.post = L.f.at(L.f.flat(spot + out.cross(Vector3.UP) * (i - 1.5) * 1.3))
		q.they.append(u)
		if i == 1:
			var b := MB.new()
			b.cyl(Vector3(0.3, 0.9, -0.35), 0.022, 0.018, 1.9, Dressing.WOOD, 5)
			b.box(Vector3(0.3, 2.35, -0.35), Vector3(0.62, 0.62, 0.03), Color("#f4f0e4"))
			b.box(Vector3(0.3, 2.52, -0.35), Vector3(0.98, 0.2, 0.03), Color("#f4f0e4"))
			u.model.add_child(b.node())
	for i in 3:
		var u: Actor = L.f.spawn("swordsman" if DB.TROOPS.has("swordsman") else "militia", L.nat(s), L.f.at(L.f.flat(spot - out * (15.0 + i) + out.cross(Vector3.UP) * (i - 1) * 1.8)))
		u.calm = true
		u.company = hard
		u.title = "Sergeant %s, %s" % [Companies.living(w, hard.at, 1).name, place(hard.at)] if i == 0 else "%s company" % place(hard.at)
		u.post = u.position
		q.ours.append(u)
	_people.append_array(q.they + q.ours)
	L.f.talk.aside(words("shirt").see)
	L.f.get_tree().create_timer(6.5).timeout.connect(func(): if is_instance_valid(L.f) and kind == "shirt": L.f.talk.remark("One of them", "\"%s\"" % one(words("shirt").one), Color("#e4ddc6")))
	L.f.get_tree().create_timer(12.0).timeout.connect(func():
		if not is_instance_valid(L.f) or kind != "shirt": return
		L.f.talk.remark(q.ours[0].title.get_slice(",", 0) if is_instance_valid(q.ours[0]) else "The sergeant", "\"%s\"" % String(one(words("shirt").sergeant)).format({"a": place(hard.at)}), Color("#e0b89a")))
func _shirt_on(dt: float) -> void:
	var they: Array = q.they.filter(func(u): return is_instance_valid(u) and not u.dead)
	var ours: Array = q.ours.filter(func(u): return is_instance_valid(u) and not u.dead)
	var out := L._approach * (-1.0 if q.s == 0 else 1.0)
	if t < 17.0: for i in ours.size(): ours[i].post = L.f.at(L.f.flat(spot - out * lerpf(2.0, 9.0, clampf((t - 3.0) / 14.0, 0.0, 1.0)) + out.cross(Vector3.UP) * (i - 1) * 1.6)) # they come, and they do not hurry
	if t < 15.0 and near(spot - out * 0.8, 4.2): q.between += dt * Pulse.brisk
	if t > 0.0: return
	var saved: bool = q.between >= 5.0
	if saved: for u in they + ours:
		u.hands = ""
		u.mien = ""
		u.post = u.position - out * 40.0
		u.expires = 14.0
	else: for u in they:
		u.calm = false
		L.f.hit(ours[0] if not ours.is_empty() else null, u, 9999.0, "blade")
	var who: String = q.ours[0].title.get_slice(",", 0) if is_instance_valid(q.ours[0]) else "The sergeant"
	L.f.talk.aside(String(words("shirt")["refused" if saved else "away"]).format({"sergeant": who, "they": "they"}))
	if saved: L.b["quarter"] = L.b.get("quarter", 0) + 4
	_end("refused" if saved else "away", {"a": q.a.at, "n": 4})

# ---------------------------------------------------------------- when one side walks away
func parting(s: int) -> void:
	if s == L.my_side: _bridge(s)
	else: _chase(s)

func _chase(s: int) -> void: # their backs, an open field, and you have horses
	var horse: bool = L.f.player.mounted or L.units[L.my_side].filter(func(u): return is_instance_valid(u) and u.mounted).size() >= 2 if L.my_side >= 0 else false
	if past.size() >= MOST or not (horse or sure == "chase") or L.my_side < 0: return
	q = {"s": s, "down": L.pulse.down(s), "from": L.my_kills}
	_begin("chase", 15.0, L.center)
	L.f.talk.aside(words("chase").see)
func _chase_on(_dt: float) -> void:
	if t > 0.0 and L.my_kills - q.from < 3: return
	var rode: bool = L.my_kills - q.from >= 2
	if rode: for x in L.pulse.lanes[q.s]: L.strike(q.s, x.army, x.at, x.n0 * 0.3)
	L.f.talk.aside(words("chase")["rode" if rode else "held"])
	_end("rode" if rode else "held", {"n": L.pulse.down(q.s) - q.down})

func _bridge(s: int) -> void: # the last of yours are crossing, and the first of theirs are close behind
	var w := G.world
	var br := {}
	for x in w.land.bridges: if not x.get("gone", false) and x.pos.distance_to(L.b.pos) < 95.0: br = x
	if br.is_empty() or past.size() >= MOST or not (sure in ["", "bridge"]): return
	var way := Vector2(br.dir).normalized()
	if way.dot(L.f.flat(L._approach) * (1.0 if s == 0 else -1.0)) < 0.0: way = -way # the way home
	var foot := func(k: float) -> Vector3: return L.f.at(br.pos + way * (br.half + k))
	q = {"s": s, "br": br, "way": way, "over": foot.call(9.0), "first": br.pos - way * (br.half + 3.0), "back": 0.0, "axe": null, "n": 0}
	_begin("bridge", 34.0, foot.call(2.5))
	for u in L.units[s]: if is_instance_valid(u) and not u.dead: u.post = foot.call(14.0 + randf() * 8.0) + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
	var a: Actor = L.f.spawn("militia", L.nat(s), foot.call(1.5) + Vector3(way.y, 0, -way.x) * (br.width * 0.5 if br.has("width") else 2.2))
	a.calm = true
	a.title = Companies.living(w, L.pulse.lanes[s][0].at, 5).name if not L.pulse.lanes[s].is_empty() else "Somebody with an axe"
	a.post = a.position
	a.hands = "hold"
	q.axe = a
	_people.append(a)
	L.f.talk.aside(String(words("bridge").see).format({"n": Companies.count(roundi(_behind().size() * L.scales[s]), true)}))
	L.f.get_tree().create_timer(6.0).timeout.connect(func(): if is_instance_valid(L.f) and kind == "bridge": L.f.talk.remark(a.title, "\"%s\"" % one(words("bridge").axe), Color("#e8d9b0")))
func _behind() -> Array: return L.units[q.s].filter(func(u): return is_instance_valid(u) and not u.dead and (L.f.flat(u.position) - q.br.pos).dot(q.way) < -q.br.half)
func _bridge_on(dt: float) -> void:
	if (L.f.flat(L.f.player.position) - q.br.pos).dot(q.way) < -q.br.half + 1.0: q.back += dt * Pulse.brisk
	if t > 0.0: return
	var back: bool = q.back >= 8.0
	var left := roundi(_behind().size() * L.scales[q.s])
	if not back: L._lose_men(q.s, L.men(q.s) * 0.08)
	L.f.talk.aside(String(words("bridge")["back" if back else "waited"]).format({"n": Companies.count(maxi(left, 8), true)}))
	_end("back" if back else "waited", _whose(left))
func _whose(n: int) -> Dictionary:
	var x: Dictionary = L.pulse.lanes[q.s][0] if not L.pulse.lanes[q.s].is_empty() else {}
	return {"a": x.get("at", Companies.NONE), "n": n}
func cut_now() -> void: # you nodded
	if kind != "bridge": return
	var left := _behind()
	var n := roundi(left.size() * L.scales[q.s])
	for u in left: # they put their hands up, and will be home by spring, with luck
		u.calm = true
		u.hands = "up"
		u.post = u.position
		L.units[q.s].erase(u)
		u.expires = 20.0
	L._lose_men(q.s, n)
	Country.cut(G.world, q.br, "broken")
	Sfx.play("clang")
	L.f.talk.aside(String(words("bridge").cut).format({"n": Companies.count(n, true)}))
	_end("cut", _whose(n))
func spots() -> Array: # the only thing here that asks for a hand is the axe
	if kind != "bridge" or not is_instance_valid(q.axe) or not near(q.axe.position, 3.4): return []
	return [{"label": "\"Now.\"", "do": cut_now, "pos": q.axe.position, "r": 3.4}]
