class_name Lanes extends RefCounted
## Every city and every county seat has somebody who runs its lanes. They hold a quarter or two or three, take a little from everybody in them, and know
## things. A town that is looked after shrinks them. You can break them, quarter by quarter, or pay them, and then they want another street for it.
## sett.lanes = {grip: quarters they hold, 0 to 3, like: what their boss thinks of you, drift, door: hour until which a gate is not quite locked, bread: hour of the last sacks, mine, owed}
## w.s.ears: until when you hear of every rider of the enemy's, wherever you are.
const MOST := 3
const NAMES := ["the Candle Street people", "the Eel Boys", "the Honest Weights", "the Long Aprons", "the Second Shift", "the Tuesday Club", "the Wet Rope", "the Uncles", "the Lamplighters' Friends", "the Ninth Guild"]
const PRICE := {"bread": 90, "door": 200, "ears": 80}
const DOOR := 14.0       # days
const EARS := 10.0
const AGAIN := 72.0      # hours between one load of sacks and the next

static func has(t: Dictionary) -> bool: return t.type == 2 or t.type == 1 and t.get("seat", false)
static func rec(t: Dictionary) -> Dictionary: return t.get("lanes", {})
static func grip(t: Dictionary) -> int: return rec(t).get("grip", 0)
static func gang(w: World, t: Dictionary) -> String: return NAMES[posmod(hash([w.s.seed, t.id, "lanes"]), NAMES.size())]
static func boss(w: World, t: Dictionary) -> String: return Chamber.person(w, ["boss", t.id])
static func open_door(w: World, t: Dictionary) -> bool: return rec(t).get("door", -1.0) > w.s.hour
static func hears(w: World) -> bool: return w.s.get("ears", -1.0) > w.s.hour
static func own(w: World, t: Dictionary) -> Dictionary:
	if not t.has("lanes"): t["lanes"] = {"grip": 1 + int(posmod(hash([w.s.seed, t.id, "grip"]), 3) == 0), "like": 0.0, "drift": 0.0, "door": -1.0, "bread": -999.0, "mine": false, "owed": 0.0}
	return t.lanes
static func will(t: Dictionary) -> float: return 0.03 * grip(t) # what they cost a town on the day a siege begins: everybody knows who will be all right

static func dawn(w: World) -> void:
	for t in w.s.setts:
		if not has(t): continue
		var q := own(w, t)
		var mood: float = t.get("mood", 0.5)
		t["mood"] = maxf(mood - 0.002 * q.grip, 0.0)
		if q.mine:
			if t.owner == w.s.player_nation: q.owed = minf(q.owed + 7.0, 140.0)
			continue
		q.drift += 1.0 / 8.0 if t.has("siege") else 1.0 / 12.0 if mood < 0.42 else -1.0 / 16.0 if mood > 0.68 else 0.0
		if q.drift >= 1.0:
			q.drift = 0.0
			q.grip = mini(q.grip + 1, MOST)
		elif q.drift <= -1.0:
			q.drift = 0.0
			q.grip = maxi(q.grip - 1, mini(q.grip, 1)) # good times never end them altogether

# ---------------------------------------------------------------- doing business
static func price(t: Dictionary, k: String) -> int: return 0 if rec(t).get("mine", false) else int(PRICE[k] * clampf(1.25 - rec(t).get("like", 0.0) * 0.01, 0.6, 1.6))
static func block(w: World, t: Dictionary, k: String) -> String: # why not, or ""
	var foe: bool = w.at_war(t.owner, w.s.player_nation)
	match k:
		"bread":
			if foe or not t.has("siege"): return "Nobody is short of bread here"
			if rec(t).bread + AGAIN > w.s.hour: return "\"Not every night. They are not blind out there.\""
		"door":
			if not foe: return "It is your own gate"
			if open_door(w, t): return "It is not quite locked already"
		"ears": if hears(w): return "You are hearing it already"
	return ""
static func deal(w: World, t: Dictionary, k: String) -> void: # and now they are owed a street
	var q := own(w, t)
	if block(w, t, k) != "": return
	match k:
		"bread":
			q.bread = w.s.hour
			t.food = minf(t.food + Logistics.STORAGE[t.type] * 0.14, Logistics.STORAGE[t.type])
		"door": q.door = w.s.hour + DOOR * 24.0
		"ears": w.s["ears"] = w.s.hour + EARS * 24.0
	if q.mine: return
	q.like = minf(q.like + 12.0, 100.0)
	q.grip = mini(q.grip + 1, MOST)
	q.drift = 0.0

# ---------------------------------------------------------------- or not doing it
static func beaten(w: World, t: Dictionary) -> void: # one quarter less, and everybody saw it
	var q := own(w, t)
	q.grip = maxi(q.grip - 1, 0)
	q.like = maxf(q.like - 30.0, -100.0)
	q.drift = 0.0
	q.door = -1.0
	t["mood"] = minf(t.get("mood", 0.5) + 0.06, 1.0)
	if t.has("siege"): t.siege.will = minf(t.siege.will + 0.05, 1.0)
static func finish(w: World, t: Dictionary, how: String) -> void: # the boss, on one knee: "watch" or "mine"
	var q := own(w, t)
	if how == "mine":
		q.merge({"grip": 1, "mine": true, "like": 60.0, "owed": 0.0}, true)
		return
	q.merge({"grip": 0, "mine": false, "drift": -1.5}, true) # it takes a long bad time before somebody tries again
	t["mood"] = minf(t.get("mood", 0.5) + 0.08, 1.0)
