class_name Quarters extends RefCounted
## What the quarters of towns and cities think of you, what they need done, and what they do for a friend.
## Only places you have done something for are kept: sett.quarters = {use: {like, last, used, eyes, stall, owed}}. What a quarter needs is
## worked out from the seed and the date, so nothing has to be stored for all the others.
const PERIOD := 60.0                                 # hours one need stands before there is another
const KNOWN := 35.0                                  # they will do you a favour
const FRIEND := 75.0                                 # they count you as one of theirs
const WAIT := 144.0
const JOBS := {
	"thief": {"name": "a thief at night", "from": 20.0, "to": 4.0, "ask": "Somebody has been through nine houses since the new moon, and always after dark. The watch says it is nine different people. Come back between eight and four and keep your eyes open."},
	"child": {"name": "a lost child", "from": 8.0, "to": 20.0, "ask": "%s has not been home since breakfast. Six years old, and not afraid of anything, which is the trouble. Somebody saw a child near %s."},
	"parcel": {"name": "a delivery", "from": 7.0, "to": 20.0, "ask": "This has to be across town before the customer changes their mind. It is glass. It does not care for running, or for jumping, or for being hit."},
	"bread": {"name": "forty people and no supper", "from": 7.0, "to": 22.0, "ask": "There are forty for supper and soup for eleven. I have been stirring it for an hour in case it changes its mind."},
	"quarrel": {"name": "a quarrel to settle", "from": 8.0, "to": 21.0, "ask": ""}}
const NEEDS := {"citadel": ["quarrel", "parcel"], "merchants": ["thief", "parcel", "quarrel"], "crafts": ["parcel", "thief", "quarrel"], "temple": ["bread", "child", "quarrel"],
	"gardens": ["child", "thief", "quarrel"], "poor": ["bread", "thief", "child"], "yard": ["parcel", "thief", "quarrel"], "chapel": ["bread", "child", "quarrel"]}
const SPEAKS := {"citadel": ["watch", "clerk"], "merchants": ["chandler", "clerk", "weaver"], "crafts": ["smith", "mason", "tanner"], "temple": ["healer", "widow"], "gardens": ["clerk", "widow", "weaver"],
	"poor": ["widow", "tanner", "carter"], "yard": ["mason", "smith", "carter"], "chapel": ["widow", "healer", "miller"]}
const ABOUT := {
	"citadel": "Soldiers' families live here, and people who sell things to soldiers' families.",
	"merchants": "Everything here has a price, and most of it has two.",
	"crafts": "You can tell the hour by which hammer has stopped.",
	"temple": "People come here to ask for things. Some of them stay to hand things out.",
	"gardens": "The walls are low enough to talk over and high enough to be private behind.",
	"poor": "Six families to a stair. Everyone knows everyone, and nobody has seen anything.",
	"yard": "Whatever the country round here is good for passes through this yard on its way to being money.",
	"chapel": "One bell, one green, and a bench where everything is decided before it is voted on."}
const MODS := {"citadel": {"retinue_hp": 0.04}, "merchants": {"price": 0.02}, "crafts": {"armor": 5}, "temple": {"hp_regen": 0.5}, "gardens": {"influence": 0.03}, "poor": {"stealth": 0.03}, "yard": {"max_sp": 5}, "chapel": {"mp_regen": 0.5}}
const FAVOURS := {
	"citadel": "Ask them to talk their sons into the garrison", "merchants": "Buy a share in a stall: 150 gold", "crafts": "Ask the guild to look at the walls", "temple": "Be washed, bandaged and fed",
	"gardens": "Be introduced to people", "poor": "Ask them to forget your face", "yard": "Ask the yard to look at the walls", "chapel": "Be washed, bandaged and fed"}
## Two people, one matter, and you. Each answer: what you say, what comes of it, and {like, honour, mood, gold}.
const QUARRELS := [
	{"text": "Two neighbours and one wall. The baker built it. The dyer says it stands a hand's width on the dyer's ground, and has a string to prove it. The string has been in the family for years.",
		"say": [["Move the wall", "The baker moves it, one stone a day, looking at the dyer the whole time.", {"like": 10.0, "honour": 2.0}],
			["The wall stays. The baker owes the dyer a loaf a week", "They shake hands on it. By the second week they are eating it together.", {"like": 22.0, "honour": 1.0}],
			["Cut the string", "Nobody has laughed in this street for a month. The dyer does not laugh.", {"like": 6.0, "honour": -1.0}]]},
	{"text": "An apprentice has walked out with a year still to serve. The master wants the year or the money. The apprentice shows you both hands, and the burns on them.",
		"say": [["The year is paid", "The apprentice is out of the gate before you finish the sentence. Three others ask to see you afterwards.", {"like": 18.0, "honour": 3.0, "mood": 0.02}],
			["A contract is a contract", "The master thanks you. The street does not.", {"like": -8.0, "honour": 1.0, "gold": 30.0}],
			["Buy the year out yourself: 45 gold", "The master counts it twice. The apprentice asks what you want for it, and does not believe the answer.", {"like": 30.0, "honour": 5.0, "gold": -45.0}]]},
	{"text": "A widow has let her upstairs room to a family from across the border. They pay on time and they are quiet. The street would like them gone, and has sent its largest man to say so. He would rather be elsewhere.",
		"say": [["They stay. Anyone who minds can tell me", "Nobody tells you. In the morning there is bread on their step, and nobody will say who left it.", {"like": 20.0, "honour": 4.0, "mood": 0.02}],
			["Find them a room somewhere they are wanted", "They pack in an hour. They have had practice.", {"like": 4.0, "honour": -3.0}],
			["Ask the largest man what he thinks", "He thinks it is a shame. It is the first time anyone has asked him. That settles it.", {"like": 24.0, "honour": 2.0}]]},
	{"text": "The well rope broke. The quarter paid for a new one. The one who sold it is the one who was seen with a knife near the old one, by a witness who sells rope.",
		"say": [["Two new ropes, free, from each of them", "They are both outraged, which seems right.", {"like": 24.0, "honour": 1.0}],
			["Believe the witness", "The witness sells eleven ropes that week.", {"like": 2.0, "honour": -1.0}],
			["Look at the old rope", "It is not cut. It is worn through, and has been for years. Everyone goes home rather quietly.", {"like": 18.0, "honour": 3.0}]]}]

static func rec(t: Dictionary, use: String) -> Dictionary: # to look at. Nothing is kept until you do something
	return t.get("quarters", {}).get(use, {"like": 0.0, "last": -1, "used": -999.0, "eyes": -999.0, "owed": 0.0, "stall": false})
static func own(t: Dictionary, use: String) -> Dictionary: # to write in
	var all: Dictionary = t.get_or_add("quarters", {})
	if not all.has(use): all[use] = rec({}, use)
	return all[use]

static func period(w: World) -> int: return int(w.s.hour / PERIOD)
## What a quarter needs just now, or {}: {kind, seed, use, sid, period}
static func need(w: World, sid: int, use: String) -> Dictionary:
	var t: Dictionary = w.s.setts[sid]
	var n := period(w)
	if rec(t, use).last == n: return {}
	var h := posmod(hash([w.s.seed, sid, use, n, "need"]), 1000000)
	var kinds: Array = NEEDS[use]
	var hard: bool = t.has("siege") or t.food < Logistics.STORAGE[t.type] * 0.2
	if hard: return {"kind": "bread", "seed": h, "use": use, "sid": sid, "period": n} # one thing comes before all the others
	if h % 100 >= 62: return {}
	return {"kind": kinds[h / 100 % kinds.size()], "seed": h, "use": use, "sid": sid, "period": n}

static func open_at(kind: String, hour: float) -> bool:
	var h := fmod(hour, 24.0)
	var q: Dictionary = JOBS[kind]
	return h >= q.from and h < q.to if q.from < q.to else h >= q.from or h < q.to

## The bell that rings: one evening in five a city has a roof on fire, and more often with engines outside. {seed, period} or {}
static func fire(w: World, sid: int) -> Dictionary:
	var t: Dictionary = w.s.setts[sid]
	var day := int(w.s.hour / 24.0)
	var h := posmod(hash([w.s.seed, sid, day, "fire"]), 100000)
	if h % 100 >= [0, 9, 18][t.type] * (3 if t.has("siege") else 1) or t.get("fire", -1) == day: return {}
	var from := 9.0 + h / 100 % 13
	var now := fmod(w.s.hour, 24.0)
	return {"seed": h, "day": day} if now >= from and now < from + 2.0 else {}

## True on the day they start to count you as one of theirs.
static func like(w: World, sid: int, use: String, by: float) -> bool:
	var q := own(w.s.setts[sid], use)
	var was: bool = q.like >= FRIEND
	q.like = clampf(q.like + by, -40.0, 100.0)
	return q.like >= FRIEND and not was

## Something was done, and done well. A town that is looked after holds out longer.
static func done(w: World, need_: Dictionary, by: float, mood := 0.04) -> bool:
	var t: Dictionary = w.s.setts[need_.sid]
	own(t, need_.use).last = need_.period
	t["mood"] = clampf(t.get("mood", 0.5) + mood, 0.0, 1.0)
	if t.has("siege"): t.siege.will = clampf(t.siege.will + mood, 0.0, 1.0)
	return like(w, need_.sid, need_.use, by)

static func mods(w: World) -> Dictionary: # friends in ten Smithfields are worth no more than friends in one
	var m := {}
	var seen := {}
	for t in w.s.setts: for use in t.get("quarters", {}):
		if t.quarters[use].like < FRIEND or seen.has(use): continue
		seen[use] = true
		DB.add_mods(m, MODS[use])
	return m

static func dawn(w: World) -> void:
	for t in w.s.setts:
		if not t.has("quarters"): continue
		for use in t.quarters:
			var q: Dictionary = t.quarters[use]
			if q.like > KNOWN and w.s.hour > q.used + 24.0 * 40.0: q.like = maxf(q.like - 0.4, KNOWN) # out of sight
			if q.stall and t.battle < 0 and not t.has("siege") and not w.at_war(t.owner, w.s.player_nation): q.owed = minf(q.owed + 5.0 + 6.0 * t.get("mood", 0.5), 160.0)

static func stormed(w: World, t: Dictionary) -> void: # a stall does not survive a sack
	for use in t.get("quarters", {}): if t.quarters[use].stall:
		t.quarters[use].stall = false
		t.quarters[use].owed = 0.0
		w.log_event("stall", "Your stall in %s went in the sack, with everything on it." % t.name, {"sid": t.id})

static func forgets(w: World, sid: int) -> bool: # nobody in the poor quarter has seen anything
	return rec(w.s.setts[sid], "poor").eyes + 72.0 > w.s.hour
