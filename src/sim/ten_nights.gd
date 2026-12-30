class_name TenNights extends RefCounted
## Ten nights that you were not there. Read a book without end aloud, at the hearth it was written by and in the hour it was written, and you are one of the crew
## for as long as it takes to do one job. What you bring back is the oldest art of that tradition, in the shape it had before anybody was afraid of it.
## Nights stages them, the words are in content/nights.json, and what you have learned is kept on the hero: nights = {id: hour}.
const ORDER := ["dale", "fell", "reach", "holt", "burn", "mere", "crest", "haven", "wick", "hallow"]
const FROM := 4.0       # the last hour before dawn, and a little more, because it is a long way to have come
const TILL := 6.1
const NEAR := 26.0      # from the hearthstone, which is somewhere under the middle of the city

static func words() -> Dictionary: return Content.file("nights")
static func skill(id: String) -> String: return Relics.words().books[id].skill
static func art(id: String) -> String: return DB.ability_of(skill(id), DB.OLD_ART)
static func learned(h: Dictionary) -> Dictionary: return h.get("nights", {})
static func learn(w: World, h: Dictionary, id: String) -> bool: # true the first time
	var mine: Dictionary = h.get_or_add("nights", {})
	Tale.mark(w, "night_" + id)
	if mine.has(id): return false
	mine[id] = w.s.hour
	return true

static func abbey(w: World, id: String) -> Dictionary: # the city whose hearth has that manner. It never moves
	var home := Shore.home(w)
	var towns: Array = home.setts
	for want in [func(t): return t.type == 2 and t.get("theme", "") == skill(id), func(t): return t.type > 0 and t.get("theme", "") == skill(id), func(t): return t.type == 2, func(t): return t.type > 0]:
		var some: Array = towns.filter(want)
		if not some.is_empty(): return some[posmod(hash([w.s.seed, id, "abbey"]), some.size())]
	return towns[0]
static func open(w: World) -> bool: return fmod(w.s.hour, 24.0) >= FROM and fmod(w.s.hour, 24.0) < TILL
static func book_here(w: World, at_: Vector2) -> Dictionary: # one that you carry, and that was written where you are standing
	if Shore.here(w): return {}
	for q in Relics.mine(w, "book"):
		if q.id == "hallow": continue # hers is a stair, a long way from here
		var t := abbey(w, q.id)
		if t.pos.distance_to(at_) < NEAR and t.battle < 0: return q
	return {}
static func where(w: World, id: String) -> String: # what it says inside the cover
	if id == "hallow": return "There is no place written in it. It has a harbour stamp, from over the sea."
	return "Inside the cover it says where it was written: %s, by the hearth, in the last hour before dawn." % abbey(w, id).name

## Who does it, in this world's telling. Most of them are always the same person.
static func errand(w: World) -> Dictionary: return words().nights.haven.tellings.get(Tale.words(w).id, words().nights.haven.tellings.nobadi)
static func who(w: World, id: String) -> String:
	var d := Tale.words(w)
	match id:
		"haven": return d.kept
		"reach": return "hallow" if d.went == "reach" else "reach"
	return id
static func about(w: World) -> Array: # the nine who were left, in the first winter
	return ORDER.filter(func(k): return k != Tale.words(w).went)
