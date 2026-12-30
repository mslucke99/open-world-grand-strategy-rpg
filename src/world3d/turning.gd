class_name Turning extends Hinge
## The other eight: somebody asking for somebody between the lines, a face you know, a captain on the ground, a horn, a cook with the colours, a company
## that has not moved, a cart of flour, a wheel. The rules are Hinge's. Which of them a battle has is found in the battle; it is never dealt.
const LULLS := ["shirt", "between", "sluice"]
const PUSHES := ["gap", "face", "horn", "store", "banner", "quiet"]
const OFTEN := 0.09          # at each of the four to eight turns of a battle: about one in three has something in it
const GOOD := 12.0           # what somebody has to think of you before you would know their face over a shield

func find(pushing: bool) -> void:
	if busy() or past.size() >= MOST or L.my_side < 0 or L.my_side > 1: return
	var kinds: Array = (PUSHES if pushing else LULLS).filter(func(k): return sure == "" or k == sure)
	if sure == "" and randf() > OFTEN * (1.0 if past.is_empty() else 0.5): return
	kinds.shuffle()
	for k in kinds:
		call("_" + k)
		if busy(): return

# ---------------------------------------------------------------- what they have in common
func _way(s: int) -> Vector3: return L._approach * (1.0 if s == 0 else -1.0) # where a side has come from
func _across() -> Vector3: return L._approach.cross(Vector3.UP)
func _on(p: Vector3) -> Vector3: return L.f.at(L.f.flat(p))
func _tell(k: String, names := {}) -> void: L.f.talk.aside(String(one(words(kind)[k])).format(names))
func _voice(who: String, k: String, names := {}, col := Color("#e8d9b0")) -> void: L.f.talk.remark(who, "\"%s\"" % String(one(words(kind)[k])).format(names), col)
func _later(sec: float, fn: Callable) -> void: # if it is still going on by then
	var k := kind
	var n := past.size()
	L.f.get_tree().create_timer(sec).timeout.connect(func(): if is_instance_valid(L.f) and kind == k and past.size() == n: fn.call())
func _lane(s: int) -> Dictionary: # a company with a home, whoever has had the worst of it first
	var best := {}
	for x in L.pulse.lanes[s]: if x.at != Companies.NONE and (best.is_empty() or L.hit(x.army, x.at) > L.hit(best.army, best.at)): best = x
	return best
func _person(s: int, p: Vector3, look := {}, troop := "militia") -> Actor: # somebody the battle has nothing against for the moment
	var u: Actor = L.f.spawn(troop, L.nat(s), _on(p), 0.9)
	if troop == "militia": Cast.dress(u, {"age": 24, "coat": G.world.nation(L.nat(s)).color.darkened(0.22).to_html(), "trim": "#6b5b48", "cut": "short"}.merged(look, true))
	u.calm = true
	u.post = u.position
	_people.append(u)
	return u
func _look(u: Actor, p: Vector3) -> void: u.rotation.y = atan2(p.x - u.position.x, p.z - u.position.z)
func _thing(b: MB, p: Vector3) -> Node3D:
	var n := b.node()
	L.f.outdoors.add_child(n)
	n.position = p
	_props.append(n)
	return n
func _alive(list: Array) -> Array: return list.filter(func(u): return is_instance_valid(u) and not u.dead)
func _off(u: Variant, to: Vector3) -> void: # they are walking away, and nobody will stop them
	if not is_instance_valid(u) or u.dead: return
	u.hands = ""
	u.mien = ""
	u.post = _on(to)
	u.expires = 14.0

func clear() -> void:
	for u in _alive(q.get("help", [])): u.calm = false
	if kind == "captain": _take() # it is over, and there they still are
	super()
func look() -> void: # in a lull everybody is sent back to their place, except for these
	if kind != "between" or not q.met: return
	for i in q.help.size(): if is_instance_valid(q.help[i]) and not q.help[i].dead: q.help[i].post = q.spots[i]

func parting(s: int) -> void: # nobody rides after people who are up to their knees
	if not past.any(func(x): return x.kind == "sluice"): super(s)

# ---------------------------------------------------------------- between the lines
func _between() -> void: # people lying out there, a rest, and both sides thirsty
	if not _may("between") or sure == "" and L.fell[0] + L.fell[1] < 6: return
	var s := L.my_side
	var ours := _lane(s)
	var theirs := _lane(1 - s)
	if ours.is_empty() or theirs.is_empty(): return
	L.pulse.t = maxf(L.pulse.t, 38.0)
	_begin("between", 28.0, _on(L.center + _across() * randf_range(-5.0, 5.0)))
	q = {"s": s, "a": ours, "foe": theirs, "with": 0.0, "arrow": false, "met": false, "they": [], "help": [], "spots": []}
	for k in 3:
		var mine: bool = k != 1
		var u := _person(s if mine else 1 - s, spot + _across() * (k - 1) * 2.7 + _way(s) * randf_range(-1.4, 1.4), {"age": [19, 37, 28][k], "cut": ["short", "beard", "long"][k], "skin": k})
		u.hands = "lie"
		u.mien = "tired"
		u.title = "%s, %s" % [Companies.living(G.world, (ours if mine else theirs).at, 40 + k).name, place((ours if mine else theirs).at)]
		u.rotation.y = randf() * TAU
		q.they.append(u)
	_tell("see")
	_later(5.5, func(): _voice("One of them", "asks"))
	_later(13.0, func(): if q.with < 1.0: _voice("One of them", "asks"))
func _between_on(dt: float) -> void:
	if near(spot, 5.2): q.with += dt * Pulse.brisk
	if q.with > 1.6 and not q.arrow: # one of them has not been told
		q.arrow = true
		Sfx.play("bow")
		_tell("arrow")
	if q.with > 8.0 and not q.met:
		q.met = true
		t = 15.0
		L.pulse.t = maxf(L.pulse.t, 26.0)
		_tell("walked")
		for s in 2:
			var close: Array = L.units[s].filter(func(u): return is_instance_valid(u) and not u.dead and u.captain.is_empty() and u.mood < 4)
			close.sort_custom(func(x, y): return x.position.distance_squared_to(spot) < y.position.distance_squared_to(spot))
			for i in mini(close.size(), 3):
				close[i].calm = true
				close[i].target = null
				q.help.append(close[i])
				q.spots.append(_on(spot + _across() * ((i - 1) * 2.7 + 0.7) + _way(s) * 1.5))
		look()
		_later(7.0, func(): _voice("Somebody over there", "water", {}, G.world.nation(L.nat(1 - q.s)).color.lerp(Color.WHITE, 0.62)))
	if t > 0.0: return
	for u in _alive(q.help): u.calm = false
	if not q.met:
		_tell("stayed")
		return _end("stayed", {"a": q.a.at, "foe": q.foe.at})
	for u in _alive(q.they): _off(u, u.position + _way(q.s if u.side == L.nat(q.s) else 1 - q.s) * 40.0)
	for s in 2:
		L.add_men(s, 0.025)
		for x in L.pulse.lanes[s]: L.spare(x.army, x.at, 0.2)
	_tell("again")
	_end("walked", {"a": q.a.at, "foe": q.foe.at})

# ---------------------------------------------------------------- the face
func friend(s: int) -> Dictionary: # somebody on that side whom you know, and who knows you
	var w := G.world
	var best := {}
	for x in L.pulse.lanes[s]:
		if x.at == Companies.NONE: continue
		if x.at < 0:
			var h := Companies.place(w, x.at)
			if h.get("right", 0.0) >= 25.0 and best.is_empty(): best = {"x": x, "p": {}, "name": Companies.living(w, x.at, 7).name, "trade": Companies.living(w, x.at, 7).trade, "once": words("face").hamlet, "regard": GOOD}
			continue
		for p in Folk.town(w, x.at).people:
			if p.state != "here" or p.age < 16 or p.age > 58 or p.regard < (GOOD if sure == "" else -100.0) or not best.is_empty() and best.regard >= p.regard: continue
			best = {"x": x, "p": p, "name": p.name, "trade": p.trade if not p.trade in ["spouse", "child", "parent"] else words("face").home, "once": p.mem[0].text if not p.mem.is_empty() else words("face").hamlet, "regard": p.regard}
	return best
func _face() -> void: # a company from somewhere you have sat at a table
	if not _may("face"): return
	var x := friend(1 - L.my_side)
	if x.is_empty(): return
	var me: Vector3 = L.f.player.position
	_begin("face", 20.0, _on(me + _way(1 - L.my_side) * 9.0))
	q = {"s": L.my_side, "x": x.x, "p": x.p, "name": x.name, "with": 0.0, "a": _lane(L.my_side)}
	var u := _person(1 - L.my_side, spot, {"age": int(x.p.get("age", 31)), "cut": "short", "hat": "kettle"})
	u.title = "%s, %s" % [x.name, place(x.x.at)]
	u.mien = "afraid"
	u.yours = true
	u.max_hp *= 1.4
	u.hp = u.max_hp
	q["who"] = u
	var names := {"name": x.name, "first": String(x.name).get_slice(" ", 0), "place": place(x.x.at), "trade": x.trade, "once": x.once}
	_tell("see", names)
	_later(5.0, func(): if is_instance_valid(q.who): _voice(names.first, "says", names, Color("#e4ddc6")))
	var axe := _person(L.my_side, me + _way(L.my_side) * 24.0 + _across() * 4.0, {"age": 38, "cut": "beard", "hat": "cap"})
	axe.title = "%s company" % place(q.a.get("at", Companies.NONE))
	q["axe"] = axe
	_later(11.0, func(): _voice("Somebody behind you", "axe", names))
func _face_on(dt: float) -> void:
	var u: Variant = q.who
	var names := {"name": q.name, "first": String(q.name).get_slice(" ", 0), "place": place(q.x.at)}
	if not is_instance_valid(u) or u.dead: # you did your job
		if not q.p.is_empty():
			Folk.dead(G.world, q.p, "in the war, near %s" % G.world.nearest_sett(L.b.pos).name)
			for o in Folk.family(G.world, q.p): Folk.remember(G.world, o, words("face").kin, -45.0)
		_tell("struck", names)
		_off(q.axe, L.center + _way(q.s) * 30.0)
		return _end("struck", {"a": q.a.get("at", Companies.NONE), "foe": q.x.at})
	var me: Vector3 = L.f.player.position
	if t > 11.0 and q.with < 2.0: u.post = _on(me + _way(1 - q.s) * 2.4)
	_look(u, me)
	if is_instance_valid(q.axe) and t < 11.0: q.axe.post = _on(u.position + _way(q.s) * lerpf(2.0, 20.0, clampf(t / 11.0, 0.0, 1.0)))
	if near(u.position, 3.6): q.with += dt * Pulse.brisk
	if q.with >= 7.5: # you stood there and talked, in the middle of all that
		_tell("turned", names)
		if not q.p.is_empty(): Folk.remember(G.world, q.p, words("face").after, 30.0)
		L.strike(1 - q.s, q.x.army, q.x.at, q.x.n0 * 0.08)
		L.spare(q.x.army, q.x.at, 0.5) # they have gone home, all of them, and somebody will be cross about it
		_off(u, u.position + _way(1 - q.s) * 60.0)
		_off(q.axe, L.center + _way(q.s) * 30.0)
		return _end("turned", {"a": q.a.get("at", Companies.NONE), "foe": q.x.at})
	if t > 0.0: return
	_tell("past", names)
	if not q.a.is_empty(): L.strike(q.s, q.a.army, q.a.at, q.a.n0 * 0.06)
	if not q.p.is_empty(): Folk.remember(G.world, q.p, words("face").looked, 8.0)
	_off(u, L.center + _way(q.s) * 26.0 + _across() * 30.0)
	_off(q.axe, L.center + _way(q.s) * 30.0)
	_end("past", {"a": q.a.get("at", Companies.NONE), "foe": q.x.at})

# ---------------------------------------------------------------- the captain down
func down(body: Actor, s: int, a: Dictionary) -> bool: # their commander is on the ground, and alive. True when it is not settled yet
	if busy() or past.size() >= MOST or L.my_side < 0 or L.my_side > 1 or s != 1 - L.my_side or not sure in ["", "captain"] or L.pulse.going >= 0 or L.f.player.position.distance_to(body.position) > 48.0: return false
	var w := G.world
	var c: Dictionary = a.captain
	var hard := sure == "captain"
	for x in L.pulse.lanes[L.my_side]:
		var o := w.army(x.army)
		if x.at != Companies.NONE and Companies.mood(w, o, Companies.of(o, x.at)) in ["taken", "bereaved"]: hard = true
	_begin("captain", 21.0, _on(body.position))
	q = {"s": L.my_side, "c": c, "army": a.id, "hard": hard, "held": false, "with": 0.0, "ours": [], "theirs": [], "name": Captains.title(c)}
	c.until = w.s.hour + 96.0
	body.model.visible = false
	var lies := _person(s, spot, {}, "t_" + c.theme)
	lies.hands = "lie"
	lies.mien = "tired"
	lies.title = q.name
	lies.rotation.y = body.rotation.y
	q["lies"] = lies
	var boy := _person(s, spot + _way(q.s) * 1.3, {"age": 17, "tall": 0.93, "hat": "kettle"})
	boy.title = "An ensign"
	boy.mien = "afraid"
	boy.hands = "hold"
	q["boy"] = boy
	for i in 2: q.ours.append(_person(q.s, spot + _way(q.s) * (17.0 + i) + _across() * (i * 2 - 1) * 1.2, {"age": 30 + i * 11, "cut": ["beard", "short"][i], "hat": "cap"}))
	for i in 4: q.theirs.append(_person(s, spot + _way(s) * (30.0 + i % 2) + _across() * (i - 1.5) * 1.5, {"age": 24 + i * 7, "hat": "kettle"}))
	_tell("see", {"name": q.name})
	_later(5.0, func(): _voice("The ensign", "boy", {"name": q.name}, Color("#e4ddc6")))
	return true
func _captain_on(dt: float) -> void:
	var names := {"name": q.name}
	for i in q.ours.size(): if is_instance_valid(q.ours[i]): q.ours[i].post = _on(spot + _way(q.s) * lerpf(3.4 if q.held else 1.8, 17.0, clampf((t - 9.0) / 11.0, 0.0, 1.0)) + _across() * (i * 2 - 1) * 1.2)
	for i in q.theirs.size(): if is_instance_valid(q.theirs[i]): q.theirs[i].post = _on(spot + _way(1 - q.s) * lerpf(2.6, 30.0, clampf((t - 1.0) / 17.0, 0.0, 1.0)) + _across() * (i - 1.5) * 1.5)
	if is_instance_valid(q.boy): _look(q.boy, L.f.player.position if near(spot, 9.0) else spot + _way(q.s) * 5.0)
	var by := near(spot, 5.4)
	if by: q.with += dt * Pulse.brisk
	if t < 11.0 and by and not q.held:
		q.held = true
		_voice("One of yours", "held", names)
	if t < 8.0 and not q.held and q.hard: # nobody stood in the way
		var w := G.world
		var a := w.army(q.army)
		_tell("killed", names)
		if not a.is_empty() and a.captain == q.c: Captains.give(w, a, Captains.make(w, a.nation, 1))
		w.log_event("captain", "%s was killed on the ground near %s, after it was over." % [q.name, w.nearest_sett(L.b.pos).name], {"nation": q.c.nation})
		_leave_them()
		return _end("killed")
	if t > 0.0: return
	if by and q.with >= 5.0:
		_tell("took", names)
		_take()
		_leave_them()
		return _end("took")
	_tell("carried", names)
	q.c.debt = true
	q.c.met = true
	q.c.grudge = 0
	_leave_them()
	_end("carried")
func _take() -> void:
	var a := G.world.army(q.army)
	if not a.is_empty() and a.captain == q.c: L.captives.append(Captains.taken(G.world, a))
func _leave_them() -> void:
	for u in q.theirs + [q.boy]: _off(u, spot + _way(1 - q.s) * 60.0)
	for u in q.ours: _off(u, spot + _way(q.s) * 40.0)
	if is_instance_valid(q.lies): q.lies.expires = 5.0

# ---------------------------------------------------------------- the horn
func _horn() -> void: # both sides have had about all they can take, and there is one tune that means go home
	if not _may("horn") or sure == "" and (L.pulse.n < 3 or L.men(0) > L.men0(0) * 0.78 or L.men(1) > L.men0(1) * 0.78): return
	var s := L.my_side
	_begin("horn", 27.0, _on(L.center + _across() * (9.0 if (L.f.player.position - L.center).dot(_across()) > 0.0 else -9.0)))
	q = {"s": s, "foe": _lane(1 - s), "a": _lane(s)}
	var lies := _person(1 - s, spot + _across() * 1.1, {"age": 26, "cut": "short"})
	lies.hands = "lie"
	lies.mien = "shut"
	lies.title = "A trumpeter"
	var b := MB.new()
	for i in 7: # brass, and rather dented
		var a := -0.5 + i * 0.42
		b.cyl(Vector3(sin(a) * 0.42, 0.12, cos(a) * 0.42), 0.028 + i * 0.007, 0.034 + i * 0.008, 0.21, Color(0.80, 0.62, 0.26), 7, Vector3(PI / 2, a + PI / 2, 0))
	b.cyl(Vector3(sin(2.2) * 0.42, 0.12, cos(2.2) * 0.42), 0.09, 0.19, 0.17, Color(0.86, 0.68, 0.30), 9, Vector3(PI / 2, 2.2 + PI / 2, 0))
	_thing(b, spot).scale = Vector3.ONE * 1.25
	q["back"] = _person(1 - s, spot + _way(1 - s) * 34.0, {"age": 45, "cut": "beard", "hat": "cap"})
	_tell("see")
	_later(5.5, func(): _voice("Somebody beside you", "same"))
	_later(14.0, func(): _tell("back"))
func _horn_on(_dt: float) -> void:
	if is_instance_valid(q.back): q.back.post = _on(spot + _way(1 - q.s) * lerpf(1.2, 34.0, clampf(t / 24.0, 0.0, 1.0)))
	if t > 0.0: return
	_tell("left")
	_off(q.back, spot + _way(1 - q.s) * 50.0)
	_end("left", {"a": q.a.get("at", Companies.NONE)})
func blow() -> void: # and both armies stop
	if kind != "horn": return
	_tell("blew")
	Sfx.play("recall")
	L.f.soundscape.call_out("recall", spot, 1.0, 400.0)
	_end("blew", {"a": q.a.get("at", Companies.NONE)})
	L.b["truce"] = true
	L.b["horn"] = true
	L.f.soundscape.hush = 0.25
	L.pulse.rest = false
	L.pulse.going = 1 - L.my_side
	L.pulse._go = 15.0
	L.pulse.since = 0.0
	for s in 2: for u in L.units[s]:
		if not is_instance_valid(u) or u.dead: continue
		u.target = null
		u.post = L._refuge(s, u) if s == 0 else _on(L.center + _way(s) * 70.0 + _across() * randf_range(-14.0, 14.0))
	G.world.log_event("horn", String(one(words("horn").news)).format({"place": G.world.nearest_sett(L.b.pos).name}), {"pos": L.b.pos})

# ---------------------------------------------------------------- the colours
func _banner() -> void: # they are down, and somebody has picked them up. There is only one of her
	var s := L.my_side
	if not _may("banner") or Turns.any(G.world, "banner") and sure == "" or sure == "" and L.fallen_captains[s] == 0 and L.down(s) < 9: return
	var x := _lane(s)
	if x.is_empty(): return
	_begin("banner", 25.0, _on(L.center + _way(1 - s) * 2.0 + _across() * (8.0 if (L.f.player.position - L.center).dot(_across()) < 0.0 else -8.0)))
	q = {"s": s, "a": x, "with": 0.0, "foes": []}
	var u := _person(s, spot, {"age": 47, "coat": "#8d8474", "trim": "#e6dfcc", "cut": "scarf", "outfit": "apron", "wide": 1.16, "tall": 0.96})
	u.title = "Maudie, cook, %s" % place(x.at)
	u.calm = false
	u.in_battle = true
	u.max_hp *= 9.0 # she has carried full pans all her life
	u.hp = u.max_hp
	u.armor += 20.0
	u.aggro = 3.0
	u.grit = 1.0
	u.hands = "hold"
	var b := MB.new()
	b.cyl(Vector3(0.28, 0.35, 0.16), 0.032, 0.026, 3.5, Dressing.WOOD, 6)
	u.model.add_child(b.node())
	var c := MB.new()
	Dressing.flag(c, Vector3(0.28, 3.75, 0.16), Vector3(1, 0, 0), 1.7, 1.15, G.world.nation(L.nat(s)).color, Color("#e8dcc0"))
	u.model.add_child(c.node())
	q["who"] = u
	_tell("see", {"a": place(x.at)})
	_later(5.0, func(): if is_instance_valid(q.who) and not q.who.dead: _voice("The cook", "says", {}, Color("#e4ddc6")))
func _banner_on(dt: float) -> void:
	var names := {"a": place(q.a.at)}
	var u: Variant = q.who
	if not is_instance_valid(u) or u.dead:
		_tell("stone", names)
		L.shock(q.s, spot, 40.0, 0.12)
		return _end("stone", {"a": q.a.at})
	u.post = spot
	var close: Array = L.units[1 - q.s].filter(func(o): return is_instance_valid(o) and not o.dead and o.mood < 3)
	close.sort_custom(func(m, n): return m.position.distance_squared_to(u.position) < n.position.distance_squared_to(u.position))
	for o in close.slice(0, 3): o.target = u
	if near(u.position, 5.4): q.with += dt * Pulse.brisk
	if q.with >= 8.0:
		_tell("reached", names)
		L.shock(q.s, u.position, 45.0, 0.2)
		return _home(u, "reached")
	if t > 0.0: return
	_tell("alone", names)
	L.shock(q.s, u.position, 45.0, 0.28)
	_home(u, "alone")
func _home(u: Actor, how: String) -> void:
	u.calm = true
	_off(u, L.center + _way(q.s) * 34.0)
	G.world.log_event("maudie", String(one(words("banner").news)).format({"place": G.world.nearest_sett(L.b.pos).name, "a": place(q.a.at)}), {"pos": L.b.pos})
	_end(how, {"a": q.a.at})

# ---------------------------------------------------------------- the quiet flank
func sulk(x: Dictionary) -> String: # what they were told last night, if there is anything
	var w := G.world
	var a := w.army(x.army)
	var m := Companies.mood(w, a, Companies.of(a, x.at))
	return m if m in ["taken", "bereaved"] else "unpaid" if Morale.heart(a) < 0.42 else "far" if m == "far" else ""
func _quiet() -> void: # one of your companies has not moved
	var s := L.my_side
	if not _may("quiet"): return
	for i in L.pulse.lanes[s].size():
		var x: Dictionary = L.pulse.lanes[s][i]
		if x.at == Companies.NONE or L.pulse.people(s, i).size() < 3: continue
		var why := sulk(x)
		if why == "" and sure == "": continue
		_begin("quiet", 31.0, L.pulse.lane_of(s, i))
		q = {"s": s, "a": x, "i": i, "why": why if why != "" else "far", "with": 0.0, "passed": false, "began": false, "fell": roundi(Companies.of(G.world.army(x.army), x.at).get("fell", 0.0))}
		_tell("see", {"a": place(x.at)})
		return
func _quiet_on(dt: float) -> void:
	var they: Array = L.pulse.people(q.s, q.i) if q.i < L.pulse.lanes[q.s].size() and L.pulse.lanes[q.s][q.i] == q.a else L.units[q.s].filter(func(u): return is_instance_valid(u) and not u.dead and u.company == q.a)
	for k in they.size():
		var u: Actor = they[k]
		u.calm = true
		u.target = null
		u.hands = "hold"
		u.mien = "sad"
		u.post = _on(spot + _across() * (k % 5 - 2) * 1.5 + _way(q.s) * (k / 5) * 1.7)
	var names := {"a": place(q.a.at), "n": Companies.count(maxi(q.fell, 2))}
	var me: Vector3 = L.f.player.position
	if near(spot, 6.6): q.with += dt * Pulse.brisk
	if near(spot, 13.0): q.passed = true
	if q.with > 2.5 and not q.began:
		q.began = true
		_voice("Somebody, to their boots", "why_" + q.why, names)
	if q.with >= 10.0:
		_tell("asked", names)
		_wake(they, 0.95, 0.12)
		return _end("asked", {"a": q.a.at})
	if t > 0.0: return
	if q.passed and (me - spot).dot(_way(1 - q.s)) > 8.0: # you went past them, and in, and did not look round
		_tell("shamed", names)
		_wake(they, 0.55, 0.0)
		_walk_off(0.18)
		return _end("shamed", {"a": q.a.at})
	_tell("left", names)
	for u in they:
		u.hands = ""
		u.mien = ""
		L.units[q.s].erase(u)
		_off(u, u.position + _way(q.s) * 50.0)
	_walk_off(0.6)
	_end("left", {"a": q.a.at})
func _wake(they: Array, nerve: float, grit: float) -> void:
	for u in they:
		u.calm = false
		u.hands = ""
		u.mien = ""
		u.post = Vector3.INF
		u.nerve = nerve
		u.grit += grit
func _walk_off(share: float) -> void: # in the night, without saying anything. They have gone home, and nobody has died of it
	var a := G.world.army(q.a.army)
	var c := Companies.of(a, q.a.at)
	if a.is_empty() or c.is_empty(): return
	var n: float = minf(c.n * share, a.men * 0.4)
	c.n -= n
	a.men -= n
	var h := Companies.home(G.world, q.a.at)
	h.out = maxf(h.out - n, 0.0)

# ---------------------------------------------------------------- the store
func _store() -> void: # everybody they have is in the line, and that leaves the flour
	var s := L.my_side
	if not _may("store") or sure == "" and (L.pulse.n < 2 or L.reserve(1 - s) > 6): return
	var x := _lane(1 - s)
	var a := G.world.army(x.get("army", -1))
	if a.is_empty() or a.supply < 30.0 and sure == "": return
	var p := Vector3.INF
	for k in [1.0, -1.0]:
		var at_ := _on(L.center + _way(1 - s) * 40.0 + _across() * 24.0 * k)
		if L.f.in_water(at_) or L.f.solid(at_ + Vector3.UP * 0.4) or absf(at_.y - L.center.y) > 9.0: continue
		if p == Vector3.INF or L.f.player.position.distance_to(at_) < L.f.player.position.distance_to(p): p = at_
	if p == Vector3.INF: return
	_begin("store", 48.0, p)
	q = {"s": s, "x": x, "army": a.id, "with": 0.0, "came": false, "a": _lane(s)}
	var b := MB.new()
	var yaw := atan2(_way(1 - s).x, _way(1 - s).z)
	var col: Color = G.world.nation(L.nat(1 - s)).color
	Dressing.wagon(b, Vector3(-3.1, 0, 0.4), Vector3(0, yaw + 0.3, 0), col, "food")
	Dressing.wagon(b, Vector3(3.3, 0, -0.6), Vector3(0, yaw - 0.4, 0), col, "food", false)
	for i in 7: Dressing.sacks(b, Vector3((i % 4) * 1.35 - 2.0, 0, 3.2 + (i / 4) * 1.1), yaw + i * 0.7)
	_thing(b, spot)
	var u := _person(s, spot + Vector3(0.4, 0, -2.4), {"age": 34, "cut": "beard", "hat": "cap"})
	u.title = "%s, %s" % [Companies.living(G.world, q.a.at, 11).name, place(q.a.at)] if not q.a.is_empty() else "One of yours, with a lantern"
	u.hands = "hold"
	var lamp := MB.new()
	lamp.box(Vector3(0.34, 0.86, 0.3), Vector3(0.16, 0.24, 0.16), Color(1.0, 0.78, 0.36)).box(Vector3(0.34, 1.02, 0.3), Vector3(0.2, 0.05, 0.2), Color(0.2, 0.19, 0.18))
	u.model.add_child(lamp.node())
	q["who"] = u
	_tell("see", {"side": words("store").right if (spot - L.f.player.position).dot((L.f.player.position - L.center).normalized().cross(Vector3.UP)) < 0.0 else words("store").left_})
	_later(7.0, func(): _voice(u.title.get_slice(",", 0) if is_instance_valid(u) else "One of yours", "says"))
func _store_on(dt: float) -> void:
	if near(spot, 8.5): q.with += dt * Pulse.brisk
	if t < 24.0 and not q.came: # that was the quarter of an hour
		q.came = true
		_tell("came")
		for i in 3:
			if L.reserve(1 - q.s) <= 0: break
			L._spawn(1 - q.s, false)
			var u: Actor = L.units[1 - q.s].back()
			u.position = _on(spot + _way(1 - q.s) * 22.0 + _across() * (i - 1) * 2.0)
			u.post = _on(spot)
	var foe := G.world.army(q.army)
	if q.with >= 17.0:
		var got := minf(foe.supply, 26.0) if not foe.is_empty() else 0.0
		if not foe.is_empty(): foe.supply -= got
		for id in L.hosts(q.s): G.world.army(id).supply = minf(G.world.army(id).supply + got, 100.0)
		_tell("took")
		return _end("took", {"a": q.a.get("at", Companies.NONE), "foe": q.x.at})
	if t > 0.0: return
	_tell("left")
	_end("left", {"a": q.a.get("at", Companies.NONE), "foe": q.x.at})
func burn() -> void:
	if kind != "store": return
	var foe := G.world.army(q.army)
	if not foe.is_empty(): foe.supply = maxf(foe.supply - 48.0, 4.0)
	var t_ := G.world.nearest_sett(L.b.pos, func(x): return x.owner == L.nat(1 - q.s))
	if not t_.is_empty(): t_.food = maxf(t_.food * 0.86, 0.0) # it was to have been shared
	var fire := Node3D.new()
	L.f.outdoors.add_child(fire)
	fire.position = spot
	for o in [Vector3(-3.1, 1.2, 0.4), Vector3(3.3, 1.2, -0.6), Vector3(0, 0.4, 3.4)]: L.f.ambience.flame(fire, o, 2.6)
	L.f.ambience.smoke(fire, Vector3(0, 2.0, 0), 3.4, 1.0)
	L.f.get_tree().create_timer(80.0).timeout.connect(func(): if is_instance_valid(fire): fire.queue_free())
	_tell("burned")
	L.shock(1 - q.s, spot, 80.0, -0.12)
	_props = []
	_end("burned", {"a": q.a.get("at", Companies.NONE), "foe": q.x.at})

# ---------------------------------------------------------------- the sluice
func _bank() -> Vector2: # the nearest bank with room to stand on, on this side of the water
	var w := G.world
	var c := L.f.flat(L.center) as Vector2
	for r_ in range(36, 112, 6):
		for k in 20:
			var p := c + Vector2.from_angle(TAU * k / 20.0) * r_
			var river: Dictionary = w.land.river_at(p, 5.0)
			if river.is_empty() or river.distance < river.width + 1.0 or L.f.in_water(L.f.at(p)): continue
			if absf(L.f.at(p).y - river.level) < 2.6: return p
	return Vector2.INF
func below() -> Dictionary: # who lives where the water would go
	var w := G.world
	var best := {}
	for h in w.s.hamlets: if h.empty <= 0.0 and not h.has("village") and h.pos.distance_to(L.b.pos) < w.far(900.0) and (best.is_empty() or h.pos.distance_to(L.b.pos) < best.pos.distance_to(L.b.pos)): best = h
	return best
func _sluice() -> void: # a mill-race above, their baggage and somebody's houses below
	if not _may("sluice"): return
	var h := below()
	var p := _bank()
	if h.is_empty() or p == Vector2.INF: return
	L.pulse.t = maxf(L.pulse.t, 48.0)
	_begin("sluice", 38.0, L.f.at(p))
	q = {"s": L.my_side, "h": h, "with": 0.0, "sent": false, "x": _lane(1 - L.my_side)}
	var to: Vector2 = G.world.land.river_at(p, 5.0).point - p
	var b := MB.new()
	var yaw := atan2(to.x, to.y)
	var bs := Basis(Vector3.UP, yaw)
	for k in [-1, 1]: b.box(bs * Vector3(k * 1.15, 1.2, 0.6), Vector3(0.26, 2.6, 0.26), Dressing.WOOD, Vector3(0, yaw, 0))
	b.box(bs * Vector3(0, 2.4, 0.6), Vector3(2.8, 0.24, 0.3), Dressing.WOOD.darkened(0.1), Vector3(0, yaw, 0))
	for i in 5: b.box(bs * Vector3(0, 0.1 + i * 0.32, 0.7), Vector3(2.05, 0.3, 0.09), Dressing.WOOD.lightened(0.07 * (i % 2)), Vector3(0, yaw, 0))
	Dressing.wheel(b, bs * Vector3(0, 1.45, 0.3), yaw + PI / 2, 0.55)
	_thing(b, spot)
	q["wheel"] = spot
	var child := _person(L.my_side, spot + bs * Vector3(1.9, 0, -1.1), {"age": 16, "tall": 0.93, "coat": "#7a6a4a", "trim": "#9a7b45", "cut": "cap"})
	child.title = "Somebody from %s" % h.name
	q["who"] = child
	_tell("see", {"place": h.name})
	_later(6.0, func(): _voice(child.title if is_instance_valid(child) else "Somebody", "says", {"place": h.name}))
func _sluice_on(dt: float) -> void:
	if not q.sent and is_instance_valid(q.who):
		_look(q.who, L.f.player.position)
		if near(spot, 5.0): q.with += dt * Pulse.brisk
		if q.with >= 7.0:
			q.sent = true
			_voice(q.who.title, "runs", {"place": q.h.name})
			var way: Vector2 = (q.h.pos - L.f.flat(spot)).normalized()
			q.who.post = _on(spot + Vector3(way.x, 0, way.y) * 46.0)
			q.who.stride = 5.4
			t = maxf(t, 17.0)
			_later(11.0, func(): _tell("waves", {"place": q.h.name}))
	if t > 0.0: return
	_tell("left", {"place": q.h.name})
	_end("left", {"foe": q.x.get("at", Companies.NONE), "a": Companies.key(q.h)})
func open_it() -> void:
	if kind != "sluice": return
	var w := G.world
	var h: Dictionary = q.h
	var told: bool = q.sent and t < 7.0
	Mere.make(w, L.b.pos, h.name)
	Sfx.play("clang")
	L.f.soundscape.call_out("splash", spot, 1.0, 160.0)
	h.houses = maxi(h.houses - (1 if told else 2), 1)
	h.stores = maxf(h.stores - (10.0 if told else 45.0), 0.0)
	Hamlets.like(w, h, 6.0 if told else -40.0)
	for id in L.hosts(1 - q.s): w.army(id).supply = maxf(w.army(id).supply - (20.0 if told else 34.0), 4.0)
	if not q.x.is_empty(): L.strike(1 - q.s, q.x.army, q.x.at, q.x.n0 * (0.05 if told else 0.25))
	_tell("warned" if told else "opened", {"place": h.name})
	w.log_event("mere", String(one(words("sluice").news)).format({"place": h.name}), {"pos": L.b.pos})
	var foe: int = 1 - q.s
	_end("warned" if told else "opened", {"foe": q.x.get("at", Companies.NONE), "a": Companies.key(h)})
	if not told and L.pulse.going < 0: # nobody stands in line with the water round their knees
		L.pulse.rest = false
		L.pulse.leave(foe)

func spots() -> Array: # three things in twelve want a hand on them, and the hand is yours
	match kind:
		"horn": if near(spot, 2.8): return [{"label": "The horn", "do": blow, "pos": spot, "r": 2.8}]
		"store": if is_instance_valid(q.who) and near(q.who.position, 3.2): return [{"label": "\"Burn it.\"", "do": burn, "pos": q.who.position, "r": 3.2}]
		"sluice": if near(spot, 2.9): return [{"label": "The wheel", "do": open_it, "pos": spot, "r": 2.9}]
	return super()
