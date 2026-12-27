class_name Brotherhoods extends RefCounted
## Orders that cross every border. hero.h.orders[id] = standing. Each keeps two houses; world.s.houses[id] = [sid]. A house in a sacked town is gone.
const LIST := {
	"riders": {"name": "The Assize Riders", "what": "Law between realms.", "gift": "Hearings go better for you, and people testify.", "foe": "quiet", "mods": {"influence": 0.04}},
	"lantern": {"name": "The Lantern Guild", "what": "Ward-keepers. They know how every city can be opened, and are sworn never to say.", "gift": "Wards cut your spells by less, and you hear which walls are weak on your own side.", "foe": "", "mods": {"cost": 0.02, "armor": 3}},
	"quiet": {"name": "The Quiet Hands", "what": "Thieves with a code.", "gift": "Cells open for you, and their houses ask no names.", "foe": "riders", "mods": {"stealth": 0.05}},
	"threads": {"name": "The Threadsisters", "what": "They mend banners, bury the dead, and know who is related to whom.", "gift": "They tell you where the missing were last seen.", "foe": "", "mods": {"retinue_hp": 0.04}},
	"wayfarers": {"name": "The Wayfarers", "what": "Cartographers. They believe in the Far Shore.", "gift": "They show you paths nobody has written down.", "foe": "", "mods": {"move": 0.012}},
	"red": {"name": "The Red Physicians", "what": "They heal both sides. Being neutral is the hardest job there is.", "gift": "They treat your scars, and more of your fallen live.", "foe": "exchange", "mods": {"heal": 0.05, "hp_regen": 0.3}},
	"chair": {"name": "The Tenth Chair", "what": "Scholars of the Ten, who no longer dine together.", "gift": "They teach words of power.", "foe": "", "mods": {"mp": 8, "cdr": 0.012}},
	"exchange": {"name": "The Free Companies' Exchange", "what": "The mercenaries' bank, court and gossip.", "gift": "Hired blades cost you a third less.", "foe": "red", "mods": {"retinue_dmg": 0.04, "gold": 0.04}}}
const RANKS := [[0.0, "Guest"], [15.0, "Friend"], [40.0, "Sworn"], [90.0, "Keeper"]]

## What people notice you doing: which orders care, and which craft it teaches.
const DEEDS := {
	"sail": {"wayfarers": 2.0, "craft": "seamanship", "xp": 16.0}, "wreck": {"craft": "seamanship", "xp": 30.0}, "crate": {"exchange": 3.0, "craft": "trade", "xp": 14.0}, "art": {"chair": 6.0, "wayfarers": 3.0, "craft": "lore", "xp": 20.0},
	"boss": {"exchange": 5.0, "wayfarers": 4.0, "chair": 3.0, "craft": "lore", "xp": 14.0},
	"bury": {"threads": 4.0, "red": 1.0}, "heal": {"red": 4.0, "craft": "medicine", "xp": 12.0}, "brew": {"red": 1.0, "craft": "alchemy", "xp": 10.0},
	"burgle": {"quiet": 4.0, "riders": -4.0, "craft": "larceny", "xp": 13.0}, "pocket": {"quiet": 1.0, "riders": -1.0, "craft": "larceny", "xp": 6.0},
	"enforce": {"riders": 8.0, "craft": "speech", "xp": 14.0}, "table": {"riders": 3.0, "red": 2.0, "craft": "speech", "xp": 16.0}, "speak": {"craft": "speech", "xp": 9.0},
	"bridge": {"wayfarers": 4.0, "lantern": 1.0, "craft": "engineering", "xp": 13.0}, "works": {"lantern": 3.0, "craft": "engineering", "xp": 10.0}, "forge": {"exchange": 1.0, "craft": "smithing", "xp": 13.0},
	"site": {"wayfarers": 3.0, "chair": 1.0, "craft": "lore", "xp": 9.0}, "marvel": {"chair": 5.0, "wayfarers": 3.0, "craft": "lore", "xp": 18.0},
	"contract": {"exchange": 4.0}, "duel": {"exchange": 3.0}, "spare": {"exchange": 2.0, "red": 2.0}, "share": {"exchange": 2.0, "craft": "trade", "xp": 14.0},
	"ride": {"craft": "riding", "xp": 7.0}, "found": {"threads": 5.0}, "sack": {"riders": -14.0, "red": -10.0, "threads": -10.0}, "murder": {"riders": -20.0, "red": -10.0, "quiet": -8.0}}

static func houses(w: World, id: String) -> Array:
	var all: Dictionary = w.s.get_or_add("houses", {})
	if not all.has(id):
		var r := RandomNumberGenerator.new()
		r.seed = hash([w.s.seed, id, "house"])
		var towns: Array = w.s.setts.filter(func(t): return t.type > 0).map(func(t): return t.id)
		var a: int = towns[r.randi() % towns.size()]
		all[id] = [a, towns[(towns.find(a) + 1 + r.randi() % (towns.size() - 1)) % towns.size()]]
	return all[id]
static func here(w: World, sid: int) -> Array: return LIST.keys().filter(func(id): return sid in houses(w, id))
static func sacked(w: World, sid: int) -> Array: # whose house stood there
	var lost := []
	for id in LIST: if sid in houses(w, id):
		houses(w, id).erase(sid)
		lost.append(id)
	return lost
static func standing(h: Dictionary, id: String) -> float: return h.get("orders", {}).get(id, -1.0)
static func rank(h: Dictionary, id: String) -> int: # -1 outside, 0 guest ... 3 keeper
	var s := standing(h, id)
	var r := -1
	if h.get("orders", {}).has(id): for q in RANKS: if s >= q[0]: r += 1
	return r
static func block(w: World, h: Dictionary, id: String) -> String:
	if houses(w, id).is_empty(): return "Nobody is left to ask"
	var foe: String = LIST[id].foe
	return "They will not have you while you are sworn to %s" % LIST[foe].name if foe != "" and rank(h, foe) >= 2 else ""
static func mods(h: Dictionary) -> Dictionary:
	var m := {}
	for id in h.get("orders", {}): if rank(h, id) >= 1: DB.add_mods(m, LIST[id].mods, float(rank(h, id)))
	return m
## Returns [order, new rank] for every step up or down.
static func hear(h: Dictionary, kind: String) -> Array:
	var out := []
	for id in h.get("orders", {}): if DEEDS[kind].has(id):
		var was := rank(h, id)
		h.orders[id] = clampf(h.orders[id] + DEEDS[kind][id], 0.0, 150.0)
		if rank(h, id) != was: out.append([id, rank(h, id)])
	return out
