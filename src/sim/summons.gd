class_name Summons extends RefCounted
## A letter in the first hours, and after it one suggestion at a time, from an officer who has noticed that you get about. Nothing waits on any of it: whatever
## you have done already counts, in any order, and you can ask to be left alone.
## w.s.summons = {step, seen: {table, warden}, read: bool, off: bool}
const STEPS := ["table", "deed", "quarter", "warden", "captain", "hold"]
const ABOUT := {
	"table": {"do": "Look at the war table of %s", "why": "\"Outside the hall there is a table with the whole county on it. Come and look at it. Everybody who has ever changed anything here started by being annoyed at that table.\"", "gold": 30, "inf": 5.0},
	"deed": {"do": "Do one of the things on a war table", "why": "\"Pick one. Any of them. Then come back and see which block of wood has moved.\"", "gold": 40, "inf": 5.0},
	"quarter": {"do": "Help somebody who speaks for a quarter of %s", "why": "\"A city is four or five villages that share a wall. Each has somebody who speaks for it. When the tents go up, it matters whether they like us.\"", "gold": 30, "inf": 4.0},
	"warden": {"do": "Speak with the Warden in %s", "why": "\"The Warden gives one order at a time for three counties. It could be yours. They listen to counties, so do something for a county first.\"", "gold": 40, "inf": 5.0},
	"captain": {"do": "Sit down to supper with a captain, by %s", "why": "\"Find a host of ours that is resting and stay until dusk. They march for people they have eaten with. I should know.\"", "gold": 40, "inf": 5.0},
	"hold": {"do": "Take something on: a city's keys, a campaign, or a charter", "why": "\"I have run out of small things to tell you. Ask at a table for the keys of a city. Or ask a Warden to plan a campaign, or to bring three cities together. After that it is you who sends the letters.\"", "gold": 120, "inf": 12.0}}

static func of(w: World) -> Dictionary: return w.s.get_or_add("summons", {"step": 0, "seen": {}, "read": false, "off": false})
static func now(w: World) -> String: # what is suggested, once the letter has come
	var q := of(w)
	return STEPS[q.step] if q.read and not q.off and q.step < STEPS.size() else ""
static func seen(w: World, what: String) -> void: of(w).seen[what] = true

static func done(w: World, k: String) -> bool:
	match k:
		"table", "warden": return of(w).seen.has(k)
		"deed": return not w.s.get("ledger", []).is_empty()
		"quarter": return w.s.setts.any(func(t): return t.get("quarters", {}).values().any(func(x): return x.like > 0.0))
		"captain": return not Comrades.ours(w).is_empty()
		"hold": return not Keys.mine(w).is_empty() or not w.s.get("campaign", {}).is_empty() or w.s.provinces.any(func(p): return p.get("charter", {}).get("by", "") == "you")
	return false
## The next suggestion that has not been followed yet. Returns those that have just been: [step].
static func turn(w: World) -> Array:
	var out := []
	var q := of(w)
	while now(w) != "" and done(w, now(w)):
		out.append(now(w))
		q.step += 1
	return out

static func where(w: World, k: String, from: Vector2) -> Dictionary: # {pos, name}, or {} if it could be anywhere
	var me: int = w.s.player_nation
	var near := func(ok: Callable) -> Dictionary: return w.nearest_sett(from, func(t): return t.owner == me and t.battle < 0 and ok.call(t))
	var t := {}
	match k:
		"table", "deed", "quarter": t = near.call(func(x): return x.seat)
		"warden": t = near.call(func(x): return x.seat and Warden.is_capital(w, x))
		"captain":
			var hosts: Array = w.s.armies.filter(func(a): return a.nation == me and not a.get("patrol", false) and a.state == "idle" and a.loc >= 0)
			if hosts.is_empty(): return {}
			hosts.sort_custom(func(a, b): return a.pos.distance_squared_to(from) < b.pos.distance_squared_to(from))
			return {"pos": hosts[0].pos, "name": w.s.setts[hosts[0].loc].name}
	return {"pos": t.pos, "name": t.name} if not t.is_empty() else {}
static func text(w: World, k: String, from: Vector2) -> String:
	var at := where(w, k, from)
	return ABOUT[k].do % at.get("name", "any city") if "%s" in ABOUT[k].do else ABOUT[k].do
static func officer(w: World, from: Vector2) -> String:
	var at := w.nearest_sett(from, func(t): return t.owner == w.s.player_nation and t.seat)
	return Seats.officer(w, at) if not at.is_empty() else "somebody at a war table"

## What is going on right now that one person on foot could change, most pressing first: [{text, why, pos, name, soon}]. All of it is read off the world, so it
## is there whether or not anybody has told you about it. `soon` is how many hours are left, or INF.
static func calls(w: World, from: Vector2) -> Array:
	var out := []
	var me: int = w.s.player_nation
	var put := func(text_: String, why: String, t: Dictionary, soon := INF) -> void: out.append({"text": text_, "why": why, "pos": t.pos, "name": t.name, "soon": soon})
	var bad := Menace.now(w)
	if not bad.is_empty() and bad.state == "laying": put.call("Undo the campaign against %s" % w.s.setts[bad.sid].name, "Every piece of it you take apart is a host that stays at home.", w.s.setts[bad.sid], bad.day - w.s.hour)
	for p in w.s.provinces: # your word
		var v: Dictionary = p.get("vouch", {})
		if v.get("nation", -1) == me and Warden.level(w.s.setts[v.sid], v.what) < v.floor + 0.05: put.call("Keep your word about %s" % w.s.setts[v.sid].name, "It is close to being worse off than you said it would be.", w.s.setts[v.sid], v.until - w.s.hour)
	var keys := Keys.mine(w)
	if not keys.is_empty() and not keys.waiting.is_empty(): put.call("Hear the people waiting in %s" % w.s.setts[keys.sid].name, "You have the keys, and they are in front of your hall.", w.s.setts[keys.sid], 90.0)
	for t in w.s.setts:
		var loaf := LastLoaf.now(w, t)
		if loaf != "": put.call({"queue": "Stand in the doorway in %s", "count": "Find sixty sacks in %s", "vote": "Go to the fires in %s"}[loaf] % t.name, {"queue": "There is a queue in front of the hall, and food for a few days.", "count": "The stores do not add up, and somebody knows why.", "vote": "The quarters are voting tonight on whether to open the gates."}[loaf], t, 10.0)
	for t in w.s.setts: if MarketDay.coming(w, t) and t.pos.distance_to(from) < w.far(1300.0):
		var wait := MarketDay.due(w, t)
		put.call("Stand with the buyers in %s" % t.name, "It is market day%s. Boots, oxen and spears go to whoever bids, and not everybody there bids for us." % ["", " tomorrow"][wait], t, wait * 24.0 + MarketDay.TO - fmod(w.s.hour, 24.0))
	var ride := Satchel.meet(w, from)
	if not ride.is_empty() and ride.pos.distance_to(from) < w.far(3200.0 if Lanes.hears(w) else 1100.0):
		put.call("Stop a rider of the %s" % w.nation(Satchel.now(w).nation).adj, "He has orders for a host of theirs in his satchel, and passes there in about %d hours." % ceili(ride.hours), {"pos": ride.pos, "name": "the road"}, ride.hours)
	var plan := Campaign.now(w)
	if Dissent.open(w): put.call("Settle the quarrel of two captains in %s" % w.s.setts[plan.from].name, "Both of them are marching on %s, and only one plan can be used." % w.s.setts[plan.sid].name, w.s.setts[plan.from], plan.day - w.s.hour)
	elif Campaign.laying(w) and Campaign.ready(w) < Campaign.WORK.size(): put.call("Get ready for %s" % w.s.setts[plan.sid].name, "%d of 5 things are done. Every two of them are one more host." % Campaign.ready(w), w.s.setts[plan.sid], plan.day - w.s.hour)
	var q := Strike.now(w)
	if not q.is_empty(): put.call("End the strike in %s" % w.s.setts[q.sid].name, "Until somebody does, %s." % Strike.TRADES[q.trade].bad, w.s.setts[q.sid], q.until - w.s.hour)
	var near: Array = w.s.setts.filter(func(t): return t.owner == me and t.pos.distance_to(from) < w.far(1800.0))
	var thin := Relief.hungriest(w, near.filter(func(t): return Warden.level(t, "bread") < 0.3))
	if not thin.is_empty() and Relief.coming(w, thin.id).is_empty(): put.call("Get bread to %s" % thin.name, "Its stores stand at %d in a hundred. A war table will send wagons, if somebody rides with them." % roundi(Warden.level(thin, "bread") * 100.0), thin)
	for h in w.s.get("hamlets", []): # one that knows you, and has room
		if h.right < 15.0 or h.houses >= Hamlets.MOST or h.empty > 0.0 or h.trouble != "" or h.stores < 30.0 or w.s.hour < h.get("came", -999.0) + 96.0 or h.pos.distance_to(from) > w.far(1800.0): continue
		var full := Hamlets.roofless(w, h)
		if full.is_empty(): continue
		put.call("Find a roof in %s for six people" % h.name, "They are sleeping in the street in %s, and %s has bread to spare." % [full.name, h.name], h)
		break
	for h in w.s.get("hamlets", []):
		if h.houses < Hamlets.MOST or h.empty > 0.0 or Founding.block(w, h) != "": continue
		put.call("Give %s a founding writ" % h.name, "Twelve houses and a fence. It could be a village, known for whatever you choose.", h)
		break
	out.sort_custom(func(a, b): return a.soon < b.soon)
	return out
