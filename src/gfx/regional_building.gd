extends RefCounted
## Shared construction details for settlements and roadside buildings.

static func roof(builder: MB, p: Vector3, size: Vector3, yaw: float, style: RegionalArt.Style,
		tint: Color, wall := Color.TRANSPARENT) -> void:
	if style == RegionalArt.Style.KETHRAN:
		flat_roof(builder, p, size, yaw, tint, wall)
		return
	var upland := style == RegionalArt.Style.HIGHLAND
	var basis := Basis(Vector3.UP, yaw)
	var eaves := 0.52 if upland else 1.18
	var shape := Vector3(size.x + eaves, size.x * (0.62 if upland else 0.34), size.z + eaves)
	var gable := builder.surface(RegionalArt.material(RegionalArt.WALL_SURFACES[style])) if wall.a > 0.0 else null
	builder.surface(RegionalArt.material(RegionalArt.ROOF_SURFACES[style]), 2.4).roof(p, shape, tint, yaw, gable, wall)
	var timber := builder.surface(RegionalArt.material(RegionalArt.Surface.TIMBER), 1.9)
	for side in [-1, 1]:
		var edge := p + basis * Vector3(side * (shape.x * 0.5 - 0.06), -0.025, 0)
		timber.box(edge, Vector3(0.18, 0.16, shape.z), tint.darkened(0.32), Vector3(0, yaw, 0))
		if not upland and wall.a > 0.0:
			var gable_end := p + basis * Vector3(0, 0, side * (shape.z * 0.5 + 0.018))
			var beam: Color = RegionalArt.TRIM[style]
			timber.box(gable_end + Vector3.UP * 0.14, Vector3(shape.x * 0.89, 0.19, 0.12), beam, Vector3(0, yaw, 0))
			timber.box(gable_end + Vector3.UP * (shape.y * 0.46), Vector3(0.17, shape.y * 0.86, 0.13), beam, Vector3(0, yaw, 0))
			for x in [-1, 1]:
				timber.box(gable_end + basis * Vector3(x * shape.x * 0.21, shape.y * 0.24, 0),
					Vector3(0.13, shape.y * 0.43, 0.13), beam, Vector3(0, yaw, x * 0.32))
	var ridge := p + Vector3.UP * shape.y
	builder.surface(RegionalArt.material(RegionalArt.ROOF_SURFACES[style]), 2.4).box(
		ridge, Vector3(0.24, 0.16, shape.z + 0.02), tint.lightened(0.13), Vector3(0, yaw, 0))

## Across the sea the roof is another room: a parapet, a stair head, a shade of reeds or cloth, pots of green.
static func flat_roof(b: MB, p: Vector3, size: Vector3, yaw: float, tint: Color, wall: Color) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	var dyes := [Color(0.76, 0.34, 0.22), Color(0.24, 0.47, 0.56), Color(0.86, 0.66, 0.28), Color(0.52, 0.30, 0.46)]
	var luck := posmod(int(p.x * 3.0) + int(p.z * 7.0), 8)
	if wall.a <= 0.0: # only a shade over a well or a stall
		b.box(p + Vector3.UP * 0.1, Vector3(size.x + 0.5, 0.08, size.z + 0.5), dyes[luck % 4], turn)
		for s in [-1, 1]: Dressing.hanging(b, p + bs * Vector3(-size.x * 0.5 - 0.2, 0.1, s * (size.z * 0.5 + 0.25)), p + bs * Vector3(size.x * 0.5 + 0.2, 0.1, s * (size.z * 0.5 + 0.25)), 0.38, dyes[luck % 4].lightened(0.1))
		return
	var plaster := b.surface(RegionalArt.material(RegionalArt.Surface.PLASTER))
	plaster.box(p + Vector3.UP * 0.02, Vector3(size.x, 0.22, size.z), tint, turn)
	for s in [-1, 1]:
		plaster.box(p + bs * Vector3(s * (size.x * 0.5 - 0.02), 0.42, 0), Vector3(0.28, 0.86, size.z + 0.24), wall, turn)
		plaster.box(p + bs * Vector3(0, 0.42, s * (size.z * 0.5 - 0.02)), Vector3(size.x + 0.24, 0.86, 0.28), wall, turn)
		for z in [-1, 1]: plaster.box(p + bs * Vector3(s * (size.x * 0.5 - 0.02), 1.0, z * (size.z * 0.5 - 0.02)), Vector3(0.42, 0.46, 0.42), wall.lightened(0.04), turn)
		for i in 3: b.cyl(p + bs * Vector3(s * (size.x * 0.5), -0.32, (i - 1) * size.z * 0.3), 0.075, 0.075, 0.5, Color(0.36, 0.25, 0.17), 5, Vector3(0, yaw, -s * PI / 2)) # beam ends
	b.box(p + bs * Vector3(0, 0.05, size.z * 0.5 + 0.14), Vector3(size.x + 0.2, 0.20, 0.05), dyes[luck % 4], turn) # a painted band
	if luck < 3: # the stair head
		var q := p + bs * Vector3(size.x * 0.22, 0, -size.z * 0.22)
		plaster.box(q + Vector3.UP * 1.1, Vector3(size.x * 0.42, 2.2, size.z * 0.42), wall.darkened(0.03), turn)
		if luck == 0: plaster.ball(q + Vector3.UP * 2.1, minf(size.x, size.z) * 0.235, Color(0.32, 0.55, 0.60), 0.95, 12)
	elif luck < 6: # shade to sit in
		var w := size.x * 0.62
		for x in [-1, 1]: for z in [-1, 1]: b.cyl(p + bs * Vector3(x * w * 0.46, 0.1, z * size.z * 0.28), 0.045, 0.04, 2.1, Color(0.36, 0.25, 0.17), 5)
		for i in 5: b.box(p + bs * Vector3((i - 2) * w * 0.2, 2.18, 0), Vector3(w * 0.2 + 0.01, 0.05, size.z * 0.68), dyes[luck % 4] if i % 2 else Color(0.90, 0.84, 0.70), turn)
	var g := b.surface(Flora.material())
	for i in 3 + luck % 3: # a garden in pots
		var q := p + bs * Vector3(-size.x * 0.36 + i * size.x * 0.17, 0.12, size.z * 0.35)
		b.cyl(q, 0.13, 0.19, 0.34, Color(0.68, 0.38, 0.24), 7)
		g.ball(q + Vector3.UP * 0.52, 0.26, Flora.of(Color(0.36, 0.46, 0.24), Flora.NEEDLE), 1.0, 6)

static func frontage(builder: MB, p: Vector3, size: Vector3, yaw: float, style: RegionalArt.Style,
		wall: Color, door_half := 0.54, solid_front := true) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	var timber := builder.surface(RegionalArt.material(RegionalArt.Surface.TIMBER), 1.9)
	var stone := builder.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	var trim: Color = RegionalArt.TRIM[style]
	var front := size.z * 0.5
	var highland := style != RegionalArt.Style.LOWLAND
	var plinth := 0.43 if highland else 0.62
	var half := size.x * 0.5
	# Two stone skirts keep the real opening at the front of walk-in buildings.
	for side in [-1, 1]:
		var span := (half - door_half)
		stone.box(p + basis * Vector3(side * (door_half + span * 0.5), plinth * 0.5 - 0.06, front + 0.015),
			Vector3(span, plinth + 0.18, 0.21), wall.darkened(0.2), turn)
		var jamb := Vector3(side * (door_half + 0.12), 1.12, front + 0.095)
		(stone if highland else timber).box(p + basis * jamb, Vector3(0.22, 2.24, 0.28), trim, turn)
		if not highland:
			timber.box(p + basis * Vector3(side * (half - 0.16), size.y * 0.52, front + 0.045),
				Vector3(0.23, size.y * 0.96, 0.23), trim, turn)
	(stone if highland else timber).box(p + basis * Vector3(0, 2.27, front + 0.11),
		Vector3(door_half * 2.0 + 0.49, 0.23, 0.32), trim, turn)
	stone.box(p + basis * Vector3(0, 0.025, front + 0.23), Vector3(door_half * 2.0 + 0.42, 0.10, 0.72), wall.darkened(0.26), turn)
	if solid_front:
		timber.box(p + basis * Vector3(0, 1.06, front + 0.07), Vector3(door_half * 2.0, 2.1, 0.13),
			Color("#624431"), turn)
		builder.box(p + basis * Vector3(door_half * 0.58, 1.03, front + 0.15), Vector3(0.08, 0.08, 0.06),
			Color("#ab8650"), turn)

static func lantern(builder: MB, p: Vector3, yaw: float) -> void:
	var turn := Vector3(0, yaw, 0)
	var iron := Color("#352f2c")
	builder.surface(Dressing.pane()).box(p, Vector3(0.20, 0.28, 0.20), Color("#e9a85c"), turn)
	if not Parts.add(builder, "yard", Transform3D(Basis(Vector3.UP, yaw), p), {"iron": iron}, "lantern"):
		for y in [-0.16, 0.16]:
			builder.box(p + Vector3.UP * y, Vector3(0.26, 0.07, 0.26), iron, turn)
		var basis := Basis(Vector3.UP, yaw)
		for x in [-0.095, 0.095]:
			for z in [-0.095, 0.095]:
				builder.box(p + basis * Vector3(x, 0, z), Vector3(0.03, 0.3, 0.03), iron, turn)

