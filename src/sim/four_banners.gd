class_name FourBanners extends RefCounted
## The second autumn. Realms that have agreed about nothing for a century agree about one woman, and camp round the best-run town in the country. They are real hosts. First come
## those who are at war with the realm that the town is in, and where there are not enough of those, a neighbour or two signs as well: about this one town, and nowhere else. The
## paper says that they do not fight each other while they are there, that they share the wagons, and that nobody storms before the day they have all put their names to. After
## Names Night everybody is too tired to lift anything, and they sit there until somebody puts out a table. Then whoever only signed for the town is at peace again.
## world.s.banners = {stage: called | ring | over, end, sid, def, foes: [nations], signed: {nation: the truce there was}, hosts: [armies], league: [pairs], day, bread, carts, idea}
const YEAR := 96.0
const CALL := YEAR + 52.4
const NEAREST := YEAR + 56.0      # the tents are not counted before this
const LATE := YEAR + 65.0
const HOLD := YEAR + 68.25        # nobody goes in before this: it is in the agreement
const TIRED := YEAR + 72.0
const TABLE := YEAR + 84.4        # and in the morning they go home
const MOST := 4
const ENOUGH := 2400.0            # people, all together
const FEW := 3                    # with ten realms on the map there are never fewer than this. "Always" is a long word, and there are usually three

static func rec(w: World) -> Dictionary: return w.s.get("banners", {})
static func stage(w: World) -> String: return rec(w).get("stage", "")
static func town(w: World) -> Dictionary: return w.s.setts[rec(w).sid] if rec(w).has("sid") else {}
static func _day(w: World) -> float: return Story.now(w)
static func many(w: World) -> int: return maxi(Siege.crew(w, town(w)).map(func(a): return a.nation).reduce(func(a, n): return a if n in a else a + [n], []).size(), 1) if stage(w) == "ring" else 0

# ---------------------------------------------------------------- what others have to know about it
static func spared(w: World) -> int: # she has only been there since the spring, and it is all anybody can talk about. They will do it together or not at all
	if not Tale.on(w) or w.s.has("banners") or _day(w) < YEAR or _day(w) >= CALL or not Tale.rec(w).has("good"): return -1
	return Tale.rec(w).good
static func binds(w: World, a: int, b: int) -> bool: # nobody goes home by himself, and nobody signs anything with her before it is over
	var q := rec(w)
	if not q.get("stage", "") in ["called", "ring"]: return false
	return a == q.def and b in q.foes or b == q.def and a in q.foes
static func apart(w: World, nat: int) -> Array: # those with whom this realm is only at war about the one town
	var q := rec(w)
	if not q.has("signed") or q.signed.is_empty(): return []
	return q.signed.keys() if nat == q.def else [q.def] if q.signed.has(nat) else []
static func eats(w: World, a: Dictionary) -> float: return 0.5 if stage(w) == "ring" and a.target == rec(w).sid and a.state == "siege" else 1.0 # page six
static func still(w: World, p: Vector2) -> bool: # nobody draws anything over a cart of turnips, or once they have all sat down
	if stage(w) != "ring" or town(w).pos.distance_to(p) > World.radius(town(w)) + 320.0: return false
	return _day(w) >= TIRED or Story.at(w, "turnips").get("state", "") == "open" and w.s.hour - floorf(w.s.hour / 24.0) * 24.0 < 14.0
static func holds(w: World) -> bool: return stage(w) == "ring" and (_day(w) < HOLD or _day(w) >= TIRED)
static func waits(w: World, a: Dictionary) -> bool: return a.target == rec(w).get("sid", -9) and holds(w)
static func may(w: World, what: String) -> bool:
	var q := rec(w)
	var me: int = w.s.player_nation
	match what:
		"four_ring": return stage(w) == "ring"
		"four_many": return many(w) > 1
		"four_wall_ok": return q.has("sid") and (me < 0 or not w.at_war(me, w.s.setts[q.sid].owner))
		"four_camp_ok": return q.has("sid") and (me < 0 or not q.foes.any(func(n): return w.at_war(me, n)))
	return false
static func facts(w: World) -> Dictionary:
	var q := rec(w)
	return {"banners": q.get("stage", ""), "banners_end": q.get("end", ""), "banners_n": many(w), "bread": q.get("bread", ""), "carts": q.get("carts", ""), "idea": q.get("idea", ""), "parted": q.has("parted")}
static func names(w: World) -> Dictionary:
	return {"banners_n": ["no", "one", "two", "three", "four", "five"][clampi(many(w), 0, 5)]} if rec(w).has("sid") else {}
static func spot(w: World, what: String) -> Dictionary:
	var t := town(w)
	if t.is_empty(): return {}
	var way: Vector2 = World.camp_offset(t).normalized()
	match what:
		"four_camp":
			var list := Siege.crew(w, t)
			if list.is_empty(): return {}
			var a := Siege.leader(list)
			return {"pos": a.pos + (a.pos - t.pos).normalized().orthogonal() * 24.0, "sid": -1}
		"four_road": # just outside the gate that is nearest to the tents
			var g: Vector2 = range(4).map(func(i): return People.gate_at(t, i)).reduce(func(a, b): return b if (b - t.pos).normalized().dot(way) > (a - t.pos).normalized().dot(way) else a)
			return {"pos": g + (g - t.pos).normalized() * 34.0, "sid": -1}
	return {}

# ---------------------------------------------------------------- hour by hour
static func tick(w: World) -> void:
	if not Tale.on(w): return
	var q := rec(w)
	if q.is_empty():
		if _day(w) < CALL: return
		if _day(w) > LATE: w.s["banners"] = {"stage": "over", "end": "never", "foes": []}
		else: _call(w)
		return
	match q.stage:
		"called": _coming(w, q)
		"ring": _ring(w, q)

static func _call(w: World) -> void:
	var t := Story.good(w)
	var q := {"stage": "called", "sid": t.id, "def": t.owner, "foes": [], "signed": {}, "hosts": [], "league": []}
	w.s["banners"] = q
	var foes: Array = Realms.living(w).filter(func(n): return n.id != t.owner and w.at_war(n.id, t.owner)).map(func(n): return n.id)
	foes.sort_custom(func(a, b): return _men(w, a) > _men(w, b))
	q.foes = foes.slice(0, MOST)
	if Crowns.on(w):
		var more: Array = Realms.living(w).filter(func(n): return n.id != t.owner and not n.id in q.foes and not EightDays._free(w, n.id, t.id, 200.0).is_empty()).map(func(n): return n.id)
		more.sort_custom(func(a, b): return _near(w, a, t) < _near(w, b, t))
		for n in more.slice(0, maxi(FEW - q.foes.size(), 0)): # they want the whole of it in writing first
			q.signed[n] = w.s.truces.get(Realms.pair(n, t.owner), INF)
			w.s.truces.erase(Realms.pair(n, t.owner))
			q.foes.append(n)
	if q.foes.is_empty(): return _over(w, "peace")
	w.log_event("story", "Letters have gone round about %s. The last time that these realms agreed about anything, it was a kind of cheese." % t.name if q.foes.size() > 1 else "A letter has gone out about %s. It says that enough is enough. It does not say of what." % t.name, {"sid": t.id})
	_coming(w, q)
static func _men(w: World, nat: int) -> float: return w.s.armies.reduce(func(s, a): return s + (a.men if a.nation == nat else 0.0), 0.0)

static func _near(w: World, nat: int, t: Dictionary) -> float: return w.s.setts.reduce(func(d, x): return minf(d, x.pos.distance_to(t.pos)) if x.owner == nat else d, INF)

static func _shake(w: World, q: Dictionary) -> void: # they do not have to like each other. They have to camp in the same field
	for i in q.foes.size():
		for k in range(i + 1, q.foes.size()):
			var a: int = q.foes[i]
			var b: int = q.foes[k]
			if not w.at_war(a, b) or w.s.battles.any(func(x): return a in w.parties(x) and b in w.parties(x)): continue
			w.s.truces[Realms.pair(a, b)] = INF
			q.league.append(Realms.pair(a, b))

static func _coming(w: World, q: Dictionary) -> void:
	var t := town(w)
	if t.owner != q.def: return _over(w, "fell")
	q.foes = q.foes.filter(func(n): return w.at_war(n, q.def) and not w.nation(n).has("fallen"))
	if q.foes.is_empty(): return _over(w, "peace")
	_shake(w, q)
	if _day(w) >= NEAREST and not Siege.crew(w, t).is_empty(): return begin(w)
	var some: Array = w.s.armies.filter(func(a): return a.id in q.hosts and a.target == t.id and a.order == "attack")
	if _day(w) >= LATE and some.is_empty(): return _over(w, "quiet")
	if t.battle < 0: _send(w, q, t)
static func _send(w: World, q: Dictionary, t: Dictionary) -> void: # one from each
	if fmod(w.s.hour, 6.0) >= 1.0 or _day(w) > LATE: return
	for n in q.foes:
		var gone: Array = w.s.armies.filter(func(a): return a.target == t.id and a.order == "attack" and a.nation in q.foes)
		var mine: int = gone.filter(func(a): return a.nation == n).size()
		if mine > 1 or mine == 1 and (gone.reduce(func(s, a): return s + a.men, 0.0) > ENOUGH or gone.size() < q.foes.size()): continue # a second one, if there are not enough of them altogether
		var some: Array = EightDays._free(w, n, t.id, 200.0)
		if some.is_empty(): continue
		EightDays._send(w, some[0], "attack", t.id)
		some[0].until = w.s.hour + 14.0
		q.hosts.append(some[0].id)

static func begin(w: World) -> void:
	var q := rec(w)
	var t := town(w)
	q.stage = "ring"
	var again: bool = q.has("day")
	if not again: q["day"] = int(w.s.hour / 24.0)
	for a in Siege.crew(w, t):
		if not a.nation in q.foes: q.foes.append(a.nation)
		if not a.id in q.hosts: q.hosts.append(a.id)
		if not a.has("companies"): Companies.raise(w, a)
	Tale.mark(w, "four_began")
	if again: return
	var n := many(w)
	News.add(w, "story", ("There are %s banners outside %s, and they are not fighting each other. People have walked out from the villages to look at it." % [["no", "one", "two", "three", "four", "five"][mini(n, 5)], t.name]) if n > 1 else "They are camped round %s, and more of them come every day. She has sent somebody out to ask whether they have enough blankets." % t.name, t.pos, {"sid": t.id})

static func _ring(w: World, q: Dictionary) -> void:
	var t := town(w)
	if t.owner != q.def: return _over(w, "fell")
	var crew := Siege.crew(w, t)
	if crew.is_empty():
		if w.s.armies.any(func(a): return a.id in q.hosts and a.state == "fight" and a.get("resume", [""])[0] == "siege") or t.battle >= 0 or w.s.battles.any(func(b): return b.get("relief", -1) == t.id):
			return
		if _day(w) < HOLD - 5.0: # driven off. There are more of them, and it is all in writing
			q.stage = "called"
			return
		return _over(w, "relieved")
	_shake(w, q)
	if _day(w) < HOLD - 4.0: _send(w, q, t) # there are always some who come late
	if holds(w) and t.has("siege"):
		t.siege.will = maxf(t.siege.will, 0.45)
		t.siege.terms = {}
	if _day(w) >= TIRED and not q.has("tired"):
		q["tired"] = true
		w.log_event("siege", "Nobody has shot at anybody at %s since Names Night. Nobody has said anything about it, in case it starts again." % t.name, {"sid": t.id})
	if _day(w) >= TABLE:
		for a in crew: w._retreat(a)
		w.log_event("siege", "They have taken the tents down outside %s. Nobody ordered it. One of the towers is still there, because it does not fit under the trees." % t.name, {"sid": t.id, "good": true})
		_over(w, "table")

static func _over(w: World, how: String) -> void:
	var q := rec(w)
	q.stage = "over"
	q["end"] = how
	for a in w.s.armies: if a.id in q.get("hosts", []): a.erase("errand")
	for k in q.get("league", []): w.s.truces.erase(k) # and they remember what it was that they could not stand about each other
	q["league"] = []
	for n in q.get("signed", {}): # it was only ever about the one town
		if w.at_war(n, q.def): w.s.truces[Realms.pair(n, q.def)] = q.signed[n]
	q["signed"] = {}
	Tale.mark(w, "four_over")
	if not q.has("sid"): return
	var t := town(w)
	match how:
		"fell": w.log_event("siege", "%s has been taken. They have put Isaude Carrow in a cellar. She has asked for some paper, and the cellar has been tidied." % t.name, {"sid": t.id})
		"relieved":
			w.log_event("siege", "The camps outside %s are empty. She has sent people out with soup, for anybody who was left behind." % t.name, {"sid": t.id, "good": true})
			t["mood"] = minf(t.get("mood", 0.5) + 0.08, 1.0)

# ---------------------------------------------------------------- what you do about it
static func did(w: World, what: String) -> void:
	var q := rec(w)
	if not q.has("sid"): return
	var t := town(w)
	var crew := Siege.crew(w, t)
	match what:
		"part": # they had not read each other's copies
			if crew.size() < 2 or q.has("parted"): return
			var a: Dictionary = crew.reduce(func(x, y): return y if y.men < x.men else x)
			q["parted"] = a.nation
			w._retreat(a)
			w.log_event("siege", "The %s have gone home from %s. They have remembered something that they had to do." % [w.nation(a.nation).adj, t.name], {"sid": t.id})
		"same", "wall", "bun": q["bread"] = what
		"town", "camp", "both":
			q["carts"] = what
			if what != "camp": t.food = minf(t.food + (60.0 if what == "town" else 30.0), Logistics.STORAGE[t.type])
			if what != "town": for a in crew: a.supply = minf(a.supply + (16.0 if what == "camp" else 8.0), 100.0)
			if what == "both": w.log_event("siege", "Nobody shoots at %s between eight and nine in the morning. It is because of the turnips." % t.name, {"sid": t.id})
		"doors": q["idea"] = "you"

static func arrange(w: World, n := MOST) -> Dictionary: # for tests: they are there this evening
	var t := Story.good(w)
	if t.battle >= 0: w.end_battle(w.battle(t.battle), false)
	t.food = Logistics.STORAGE[t.type]
	t.garrison = maxf(t.garrison, 300.0)
	var foes: Array = Realms.living(w).filter(func(x): return x.id != t.owner).map(func(x): return x.id).slice(0, n)
	w.s["banners"] = {"stage": "called", "sid": t.id, "def": t.owner, "foes": foes, "signed": {}, "hosts": [], "league": []}
	for i in foes.size():
		w.s.truces.erase(Realms.pair(foes[i], t.owner))
		var a: Dictionary = w.s.armies.filter(func(x): return x.nation == foes[i] and not x.get("patrol", false) and x.state != "fight").reduce(func(x, y): return y if y.men > x.men else x)
		a.merge({"men": maxf(a.men, 500.0), "target": t.id, "order": "attack", "state": "siege", "loc": t.id, "path": [], "pos": t.pos + World.camp_offset(t).rotated(0.35 * i), "until": w.s.hour + 6.0, "supply": 95.0, "errand": t.id}, true)
	_shake(w, rec(w))
	Siege.open(w, t)
	begin(w)
	return rec(w)
