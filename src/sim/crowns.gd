class_name Crowns extends RefCounted
## A country with more than three realms in it. They are not equal and are not meant to be: some hold five counties, one holds a schoolroom. Most of them are at peace
## most of the time. There are never more than three wars of anybody's own choosing at once, a realm that grows too large finds the others in a league against it, and each
## of them does something for the whole country that stops when it falls.
## world.s.many = {pair: {since, why, how}} the wars now being fought. how: "own", "league" or "line".
## world.s.lines = {nation: {sid, held}} the one place each has said nobody new may hold. world.s.lost = {kind: hour}. nation.kind = its id in content/realms.json
const WARS := 3              # quarrels at once, not counting those who come in against somebody
const WARS_EACH := 2
const ALARM := 1.22          # this many times the largest share that anybody began with
const REST := 26.0           # days before two who have signed will look at each other again
const TRUCE := [22, 40]
const LEAGUE := 3

static func on(w: World) -> bool: return w.s.has("many")
static func book() -> Dictionary: return Content.file("realms")
static func about(w: World, nat: int) -> Dictionary: return book().realms.get(w.nation(nat).get("kind", ""), {}) if nat >= 0 and nat < w.s.nations.size() else {}
static func way(w: World, nat: int, k: String, plain := 1.0) -> float: # how this realm differs from an ordinary one
	if not on(w): return plain
	var day: int = w.nation(nat).get("day", 0) if k in ["garrison", "siege"] and nat >= 0 and nat < w.s.nations.size() else 0 # the day on which it became a better country, or a worse one
	return about(w, nat).get("ways", {}).get(k, plain) * (1.0 + 0.08 * day * (1.0 if k == "garrison" else 0.5))
static func lost(w: World, kind: String) -> bool: return w.s.get("lost", {}).has(kind)
static func by_kind(w: World, kind: String) -> Dictionary: # the realm of this kind while it stands, or {}
	for n in w.s.nations: if n.get("kind", "") == kind and not n.has("fallen"): return n
	return {}
## Which realm built its capital here, "" if none did. What it put up stays, whoever sits in it afterwards and wherever the court has gone since.
static func built(w: World, t: Dictionary) -> String:
	if not w.s.has("crowned"):
		w.s["crowned"] = true
		for n in w.s.nations: if n.get("kind", "") != "" and n.has("capital"):
			var c: Dictionary = w.s.setts[n.capital]
			if c.type == 2 and not c.has("crown"): c["crown"] = n.kind
	return t.get("crown", "")
static func leader(w: World, nat: int) -> String: return about(w, nat).get("leader", w.nation(nat).marshal)

## Which realms this country has. Valmere and Drakhan are in every one.
static func drawn(seed_: int, count: int) -> Array:
	var all: Array = book().order.duplicate()
	if count >= all.size(): return all
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_, "crowns", count])
	var rest: Array = all.slice(2)
	while rest.size() > count - 2: rest.remove_at(r.randi() % rest.size())
	return all.slice(0, 2) + rest

static func nations(w: World, count: int) -> void:
	w.s["many"] = {}
	for k in drawn(w.s.seed, count):
		var kind: Dictionary = book().realms[k]
		var id: int = w.s.nations.size()
		var r := hash([w.s.seed, id, "marshal"])
		w.s.nations.append({"id": id, "kind": k, "name": kind.name, "adj": kind.adj, "riders": kind.riders, "color": Color(kind.color[0], kind.color[1], kind.color[2]), "think": 0.0,
			"marshal": "%s %s" % [World._FIRST[posmod(r, World._FIRST.size())], World._LAST[posmod(r / 64, World._LAST.size())]]})

# ---------------------------------------------------------------- the first borders
static func quotas(w: World) -> Array: # how many counties each is to have
	var want: Array = w.s.nations.map(func(n): return float(book().realms[n.kind].counties))
	var sum: float = want.reduce(func(a, b): return a + b, 0.0)
	var left: int = w.s.counties.size()
	var out := []
	for x in want:
		out.append(maxi(floori(x * w.s.counties.size() / sum), 1))
		left -= out.back()
	while left != 0: # the odd ones go to whoever is furthest from what they ought to have
		var best := 0
		for i in out.size():
			var gap: float = (want[i] * w.s.counties.size() / sum - out[i]) * signf(left)
			var top: float = (want[best] * w.s.counties.size() / sum - out[best]) * signf(left)
			if gap > top and (left > 0 or out[i] > 1): best = i
		out[best] += signi(left)
		left -= signi(left)
	return out

static func _city(w: World, cid: int) -> bool: return Realms._worth(w, cid) > 10.0

## Sets every county's `home`. The big ones grow from corners far apart, and the small ones are fitted where they belong: Skerry on the coast, the rest where there is a city.
static func divide(w: World) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([w.s.seed, "ten", w.s.nations.size()])
	var near := Realms._neighbours(w.s.counties.map(func(c): return c.pos))
	var quota := quotas(w)
	var shore: Array = range(w.s.counties.size()).map(func(i): return _shoreward(w, i))
	var best := {}
	for turn in 220:
		var t := _deal(w, near, quota, dice, shore)
		if best.is_empty() or t.score > best.score: best = t
	for c in w.s.counties: c.home = best.map[c.id]
	w.s["began"] = quota.max() / float(w.s.counties.size())
	for n in w.s.nations: n["counties"] = quota[n.id]

static func _wet(w: World, p: Vector2) -> bool: return w.land.raw(p.x, p.y) < -1.5 or absf(p.x) > w.land.hx - 8.0 or absf(p.y) > w.land.hz - 8.0
static func _shoreward(w: World, cid: int) -> float: # how much of what lies round it is sea
	var n := 0.0
	for i in 32: if _wet(w, w.s.counties[cid].pos + Vector2.from_angle(TAU * i / 16.0) * (700.0 + 500.0 * (i / 16)) * w.land.scale): n += 1.0 / 32.0
	return n

static func _deal(w: World, near: Array, quota: Array, dice: RandomNumberGenerator, shore: Array) -> Dictionary:
	var n := quota.size()
	var many: int = w.s.counties.size()
	var map := []
	map.resize(many)
	map.fill(-1)
	var order := range(n)
	order.sort_custom(func(a, b): return quota[a] > quota[b])
	for i in order: # where each begins
		var pick := -1
		var top := -INF
		for c in many:
			if map[c] >= 0 or not _city(w, c): continue
			var far := 9000.0
			for d in many: if map[d] >= 0: far = minf(far, w.s.counties[c].pos.distance_to(w.s.counties[d].pos))
			var sc: float = far / w.land.hx * (1.0 if quota[i] > 2 else 0.35) + dice.randf() * 0.7
			if w.s.nations[i].kind == "skerry": sc += shore[c] * 6.0
			if sc > top:
				top = sc
				pick = c
		if pick < 0: return {"score": -INF, "map": map}
		map[pick] = i
	var held := []
	for i in n: held.append(1)
	while true: # whoever is shortest of what they were promised chooses next
		var turn := -1
		for i in n: if held[i] < quota[i] and (turn < 0 or float(held[i]) / quota[i] < float(held[turn]) / quota[turn]): turn = i
		if turn < 0: break
		var pick := -1
		var top := -INF
		for c in many:
			if map[c] >= 0 or not near[c].any(func(x): return map[x] == turn): continue
			var sc: float = near[c].filter(func(x): return map[x] == turn).size() * 1.0 + dice.randf() * 0.8
			if near[c].all(func(x): return map[x] >= 0): sc += 2.5 # leave no orphans
			if sc > top:
				top = sc
				pick = c
		if pick < 0: # hemmed in
			quota = quota.duplicate()
			quota[turn] = held[turn]
			continue
		map[pick] = turn
		held[turn] += 1
	var score := 0.0
	for c in many: if map[c] < 0: # what nobody could reach goes to a neighbour
		score -= 3.0
		var by: Array = near[c].filter(func(x): return map[x] >= 0)
		if by.is_empty(): return {"score": -INF, "map": map}
		map[c] = map[by[0]]
	var borders := {}
	for a in near.size(): for b in near[a]: if b > a and map[a] != map[b]: borders[Realms.pair(map[a], map[b])] = borders.get(Realms.pair(map[a], map[b]), 0) + 1
	for q in book().quarrels: # those with something to say to each other ought to be able to
		var a := _index(w, q.of[0])
		var b := _index(w, q.of[1])
		if a >= 0 and b >= 0: score += minf(borders.get(Realms.pair(a, b), 0), 2.0) * q.worth * 0.12
	score += minf(borders.get(Vector2i(0, 1), 0), 4.0) * 0.8
	for i in n: score += 0.15 * minf(borders.keys().filter(func(k): return i in [k.x, k.y]).size(), 4)
	return {"score": score, "map": map}
static func _index(w: World, kind: String) -> int:
	for n in w.s.nations: if n.get("kind", "") == kind: return n.id
	return -1

static func hosts(w: World, nat: int) -> int: # field hosts at the start
	var n: Dictionary = w.nation(nat)
	return roundi(float(about(w, nat).hosts) * minf(n.counties / float(about(w, nat).counties), 1.6))

# ---------------------------------------------------------------- who is fighting whom
static func crowned(w: World) -> Array: return Realms.living(w).filter(func(n): return n.has("kind"))
static func fights(w: World, nat: int) -> int: # wars it is in
	var k := 0
	for n in Realms.living(w): if w.at_war(n.id, nat): k += 1
	return k
static func touch(w: World, a: int, b: int) -> int: # roads that lead from one into the other
	var k := 0
	for t in w.s.setts: if t.owner == a: for x in w.links[t.id]: if w.s.setts[x].owner == b: k += 1
	if by_sea(w, a) or by_sea(w, b):
		var ports := {}
		for sid in beaches(w): ports[w.s.setts[sid].owner] = ports.get(w.s.setts[sid].owner, 0) + 1
		if ports.has(a) and ports.has(b): k += mini(ports[a], ports[b])
	return k
static func own_wars(w: World) -> int: return w.s.many.values().filter(func(q): return q.how == "own").size()

static func peace(w: World) -> void: # everybody, with everybody, until somebody breaks it
	w.s.many = {}
	for a in Realms.living(w): for b in Realms.living(w): if a.id < b.id: w.s.truces[Realms.pair(a.id, b.id)] = INF

## The war, as it stood in the first week of it. first: two who must be in it, because of what happened at the fair.
static func opening(w: World, first := Vector2i(-1, -1)) -> void:
	peace(w)
	if first.x < 0 and not People.stage(w).has("none"): first = Vector2i(w.s.setts[People.stage(w).fair].home, w.s.setts[People.stage(w).wall].home) # those with a river between them
	if first.x >= 0: war(w, first.x, first.y, "", "own", true)
	else: war(w, 0, 1, _why(w, 0, 1), "own", true)
	for i in WARS - 1:
		var q := _quarrel(w, 0.0)
		if not q.is_empty(): war(w, q.a, q.b, q.why, "own", true)
	for n in crowned(w): _draw_line(w, n.id)

static func war(w: World, a: int, b: int, why: String, how := "own", quiet := false) -> void:
	var k := Realms.pair(a, b)
	w.s.truces.erase(k)
	w.s.many[k] = {"since": w.s.hour, "why": why, "how": how}
	if not quiet and how == "own": w.log_event("war", "The %s has gone to war with the %s. %s" % [plain(w, a), plain(w, b), why], {"between": [a, b]})
	w.s.version += 1

static func plain(w: World, nat: int) -> String: return w.nation(nat).name.trim_prefix("The ")

static func _why(w: World, a: int, b: int) -> String:
	var ka: String = w.nation(a).get("kind", "")
	var kb: String = w.nation(b).get("kind", "")
	var all: Array = []
	for q in book().quarrels: if ka in q.of and kb in q.of: all = q.why
	if all.is_empty(): all = book().any
	var at := w.nearest_sett(w.s.setts[w.nation(a).capital].pos, func(t): return t.owner == b)
	var text: String = all[posmod(hash([w.s.seed, a, b, int(w.s.hour / 24.0)]), all.size())]
	return text.format({"a": plain(w, a), "b": plain(w, b), "place": at.get("name", "the border")})

## The two most likely to fall out next: {a, b, why}, or {}. noise: how far chance is allowed to change it.
static func _quarrel(w: World, noise := 2.0) -> Dictionary:
	var best := {}
	var top := 2.0
	var worth := {}
	for q in book().quarrels: worth[Realms.pair(_index(w, q.of[0]), _index(w, q.of[1]))] = float(q.worth)
	for a in crowned(w):
		if hosts(w, a.id) == 0 or way(w, a.id, "attack", 0.0) <= -8.0 or fights(w, a.id) >= WARS_EACH: continue
		for b in crowned(w):
			if a.id == b.id or w.at_war(a.id, b.id) or fights(w, b.id) >= WARS_EACH: continue
			if w.s.hour < w.s.get("signed", {}).get(Realms.pair(a.id, b.id), -9999.0) + REST * 24.0: continue
			var road := touch(w, a.id, b.id)
			if road == 0: continue
			var sc: float = worth.get(Realms.pair(a.id, b.id), 0.0) + minf(road, 8.0) * 0.35 + way(w, a.id, "attack", 0.0) * 0.5 - Court.tie(w, a.id, b.id).trust * 4.0 - Court.of(w, a.id).weary * 6.0
			sc -= way(w, b.id, "shy", 0.0) + (2.5 if hosts(w, b.id) == 0 else 0.0)
			if fights(w, a.id) == 0: sc += 1.5
			if w.s.player_nation in [a.id, b.id] and fights(w, w.s.player_nation) == 0: sc += 2.5 # nobody rides out to watch other people's wars
			sc += w.rng.randf() * noise if noise > 0.0 else 0.0
			if sc > top:
				top = sc
				best = {"a": a.id, "b": b.id}
	if not best.is_empty(): best["why"] = _why(w, best.a, best.b)
	return best

static func alarm(w: World) -> float: return maxf(w.s.began * ALARM, 0.24)
static func largest(w: World) -> Dictionary: return Realms.living(w).reduce(func(a, b): return a if w.share(a.id) >= w.share(b.id) else b)

static func dawn(w: World) -> void:
	for k in w.s.truces.keys(): if w.s.truces[k] <= w.s.hour: _run_out(w, k)
	for k in w.s.many.keys(): if w.s.truces.has(k) or w.nation(k.x).has("fallen") or w.nation(k.y).has("fallen"): w.s.many.erase(k) # ended some other way
	for a in Realms.living(w): for b in Realms.living(w): # a banner nobody dealt, or a truce somebody tore up
		if a.id < b.id and w.at_war(a.id, b.id) and not w.s.many.has(Vector2i(a.id, b.id)): w.s.many[Vector2i(a.id, b.id)] = {"since": w.s.hour, "why": "", "how": "line"}
	if w.s.winner >= 0 or w.s.has("peace"): return
	if w.s.has("breaks"): # two pens held it off, for eight days
		if w.s.hour < w.s.breaks.h: return
		opening(w, w.s.breaks.of)
		w.log_event("war", "The eight days are over. The %s and the %s are at war, and they are not the only ones." % [plain(w, w.s.breaks.of.x), plain(w, w.s.breaks.of.y)], {"between": [w.s.breaks.of.x, w.s.breaks.of.y]})
		w.s.erase("breaks")
	if w.s.get("fair", {}).get("stage", "") == "fair": return # it is still the last day of peace
	_seats(w)
	_go_home(w)
	_tire(w)
	_watch_lines(w)
	_league(w)
	if own_wars(w) < WARS and w.rng.randf() < 0.2:
		var q := _quarrel(w)
		if not q.is_empty(): war(w, q.a, q.b, q.why)

static func _run_out(w: World, k: Vector2i) -> void:
	if w.nation(k.x).has("fallen") or w.nation(k.y).has("fallen"):
		w.s.truces.erase(k)
		return
	w.s.truces[k] = INF
	w.s.get_or_add("signed", {})[k] = w.s.hour # it stands, for a while, out of habit
	w.log_event("court", "The truce between the %s and the %s has run out. Nobody has gone back to it." % [plain(w, k.x), plain(w, k.y)], {"between": [k.x, k.y]})

static func _tire(w: World) -> void: # wars end
	for k in w.s.many.keys():
		var q: Dictionary = w.s.many[k]
		var days: float = (w.s.hour - q.since) / 24.0
		if days < 14.0 or EightDays.binds(w, k.x, k.y): continue
		var small: bool = w.nation(k.x).has("small") or w.nation(k.y).has("small")
		var odds: float = (Court.of(w, k.x).weary + Court.of(w, k.y).weary) * 0.03 + maxf(days - 24.0, 0.0) * 0.0011 + maxf(Court.tie(w, k.x, k.y).trust - 0.4, 0.0) * 0.06
		if touch(w, k.x, k.y) == 0: odds += 0.12 # there is no road left between them to fight on
		if small: odds *= 0.5
		if w.rng.randf() > odds: continue
		make_peace(w, k, book().peace[w.rng.randi() % book().peace.size()])
static func make_peace(w: World, k: Vector2i, why: String) -> bool:
	var days := w.rng.randi_range(TRUCE[0], TRUCE[1]) * (0.6 if lost(w, "maravel") else 1.0)
	if not Realms.sign_truce(w, k.x, k.y, days): return false
	w.s.many.erase(k)
	w.s.get_or_add("signed", {})[k] = w.s.hour
	Court.recall(w, k.x, k.y, "stopped a war that neither of them had won", 0.08)
	w.s.log[0].text += " " + why
	return true

## A line is one place, in somebody else's hands, that a realm has said must stay in them.
static func _draw_line(w: World, nat: int) -> void:
	var all: Dictionary = w.s.get_or_add("lines", {})
	all.erase(nat)
	if about(w, nat).get("line", "") == "": return
	var best := {}
	var top := INF
	for t in w.s.setts:
		if t.type == 0 or t.owner == nat or w.at_war(t.owner, nat) or w.nation(t.owner).get("small", false): continue
		var d := INF
		for x in w.s.setts: if x.owner == nat: d = minf(d, x.pos.distance_to(t.pos))
		d -= 300.0 * w.land.scale * t.type
		if d < top:
			top = d
			best = t
	if not best.is_empty(): all[nat] = {"sid": best.id, "held": best.owner}
static func line(w: World, nat: int) -> String: # in their own words, or ""
	var q: Dictionary = w.s.get("lines", {}).get(nat, {})
	return about(w, nat).line.format({"place": w.s.setts[q.sid].name}) if not q.is_empty() else ""
static func _watch_lines(w: World) -> void:
	for nat in w.s.get("lines", {}).keys():
		if w.nation(nat).has("fallen"):
			w.s.lines.erase(nat)
			continue
		var q: Dictionary = w.s.lines[nat]
		var t: Dictionary = w.s.setts[q.sid]
		if t.owner == q.held: continue
		var taker: int = t.owner
		if taker != nat and not w.at_war(taker, nat) and not w.nation(q.held).has("fallen") and fights(w, nat) < WARS_EACH + 1 and t.battle < 0:
			war(w, nat, taker, "", "line")
			w.log_event("war", book().counties.line.format({"place": t.name, "a": plain(w, nat), "b": plain(w, taker)}), {"between": [nat, taker], "sid": t.id})
		_draw_line(w, nat)

static func members(w: World) -> Array: # who is in it, and against whom: [against, [nations]]
	for k in w.s.many: if w.s.many[k].how == "league":
		var top: int = w.s.many[k].against
		return [top, w.s.many.keys().filter(func(x): return w.s.many[x].how == "league" and top in [x.x, x.y]).map(func(x): return x.y if x.x == top else x.x)]
	return [-1, []]
static func _league(w: World) -> void:
	var now := members(w)
	if now[0] >= 0: # it lasts for as long as they are afraid
		if w.share(now[0]) > alarm(w) * 0.9: pass
		else:
			for x in now[1]: make_peace(w, Realms.pair(x, now[0]), "There was nothing left to be afraid of.")
			return
	var top := largest(w)
	if w.share(top.id) < alarm(w) or now[1].size() >= LEAGUE or now[0] >= 0 and now[0] != top.id: return
	for n in crowned(w):
		if n.id == top.id or w.at_war(n.id, top.id) or hosts(w, n.id) == 0 or fights(w, n.id) >= WARS_EACH or touch(w, n.id, top.id) == 0 or w.rng.randf() > 0.12: continue
		war(w, n.id, top.id, "", "league")
		w.s.many[Realms.pair(n.id, top.id)]["against"] = top.id
		w.log_event("war", book().counties.join.format({"a": plain(w, n.id), "b": plain(w, top.id)}), {"between": [n.id, top.id]})
		for m in now[1]: if w.at_war(m, n.id): make_peace(w, Realms.pair(m, n.id), "They have something larger to be afraid of.")
		return

static func status(w: World, a: int, b: int) -> String: # in a word
	if a == b: return ""
	if w.at_war(a, b): return "at war"
	var until: float = w.s.truces.get(Realms.pair(a, b), INF)
	return "at peace" if is_inf(until) else "a truce, %d more days" % ceili((until - w.s.hour) / 24.0)

# ---------------------------------------------------------------- how each goes about it
static func like(w: World, nat: int, kind: String, t: Dictionary) -> float: # what a council adds to a plan because of who it is
	if not on(w): return 0.0
	var v := way(w, nat, kind, 0.0)
	if kind == "attack":
		v -= way(w, t.owner, "shy", 0.0)
		if t.type > 0 and w.nation(t.owner).get("counties", 9) <= 2: # small realms are useful, and everybody knows for what
			var left: int = w.s.setts.filter(func(x): return x.owner == t.owner and x.type > 0).size()
			if left <= 3: v -= 12.0 - 2.0 * left
		if about(w, nat).has("sea") and coastal(w, t.id): v += 6.0
		if w.nation(nat).get("kind", "") == "dawnsee" and Almanac.weekday(w) == 7: v -= 50.0
	return v

static func beaches(w: World) -> Dictionary: # every place with a beach near enough to walk from: {sid: true}
	if w.shores.is_empty():
		for t in w.s.setts: for i in 12: for d in [250.0, 500.0, 750.0, 1000.0]:
			if not w.shores.has(t.id) and _wet(w, t.pos + Vector2.from_angle(TAU * i / 12.0) * d * w.land.scale): w.shores[t.id] = true
	return w.shores
static func coastal(w: World, sid: int) -> bool: return beaches(w).has(sid)
static func by_sea(w: World, nat: int) -> bool: return on(w) and about(w, nat).has("sea")
## Where a sea-going host can step ashore from here: every place on the coast that is its own, or an enemy's.
static func landings(w: World, from: int, nat: int) -> Array:
	if not by_sea(w, nat) or not coastal(w, from): return []
	return beaches(w).keys().filter(func(x): return x != from and (w.s.setts[x].owner == nat or w.at_war(w.s.setts[x].owner, nat)))

## Those who came by sea do not stay. Three days after they have taken a place they are gone again, and so is everything that was not nailed down.
static func _go_home(w: World) -> void:
	var n := by_kind(w, "skerry")
	if n.is_empty(): return
	for t in w.s.setts:
		if t.owner != n.id or t.home == n.id or t.battle >= 0 or t.has("siege") or w.s.hour < t.get("taken", 0.0) + 72.0 or w.links[t.id].any(func(x): return w.s.setts[x].home == n.id): continue
		var to: int = t.home if not w.nation(t.home).has("fallen") else w.nearest_sett(t.pos, func(x): return x.owner != n.id).owner
		for a in w.s.armies: if a.nation == n.id and a.loc == t.id and a.state in ["idle", "muster"]: a.supply = 100.0
		w.set_owner(t.id, to)
		t.food *= 0.4
		t.garrison = maxf(t.garrison * 0.4, 20.0)
		for a in w.s.armies: if a.nation == n.id and a.loc == t.id and a.state in ["idle", "muster"]: w._retreat(a)
		w.log_event("capture", "The Skerry boats have left %s on the morning tide, a good deal lower in the water. They left the people a barrel of herring." % t.name, {"sid": t.id, "from": n.id, "to": to})

static func stands(w: World, n: Dictionary) -> bool: # does it still have enough to be called a realm?
	var mine: Array = w.s.setts.filter(func(t): return t.owner == n.id)
	if n.has("small") or n.get("counties", 9) <= 2: return not mine.is_empty() # they have always been few
	return mine.any(func(t): return t.type > 0) and w.share(n.id) >= Realms.BREAKING / Realms.crowns(w)

## A court that has lost its city holds itself somewhere else before long. The Moots have never had one, and move when the season does.
static func _seats(w: World) -> void:
	for n in crowned(w):
		var t: Dictionary = w.s.setts[n.capital]
		var rides: bool = n.kind == "ulvar" and int(w.s.hour / 24.0) % 24 == 0
		if t.owner == n.id and not rides or t.owner != n.id and w.s.hour < t.get("taken", 0.0) + 24.0 * 6.0: continue
		var mine: Array = w.s.setts.filter(func(x): return x.owner == n.id and x.battle < 0 and not x.has("siege") and (not rides or x.id != n.capital and x.type > 0))
		if mine.is_empty(): continue
		n.capital = mine[w.rng.randi() % mine.size()].id if rides else mine.reduce(func(a, b): return b if World.weight(b) > World.weight(a) else a).id
		w.s.version += 1
		w.log_event("court", ("The Moot has struck its tents. This season it sits at %s." if rides else "The court of the " + plain(w, n.id) + " has opened its boxes at %s.") % w.s.setts[n.capital].name, {"sid": n.capital, "nation": n.id})

# ---------------------------------------------------------------- when one falls
static func fell(w: World, n: Dictionary) -> void:
	if not n.has("kind"): return
	w.s.get_or_add("lost", {})[n.kind] = w.s.hour
	for k in w.s.many.keys(): if n.id in [k.x, k.y]: w.s.many.erase(k)
	w.s.get("lines", {}).erase(n.id)
	w.log_event("lost", "What the %s did for everybody, nobody does now. %s" % [plain(w, n.id), book().realms[n.kind].lost], {"nation": n.id})
	match n.kind:
		"valmere": for t in w.s.setts: t["mood"] = maxf(t.get("mood", 0.5) - 0.1, 0.05)
		"maravel": for k in w.s.get("ties", {}): w.s.ties[k].trust = maxf(w.s.ties[k].trust - 0.12, 0.0)
static func price(w: World) -> float: return 1.35 if lost(w, "sarn") else 1.0 # what silver buys, after the last bank
static func pace(w: World, nat: int) -> float: return way(w, nat, "speed") * (0.86 if lost(w, "ulvar") else 1.0) if on(w) else 1.0
static func levy(w: World, nat: int) -> float:
	if not on(w): return 1.0
	return way(w, nat, "levy") * clampf(w.nation(nat).get("counties", 1.0) / (w.s.counties.size() / float(Realms.crowns(w))), 0.5, 2.1) * (0.85 if lost(w, "dawnsee") else 1.0)
static func wall(w: World, nat: int) -> float: return way(w, nat, "wall") * (0.93 if lost(w, "college") else 1.0) if on(w) else 1.0
static func works(w: World) -> float: return 0.8 if lost(w, "greenhold") else 1.0 # how fast anything made of timber goes up
