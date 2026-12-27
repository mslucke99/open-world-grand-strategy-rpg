class_name Crafts extends RefCounted
## Skills with no hearthstone and no owner: hero.h.crafts[k] = {rank 0-10, xp, last: {context: hour}}. Conquest cannot take them.
## Also weaves (two skills that have met), scars, and the names your things earn. All of it ends up in Hero.stats through mods().
const LIST := {
	"riding": {"name": "Horsemanship", "desc": "You travel and ride faster.", "how": "Practised by long rides."},
	"smithing": {"name": "Smithing", "desc": "You can forge arms for a garrison and temper your own weapon.", "how": "Practised at a forge."},
	"alchemy": {"name": "Alchemy", "desc": "Herbs become potions, and a fevered town can be treated.", "how": "Practised by brewing."},
	"medicine": {"name": "Medicine", "desc": "More of your fallen live, and scars can be treated.", "how": "Practised on the wounded."},
	"engineering": {"name": "Engineering", "desc": "Bridges go up sooner, and siege work costs you less time.", "how": "Practised on bridges and walls."},
	"speech": {"name": "Speech", "desc": "People agree with you more often, in halls and at tables.", "how": "Practised whenever somebody might say no."},
	"larceny": {"name": "Larceny", "desc": "Locks, pockets and cells open more easily.", "how": "Practised on other people's doors."},
	"trade": {"name": "Trade", "desc": "You sell for more, and may buy a share in a caravan.", "how": "Practised by risking money on a road."},
	"seamanship": {"name": "Seamanship", "desc": "You are wrecked less often. At rank 4 you can hear where the fog is thin.", "how": "Practised at sea."},
	"lore": {"name": "Lore", "desc": "Old places tell you more: words of power, lost manuals, weak points.", "how": "Practised in old places."}}
const TOP := 10
const ALONE := 6                         # as far as anybody gets without a master

static func rec(h: Dictionary, k: String) -> Dictionary: return h.get_or_add("crafts", {}).get_or_add(k, {"rank": 0, "xp": 0.0, "last": {}})
static func rank(h: Dictionary, k: String) -> int: return h.get("crafts", {}).get(k, {}).get("rank", 0)
static func need(r: int) -> float: return 18.0 + 16.0 * r
static func roof(h: Dictionary, k: String) -> int: return TOP if k in h.get("mastered", []) else ALONE

## New and hard teaches far more than the same thing twice. Returns true on a new rank.
static func learn(h: Dictionary, k: String, xp: float, context: String, hour: float) -> bool:
	var q := rec(h, k)
	var before: float = q.last.get(context, -INF)
	q.last[context] = hour
	if q.last.size() > 40: q.last.erase(q.last.keys()[0])
	if q.rank >= roof(h, k): return false
	q.xp += xp * (1.6 if before == -INF else 0.3 if hour - before < 96.0 else 1.0)
	if q.xp < need(q.rank): return false
	q.xp -= need(q.rank)
	q.rank += 1
	return true

## Two people in the world know each craft to the end. {sid, pid}. If the war takes them both, only a ruin can teach it again.
static func masters(w: World, k: String) -> Array:
	var all: Dictionary = w.s.get_or_add("masters", {})
	if not all.has(k):
		var r := RandomNumberGenerator.new()
		r.seed = hash([w.s.seed, k, "master"])
		var towns: Array = w.s.setts.filter(func(t): return t.type > 0)
		all[k] = []
		for i in 2:
			var t: Dictionary = towns[r.randi() % towns.size()]
			var folk: Array = Folk.town(w, t.id).people.filter(func(p): return p.age > 30)
			if folk.is_empty(): folk = Folk.town(w, t.id).people
			var p: Dictionary = folk[r.randi() % folk.size()]
			p["master"] = k
			all[k].append({"sid": t.id, "pid": p.id})
	return all[k]
static func living(w: World, k: String) -> Array:
	return masters(w, k).filter(func(m): return not Folk.person(w, m.pid).get("state", "dead") in ["dead", "gone"])

# ---------------------------------------------------------------- weaves
const WEAVES := {
	"edge": {"a": "fire", "la": 20, "b": "smithing", "lb": 3, "name": "The Burning Edge", "desc": "Your blades hold a flame after the forge.", "mods": {"f_ignite_blade": 1}},
	"rumour": {"a": "shadow", "la": 20, "b": "speech", "lb": 3, "name": "The Planted Word", "desc": "In an enemy tavern you can start a rumour that people believe they thought of.", "mods": {}},
	"shieldward": {"a": "bulwark", "la": 20, "b": "medicine", "lb": 3, "name": "The Surgeon's Shield", "desc": "Those near you recover while your shield is up.", "mods": {"f_block_heal": 1}},
	"brittle": {"a": "blade", "la": 25, "b": "frost", "lb": 20, "name": "Brittle Steel", "desc": "Heavy blows shatter whatever is cold.", "mods": {"f_shatter": 1}},
	"thunderstep": {"a": "storm", "la": 25, "b": "shadow", "lb": 20, "name": "Thunderstep", "desc": "A kill hides you in its own noise.", "mods": {"f_kill_stealth": 1}},
	"twinned": {"a": "frost", "la": 25, "b": "storm", "lb": 25, "name": "The Twinned Winter", "desc": "Cold and lightning finish each other's work.", "mods": {"f_superconduct": 1}},
	"firefletch": {"a": "archery", "la": 25, "b": "fire", "lb": 15, "name": "Firefletching", "desc": "Your arrows burn.", "mods": {"f_ignite_arrows": 1}},
	"hymn": {"a": "bulwark", "la": 25, "b": "faith", "lb": 15, "name": "The Shield Hymn", "desc": "A blocked blow rings like a bell, and they feel it.", "mods": {"f_block_nova": 1}},
	"bitter": {"a": "shadow", "la": 20, "b": "alchemy", "lb": 3, "name": "The Bitter Knife", "desc": "What is on the blade does the rest.", "mods": {"f_poison": 1}},
	"saddlebow": {"a": "archery", "la": 20, "b": "riding", "lb": 3, "name": "Saddlebow", "desc": "You have learnt when all four hooves are off the ground.", "mods": {"dmg_archery": 0.1, "crit": 0.03}},
	"warsong": {"a": "command", "la": 20, "b": "speech", "lb": 4, "name": "War Song", "desc": "Your people fight better when you will not stop talking.", "mods": {"retinue_dmg": 0.12, "retinue_hp": 0.1}},
	"mine": {"a": "fire", "la": 20, "b": "engineering", "lb": 3, "name": "The Shaped Charge", "desc": "You know where a fire wants to go.", "mods": {"aoe": 0.18}},
	"oldtongue": {"a": "storm", "la": 25, "b": "lore", "lb": 4, "name": "The Old Tongue", "desc": "Said properly, some words answer twice.", "mods": {"f_echo": 1}},
	"bones": {"a": "great", "la": 20, "b": "medicine", "lb": 3, "name": "Knowing Where the Bones Are", "desc": "Yours, and theirs.", "mods": {"hp_pct": 0.08, "crit_dmg": 0.12}}}

static func level(h: Dictionary, k: String) -> int: return h.skills[k].lvl if h.skills.has(k) else rank(h, k)
static func woven(h: Dictionary, k: String) -> bool:
	var q: Dictionary = WEAVES[k]
	return k in h.get("weaves", []) and level(h, q.a) >= q.la and level(h, q.b) >= q.lb
static func show(h: Dictionary, k: String) -> bool: # you have met somebody who does this
	if k in h.get_or_add("weaves", []): return false
	h.weaves.append(k)
	return true
static func of_rival(q: Dictionary) -> String: return WEAVES.keys()[hash([q.name, q["class"]]) % WEAVES.size()]

# ---------------------------------------------------------------- scars
const SCARS := {
	"eye": {"name": "A ruined eye", "desc": "Worse with a bow. People find it hard to look away, or to lie.", "mods": {"dmg_archery": -0.12, "price": 0.05, "influence": 0.08}},
	"hands": {"name": "Burned hands", "desc": "A weaker grip, and less that still hurts.", "mods": {"aspd": -0.05, "armor": 8}},
	"lung": {"name": "A drowned lung", "desc": "Short of breath. You learnt to be still.", "mods": {"sp": -14, "mp": 16, "mp_regen": 0.4}},
	"knee": {"name": "A bad knee", "desc": "Slower. You have stopped giving ground.", "mods": {"move": -0.03, "block": 0.08, "armor": 4}},
	"winter": {"name": "A bad winter", "desc": "You do not shake it off as you did. Nothing much frightens you now.", "mods": {"hp": -12, "status": 0.1, "cdr": 0.03}},
	"jaw": {"name": "A split jaw", "desc": "Merchants flinch. Your people do as they are told.", "mods": {"price": -0.04, "retinue_dmg": 0.09}},
	"shake": {"name": "A shaking hand", "desc": "Your best blow is not what it was. You make up for it in number.", "mods": {"crit_dmg": -0.12, "aspd": 0.05}}}
static func scar(h: Dictionary, rng: RandomNumberGenerator) -> String:
	var left: Array = SCARS.keys().filter(func(k): return not h.get("scars", []).any(func(s): return s.kind == k))
	if h.get("scars", []).size() >= 3 or left.is_empty(): return ""
	return left[rng.randi() % left.size()]

# ---------------------------------------------------------------- named things
const NAMES := {
	"gate": {"slot": ["offhand", "armor"], "name": "the Gate of %s", "text": "You held a breach at %s until it was over.", "mods": {"block": 0.08, "retinue_hp": 0.08, "armor": 4}},
	"captain": {"slot": ["weapon"], "name": "%s's Regret", "text": "It beat down %s in front of everybody.", "mods": {"dmg_all": 0.04, "crit": 0.02}},
	"duel": {"slot": ["weapon"], "name": "the Answer", "text": "It settled an argument with %s.", "mods": {"crit": 0.04, "influence": 0.05}},
	"hope": {"slot": ["armor"], "name": "First Through at %s", "text": "You went in first at %s, and came out.", "mods": {"hp": 18, "move": 0.02}},
	"hail": {"slot": ["bow"], "name": "the Hail at %s", "text": "They counted the arrows at %s, and stopped counting.", "mods": {"dmg_archery": 0.06}},
	"word": {"slot": ["charm"], "name": "the Word of %s", "text": "You made them keep a promise at %s.", "mods": {"influence": 0.1, "price": 0.03}},
	"beast": {"slot": ["weapon", "bow"], "name": "%s's End", "text": "It was the last thing %s saw.", "mods": {"dmg_all": 0.06}}}
static func christen(hero: Hero, kind: String, about: String, hour: float) -> Dictionary: # {} when nothing you carry can take it
	var q: Dictionary = NAMES[kind]
	for s in q.slot:
		var it: Variant = hero.h.gear.get(s)
		if it == null or it.has("none") or it.has("deed"): continue
		var nm: String = q.name % about if "%s" in q.name else q.name
		it["deed"] = {"name": nm, "text": q.text % about if "%s" in q.text else q.text, "h": hour}
		DB.add_mods(it.mods, q.mods)
		it["value"] = it.get("value", 20) * 1.6 + 60
		it.name = "%s, %s" % [it.name, nm]
		return it
	return {}

# ---------------------------------------------------------------- everything together
static func mods(hero: Hero) -> Dictionary:
	var h := hero.h
	var m := {}
	for k in WEAVES: if woven(h, k): DB.add_mods(m, WEAVES[k].mods)
	for s in h.get("scars", []): DB.add_mods(m, SCARS[s.kind].mods)
	DB.add_mods(m, Brotherhoods.mods(h))
	m["price"] = m.get("price", 0.0) + 0.012 * rank(h, "trade")
	m["stealth"] = m.get("stealth", 0.0) + 0.01 * rank(h, "larceny")
	return m
