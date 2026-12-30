class_name MarketDay extends RefCounted
## Once a week every city sells what a war is made of: boots, oxen, spears, dressings, bread. Whoever stands with the buyers can bid. What you win rides out to
## a host of ours. What the wrong buyer wins rides out to one of theirs, because one of the people you bid against often has the enemy's money in his purse.
## A market nobody of consequence goes to changes nothing: both sides buy, and it comes out even.
## sett.market = {day, lots: [lot], at: which one is up, factor: whose money, known: you know whose, gone: [who has left], sand: bool, won: [k]}
## lot = {k, price, high: who bid last, out: [who has stopped], limits: {who: gold}, looked: [who], sold: who, said: [lines]}
## w.s.loads = [{k, host, nation, due, from, you, sand}], on the road; army.kit = {boots or oxen: hour until which it lasts}
const EVERY := 8             # a week, so that each city always has it on the same day
const FROM := 8.0
const TO := 15.0
const STEP := 10
const JUMP := 40
const LASTS := 14.0          # days a host gets out of boots or oxen
const CART := 60.0           # how fast a load goes, before the pace of the world
const LOTS := {
	"boots": {"name": "Four hundred pairs of boots", "worth": 90, "does": "a host marches a sixth faster for a fortnight", "cry": "Left and right. I have been asked, so I am saying it."},
	"oxen": {"name": "Thirty oxen, broken to the yoke", "worth": 80, "does": "a host goes through its stores a third slower for a fortnight", "cry": "They are called Thirty Oxen. Do not ask me to tell them apart."},
	"spears": {"name": "Two hundred ash spears", "worth": 110, "does": "sixty more people in a host, with something to hold", "cry": "Straight as a promise. Straighter than some."},
	"salve": {"name": "Nine crates of dressings", "worth": 70, "does": "a host gets its wounded back, and some of its heart", "cry": "Clean linen, honey, and a book about knees."},
	"wheat": {"name": "Eighty sacks of last year's wheat", "worth": 70, "does": "a host eats its fill", "cry": "Last year's. This year's is still arguing with the weather."}}
const WHO := {
	"guild": {"name": "the guild buyer", "look": "a woman with a slate, who writes every price down and underlines some"},
	"chancer": {"name": "the man with rings", "look": "a man with a ring on every finger, buying to sell again by supper"},
	"factor": {"name": "the wool buyer from the coast", "look": "a quiet one, who has not looked at any wool"}}

static func has(w: World, t: Dictionary) -> bool: return t.type == 2 or t.type > 0 and Warden.is_capital(w, t)
static func due(w: World, t: Dictionary) -> int: # days until the next one: 0 is today, unless it is over
	var today := int(w.s.hour / 24.0)
	var d := posmod(posmod(hash([w.s.seed, t.id, "market"]), EVERY) - today, EVERY)
	return EVERY if d == 0 and fmod(w.s.hour, 24.0) >= TO else d
static func on(w: World, t: Dictionary) -> bool: return has(w, t) and t.battle < 0 and not t.has("siege") and due(w, t) == 0 and fmod(w.s.hour, 24.0) >= FROM

static func coming(w: World, t: Dictionary) -> bool: # today or tomorrow, somewhere you can go in by the gate, with something left to sell
	if not has(w, t) or w.at_war(t.owner, w.s.player_nation) or t.battle >= 0 or t.has("siege") or due(w, t) > 1: return false
	var m: Dictionary = t.get("market", {})
	return m.get("day", -1) != int(w.s.hour / 24.0) or m.at < m.lots.size()

static func foe(w: World, t: Dictionary) -> int: # whose money it is: the enemy of ours with the nearest host. In their own city they buy with their hats off
	var me: int = w.s.player_nation
	if w.at_war(t.owner, me): return t.owner
	var near: Array = w.s.armies.filter(func(a): return w.at_war(a.nation, me) and not a.get("patrol", false))
	if near.is_empty(): return -1
	return near.reduce(func(a, b): return b if b.pos.distance_squared_to(t.pos) < a.pos.distance_squared_to(t.pos) else a).nation

static func today(w: World, t: Dictionary) -> Dictionary:
	var day := int(w.s.hour / 24.0)
	if t.get("market", {}).get("day", -1) == day: return t.market
	var r := Chamber.roll(w, ["market", t.id, day])
	var bag: Array = LOTS.keys()
	for i in range(bag.size() - 1, 0, -1): # shuffled by the world's own dice
		var j := r.randi() % (i + 1)
		var x: String = bag[i]
		bag[i] = bag[j]
		bag[j] = x
	var whose := foe(w, t)
	var theirs: bool = w.at_war(t.owner, w.s.player_nation)
	var who: Array = ["guild", "chancer"] + (["factor"] if whose >= 0 and (theirs or r.randf() < 0.75) else [])
	var lots := []
	for k in bag.slice(0, 3 if t.type < 2 else 4):
		var worth: float = LOTS[k].worth
		var limits := {}
		for x in who: limits[x] = int(worth * {"guild": r.randf_range(0.7, 1.15), "chancer": r.randf_range(0.5, 1.3), "factor": r.randf_range(0.7, 1.4)}[x] / STEP) * STEP
		lots.append({"k": k, "price": int(worth * 0.5 / STEP) * STEP, "high": "", "out": [], "limits": limits, "looked": [], "sold": "", "said": []})
	t["market"] = {"day": day, "lots": lots, "at": 0, "who": who, "factor": whose if "factor" in who else -1, "known": theirs, "gone": [], "sand": false, "won": []}
	return t.market

static func up(m: Dictionary) -> Dictionary: return m.lots[m.at] if m.at < m.lots.size() else {}
static func called(w: World, m: Dictionary, who: String) -> String: return "the quartermaster of the %s" % w.nation(m.factor).adj if who == "factor" and m.known else "you" if who == "you" else WHO[who].name
static func left(m: Dictionary) -> Array: return m.who.filter(func(x): return not x in m.gone and not x in up(m).out)
static func next_price(l: Dictionary) -> int: return l.price + (STEP if l.high != "" else 0)

## You bid, or bid far too much at once, or shake your head. Returns true when the hammer falls.
static func bid(w: World, m: Dictionary, how: String) -> bool:
	var l := up(m)
	var r := Chamber.roll(w, ["bid", m.day, m.at, l.price, how])
	l.said = []
	match how:
		"bid", "jump":
			l.price = next_price(l) + (JUMP - STEP if how == "jump" else 0)
			l.high = "you"
			if how == "jump": for x in left(m): if l.limits[x] < l.price * 1.35 and r.randf() < 0.6: _out(w, m, x, "looks at you, and then at the door")
		"pass": l.out.append("you")
	for i in 60:
		var can: Array = left(m).filter(func(x): return x != l.high and l.limits[x] >= next_price(l))
		for x in left(m): if x != l.high and not x in can: _out(w, m, x, ["shakes a head", "shuts a purse", "finds something to look at on the ground"][r.randi() % 3])
		if can.is_empty(): return _hammer(m)
		var x: String = can[r.randi() % can.size()]
		l.price = next_price(l)
		l.high = x
		l.said.append("%s bids %d." % [_cap(called(w, m, x)), l.price])
		if not "you" in l.out: return false # and it is up to you again
	return _hammer(m)
static func _hammer(m: Dictionary) -> bool:
	var l := up(m)
	l.sold = l.high if l.high != "" else "nobody"
	return true
static func _out(w: World, m: Dictionary, x: String, how: String) -> void:
	up(m).out.append(x)
	up(m).said.append("%s %s." % [_cap(called(w, m, x)), how])
static func _cap(x: String) -> String: return x.left(1).to_upper() + x.substr(1)

## What their hands are doing. A good talker sees more, and may see whose money it is.
static func look(w: World, m: Dictionary, who: String, speech: int) -> String:
	var l := up(m)
	l.looked.append(who)
	var room: float = float(l.limits[who]) / maxf(next_price(l), 1.0)
	var out := "%s has one hand on the purse and the other on the way out." if room < 1.15 else "%s is counting under their breath, and has not finished." if room < 1.5 else "%s has not even looked at the price."
	out = out % _cap(called(w, m, who))
	if who == "factor" and not m.known and Chamber.roll(w, ["whose", m.day, m.at]).randf() < 0.4 + 0.06 * speech:
		m.known = true
		out += " Then the purse opens, and the coins in it have the wrong head on them. That is the money of the %s." % w.nation(m.factor).adj
	return out
static func expose(m: Dictionary) -> void:
	m.gone.append("factor")
	var l := up(m)
	if not l.is_empty() and l.high == "factor": # his bid goes with him
		l.high = ""
		l.price = maxi(l.price - STEP, STEP)

static func hosts(w: World, nat: int, from: Vector2) -> Array: # who could use it, nearest first
	var out: Array = w.s.armies.filter(func(a): return a.nation == nat and not a.get("patrol", false))
	out.sort_custom(func(a, b): return a.pos.distance_squared_to(from) < b.pos.distance_squared_to(from))
	return out.slice(0, 3)
static func hours(w: World, t: Dictionary, a: Dictionary) -> float: return 3.0 + a.pos.distance_to(t.pos) / (CART * w.pace())
static func send(w: World, t: Dictionary, k: String, a: Dictionary, you: bool, sand := false) -> void:
	w.s.get_or_add("loads", []).append({"k": k, "host": a.id, "nation": a.nation, "due": w.s.hour + hours(w, t, a), "from": t.id, "you": you, "sand": sand})
## The hammer has fallen on somebody else's bid. True if it went to the enemy.
static func gone(w: World, t: Dictionary, m: Dictionary) -> bool:
	var l := up(m)
	m.at += 1
	if l.sold != "factor": return false
	m.won.append(l.k)
	var to := hosts(w, m.factor, t.pos)
	if to.is_empty(): return false
	send(w, t, l.k, to[0], false, m.sand)
	return true

static func tick(w: World) -> void:
	var all: Array = w.s.get("loads", [])
	for q in all.duplicate():
		if w.s.hour < q.due: continue
		all.erase(q)
		var a := w.army(q.host)
		if a.is_empty(): # nobody there to sign for it
			var others := hosts(w, q.nation, w.s.setts[q.from].pos)
			if others.is_empty(): continue
			a = others[0]
		give(w, a, q.k, q.sand)
		if q.you: w.log_event("market", "%s from %s reached the %s: %s." % [LOTS[q.k].name, w.s.setts[q.from].name, a.name, LOTS[q.k].does], {"to": q.nation})
		elif q.sand: w.log_event("market", "The %s of the %s opened its new crates. There was sand in them, and a note." % [a.name, w.nation(a.nation).adj], {"to": w.s.player_nation})
static func give(w: World, a: Dictionary, k: String, sand := false) -> void:
	if sand:
		Morale.lift(a, -0.12)
		a.supply = maxf(a.supply - 20.0, 0.0)
		return
	match k:
		"boots", "oxen": a.get_or_add("kit", {})[k] = w.s.hour + LASTS * 24.0
		"spears": a.men += 60.0
		"salve":
			a.men += 25.0
			Morale.lift(a, 0.15)
		"wheat": a.supply = 100.0
static func pace(w: World, a: Dictionary) -> float: return 1.16 if a.get("kit", {}).get("boots", -1.0) > w.s.hour else 1.0
static func eats(w: World, a: Dictionary) -> float: return 0.67 if a.get("kit", {}).get("oxen", -1.0) > w.s.hour else 1.0
