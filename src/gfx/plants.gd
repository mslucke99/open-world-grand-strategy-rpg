class_name Plants extends RefCounted
## The plants that come in sets, one script here in plants/ and one in tools/blender/ for each. A set's KINDS say how many forms a
## kind has, how it is painted and the most triangles a form may have; its draw() is the plain drawing, for Light graphics and
## for what is further off. Close to you Flora.close() uses the part from Blender instead.
const SETS := {
	"sward": preload("res://src/gfx/plants/sward.gd"),
	"glade": preload("res://src/gfx/plants/glade.gd"),
	"blooms": preload("res://src/gfx/plants/blooms.gd"),
	"copse": preload("res://src/gfx/plants/copse.gd"),
	"hedge": preload("res://src/gfx/plants/hedge.gd"),
	"mere": preload("res://src/gfx/plants/mere.gd"),
	"heath": preload("res://src/gfx/plants/heath.gd"),
	"wold": preload("res://src/gfx/plants/wold.gd"),
	"abroad": preload("res://src/gfx/plants/abroad.gd"),
}
static var _of := {} # kind -> [set, what its KINDS say]

static func known(kind: String) -> Array: # [] where no set has it
	if _of.is_empty():
		for name: String in SETS:
			for k: String in SETS[name].KINDS: _of[k] = [name, SETS[name].KINDS[k]]
	return _of.get(kind, [])

static func draw(b: MB, kind: String, variant: int, far: bool, r: RandomNumberGenerator) -> void:
	var q := known(kind)
	if not q.is_empty(): SETS[q[0]].draw(b, kind, variant, far, r)

static func close(b: MB, kind: String, variant: int) -> bool:
	var q := known(kind)
	return not q.is_empty() and Parts.add(b, q[0], Transform3D.IDENTITY, q[1].paint, kind + str(variant))

# ---------------------------------------------------------------- the small ones that stand in patches (meadow.gd sows them, 40 m at a time)
## By kind of country: [kind, how many to a cell of 8 m where it grows well, how choosy it is, size, first and last day of its season as a part of the year].
## Choosy: -0.5 is nearly everywhere, 0 in half of the country, 0.25 here and there. Each kind has patches of its own.
const SPREAD := {
	Land.Biome.COAST: [["shells", 1.2, -0.2, 0.7, 0.0, 1.0], ["thrift", 3.0, 0.02, 1.1, 0.05, 0.6], ["seaholly", 1.2, 0.08, 1.0, 0.08, 0.7], ["dune", 1.6, -0.02, 0.8, 0.0, 1.0]],
	Land.Biome.MARSH: [["irises", 4.0, 0.05, 1.1, 0.05, 0.5], ["kingcup", 2.4, 0.04, 1.1, 0.0, 0.45], ["bulrush", 1.8, 0.08, 1.0, 0.0, 1.0], ["reeds", 2.2, 0.02, 0.9, 0.0, 1.0], ["cotton", 2.4, 0.06, 1.0, 0.05, 0.6]],
	Land.Biome.MEADOW: [["oxeye", 3.4, 0.05, 1.0, 0.08, 0.55], ["poppy", 3.6, 0.10, 1.0, 0.10, 0.52], ["buttercup", 3.6, 0.03, 1.0, 0.03, 0.5], ["parsley", 1.5, 0.06, 1.0, 0.05, 0.5], ["cornflower", 2.4, 0.13, 1.0, 0.12, 0.55], ["thistle", 0.7, 0.08, 1.0, 0.1, 0.8]],
	Land.Biome.WOODLAND: [["fern", 2.6, -0.06, 1.0, 0.0, 1.0], ["bluebells", 6.0, 0.06, 1.1, 0.02, 0.34], ["anemone", 4.0, 0.06, 1.1, 0.0, 0.3], ["bracken", 1.6, 0.06, 1.0, 0.0, 1.0], ["foxglove", 0.9, 0.09, 1.0, 0.1, 0.52]],
	Land.Biome.MOOR: [["heather", 7.5, -0.10, 0.75, 0.0, 1.0], ["bilberry", 2.0, 0.04, 0.9, 0.0, 1.0], ["bracken", 1.4, 0.10, 0.9, 0.0, 1.0], ["cotton", 1.6, 0.13, 0.9, 0.05, 0.6]],
	Land.Biome.HIGHLAND: [["scree", 2.0, -0.10, 0.7, 0.0, 1.0], ["cushion", 2.0, 0.02, 1.0, 0.05, 0.6], ["heather", 2.6, 0.06, 0.7, 0.0, 1.0], ["bilberry", 1.6, 0.05, 0.8, 0.0, 1.0]],
	Land.Biome.SNOW: [["scree", 0.9, -0.10, 0.7, 0.0, 1.0], ["cushion", 0.7, 0.10, 0.9, 0.08, 0.5]],
}
const SPREAD_FAR := { # and on the far shore
	Land.Biome.COAST: [["shells", 1.2, -0.2, 0.7, 0.0, 1.0], ["seaholly", 1.4, 0.05, 1.0, 0.03, 0.8], ["dune", 1.4, 0.0, 0.8, 0.0, 1.0]],
	Land.Biome.MEADOW: [["lavender", 2.6, 0.05, 1.0, 0.0, 0.8], ["poppy", 3.4, 0.05, 1.0, 0.02, 0.5], ["thistle", 0.8, 0.06, 1.0, 0.05, 0.9]],
	Land.Biome.WOODLAND: [["lavender", 1.8, 0.05, 1.0, 0.0, 0.8], ["fern", 1.0, 0.08, 0.9, 0.0, 1.0]],
	Land.Biome.MOOR: [["lavender", 1.8, 0.05, 0.9, 0.0, 0.8], ["thistle", 0.8, 0.06, 1.0, 0.0, 0.9]],
}

static func spread(biome: Land.Biome) -> Array:
	return SPREAD_FAR[biome] if RegionalArt.abroad and SPREAD_FAR.has(biome) else SPREAD.get(biome, [])

static func forms(kind: String) -> int:
	var q := known(kind)
	return q[1].forms if not q.is_empty() else {"heather": 2, "scree": 2}.get(kind, 1)

static func season(y: float) -> int: # a number that changes whenever something begins or ends its season
	var n := 0
	for table: Dictionary in [SPREAD, SPREAD_FAR]: for list: Array in table.values(): for q: Array in list:
		n += int(y >= q[4]) + int(y > q[5])
	return n
