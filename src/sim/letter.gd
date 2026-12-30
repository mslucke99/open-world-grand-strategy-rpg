class_name Letter extends RefCounted
## Written orders for one host of ours: take this or hold that, when to give it up, and where to go then. Until it is over the council's morning plans pass that host by.
## army.letter = {task: "take" or "hold", sid, stop, back, due: when it arrives, caught, got: when it was read, men: how many they were then, at: when they stood there, home}
const HOLD := 8.0            # days a place is held before the order has served its purpose
const STOPS := {"third": "if a third of you are down", "bread": "if the bread runs low", "many": "if more of them come than you can face", "never": ""}
const LOSS := {"careful": 0.25, "kind": 0.29, "proud": 0.36, "bold": 0.43}  # how each temper reads "a third". Your friends read what you wrote
const LEAN := {"careful": 43.0, "kind": 38.0, "proud": 32.0, "bold": 24.0}  # and "low"
const MANY := {"careful": 1.0, "kind": 1.15, "proud": 1.4, "bold": 1.6}     # and "more than you can face"

static func bound(a: Dictionary) -> bool: return a.get("letter", {}).has("got") or a.has("errand")
static func out(w: World) -> Array: return w.s.armies.filter(func(a): return a.has("letter") and a.nation == w.s.player_nation)
static func hosts(w: World, near: Vector2) -> Array:
	var list: Array = w.s.armies.filter(func(a): return a.nation == w.s.player_nation and not a.get("patrol", false) and a.state == "idle" and not a.has("letter") and not Campaign.held(w, a) and a.has("captain"))
	list.sort_custom(func(a, b): return a.pos.distance_squared_to(near) < b.pos.distance_squared_to(near))
	return list
static func places(w: World, a: Dictionary, task: String) -> Array: # what they could be asked to take, or to hold: nearest first
	var me: int = a.nation
	var list: Array = w.s.setts.filter(func(t): return t.battle < 0 and (w.at_war(t.owner, me) if task == "take" else t.owner == me) and w.links[t.id].any(func(n): return (w.s.setts[n].owner == me) if task == "take" else w.at_war(w.s.setts[n].owner, me)) and not w.path_to(a.loc, t.id, me).is_empty() or task == "hold" and t.id == a.loc and t.owner == me)
	list.sort_custom(func(x, y): return x.pos.distance_squared_to(a.pos) < y.pos.distance_squared_to(a.pos))
	if task == "hold": # where soldiers of theirs are about comes first
		var men := {}
		for t in list: men[t.id] = near(w, t.pos, me)
		list = list.filter(func(t): return t.pos.distance_to(a.pos) < w.far(2200.0))
		list.sort_custom(func(x, y): return men[x.id] > men[y.id] if men[x.id] != men[y.id] else x.pos.distance_squared_to(a.pos) < y.pos.distance_squared_to(a.pos))
	return list.slice(0, 5)
static func homes(w: World, a: Dictionary, sid: int) -> Array: # where they could go afterwards
	var list: Array = w.s.setts.filter(func(t): return t.owner == a.nation and t.id != sid and t.type > 0 and t.battle < 0)
	list.sort_custom(func(x, y): return x.pos.distance_squared_to(w.s.setts[sid].pos) < y.pos.distance_squared_to(w.s.setts[sid].pos))
	return list.slice(0, 3)

## What a rider has to pass: 0 to 0.7.
static func risk(w: World, from: Vector2, a: Dictionary) -> float:
	var n: int = w.s.armies.filter(func(o): return w.at_war(o.nation, a.nation) and Geometry2D.get_closest_point_to_segment(o.pos, from, a.pos).distance_to(o.pos) < w.far(240.0)).size()
	return minf(0.03 + 0.17 * n, 0.7)
static func ride(w: World, from: Vector2, a: Dictionary) -> float: return 1.0 + from.distance_to(a.pos) / (World.SPEED * 3.0 * w.pace()) # hours

## What the captain says is wrong with it, if you are there to hear it. "" if nothing is.
static func flaw(w: World, a: Dictionary, q: Dictionary) -> String:
	var t: Dictionary = w.s.setts[q.sid]
	var way := 0.0
	var at: Vector2 = a.pos
	for id in w.path_to(a.loc, q.sid, a.nation):
		way += at.distance_to(w.s.setts[id].pos)
		at = w.s.setts[id].pos
	var days := way / (World.SPEED * w.pace() * 24.0)
	if q.task == "take":
		var ratio: float = a.men / maxf(w.defence(q.sid), 1.0)
		if ratio < 0.95: return "There are more of them behind that wall than there are of us in front of it."
		if a.supply - days * 9.0 < 45.0: return "We would be eating the horses by the time we got there."
		if q.stop == "never" and ratio < 1.5: return "And if it goes wrong? You have left that line empty."
	else:
		if near(w, t.pos, a.nation) > a.men * 1.4 + w.muster_of(q.sid): return "They are there already, and there are a great many of them."
		if t.food < Logistics.STORAGE[t.type] * 0.25: return "The barns there are empty. We should be one more mouth, eight hundred times over."
		if q.stop == "never" and t.type == 0: return "It is a fence and a duck pond. If they mean it, nobody comes back from there."
	if w.links[q.back].any(func(n): return w.at_war(w.s.setts[n].owner, a.nation)) and q.stop != "never": return "%s is on the border itself. We would be running from one fire to another." % w.s.setts[q.back].name
	return ""
static func near(w: World, at: Vector2, me: int) -> float: # hostile soldiers in the field, about a day's march round
	var men := 0.0
	for o in w.s.armies: if w.at_war(o.nation, me) and not o.get("patrol", false) and o.state != "retreat" and o.pos.distance_to(at) < w.far(420.0) and w.s.setts[o.loc].pos.distance_to(o.pos) > 1.0: men += o.men
	return men

static func send(w: World, a: Dictionary, q: Dictionary, from := Vector2.INF, feint := false) -> void: # with no `from` you put it in their hand
	var far_ := from != Vector2.INF
	a["letter"] = {"task": q.task, "sid": q.sid, "stop": q.stop, "back": q.back, "due": w.s.hour + (ride(w, from, a) if far_ else 0.0), "caught": far_ and Chamber.roll(w, ["letter", a.id, int(w.s.hour)]).randf() < risk(w, from, a)}
	if feint: a.letter.merge({"feint": true, "caught": true}, true)
	if not far_: _read(w, a)

static func _say(w: World, a: Dictionary, text: String, good: Variant = null) -> void:
	if a.get("letter", {}).has("forged"): return # you wrote it, and they would hardly write back
	w.log_event("letter", text, {"nation": a.nation, "sid": a.get("letter", {}).get("sid", a.loc), "good": good})
static func _read(w: World, a: Dictionary) -> void:
	var q: Dictionary = a.letter
	if a.state != "idle": # on some errand already: it waits in a pocket for two days
		if w.s.hour > q.due + 48.0:
			_say(w, a, "%s had other orders by the time your letter came." % a.commander)
			a.erase("letter")
		return
	var t: Dictionary = w.s.setts[q.sid]
	var fits: bool = w.at_war(t.owner, a.nation) if q.task == "take" else t.owner == a.nation
	if not fits or not (q.task == "hold" and a.loc == q.sid) and not w._order(a, "attack" if q.task == "take" else "defend", q.sid):
		_say(w, a, "%s has your letter, and it is about a war that has moved on." % a.commander)
		a.erase("letter")
		return
	q["got"] = w.s.hour
	q["men"] = a.men
	_say(w, a, "%s has your letter. The %s goes to %s %s." % [a.commander, a.name, q.task, t.name])

static func tick(w: World) -> void:
	for a in w.s.armies:
		if not a.has("letter"): continue
		var q: Dictionary = a.letter
		if a.nation != w.s.player_nation and not q.has("forged"): a.erase("letter")
		elif q.has("got"): _mind(w, a, q)
		elif q.due <= w.s.hour and not q.caught: _read(w, a)
		elif q.due + (4.0 if q.has("feint") else 24.0) <= w.s.hour and q.caught:
			var gone := Satchel.lure(w, a, q)
			if q.has("feint"): _say(w, a, "They have your letter, as you meant them to. %s" % (gone if gone != "" else "Nobody has moved. Either they do not believe it, or there was nobody to send."), gone != "")
			else: _say(w, a, "Your rider never came to the %s. Somebody else is reading what you wrote to %s. %s" % [a.name, a.commander, gone], false)
			a.erase("letter")

## The orders are read. Every hour they look about them and ask whether this is the hour you meant.
static func _mind(w: World, a: Dictionary, q: Dictionary) -> void:
	if a.state == "fight": return _break_off(w, a, q)
	var t: Dictionary = w.s.setts[q.sid]
	if q.has("home"):
		if a.state == "idle":
			if a.loc != q.back and w.s.setts[q.back].owner == a.nation and not q.has("sent") and w._order(a, "defend", q.back): q["sent"] = true # the rout went elsewhere first
			else: a.erase("letter")
		return
	if q.task == "take":
		if t.owner == a.nation: return _done(w, a, "%s is ours, as you wrote it." % t.name)
		if not w.at_war(t.owner, a.nation) or a.order == "attack" and a.target != q.sid: return _drop(a)
		if a.order != "attack":
			q["home"] = true
			return _say(w, a, "The %s has come away from %s, with %d of the %d who read your letter." % [a.name, t.name, a.men, q.men], false)
	else:
		if t.owner != a.nation:
			q["home"] = true
			return _say(w, a, "%s has fallen. %d of the %s are on the road to %s." % [t.name, a.men, a.name, w.s.setts[q.back].name], false)
		if a.state == "idle" and a.loc == q.sid:
			q.get_or_add("at", w.s.hour)
			if w.s.hour > q.at + HOLD * 24.0 and not t.has("siege"): return _done(w, a, "%s has held %s for eight days, and it is still ours." % [a.commander, t.name])
		elif a.state == "idle" and not w._order(a, "defend", q.sid): return _drop(a)
	var why := _enough(w, a, q)
	if why != "": _leave(w, a, q, why)
static func _drop(a: Dictionary) -> void: a.erase("letter")
static func _done(w: World, a: Dictionary, text: String) -> void:
	_say(w, a, text, true)
	if not a.letter.has("forged"): Comrades.gain(a.captain, 8.0)
	a.erase("letter")

static func _third(a: Dictionary) -> float: return 0.33 if Comrades.friend(a) else LOSS[Comrades.temper(a.captain)]
## On the ladders, with a third of them down. Whoever leads the assault can call it off, and they come away in order. Not over your head, if you are there.
static func _break_off(w: World, a: Dictionary, q: Dictionary) -> void:
	if q.task != "take" or q.stop != "third" or q.has("home"): return
	var b := w.battle(w.s.setts[q.sid].battle)
	if b.is_empty() or b.live or not a.id in b.armies or b.armies.any(func(id): return w.army(id).men > a.men) or b.atk_men > b.atk0 * (1.0 - _third(a)): return
	if w.assault_outcome(b) >= 0 or b.def_men < b.def0 * 0.35: return # it is all but over
	b["orderly"] = true
	w.end_battle(b, false)
	q["home"] = true
	_say(w, a, "%s has done as you wrote: a third of them were down, so the ladders came away from %s and the %s with them. %d men are still with it." % [a.commander, w.s.setts[q.sid].name, a.name, a.men])

static func _enough(w: World, a: Dictionary, q: Dictionary) -> String:
	var k := Comrades.temper(a.captain)
	var exact := Comrades.friend(a)
	match q.stop:
		"third": if a.men < q.men * (1.0 - _third(a)): return "%d of them were down" % (q.men - a.men)
		"bread": if a.supply < (35.0 if exact else LEAN[k]) and (a.state != "idle" or w.s.setts[q.sid].has("siege")): return "the bread was nearly gone"
		"many":
			if a.state in ["muster", "march"] and a.pos.distance_to(w.s.setts[q.sid].pos) > w.far(600.0): return ""
			var men: float = a.men + (w.muster_of(q.sid) if q.task == "hold" else 0.0)
			for o in w.s.armies: if o.id != a.id and o.nation == a.nation and o.target == q.sid and o.state == "siege": men += o.men
			if near(w, w.s.setts[q.sid].pos, a.nation) > men * (1.2 if exact else MANY[k]): return "there were too many of them"
	return ""
static func _leave(w: World, a: Dictionary, q: Dictionary, why: String) -> void:
	var t: Dictionary = w.s.setts[q.sid]
	q["home"] = true
	var ring: bool = q.task == "hold" and t.get("siege", {}).get("ring", 0.0) >= 0.5 and a.loc == q.sid
	if ring: a.men *= 0.9 # out by night, past the fires, and not all of them
	if Comrades.temper(a.captain) == "kind": a["heart"] = minf(a.get("heart", 0.6) + 0.1, 1.0) # nobody was left lying
	var back: Dictionary = w.s.setts[q.back]
	a.erase("road_leg")
	if back.owner != a.nation: w._retreat(a)
	elif a.state == "idle" and not ring: w._order(a, "defend", q.back)
	else: w._redirect(a, "defend", q.back)
	_say(w, a, "%s has done as you wrote: %s, so the %s left %s%s and goes to %s. %d men are still with it." % [a.commander, why, a.name, t.name, " by night, through the ring," if ring else "", back.name, a.men])

static func text(w: World, q: Dictionary) -> String: # as it is written
	var what := "Take %s." % w.s.setts[q.sid].name if q.task == "take" else "Go to %s and hold it until I send word, or for eight days." % w.s.setts[q.sid].name
	return what + (" There is no line here about coming back." if q.stop == "never" else " %s, leave it, and go to %s. I would sooner have you than the place." % [STOPS[q.stop].left(1).to_upper() + STOPS[q.stop].substr(1), w.s.setts[q.back].name])
