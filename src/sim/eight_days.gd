class_name EightDays extends RefCounted
## The siege of the walled town, in the first autumn. It is a real host outside real walls. The story asks a council for it, as anybody might, and once the tents are up it asks for
## two things more: that nobody storms before the day that is painted on the gate, and that nobody inside gives up before it either. On the seventh morning forty-one people are
## standing between two doors in the dark, and somebody has to choose. If nobody is there to do it then it is Berta, and she does what she was told.
## world.s.eight = {stage: called | ring | over, end, sid, atk, def, host, day, date, at, told, with, door, by, light, over, sent}
const CALL := 53.0           # the day of the first year on which they are sent for
const FIRST := 55            # the eight days are never counted from before this one
const LATE := 60.0           # and after this nobody starts on a siege before the winter
const BAND := 41
const DOOR := 4.4            # the hour, on the seventh morning
const THAW := 104            # when prisoners go home

static func rec(w: World) -> Dictionary: return w.s.get("eight", {})
static func stage(w: World) -> String: return rec(w).get("stage", "")
static func wall(w: World) -> Dictionary: return w.s.setts[rec(w).sid] if rec(w).has("sid") else {}
static func host(w: World) -> Dictionary: return w.army(rec(w).get("host", -1))
static func _day(w: World) -> float: return Story.now(w)
static func when(w: World, off: float, hour: float) -> float: # day `off` of the eight, counted from nought, as days since the first spring
	return rec(w).day + off + hour / 24.0 + w.s.get("born", 0.0) if rec(w).has("day") else INF
static func door_hour(w: World) -> float: return (rec(w).day + 6) * 24.0 + DOOR
static func date_words(w: World) -> String: # the word on the gate
	return Almanac.DAYS[posmod(int(rec(w).day) + 7 + int(w.s.get("born", 0.0)), 8)] if rec(w).has("day") else "Burnday"

## Which of a town's gates people call the south one. The other is the one that all the noise is at.
static func south(t: Dictionary) -> int:
	var best := 0
	for g in 4: if (People.gate_at(t, g) - t.pos).y > (People.gate_at(t, best) - t.pos).y: best = g
	return best
static func spot(w: World, what: String) -> Dictionary: # {pos, sid} of a place that a scene asks for, or {}
	var t := wall(w)
	if t.is_empty(): return {}
	var g := People.gate_at(t, south(t))
	var out: Vector2 = (g - t.pos).normalized()
	match what:
		"eight_gate": return {"pos": g - out * 13.0, "sid": t.id} # just inside
		"eight_north": return {"pos": t.pos - out * World.radius(t) * 0.55, "sid": t.id}
		"eight_wall": # the gate that is furthest from the tents. There is a low wall outside it, where the carts wait
			var far := far_gate(w, t)
			return {"pos": far + (far - t.pos).normalized() * 19.0, "sid": -1}
		"eight_drain": return {"pos": t.pos + out.rotated(15.0 / World.radius(t)) * (World.radius(t) + 9.0), "sid": -1} # along the wall from it, where the rain comes out
		"eight_road": return {"pos": g + out * 17.0, "sid": -1} # and just outside
		"eight_camp":
			var a := host(w)
			return {"pos": a.pos + (a.pos - t.pos).normalized().orthogonal() * 24.0, "sid": -1} if not a.is_empty() else {}
		"eight_ditch":
			var way := World.camp_offset(t).normalized()
			return {"pos": t.pos + way * (World.radius(t) + 24.0), "sid": -1}
	return {}

# ---------------------------------------------------------------- what others have to know about it
static func spared(w: World) -> int: # a place that nobody tries before the harvest is in. It has never been taken, and people have heard that
	if not Tale.on(w) or w.s.has("eight") or _day(w) >= CALL or not w.s.has("stage"): return -1
	return w.s.stage.get("wall", -1)
static func promised(w: World) -> int: return rec(w).sid if stage(w) == "ring" and w.s.hour < rec(w).date else -1
static func binds(w: World, a: int, b: int) -> bool: # they will talk about it in the winter. Nobody signs anything before that
	if FourBanners.binds(w, a, b): return true
	if not Tale.on(w) or not w.s.has("stage") or not w.s.stage.has("wall") or stage(w) == "over" or _day(w) > LATE + 9.0: return false
	var x: int = w.s.setts[w.s.stage.fair].home
	var y: int = w.s.setts[w.s.stage.wall].home
	return a in [x, y] and b in [x, y]
static func waits(w: World, a: Dictionary) -> bool: # is this one of the hosts that hold back until the day on the gate
	var q := rec(w)
	return q.get("stage", "") == "ring" and a.target == q.sid and w.s.hour < q.date + 6.0
static func may(w: World, what: String) -> bool:
	var q := rec(w)
	if not q.has("sid"): return false
	var me: int = w.s.player_nation
	match what:
		"wall_ok": return me < 0 or not w.at_war(me, q.def)
		"camp_ok": return me < 0 or not w.at_war(me, q.get("atk", -1))
		"eight_ring": return q.stage == "ring"
		"eight_peace", "eight_fallen": return q.get("end", "") == what.trim_prefix("eight_")
		"light_north": return q.get("light", "north") == "north"
		"eight_with": return q.get("with", false)
		"eight_shut_you": return q.get("door", "") == "shut" and q.get("by", "") == "you"
	return q.get("door", "") == what.trim_prefix("eight_") if what.begins_with("eight_") else false
static func far_gate(w: World, t: Dictionary) -> Vector2:
	var tents: Vector2 = t.pos + World.camp_offset(t)
	return range(4).map(func(i): return People.gate_at(t, i)).reduce(func(a, b): return b if b.distance_to(tents) > a.distance_to(tents) else a)
static func facts(w: World) -> Dictionary:
	var q := rec(w)
	if q.is_empty(): return {}
	return {"berta_met": People.rec(w, "berta").get("met", 0) > 0, "eight": q.stage, "eight_end": q.get("end", ""), "eight_door": q.get("door", ""), "eight_by": q.get("by", ""), "eight_told": q.get("told", false), "overwater": q.get("over", ""), "light": q.get("light", ""),
		"eight_army": army_near(w), "inside": w.s.player_nation == q.get("def", -9), "outside": w.s.player_nation == q.get("atk", -9)}
static func names(w: World) -> Dictionary:
	var q := rec(w)
	if not q.has("sid"): return {}
	var a := host(w)
	var far: Vector2 = far_gate(w, w.s.setts[q.sid]) - w.s.setts[q.sid].pos
	var out := {"dust_gate": ["east", "south", "west", "north"][posmod(roundi(far.angle() / (PI / 2.0)), 4)], "wall": w.s.setts[q.sid].name, "eight_day": date_words(w), "out_n": Companies.count(roundi(a.get("men", 1100.0) / 100.0) * 100) if a.get("men", 0.0) < 100.0 else _hundreds(a.men),
		"foe": w.nation(q.get("atk", 0)).adj, "own": w.nation(q.get("def", 0)).adj, "from": Companies.name_of(w, q.at) if q.get("at", Companies.NONE) != Companies.NONE else "all over"}
	return out
static func _hundreds(n: float) -> String: # eleven hundred
	var k := maxi(roundi(n / 100.0), 1)
	return "a hundred" if k == 1 else "a thousand" if k == 10 else Companies.count(k) + " hundred"
static func army_near(w: World) -> bool: # is that them, on the road
	var q := rec(w)
	if not q.has("sid"): return false
	var t := wall(w)
	if w.s.battles.any(func(b): return b.get("relief", -1) == q.sid): return true
	return w.s.armies.any(func(a): return a.nation == q.def and a.target == q.sid and a.order == "defend" and a.state == "march" and a.pos.distance_to(t.pos) < w.far(900.0))

# ---------------------------------------------------------------- hour by hour
static func tick(w: World) -> void:
	if not Tale.on(w): return
	var q := rec(w)
	if q.is_empty():
		if _day(w) < CALL: return
		if _day(w) > LATE: w.s["eight"] = {"stage": "over", "end": "never"}
		else: _call(w)
		return
	match q.stage:
		"called": _coming(w, q)
		"ring": _ring(w, q)
		"over": if q.get("door", "") == "taken" and not q.has("home") and _day(w) >= THAW: _thaw(w, q)

static func _call(w: World) -> void:
	var st := People.stage(w)
	if st.has("none"):
		w.s["eight"] = {"stage": "over", "end": "nowhere"}
		return
	var t: Dictionary = w.s.setts[st.wall]
	var foe: int = w.s.setts[st.fair].home
	var q := {"stage": "called", "sid": t.id, "atk": foe, "def": t.owner}
	w.s["eight"] = q
	if t.owner != t.home: # it has fallen already. Those who lost it would like it back, and she is in a cellar
		w.petition(t.home, "attack", t.id, 14.0)
		return _over(w, "fallen")
	if not w.at_war(foe, t.owner) or w.nation(foe).has("fallen") or _free(w, foe, t.id, 160.0).is_empty() and Siege.crew(w, t).is_empty(): # then it is whoever else would like to have it
		var others: Array = w.s.nations.filter(func(n): return n.id != t.owner and w.at_war(n.id, t.owner) and not n.has("fallen"))
		var able: Array = others.filter(func(n): return not _free(w, n.id, t.id, 160.0).is_empty())
		if others.is_empty(): return _over(w, "peace")
		if not able.is_empty(): q.atk = able[0].id
		elif not w.at_war(foe, t.owner): q.atk = others[0].id
	w.petition(q.atk, "attack", t.id, 14.0)
	w.log_event("story", "In %s they are counting sacks. Somebody over the water has been buying rope." % t.name, {"sid": t.id})
	_coming(w, q)

static func _coming(w: World, q: Dictionary) -> void:
	var t := wall(w)
	if t.owner != q.def: return _over(w, "fallen")
	var crew := Siege.crew(w, t)
	if not crew.is_empty() and w.at_war(Siege.leader(crew).nation, t.owner): return begin(w, Siege.leader(crew))
	if _day(w) >= LATE: return _over(w, "quiet")
	var a := host(w)
	if not a.is_empty() and a.target == t.id and a.order == "attack" and a.state in ["muster", "march", "fight"]: return
	if t.battle >= 0 or fmod(w.s.hour, 6.0) >= 1.0 and q.has("host"): return
	var some := _free(w, q.atk, t.id, 260.0 if _day(w) < CALL + 2.0 else 160.0)
	if some.is_empty(): return
	q["host"] = some[0].id
	_send(w, some[0], "attack", t.id)
	some[0].until = w.s.hour + 14.0 # they have been told to be quick
static func _send(w: World, a: Dictionary, kind: String, sid: int) -> void: # by the drove road, stopping for nobody
	var path := road(w, a.loc, sid)
	if path.is_empty() and a.loc != sid: return
	w._idle(a, 0.0)
	a.merge({"order": kind, "target": sid, "path": path if not path.is_empty() else [sid], "state": "muster", "waited": 0.0, "until": w.s.hour + 10.0, "known": a.nation == w.s.player_nation}, true)
	a["errand"] = sid # and no commander looks at the map again on the way
	a.erase("road_leg")
static func road(w: World, from: int, to: int) -> Array: # the shortest, whosever villages it goes past
	var far := {from: 0.0}
	var prev := {}
	var open := [from]
	while not open.is_empty():
		var k := 0
		for i in open.size(): if far[open[i]] < far[open[k]]: k = i
		var cur: int = open.pop_at(k)
		if cur == to: break
		for n in w.links[cur]:
			var d: float = far[cur] + w.s.setts[cur].pos.distance_to(w.s.setts[n].pos) * Country.toll(w, cur, n, false)
			if d >= far.get(n, INF): continue
			far[n] = d
			prev[n] = cur
			if not n in open: open.append(n)
	var out := []
	var c := to
	while prev.has(c):
		out.push_front(c)
		c = prev[c]
	return out
static func _free(w: World, nat: int, sid: int, least: float) -> Array: # hosts with nothing better to do that could walk there, the best of them first
	var out := []
	for a in w.s.armies:
		if a.nation != nat or a.get("patrol", false) or not a.state in ["idle", "muster"] or a.men < least or a.supply < 30.0 or Letter.bound(a): continue
		var path := road(w, a.loc, sid)
		if path.is_empty() and a.loc != sid or walk(w, a, path) > 70.0: continue
		out.append([a, a.men - walk(w, a, path) * 6.0])
	out.sort_custom(func(x, y): return x[1] > y[1])
	return out.map(func(x): return x[0])
static func walk(w: World, a: Dictionary, path: Array) -> float: # hours
	var d := 0.0
	var from: int = a.loc
	for to in path:
		d += w.s.setts[from].pos.distance_to(w.s.setts[to].pos) * Country.toll(w, from, to, false)
		from = to
	return d / (World.SPEED * w.pace())

static func begin(w: World, a: Dictionary) -> void: # the tents are up
	var q := rec(w)
	var t := wall(w)
	q.stage = "ring"
	q.atk = a.nation
	q["host"] = a.id
	q["day"] = maxi(int(w.s.hour / 24.0), FIRST - int(w.s.get("born", 0.0)))
	q["date"] = (q.day + 7) * 24.0 + 6.0
	if not a.has("companies"): Companies.raise(w, a)
	var fair: int = People.stage(w).fair
	var big: Array = Companies.biggest(a, 6).filter(func(c): return c.at != Companies.NONE)
	q["at"] = fair if big.any(func(c): return c.at == fair) else big[0].at if not big.is_empty() else Companies.NONE
	Siege.fort(w, t).flaw = "hinge"
	Tale.mark(w, "eight_began")
	w.log_event("siege", "There are tents all round %s. The army has promised to be there on the eighth day, and somebody has painted it on the inside of the gate: %s." % [t.name, date_words(w)], {"sid": t.id, "nation": a.nation})
	News.add(w, "story", "They are camped round %s, and there is a date painted on the gate. The whole country has started to count." % t.name, t.pos, {"sid": t.id})

static func _ring(w: World, q: Dictionary) -> void:
	var t := wall(w)
	if t.owner != q.def: return _over(w, "fell")
	var crew := Siege.crew(w, t)
	if crew.is_empty():
		var a := host(w)
		if not a.is_empty() and a.state == "fight" and a.get("resume", [""])[0] == "siege" or w.s.battles.any(func(b): return b.get("relief", -1) == t.id): return # they have their hands full
		return _over(w, "relieved")
	if not crew.any(func(a): return a.id == q.host): q.host = Siege.leader(crew).id
	if w.s.hour < q.date and t.has("siege"):
		t.siege.will = maxf(t.siege.will, 0.45) # it says so on the gate
		t.siege.terms = {}
		for a in crew: a.until = maxf(a.until, minf(w.s.hour + 6.0, q.date + 6.0))
	_relief(w, q, t)
	if not q.has("door") and w.s.hour >= door_hour(w) + 1.3 and not q.get("busy", false): door(w, "back" if q.get("told", false) else "shut", "berta")
	if w.s.hour >= q.date + 30.0 and not q.has("late"): # and nobody has come
		q["late"] = true
		if t.has("siege"): t.siege.will = maxf(t.siege.will - 0.25, 0.1)
		w.log_event("siege", "It is the day after the day on the gate of %s. Nobody has painted it out." % t.name, {"sid": t.id})
		_over(w, "late")

static func _relief(w: World, q: Dictionary, t: Dictionary) -> void: # they said that they would be there
	if q.has("sent") or w.s.hour < (q.day + 1) * 24.0: return
	var some := _free(w, q.def, t.id, 300.0)
	if some.is_empty():
		if not q.has("asked") and w.s.hour > (q.day + 4) * 24.0:
			q["asked"] = true
			w.petition(q.def, "defend", t.id, 12.0)
		return
	var due := false
	for a in some.filter(func(x): return not x.id in q.get("going", [])).slice(0, 2 - q.get("going", []).size()): # two, if they can be spared
		if w.s.hour < q.date - walk(w, a, road(w, a.loc, t.id)) * 1.35 - 13.0: continue
		_send(w, a, "defend", t.id)
		q.get_or_add("going", []).append(a.id)
		due = true
	if due and q.going.size() >= 2 or w.s.hour > q.date - 10.0: q["sent"] = w.s.hour

# ---------------------------------------------------------------- the door
## how: shut (it takes eleven minutes), taken (they put them down), opened (they are told to go home), back (they turned round by themselves), broke (somebody said to go on).
static func door(w: World, how: String, by: String) -> void:
	var q := rec(w)
	if q.has("door") or not q.has("sid"): return
	q["door"] = how
	q["by"] = by
	q["busy"] = false
	var t := wall(w)
	var a := host(w)
	var gate := south(t) * 2
	var n := 0.0
	if not a.is_empty() and how in ["shut", "taken", "broke"]:
		n = minf(BAND if how != "broke" else 32, a.men * 0.4)
		a.men -= n
		Companies.settle(w, a, n if how != "taken" else 0.0, {q.at: 9.0}, "at the south gate of %s" % t.name)
	q["n"] = n
	if t.has("siege"):
		var g: Dictionary = t.siege
		g.will = clampf(g.will + {"shut": 0.2, "broke": 0.2, "taken": 0.06, "opened": -0.06, "back": 0.0}[how], 0.0, 1.0)
		if how == "taken": t.fort.walls[g.front] = maxf(t.fort.walls[g.front] - 0.35, 0.36) # it stood empty for a quarter of an hour
	for k in ["tam_dead"] if how in ["shut", "broke"] else ["tam_held"] if how == "taken" else ["tam_sent"] if how == "opened" else ["tam_back"]: People.mark(w, k)
	Tale.mark(w, "eight_door")
	People.mark(w, "door_" + by)
	if by == "you": Turns.note(w, "door", how, {"nat": q.atk, "foe": q.at, "a": t.id, "n": roundi(n)}) # people tell each other who it was
	var here := People.rec(w, "tam")
	if not here.has("none"):
		if how in ["shut", "broke"]: here.state = "dead"
		if how == "taken": here.sid = t.id
	if by == "berta" and how == "shut": People.remember(w, "berta", "was not at the door", 0.0, false)
	match how:
		"shut", "broke":
			Posts.scar(w, t, gate, "There is a stone in the passage. People put a hand on it, going by. It is quite smooth already.")
			for c in w.s.counties.size(): if c == t.county: Sleep.stir(w, c, -0.12)
			w.log_event("siege", "%s of the %s got in through the south gate of %s, before it was light. They did not get out." % [Companies.count(roundi(n), true), w.nation(q.atk).adj, t.name], {"sid": t.id})
		"taken":
			Posts.scar(w, t, gate, "The hinge is new, and much too big. One of the prisoners made it. He said that he could not bear it any longer.")
			w.log_event("siege", "%s of the %s are sitting in the temple at %s, eating soup. They came in by the south gate, and nobody was behind them." % [Companies.count(roundi(n), true), w.nation(q.atk).adj, t.name], {"sid": t.id})
		"opened":
			Posts.scar(w, t, gate, "\"To open it,\" they say here, when somebody has done something stupid that turned out well. There is a new hinge. It is much too big.")
			w.log_event("siege", "Before it was light somebody opened the south gate of %s, from the inside, and sent forty-one of the enemy home. The council would like a word." % t.name, {"sid": t.id})
		"back":
			Posts.scar(w, t, gate, "The hinge is new, and much too big. The old one had been oiled, by somebody lying on his stomach. Nobody here had done it.")
			w.log_event("siege", "Somebody had both hands on the south gate of %s last night, and then thought better of it. It has been oiled." % t.name, {"sid": t.id})

static func _over(w: World, how: String) -> void:
	var q := rec(w)
	q.stage = "over"
	q["end"] = how
	for a in w.s.armies: a.erase("errand")
	Tale.mark(w, "eight_over")
	Tale.mark(w, "eight_" + how)
	for x in Story.all(): # whatever was still going to be said there is not going to be
		if x.has("eight") and not Story.at(w, x.id).get("state", "") in ["done", "missed"] and not Story.at(w, x.id).get("on", false):
			Tale.rec(w).get_or_add("occ", {})[x.id] = {"state": "missed", "pos": Vector2.INF, "sid": -1, "h": w.s.hour}
	if not q.has("sid"): return
	var t := wall(w)
	match how:
		"relieved":
			w.log_event("siege", "There is nobody outside %s any more. Somebody has gone up the ladder with the paint, and has written *thank you* under the date." % t.name, {"sid": t.id, "good": true})
			t["mood"] = minf(t.get("mood", 0.5) + 0.1, 1.0)
			if q.get("over", "") == "burned": Posts.scar(w, t, south(t) * 2 + 1, "They have built Overwater again, with a wall of its own. The street that goes through it is called Five Bells.")
			elif q.get("over", "") == "held": Posts.scar(w, t, south(t) * 2 + 1, "Overwater held. They have kept the barricade. It is mostly doors, and people grow beans up it.")
		"quiet": w.log_event("story", "%s has been ready for eight days, with a date on its gate. Nobody has come at all. They are a little offended." % t.name, {"sid": t.id})

static func _thaw(w: World, q: Dictionary) -> void: # they are exchanged, and nobody on either side is quite as pleased as they expected
	q["home"] = true
	var a := host(w)
	if not a.is_empty() and a.state != "fight":
		a.men += q.n
		Companies.settle(w, a)
	var here := People.rec(w, "tam")
	if not here.has("none"): here.sid = People.stage(w).fair
	People.mark(w, "tam_home")
	w.log_event("story", "The forty-one from the south gate of %s have been exchanged, at the thaw. Several of them have promised to write. One has left a set of plans." % wall(w).name, {"sid": q.sid})

static func overwater(w: World, how: String) -> void: # sixty houses, up against the ditch
	var q := rec(w)
	var t := wall(w)
	if q.has("over") or not t.has("siege"): return
	q["over"] = how
	t.siege.get_or_add("ask", {"n": 0, "next": w.s.hour + 20.0, "now": "", "since": 0.0, "seen": [], "said": []}).seen.append("skirts") # nobody will be asked twice
	var f: Dictionary = t.fort
	match how:
		"burned":
			f.walls[t.siege.front] = minf(f.walls[t.siege.front] + 0.12, 1.0)
			t["mood"] = maxf(t.get("mood", 0.5) - 0.08, 0.0)
			w.log_event("siege", "They have burned Overwater, the sixty houses outside %s, so that nobody can sleep in them. The beds were got out first." % t.name, {"sid": t.id})
		"held":
			t.garrison += 14.0
			t.siege.will = minf(t.siege.will + 0.05, 1.0)
			w.log_event("siege", "Overwater means to stay where it is. There is a barricade across it, made of doors." , {"sid": t.id})
		"left":
			t["mood"] = minf(t.get("mood", 0.5) + 0.04, 1.0)
			t.food = maxf(t.food - 0.05 * Logistics.STORAGE[t.type], 0.0)

static func arrange(w: World) -> Dictionary: # for tests: they are there this evening
	var st := People.stage(w)
	var t: Dictionary = w.s.setts[st.wall]
	var foe: int = w.s.setts[st.fair].home
	for a in w.s.armies: if a.target == t.id: w._idle(a, 90.0)
	if t.battle >= 0: w.end_battle(w.battle(t.battle), false)
	if t.owner != t.home: w.set_owner(t.id, t.home)
	t.garrison = maxf(t.garrison, 260.0)
	t.food = maxf(t.food, Logistics.STORAGE[t.type] * 0.8)
	w.s.truces.erase(Realms.pair(foe, t.owner))
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == foe and not x.get("patrol", false) and x.state != "fight").reduce(func(x, y): return y if y.men > x.men else x)
	a.merge({"men": maxf(a.men, 900.0), "target": t.id, "order": "attack", "state": "siege", "loc": st.fair, "path": [], "pos": t.pos + World.camp_offset(t), "until": w.s.hour + 6.0, "supply": 95.0}, true)
	Siege.open(w, t)
	w.s["eight"] = {"stage": "called", "sid": t.id, "atk": foe, "def": t.owner}
	begin(w, a)
	return rec(w)
