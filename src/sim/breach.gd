class_name Breach extends RefCounted
## One way for a campaign to begin: on a terrace above a town of yours, with a siege in front of it and the realm's Steward missing from it.
## world.s.opening = {kind, sid, store, steward, fate, deputy, stage, start, vote, at, road, postern, hide, wagon, work, convoy, families, party, missing, folk, rival, ballot, chosen, holder, office, back, envoy, asked, stormed, end, acts}
## stage: siege (they have not voted), offer (they chose you, and wait for an answer), after (somebody has the seal; the siege goes on), telling (both are settled), done.
## The host, the wagon, the food and the law are the ordinary ones. All of it resolves by itself, and `acts` lists only what you did.
const VOTE := 16.0        # hours until the five of them decide
const GO := 10.0          # when the carters stop waiting for help and set off alone
const ANSWER := 10.0      # how long they wait for you
const ROLES := {"cart": ["carter"], "bread": ["baker", "miller"], "young": ["healer", "widow", "weaver"], "wall": ["watch", "smith"], "law": ["clerk", "brewer", "mason", "weaver"]}
const FATES := {
	"killed": {"text": "%s, the Steward, rode out to count the enemy and was carried back under a cloak.", "why": "was killed under the walls of %s"},
	"taken": {"text": "%s, the Steward, rode out to talk and is sitting in the enemy's camp with their boots off.", "why": "is a prisoner in the camp before %s"},
	"cut off": {"text": "%s, the Steward, was on the wrong side of the river when the ring closed.", "why": "is cut off beyond %s"}}

static func rec(w: World) -> Dictionary: return w.s.get("opening", {})
static func on(w: World) -> bool: return rec(w).get("stage", "done") in ["siege", "offer", "after"]
static func town(w: World) -> Dictionary: return w.s.setts[rec(w).sid]
static func clears(w: World, p: Vector2) -> bool: # ground kept open for good: the terrace, what it looks out over, and the three places below
	var q := rec(w)
	if q.is_empty(): return false
	var d: Vector2 = (town(w).pos - q.at).normalized()
	var v: Vector2 = p - q.at
	return v.length() < 17.0 or v.dot(d) > 0.0 and v.dot(d) < 75.0 and absf(v.cross(d)) < 9.0 + v.dot(d) * 0.35 or p.distance_to(q.hide) < 8.0 or p.distance_to(q.postern) < 8.0 or p.distance_to(q.road) < 9.0
static func act(w: World, k: String) -> void: if not k in rec(w).acts: rec(w).acts.append(k)

# ---------------------------------------------------------------- where
static func _slope(w: World, p: Vector2, reach := 7.0) -> float:
	var h := w.land.raw(p.x, p.y)
	var worst := 0.0
	for d in [Vector2(reach, 0), Vector2(-reach, 0), Vector2(0, reach), Vector2(0, -reach)]: worst = maxf(worst, absf(w.land.raw(p.x + d.x, p.y + d.y) - h))
	return worst
static func _dry(w: World, p: Vector2, extra := 8.0) -> bool: return w.land.raw(p.x, p.y) > 2.5 and w.land.river_at(p, extra).is_empty()
static func _clear(w: World, p: Vector2) -> bool: # nobody else's doorstep
	return w.s.setts.all(func(t): return t.pos.distance_to(p) > World.radius(t) + 40.0) and w.s.pois.all(func(q): return q.pos.distance_to(p) > 45.0)
static func sees(w: World, p: Vector2, t: Dictionary) -> bool: # over the ground between, to the foot of the near wall
	var wall: Vector2 = t.pos + (p - t.pos).normalized() * World.radius(t)
	var a := w.land.raw(p.x, p.y) + 1.7
	var b := w.land.raw(wall.x, wall.y) + 1.5
	var n := maxi(int(p.distance_to(wall) / 8.0), 2)
	for i in range(1, n):
		var q: Vector2 = p.lerp(wall, float(i) / n)
		if w.land.raw(q.x, q.y) > lerpf(a, b, float(i) / n): return false
	return true
static func steep(w: World, p: Vector2, t: Dictionary) -> float: # the worst stretch of the walk up from the wall
	var from: Vector2 = t.pos + (p - t.pos).normalized() * (World.radius(t) + 10.0)
	var n := maxi(int(from.distance_to(p) / 12.0), 1)
	var worst := 0.0
	var last := w.land.raw(from.x, from.y)
	for i in range(1, n + 1):
		var q := from.lerp(p, float(i) / n)
		var h := w.land.raw(q.x, q.y)
		worst = maxf(worst, absf(h - last) * n / maxf(from.distance_to(p), 1.0))
		last = h
	return worst
static func height(w: World, t: Dictionary, road: Vector2) -> Dictionary: # the best place to look down from: {pos, rise, sees, score}
	var best := {}
	var camp: Vector2 = t.pos + World.camp_offset(t)
	for i in 24: for k in 7:
		var p: Vector2 = t.pos + Vector2.from_angle(i * TAU / 24.0) * (World.radius(t) + 80.0 + k * 27.0)
		if p.distance_to(camp) < 170.0 or not _dry(w, p) or _slope(w, p) > 2.2 or not _clear(w, p): continue
		var rise := w.land.raw(p.x, p.y) - w.land.raw(t.pos.x, t.pos.y)
		var clear := sees(w, p, t)
		var walk := steep(w, p, t)
		var score := clampf(rise, -8.0, 26.0) - maxf(walk - 0.45, 0.0) * 34.0 - maxf(rise - 42.0, 0.0) * 0.5 + (14.0 if clear else 0.0) - _slope(w, p) * 3.0 - p.distance_to(road) * 0.02 - maxf(p.distance_to(t.pos) - 190.0, 0.0) * 0.12
		if best.is_empty() or score > best.score: best = {"pos": p, "rise": rise, "steep": walk, "sees": clear, "score": score}
	return best
static func _stand(w: World, about: Vector2, near: float, far: float, camp: Vector2, r: RandomNumberGenerator) -> Vector2:
	for i in 60:
		var p := about + Vector2.from_angle(r.randf() * TAU) * r.randf_range(near, far)
		if p.distance_to(camp) > 115.0 and _dry(w, p) and _slope(w, p) < 2.6 and _clear(w, p): return p
	return about + (about - camp).normalized() * near

static func _towns(w: World) -> Array: # towns of ours near the enemy, with a store one road away: [{t, store, view, road, score}]
	var me: int = w.s.player_nation
	var out := []
	for t in w.s.setts:
		if t.owner != me or t.type == 0 or t.battle >= 0 or t.has("siege") or w.s.fair.sid == t.id: continue
		var foe := w.nearest_sett(t.pos, func(x): return w.at_war(x.owner, me))
		if foe.is_empty(): continue
		for k in w.links[t.id]:
			var store: Dictionary = w.s.setts[k]
			if store.owner != me or store.battle >= 0 or store.has("siege") or Country.shut(w, k, t.id) or not w.logistics._edge_post(k, t.id, me, false).is_empty(): continue
			var road := w.road_position(k, t.id, 0.42)
			var view := height(w, t, road)
			if view.is_empty() or road.distance_to(t.pos + World.camp_offset(t)) < 100.0: continue
			out.append({"t": t, "store": store, "view": view, "road": road, "score": view.score - foe.pos.distance_to(t.pos) / w.far(60.0) - (25.0 if t.type > 1 else 0.0)})
	out.sort_custom(func(a, b): return a.score > b.score)
	return out

# ---------------------------------------------------------------- the morning it begins
static func begin(w: World) -> Dictionary: # {} where this world has no such place, and then it begins like any other
	var list := _towns(w)
	if list.is_empty(): return {}
	var it: Dictionary = list[0]
	var t: Dictionary = it.t
	var me: int = w.s.player_nation
	var r := Fate.rng(w, "breach")
	var camp: Vector2 = t.pos + World.camp_offset(t)
	# The nearest host that could have been here is here.
	var foe := w.nearest_sett(t.pos, func(x): return w.at_war(x.owner, me))
	var hosts: Array = w.s.armies.filter(func(a): return w.at_war(a.nation, me) and not a.get("patrol", false) and a.men > 180.0 and a.state in ["idle", "march", "muster"])
	var fair := maxf(w.muster_of(t.id) * 1.35, 340.0) # near, and of a size to try it: neither a rabble nor the whole war
	var odd := func(a: Dictionary) -> float: return a.pos.distance_to(t.pos) / w.far(900.0) + absf(log(a.men / fair)) * 1.6
	hosts.sort_custom(func(a, b): return odd.call(a) < odd.call(b))
	var a: Dictionary = hosts[0] if not hosts.is_empty() else w._raise(foe.owner, "Border Host", foe, 380.0, 0.0)
	a.erase("chase")
	a.erase("road_leg")
	a.merge({"state": "siege", "order": "attack", "target": t.id, "loc": t.id, "path": [], "pos": camp, "until": w.s.hour + w.siege_hours(t.type) * 0.8, "supply": maxf(a.get("supply", 0.0), 80.0), "known": true, "waited": 0.0}, true)
	a.men = maxf(a.men, 340.0)
	Siege.open(w, t).ring = 0.5
	t.food = minf(t.food, Logistics.STORAGE[t.type] * 0.26)
	it.store.food = maxf(it.store.food, minf(Logistics.CARGO.relief * 2.0 + 40.0, Logistics.STORAGE[it.store.type]))
	# The seat falls empty.
	var fate: String = ["killed", "taken", "cut off"][r.randi() % 3]
	if Chamber.office(w, me, "Steward").has("vacant"): Chamber.fill(w, me, "Steward")
	var steward: String = Chamber.office(w, me, "Steward").name
	Chamber.vacate(w, me, "Steward", FATES[fate].why % t.name, 12.0)
	# Five people the town will listen to, and one it would otherwise send.
	var grown: Array = Folk.town(w, t.id).people.filter(func(p): return p.state == "here" and p.sid == t.id and p.age > 17)
	var folk := {}
	for k in ROLES:
		var fit: Array = grown.filter(func(p): return p.trade in ROLES[k] and not p.id in folk.values())
		if fit.is_empty(): fit = grown.filter(func(p): return not p.id in folk.values())
		folk[k] = fit[0].id
	var rest: Array = grown.filter(func(p): return not p.id in folk.values())
	var rival: Dictionary = rest[r.randi() % rest.size()] if not rest.is_empty() else Folk.person(w, folk.law)
	var homes: Array = Folk.town(w, t.id).homes.filter(func(h): return not h.get("gone", false) and not Folk.town(w, t.id).people.any(func(p): return p.hh == h.id and (p.id in folk.values() or p.id == rival.id)))
	homes.sort_custom(func(x, y): return _size(w, t, x) > _size(w, t, y))
	var party := []
	for h in homes.slice(0, 2): for p in Folk.town(w, t.id).people: if p.hh == h.id and p.state == "here": party.append(p.id)
	var view: Dictionary = it.view
	var postern := Vector2.INF
	for i in 24:
		var p: Vector2 = t.pos + Vector2.from_angle(i * TAU / 24.0) * (World.radius(t) + 12.0)
		if p.distance_to(camp) > 105.0 and _dry(w, p, 4.0) and (postern == Vector2.INF or p.distance_to(view.pos) < postern.distance_to(view.pos)): postern = p
	if postern == Vector2.INF: postern = t.pos + (t.pos - camp).normalized() * (World.radius(t) + 12.0)
	var c := w.logistics._send(it.store, t.id, "relief", [it.store.id, t.id])
	if not c.is_empty(): c.merge({"held": "a broken wheel", "breach": true, "progress": 0.42, "pos": it.road}, true)
	w.s["opening"] = {"kind": "breach", "sid": t.id, "store": it.store.id, "nation": me, "foe": a.nation, "host": a.id, "steward": steward, "fate": fate, "deputy": Chamber.office(w, me, "Steward").name, "stage": "siege", "start": w.s.hour, "vote": w.s.hour + VOTE,
		"at": view.pos, "rise": view.rise, "steep": view.steep, "sees": view.sees, "road": it.road, "postern": postern, "hide": _stand(w, view.pos, 70.0, 135.0, camp, r), "wagon": "stuck" if not c.is_empty() else "lost", "work": 0.0, "convoy": c.get("id", -1),
		"families": "waiting" if not party.is_empty() else "none", "party": party, "missing": true, "folk": folk, "rival": rival.id, "ballot": [], "chosen": "", "holder": "", "office": "",
		"back": INF if fate == "killed" else w.s.hour + 24.0 * r.randf_range(4.5, 7.5) if fate == "cut off" or r.randf() < 0.55 else INF, "envoy": false, "asked": false, "stormed": false, "end": "", "acts": []}
	return rec(w)
static func _size(w: World, t: Dictionary, h: Dictionary) -> int: return Folk.town(w, t.id).people.filter(func(p): return p.hh == h.id and p.state == "here").size()

# ---------------------------------------------------------------- what you can do about it
static func lift(w: World) -> bool: # the wheel. True when it goes back on, and the wagon is yours to see in
	var q := rec(w)
	if q.wagon != "stuck": return false
	q.work += 0.34
	if q.work < 1.0: return false
	act(w, "wagon")
	Folk.remember(w, Folk.person(w, q.folk.cart), "You put your shoulder under my wagon with a siege going on.", 25.0)
	_roll(w, true)
	return true
static func _roll(w: World, yours: bool) -> void:
	var q := rec(w)
	var c := w.logistics.convoy(q.convoy)
	q.wagon = "rolling" if not c.is_empty() else "lost"
	c.erase("held")
	if yours and not c.is_empty(): c.pledged = true
static func _rally(w: World, n: float, heart: float, text: String) -> void: # what it does for those on the wall, whoever did it
	var t := town(w)
	if t.owner != rec(w).nation: return
	t.garrison += n
	if t.has("siege"): t.siege.will = minf(t.siege.will + heart, 1.0)
	w.log_event("breach", "%s %d more of them are on the wall of %s." % [text, n, t.name], {"sid": t.id, "good": true})
static func landed(w: World, c: Dictionary, safe: bool) -> void:
	if not c.has("breach") or rec(w).is_empty(): return
	c.erase("breach")
	var q := rec(w)
	q.wagon = "in" if safe else "lost"
	if safe: _rally(w, 45.0, 0.2, "People who have eaten can hold a spear.")
	if safe and c.pledged and c.get("escorted", 0.0) >= 0.5: act(w, "bread")
static func guide(w: World) -> void: # they are up on the terrace, and can go on to the village from there
	var q := rec(w)
	if q.families != "waiting": return
	q.families = "safe"
	act(w, "families")
	for id in q.party:
		var p := Folk.person(w, id)
		if p.is_empty() or p.state != "here": continue
		p["sid"] = q.store # they live there until it is over
		p["at"] = q.store
		Folk.remember(w, p, "You walked us up the drove lane in the dark of that siege.", 35.0)
	town(w).food += 6.0 # what they would have eaten
	_rally(w, 25.0, 0.1, "With the children out of it, their neighbours stop looking over their shoulders.")
static func found(w: World) -> void:
	var q := rec(w)
	if not q.missing: return
	q.missing = false
	act(w, "deputy")
	_rally(w, 30.0, 0.1, "%s knows where the horses went, and who was riding them." % q.deputy)

# ---------------------------------------------------------------- five voices
static func views(w: World) -> Array: # [{role, pid, says, why}], each for something they could see from where they stood
	var q := rec(w)
	var out := []
	for k in ROLES:
		var v := roll(w, k)
		var why := ""
		match k:
			"cart":
				v += 0.55 if "bread" in q.acts else 0.2 if "wagon" in q.acts else -0.3
				why = "They walked beside my wagon the whole way in." if "bread" in q.acts else "They got the wheel on. After that it was the road's fault." if "wagon" in q.acts else "Who? I was under a wagon all day."
			"bread":
				v += (0.45 if "bread" in q.acts else -0.2) + (0.25 if "families" in q.acts else 0.0)
				why = "I baked this morning. I had not expected to." if "bread" in q.acts else "Fewer mouths, and nobody had to choose which." if "families" in q.acts else "I have flour for two days and an opinion for longer."
			"young":
				v += 0.6 if "families" in q.acts else -0.2
				why = "I counted the children up the lane. All of them." if "families" in q.acts else "There are children in that cellar, and nobody came."
			"wall":
				v += (0.5 if "deputy" in q.acts else -0.25) + (0.15 if "bread" in q.acts else 0.0)
				why = "They went out and brought one of ours back." if "deputy" in q.acts else "I want somebody whose name I knew last week."
			"law":
				v += (0.4 if "deputy" in q.acts else -0.3) + clampf((w.s.get("warrant", 70.0) - 60.0) / 100.0, -0.3, 0.25) + 0.06 * q.acts.size()
				why = "%s is alive and will witness it. Then it is lawful." % q.deputy if "deputy" in q.acts else "The Statute lets a Whole hand hold a seal. It does not say we must enjoy it."
		out.append({"role": k, "pid": q.folk[k], "says": 1 if v > 0.0 else -1, "why": why})
	return out
static func roll(w: World, k: String) -> float: return Chamber.roll(w, ["breach", k]).randf_range(-0.14, 0.14)
static func successor(w: World) -> String: return rec(w).deputy if not rec(w).missing else Folk.person(w, rec(w).rival).name
static func call_vote(w: World) -> void:
	var q := rec(w)
	if q.stage != "siege": return
	q.ballot = views(w)
	q.vote = w.s.hour
	var yes: int = q.ballot.filter(func(v): return v.says > 0).size()
	q.chosen = "you" if yes >= 3 else "other"
	var where: String = "On the hill above %s" % town(w).name if q.end == "" else "In exile on the hill above %s" % town(w).name
	if q.chosen == "you":
		q.stage = "offer"
		w.log_event("breach", "%s five people have voted, %d to %d. They want you to take the Steward's seal." % [where, yes, 5 - yes], {"sid": q.sid, "good": true})
	else:
		w.log_event("breach", "%s five people have voted, %d to %d. %s will take the Steward's seal." % [where, 5 - yes, yes, successor(w)], {"sid": q.sid})
		_other(w)
static func _other(w: World, thanks := 0.0) -> void: # somebody local does it, and does it with what there is
	var q := rec(w)
	var x := Chamber.fill(w, q.nation, "Steward", successor(w))
	x.regard = thanks
	q.holder = x.name
	q.office = "other"
	q.stage = "after"

static func reserve_at(w: World) -> Dictionary: # the store nearest the town that can spare a load and get it there
	var q := rec(w)
	var list: Array = Chamber.stores(w, q.nation).filter(func(s): return s.id != q.sid and not w.path_to(s.id, q.sid, q.nation).is_empty())
	list.sort_custom(func(a, b): return a.pos.distance_to(town(w).pos) < b.pos.distance_to(town(w).pos))
	return list[0] if not list.is_empty() else {}
static func take(w: World, how: String, name_: String) -> void: # emergency, term or pass
	var q := rec(w)
	if q.stage != "offer": return
	if how == "pass":
		act(w, "pass")
		_other(w, 25.0)
		w.log_event("breach", "You give the seal to %s, who looks at it for some time." % q.holder, {"sid": q.sid})
		return
	var sponsor: String = Folk.person(w, q.ballot.filter(func(v): return v.says > 0)[0].pid).name
	var s := Chamber.sit(w, q.nation, "Steward", name_, sponsor, how == "emergency", 8.0 if how == "emergency" else 24.0)
	s.deputy = successor(w)
	q.holder = name_
	q.office = how
	q.stage = "after"
	if how == "emergency":
		var store := reserve_at(w)
		if not store.is_empty(): Court.of(w, q.nation)["reserve"] = {"sid": store.id, "loads": 2, "until": w.s.hour + 24.0 * 8.0}
		Chamber.note(w, "Two loads at %s under your hand, by the emergency clause." % store.name if not store.is_empty() else "No store can spare a load. The reserve is a word.")
	else:
		for x in Court.of(w, q.nation).seats: if not x.has("you"): x.regard = minf(x.regard + 5.0, 100.0)
		Chamber.note(w, "Every load to be read out in the square. No store without a vote.")
	w.log_event("breach", "The seal of the Steward is yours%s. %s will do the work when you are away." % [", for eight days, by the emergency clause" if how == "emergency" else " for a season, with a public account", s.deputy], {"sid": q.sid, "good": true})

## The emergency seat may send one envoy. Two days in which nobody climbs a wall. After that a town with bread keeps its gate shut, and a town without opens it.
static func envoy_block(w: World) -> String:
	var q := rec(w)
	if q.is_empty() or q.office != "emergency" or not Chamber.may_sign(w, "Steward") or not Chamber.seal(w).emergency: return "Only an emergency seat may send one."
	if q.envoy: return "They will not receive a second envoy."
	var t := town(w)
	if t.owner != q.nation or not t.has("siege") or t.battle >= 0 or Siege.crew(w, t).is_empty(): return "There is nobody to send one to."
	return "They are talking already." if not t.siege.terms.is_empty() else ""
static func bread(w: World) -> float: return Logistics.STORAGE[town(w).type] * 0.3 # enough to say no on
static func envoy(w: World) -> void:
	if envoy_block(w) != "": return
	var q := rec(w)
	var t := town(w)
	q.envoy = true
	t.siege.terms = {"until": w.s.hour + 48.0 * (1.5 if w.wide() else 1.0), "asked": w.s.hour, "envoy": true}
	for a in Siege.crew(w, t): a.until = maxf(a.until, t.siege.terms.until + 1.0)
	Chamber.note(w, "An envoy to the camp before %s. Two days." % t.name)
	w.log_event("breach", "Your envoy comes back with a paper. No assault on %s for %d hours. If there are not %d food in the store by then, the gate opens." % [t.name, t.siege.terms.until - w.s.hour, bread(w)], {"sid": t.id, "good": true})

# ---------------------------------------------------------------- hour by hour
static func tick(w: World) -> void:
	var q := rec(w)
	if q.is_empty() or q.get("kind", "") != "breach": return
	if q.back <= w.s.hour and q.stage in ["after", "telling", "done"]: _back(w)
	if q.stage in ["telling", "done"]: return
	var t := town(w)
	if q.wagon == "stuck" and (w.s.hour >= q.start + GO or t.owner != q.nation): _roll(w, false) # they will not sit there until somebody helps
	if q.end == "":
		q.stormed = q.stormed or t.battle >= 0
		if t.has("siege") and not t.siege.terms.is_empty():
			q.asked = true
			if t.siege.terms.get("envoy", false) and t.siege.terms.until <= w.s.hour + 1.5 and t.food >= bread(w):
				t.siege.terms = {}
				w.log_event("breach", "The two days are up. %s has bread, and keeps its gate shut." % t.name, {"sid": t.id, "good": true})
		if t.owner != q.nation:
			q.end = "fell" if q.stormed else "terms"
			q.stormed = t.battle >= 0
			if q.stage == "siege": q.vote = minf(q.vote, w.s.hour + 5.0)
		elif t.battle < 0 and not t.has("siege") and w.besiegers(t.id).is_empty(): q.end = "held"
		elif w.s.hour > q.start + 24.0 * (24.0 if w.wide() else 14.0): q.end = "open"
	if q.stage == "siege" and w.s.hour >= q.vote: call_vote(w)
	elif q.stage == "offer" and w.s.hour >= q.vote + ANSWER:
		w.log_event("breach", "They waited for you until the candle was out. %s has the seal." % successor(w), {"sid": q.sid})
		_other(w)
	if q.stage == "after" and q.end != "": _settle(w)
static func _settle(w: World) -> void:
	var q := rec(w)
	q.stage = "telling"
	q["over"] = w.s.hour
	if q.end == "held" and q.families == "safe": for id in q.party: # home again
		var p := Folk.person(w, id)
		if p.is_empty() or p.state != "here": continue
		p["sid"] = q.sid
		Folk.home(w, p, "with the bedding on a handcart")
	w.log_event("breach", {"held": "%s has held.", "fell": "%s has fallen.", "terms": "%s has opened its gate on terms.", "open": "%s is still holding, and nobody expects it to end soon."}[q.end] % town(w).name, {"sid": q.sid, "good": q.end == "held"})
static func _back(w: World) -> void: # they were never dead, and they want their chair
	var q := rec(w)
	q.back = INF
	q["returned"] = true
	if w.nation(q.nation).has("fallen"): return
	var how: String = "walks in out of the hills" if q.fate == "cut off" else "has been let go, for a price nobody will name"
	if Chamber.holds(w, "Steward") and w.s.player_nation == q.nation:
		var list := Chamber.docket(w, q.nation)
		for m in list.duplicate(): if m.kind == "confirm": list.erase(m)
		Chamber.lay(w, q.nation, "confirm", {"office": "Steward", "rival": q.steward, "original": true}, q.steward)
		w.log_event("council", "%s %s, and asks for the seal back. The council will vote on which of you keeps it." % [q.steward, how], {"sid": q.sid})
	elif Chamber.office(w, q.nation, "Steward").name == q.holder:
		Chamber.fill(w, q.nation, "Steward", q.steward)
		w.log_event("council", "%s %s. %s gives back the seal, and sleeps for a day." % [q.steward, how, q.holder], {"sid": q.sid})

static func skip(w: World) -> void: # let them settle it. Nothing here is put down to you
	for i in 24 * 26:
		if not on(w): break
		w.advance(1.0)

# ---------------------------------------------------------------- what is said about it
static func scene(w: World) -> Array: # how things stand this minute, for somebody on the hill
	var q := rec(w)
	var t := town(w)
	var out := [FATES[q.fate].text % q.steward]
	var a: Dictionary = Siege.leader(Siege.crew(w, t))
	if q.end == "": out.append("%s has %d people under arms and %d food. %s" % [t.name, w.muster_of(t.id), t.food, "The %s have %d outside, and will come over the wall in about %d hours." % [w.nation(a.nation).adj, a.men, maxf(a.until - w.s.hour, 0.0)] if not a.is_empty() else "There is fighting at the wall." if t.battle >= 0 else ""])
	out.append({"stuck": "A relief wagon is on the road below with a wheel off. The carters will go on alone in %d hours if nobody helps." % maxf(q.start + GO - w.s.hour, 0.0), "rolling": "The relief wagon is on its way down to the gate.", "in": "The relief wagon is in.", "lost": "The relief wagon has been taken."}[q.wagon])
	if q.families == "waiting": out.append("%d people from two houses are under the old postern with their bedding, waiting for somebody who knows the drove lane." % q.party.size())
	elif q.families == "safe": out.append("Two families are up the lane and out of it.")
	out.append("%s, the Steward's deputy, went out with the horses last night. Nobody has seen them since." % q.deputy if q.missing else "%s has been found." % q.deputy)
	return out
static func account(w: World) -> Array:
	var q := rec(w)
	var t := town(w)
	var out := [{"held": "%s stands. The %s have gone from under it." % [t.name, w.nation(q.foe).adj], "fell": "%s was taken over the wall." % t.name, "terms": "%s opened its gate on terms. The garrison marched out with its arms." % t.name, "open": "%s is still under siege. The first two weeks of it are written here." % t.name}[q.end], FATES[q.fate].text % q.steward]
	if "bread" in q.acts: out.append("One wagon reached the gate, because you walked beside it.")
	else: out.append({"in": "One wagon reached the gate. Its carters took it down alone.", "lost": "One wagon was sent down to the gate. The %s camp ate well." % w.nation(q.foe).adj}.get(q.wagon, "One wagon was still on the road.") + (" You had mended the wheel." if "wagon" in q.acts else ""))
	if "families" in q.acts: out.append("%d people went up the drove lane behind you before the end of it." % q.party.size())
	elif q.families == "waiting": out.append("Two families waited under the postern until it was light, and went back in.")
	out.append("You found %s, who is in no hurry to ride at night again." % q.deputy if "deputy" in q.acts else "%s has not been found." % q.deputy)
	var yes: int = q.ballot.filter(func(v): return v.says > 0).size()
	out.append("Five people voted on the hill, %d for you and %d for somebody they knew. %s" % [yes, 5 - yes, {"emergency": "You took the seal under the emergency clause.", "term": "You took the seal for a season, and said the figures would be read out.", "other": "You gave it to %s." % q.holder if "pass" in q.acts else "%s has it." % q.holder}[q.office]])
	if q.acts.is_empty(): out.append("Somebody was seen on the terrace that day. Nobody asked their name.")
	return out
