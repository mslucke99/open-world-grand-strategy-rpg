class_name DelvePlan extends RefCounted
## Rooms in site order, with a spine and an alternate route drawn before any scenery.
const SIZE := 34
const PLANS := {
	"ruin": {
		"rooms": [
			["entry", 16, 28, 5, 5], ["guardroom", 16, 21, 5, 3],
			["mess", 16, 14, 5, 5], ["cart_bay", 7, 24, 5, 5],
			["stores", 7, 10, 5, 5], ["captains_hall", 16, 5, 7, 5],
		],
		"links": [[0, 1], [1, 2], [2, 5], [0, Vector2i(7, 28), 3], [3, 4], [4, Vector2i(7, 5), 5]],
		"annex": ["bunkroom", 24, 14, 5, 5], "off": 2,
	},
	"barrow": {
		"rooms": [
			["entry", 16, 28, 5, 3], ["forecourt", 16, 22, 7, 3],
			["memorial", 16, 14, 7, 5], ["ossuary", 7, 22, 5, 5],
			["offerings", 7, 14, 5, 5], ["tomb", 16, 6, 9, 5],
		],
		"links": [[0, 1], [1, 2], [2, 5], [1, 3], [3, 4], [4, 2]],
		"annex": ["crypt", 25, 14, 5, 5], "off": 2,
	},
	"cave": {
		"rooms": [
			["entry", 10, 27, 5, 5], ["minehead", 10, 20, 5, 5],
			["workings", 10, 11, 5, 7], ["pool", 22, 22, 7, 5],
			["chimney", 23, 12, 5, 7], ["hollow", 17, 5, 9, 5],
		],
		"links": [[0, 1], [1, 2], [2, Vector2i(10, 5), 5], [1, Vector2i(16, 20), Vector2i(16, 22), 3],
			[3, Vector2i(23, 22), 4], [4, Vector2i(23, 5), 5]],
		"annex": ["seam", 4, 12, 3, 5], "off": 2,
	},
}

var cells := PackedByteArray()
var rooms: Array[Rect2i] = []
var roles: Array[String] = []
var _turn: int
var _mirror: bool

func _init(kind: String, seed: int, tier: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed, "delve plan"])
	_turn = random.randi_range(0, 3)
	_mirror = random.randi_range(0, 1) == 1
	cells.resize(SIZE * SIZE)
	cells.fill(0)
	var def: Dictionary = PLANS[kind]
	var entries: Array = def.rooms.duplicate()
	if tier >= 2: entries.insert(entries.size() - 1, def.annex)
	for data in entries:
		var middle := Vector2i(data[1], data[2])
		var half := Vector2i(data[3] / 2, data[4] / 2)
		var a := _transform(middle - half)
		var b := _transform(middle + half)
		var room := Rect2i(a.min(b), a.max(b) - a.min(b) + Vector2i.ONE)
		roles.append(data[0])
		rooms.append(room)
		for z in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				cells[z * SIZE + x] = 1
	for points in def.links:
		for i in range(1, points.size()):
			_cut(_point(points[i - 1], def.rooms), _point(points[i], def.rooms))
	if tier >= 2:
		_cut(_point(def.off, def.rooms), _point(entries.size() - 2, entries))

func _point(value: Variant, entries: Array) -> Vector2i:
	if value is Vector2i: return _transform(value)
	return _transform(Vector2i(entries[value][1], entries[value][2]))

func _transform(tile: Vector2i) -> Vector2i:
	if _mirror: tile.x = SIZE - 1 - tile.x
	for i in _turn:
		tile = Vector2i(SIZE - 1 - tile.y, tile.x)
	return tile

func _cut(first: Vector2i, last: Vector2i) -> void:
	var tile := first
	while tile != last:
		if tile.x != last.x: tile.x += signi(last.x - tile.x)
		else: tile.y += signi(last.y - tile.y)
		cells[tile.y * SIZE + tile.x] = 1
