class_name Satchel extends RefCounted
## The enemy writes letters too. About every other host that is sent against us waits for a rider from its capital with the orders in a satchel.
## Stop the rider and the host stays where it is. Change a line, and it goes with your orders in its captain's coat, unless the captain looks twice.
## w.s.rider = {nation, host, sid, line, long, left: hour it set out, stopped, at: where, read}. One at a time.
const SPEED := 240.0         # metres an hour, and a horse can keep up with that
const DOUBT := {"careful": 0.45, "kind": 0.28, "proud": 0.18, "bold": 0.12}
const CALLED := 0.45          # of a full garrison: who comes in from the country, if there is time to ring the bells
const STAY := 60.0           # hours a host waits for orders that did not come

static func now(w: World) -> Dictionary: return w.s.get("rider", {})
static func pace(w: World) -> float: return SPEED * w.pace()
static func host(w: World) -> Dictionary: # the host that is waiting, if it still is
	var a := w.army(now(w).get("host", -1))
	return a if not a.is_empty() and a.state == "muster" and a.order == "attack" and a.target == now(w).sid else {}

static func tick(w: World) -> void:
	var q := now(w)
	if not q.is_empty():
		if q.get("stopped", false):
			if w.s.hour > q.since + 10.0 or host(w).is_empty(): w.s.rider = {} # somebody comes looking, and the orders are written again
		elif w.s.hour >= q.left + q.long / pace(w) or host(w).is_empty(): w.s.rider = {}
		return
	var me: int = w.s.player_nation
	for a in w.s.armies:
		if a.state != "muster" or a.order != "attack" or a.nation == me or a.get("patrol", false) or a.has("letter") or a.until - w.s.hour < 30.0 or w.s.setts[a.target].owner != me: continue
		if Chamber.roll(w, ["rider", a.id, int(a.until)]).randf() > 0.55: continue
		var line := route(w, a)
		var long := length(line)
		if long < w.far(500.0) or long / pace(w) > a.until - w.s.hour - 2.0: continue
		w.s["rider"] = {"nation": a.nation, "host": a.id, "sid": a.target, "line": line, "long": long, "left": w.s.hour}
		return

static func route(w: World, a: Dictionary) -> PackedVector2Array:
	var from: int = w.nation(a.nation).capital
	return road(w, from, a.loc, a.nation) if w.s.setts[from].owner == a.nation else PackedVector2Array()
static func road(w: World, from: int, to: int, nat: int) -> PackedVector2Array: # bends and all
	var out := PackedVector2Array()
	for id in w.path_to(from, to, nat):
		var x: Dictionary = w.s.setts[mini(from, id)]
		var y: Dictionary = w.s.setts[maxi(from, id)]
		for k in 13:
			var p := Land.road_point(x.pos, y.pos, (k if from < id else 12 - k) / 12.0)
			if out.is_empty() or out[-1].distance_to(p) > 1.0: out.append(p)
		from = id
	return out
static func length(line: PackedVector2Array) -> float:
	var n := 0.0
	for i in range(1, line.size()): n += line[i].distance_to(line[i - 1])
	return n
static func along(line: PackedVector2Array, far_: float) -> Vector2:
	for i in range(1, line.size()):
		var d := line[i].distance_to(line[i - 1])
		if far_ <= d: return line[i - 1].lerp(line[i], far_ / maxf(d, 0.01))
		far_ -= d
	return line[-1]
static func at(w: World) -> Vector2:
	var q := now(w)
	return q.at if q.get("stopped", false) else along(q.line, clampf((w.s.hour - q.left) * pace(w), 0.0, q.long))

## Where to wait: the nearest bit of the road that you could reach first. {} if there is none. {pos, hours}
static func meet(w: World, here: Vector2) -> Dictionary:
	var q := now(w)
	if q.is_empty() or q.get("stopped", false): return {}
	var best := {}
	var gone: float = (w.s.hour - q.left) * pace(w)
	for i in 24:
		var d: float = gone + (q.long - gone) * (i + 1) / 24.0
		var p := along(q.line, d)
		var hours := (d - gone) / pace(w)
		if p.distance_to(here) / (pace(w) * 1.05) > hours - 0.2: continue
		if best.is_empty() or p.distance_to(here) < best.pos.distance_to(here): best = {"pos": p, "hours": hours}
	return best

static func stop(w: World, where: Vector2) -> void: now(w).merge({"stopped": true, "at": where, "since": w.s.hour}, true)
static func doubt(w: World, speech: int, coat: bool) -> float: # that the captain looks twice
	var a := host(w)
	if a.is_empty() or not a.has("captain"): return 0.0
	return clampf(DOUBT[Comrades.temper(a.captain)] + 0.1 + (0.1 if coat else 0.0) - 0.025 * speech, 0.03, 0.9)
static func quiet(w: World) -> Dictionary: # somewhere of theirs where nothing is happening
	var q := now(w)
	var list: Array = w.s.setts.filter(func(t): return t.owner == q.nation and t.battle < 0 and not t.has("siege") and w.links[t.id].all(func(n): return w.s.setts[n].owner == q.nation) and not w.path_to(host(w).get("loc", t.id), t.id, q.nation).is_empty())
	list.sort_custom(func(x, y): return x.pos.distance_squared_to(w.s.setts[q.sid].pos) > y.pos.distance_squared_to(w.s.setts[q.sid].pos))
	return list[mini(2, list.size() - 1)] if not list.is_empty() else {}

static func helpers(w: World, sid: int) -> Array: # hosts of ours that could be there first
	var t: Dictionary = w.s.setts[sid]
	var list: Array = w.s.armies.filter(func(o): return o.nation == t.owner and not o.get("patrol", false) and o.state == "idle" and o.men > 250.0 and not o.has("letter") and not Campaign.held(w, o) and o.pos.distance_to(t.pos) < w.far(1800.0))
	list.sort_custom(func(x, y): return x.pos.distance_squared_to(t.pos) < y.pos.distance_squared_to(t.pos))
	return list.slice(0, 2)

## what: "keep", "warn" (let it go on, and be there first) or "place" (send them somewhere else entirely). Says whether it worked.
static func use(w: World, what: String, speech := 0, coat := false) -> bool:
	var a := host(w)
	var q := now(w)
	if a.is_empty(): return false
	var t: Dictionary = w.s.setts[q.sid]
	if what == "keep":
		w._idle(a, STAY)
		w.s.rider = {}
		w.log_event("satchel", "The %s of the %s has struck its tents and pitched them again. No orders came, and nobody marches on %s." % [a.name, w.nation(a.nation).adj, t.name], {"to": w.s.player_nation, "sid": t.id, "good": true})
		return true
	if what == "warn":
		var went := warn(w, t.id)
		w.s.rider = {}
		w.log_event("satchel", "%s knows the day and the hour. %s will be waiting there." % [t.name, " and ".join(went) if not went.is_empty() else "Nobody but its own people"], {"to": w.s.player_nation, "sid": t.id, "good": true})
		return true
	var seen := Chamber.roll(w, ["seal", a.id, int(w.s.hour)]).randf() < doubt(w, speech, coat)
	var other := quiet(w)
	w.s.rider = {}
	if seen or other.is_empty():
		w.log_event("satchel", "%s held your letter up to a candle, and laughed. The %s marches on %s as it was going to." % [a.commander, a.name, t.name], {"to": w.s.player_nation, "sid": t.id, "good": false})
		return false
	if not w._order(a, "defend", other.id): return false
	a["letter"] = hold(w, a, other.id)
	w.log_event("satchel", "%s has read your letter, and believes it. The %s is on its way to %s, to guard it against nobody." % [a.commander, a.name, other.name], {"to": w.s.player_nation, "sid": t.id, "good": true})
	return true

## A letter of ours that they caught. If it names a place of theirs, the nearest host with nothing to do goes to guard it. Says who went, or "".
static func lure(w: World, a: Dictionary, q: Dictionary) -> String:
	var t: Dictionary = w.s.setts[q.sid]
	if q.task != "take" or not w.at_war(t.owner, a.nation): return ""
	var list: Array = w.s.armies.filter(func(o): return o.nation == t.owner and not o.get("patrol", false) and o.state == "idle" and o.loc != t.id and not o.has("letter") and o.has("captain") and o.pos.distance_to(t.pos) < w.far(2200.0))
	list.sort_custom(func(x, y): return x.pos.distance_squared_to(t.pos) < y.pos.distance_squared_to(t.pos))
	if list.is_empty(): return ""
	var o: Dictionary = list[0]
	if Chamber.roll(w, ["lure", o.id, int(w.s.hour)]).randf() < DOUBT[Comrades.temper(o.captain)] or not w._order(o, "defend", t.id): return ""
	o["letter"] = hold(w, o, t.id)
	return "The %s has left %s to guard %s against you." % [o.name, w.s.setts[o.loc].name, t.name]
static func hold(w: World, o: Dictionary, sid: int) -> Dictionary: return {"task": "hold", "sid": sid, "stop": "never", "back": sid, "due": w.s.hour, "caught": false, "got": w.s.hour, "men": o.men, "forged": true}
static func warn(w: World, sid: int) -> Array: # the bells ring. Which hosts are on their way there
	var t: Dictionary = w.s.setts[sid]
	var went := []
	for o in helpers(w, sid):
		var homes := Letter.homes(w, o, t.id)
		Letter.send(w, o, {"task": "hold", "sid": t.id, "stop": "third", "back": homes[0].id if not homes.is_empty() else o.loc}) # in writing, or the council would have them somewhere else by morning
		if not o.has("letter"): continue
		if o.state == "muster": o.until = w.s.hour + 1.0 # they sleep in their boots tonight
		went.append("%she %s" % ["T" if went.is_empty() else "t", o.name])
	t.garrison = minf(t.garrison + CALLED * World.CAP[t.type], maxf(t.garrison, World.CAP[t.type] * 1.3)) # and the county has a day to come in
	return went
