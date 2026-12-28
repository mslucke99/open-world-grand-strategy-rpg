class_name Strike extends RefCounted
## A trade in one of our cities puts down its tools, and hosts of ours nearby feel it within days. Three people each know a part of why. One of those parts is
## the reason, and whoever brings that one to the steps of the hall can end it for nothing.
## The other realms have the same trouble, as often and for as long: w.s.strikes = {nation: {sid, trade, until}}. Nobody comes to settle theirs.
## w.s.strike = {sid, trade, since, until, why: "short", "dead" or "bought", heard: [what you know], over: how, work: hour until which they work nights for us}
const EVERY := 36.0
const FIRST := 8.0
const LASTS := 8.0          # days, if nobody does anything
const THANKS := 14.0         # days of working nights
const REACH := 3400.0
const TRADES := {
	"boots": {"who": "bootmakers", "head": "The bootmakers of %s", "bad": "hosts of ours nearby march a tenth slower", "good": "hosts of ours nearby march a tenth faster"},
	"arms": {"who": "armourers", "head": "The armourers of %s", "bad": "hosts of ours nearby fill their ranks a quarter slower", "good": "hosts of ours nearby fill their ranks a third faster"},
	"wagons": {"who": "wheelwrights", "head": "The wheelwrights of %s", "bad": "hosts of ours nearby go through their stores faster", "good": "hosts of ours nearby are sent a little food every day"}}
## at: where somebody can tell you. real and not: what they say when it is the reason, and when it is only a grievance.
const PARTS := {
	"short": {"at": "merchants", "who": "A clerk with ink on both cuffs", "ask": "Ask to see the pay book",
		"real": "He turns the book round and goes to look out of the window. Every week since harvest there are two sums: what was signed for, and in pencil, what was paid. They are not the same sum. They are not close.",
		"not": "He shows you gladly. Every penny is there. \"I wish it were that,\" he says. \"I could mend that by Thursday.\"", "found": "they have been paid short since harvest"},
	"dead": {"at": "poor", "who": "A woman sewing by a shut door", "ask": "Ask who used to live there",
		"real": "Two of them. The beam had been cracked since spring, and it was written down, and it was written down again. The house sent a ham. She has not cut it. It is on the table, if you want to see it.",
		"not": "Her brother, and he has gone to sea, the fool. She is sewing him a shirt. \"Nobody died,\" she says. \"Why, who told you somebody had?\"", "found": "two people died at the works, and nobody has said so"},
	"bought": {"at": "crafts", "who": "The loudest one at the fire", "ask": "Share the bottle, and count what they pay for it with",
		"real": "New silver, and a lot of it, and the head on it is not ours. After the third cup they tell you that this will go on until the snow. They do not say who told them so.",
		"not": "Coppers, and somebody's lucky button. They have pawned a coat for this bottle, and they make you take the first cup.", "found": "somebody across the border is paying the loudest of them"}}

static func now(w: World) -> Dictionary: # one that is going on
	var q: Dictionary = w.s.get("strike", {})
	return q if not q.is_empty() and q.over == "" else {}
static func begin(w: World, t: Dictionary, trade: String, why: String) -> void:
	w.s["strike"] = {"sid": t.id, "trade": trade, "since": w.s.hour, "until": w.s.hour + 24.0 * LASTS, "why": why, "heard": [], "over": "", "work": 0.0}
	w.log_event("strike", "The %s of %s have put down their tools. Until they pick them up, %s." % [TRADES[trade].who, t.name, TRADES[trade].bad], {"sid": t.id, "to": t.owner})

## What it does to a host of ours: 1 is nothing.
static func felt(w: World, a: Dictionary, trade: String, bad: float, good: float) -> float:
	if a.nation != w.s.player_nation:
		var x: Dictionary = w.s.get("strikes", {}).get(a.nation, {})
		return bad if not x.is_empty() and x.trade == trade and w.s.hour < x.until and w.s.setts[x.sid].owner == a.nation and w.s.setts[x.sid].pos.distance_to(a.pos) <= w.far(REACH) else 1.0
	var q: Dictionary = w.s.get("strike", {})
	if q.is_empty() or q.trade != trade: return 1.0
	var on: bool = q.over == ""
	if not on and w.s.hour > q.work or w.s.setts[q.sid].pos.distance_to(a.pos) > w.far(REACH): return 1.0
	return bad if on else good
static func pace(w: World, a: Dictionary) -> float: return felt(w, a, "boots", 0.9, 1.1)
static func ranks(w: World, a: Dictionary) -> float: return felt(w, a, "arms", 0.75, 1.33)

static func hear(w: World, part: String) -> bool: # true if this is the reason
	var q := now(w)
	if not part in q.heard: q.heard.append(part)
	return q.why == part
static func known(w: World) -> bool: return now(w).get("why", "") in now(w).get("heard", [])

## How it ends. Returns what to say about it.
static func settle(w: World, how: String) -> String:
	var q := now(w)
	var t: Dictionary = w.s.setts[q.sid]
	var who: String = TRADES[q.trade].who
	q.over = how
	var mood := func(by: float) -> void: t["mood"] = clampf(t.get("mood", 0.5) + by, 0.0, 1.0)
	match how:
		"truth":
			q.work = w.s.hour + 24.0 * THANKS
			mood.call(0.08)
			Quarters.like(w, t.id, "crafts", 20.0)
			return {"short": "The house pays, in front of everybody, out of a very small bag and then out of a larger one.", "dead": "You say both names on the steps. The head of the house takes his hat off, and then he sits down.",
				"bought": "The silver goes round from hand to hand. Nobody touches the one who had it. They just go back to work round him."}[q.why] + " The %s will work nights for a fortnight." % who
		"paid":
			mood.call(0.02)
			Quarters.like(w, t.id, "crafts", 6.0)
			return "They count it, and share it out, and go back in. Whatever it was about, it is still about that."
		"side":
			q.work = w.s.hour + 24.0 * THANKS * 0.5
			t.trade = maxf(t.trade - 0.15, 0.0)
			mood.call(0.05)
			Quarters.like(w, t.id, "crafts", 25.0)
			Quarters.like(w, t.id, "merchants", -20.0)
			return "By evening the house has given them everything they asked for and two things they had not thought of. The merchants will not forget who stood with them on those steps."
		"broken":
			q["fire"] = w.s.hour + 24.0 * 5.0
			mood.call(-0.12)
			Quarters.like(w, t.id, "crafts", -25.0)
			Quarters.like(w, t.id, "citadel", 5.0)
			return "It takes an hour, and eleven people are hurt. The %s go back in. It is very quiet in there." % who
	mood.call(-0.05)
	return ""

static func _city(w: World, nat: int, r: RandomNumberGenerator) -> Dictionary: # one of theirs with a host near enough to feel it
	var list: Array = w.s.setts.filter(func(t): return t.seat and t.type > 0 and t.owner == nat and t.battle < 0 and not t.has("siege") and w.s.armies.any(func(a): return a.nation == nat and not a.get("patrol", false) and a.pos.distance_to(t.pos) < w.far(REACH)))
	return list[r.randi() % list.size()] if not list.is_empty() else {}
static func _elsewhere(w: World) -> void:
	if w.s.hour < 24.0 * FIRST: return
	var all: Dictionary = w.s.get_or_add("strikes", {})
	for n in w.s.nations:
		if n.id == w.s.player_nation or n.has("fallen") or w.s.hour < all.get(n.id, {}).get("until", -999.0) + 24.0 * 6.0: continue
		var r := Chamber.roll(w, ["strike", n.id, int(w.s.hour / 24.0)])
		if r.randf() > 1.0 / (EVERY * 0.5): continue
		var t := _city(w, n.id, r)
		if t.is_empty(): continue
		all[n.id] = {"sid": t.id, "trade": TRADES.keys()[r.randi() % 3], "until": w.s.hour + 24.0 * LASTS}

static func dawn(w: World) -> void:
	_elsewhere(w)
	var me: int = w.s.player_nation
	var q: Dictionary = w.s.get("strike", {})
	if not q.is_empty() and q.over == "broken" and w.s.hour > q.get("fire", INF): # some people do not put it down with their tools
		q.erase("fire")
		var x: Dictionary = w.s.setts[q.sid]
		if x.owner == me:
			x.food *= 0.8
			w.log_event("strike", "In %s a storehouse burns down in the night. Nobody saw anything, and they were all very quick to say so." % x.name, {"sid": x.id, "to": me})
	if not now(w).is_empty():
		var t: Dictionary = w.s.setts[q.sid]
		if t.owner != me or t.has("siege") or t.battle >= 0: q.over = "war" # nobody strikes with tents outside
		elif w.s.hour >= q.until:
			settle(w, "tired")
			w.log_event("strike", "The %s of %s have gone back. They could not afford not to." % [TRADES[q.trade].who, t.name], {"sid": t.id, "to": me})
		return
	if q.get("over", "") != "" and w.s.hour < q.work and q.trade == "wagons":
		for a in w.s.armies: if felt(w, a, "wagons", 0.0, 2.0) == 2.0 and a.supply < 90.0: a.supply += 5.0
	if w.s.hour < 24.0 * FIRST or w.s.hour < q.get("until", 0.0) + 24.0 * 6.0: return
	var r := Chamber.roll(w, ["strike", int(w.s.hour / 24.0)])
	if r.randf() > 1.0 / (EVERY * 0.5): return
	var ours := _city(w, me, r)
	if ours.is_empty(): return
	begin(w, ours, TRADES.keys()[r.randi() % 3], PARTS.keys()[r.randi() % 3])
