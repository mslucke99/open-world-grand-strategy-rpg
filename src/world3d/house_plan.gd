class_name HousePlan extends RefCounted
## The inside of one building on a grid of half metres: rooms, doorways, stairs and furniture. No scenery and no nodes, so a test can walk through thousands.
## Every floor is an island of its own on the same grid; stairs join them. A room is {role, rect, floor}; a thing is {what, act, room, pos, yaw, hx, hz, stand}.
const N := 128
const T := 0.5
const ISLES := [Vector2i(6, 6), Vector2i(66, 6), Vector2i(6, 66), Vector2i(66, 66)] # street, first, second, cellar
const CELLAR := 3
const DOOR := 3              # cells
## What stands in each kind of room: [thing, what can be done with it, how wide and how deep in cells]. "~" stands free, away from the walls.
const FURNISH := {
	"hall": [["hearth", "", 5, 2], ["~table", "leave", 4, 3], ["dresser", "", 4, 1], ["coats", "", 3, 1]],
	"kitchen": [["stove", "", 4, 2], ["~kitchen", "", 4, 2], ["barrels", "", 3, 2], ["larder", "", 4, 1]],
	"parlour": [["hearth", "", 5, 2], ["~armchairs", "", 4, 3], ["books", "", 4, 1], ["clock", "", 1, 1]],
	"bedroom": [["bed", "", 3, 5], ["chest", "chest", 3, 2], ["wardrobe", "", 3, 1], ["washstand", "", 2, 1]],
	"study": [["desk", "letters", 4, 2], ["books", "", 4, 1], ["strongbox", "strongbox", 2, 2]],
	"store": [["barrels", "", 3, 2], ["crates", "", 3, 2], ["sacks", "", 3, 2]],
	"hovel": [["hearth", "", 5, 2], ["pallet", "", 2, 4], ["pallet", "", 2, 4], ["~table", "leave", 4, 3], ["chest", "chest", 3, 2]],
	"shop": [["~counter", "till", 7, 2], ["shelves", "stock", 5, 1], ["shelves", "", 5, 1], ["crates", "", 3, 2]],
	"stockroom": [["crates", "", 3, 2], ["desk", "ledger", 4, 2], ["barrels", "", 3, 2], ["shelves", "", 5, 1]],
	"workroom": [["~bench", "study", 6, 2], ["forge", "", 4, 3], ["rack", "spoil", 4, 1], ["toolwall", "tools", 4, 1], ["crates", "", 3, 2]],
	"office": [["desk", "@office", 4, 2], ["strongbox", "strongbox", 2, 2], ["books", "", 4, 1], ["clock", "", 1, 1]],
	"barn": [["hay", "hay", 6, 4], ["stalls", "", 6, 3], ["cart", "", 4, 6], ["chest", "chest", 3, 2], ["sacks", "sacks", 3, 2]],
	"bays": [["~bales", "@bays", 4, 4], ["crates", "", 3, 2], ["barrels", "", 3, 2], ["crates", "", 3, 2], ["sacks", "sacks", 3, 2]],
	"dormitory": [["bunk", "", 3, 5], ["bunk", "", 3, 5], ["bunk", "", 3, 5], ["coats", "coat", 3, 1], ["chest", "chest", 3, 2]],
	"armoury": [["rack", "", 4, 1], ["rack", "", 4, 1], ["bows", "strings", 4, 1], ["barrels", "", 3, 2]],
	"guardroom": [["hearth", "", 5, 2], ["~table", "", 4, 3], ["desk", "@guardroom", 4, 2], ["coats", "coat", 3, 1]],
	"nave": [["altar", "candle", 5, 2], ["~pews", "", 7, 6], ["poorbox", "box", 1, 1], ["lectern", "names", 2, 2]],
	"vestry": [["wardrobe", "", 3, 1], ["chest", "chest", 3, 2], ["desk", "letters", 4, 2]],
	"almonry": [["~kitchen", "leave", 4, 2], ["barrels", "", 3, 2], ["sacks", "", 3, 2]],
	"counting": [["~counter", "", 7, 2], ["desk", "", 4, 2], ["desk", "", 4, 2], ["clock", "", 1, 1]],
	"strongroom": [["vault", "vault", 4, 2], ["shelves", "", 5, 1]],
	"court": [["hearth", "", 5, 2], ["~longtable", "", 8, 3], ["banner", "", 2, 1], ["clock", "", 1, 1]],
	"treasury": [["strongbox", "strongbox", 2, 2], ["books", "", 4, 1], ["shelves", "", 5, 1]],
	"floor": [["~mat", "", 6, 6], ["rack", "", 4, 1], ["dummy", "", 2, 2]],
	"maproom": [["~longtable", "map", 8, 3], ["hearth", "", 5, 2], ["books", "", 4, 1], ["banner", "", 2, 1]],
	"ruin": [["broken", "", 4, 2], ["crates", "", 3, 2], ["pallet", "", 2, 4]],
	"cellar": [["barrels", "", 3, 2], ["crates", "", 3, 2], ["wine", "", 5, 1]],
	"den": [["~table", "", 4, 3], ["pallet", "", 2, 4], ["pallet", "", 2, 4], ["cache", "cache", 3, 2], ["barrels", "", 3, 2]]}
const OFFICES := {"guildhall": "ledger", "warehouse": "bills", "exchange": "figure", "hall": "@hall", "keep": "seal"}

var h := {}
var walk := PackedByteArray()        # 1 where you can go
var wall := PackedByteArray()        # 1 where nothing can be seen through
var rooms: Array = []
var things: Array = []
var stairs: Array = []               # [{floor, to, pos, land, up}]
var doorways: Array = []             # [{pos, across (true when it is walked through along z), floor}]
var windows: Array = []              # [{pos, yaw, floor, room}]
var floors: Array = []               # {rect, level}
var entry := Vector2i.ZERO
var _r := RandomNumberGenerator.new()
var _keep := {}                      # cells nothing may be put on

func _init(house: Dictionary) -> void:
	h = house
	_r.seed = hash([h.seed, "rooms"])
	walk.resize(N * N)
	wall.resize(N * N)
	wall.fill(1)
	var plan: Array = Houses.KINDS[h.kind].floors
	var levels: Array = plan.slice(0, clampi(h.floors, 1, plan.size())) if h.kind != "keep" else plan
	var wild: bool = h.trouble != ""
	for k in levels.size():
		var roles: Array = levels[k].duplicate()
		if wild: roles = roles.map(func(x): return "ruin" if x != "hovel" else "ruin")
		if wild and k == levels.size() - 1 and not h.cellar: roles[roles.size() - 1] = "den"
		if k == 0 and levels.size() == 1 and h.kind in ["home", "shop", "workshop"] and not wild: roles = [roles[0], "bedroom" if h.kind == "home" else roles[1], "study"] if h.kind != "workshop" else roles + ["bedroom"]
		_floor(k, roles)
	if h.cellar: _floor(CELLAR, ["cellar", "den"] if wild else ["cellar"])
	_front()
	for k in levels.size() - 1: _stairs(k, k + 1)
	if h.cellar: _stairs(0, CELLAR)
	for i in rooms.size(): _furnish(i)

static func cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / T) + N / 2, floori(p.z / T) + N / 2)
static func at(x: float, z: float) -> Vector3: return Vector3((x - N / 2 + 0.5) * T, 0, (z - N / 2 + 0.5) * T)
static func mid(q: Rect2i) -> Vector3: return at(q.position.x + (q.size.x - 1) * 0.5, q.position.y + (q.size.y - 1) * 0.5)
func open(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N and walk[c.y * N + c.x] == 1
func solid(c: Vector2i) -> bool: return c.x < 0 or c.y < 0 or c.x >= N or c.y >= N or wall[c.y * N + c.x] == 1
func room_of(c: Vector2i) -> int:
	for i in rooms.size(): if rooms[i].rect.has_point(c): return i
	return -1

func _clear(q: Rect2i) -> void:
	for z in range(q.position.y, q.end.y): for x in range(q.position.x, q.end.x):
		walk[z * N + x] = 1
		wall[z * N + x] = 0
func _hold(c: Vector2i) -> void: _keep[c] = true

# ---------------------------------------------------------------- rooms
func _floor(level: int, roles: Array) -> void:
	var need := maxf(roles.size() * 26.0, 40.0) # square metres
	var w: float = h.w * 1.3
	var d: float = h.d * 1.3
	var grow := sqrt(maxf(need / (w * d), 1.0))
	var size := Vector2i(clampi(roundi(w * grow / T), 13, 42), clampi(roundi(d * grow / T), 13, 42))
	if level == CELLAR: size = Vector2i(clampi(size.x, 16, 30), clampi(size.y, 16, 30))
	var q := Rect2i(ISLES[level], size)
	floors.append({"rect": q, "level": level})
	_split(q, roles, level)

## The room that looks onto the street comes first, and always keeps the front (the far end of z).
func _split(q: Rect2i, roles: Array, level: int) -> Rect2i:
	if roles.size() <= 1:
		_clear(q)
		rooms.append({"role": roles[0], "rect": q, "floor": level})
		return q
	var half := ceili(roles.size() / 2.0) if roles.size() > 2 else 1
	var first := roles.slice(0, half)
	var rest := roles.slice(half)
	var deep: bool = q.size.y >= q.size.x * 0.9
	var long: int = q.size.y if deep else q.size.x
	var cut := clampi(roundi(long * (float(first.size()) / roles.size() + _r.randf_range(-0.05, 0.07))), 6 * first.size(), long - 1 - 6 * rest.size())
	var a: Rect2i
	var b: Rect2i
	if deep:
		a = Rect2i(q.position + Vector2i(0, long - cut), Vector2i(q.size.x, cut))
		b = Rect2i(q.position, Vector2i(q.size.x, long - cut - 1))
	else:
		a = Rect2i(q.position, Vector2i(cut, q.size.y))
		b = Rect2i(q.position + Vector2i(cut + 1, 0), Vector2i(long - cut - 1, q.size.y))
	_split(a, first, level)
	_split(b, rest, level)
	# A doorway where both sides are floor for its whole width.
	var spots := []
	var line: int = a.position.y - 1 if deep else a.end.x
	for s in range((q.position.x if deep else q.position.y) + 1, (q.end.x if deep else q.end.y) - DOOR):
		var good := true
		for k in range(-1, DOOR + 1): for side in [-1, 1]:
			if not open(Vector2i(s + k, line + side) if deep else Vector2i(line + side, s + k)): good = false
		if good: spots.append(s)
	var s: int = spots[_r.randi() % spots.size()]
	var gap := Rect2i(Vector2i(s, line), Vector2i(DOOR, 1)) if deep else Rect2i(Vector2i(line, s), Vector2i(1, DOOR))
	_clear(gap)
	for k in DOOR: for out in range(-3, 4): _hold(Vector2i(s + k, line + out) if deep else Vector2i(line + out, s + k))
	doorways.append({"pos": mid(gap), "across": deep, "floor": level, "cells": gap})
	return a

func _of(level: int) -> Array: return rooms.filter(func(q): return q.floor == level)
func _front() -> void:
	var q: Rect2i = _of(0)[0].rect
	entry = Vector2i(q.position.x + q.size.x / 2, q.end.y - 2)
	for z in 5: for x in range(-2, 3): _hold(entry + Vector2i(x, 1 - z))

## A flight of stairs stands against a wall: two cells wide and five long, with its foot kept clear. `dir` points from its top to its foot.
func _stairs(low: int, high: int) -> void:
	var ends := []
	for level in [low, high]:
		var list := _of(level)
		list.sort_custom(func(x, y): return x.rect.get_area() > y.rect.get_area())
		var got := {}
		for q in list:
			var tries := []
			for dir in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
				var size := Vector2i(2, 5) if dir.x == 0 else Vector2i(5, 2)
				for c in _cells(Rect2i(q.rect.position, q.rect.size - size + Vector2i.ONE)):
					var foot := Rect2i(c, size)
					if dir.x == 0 and foot.position.x != q.rect.position.x and foot.end.x != q.rect.end.x: continue # its side is to a wall
					if dir.y == 0 and foot.position.y != q.rect.position.y and foot.end.y != q.rect.end.y: continue
					tries.append([foot, dir])
			for k in range(tries.size() - 1, 0, -1): # shuffled with our own dice
				var j := _r.randi() % (k + 1)
				var was = tries[k]
				tries[k] = tries[j]
				tries[j] = was
			for x in tries:
				var foot: Rect2i = x[0]
				var out := Rect2i(foot.position + x[1] * (Vector2i(5, 5) if x[1].x + x[1].y > 0 else Vector2i(2, 2)), Vector2i(2, 2)) # where you step off
				var free := true
				for c in _cells(foot) + _cells(out): if not open(c) or _keep.has(c): free = false
				if level == 0 and foot.grow(2).has_point(Vector2i(q.rect.position.x + q.rect.size.x / 2, q.rect.end.y - 2)): free = false
				if free and _whole(foot, level):
					got = {"foot": foot, "dir": x[1], "land": out.position + Vector2i(int(x[1].x < 0), int(x[1].y < 0))}
					break
			if not got.is_empty(): break
		if got.is_empty(): return push_error("no room for stairs in a %s" % h.kind)
		ends.append(got)
		for c in _cells(got.foot): walk[c.y * N + c.x] = 0
		for c in _cells(Rect2i(got.land - Vector2i.ONE, Vector2i(3, 3))): _hold(c)
	var down := high == CELLAR
	stairs.append({"floor": low, "to": high, "foot": ends[0].foot, "dir": ends[0].dir, "land": ends[0].land, "there": ends[1].land, "up": not down})
	stairs.append({"floor": high, "to": low, "foot": ends[1].foot, "dir": ends[1].dir, "land": ends[1].land, "there": ends[0].land, "up": down})

static func _cells(q: Rect2i) -> Array:
	var out := []
	for z in range(q.position.y, q.end.y): for x in range(q.position.x, q.end.x): out.append(Vector2i(x, z))
	return out

## A body is wider than one cell. It fits where four cells are open: c and the three to the right of and below it.
func fits(c: Vector2i) -> bool: return open(c) and open(c + Vector2i(1, 0)) and open(c + Vector2i(0, 1)) and open(c + Vector2i(1, 1))
static func between(c: Vector2i) -> Vector3: return at(c.x + 0.5, c.y + 0.5) # the middle of those four

## Would somebody still get everywhere, with something standing there? Everything kept clear has to stay within reach.
func _whole(foot: Rect2i, level: int) -> bool:
	var area: Rect2i
	for q in floors: if q.level == level: area = q.rect
	var w := area.size.x
	var n := area.size.y
	var free := PackedByteArray()
	free.resize(w * n)
	for z in n: for x in w: free[z * w + x] = walk[(area.position.y + z) * N + area.position.x + x]
	var f := foot.intersection(area)
	for z in range(f.position.y - area.position.y, f.end.y - area.position.y): for x in range(f.position.x - area.position.x, f.end.x - area.position.x): free[z * w + x] = 0
	var body := PackedByteArray() # 1: somebody fits here
	body.resize(w * n)
	var count := 0
	var start := -1
	for z in n - 1: for x in w - 1:
		var i := z * w + x
		if free[i] and free[i + 1] and free[i + w] and free[i + w + 1]:
			body[i] = 1
			count += 1
			start = i
	if count == 0: return false
	var todo := PackedInt32Array([start])
	body[start] = 2
	var got := 0
	while not todo.is_empty():
		var i := todo[todo.size() - 1]
		todo.resize(todo.size() - 1)
		got += 1
		for d in [1, -1, w, -w]: if i + d >= 0 and i + d < w * n and body[i + d] == 1: # the last row and column are never 1, so nothing wraps round
			body[i + d] = 2
			todo.append(i + d)
	if got != count: return false
	for c: Vector2i in _keep:
		if not area.has_point(c) or not open(c) or foot.has_point(c): continue
		var ok := false
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var e: Vector2i = c - d - area.position
			if e.x >= 0 and e.y >= 0 and body[e.y * w + e.x] == 2: ok = true
		if not ok: return false
	return true

# ---------------------------------------------------------------- what stands in them
func _furnish(i: int) -> void:
	var q: Dictionary = rooms[i]
	var list: Array = FURNISH[q.role].duplicate(true)
	list.sort_custom(func(x, y): return int(x[1] != "") > int(y[1] != "")) # whatever can be used finds its place first
	for x in list:
		var act: String = x[1]
		if act == "@office": act = OFFICES.get(h.kind, "letters")
		if act == "@hall": act = "roll"
		if act == "@guardroom": act = "roster" if h.kind != "keep" else "bar"
		if act == "@bays": act = "damp" if things.all(func(y): return y.act != "damp") else "stock"
		_put(i, x[0].trim_prefix("~"), act, x[2], x[3], x[0].begins_with("~"))
	if h.kind == "hall" and q.role == "treasury": _put(i, "desk", "seal", 4, 2, false)
	if h.kind == "school" and q.role == "study":
		for y in things: if y.room == i and y.act == "letters": y.act = "master"

func _put(i: int, what: String, act: String, w: int, d: int, free: bool) -> bool:
	var q: Rect2i = rooms[i].rect
	for try_ in 70:
		var side := _r.randi() % 4 # which wall its back is to: north, east, south, west
		var turned := side % 2 == 1
		var size := Vector2i(d, w) if turned else Vector2i(w, d)
		if size.x > q.size.x or size.y > q.size.y: continue
		var p := q.position + Vector2i(_r.randi_range(0, q.size.x - size.x), _r.randi_range(0, q.size.y - size.y))
		if free:
			if try_ < 45: p = q.position + (q.size - size) / 2 + Vector2i(_r.randi_range(-2, 2), _r.randi_range(-2, 2))
			if p.x < q.position.x + 1 or p.y < q.position.y + 1 or p.x + size.x > q.end.x - 1 or p.y + size.y > q.end.y - 1: continue
		else:
			match side:
				0: p.y = q.position.y
				1: p.x = q.end.x - size.x
				2: p.y = q.end.y - size.y
				3: p.x = q.position.x
		var foot := Rect2i(p, size)
		var good := true
		for c in _cells(foot): if not open(c) or _keep.has(c): good = false
		if not good: continue
		var out: Vector2i = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)][side]
		var stand := p + Vector2i(size.x / 2, size.y / 2) + out * ((size.x if turned else size.y) / 2 + 1)
		if not open(stand) or foot.has_point(stand): continue
		if not _whole(foot, rooms[i].floor): continue
		for c in _cells(foot): walk[c.y * N + c.x] = 0
		if act != "":
			_keep[stand] = true
			if not _whole(Rect2i(-9, -9, 1, 1), rooms[i].floor): # it stands where nobody can get at it
				_keep.erase(stand)
				for c in _cells(foot): walk[c.y * N + c.x] = 1
				continue
		things.append({"what": what, "act": act, "room": i, "pos": mid(foot), "yaw": atan2(float(out.x), float(out.y)), "hx": w * T * 0.5, "hz": d * T * 0.5, "stand": at(stand.x, stand.y), "foot": foot})
		return true
	return false

## Somewhere to stand in a room, away from the furniture.
func somewhere(i: int, r: RandomNumberGenerator) -> Vector3:
	var q: Rect2i = rooms[i].rect
	for try_ in 60:
		var c := q.position + Vector2i(r.randi_range(1, q.size.x - 2), r.randi_range(1, q.size.y - 2))
		var good := true
		for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]: if not open(c + d): good = false
		if good: return at(c.x, c.y)
	return mid(q)
func room_named(role: String) -> int:
	for i in rooms.size(): if rooms[i].role == role: return i
	return 0
func acts() -> Array: return things.filter(func(x): return x.act != "").map(func(x): return x.act)

## Every cell that can be stood in, coming from the door, stairs and all.
func reached() -> Dictionary:
	var cells := {}
	var seen := {}
	var todo := []
	var step := func(c: Vector2i) -> void: # onto a cell, from wherever it can be entered
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]: if fits(c - d) and not seen.has(c - d):
			seen[c - d] = true
			todo.append(c - d)
	step.call(entry)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if cells.has(c + d): continue
			cells[c + d] = true
			for q in stairs: if q.land == c + d: step.call(q.there)
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]: if not seen.has(c + d) and fits(c + d):
			seen[c + d] = true
			todo.append(c + d)
	return cells
