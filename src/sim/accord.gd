class_name Accord extends RefCounted
## Marching together. While you lay a campaign, a realm that has a truce with us and none with the enemy can be asked to attack that enemy on the same day,
## somewhere else. They have to be given a reason, and the truce then holds at least until it is over.
## w.s.campaign.accord = {nation, why: "bread", "proof" or "peace", hosts: [army ids], aim: sid or -1}
const BREAD := 150
const PROOF := 3             # things done, out of five
const AFTER := 12.0          # days of truce after the day itself
const PEACE := 26.0          # and if that is what you offered them
const MEN := 300.0

static func now(w: World) -> Dictionary: return Campaign.now(w).get("accord", {})
static func hosts(w: World, nat: int) -> Array:
	return w.s.armies.filter(func(a): return a.nation == nat and not a.get("patrol", false) and a.state == "idle" and a.men >= MEN)
static func willing(w: World) -> Array: # nations worth asking
	if not Campaign.laying(w) or not now(w).is_empty(): return []
	var q := Campaign.now(w)
	var foe: int = w.s.setts[q.sid].owner
	return Realms.living(w).filter(func(n): return not n.id in [q.nation, foe] and not w.at_war(n.id, q.nation) and w.at_war(n.id, foe) and w.s.setts[n.capital].owner == n.id and not hosts(w, n.id).is_empty())

static func agree(w: World, nat: int, why: String) -> void:
	var q := Campaign.now(w)
	q["accord"] = {"nation": nat, "why": why, "hosts": [], "aim": -1}
	var k := Realms.pair(nat, q.nation)
	w.s.truces[k] = maxf(w.s.truces.get(k, 0.0), q.day + 24.0 * (PEACE if why == "peace" else AFTER))

## The day has come for them as well. They go for whatever of the enemy's lies nearest to the place we are after, so that nobody there can be spared.
static func march(w: World) -> void:
	var d := now(w)
	if d.is_empty() or not d.hosts.is_empty(): return
	var q := Campaign.now(w)
	var foe: int = w.s.setts[q.sid].owner
	if w.at_war(d.nation, q.nation) or not w.at_war(d.nation, foe): return
	var aims: Array = w.s.setts.filter(func(t): return t.owner == foe and t.id != q.sid and t.id != q.next and t.battle < 0)
	aims.sort_custom(func(a, b): return a.pos.distance_squared_to(w.s.setts[q.sid].pos) < b.pos.distance_squared_to(w.s.setts[q.sid].pos))
	aims = aims.filter(func(t): return w.links[t.id].any(func(n): return w.s.setts[n].owner == d.nation)) + aims.slice(0, 12) # their own border first
	for t in aims:
		var list := hosts(w, d.nation)
		list.sort_custom(func(a, b): return a.pos.distance_squared_to(t.pos) < b.pos.distance_squared_to(t.pos))
		for a in list:
			if d.hosts.size() >= 2: break
			if not w._order(a, "attack", t.id): continue
			a.supply = maxf(a.supply, 60.0)
			d.hosts.append(a.id)
		if not d.hosts.is_empty():
			d.aim = t.id
			break
	d["drawn"] = _draw_off(w, foe, d.aim) if d.aim >= 0 else 0
	var n: Dictionary = w.nation(d.nation)
	w.log_event("accord", "The %s keep their word. %s for %s, on the same morning.%s" % [n.adj, "Two hosts of theirs set out" if d.hosts.size() > 1 else "A host of theirs sets out", w.s.setts[d.aim].name, " %s of the enemy's turned to meet them." % ("A host" if d.drawn == 1 else "Two hosts") if d.drawn > 0 else ""] if d.aim >= 0 else "The %s send their regrets, and no host. None of theirs was fit to march." % n.adj, {"to": q.nation, "sid": d.aim if d.aim >= 0 else q.sid, "good": d.aim >= 0})

## Nobody can be in two places at once: up to two hosts of the enemy's that could have come to help go there instead.
static func _draw_off(w: World, foe: int, aim: int) -> int:
	var at: Vector2 = w.s.setts[aim].pos
	var list: Array = w.s.armies.filter(func(a): return a.nation == foe and not a.get("patrol", false) and a.state == "idle" and a.loc != aim and a.pos.distance_to(at) < w.far(3000.0))
	list.sort_custom(func(a, b): return a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
	var n := 0
	for a in list:
		if n < 2 and w._order(a, "defend", aim): n += 1
	return n
