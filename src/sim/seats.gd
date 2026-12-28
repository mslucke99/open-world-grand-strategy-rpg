class_name Seats extends RefCounted
## Where your own deeds meet the war. Every county seat has a table with the war on it, and somebody who will tell you what is worth doing.
## Four things are kept: w.s.ledger, what you did and what came of it; sett.cause, the quarters of an enemy town that have promised you
## something; sett.work, the great work of a county seat; fort.drawn, whose engineers have seen a drawing of the walls.

# ---------------------------------------------------------------- what came of it
## Write down something you did that the war will feel. When it is felt, `echo` says so.
static func mark(w: World, kind: String, sid: int, text: String) -> void:
	var all: Array = w.s.get_or_add("ledger", [])
	all.push_front({"h": w.s.hour, "kind": kind, "sid": sid, "text": text, "came": ""})
	if all.size() > 60: all.pop_back()

const ECHO := { # which deeds a turn of the war can be put down to, and for how many days
	"hunger": [["stores"], 14.0], "held": [["stores", "raise", "aid", "mend", "guard", "grain", "bread"], 20.0], "won": [["walls", "sabotage", "gate", "pledge", "stores", "wreck", "campaign"], 30.0]}
static func echo(w: World, kind: String, data: Dictionary) -> Dictionary: # {text, n} when you had a hand in this, or {}
	var sid: int = data.get("sid", -1)
	var me: int = w.s.player_nation
	var why := ""
	if sid < 0: return {}
	if kind == "held" and data.has("hungry") and w.s.setts[sid].owner == me: why = "hunger" if data.hungry else "held"
	elif kind == "held" and data.get("to", -1) == me: why = "held"
	elif kind == "capture" and data.get("to", -1) == me: why = "won"
	if why == "": return {}
	var mine: Array = w.s.get("ledger", []).filter(func(q): return q.sid == sid and q.came == "" and q.kind in ECHO[why][0] and w.s.hour - q.h < ECHO[why][1] * 24.0)
	if mine.is_empty(): return {}
	var t: Dictionary = w.s.setts[sid]
	var end: String = {"hunger": "The siege of %s was given up, for want of food" % t.name, "held": "%s held" % t.name, "won": "%s is ours" % t.name}[why]
	for q in mine: q.came = end
	var said := []
	for q in mine: if not q.text in said and said.size() < 3: said.append(q.text)
	return {"text": "%s. You had a hand in that: %s." % [end, "; ".join(said)], "n": mini(mine.size(), 3)}

static func hand(w: World, sid: int) -> Array: return w.s.get("ledger", []).filter(func(q): return q.sid == sid) # everything you have done that touched this place

# ---------------------------------------------------------------- numbers worth showing
static func force(w: World, sid: int, nat: int) -> float: # what a council could bring against a place in the next days
	var t: Dictionary = w.s.setts[sid]
	var men: Array = w.s.armies.filter(func(a): return a.nation == nat and not a.get("patrol", false) and a.state != "fight" and (a.target == sid or a.pos.distance_to(t.pos) < w.far(1500.0))).map(func(a): return a.men * Logistics.army_strength(a))
	men.sort()
	men.reverse()
	var sum := 0.0
	for i in mini(men.size(), 3): sum += men[i]
	return sum
static func storm(w: World, sid: int, nat: int) -> float: # the chance, if they went at the walls today
	return Siege.chance(force(w, sid, nat), w.muster_of(sid) * Siege.wall(w, w.s.setts[sid], nat))
static func stay(w: World, a: Dictionary) -> float: # days until a host outside our walls has to go home, if nothing reaches it
	return maxf(a.supply - 12.0, 0.0) * w.thrift() / 1.05 / 24.0
static func pct(x: float) -> String: return "%d%%" % roundi(x * 100.0)

# ---------------------------------------------------------------- the table
static func seat_of(w: World, t: Dictionary) -> Dictionary: return w.s.setts[w.s.counties[t.county].seat]
static func county(w: World, t: Dictionary) -> Dictionary: return w.s.counties[t.county]
static func officer(w: World, t: Dictionary) -> String: # who stands at the table. The same person every time
	var r := Chamber.roll(w, ["castellan", t.id, t.owner])
	return "%s %s" % [World._FIRST[r.randi() % World._FIRST.size()], World._LAST[r.randi() % World._LAST.size()]]

## What is worth doing from here, read off the war as it stands: [{type, text, why, gain, gold, inf, sid, ...}]. `text` names one job for as long as it lasts.
static func orders(w: World, sid: int) -> Array:
	var t: Dictionary = w.s.setts[sid]
	var nat: int = t.owner
	var out := []
	var hosts: Array = w.s.armies.filter(func(a): return w.at_war(a.nation, nat) and not a.get("patrol", false) and a.order == "attack" and a.target >= 0 and w.s.setts[a.target].owner == nat and (a.state == "siege" or a.state == "march" and a.known) and a.supply > 20.0 and a.pos.distance_to(t.pos) < w.far(2600.0))
	hosts.sort_custom(func(a, b): return a.pos.distance_squared_to(t.pos) < b.pos.distance_squared_to(t.pos))
	for a in hosts.slice(0, 1):
		var x: Dictionary = w.s.setts[a.target]
		var less: Dictionary = a.duplicate()
		less.supply = maxf(a.supply - 40.0, 0.0)
		out.append({"type": "stores", "army": a.id, "sid": x.id, "gold": 90, "inf": 12, "text": "Burn the stores of the %s, %s %s" % [a.name, "outside" if a.state == "siege" else "bound for", x.name],
			"why": "%d men are %s %s. An army goes home when its wagons are empty. Their fires burn low after dark, and so do their sentries." % [a.men, "camped outside" if a.state == "siege" else "on the road to", x.name],
			"gain": "They have food for %.1f days. One good fire leaves them %.1f." % [stay(w, a), stay(w, less)]})
	var sold := Intrigue.active(w)
	if not sold.is_empty() and sold.owner == nat and sold.pos.distance_to(t.pos) < w.far(3400.0):
		var q := Intrigue.mole(sold)
		var next: float = q.since + Intrigue.STEPS[mini(q.step, 2)] * 24.0 - w.s.hour
		out.append({"type": "mole", "sid": sold.id, "gold": 120, "inf": 16, "text": "Find who has sold %s" % sold.name,
			"why": "Somebody inside %s is in the pay of the %s. Ask those who speak for the quarters what they have seen, and then look at people's hands." % [sold.name, w.nation(q.nation).adj],
			"gain": "Unless they are found, in about %d days %s" % [maxi(ceili(next / 24.0), 1), ["a tenth of the garrison will desert.", "a quarter of the stores will be sand.", "the enemy will have drawings of the walls."][mini(q.step, 2)]]})
	var c := county(w, t)
	var near: Array = w.s.get("hamlets", []).filter(func(h): return h.county == c.id and h.empty <= 0.0)
	var room: float = World.CAP[t.type] * 1.3 - t.garrison
	if not near.is_empty() and w.s.hour > c.get("raised", -999.0) + 24.0 * 18.0 and room > 25.0:
		var n := 0.0
		for h in near: n += comers(h)
		out.append({"type": "raise", "sid": sid, "gold": 40, "inf": 9, "asked": [], "men": 0, "text": "Raise the county of %s" % c.name,
			"why": "The hamlets of %s have sent nobody yet, because nobody has asked them. They would sooner be asked by a person than by a notice." % c.name,
			"gain": "%d stand on these walls. The hamlets could send about %d more, or they could fill up one of our hosts." % [t.garrison, n]})
	var foes: Array = w.s.setts.filter(func(x): return x.type > 0 and w.at_war(x.owner, nat) and x.pos.distance_to(t.pos) < w.far(3400.0))
	foes.sort_custom(func(a, b): return a.pos.distance_squared_to(t.pos) < b.pos.distance_squared_to(t.pos))
	var plan := Campaign.now(w)
	if not plan.is_empty() and plan.nation == nat: # what a campaign needs comes before what is merely near
		var x: Dictionary = w.s.setts[plan.sid]
		if w.at_war(x.owner, nat):
			foes.erase(x)
			foes.push_front(x)
	var plain: Array = foes.filter(func(x): return not nat in Siege.fort(w, x).get("drawn", []))
	if not plain.is_empty():
		var x: Dictionary = plain[0]
		var now := storm(w, x.id, nat)
		out.append({"type": "walls", "sid": x.id, "gold": 110, "inf": 12, "seen": [], "text": "Draw the walls of %s" % x.name,
			"why": "Our engineers have never been inside %s. Go in, stand by each of the four gates long enough to draw it, and do not let the watch see you doing it." % x.name,
			"gain": "If the hosts within reach stormed it today they would have %s chance in a hundred. With drawings, %s." % [_count(now), _count(_with_drawings(w, x, nat))]})
	var seats := foes.filter(func(x): return x.seat)
	if not seats.is_empty():
		var x: Dictionary = seats[0]
		var q := county(w, x)
		var get_: Array = Boons.swing(w, x.id, nat, {}).notes
		out.append({"type": "cause", "sid": x.id, "gold": 350, "inf": 30, "text": "Win over the people of %s" % x.name,
			"why": "%s is the seat of %s. It can be stormed, and then it is ours with a hole in it. Or its own people can open it. Help the ones who speak for its quarters until they trust you, and ask each of them for one thing." % [x.name, q.name],
			"gain": "It has %d on the walls. Taken from inside, it keeps its walls, its stores and its great work.%s" % [x.garrison, " We would gain: %s." % ", ".join(get_) if not get_.is_empty() else ""]})
	var built: Array = foes.filter(func(x): return x.get("work", {}).get("state", "") == "done")
	if not built.is_empty():
		var x: Dictionary = built[0]
		var k: Dictionary = WORKS[x.work.kind]
		out.append({"type": "wreck", "sid": x.id, "gold": 140, "inf": 14, "text": "Wreck %s of %s" % [k.name, x.name], "why": "They have %s in %s, and it is worth more to them than a host. It is wood, most of it. Go after dark." % [k.name, x.name],
			"gain": "Across %s, %s. Without it, nothing of the kind for twenty days." % [county(w, x).name, k.does]})
	var posts: Array = w.s.posts.filter(func(p): return p.owner >= 0 and w.at_war(p.owner, nat) and p.pos.distance_to(t.pos) < w.far(1700.0))
	if not posts.is_empty():
		var p: Dictionary = posts[0]
		out.append({"type": "post", "post": p.id, "gold": 60, "inf": 6, "text": "Take back %s" % w.logistics.post_name(p), "why": "The %s are sitting on it. Our wagons go the long way round, or do not go." % w.nation(p.owner).adj,
			"gain": "Four days of open road between %s and %s." % [w.s.setts[p.a].name, w.s.setts[p.b].name]})
	for o in out: o["from"] = sid
	return out
static func _count(x: float) -> String: return "no" if x < 0.01 else str(roundi(x * 100.0))
static func _with_drawings(w: World, x: Dictionary, nat: int) -> float:
	var f := Siege.fort(w, x)
	var was: Array = f.get("drawn", [])
	f["drawn"] = was + [nat]
	var out := storm(w, x.id, nat)
	f["drawn"] = was
	return out

static func comers(h: Dictionary) -> int: return roundi(h.houses * (6.0 + 8.0 * clampf(h.right / 70.0, 0.0, 1.0))) # who would come if you asked them nicely

## Is this still worth doing? "" while it is, or what to tell whoever took it on.
static func stale(w: World, c: Dictionary) -> String:
	match c.type:
		"stores":
			var a := w.army(c.army)
			if a.is_empty() or a.order != "attack" or a.target != c.sid or not a.state in ["muster", "march", "siege", "fight"]: return "The host you were sent after has gone home"
		"walls", "cause", "wreck":
			if c.type == "cause" and w.s.setts[c.sid].owner == w.s.player_nation: return ""
			if not w.at_war(w.s.setts[c.sid].owner, w.s.player_nation): return "%s is not an enemy town any more" % w.s.setts[c.sid].name
			if c.type == "wreck" and w.s.setts[c.sid].get("work", {}).get("state", "") != "done": return "Somebody got there before you"
		"raise", "master": if w.s.setts[c.sid if c.type == "raise" else c.seat].owner != w.s.player_nation: return "%s is not ours any more" % w.s.setts[c.sid if c.type == "raise" else c.seat].name
		"mole": if not w.s.setts[c.sid].has("mole"): return "Whoever it was has left %s" % w.s.setts[c.sid].name
		"post": if w.s.posts[c.post].owner < 0 and w.s.hour > w.s.posts[c.post].until + 24.0: return "They have left the road of their own accord"
	return ""

static func drawn(w: World, sid: int, nat: int) -> void:
	var f := Siege.fort(w, w.s.setts[sid])
	if not nat in f.get_or_add("drawn", []): f.drawn.append(nat)
	if not nat in f.known: f.known.append(nat)

## The people the hamlets sent have to be put somewhere. host: an army id, or -1 for the walls. home: how many were promised they could go back.
static func swear_in(w: World, sid: int, men: int, host: int, home: int) -> void:
	var t: Dictionary = w.s.setts[sid]
	var a := w.army(host)
	if a.is_empty(): t.garrison += men
	else: a.men = minf(a.men + men, World.ARMY_MAX)
	county(w, t)["raised"] = w.s.hour
	if home > 0: w.s.get_or_add("promised", []).append({"sid": sid, "host": host, "men": home, "due": w.s.hour + 24.0 * 30.0})

# ---------------------------------------------------------------- a town that opens itself
const PLEDGES := {
	"citadel": {"ask": "Ask the watch's families to keep them at home", "does": "One in six of the garrison is ill, and stays ill", "said": "\"My son has a fever. So has everyone on his stair. It will last exactly as long as you need it to.\""},
	"merchants": {"ask": "Ask them to sell the garrison's grain to somebody else", "does": "A quarter of the stores leaves by the back door", "said": "\"Four hundred sacks. They will find the ledgers perfect. The ledgers were always perfect.\""},
	"crafts": {"ask": "Ask the guild how it built the walls", "does": "We learn the flaw in the walls, and the worst stretch gets worse", "said": "\"Every wall has one place its masons do not talk about. Bring that lamp here.\""},
	"yard": {"ask": "Ask the yard where the wall was mended with rubble", "does": "We learn the flaw in the walls, and the worst stretch gets worse", "said": "\"They paid for stone. I have the bill. I can show you the rubble as well.\""},
	"temple": {"ask": "Ask them what they will preach if the engines come", "does": "The town will not hold out as long in a siege", "said": "\"That nobody was ever saved by a wall. It has the advantage of being true.\""},
	"chapel": {"ask": "Ask them what they will preach if the engines come", "does": "The town will not hold out as long in a siege", "said": "\"That nobody was ever saved by a wall. It has the advantage of being true.\""},
	"gardens": {"ask": "Ask to be told what is said at dinner", "does": "Every host of theirs is on your map for twelve days", "said": "\"The captain dines here on market days. He draws on the tablecloth. I have kept the tablecloths.\""},
	"poor": {"ask": "Ask for a gate", "does": "One gate stands unbarred for three days, and nobody is blamed", "said": "\"There is a man who sleeps against the bar of the gate. He sleeps where we tell him to.\""}}

static func cause(t: Dictionary) -> Dictionary: return t.get("cause", {}) # {with: {use: hour}, of: how many quarters there are}
static func with_us(t: Dictionary) -> Array: return cause(t).get("with", {}).keys()
static func enough(of: int) -> int: return maxi(ceili(of * 0.6), 2)

static func pledge(w: World, sid: int, use: String, of: int) -> String:
	var t: Dictionary = w.s.setts[sid]
	var q: Dictionary = t.get_or_add("cause", {"with": {}, "of": of})
	q.of = of
	q.with[use] = w.s.hour
	var me: int = w.s.player_nation
	var f := Siege.fort(w, t)
	if t.has("siege"): t.siege.will = clampf(t.siege.will - (0.14 if use in ["temple", "chapel"] else 0.05), 0.0, 1.0)
	match use:
		"citadel":
			var n: float = t.garrison / 6.0
			t.garrison -= n
			mark(w, "pledge", sid, "you kept %d of its garrison at home" % n)
			return "%d of the garrison will not be on the walls." % n
		"merchants":
			var n: float = t.food * 0.25
			t.food -= n
			mark(w, "pledge", sid, "you had its grain sold out of the back door")
			return "The stores of %s are down to %d." % [t.name, t.food]
		"crafts", "yard":
			if not me in f.known: f.known.append(me)
			var i := 0
			for k in f.walls.size(): if f.walls[k] < f.walls[i]: i = k
			if not f.walls.is_empty(): f.walls[i] = maxf(f.walls[i] - 0.25, 0.3)
			mark(w, "pledge", sid, "its own masons told you where to push")
			return "The flaw: %s. %s" % [Siege.FLAWS[f.flaw].text, Siege.FLAWS[f.flaw].use]
		"temple", "chapel":
			t["mood"] = maxf(t.get("mood", 0.5) - 0.12, 0.0)
			mark(w, "pledge", sid, "its priests told people that walls save nobody")
			return "When the engines come, %s will lose heart sooner." % t.name
		"gardens":
			q["told"] = w.s.hour + 24.0 * 12.0
			q["who"] = t.owner
			listen(w)
			mark(w, "pledge", sid, "you knew what was said at its captain's table")
			return "The hosts of the %s are on your map." % w.nation(t.owner).name
		"poor":
			f["opened"] = w.s.hour + 72.0
			if t.has("siege"): f.gates[t.siege.front] = 0.0
			mark(w, "pledge", sid, "one of its gates was never barred")
			return "A gate of %s will stand unbarred for three days." % t.name
	return ""

static func listen(w: World) -> void: # what you overhear, kept up to date
	for t in w.s.setts:
		var q := cause(t)
		if q.get("told", -1.0) > w.s.hour and q.who == t.owner: for a in w.s.armies: if a.nation == t.owner: a.known = true

## Why the gates cannot be opened from inside tonight, or "".
static func not_yet(w: World, sid: int) -> String:
	var t: Dictionary = w.s.setts[sid]
	var q := cause(t)
	var n: int = with_us(t).size()
	if q.is_empty() or n < enough(q.of): return "%d of the %d quarters have promised you something. It takes %d" % [n, q.get("of", 4), enough(q.get("of", 4))]
	if t.battle >= 0: return "There is fighting at the walls already"
	if n < q.of and not w.besiegers(sid).any(func(a): return a.nation == w.s.player_nation): return "They will not rise alone. Bring one of our hosts to the walls, or bring in every quarter"
	if w.s.hour < q.get("failed", -999.0) + 24.0 * 6.0: return "It went wrong a few nights ago. People are still afraid"
	if World.daylight(w.s.hour): return "Not by daylight"
	return ""

## They have opened their own gates. Nobody stormed anything, so the walls, the stores and the great work are as they were.
static func turned(w: World, sid: int, nat: int) -> void:
	var t: Dictionary = w.s.setts[sid]
	var from: int = t.owner
	var food: float = t.food
	var trade: float = t.trade
	var men: float = t.garrison
	var n: int = with_us(t).size()
	var ours: Array = w.besiegers(sid).filter(func(a): return a.nation == nat)
	var others: Array = w.besiegers(sid).filter(func(a): return a.nation != nat)
	var guests := w.defenders(sid, from)
	var near := w.nearest_sett(t.pos, func(x): return x.owner == from and x.id != sid and x.battle < 0)
	if not near.is_empty(): near.garrison += men * 0.4
	w.set_owner(sid, nat)
	t.food = food
	t.trade = trade
	t.garrison = 20.0 + men * 0.25 + 14.0 * n # some change their coats, and some have been waiting for a coat
	t["mood"] = maxf(t.get("mood", 0.5), 0.72)
	t["unrest"] = 0.0
	t.erase("cause")
	Siege.fort(w, t).erase("opened")
	for a in guests: w._retreat(a)
	for a in others: w._retreat(a)
	for a in ours:
		a.loc = sid
		w._idle(a, 30.0)
	Siege.lift(w, t)
	News.fell(w, t, from, w.s.get("fire", t.pos))
	Court.recall(w, from, nat, "%s opened its own gates to them" % t.name, -0.04)
	w.log_event("capture", "%s has opened its own gates to the %s. Its walls are whole and its stores are full." % [t.name, w.nation(nat).name], {"sid": sid, "from": from, "to": nat, "turned": true})

static func failed(w: World, sid: int) -> void: # the watch held the square. Somebody will pay for tonight
	var t: Dictionary = w.s.setts[sid]
	var q := cause(t)
	if q.is_empty(): return
	q["failed"] = w.s.hour
	var list: Array = q.with.keys()
	if not list.is_empty():
		var use: String = list[Chamber.roll(w, ["failed", sid, int(w.s.hour)]).randi() % list.size()]
		q.with.erase(use)
		Quarters.like(w, sid, use, -20.0)
	t.garrison = minf(t.garrison + 20.0, World.CAP[t.type] * 1.2)

# ---------------------------------------------------------------- great works
const WORKS := {
	"yard": {"name": "the muster yard", "does": "hosts at rest fill their ranks half as fast again", "of": ["blade", "great", "command"]},
	"lodge": {"name": "the masons' lodge", "does": "walls mend three times as fast, and towns hold out longer", "of": ["bulwark", "frost"]},
	"beacon": {"name": "the beacon chain", "does": "no host can set out against the province without its being seen", "of": ["archery", "storm", "shadow"]},
	"ward": {"name": "the long infirmary", "does": "hosts at rest get back their wounded and their heart", "of": ["faith"]},
	"kilns": {"name": "the drying kilns", "does": "a third more of the harvest is still food in spring", "of": ["fire"]}}
const DAYS := 6.0
const PRICE := 260
static func kind(w: World, t: Dictionary) -> String:
	for k in WORKS: if county(w, t).theme in WORKS[k].of: return k
	return "yard"
static func work(t: Dictionary) -> Dictionary: return t.get("work", {}) # {kind, state: "building" or "done", part: 0 to 1, by, night}
static func has(w: World, t: Dictionary, k: String) -> bool: # does this place stand under a finished work of that kind?
	var s := seat_of(w, t)
	return s.owner == t.owner and s.battle < 0 and s.get("work", {}).get("kind", "") == k and s.work.state == "done"
static func begin(w: World, sid: int, by: String) -> void:
	var t: Dictionary = w.s.setts[sid]
	t["work"] = {"kind": kind(w, t), "state": "building", "part": work(t).get("part", 0.0), "by": by, "night": -1}
static func hurt(w: World, sid: int, much: float) -> void:
	var t: Dictionary = w.s.setts[sid]
	if not t.has("work"): return
	t.work.part = clampf(t.work.part - much, 0.0, 0.95)
	t.work.state = "building"
	t.work["idle"] = w.s.hour + 24.0 * (20.0 if much >= 0.9 else 1.0)
static func masters(w: World, sid: int) -> Dictionary: # where the one who knows how is living
	var t: Dictionary = w.s.setts[sid]
	var list: Array = w.s.setts.filter(func(x): return x.owner == t.owner and x.type > 0 and x.id != sid and x.battle < 0 and not x.has("siege"))
	list.sort_custom(func(a, b): return a.pos.distance_squared_to(t.pos) < b.pos.distance_squared_to(t.pos))
	return list[Chamber.roll(w, ["master", sid]).randi() % mini(list.size(), 3)] if not list.is_empty() else {}

## True during the one night when somebody has been paid to stop it.
static func night_of(w: World, t: Dictionary) -> bool:
	var q := work(t)
	return q.get("state", "") == "building" and q.part >= 0.5 and q.night < 0 and q.by == "you" and not Warden.has(w, t, "bell") and not World.daylight(w.s.hour)

static func tick(w: World) -> void: # hourly
	listen(w)
	for t in w.s.setts: if t.get("work", {}).get("kind", "") == "beacon" and t.work.state == "done" and t.owner == w.s.player_nation and t.battle < 0:
		for a in w.s.armies: if not a.known and a.order == "attack" and a.target >= 0 and a.state in ["muster", "march"] and w.s.setts[a.target].province == t.province and w.s.setts[a.target].owner == t.owner and w.at_war(a.nation, t.owner):
			a.known = true
			w.log_event("beacon", "The beacons of %s are lit. The %s %s, %d men, is coming for %s." % [t.name, w.nation(a.nation).adj, a.name, a.men, w.s.setts[a.target].name], {"sid": a.target, "to": t.owner})

static func dawn(w: World) -> void:
	var day := int(w.s.hour / 24.0)
	for n in w.s.nations: # councils build too, when they can spare the money
		if n.has("fallen"): continue
		var r := Chamber.roll(w, ["works", n.id, day])
		if r.randf() > 1.0 / 50.0: continue
		var free: Array = w.s.setts.filter(func(t): return t.seat and t.type > 0 and t.owner == n.id and not t.has("work") and t.battle < 0 and not t.has("siege"))
		if not free.is_empty(): begin(w, free[r.randi() % free.size()].id, "council")
	for t in w.s.setts:
		if t.has("cause"): _cool(w, t, day)
		if not t.has("work") or t.battle >= 0: continue
		var q: Dictionary = t.work
		if q.state == "building" and not t.has("siege") and w.s.hour >= q.get("idle", 0.0):
			if q.by == "you" and q.part >= 0.5 and q.night < 0: # you were not there
				q.night = day
				if Chamber.roll(w, ["fire", t.id, day]).randf() < 0.45:
					hurt(w, t.id, 0.4)
					w.log_event("work", "Somebody set fire to %s of %s in the night. Half the timber is gone." % [WORKS[q.kind].name, t.name], {"sid": t.id, "to": t.owner})
					continue
			q.part = minf(q.part + 1.0 / DAYS, 1.0)
			if q.part >= 1.0:
				q.state = "done"
				if q.by == "you": mark(w, "work", t.id, "you had %s built" % WORKS[q.kind].name)
				w.log_event("work", "%s of %s is finished. Across %s, %s." % [WORKS[q.kind].name.capitalize().left(1) + WORKS[q.kind].name.substr(1), t.name, county(w, t).name, WORKS[q.kind].does], {"sid": t.id, "to": t.owner})
	for t in w.s.setts: if t.has("food") and has(w, t, "kilns") and not t.has("siege"): t.food = minf(t.food + Logistics.STORAGE[t.type] * 0.02, Logistics.STORAGE[t.type])
	for a in w.s.armies: if a.state == "idle" and a.loc >= 0 and w.s.setts[a.loc].owner == a.nation and has(w, w.s.setts[a.loc], "ward"):
		Morale.lift(a, 0.03)
		if not a.get("patrol", false): a.men = minf(a.men + 6.0, w.army_cap(a.nation))
	for q in w.s.get("promised", []).duplicate():
		if w.s.hour < q.due: continue
		w.s.promised.erase(q)
		var t: Dictionary = w.s.setts[q.sid]
		var a := w.army(q.host)
		if q.host >= 0 and not a.is_empty(): a.men = maxf(a.men - q.men * 0.8, 60.0)
		elif q.host < 0 and t.owner == w.s.player_nation: t.garrison = maxf(t.garrison - q.men * 0.8, 10.0)
		for h in w.s.get("hamlets", []): if h.county == t.county and h.empty <= 0.0: Hamlets.like(w, h, 12.0)
		w.log_event("promise", "The month is up, and the people of %s have gone home to their fields, as you said they could. They are telling everyone that you said it." % county(w, t).name, {"sid": q.sid, "to": w.s.player_nation})

static func _cool(w: World, t: Dictionary, day: int) -> void: # promises are easier to make than to keep
	var list := with_us(t)
	if t.owner == w.s.player_nation: t.erase("cause")
	if list.is_empty() or not t.has("cause"): return
	var r := Chamber.roll(w, ["cool", t.id, day])
	if r.randf() > 0.012 * list.size(): return
	var use: String = list[r.randi() % list.size()]
	t.cause.with.erase(use)
	Quarters.like(w, t.id, use, -8.0)
	w.log_event("cause", "The watch in %s has been asking questions. One of the quarters no longer knows you." % t.name, {"sid": t.id, "to": w.s.player_nation})
static func stormed(w: World, t: Dictionary) -> void: if t.has("work"): hurt(w, t.id, 0.6)

# ---------------------------------------------------------------- ordinary work
const PROMISE := {"clear": "Carters will use that road again, and the market here will fill.", "courier": "Our hosts near there will hear from home, and take heart.",
	"slay": "The enemy host nearest here will hear of it, and some of it will leave.", "scout": "Our captains will know how many stand there, and which hosts are inside."}
static func felt(w: World, c: Dictionary) -> String: # what a plain contract does to the war once it is done
	var me: int = w.s.player_nation
	var from: Dictionary = w.s.setts[c.from] if c.get("from", -1) >= 0 and c.from < w.s.setts.size() else {}
	if from.is_empty(): return ""
	match c.type:
		"clear":
			from["trade"] = minf(from.get("trade", 0.0) + 0.15, 1.0)
			return "Carts are on the road to %s again. Prices there will come down." % from.name
		"courier":
			var at: Vector2 = w.s.setts[c.sid].pos
			var n := 0
			for a in w.s.armies: if a.nation == me and a.pos.distance_to(at) < w.far(900.0):
				Morale.lift(a, 0.08)
				n += int(a.men)
			return "%d of our soldiers near %s have letters from home." % [n, w.s.setts[c.sid].name] if n > 0 else ""
		"slay":
			var foes: Array = w.s.armies.filter(func(a): return w.at_war(a.nation, me) and a.state != "fight" and not a.get("patrol", false))
			if foes.is_empty(): return ""
			var a: Dictionary = foes.reduce(func(x, y): return x if x.pos.distance_to(from.pos) < y.pos.distance_to(from.pos) else y)
			var lost: float = a.men * 0.05
			a.men -= lost
			Morale.lift(a, -0.1)
			return "The %s %s heard who did it. %d of them left in the night." % [w.nation(a.nation).adj, a.name, lost]
		"scout":
			var x: Dictionary = w.s.setts[c.sid]
			if not w.at_war(x.owner, me): return ""
			x.visited = true
			for a in w.defenders(x.id, x.owner): a.known = true
			return "%d in the garrison of %s, and our captains know it now. If our hosts stormed it today: %s." % [x.garrison, x.name, pct(storm(w, x.id, me))]
	return ""
static func readiness_of(w: World, sid: int, nat: int) -> float: return Siege.readiness(w, w.s.setts[sid], nat)
