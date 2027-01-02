class_name Realms extends RefCounted
## Who holds what, who is at war with whom, and how a realm falls, for any number of realms.
## Plain data in World.s: `nations`, and `truces` {Vector2i(lower id, higher id): the hour it ends}. No truce means war.
const LEADER := 1.2          # this many times an even share of the land frightens the others into talking
const WILLING := 0.3         # chance each dawn that two frightened realms agree
const TRUCE_DAYS := [10, 18]
const BREAKING := 0.24       # a realm sues for peace below this much of the land, divided by how many realms began

static func crowns(w: World) -> int: return w.s.get("crowns", w.s.nations.size()) # how many realms the war began with; later banners are small ones
## A new banner over places that were somebody else's. It is at war with the realm it left, and with nobody else yet.
static func found(w: World, title: String, adj: String, color: Color, sids: Array, leader: String) -> int:
	w.s.get_or_add("crowns", w.s.nations.size())
	var id: int = w.s.nations.size()
	var from: int = w.s.setts[sids[0]].owner
	w.s.nations.append({"id": id, "name": title, "adj": adj, "riders": "Riders", "color": color, "think": w.s.hour + 48.0, "marshal": leader, "capital": sids[0], "small": true})
	for n in living(w): if not n.id in [id, from]: w.s.truces[pair(id, n.id)] = w.s.hour + 24.0 * 40.0
	for sid in sids:
		w.set_owner(sid, id)
		w.s.setts[sid].garrison = maxf(w.s.setts[sid].garrison, World.CAP[w.s.setts[sid].type] * 0.6)
		w.s.setts[sid]["mood"] = 0.8 # new banners burn bright
	var host := w._raise(id, "%s Host" % adj, w.s.setts[sids[0]], 380.0, 60.0)
	host["heart"] = 0.95
	host["supply"] = 90.0
	return id

static func pair(a: int, b: int) -> Vector2i: return Vector2i(mini(a, b), maxi(a, b))
static func living(w: World) -> Array: return w.s.nations.filter(func(n): return not n.has("fallen"))

# ---------------------------------------------------------------- the first borders
## Splits the counties between `count` realms: joined up, near equal, and with as many shared borders as the land allows.
## Uses its own dice, so the ground, the towns and their names do not depend on how many realms there are.
static func divide(w: World, count: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([w.s.seed, "realms", count])
	var near := _neighbours(w.s.counties.map(func(c): return c.pos))
	var tries := []
	var most := -INF
	for start in w.s.counties.size():
		var t := _grow(w, near, _anchors(w, start, count))
		most = maxf(most, t.score)
		tries.append(t)
	tries = tries.filter(func(t): return t.score > most - 0.75)
	var map: Array = tries[dice.randi() % tries.size()].map
	var who := range(count)
	for i in range(count - 1, 0, -1):
		var j := dice.randi() % (i + 1)
		var x: int = who[i]
		who[i] = who[j]
		who[j] = x
	for c in w.s.counties: c.home = who[map[c.id]]

static func _neighbours(at: Array) -> Array: # two counties touch when no third lies between them
	var out := []
	for a in at.size(): out.append([])
	for a in at.size():
		for b in range(a + 1, at.size()):
			var mid: Vector2 = (at[a] + at[b]) / 2.0
			var r2: float = at[a].distance_squared_to(at[b]) / 4.0
			var ok := true
			for c in at.size():
				if c != a and c != b and at[c].distance_squared_to(mid) < r2: ok = false
			if ok:
				out[a].append(b)
				out[b].append(a)
	return out

static func _anchors(w: World, start: int, count: int) -> Array: # each as far as possible from those before it
	var out := [start]
	while out.size() < count:
		var best := -1
		var bd := -1.0
		for c in w.s.counties:
			var d := INF
			for a in out: d = minf(d, c.pos.distance_to(w.s.counties[a].pos))
			if d > bd:
				bd = d
				best = c.id
		out.append(best)
	return out

static func _worth(w: World, cid: int) -> float: # a county seat is a city in the province's own traditions, a town otherwise
	var c: Dictionary = w.s.counties[cid]
	var arch: Dictionary = DB.PROVINCES[w.s.provinces[c.province].arch]
	return 11.0 if c.theme in [arch.a, arch.b] else 9.0

static func _grow(w: World, near: Array, anchors: Array) -> Dictionary:
	var n := anchors.size()
	var map := []
	map.resize(w.s.counties.size())
	map.fill(-1)
	var held := []
	var worth := []
	for i in n:
		map[anchors[i]] = i
		held.append([anchors[i]])
		worth.append(_worth(w, anchors[i]))
	var left: int = map.size() - n
	var stuck := {}
	while left > 0:
		var turn := -1 # whoever has least chooses next
		for i in n:
			if not stuck.has(i) and (turn < 0 or worth[i] < worth[turn]): turn = i
		if turn < 0: break
		var pick := -1
		var bd := INF
		for own in held[turn]:
			for c in near[own]:
				if map[c] >= 0: continue
				var d: float = w.s.counties[c].pos.distance_to(w.s.counties[anchors[turn]].pos)
				d -= 420.0 * near[c].filter(func(x): return map[x] == turn).size() # round out the realm before reaching further
				if near[c].all(func(x): return map[x] >= 0): d -= 900.0 # leave no orphans
				if d < bd:
					bd = d
					pick = c
		if pick < 0:
			stuck[turn] = true
			continue
		map[pick] = turn
		held[turn].append(pick)
		worth[turn] += _worth(w, pick)
		left -= 1
	var borders := {}
	for a in near.size():
		for b in near[a]:
			if b > a and map[a] != map[b]: borders[pair(map[a], map[b])] = borders.get(pair(map[a], map[b]), 0) + 1
	var score: float = -(worth.max() - worth.min()) * 0.25
	for a in n:
		for b in range(a + 1, n): score += minf(borders.get(Vector2i(a, b), 0), 3.0)
	return {"map": map, "score": score}

## How far this place lies from the nearest land of another realm.
static func from_border(w: World, t: Dictionary) -> float:
	var foe := w.nearest_sett(t.pos, func(x): return x.owner != t.owner)
	return INF if foe.is_empty() else t.pos.distance_to(foe.pos)

## A realm's settlements, those nearest the border first.
static func by_border(w: World, list: Array) -> Array:
	var d := {}
	for t in list: d[t.id] = from_border(w, t)
	list.sort_custom(func(a, b): return d[a.id] < d[b.id])
	return list

# ---------------------------------------------------------------- truces
static func truce_until(w: World, a: int, b: int) -> float: return w.s.truces.get(pair(a, b), -1.0)

## Each dawn. The strongest realm is the one the others have reason to stop fighting over.
static func talks(w: World) -> void:
	if Crowns.on(w): return Crowns.dawn(w)
	var alive := living(w)
	for k in w.s.truces.keys():
		if w.s.truces[k] <= w.s.hour or alive.size() < 3: _end_truce(w, k)
	if alive.size() < 3 or w.s.winner >= 0: return
	var leader: Dictionary = alive[0]
	for n in alive: if w.share(n.id) > w.share(leader.id): leader = n
	if w.share(leader.id) * crowns(w) < LEADER: return
	for i in alive.size():
		for j in range(i + 1, alive.size()):
			var a: Dictionary = alive[i]
			var b: Dictionary = alive[j]
			if leader in [a, b] or not w.at_war(a.id, b.id) or EightDays.binds(w, a.id, b.id) or w.rng.randf() > WILLING: continue
			sign_truce(w, a.id, b.id, w.rng.randi_range(TRUCE_DAYS[0], TRUCE_DAYS[1]), "alarmed by the strength of the %s" % leader.name)

static func _end_truce(w: World, k: Vector2i) -> void:
	w.s.truces.erase(k)
	w.log_event("war", "The truce between the %s and the %s is over." % [w.nation(k.x).name, w.nation(k.y).name], {"between": [k.x, k.y]})

## Nobody fights on once there is a truce. The war asks every hour, because many stories write their peace down themselves.
static func lay_down(w: World) -> void:
	for x in w.s.battles.duplicate():
		if x.live: continue
		if not w.at_war(x.atk, x.def):
			x["truce"] = true
			w.end_battle(x, false)
		else:
			for g in x.get("others", []):
				if not g.gone and not (w.at_war(g.nation, x.atk) and w.at_war(g.nation, x.def)): w.leave_fray(x, g)

## Hosts marching on each other turn for home and sieges are lifted. Nobody signs while you stand in a battle between the two.
static func sign_truce(w: World, a: int, b: int, days: float, why := "") -> bool:
	if a == b or not w.at_war(a, b): return false
	if w.s.battles.any(func(x): return x.live and a in w.parties(x) and b in w.parties(x)): return false
	w.s.truces[pair(a, b)] = w.s.hour + days * 24.0
	w.log_event("truce", "The %s and the %s agree a truce of %d days%s." % [w.nation(a).name, w.nation(b).name, days, ", " + why if why != "" else ""], {"between": [a, b]})
	lay_down(w)
	for h in w.s.armies:
		if not h.nation in [a, b]: continue
		if h.has("chase") and not w.at_war(h.nation, w.army(h.chase).get("nation", h.nation)): h.erase("chase")
		if h.order != "attack" or h.target < 0 or h.state == "fight" or w.at_war(h.nation, w.s.setts[h.target].owner): continue
		if h.state == "muster": w._idle(h, 6.0)
		else: w._retreat(h)
	return true

# ---------------------------------------------------------------- the end of a realm
## Called every hour. A broken realm is shared out among its neighbours and the war goes on, until one is left or yours is gone.
static func reckon(w: World) -> void:
	for n in living(w):
		if n.has("small") or Crowns.on(w):
			if Crowns.stands(w, n): continue
		elif w.share(n.id) >= BREAKING / crowns(w) and w.s.setts.any(func(t): return t.owner == n.id and t.type == 2): continue
		if w.s.battles.any(func(b): return b.live and n.id in w.parties(b)): continue # let the fight you are in finish
		var rest: Array = living(w).filter(func(x): return x.id != n.id)
		if rest.is_empty(): return
		if rest.size() == 1 or n.id == w.s.player_nation and not Crowns.on(w): # one of ten goes down without taking the war with it, or you
			rest.sort_custom(func(x, y): return w.share(x.id) > w.share(y.id))
			w.s.winner = rest[0].id
			var tale := "%s has won the war." % rest[0].name if rest.size() == 1 else "%s fight on over what is left." % " and ".join(rest.map(func(x): return x.name))
			w.log_event("end", "%s can fight no longer and sues for peace. %s" % [n.name, tale], {})
			return
		_fall(w, n)

static func _fall(w: World, n: Dictionary) -> void:
	n["fallen"] = w.s.hour
	for b in w.s.battles.duplicate():
		if b.atk == n.id: w.end_battle(b, false)
		elif b.def == n.id: w.end_battle(b, true)
		else:
			for g in b.get("others", []): if g.nation == n.id and not g.gone: w.leave_fray(b, g)
	var heirs := {}
	for t in w.s.setts.filter(func(x): return x.owner == n.id):
		heirs[t.id] = w.nearest_sett(t.pos, func(x): return x.owner != n.id).owner
	if n.id == w.s.player_nation: # you are left standing in somebody else's country, with nobody's name on your coat
		w.s.player_nation = w.nearest_sett(w.s.get("fire", w.s.setts[n.capital].pos), func(x): return x.owner != n.id).owner
		w.s["orphan"] = n.id
	for sid in heirs:
		w.s.setts[sid].owner = heirs[sid]
		w.s.setts[sid].erase("siege_plan")
	w.s.armies = w.s.armies.filter(func(a): return a.nation != n.id)
	w.s.petitions = w.s.petitions.filter(func(p): return p.nation != n.id)
	for p in w.s.posts: if p.owner == n.id: p.owner = -1
	for k in w.s.truces.keys(): if n.id in [k.x, k.y]: w.s.truces.erase(k)
	for c in w.s.caravans: # the wagons still on the road answer to whoever holds the place they left
		if c.nation != n.id: continue
		c.nation = w.s.setts[c.path[c.leg]].owner
		if c.kind == "army":
			c.kind = "trade"
			c.host = -1
	w.s.version += 1
	w.log_event("fall", "The %s is no more. Its last hosts go home, and its neighbours divide what is left." % n.name.trim_prefix("The "), {"nation": n.id})
	if Crowns.on(w): Crowns.fell(w, n)
