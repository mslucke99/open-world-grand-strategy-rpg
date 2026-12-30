class_name Scratches extends RefCounted
## Three or four words on a wall, some hundreds of times, in the lowest part of the first old working you are likely to pass. Nobody explains it. Two years later you may think of it.
var f: Node3D
var on_: Node3D
var spot := {}
func _init(field: Node3D) -> void: f = field
static func site(w: World) -> int:
	var q := Tale.rec(w)
	if not q.has("wall_site"):
		var from: Vector2 = w.s.setts[People.stage(w).get("fair", 0)].pos
		var some: Array = w.s.pois.filter(func(p): return p.kind == "cave")
		if some.is_empty(): some = w.s.pois.filter(func(p): return p.kind in ["barrow", "ruin"])
		q["wall_site"] = some.reduce(func(a, b): return b if b.pos.distance_to(from) < a.pos.distance_to(from) else a).id if not some.is_empty() else -1
	return q.wall_site
func tick() -> void:
	if f.dungeon == null or f.dungeon == on_ or f.dungeon.indoors or not Tale.on(f.world): return
	on_ = f.dungeon
	spot = {}
	if f.dungeon.q.get("id", -1) == site(f.world): _write()
func _write() -> void:
	var d: Node3D = f.dungeon
	var words: String = Tale.words(f.world).wall
	var far: Vector2i = d.rooms_[-1].get_center()
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, words])
	var rc: Rect2i = d.rooms_[-1]
	var done := 0
	for z in range(rc.position.y, rc.end.y): for x in range(rc.position.x, rc.end.x):
		if not d.is_open(x, z): continue
		for way in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			if d.is_open(x + way.x, z + way.y) or done >= 3: continue
			var c: Vector3 = d._c(x, z) + Vector3(way.x, 0, way.y) * (d.T * 0.5 - 0.42)
			for i in 26:
				var l := Label3D.new()
				l.text = words
				l.font = Ornament.serif()
				l.font_size = r.randi_range(26, 46)
				l.pixel_size = 0.0042
				l.modulate = Color(0.82, 0.78, 0.68, r.randf_range(0.35, 0.95))
				l.outline_size = 0
				l.shaded = true
				l.position = c + Vector3(way.y, 0, -way.x) * r.randf_range(-1.5, 1.5) + Vector3.UP * r.randf_range(0.35, 2.3)
				l.rotation = Vector3(0, atan2(-way.x, -way.y), r.randf_range(-0.16, 0.16))
				d.add_child(l)
			if done == 0: spot = {"pos": c - Vector3(way.x, 0, way.y) * 0.8, "r": 3.0, "label": "Look at the wall", "do": look}
			done += 1
	if not spot.is_empty(): f.spots.append(spot)
	if far == Vector2i.ZERO: return
func look() -> void:
	Tale.mark(f.world, "wall")
	if Tale.did(f.world, "word"): return f.talk.aside("You know now what it says. You read it aloud, the way that she said it. It is a very different sentence.")
	f.talk.aside("%s. Somebody has scratched it with a nail, or a buckle, over and over, in the dark. It goes down behind the fallen stones." % Tale.words(f.world).wall)
