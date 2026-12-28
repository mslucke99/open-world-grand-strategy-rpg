class_name CavePassage extends RefCounted
## The second mouth is surveyed against the actual surface. The ridge stays on the map.
static func survey(world: World, site: Dictionary) -> Vector2:
	var land := world.land
	var from: Vector2 = site.pos
	var floor_height := land.ground(from.x, from.y)
	var best := Vector2.INF
	var best_score := 0.0
	var start := posmod(site.seed, 16) * TAU / 16.0
	for i in 16:
		var direction := Vector2.from_angle(start + TAU * i / 16.0)
		for distance in [128.0, 192.0, 256.0]:
			var end: Vector2 = from + direction * distance
			if absf(end.x) > land.hx * 0.88 or absf(end.y) > land.hz * 0.88: continue
			var height := land.ground(end.x, end.y)
			if height < 4.0 or absf(height - floor_height) > 31.0: continue
			var crest := -INF
			for fraction in [0.25, 0.42, 0.58, 0.75]:
				var over := from.lerp(end, fraction)
				crest = maxf(crest, land.ground(over.x, over.y))
			var score: float = crest - maxf(height, floor_height) - distance * 0.012
			if score < 5.0 or score <= best_score or not _walkable(world, end, height): continue
			best = end
			best_score = score
	return best

static func _walkable(world: World, p: Vector2, height: float) -> bool:
	if world.land.has_road(p.x, p.y, 1) or not world.land.river_at(p, 9.0).is_empty(): return false
	var nearest := world.nearest_sett(p)
	if not nearest.is_empty() and p.distance_to(nearest.pos) < World.radius(nearest) + 75.0: return false
	if world.s.pois.any(func(site):
		return site.pos.distance_squared_to(p) < 32.0 ** 2 or site.has("shaft") and site.shaft.distance_squared_to(p) < 24.0 ** 2): return false
	for side in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var next: Vector2 = p + side * 5.0
		var foot := world.land.ground(next.x, next.y)
		if foot < 2.0 or absf(foot - height) > 1.75: return false
	return true

static func furnish(dungeon: Node3D, center: Vector3) -> Vector3:
	var b := MB.new()
	var shaft := center + Vector3(2.5, 0, -1.1)
	var wood := b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER, false))
	for side in [-1, 1]:
		wood.box(shaft + Vector3(side * 0.42, 2.5, 0.15), Vector3(0.11, 5.0, 0.13), Color("#765643"))
	for i in 10:
		wood.box(shaft + Vector3(0, 0.22 + i * 0.47, 0.15), Vector3(0.92, 0.11, 0.12), Color("#947255"))
	var rim := b.surface(RegionalArt.material(RegionalArt.Surface.STONE, false))
	rim.cyl(shaft, 0.85, 1.06, 0.17, Color("#968975"), 10)
	dungeon.add_child(b.node())
	dungeon.lamp(shaft + Vector3.UP * 4.1, Color("#a4d0c0"), 8.0, 2.6, false)
	var landing := shaft + Vector3(0, 0, 1.5)
	var known: bool = dungeon.q.has("shaft")
	dungeon.f.spots.append({"pos": landing, "r": 2.6, "label": "Climb to the far ledge" if known else "Climb the chimney and scout the surface",
		"do": _climb.bind(dungeon)})
	return landing

static func _climb(dungeon: Node3D) -> void:
	var site: Dictionary = dungeon.q
	var exit: Vector2 = site.get("shaft", Vector2.INF)
	if exit == Vector2.INF:
		if not site.get("shaft_checked", false): exit = survey(G.world, site)
		site["shaft_checked"] = true
		if exit == Vector2.INF:
			G.say("The chimney pinches shut before the surface. The entrance is still open.", Color.KHAKI)
			return
		site["shaft"] = exit
		site.found = true
		G.ui.map_dirty = true
		G.hero.practice("trailcraft", 14)
		G.world.log_event("way", "A second mouth of %s opens under the far side of the ridge." % site.name, {"poi": site.id})
		G.say("Far ledge charted at %s." % site.name, Color.KHAKI)
	dungeon.f.leave_dungeon(exit)

static func mouth(field: Node3D, site: Dictionary) -> Node3D:
	var b := MB.new()
	var p: Vector3 = field.at(site.shaft)
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.ROCK))
	stone.cyl(Vector3.ZERO, 1.30, 1.6, 0.33, Color("#908878"), 10)
	b.cyl(Vector3.UP * 0.33, 0.94, 0.94, 0.025, Color("#222525"), 10)
	for side in [-1, 1]:
		b.box(Vector3(0.58 * side, 0.44, 0.36), Vector3(0.11, 0.88, 0.13), Models.WOOD)
	b.box(Vector3(0, 0.74, 0.36), Vector3(1.27, 0.11, 0.13), Models.WOOD)
	for i in 4:
		stone.cyl(Vector3(1.85, 0.20 * i, -0.78), 0.29 - i * 0.043, 0.40 - i * 0.065,
			0.22, Color("#a4a497").darkened(i * 0.055), 7)
	var mesh := b.node()
	mesh.position = p
	return mesh
