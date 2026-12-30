class_name Almanac extends RefCounted
## The week, the moons and the feasts. A year is 96 days: three weeks of eight to a season, and three moons of thirty-two. The count of years turns over on
## Midwinter Day, which is the thirteenth of winter, and nobody can say why it is not in spring.
const DAYS := ["Daleday", "Fellday", "Reachday", "Holtday", "Burnday", "Mereday", "Crestday", "Havenday"]
const MOONS := ["Hand", "Hearth", "Chair"]
const FIRST := 398
## id: [first day of the year, counted from nought, how many days, name, what people say in the morning]
const FEASTS := {
	"thaw": [0, 1, "Thawday", "Doors are off their hinges all over the country, being washed. Old debts are read out."],
	"sitting": [4, 1, "Sitting Day", "People are wishing each other luck today, and cannot tell you what for."],
	"ride_north": [16, 4, "the Ride goes north", ""],
	"swap": [32, 1, "Swap Day", "It is Swap Day. Everybody has changed jobs with a neighbour until sunset. Do not eat anything."],
	"easy": [35, 1, "the Easy Night", "Tonight is the shortest night of the year. The youngest who can manage it sits up alone."],
	"thirds": [55, 1, "the Thirds", "The harvest is in. It is poured out in three heaps: one for the hand, one for the hearth, one for the chair."],
	"nobody": [59, 1, "Nobody's Night", "Tonight a loaf and a blanket are left on the last wall of the village, for Nobody."],
	"ride_south": [64, 4, "the Ride goes south", ""],
	"names": [71, 1, "Names Night", "Tonight they read the names."],
	"tenth": [83, 1, "the Night of the Tenth Chair", "Tonight is the longest night, and the last of the year. Every house that can puts out a table and leaves one chair empty."],
	"midwinter": [84, 1, "Midwinter Day", "It is Midwinter Day, so there is soup. The Assize sits."],
	"airing": [94, 1, "Airing Day", "It is Airing Day. Bedding, rugs and grievances are hung out of the windows. Whatever is said today may not be mentioned for a year."]}

static func date(w: World) -> int: return int(Country.day(w))                          # nought to 95
static func days(w: World) -> int: return int(w.s.hour / 24.0 + w.s.get("born", 0.0))  # since the first of the first spring
static func weekday(w: World) -> int: return posmod(date(w), 8)
static func moon(w: World) -> int: return date(w) / 32
static func moon_ends(w: World) -> bool: return date(w) % 32 == 31
static func year(w: World) -> int: return days(w) / 96 + int(date(w) >= FEASTS.midwinter[0])  # 0 is the year the story opens in
static func round_(w: World) -> int: return days(w) / 96                                    # the same, but counted from spring to spring
static func said(w: World) -> String: return "%s, %s %d" % [DAYS[weekday(w)], Country.SEASONS[Country.season(w)].to_lower(), date(w) % 24 + 1]
static func today(w: World, id: String) -> bool:
	var q: Array = FEASTS[id]
	return date(w) >= q[0] and date(w) < q[0] + q[1]
static func feast(w: World) -> String:
	for id in FEASTS: if today(w, id): return id
	return ""
static func tonight(w: World, id: String) -> bool: # a night begins at dusk on its day, and is over when it is light
	var h := fmod(w.s.hour, 24.0)
	return today(w, id) and h >= 18.0 or posmod(date(w) - 1, 96) == FEASTS[id][0] and h < 7.0
static func due(w: World, id: String, from: float) -> bool: return today(w, id) and fmod(w.s.hour, 24.0) >= from  # today, and not before this hour
static func until(w: World, id: String) -> int: return posmod(FEASTS[id][0] - date(w), 96) # days

## What a feast does to a war.
static func dawn(w: World) -> void:
	if Shore.here(w): return
	var id := feast(w)
	if id != "" and FEASTS[id][3] != "" and date(w) == FEASTS[id][0]:
		var words: String = FEASTS[id][3]
		var name_: String = FEASTS[id][2]
		if id == "nobody":
			words = Tale.words(w).get("feast_says", words)
			name_ = Tale.words(w).get("feast", name_)
		w.log_event("feast", words, {"feast": id, "name": name_})
	match id:
		"thirds": for t in w.s.setts: # and the third heap goes to whoever asks
			if t.battle >= 0 or t.has("siege"): continue
			t["mood"] = clampf(t.get("mood", 0.5) + (0.05 if Warden.level(t, "bread") > 0.4 else -0.05), 0.0, 1.0)
		"midwinter": for t in w.s.setts: t["mood"] = minf(t.get("mood", 0.5) + 0.03, 1.0)
	if posmod(date(w) - 1, 96) == FEASTS.names[0]: # far from home, on that night, and somebody read out the names anyway
		for a in w.s.armies:
			var home := w.nearest_sett(a.pos, func(x): return x.owner == a.nation)
			if home.is_empty() or home.pos.distance_to(a.pos) > w.far(700.0): Morale.lift(a, -0.05)
static func merry(w: World) -> float: # what a garrison is worth on the Easy Night, when most of it has been to the party
	return 0.88 if tonight(w, "easy") else 1.0
