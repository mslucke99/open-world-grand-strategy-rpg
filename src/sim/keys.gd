class_name Keys extends RefCounted
## One city that you answer for. It is given to somebody who has done enough for it. You choose what it works at, you sit in front of the hall and hear what
## people cannot settle among themselves, and some of what you say there comes back on the day the tents go up.
## w.s.keys = {sid, since, rule, changed, trust: 0 to 100, purse, company: hour, next: hour of the next hearing, waiting: [case], seen: [case], sown: [what], siege: bool}
const DEEDS := 3            # things done for it before anybody hands you anything
const PRICE := 30
const EVERY := 5.0          # days between hearings
const WAIT := 4.0           # and how long they will stand there
const FRIEND := 70.0
const COMPANY := 60.0
const RULES := {
	"spears": {"name": "Spears", "does": "the garrison grows a little every day"},
	"bread": {"name": "Bread", "does": "a little goes into the stores every day"},
	"stone": {"name": "Stone", "does": "walls and gates are made good, a stretch every day"},
	"coin": {"name": "Coin", "does": "a purse fills for you by the hall, and people like it less each day"}}
## What an answer sows, and what comes up when the city is besieged.
const SOWN := {
	"wallhouse": {"text": "The tanner's house, the one you let stand against the wall, gives them a roof to climb from.", "wall": -0.25},
	"cleared": {"text": "Where the tanner's house stood there is nothing now but a clear view. The archers are pleased with you.", "will": 0.06},
	"drain": {"text": "The woman from the drain comes up through a cellar with flour on her back, and goes down for more.", "food": 0.18},
	"sold": {"text": "You were not the only one with a share in the drain. In the first night somebody comes up it and spikes a gate.", "gate": -0.5},
	"names": {"text": "People go up to the wall past the soldier's stone, and touch it.", "will": 0.07},
	"cook": {"text": "The cook you sent home with an apology throws a loaf over the wall. There is a letter in it, and it says how many they are and what they are short of.", "will": 0.08},
	"barns": {"text": "The merchant whose barns you opened has moved his grain to where you will not find it. It is in their camp.", "food": -0.08}}
## Each answer: what you say, what comes of it, and {trust, like, mood, food, men, gold, honour, hours, sow}.
const CASES := {
	"wallhouse": {"who": "A tanner and a captain", "text": "The tanner has built a house against the inside of the wall. It has a stove, and three children, and curtains. The captain wants it down by Friday.",
		"say": [["It comes down. We will find them another with a stove in it.", "They carry the curtains out themselves.", {"trust": 1, "like": {"crafts": -6.0}, "sow": "cleared"}],
			["It can stand. It is one house.", "The captain writes that down, with the date.", {"trust": 4, "like": {"crafts": 8.0}, "sow": "wallhouse"}]]},
	"loaves": {"who": "A baker, and eleven customers", "text": "Eleven people have brought the same loaf, and it is light. The baker says it is the flour. The miller is not here, which the baker mentions twice.",
		"say": [["Hang the loaf round your neck and walk to the river and back.", "It is a long street. Every loaf in it is heavier by evening.", {"trust": 6, "mood": 0.03, "like": {"merchants": -5.0}}],
			["Forty gold, and new weights.", "He pays. He does not look like a man who has learned anything.", {"trust": -1, "gold": 40}],
			["Then we will all go and see the miller.", "There is chalk in the flour, and a cellar full of what the chalk was instead of.", {"trust": 9, "food": 0.07, "hours": 3.0}]]},
	"drain": {"who": "A woman with wet boots", "text": "She has been bringing cloth in through the old drain, under the toll gate, for six years. She does not deny it. She would like it noted that nobody else has cleaned that drain.",
		"say": [["Brick it up.", "The merchants send you a bolt of cloth. It has paid its toll.", {"trust": 1, "like": {"merchants": 8.0, "poor": -8.0}}],
			["Keep it clean. If I ever need it, you will show me.", "She thinks about that all the way out.", {"trust": 2, "like": {"poor": 8.0, "merchants": -4.0}, "sow": "drain"}],
			["A third of it is mine.", "She nods. She has had this conversation before, with other people.", {"trust": -7, "gold": 80, "honour": -4.0, "sow": "sold"}]]},
	"stone": {"who": "A soldier's daughter", "text": "He held the east stair for a day, forty years ago, and he is buried with the paupers because he drank. She wants him by the wall. There is a rule about it.",
		"say": [["By the wall. Put his name on it.", "The mason will not take any money.", {"trust": 5, "like": {"temple": -3.0}, "sow": "names"}],
			["There is a rule about it.", "She says that he knew most of them.", {"trust": -4, "like": {"temple": 5.0}}]]},
	"son": {"who": "A carter with one good eye", "text": "It was the son of the captain of the watch who did it, outside a tavern, over nothing. Everybody in the square knows. They are all looking at you to see whether you do.",
		"say": [["A month in the cells, like anybody else.", "The captain salutes you very correctly from then on.", {"trust": 9, "like": {"citadel": -10.0}}],
			["He will drive that cart for a month, and the carter will tell him where.", "By the second week they are arguing about axles.", {"trust": 6, "honour": 4.0}],
			["It was dark, and nobody saw it clearly.", "Nobody says anything. It is very quiet in the square.", {"trust": -9, "like": {"citadel": 8.0}, "honour": -5.0}]]},
	"children": {"who": "Nine children and a guildmaster", "text": "They came in with the last lot from the country, and there is nobody with them. The guild has nine benches empty. The guild has never taken anybody whose father was not in the guild.",
		"say": [["It has now.", "The guildmaster asks for that in writing, and gets it.", {"trust": 5, "like": {"crafts": -8.0, "poor": 6.0}, "men": 6.0}],
			["The city will pay their first year.", "Sixty gold. One of them asks whether she can choose which bench.", {"trust": 6, "like": {"crafts": 6.0}, "gold": -60}],
			["The temple has a floor.", "The temple has had a floor all winter.", {"trust": -5, "like": {"temple": -4.0}}]]},
	"barns": {"who": "A grain merchant, with a lawyer", "text": "He bought the whole harvest of the upper farms before it was cut. It is in his barns, it is legal, and it costs more every morning. He would like the shouting outside his door to stop.",
		"say": [["Open the barns. Last month's price.", "The shouting stops. So does he.", {"trust": 6, "like": {"merchants": -10.0, "poor": 8.0}, "food": 0.14, "sow": "barns"}],
			["There will be a tax on barns.", "He passes it on by lunch.", {"trust": -4, "gold": 90}],
			["Sell a third now, at what you paid, and I will put a guard on your door.", "He looks at the lawyer. The lawyer looks at the door.", {"trust": 3, "food": 0.06}]]},
	"market": {"who": "Two sides of one street", "text": "There is one market day, and two quarters that have always had it. Both of them have a charter. It is the same charter, and the name has been scratched out.",
		"say": [["It goes to the lanes. The merchants have six other days.", "There are drums.", {"trust": 2, "like": {"poor": 10.0, "merchants": -8.0}}],
			["It goes to the merchants. They have the scales.", "There are receipts.", {"trust": -1, "like": {"merchants": 10.0, "poor": -8.0}, "gold": 30}],
			["One week each. I will scratch the name out myself, every Saturday.", "Nobody is happy, and it is the same amount for everybody.", {"trust": 4}]]},
	"cook": {"who": "A cook, held by both arms", "text": "He was born across the border, he has cooked here for nineteen years, and last night he stood on his roof with a lamp. He says he was looking for the cat. There is a cat.",
		"say": [["Let go of him. Then apologise, and see him home, wherever he says that is.", "He says it is across the border, since this morning. He leaves the cat.", {"trust": -3, "honour": 6.0, "sow": "cook"}],
			["Out of the gate, tonight, with what he can carry.", "Dinner is not what it was.", {"trust": 3, "honour": -6.0}],
			["He is to keep his lamp indoors, and I will eat at his place on Thursday.", "So you do. So does half the street, to look at you.", {"trust": 5, "hours": 2.0}]]}}

static func mine(w: World) -> Dictionary: return w.s.get("keys", {})
static func holds(w: World, sid: int) -> bool: return mine(w).get("sid", -1) == sid
static func short(w: World, t: Dictionary) -> int: # how many more things you would have to do for it
	return maxi(DEEDS - Seats.hand(w, t.id).size(), 0)

static func give(w: World, t: Dictionary) -> void:
	w.s["keys"] = {"sid": t.id, "since": w.s.hour, "rule": "bread" if t.food < Logistics.STORAGE[t.type] * 0.5 else "spears", "changed": -99.0, "trust": 50.0, "purse": 0.0, "company": w.s.hour,
		"next": w.s.hour + 6.0, "waiting": [], "seen": [], "sown": [], "siege": t.has("siege")}
static func trust(w: World, by: float) -> void: if not mine(w).is_empty(): w.s.keys.trust = clampf(w.s.keys.trust + by, 0.0, 100.0)
static func rule(w: World, k: String) -> void:
	w.s.keys.rule = k
	w.s.keys.changed = w.s.hour
static func does(a: Array) -> String:
	var e: Dictionary = a[2]
	var out := []
	if e.get("gold", 0) != 0: out.append("%d gold" % e.gold if e.gold < 0 else "+%d gold" % e.gold)
	if e.get("food", 0.0) != 0.0: out.append("stores +%d%%" % roundi(e.food * 100))
	if e.has("men"): out.append("%d more on the wall" % e.men)
	if e.has("hours"): out.append("%d hours" % e.hours)
	return ", ".join(out)

static func hear(w: World, i: int) -> Dictionary: # your answer to the first in the line: {said, gold, honour, hours, trust}
	var q := mine(w)
	var t: Dictionary = w.s.setts[q.sid]
	var a: Array = CASES[q.waiting.pop_front()].say[i]
	var e: Dictionary = a[2]
	trust(w, e.get("trust", 0))
	for use in e.get("like", {}): Quarters.like(w, t.id, use, e.like[use])
	t["mood"] = clampf(t.get("mood", 0.5) + e.get("mood", 0.0) + e.get("trust", 0) * 0.002, 0.0, 1.0)
	t.food = clampf(t.food + e.get("food", 0.0) * Logistics.STORAGE[t.type], 0.0, Logistics.STORAGE[t.type])
	t.garrison += e.get("men", 0.0)
	if e.has("sow"): q.sown.append(e.sow)
	if q.waiting.is_empty(): q.next = w.s.hour + 24.0 * EVERY
	return {"said": a[1], "gold": e.get("gold", 0), "honour": e.get("honour", 0.0), "hours": e.get("hours", 0.0), "trust": e.get("trust", 0)}

static func company(w: World, a: Dictionary) -> void: # the city's own, sent out with one of our hosts
	var t: Dictionary = w.s.setts[mine(w).sid]
	var n: float = minf(COMPANY, t.garrison * 0.3)
	t.garrison -= n
	a.men = minf(a.men + n, World.ARMY_MAX)
	Morale.lift(a, 0.05)
	w.s.keys.company = w.s.hour + 24.0 * 10.0

static func besieged(w: World, t: Dictionary) -> void: # everything you said in that chair
	if not holds(w, t.id): return
	var q := mine(w)
	var g: Dictionary = t.siege
	var f := Siege.fort(w, t)
	q.siege = true
	Ring.stand(t, q.trust * 0.003)
	w.log_event("keys", "They are at the walls of %s, and you have its keys." % t.name, {"sid": t.id, "to": t.owner, "bad": true})
	for k in q.sown:
		var e: Dictionary = SOWN[k]
		g.will = clampf(g.will + e.get("will", 0.0), 0.0, 1.0)
		t.food = clampf(t.food + e.get("food", 0.0) * Logistics.STORAGE[t.type], 0.0, Logistics.STORAGE[t.type])
		if not f.walls.is_empty():
			f.walls[g.front] = clampf(f.walls[g.front] + e.get("wall", 0.0), 0.0, 1.0)
			f.gates[g.front] = clampf(f.gates[g.front] + e.get("gate", 0.0), 0.0, 1.0)
		Siege.note(w, t, e.text)
	q.sown = []

static func dawn(w: World) -> void:
	var q := mine(w)
	if q.is_empty(): return
	var t: Dictionary = w.s.setts[q.sid]
	if t.owner != w.s.player_nation:
		w.s.erase("keys")
		return w.log_event("keys", "%s has fallen. You still have its keys in your pocket, and they do not open anything." % t.name, {"sid": t.id, "to": w.s.player_nation, "bad": true, "lost": true})
	if q.trust < 15.0:
		w.s.erase("keys")
		return w.log_event("keys", "Somebody from the hall of %s comes for the keys. They are polite about it." % t.name, {"sid": t.id, "to": t.owner, "bad": true})
	if q.trust > 60.0: q.trust -= 0.8 # it has to be kept up
	if q.siege and not t.has("siege") and t.battle < 0:
		q.siege = false
		trust(w, 15.0)
		w.log_event("keys", "The tents are gone from %s, and it was you who had the keys." % t.name, {"sid": t.id, "to": t.owner, "held": true})
	if t.has("siege") or t.battle >= 0: return
	match q.rule:
		"spears": t.garrison = maxf(t.garrison, minf(t.garrison + World.CAP[t.type] * 0.015, World.CAP[t.type] * 1.25))
		"bread": t.food = minf(t.food + Logistics.STORAGE[t.type] * 0.03, Logistics.STORAGE[t.type])
		"stone":
			var f := Siege.fort(w, t)
			for i in f.walls.size():
				f.walls[i] = minf(f.walls[i] + 0.05, 1.0)
				f.gates[i] = minf(f.gates[i] + 0.1, 1.0)
		"coin":
			q.purse = minf(q.purse + 12.0 + 8.0 * t.trade, 220.0)
			t["mood"] = maxf(t.get("mood", 0.5) - 0.006, 0.2)
			trust(w, -0.6)
	if q.waiting.is_empty() and w.s.hour >= q.next:
		if q.seen.size() > CASES.size() - 3: q.seen = q.seen.slice(-3) # people forget what was said, and ask again
		var left: Array = CASES.keys().filter(func(k): return not k in q.seen)
		var r := Chamber.roll(w, ["cases", t.id, int(w.s.hour / 24.0)])
		for i in 3: q.waiting.append(left.pop_at(r.randi() % left.size()))
		q.seen.append_array(q.waiting)
		q.next = w.s.hour + 24.0 * WAIT
		w.log_event("keys", "Three people are waiting in front of the hall of %s for whoever has the keys." % t.name, {"sid": t.id, "to": t.owner})
	elif not q.waiting.is_empty() and w.s.hour >= q.next:
		trust(w, -3.0 * q.waiting.size())
		q.waiting = []
		q.next = w.s.hour + 24.0 * EVERY
		w.log_event("keys", "The people who were waiting in %s have gone home. They had been there four days." % t.name, {"sid": t.id, "to": t.owner, "bad": true})
static func word(x: float) -> String: return "would follow you anywhere that is not too far" if x >= FRIEND else "is glad that it is you" if x >= 50.0 else "is waiting to see" if x >= 30.0 else "is looking at the door"
