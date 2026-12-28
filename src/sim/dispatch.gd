class_name Dispatch extends RefCounted
## One way for a campaign to begin: at a beacon above the border, with one horse left, an army on the road, and the realm's Marshal holding three things that
## cannot all go. You are the Marshal until you fall. After that you are whoever was on the horse.
## world.s.dispatch = {sid: the place below, town: where the horse is going, foe, host, nation, marshal, deputy, at, line: the road from below the beacon to the town, start, stage, sent, have, left,
##   stood: seconds, hunters, hamlet, you: {bg, name}, fell: hour, raid: hour they open the box, taken, office, holder, end, warned, acts}
## stage: post (you are the Marshal), ride, telling (all of it is settled), done. As in Breach the host, the town and the law are the ordinary ones, and it resolves if you walk away.
const THINGS := {
	"letter": {"name": "The warning", "what": "a letter with the day, the road and the number of them"},
	"seal": {"name": "The seal", "what": "the Marshal's seal, wrapped in a sock"},
	"flour": {"name": "The flour", "what": "two sacks of flour"}}
const RAID := 9.0         # hours until they have beaten the box open
const WAIT := 60.0        # hours the deputy waits before somebody has to be Marshal
const MUSTER := 27.0

static func rec(w: World) -> Dictionary: return w.s.get("dispatch", {})
static func on(w: World) -> bool: return rec(w).get("stage", "done") in ["post", "ride"]
static func below(w: World) -> Dictionary: return w.s.setts[rec(w).sid]
static func town(w: World) -> Dictionary: return w.s.setts[rec(w).town]
static func hamlet(w: World) -> Dictionary: return w.s.hamlets[rec(w).hamlet] if rec(w).get("hamlet", -1) >= 0 else {}
static func act(w: World, k: String) -> void: if not k in rec(w).acts: rec(w).acts.append(k)
static func clears(w: World, p: Vector2) -> bool:
	var q := rec(w)
	return not q.is_empty() and p.distance_squared_to(q.at) < 17.0 * 17.0

# ---------------------------------------------------------------- where
static func _places(w: World) -> Array: # [{t, home, foe, view, line, score}]
	var me: int = w.s.player_nation
	var out := []
	for t in w.s.setts:
		if t.owner != me or t.type > 1 or t.battle >= 0 or t.has("siege") or w.s.fair.sid == t.id: continue
		var over: Array = w.links[t.id].filter(func(n): return w.at_war(w.s.setts[n].owner, me) and not Country.shut(w, n, t.id))
		if over.is_empty(): continue
		var best := {}
		for x in w.s.setts:
			if x.owner != me or x.type == 0 or x.id == t.id or x.battle >= 0 or x.has("siege") or x.pos.distance_to(t.pos) > w.far(1500.0): continue
			var line := Satchel.road(w, t.id, x.id, me)
			var long := Satchel.length(line)
			if long < 580.0 or not best.is_empty() and long > best.long: continue
			best = {"id": x.id, "line": line, "long": long}
		if best.is_empty(): continue
		var view := Breach.height(w, t, Satchel.along(best.line, World.radius(t) + 90.0))
		if view.is_empty(): continue
		out.append({"t": t, "home": best.id, "over": over[0], "view": view, "line": best.line, "score": view.score - best.long / w.far(120.0) - 8.0 * t.type})
	out.sort_custom(func(a, b): return a.score > b.score)
	return out

# ---------------------------------------------------------------- the morning it begins
static func begin(w: World, bg := "ranger", name_ := "Wayfarer") -> Dictionary: # {} where this world has no such place
	var list := _places(w)
	if list.is_empty(): return {}
	var it: Dictionary = list[0]
	var t: Dictionary = it.t
	var me: int = w.s.player_nation
	var over: Dictionary = w.s.setts[it.over]
	# The nearest host that could be on that road is on it.
	var hosts: Array = w.s.armies.filter(func(a): return a.nation == over.owner and not a.get("patrol", false) and a.men > 180.0 and a.state in ["idle", "march", "muster"])
	var fair := maxf(w.muster_of(t.id) * 1.4, 360.0) # enough to take it from people who are asleep
	var odd := func(a: Dictionary) -> float: return a.pos.distance_to(t.pos) / w.far(900.0) + absf(log(a.men / fair)) * 1.6
	hosts.sort_custom(func(a, b): return odd.call(a) < odd.call(b))
	var a: Dictionary = hosts[0] if not hosts.is_empty() else w._raise(over.owner, "Border Host", over, 420.0, 0.0)
	a.erase("chase")
	a.erase("road_leg")
	a.merge({"state": "idle", "loc": over.id, "path": [], "pos": over.pos, "supply": maxf(a.get("supply", 0.0), 85.0), "rest": 0.0, "known": true}, true)
	a.men = clampf(a.men, 340.0, maxf(fair, 340.0))
	if not w._order(a, "attack", t.id): return {}
	a.until = w.s.hour + MUSTER
	if Chamber.office(w, me, "Marshal").has("vacant"): Chamber.fill(w, me, "Marshal")
	var from: Vector2 = it.view.pos
	var near: Array = w.s.hamlets.filter(func(h): return h.empty <= 0.0 and not h.has("village") and not w.at_war(Hamlets.holder(w, h), me) and h.pos.distance_to(from) < w.far(1300.0))
	near.sort_custom(func(x, y): return x.pos.distance_squared_to(from) < y.pos.distance_squared_to(from))
	if not near.is_empty(): near[0].merge({"trouble": "hunger", "stores": minf(near[0].stores, 12.0)}, true)
	var line: PackedVector2Array = it.line
	var skip := 0.0 # the rider is on the road from the foot of the hill
	var long := Satchel.length(line)
	for i in 40: if Satchel.along(line, long * i / 60.0).distance_to(from) < Satchel.along(line, skip).distance_to(from): skip = long * i / 60.0
	w.s["dispatch"] = {"sid": t.id, "town": it.home, "foe": a.nation, "host": a.id, "nation": me, "marshal": Chamber.office(w, me, "Marshal").name, "deputy": "", "at": from, "rise": it.view.rise, "sees": it.view.sees, "line": line, "from": skip,
		"start": w.s.hour, "stage": "post", "sent": "", "have": [], "left": THINGS.keys() if not near.is_empty() else ["letter", "seal"], "stood": 0.0, "hunters": 3, "hamlet": near[0].id if not near.is_empty() else -1, "you": {"bg": bg, "name": name_},
		"fell": INF, "raid": INF, "taken": [], "office": "", "holder": "", "end": "", "warned": false, "acts": []}
	return rec(w)

## The Marshal has fallen. How long they stood is how far ahead the horse is.
static func fall(w: World, stood := 0.0) -> void:
	var q := rec(w)
	if q.stage != "post": return
	if q.sent == "": q.sent = "letter" # nobody chose: the rider took what was on top
	q.left.erase(q.sent)
	q.have = [q.sent]
	q.merge({"stage": "ride", "stood": stood, "hunters": clampi(3 - int(stood / 30.0), 0, 3), "fell": w.s.hour, "raid": w.s.hour + RAID}, true)
	Chamber.vacate(w, q.nation, "Marshal", "was killed at the beacon above %s" % below(w).name, 12.0)
	q.deputy = Chamber.office(w, q.nation, "Marshal").name

# ---------------------------------------------------------------- what becomes of each of the three
static func fetch(w: World) -> Array: # back up the hill for the rest of it
	var q := rec(w)
	var got: Array = q.left.duplicate()
	q.have.append_array(got)
	q.left = []
	q.raid = INF
	act(w, "back")
	return got
static func in_time(w: World) -> bool:
	var a := w.army(rec(w).host)
	return not a.is_empty() and a.target == rec(w).sid and a.state in ["muster", "march"]
static func deliver(w: World, k: String) -> String: # what is said
	var q := rec(w)
	q.have.erase(k)
	act(w, k)
	match k:
		"letter":
			if not in_time(w): return "\"I can see the smoke from here,\" says %s, and folds the letter very small." % q.deputy
			q.warned = true
			var went := Satchel.warn(w, q.sid)
			return "%s reads it standing up. The bells start before the last line. %s" % [q.deputy, "%s will be at %s before them." % [" and ".join(went), below(w).name] if not went.is_empty() else "%s has nobody but its own people, and now they know." % below(w).name]
		"seal": return "%s takes the sock, looks inside it, and sits down. \"Then nobody else has it,\" they say, more than once." % q.deputy
		"flour":
			var h := hamlet(w)
			h.merge({"trouble": "", "stores": maxf(h.stores, 45.0), "met": true}, true)
			Hamlets.like(w, h, Hamlets.HOME) # they do not forget it
			if in_time(w):
				below(w).garrison += 25.0
				return "They bake before they ask who sent it. By evening there are twenty-five of them on the wall of %s, with the tools they had." % below(w).name
			return "They bake before they ask who sent it."
	return ""
static func forged(w: World) -> void: # they have the seal, and somebody who can write
	var q := rec(w)
	var t := below(w)
	var ours: Array = w.s.armies.filter(func(o): return o.nation == q.nation and not o.get("patrol", false) and o.state == "idle" and not o.has("letter") and o.men > 200.0)
	ours.sort_custom(func(x, y): return x.pos.distance_squared_to(t.pos) < y.pos.distance_squared_to(t.pos))
	for o in ours:
		var far_: Array = w.s.setts.filter(func(x): return x.owner == q.nation and x.id != o.loc and x.battle < 0 and w.links[x.id].all(func(n): return w.s.setts[n].owner == q.nation))
		far_.sort_custom(func(x, y): return x.pos.distance_squared_to(t.pos) > y.pos.distance_squared_to(t.pos))
		if far_.is_empty(): break
		if not w._order(o, "defend", far_[0].id): continue
		o["letter"] = Satchel.hold(w, o, far_[0].id)
		w.log_event("dispatch", "The %s has struck camp and gone to %s, on orders with the Marshal's seal under them. The Marshal is dead. Nobody here wrote that." % [o.name, far_[0].name], {"sid": o.loc, "good": false})
		return

# ---------------------------------------------------------------- the empty seat
static func claim(w: World) -> Array: # what speaks for you, in words: two of them are enough, and the seal is worth two
	var q := rec(w)
	var out := []
	if "seal" in q.acts: out.append_array(["You brought the seal, and did not use it.", "Whoever brings a seal back may be asked to keep it. That is in the Statute."])
	if "letter" in q.acts: out.append("You brought the warning%s." % ("" if q.warned else ", if late"))
	if "flour" in q.acts: out.append("%s has eaten, and says so to anybody who will listen." % hamlet(w).name)
	if "back" in q.acts: out.append("You went back up that hill.")
	return out
static func may(w: World) -> bool: return claim(w).size() >= 2
static func take(w: World, how: String, name_: String) -> void: # emergency, term or pass
	var q := rec(w)
	if q.stage != "ride" or q.office != "": return
	if how == "pass" or not may(w): return _other(w, 25.0)
	var s := Chamber.sit(w, q.nation, "Marshal", name_, q.deputy, how == "emergency", 8.0 if how == "emergency" else 24.0)
	s.deputy = q.deputy
	q.holder = name_
	q.office = how
	if how == "term": for x in Court.of(w, q.nation).seats: if not x.has("you"): x.regard = minf(x.regard + 5.0, 100.0)
	Chamber.note(w, "The rider from the beacon holds the Marshal's seal%s." % (", by the emergency clause" if how == "emergency" else ", with a public account"))
	w.log_event("dispatch", "The seal of the Marshal is yours%s. %s will do the work when you are away." % [", for eight days, by the emergency clause" if how == "emergency" else " for a season, with a public account", q.deputy], {"sid": q.town, "good": true})
static func _other(w: World, thanks := 0.0) -> void:
	var q := rec(w)
	var x := Chamber.fill(w, q.nation, "Marshal", q.deputy)
	x.regard = thanks
	q.holder = q.deputy
	q.office = "other"
	if thanks > 0.0: act(w, "pass")
	w.log_event("dispatch", "%s is Marshal now." % q.deputy, {"sid": q.town})

# ---------------------------------------------------------------- hour by hour
static func tick(w: World) -> void:
	var q := rec(w)
	if not on(w): return
	if q.stage == "post":
		if w.s.hour > q.start + 6.0: fall(w)
		return
	if q.raid <= w.s.hour:
		q.raid = INF
		q.taken = q.left
		q.left = []
		if "seal" in q.taken: forged(w)
	var t := below(w)
	if q.end == "":
		var a := w.army(q.host)
		if t.owner != q.nation: q.end = "fell"
		elif t.battle < 0 and not t.has("siege") and (a.is_empty() or a.target != q.sid or a.state in ["retreat", "idle"]): q.end = "held"
		elif w.s.hour > q.start + 24.0 * (18.0 if w.wide() else 10.0): q.end = "open"
	if q.office == "" and (w.s.hour > q.fell + WAIT or town(w).owner != q.nation): _other(w)
	if q.end != "" and q.office != "": q.stage = "telling"
static func skip(w: World) -> void: # let them settle it
	if rec(w).stage == "post": fall(w)
	for i in 24 * 20:
		if not on(w): break
		w.advance(1.0)

# ---------------------------------------------------------------- what is said about it
static func account(w: World) -> Array:
	var q := rec(w)
	var t := below(w)
	var out := ["%s, Marshal, was killed at the beacon above %s%s." % [q.marshal, t.name, ", and held it for longer than it could be held" if q.stood >= 60.0 else ""]]
	out.append("There was one horse. What went on it was %s." % THINGS[q.sent].what)
	if "letter" in q.acts: out.append("The warning came to %s %s." % [town(w).name, "in time" if q.warned else "after the smoke did"])
	elif "letter" in q.taken or "letter" in q.left: out.append("The warning is still in the box, or somebody lit a fire with it.")
	else: out.append("The warning was never delivered.")
	if "seal" in q.acts: out.append("The seal came back in a sock.")
	elif "seal" in q.taken: out.append("They found the seal, and used it once. Once was enough.")
	else: out.append("Nobody has seen the seal.")
	if q.hamlet >= 0: out.append("%s had bread that week." % hamlet(w).name if "flour" in q.acts else "%s was hungry, and is." % hamlet(w).name if hamlet(w).trouble == "hunger" else "%s found flour somewhere else." % hamlet(w).name)
	out.append({"held": "%s stands.", "fell": "%s was taken.", "open": "%s is still waiting for the end of it."}[q.end] % t.name)
	out.append({"emergency": "You took the seal under the emergency clause.", "term": "You took the seal for a season, and said the figures would be read out.", "other": "%s is Marshal%s." % [q.holder, ", because you said so" if "pass" in q.acts else ""]}[q.office])
	return out
