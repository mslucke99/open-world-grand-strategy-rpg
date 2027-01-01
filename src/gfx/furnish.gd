class_name Furnish extends RefCounted
## The furniture of a house, piece by piece. p is the middle of its foot on the floor, yaw the way it faces, w and d how much room it has.
## Anything that gives light says where: {"fire": point} or {"lamp": point}.
const OAK := Color(0.50, 0.35, 0.21)
const DARK := Color(0.31, 0.21, 0.14)
const PALE := Color(0.70, 0.57, 0.38)
const LINEN := Color(0.85, 0.80, 0.70)
const BRASS := Color(0.76, 0.58, 0.28)
const IRON := Color(0.24, 0.24, 0.26)
const TALL := ["hearth", "dresser", "books", "wardrobe", "clock", "shelves", "toolwall", "rack", "bows", "wine", "banner", "vault", "stove", "forge", "coats", "larder"] # no window behind these

static func draw(what: String, b: MB, p: Vector3, yaw: float, w: float, d: float, r: RandomNumberGenerator, mood: Dictionary) -> Dictionary:
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	var dye: Color = Wares.DYES[r.randi() % 5]
	var wood := OAK.lerp(DARK if r.randf() < 0.5 else PALE, r.randf() * 0.5)
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE, false), 1.6)
	var plank := b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER, false), 1.4)
	var at := func(x: float, y: float, z: float) -> Vector3: return p + bs * Vector3(x, y, z)
	var box := func(x: float, y: float, z: float, size: Vector3, col: Color) -> void: b.box(p + bs * Vector3(x, y, z), size, col, turn)
	var slab := func(x: float, y: float, z: float, size: Vector3, col: Color) -> void: plank.box(p + bs * Vector3(x, y, z), size, col, turn)
	var legs := func(hx: float, hz: float, high: float, thick: float) -> void: for sx in [-1, 1]: for sz in [-1, 1]: b.box(p + bs * Vector3(sx * hx, high * 0.5, sz * hz), Vector3(thick, high, thick), wood.darkened(0.2), turn)
	var part := func(name: String, x: float, y: float, z: float, col := {}, spin := 0.0) -> bool:
		return Parts.piece(b, name, p + bs * Vector3(x, y, z), yaw + spin, col if not col.is_empty() else {"wood": wood})
	match what:
		"hearth":
			var fire := Wares.hearth(b, at.call(0, 0, -d * 0.5 + 0.45), yaw)
			Dressing.woodpile(b, at.call(w * 0.5 - 0.1, 0, -0.1), yaw, 0.6)
			return {"fire": fire}
		"stove":
			stone.box(at.call(0, 0.45, 0), Vector3(w, 0.9, d * 0.9), Color(0.62, 0.58, 0.52), turn)
			stone.box(at.call(0, 2.0, -d * 0.3), Vector3(w * 0.7, 2.2, 0.5), Color(0.58, 0.54, 0.49), turn)
			box.call(-w * 0.2, 0.42, d * 0.455, Vector3(0.62, 0.46, 0.03), Color(0.06, 0.05, 0.05))
			b.surface(Deeps.glowing(Color(1.0, 0.36, 0.08), 1.2)).box(at.call(-w * 0.2, 0.27, d * 0.46), Vector3(0.48, 0.09, 0.03), Color.WHITE, turn)
			b.cyl(at.call(w * 0.22, 0.9, 0), 0.20, 0.26, 0.28, IRON, 10).cyl(at.call(w * 0.22, 1.16, 0), 0.24, 0.24, 0.02, Color(0.55, 0.36, 0.18), 10)
			Wares.pot(b, at.call(-w * 0.28, 0.9, -0.05), dye, 1.1)
			for i in 4: b.cyl(at.call(-w * 0.3 + i * 0.22, 1.75, -d * 0.02), 0.05 + i * 0.02, 0.09 + i * 0.02, 0.03, BRASS.darkened(0.1 * (i % 2)), 9, Vector3(PI / 2, yaw, 0))
			return {"fire": at.call(-w * 0.2, 0.35, d * 0.4), "small": true}
		"~table", "table":
			Wares.table(b, p, r)
			return {"lamp": p + Vector3.UP * 1.12}
		"kitchen":
			legs.call(w * 0.42, d * 0.36, 0.78, 0.09)
			slab.call(0, 0.82, 0, Vector3(w, 0.08, d), PALE)
			b.ball(at.call(-w * 0.28, 0.95, 0.1), 0.15, Color(0.72, 0.48, 0.25), 0.62, 8)
			box.call(-w * 0.05, 0.875, 0.05, Vector3(0.42, 0.03, 0.28), wood.darkened(0.25))
			for i in 4: b.ball(at.call(-0.1 + i * 0.09, 0.93, 0.03 + 0.06 * (i % 2)), 0.05, [Color(0.78, 0.42, 0.22), Color(0.86, 0.82, 0.70), Color(0.40, 0.52, 0.26)][i % 3], 1.0, 6)
			box.call(w * 0.18, 0.89, -0.1, Vector3(0.30, 0.012, 0.045), Color(0.78, 0.79, 0.80))
			Wares.pot(b, at.call(w * 0.34, 0.86, -0.08), dye)
			Wares.candle(b, at.call(w * 0.08, 0.86, -d * 0.32))
			for sx in [-1, 1]:
				if not Parts.put(b, "stool", at.call(sx * w * 0.24, 0, d * 0.5 + 0.22), yaw + sx, 0.92, {"wood": wood, "oak": wood}):
					b.cyl(at.call(sx * w * 0.24, 0.42, d * 0.5 + 0.22), 0.18, 0.18, 0.06, wood, 10).cyl(at.call(sx * w * 0.24, 0, d * 0.5 + 0.22), 0.13, 0.10, 0.42, wood.darkened(0.2), 5)
			return {"lamp": at.call(w * 0.08, 1.08, -d * 0.32)}
		"longtable":
			if not part.call("longtable", 0, 0, 0):
				for sx in [-1, 1]:
					box.call(sx * w * 0.38, 0.4, 0, Vector3(0.14, 0.8, d * 0.6), wood.darkened(0.25))
					box.call(sx * w * 0.38, 0.05, 0, Vector3(0.24, 0.1, d * 0.8), wood.darkened(0.3))
				slab.call(0, 0.83, 0, Vector3(w, 0.10, d * 0.84), wood)
			if mood.get("map", false): # a country on a table, held down with whatever was to hand
				box.call(0, 0.885, 0, Vector3(w * 0.72, 0.012, d * 0.66), Color(0.80, 0.70, 0.50))
				for i in 9: box.call(r.randf_range(-0.33, 0.33) * w, 0.895, r.randf_range(-0.28, 0.28) * d, Vector3(r.randf_range(0.15, 0.5), 0.006, 0.02), [Color(0.35, 0.50, 0.62), Color(0.45, 0.36, 0.24)][i % 2])
				for i in 8:
					var q: Vector3 = at.call(r.randf_range(-0.32, 0.32) * w, 0.895, r.randf_range(-0.27, 0.27) * d)
					var c: Color = mood.get("cloth", dye) if i % 2 == 0 else Color(0.25, 0.30, 0.36)
					b.cyl(q, 0.05, 0.03, 0.10, c, 7)
					b.box(q + Vector3(0.03, 0.16, 0), Vector3(0.07, 0.05, 0.01), c.lightened(0.15), turn).cyl(q, 0.007, 0.007, 0.2, wood, 4)
				box.call(w * 0.4, 0.92, d * 0.24, Vector3(0.24, 0.06, 0.18), Wares.DYES[0].darkened(0.2))
			else:
				for i in 4:
					box.call(-w * 0.34 + i * w * 0.22, 0.89, (0.18 if i % 2 else -0.18) * d, Vector3(0.24, 0.012, 0.32), LINEN)
					Wares.mug(b, at.call(-w * 0.28 + i * w * 0.22, 0.88, (0.05 if i % 2 else -0.05) * d))
			for sx in [-1, 0, 1]: for sz in [-1, 1]: _chair(b, at.call(sx * w * 0.28, 0, sz * (d * 0.42 + 0.34)), yaw + (PI if sz < 0 else 0.0), wood)
			for sx in [-1, 1]: Wares.candle(b, at.call(sx * w * 0.18, 0.88, 0))
			return {"lamp": at.call(0, 1.15, 0)}
		"armchairs":
			Wares.rug(b, p + Vector3.UP * 0.03, yaw, w * 0.95, d * 0.95, dye.darkened(0.15), BRASS)
			for sx in [-1, 1]:
				var q: Vector3 = at.call(sx * w * 0.28, 0, 0.05)
				var a: float = yaw - sx * 0.5
				var k := Basis(Vector3.UP, a)
				if not Parts.add(b, "home", Transform3D(k, q), {"dye": dye, "wood": wood}, "armchair"):
					b.box(q + k * Vector3(0, 0.28, 0), Vector3(0.62, 0.32, 0.60), dye, Vector3(0, a, 0)).box(q + k * Vector3(0, 0.72, -0.27), Vector3(0.62, 0.72, 0.14), dye.darkened(0.08), Vector3(-0.12, a, 0))
					for s in [-1, 1]: b.box(q + k * Vector3(s * 0.33, 0.42, 0), Vector3(0.12, 0.42, 0.6), dye.darkened(0.12), Vector3(0, a, 0))
			if not Parts.add(b, "home", Transform3D(bs, at.call(0, 0, -0.25)), {"wood": wood}, "side_table"):
				b.cyl(at.call(0, 0, -0.25), 0.16, 0.05, 0.05, wood, 8).cyl(at.call(0, 0.05, -0.25), 0.03, 0.03, 0.55, wood, 6).cyl(at.call(0, 0.6, -0.25), 0.24, 0.24, 0.04, wood, 12)
			Wares.candle(b, at.call(0, 0.64, -0.25))
			return {"lamp": at.call(0, 0.9, -0.25)}
		"dresser":
			if not part.call("dresser", 0, 0, 0):
				slab.call(0, 0.45, 0, Vector3(w, 0.9, d * 0.9), wood)
				for i in 3: box.call((i - 1) * w * 0.32, 0.45, d * 0.46, Vector3(w * 0.27, 0.66, 0.03), wood.lightened(0.07))
				for y in [1.25, 1.65]: box.call(0, y, -d * 0.2, Vector3(w, 0.05, d * 0.5), wood.darkened(0.1))
				for sx in [-1, 1]: box.call(sx * w * 0.49, 1.35, -d * 0.2, Vector3(0.05, 0.9, d * 0.5), wood.darkened(0.1))
			for y in [0.9, 1.275, 1.675]: for i in 5:
				var glaze: Color = [LINEN, Color(0.36, 0.48, 0.60), LINEN][(i + int(y * 3)) % 3]
				var stood := Transform3D(Basis.from_euler(Vector3(PI / 2 - 0.2, yaw, 0)), at.call((i - 2) * w * 0.18, y + 0.13, -d * 0.32))
				if not Parts.add(b, "room", stood, {"glaze": glaze, "dye": Color(0.36, 0.48, 0.60) if glaze == LINEN else LINEN}, "plate"):
					b.cyl(stood.origin, 0.12, 0.12, 0.02, glaze, 12, Vector3(PI / 2 - 0.2, yaw, 0))
		"bed", "bunk":
			if part.call(what, 0, 0, 0):
				if not mood.get("slept", false): part.call("blanket", 0, 0.0 if what == "bed" else -0.08, 0, {"dye": dye})
				return {}
			var low := 0.42 if what == "bed" else 0.34
			for sx in [-1, 1]: for sz in [-1, 1]: b.cyl(at.call(sx * w * 0.42, 0, sz * d * 0.44), 0.06, 0.05, (1.55 if sz < 0 else 0.85) if what == "bed" else 1.7, wood, 7)
			slab.call(0, low - 0.1, 0, Vector3(w * 0.86, 0.14, d * 0.9), wood)
			slab.call(0, 0.85 if what == "bed" else 0.5, -d * 0.45, Vector3(w * 0.86, 0.85 if what == "bed" else 0.35, 0.07), wood)
			b.box(at.call(0, low + 0.04, 0), Vector3(w * 0.82, 0.18, d * 0.86), LINEN, turn)
			b.box(at.call(0, low + 0.18, -d * 0.34), Vector3(w * 0.58, 0.13, 0.36), LINEN.lightened(0.08), turn)
			if not mood.get("slept", false): b.box(at.call(0, low + 0.12, d * 0.12), Vector3(w * 0.88, 0.14, d * 0.62), dye, turn).box(at.call(0, low + 0.20, -d * 0.16), Vector3(w * 0.88, 0.05, 0.22), LINEN, turn)
			if what == "bunk":
				slab.call(0, 1.22, 0, Vector3(w * 0.86, 0.10, d * 0.9), wood)
				b.box(at.call(0, 1.34, 0), Vector3(w * 0.8, 0.14, d * 0.84), Color(0.45, 0.42, 0.36), turn)
		"pallet":
			if part.call("pallet", 0, 0, 0, {"straw": Color(0.66, 0.56, 0.36)}):
				if not mood.get("slept", false): part.call("throw", 0, 0, 0, {"dye": dye.lerp(Color(0.4, 0.37, 0.32), 0.5)})
				return {}
			b.box(at.call(0, 0.09, 0), Vector3(w * 0.86, 0.16, d * 0.92), Color(0.66, 0.56, 0.36), turn)
			if not mood.get("slept", false): b.box(at.call(0, 0.19, d * 0.08), Vector3(w * 0.9, 0.06, d * 0.6), dye.lerp(Color(0.4, 0.37, 0.32), 0.5), turn)
			b.box(at.call(0, 0.21, -d * 0.36), Vector3(w * 0.5, 0.10, 0.26), LINEN.darkened(0.2), turn)
		"chest", "cache":
			if not part.call("chest", 0, 0, 0):
				slab.call(0, 0.26, 0, Vector3(w * 0.82, 0.48, d * 0.66), wood)
				for i in 5: b.box(at.call(0, 0.5 + sin(i * PI / 4) * 0.10, (i - 2) * d * 0.14), Vector3(w * 0.84, 0.05, d * 0.17), wood.lightened(0.05), turn + Vector3((i - 2) * 0.32, 0, 0))
				for x in [-0.32, 0.0, 0.32]: box.call(x * w * 0.95, 0.31, 0, Vector3(0.06, 0.60, d * 0.70), IRON)
				box.call(0, 0.42, d * 0.36, Vector3(0.14, 0.17, 0.04), BRASS)
			if what == "cache": for i in 3: Dressing.crate(b, at.call((i - 1) * 0.5, 0.0, -d * 0.62), yaw + i * 0.3, 0.42, Color.TRANSPARENT)
		"wardrobe":
			if part.call("wardrobe", 0, 0, 0): return {}
			slab.call(0, 1.05, 0, Vector3(w * 0.96, 2.1, d * 0.96), wood)
			box.call(0, 2.14, 0.02, Vector3(w * 1.04, 0.10, d * 1.1), wood.darkened(0.15))
			for sx in [-1, 1]:
				box.call(sx * w * 0.235, 1.1, d * 0.49, Vector3(w * 0.42, 1.7, 0.03), wood.lightened(0.06))
				b.ball(at.call(sx * w * 0.05, 1.05, d * 0.53), 0.035, BRASS, 1.0, 6)
		"washstand":
			if part.call("washstand", 0, 0, 0, {"wood": wood, "glaze": Color(0.80, 0.84, 0.86), "dye": Color(0.36, 0.48, 0.60)}):
				Wares.pot(b, at.call(-w * 0.26, 0.763, 0), Color(0.80, 0.84, 0.86), 0.9)
				return {}
			legs.call(w * 0.36, d * 0.3, 0.72, 0.06)
			box.call(0, 0.74, 0, Vector3(w * 0.86, 0.05, d * 0.9), LINEN)
			b.cyl(at.call(0.1, 0.77, 0), 0.10, 0.20, 0.10, Color(0.80, 0.84, 0.86), 12).cyl(at.call(0.1, 0.84, 0), 0.17, 0.17, 0.01, Color(0.45, 0.60, 0.68), 12)
			Wares.pot(b, at.call(-w * 0.28, 0.77, 0), Color(0.80, 0.84, 0.86), 1.1)
		"desk":
			if not part.call("desk", 0, 0, 0):
				for sx in [-1, 1]: slab.call(sx * w * 0.36, 0.38, 0, Vector3(w * 0.22, 0.76, d * 0.7), wood)
				slab.call(0, 0.79, 0, Vector3(w, 0.07, d * 0.86), wood.lightened(0.04))
			box.call(-0.15, 0.835, 0.08, Vector3(0.34, 0.012, 0.26), LINEN)
			box.call(0.22, 0.84, 0.02, Vector3(0.24, 0.012, 0.32), LINEN.darkened(0.06))
			box.call(-w * 0.34, 0.90, -0.12, Vector3(0.22, 0.14, 0.30), dye.darkened(0.2))
			b.cyl(at.call(0.05, 0.825, -0.16), 0.04, 0.03, 0.07, Color(0.10, 0.10, 0.14), 7)
			Flora.limb(b, at.call(0.05, 0.88, -0.16), at.call(0.16, 1.12, -0.24), 0.006, 0.02, LINEN, 4)
			_chair(b, at.call(0, 0, d * 0.5 + 0.12), yaw, wood)
			Wares.candle(b, at.call(w * 0.36, 0.83, -0.10))
			return {"lamp": at.call(w * 0.36, 1.08, -0.10)}
		"books":
			var framed: bool = part.call("bookcase", 0, 0, 0)
			if not framed:
				slab.call(0, 1.05, -d * 0.35, Vector3(w, 2.1, 0.06), wood.darkened(0.2))
				for sx in [-1, 1]: slab.call(sx * w * 0.49, 1.05, 0, Vector3(0.07, 2.1, d * 0.8), wood)
			for k in 5:
				if not framed: slab.call(0, 0.08 + k * 0.5, 0, Vector3(w, 0.05, d * 0.8), wood)
				if k < 4: for i in int(w / 0.42): if r.randf() < 0.86: Wares.books(b, at.call(-w * 0.5 + 0.28 + i * 0.42, 0.11 + k * 0.5, 0.02), yaw, r)
		"strongbox":
			if part.call("strongbox", 0, 0, 0, {"iron": IRON}): return {}
			box.call(0, 0.34, 0, Vector3(w * 0.72, 0.62, d * 0.62), IRON)
			for y in [0.12, 0.34, 0.56]: box.call(0, y, 0, Vector3(w * 0.76, 0.06, d * 0.66), IRON.lightened(0.10))
			b.cyl(at.call(0, 0.36, d * 0.31), 0.09, 0.08, 0.04, BRASS, 10, Vector3(PI / 2, yaw, 0))
			box.call(0, 0.34, d * 0.355, Vector3(0.02, 0.07, 0.01), Color(0.04, 0.04, 0.04))
			for sx in [-1, 1]: for y in [0.12, 0.56]: b.ball(at.call(sx * w * 0.32, y, d * 0.33), 0.022, BRASS, 1.0, 5)
		"vault":
			stone.box(at.call(0, 1.2, -d * 0.2), Vector3(w * 1.05, 2.4, d * 0.6), Color(0.52, 0.51, 0.50), turn)
			if not Parts.add(b, "home", Transform3D(bs, at.call(0, 1.15, d * 0.06)), {"iron": IRON.lightened(0.06), "brass": BRASS}, "vault_door"):
				b.cyl(at.call(0, 1.15, d * 0.06), 0.86, 0.84, 0.16, IRON.lightened(0.06), 22, Vector3(PI / 2, yaw, 0)).cyl(at.call(0, 1.15, d * 0.2), 0.60, 0.58, 0.05, IRON.lightened(0.14), 22, Vector3(PI / 2, yaw, 0))
				for i in 8: b.ball(at.call(cos(i * PI / 4) * 0.72, 1.15 + sin(i * PI / 4) * 0.72, d * 0.24), 0.05, BRASS, 1.0, 6)
				for i in 3: b.box(at.call(0, 1.15, d * 0.30), Vector3(0.72, 0.05, 0.05), BRASS, turn + Vector3(0, 0, i * PI / 3))
			for sx in [-1, 1]: for i in 3: Dressing.sacks(b, at.call(sx * w * 0.42, 0, d * 0.35), yaw + i) if i == 0 else null
		"shelves":
			var stood: bool = part.call("shelves", 0, 0, 0)
			for y in [0.45, 1.05, 1.65]:
				if not stood: slab.call(0, y, 0, Vector3(w, 0.05, d * 0.9), wood)
				for i in int(w / 0.3):
					var q: Vector3 = at.call(-w * 0.5 + 0.2 + i * 0.3, y + 0.025, 0)
					match r.randi() % 6:
						0: Wares.bottle(b, q, Wares.DYES[r.randi() % 5], 1.1)
						1: Wares.pot(b, q, Color(0.62, 0.42, 0.27).lerp(dye, 0.3))
						2: Wares.folded(b, q, yaw, r)
						3: Dressing.crate(b, q, yaw, 0.24, Wares.DYES[r.randi() % 5])
						4: Wares.books(b, q, yaw, r)
			if not stood: for sx in [-1, 1]: slab.call(sx * w * 0.49, 0.95, 0, Vector3(0.06, 1.9, d * 0.9), wood.darkened(0.1))
		"counter":
			if not part.call("counter", 0, 0, 0):
				slab.call(0, 0.5, 0, Vector3(w, 1.0, d * 0.5), wood)
				box.call(0, 1.03, 0, Vector3(w * 1.04, 0.07, d * 0.72), wood.lightened(0.1))
				for i in 4: box.call((i - 1.5) * w * 0.24, 0.5, d * 0.262, Vector3(w * 0.2, 0.7, 0.03), wood.darkened(0.12))
			if not part.call("scales", -w * 0.25, 1.065, 0, {"brass": BRASS}):
				b.cyl(at.call(-w * 0.25, 1.06, 0), 0.09, 0.02, 0.32, BRASS, 7)
				box.call(-w * 0.25, 1.37, 0, Vector3(0.5, 0.02, 0.03), BRASS)
				for sx in [-1, 1]: b.cyl(at.call(-w * 0.25 + sx * 0.23, 1.18, 0), 0.04, 0.09, 0.04, BRASS, 8)
			box.call(w * 0.16, 1.13, 0.0, Vector3(0.36, 0.16, 0.26), DARK)
			Wares.candle(b, at.call(w * 0.36, 1.07, 0))
			return {"lamp": at.call(w * 0.36, 1.3, 0)}
		"bench":
			if not part.call("workbench", 0, 0, 0, {"wood": PALE.darkened(0.2)}):
				for sx in [-1, 1]: slab.call(sx * w * 0.38, 0.42, 0, Vector3(0.16, 0.84, d * 0.7), wood.darkened(0.15))
				slab.call(0, 0.88, 0, Vector3(w, 0.12, d * 0.9), PALE.darkened(0.12))
			for i in 5: b.box(at.call(r.randf_range(-0.42, 0.42) * w, 0.955, r.randf_range(-0.3, 0.3) * d), Vector3(0.34, 0.03, 0.05), [IRON, wood, BRASS][i % 3], turn + Vector3(0, r.randf() * 3.0, 0))
			for i in 9: b.box(at.call(r.randf_range(-0.5, 0.5) * w, 0.01, r.randf_range(-0.7, 0.7) * d), Vector3(0.12, 0.02, 0.04), PALE, turn + Vector3(0, r.randf() * 3.0, 0.2)) # offcuts
			box.call(w * 0.42, 1.0, d * 0.2, Vector3(0.18, 0.18, 0.26), IRON)
			Wares.candle(b, at.call(-w * 0.42, 0.94, -d * 0.25))
			return {"lamp": at.call(-w * 0.42, 1.2, -d * 0.25)}
		"forge":
			stone.box(at.call(0, 0.42, -d * 0.1), Vector3(w * 0.92, 0.84, d * 0.7), Color(0.46, 0.43, 0.41), turn)
			stone.box(at.call(0, 2.2, -d * 0.28), Vector3(w * 0.72, 1.6, d * 0.36), Color(0.42, 0.40, 0.38), turn)
			b.surface(Deeps.glowing(Color(1.0, 0.38, 0.08), 1.6)).box(at.call(0, 0.86, -d * 0.1), Vector3(w * 0.42, 0.07, d * 0.36), Color.WHITE, turn)
			if not Parts.add(b, "home", Transform3D(bs, at.call(w * 0.30, 0, d * 0.46)), {"bark": DARK, "wood": DARK.lightened(0.12), "iron": IRON}, "anvil"):
				b.cyl(at.call(w * 0.30, 0, d * 0.46), 0.20, 0.24, 0.5, DARK, 9)
				b.box(at.call(w * 0.30, 0.60, d * 0.46), Vector3(0.52, 0.16, 0.18), IRON.lightened(0.08), turn).box(at.call(w * 0.30, 0.52, d * 0.46), Vector3(0.24, 0.10, 0.14), IRON, turn)
			return {"fire": at.call(0, 0.95, -d * 0.1)}
		"rack", "bows":
			if not part.call("rack", 0, 0, 0):
				for y in [0.55, 1.5]: box.call(0, y, -d * 0.2, Vector3(w, 0.08, 0.10), wood)
				for sx in [-1, 1]: box.call(sx * w * 0.47, 0.85, -d * 0.2, Vector3(0.09, 1.7, 0.12), wood.darkened(0.12))
			for i in 7:
				var x := (i - 3) * w * 0.135
				if what == "bows":
					var last: Vector3 = at.call(x, 0.35, 0.02)
					for k in 7:
						var q: Vector3 = at.call(x, 0.35 + (k + 1) * 0.2, 0.02 + sin((k + 1) * PI / 7.0) * 0.18)
						Flora.limb(b, last, q, 0.018, 0.018, PALE, 4)
						last = q
					if not mood.get("cut", false): Flora.limb(b, at.call(x, 0.35, 0.02), last, 0.005, 0.005, LINEN, 3)
				elif not Parts.add(b, "room", Transform3D(bs * Basis(Vector3.RIGHT, -0.072), at.call(x, 0.02, 0.12)), {"dye": mood.get("cloth", dye)}, "spear"):
					Flora.limb(b, at.call(x, 0.02, 0.12), at.call(x + 0.02, 1.95, -0.02), 0.022, 0.018, PALE, 5)
					b.cyl(at.call(x + 0.02, 1.94, -0.02), 0.05, 0.0, 0.26, Color(0.72, 0.74, 0.77), 4)
		"toolwall":
			slab.call(0, 1.5, -d * 0.4, Vector3(w, 1.2, 0.05), PALE.darkened(0.2))
			for i in 9:
				var q: Vector3 = at.call((i - 4) * w * 0.108, 1.9 - 0.45 * (i % 2), -d * 0.28)
				b.box(q - Vector3.UP * 0.14, Vector3(0.035, 0.32, 0.03), PALE, turn)
				b.box(q + Vector3.UP * 0.06, [Vector3(0.18, 0.08, 0.06), Vector3(0.05, 0.22, 0.02), Vector3(0.12, 0.14, 0.02)][i % 3], IRON.lightened(0.2), turn)
		"barrels": for i in 3: Dressing.barrel(b, at.call([-w * 0.27, w * 0.25, 0.0][i], 0.0, [0.0, -0.05, d * 0.18][i]), [0.92, 1.0, 0.7][i])
		"crates":
			Dressing.crate(b, at.call(-w * 0.22, 0, 0), yaw + 0.1, 0.72, Color.TRANSPARENT)
			Dressing.crate(b, at.call(w * 0.26, 0, 0.05), yaw - 0.15, 0.62, dye)
			Dressing.crate(b, at.call(-w * 0.18, 0.72, 0), yaw + 0.5, 0.46, Color.TRANSPARENT)
		"sacks": for i in 3: Dressing.sacks(b, at.call((i - 1) * w * 0.3, 0, (i % 2) * 0.2 - 0.1), yaw + i * 0.6)
		"larder": Wares.larder(b, at.call(-w * 0.5, 2.35, 0), at.call(w * 0.5, 2.35, 0), r)
		"wine":
			for sx in [-1, 1]: slab.call(sx * w * 0.49, 0.8, 0, Vector3(0.07, 1.6, d), wood)
			for k in 2: for i in int(w / 0.8): Wares.keg(b, at.call(-w * 0.5 + 0.45 + i * 0.8, 0.05 + k * 0.78, -0.1), yaw, 0.95)
			Wares.lantern(b, at.call(w * 0.32, 1.51, 0), yaw)
			slab.call(0, 0.78, 0, Vector3(w, 0.05, d), wood)
		"coats":
			box.call(0, 1.75, -d * 0.4, Vector3(w, 0.12, 0.05), wood)
			for i in 4:
				var c: Color = mood.get("cloth", dye) if mood.get("guards", false) else Wares.DYES[(i + r.randi()) % 5].darkened(0.2)
				if not part.call("coat", (i - 1.5) * w * 0.24, 0, -d * 0.2, {"dye": c}): b.cyl(at.call((i - 1.5) * w * 0.24, 0.72, -d * 0.2), 0.20, 0.09, 1.0, c, 7)
		"clock":
			if part.call("clock", 0, 0, 0, {"wood": DARK.lightened(0.12), "brass": BRASS}): return {}
			slab.call(0, 1.0, 0, Vector3(0.42, 2.0, 0.34), DARK)
			box.call(0, 2.05, 0, Vector3(0.52, 0.12, 0.42), DARK.lightened(0.06))
			b.cyl(at.call(0, 1.66, 0.17), 0.15, 0.15, 0.02, LINEN, 16, Vector3(PI / 2, yaw, 0))
			b.box(at.call(0.0, 1.70, 0.20), Vector3(0.015, 0.10, 0.01), Color.BLACK, turn).box(at.call(0.03, 1.66, 0.20), Vector3(0.08, 0.015, 0.01), Color.BLACK, turn)
			box.call(0, 1.0, 0.175, Vector3(0.22, 0.7, 0.01), Color(0.10, 0.08, 0.07))
			b.ball(at.call(0.03, 0.82, 0.19), 0.055, BRASS, 1.0, 8)
		"altar":
			stone.box(at.call(0, 0.12, 0), Vector3(w * 1.05, 0.24, d * 1.2), Color(0.66, 0.63, 0.57), turn)
			stone.box(at.call(0, 0.62, -0.05), Vector3(w * 0.8, 0.8, d * 0.6), Color(0.74, 0.71, 0.64), turn)
			box.call(0, 1.04, -0.05, Vector3(w * 0.86, 0.04, d * 0.7), LINEN)
			box.call(0, 0.82, d * 0.262, Vector3(w * 0.34, 0.46, 0.02), mood.get("cloth", dye))
			for i in 7: Wares.candle(b, at.call((i - 3) * w * 0.12, 1.06, -0.12 + 0.05 * (i % 2)))
			b.cyl(at.call(0, 1.06, 0.08), 0.12, 0.05, 0.05, BRASS, 9).cyl(at.call(0, 1.11, 0.08), 0.05, 0.14, 0.12, BRASS, 9)
			return {"lamp": at.call(0, 1.35, -0.1), "holy": true}
		"pews": for k in 3: for sx in [-1, 1]:
			slab.call(sx * w * 0.27, 0.44, (k - 1) * d * 0.33, Vector3(w * 0.42, 0.06, 0.36), wood)
			slab.call(sx * w * 0.27, 0.72, (k - 1) * d * 0.33 + 0.17, Vector3(w * 0.42, 0.56, 0.05), wood)
			for s in [-1, 1]: slab.call(sx * w * 0.27 + s * w * 0.21, 0.42, (k - 1) * d * 0.33 + 0.02, Vector3(0.07, 0.84, 0.42), wood.darkened(0.1))
		"poorbox":
			if not Parts.add(b, "home", Transform3D(bs, p), {"wood": wood, "bark": DARK, "ink": Color.BLACK}, "poorbox"):
				b.cyl(p, 0.09, 0.08, 0.95, wood, 7)
				box.call(0, 1.05, 0, Vector3(0.30, 0.24, 0.26), DARK)
				box.call(0, 1.175, 0, Vector3(0.12, 0.012, 0.03), Color.BLACK)
		"lectern":
			if not Parts.add(b, "home", Transform3D(bs, p), {"wood": wood, "oak": wood.lightened(0.05), "linen": LINEN}, "lectern"):
				b.cyl(p, 0.26, 0.18, 0.08, wood, 8).cyl(at.call(0, 0.08, 0), 0.06, 0.05, 0.95, wood, 7)
				b.box(at.call(0, 1.12, 0), Vector3(0.62, 0.05, 0.46), wood.lightened(0.05), turn + Vector3(0.4, 0, 0))
				for s in [-1, 1]: b.box(at.call(s * 0.135, 1.17, 0.0), Vector3(0.26, 0.05, 0.36), LINEN, turn + Vector3(0.4, 0, s * 0.10))
		"banner": Dressing.hanging(b, at.call(-w * 0.45, 2.6, -d * 0.35), at.call(w * 0.45, 2.6, -d * 0.35), 1.9, mood.get("cloth", dye), BRASS)
		"bales": for i in 5:
			var q: Vector3 = at.call([-0.25, 0.25, -0.25, 0.25, 0.0][i] * w, 0.36 if i < 4 else 1.05, [-0.25, -0.25, 0.25, 0.25, 0.0][i] * d)
			var sack: Color = Wares.DYES[(i + r.randi()) % 5].lerp(Color(0.68, 0.58, 0.42), 0.72)
			var spin: float = r.randf_range(-0.08, 0.08)
			if not Parts.add(b, "home", Transform3D(Basis(Vector3.UP, yaw + spin) * Basis.from_scale(Vector3(w * 0.44, 0.68, d * 0.42)), q), {"sack": sack}, "bale"):
				b.box(q, Vector3(w * 0.44, 0.68, d * 0.42), sack, turn + Vector3(0, spin, 0))
				for s in [-1, 1]: b.box(q + bs * Vector3(s * w * 0.12, 0, 0), Vector3(0.04, 0.70, d * 0.43), DARK, turn)
		"hay":
			for i in 7: Dressing.hay(b, at.call(r.randf_range(-0.34, 0.34) * w, 0, r.randf_range(-0.28, 0.2) * d), r.randf_range(0.7, 1.15))
		"stalls":
			for i in 3: slab.call((i - 1) * w * 0.48, 0.6, 0, Vector3(0.08, 1.2, d * 0.95), wood)
			Dressing.trough(b, at.call(-w * 0.24, 0, -d * 0.3), yaw)
			Wares.lantern(b, at.call(w * 0.48, 1.2, 0), yaw)
			b.box(at.call(0, 0.03, 0), Vector3(w * 0.95, 0.05, d * 0.9), Color(0.72, 0.62, 0.36), turn)
		"cart": Dressing.cart(b, p, yaw, 1)
		"mat":
			b.box(at.call(0, 0.03, 0), Vector3(w * 0.96, 0.05, d * 0.96), Color(0.66, 0.56, 0.38), turn).box(at.call(0, 0.045, 0), Vector3(w * 0.8, 0.05, d * 0.8), Color(0.72, 0.63, 0.45), turn)
			b.cyl(at.call(0, 0.05, 0), 0.7, 0.7, 0.03, dye, 24).cyl(at.call(0, 0.06, 0), 0.6, 0.6, 0.03, Color(0.72, 0.63, 0.45), 24)
		"dummy": Sites.target(b, p, yaw)
		"broken":
			b.box(at.call(0, 0.22, 0), Vector3(w * 0.8, 0.07, d * 0.7), wood.darkened(0.2), turn + Vector3(0.1, 0.2, 0.34))
			for i in 5: b.box(at.call(r.randf_range(-0.4, 0.4) * w, 0.05, r.randf_range(-0.4, 0.4) * d), Vector3(0.7, 0.06, 0.09), wood.darkened(0.25), turn + Vector3(r.randf() * 0.2, r.randf() * 3.0, 0))
			Deeps.rubble(stone, p, Color(0.55, 0.50, 0.44), r, 4)
	return {}

static func _chair(b: MB, p: Vector3, yaw: float, wood: Color) -> void: # its back is towards +z of yaw
	if Parts.piece(b, "chair", p, yaw, {"wood": wood}): return
	var bs := Basis(Vector3.UP, yaw)
	b.box(p + bs * Vector3(0, 0.44, 0), Vector3(0.42, 0.05, 0.40), wood, Vector3(0, yaw, 0))
	for sx in [-1, 1]:
		b.box(p + bs * Vector3(sx * 0.18, 0.5, 0.18), Vector3(0.05, 1.0, 0.05), wood.darkened(0.15), Vector3(0, yaw, 0))
		b.box(p + bs * Vector3(sx * 0.18, 0.21, -0.17), Vector3(0.05, 0.42, 0.05), wood.darkened(0.15), Vector3(0, yaw, 0))
	for y in [0.68, 0.88]: b.box(p + bs * Vector3(0, y, 0.18), Vector3(0.36, 0.09, 0.03), wood, Vector3(0, yaw, 0))
