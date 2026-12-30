class_name Manner extends RefCounted
## How people build here. Each is learned from a real tradition, and each does something that its builders needed: a steep roof lets go of snow, a tower is for a family with
## enemies, and earth walls want everybody's hands once a year. One place, one manner. Holy buildings are nobody's to borrow, and keep the shape they had.
## Whom we learned each from is in docs/third-draft/23-where-ideas-came-from.md, and in the credits.
const S := RegionalArt.Surface
## walls, roofs, trims: colours. wall, roof: what it is made of. pitch: how steep. beams: timbers in the walls. gable: the narrow end to the street. shape: see roof(). lift: metres off the ground.
const ALL := {
	"painted": {"says": "The houses are painted, and no two that touch are the same colour. The fishers did it first, so that they could tell their own from the water.",
		"walls": ["#e8b9a0", "#e9d08c", "#a9c7bd", "#e6e0cf", "#c98f86", "#b9bfd6"], "roofs": ["#b0654a", "#a8573c", "#bd7650"], "trims": ["#f2ead6", "#e9dfc6"], "wall": S.PLASTER, "beams": false, "pitch": 0.62, "balcony": true},
	"gabled": {"says": "The gables go up in steps. They say here that it is so that the sweep can get to the chimney. Every step is one good year.",
		"walls": ["#a8604a", "#93513f", "#b87a5c", "#8a5a4c"], "roofs": ["#5c4a48", "#6b4a3e", "#4e4c52"], "trims": ["#e6dcc4", "#d9cdb2"], "wall": S.STONE, "beams": false, "pitch": 1.12, "gable": true, "shape": "steps"},
	"tower": {"says": "Each family has a tower, for when it is not speaking to the next family. Some of the towers have not been spoken to for two hundred years.",
		"walls": ["#97938a", "#a59c8c", "#87857e"], "roofs": ["#4f555c", "#5d5a56"], "trims": ["#5c574e", "#4b4740"], "wall": S.STONE, "beams": false, "pitch": 0.72, "tower": 0.34},
	"steep": {"says": "The roofs are like two hands, put together. The snow slides off, and in the winter there are silkworms, or grandchildren, on every floor of them.",
		"walls": ["#7d6248", "#8d7355", "#6d563f"], "roofs": ["#a08a5c", "#93805a", "#867350"], "trims": ["#4a382b", "#5a4535"], "wall": S.TIMBER, "beams": false, "pitch": 1.95, "gable": true, "thatch": true, "eaves": 1.5, "attic": true},
	"keel": {"says": "The roofs are boats, turned over. It is what the first of them slept under, and nobody has thought of anything better.",
		"walls": ["#8a735c", "#6f655c", "#9a7f62"], "roofs": ["#8d7a60", "#7c7262", "#9a8262"], "trims": ["#b5503c", "#d6b25a", "#e6dcc4"], "wall": S.TIMBER, "beams": false, "pitch": 1.25, "gable": true, "shape": "keel", "timber_roof": true},
	"turf": {"says": "The houses have grass on them. In June there is generally somebody's sheep up there as well.",
		"walls": ["#5d5752", "#6c625a", "#9a5344"], "roofs": ["#76934a", "#6a8a45", "#829a55"], "trims": ["#ece4d0", "#e2d7bd"], "wall": S.TIMBER, "beams": false, "pitch": 1.0, "gable": true, "shape": "turf", "eaves": 0.4},
	"ring": {"says": "The walls are earth, a yard thick, and all the rooms are the same size. There was a lord who asked for a bigger one. He was given the same as everybody, and a broom.",
		"walls": ["#c9a468", "#d1b07a", "#bd9458"], "roofs": ["#4c4844", "#57504a"], "trims": ["#6b4a32", "#5a3f2c"], "wall": S.PLASTER, "beams": false, "pitch": 0.66, "eaves": 2.0, "gallery": true},
	"felt": {"says": "Half of the houses are round, and made out of felt. They can be gone by noon. They have been here for nineteen years, and they still say *by noon*.",
		"walls": ["#d9c8a4", "#cbb58c", "#e2d6ba"], "roofs": ["#8a7350", "#7c6a4c"], "trims": ["#a8452f", "#c7862f", "#3f6a72"], "wall": S.PLASTER, "beams": false, "pitch": 0.55, "tents": 0.6},
	"ruled": {"says": "Every house is as wide as every other house. The windows are where windows go. There is a drawing of the whole town, and the town has been corrected to match it.",
		"walls": ["#ddd8ca", "#d5d1c6", "#e4dfd0"], "roofs": ["#66707a", "#5b656f"], "trims": ["#f0ece0", "#bcb7aa"], "wall": S.STONE, "beams": false, "pitch": 0.7, "shape": "hip", "pilasters": true},
	"lantern": {"says": "There is a little glass room on top of each roof, and in every one of them there is somebody with a book.",
		"walls": ["#a39c90", "#978f86", "#b0a896"], "roofs": ["#4b5158", "#565a5c", "#6a5648"], "trims": ["#cfc7b4", "#5a5148"], "wall": S.STONE, "beams": false, "pitch": 1.05, "cupola": 0.55},
	"stilts": {"says": "The houses stand on legs. The first of them were built by people that somebody was chasing, and who had noticed that he could not swim.",
		"walls": ["#9c8258", "#8b7350", "#a98f63"], "roofs": ["#a8905a", "#9b8452"], "trims": ["#5d4a35", "#6d573d"], "wall": S.TIMBER, "beams": false, "pitch": 1.2, "thatch": true, "eaves": 1.3, "lift": 0.85},
	"earth": {"says": "The whole town is made of earth, and once a year everybody plasters it again, all in one day. There is music. The children are in charge of being trodden in.",
		"walls": ["#c08a5c", "#b57f52", "#c99a6c"], "roofs": ["#b98a5e", "#ad7f54"], "trims": ["#6d4a30", "#5c3f2a"], "wall": S.PLASTER, "beams": false, "shape": "earth"}}
const OF_REALM := {"maravel": "painted", "sarn": "gabled", "drakhan": "tower", "dawnsee": "steep", "skerry": "keel", "greenhold": "ring", "ulvar": "felt", "ysmerin": "ruled", "college": "lantern"}

## Which it is, for a place: what the ground asks for comes first, and then whoever built it. "" is timber and plaster in the low country and stone in the high.
static func of(w: World, t: Dictionary) -> String:
	if Shore.here(w): return ""
	if t.id == earth(w): return "earth"
	var kind := String(w.nation(t.home).get("kind", ""))
	if t.type == 0:
		var high: float = w.land.raw(t.pos.x, t.pos.y)
		if t.id == Powers.seat(w, "rafts") or w.land.biome_at(t.pos.x, t.pos.y) == Land.Biome.MARSH: return "stilts"
		if high > 42.0 or w.land.biome_at(t.pos.x, t.pos.y) == Land.Biome.SNOW: return "steep"
		if t.pos.y < -w.land.hz * 0.62 and Crowns.coastal(w, t.id): return "turf"
		if high > 30.0 and kind != "drakhan": return ""
	return OF_REALM.get(kind, "")
static var _earth := {}
static func earth(w: World) -> int: # one town in the country, well away from the first fair, in the driest open ground there is
	if not _earth.has(w.s.seed):
		var out := -1
		var best := -INF
		for t in w.s.setts: if t.type == 1 and w.land.biome_at(t.pos.x, t.pos.y) == Land.Biome.MEADOW and t.id != People.stage(w).get("fair", -1) and t.id != People.stage(w).get("wall", -1):
			var v: float = t.pos.y / w.land.hz + absf(t.pos.x) / w.land.hx * 0.3
			if v > best:
				best = v
				out = t.id
		_earth[w.s.seed] = out
	return _earth[w.s.seed]
static func says(id: String) -> String: return ALL.get(id, {}).get("says", "")
static func tones(id: String, what: String) -> Array: return ALL[id][what].map(func(c): return Color(c))
