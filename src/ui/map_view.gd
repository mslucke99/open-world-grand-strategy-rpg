class_name MapView extends Control
## Strategic overlays and a terrain view share the same map and markers.
signal picked(sid: int)
signal operation(op: Dictionary)
signal quest_picked(q: Dictionary)
var mode := 0
var tex: ImageTexture
var zoom := 1.0
var pan := Vector2.ZERO
var sel := -1
var hover := -1
var fits := {}
var world: World
var _signs := []
static var shade := PackedFloat32Array()
static var shade_seed := -1
static var shade_version := ""

func setup(w: World) -> void:
	world = w
	clip_contents = true
	custom_minimum_size = Vector2(1040, 780)
	for t in world.s.setts: fits[t.id] = Boons.swing(world, t.id, G.nation(), G.hero.levels()).value
	rebuild()

func rebuild() -> void:
	var sort := "%d.%d" % [world.land.terrain_version, world.s.get("size", 0)]
	if shade_seed != world.s.seed or shade_version != sort or shade.is_empty():
		shade_seed = world.s.seed
		shade_version = sort
		shade = world.land.relief()
	var cols: Array[Color] = []
	for c in world.s.counties:
		var col := Color(0.55, 0.52, 0.42)
		if mode in [0, 4]:
			var hold := world.county_holder(c.id)
			if hold >= 0: col = world.nation(hold).color.lerp(Color(0.8, 0.76, 0.62), 0.45)
			else: col = Color(0.62, 0.56, 0.5)
		elif mode == 1: col = DB.COLORS[c.theme].lerp(Color(0.5, 0.48, 0.42), 0.35)
		else:
			var v := Boons.fit(DB.DOCTRINES[c.theme][c.doctrine][1], G.hero.levels())
			col = Color(0.35, 0.33, 0.32).lerp(Color(1.0, 0.8, 0.25), clampf(v * 1.6, 0, 1))
		cols.append(col)
	var img := Image.create(Land.CGX, Land.CGZ, false, Image.FORMAT_RGB8)
	for j in Land.CGZ:
		for i in Land.CGX:
			var k := j * Land.CGX + i
			var s := shade[k]
			if s < 0.0:
				img.set_pixel(i, j, Land.BIOME_COLORS[Land.Biome.WATER])
				continue
			var id := world.land.county[k]
			var c: Color = cols[id]
			if mode == 3:
				c = Land.BIOME_COLORS[world.land.rough_biome(i * world.land.cg - world.land.hx, j * world.land.cg - world.land.hz)]
			elif i > 0 and j > 0:
				var a := world.land.county[k - 1]
				var b := world.land.county[k - Land.CGX]
				if a != id or b != id:
					var far: bool = world.s.counties[a].province != world.s.counties[id].province or world.s.counties[b].province != world.s.counties[id].province
					c = c.darkened(0.6 if far else 0.25)
			if mode != 3: s = lerpf(s, 0.92, 0.5) # the hills are drawn; the shading need only hint at them
			img.set_pixel(i, j, Color(c.r * s, c.g * s, c.b * s))
	tex = ImageTexture.create_from_image(img)
	_signs.clear() # what grows and rises there, for the mapmaker to draw
	var step := world.land.hx * 2.0 / 58.0
	for j in int(world.land.hz * 2.0 / step): for i in 58:
		var luck := hash([i, j, world.s.seed])
		var p := Vector2(-world.land.hx + (i + 0.5 + (luck % 100) * 0.006 - 0.3) * step, -world.land.hz + (j + 0.5 + (luck / 100 % 100) * 0.006 - 0.3) * step)
		var kind: int = world.land.rough_biome(p.x, p.y)
		if kind in [Land.Biome.WOODLAND, Land.Biome.HIGHLAND, Land.Biome.SNOW, Land.Biome.MARSH, Land.Biome.MOOR] and not world.s.setts.any(func(t): return t.pos.distance_to(p) < step * 0.9): _signs.append([p, kind, luck % 97])
	queue_redraw()

func _k() -> float: return size.x / (world.land.hx * 2.0) * zoom
func to_map(p: Vector2) -> Vector2: return (p - pan) * _k() + size / 2.0
func to_world(p: Vector2) -> Vector2: return (p - size / 2.0) / _k() + pan

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var at := to_world(e.position)
			zoom = clampf(zoom * (1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.87), 0.9, 5.0)
			pan += at - to_world(e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			var op := _operation_under(e.position) if mode == 4 else {}
			if op.is_empty():
				sel = _under(e.position)
				var q := quest_at(e.position)
				if not q.is_empty(): sel = q.get("sid", -1)
				if sel >= 0: picked.emit(sel)
				elif not q.is_empty(): quest_picked.emit(q)
			else:
				sel = -1
				operation.emit(op)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			G.ui.track_convoy = -1
			G.ui.marker = Vector2.INF if G.ui.marker != Vector2.INF else to_world(e.position)
		queue_redraw()
	elif e is InputEventMouseMotion:
		if e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE): pan -= e.relative / _k()
		hover = _under(e.position)
		queue_redraw()

func _under(p: Vector2) -> int:
	var best := -1
	var bd := 18.0
	for t in world.s.setts:
		var d := to_map(t.pos).distance_to(p)
		if d < bd:
			bd = d
			best = t.id
	return best

const QUEST := Color(1.0, 0.84, 0.16)

## Screen places of the quest pins: above their spot, side by side when they share one, and held at the edge when out of view.
func quest_pins() -> Array:
	var out := []
	var taken := {}
	for q in G.quest_spots():
		var at := to_map(q.pos)
		var key := Vector2i(q.pos / 40.0)
		var k: int = taken.get(key, 0)
		taken[key] = k + 1
		var pin := at + Vector2(k * 19.0, -24.0)
		var held := pin.clamp(Vector2(14, 14), size - Vector2(14, 14))
		q["at"] = at
		q["pin"] = held
		q["off"] = held != pin
		out.append(q)
	return out

func quest_at(p: Vector2) -> Dictionary:
	for q in quest_pins():
		if q.pin.distance_to(p) < 11.0: return q
	return {}

func _draw_dreams() -> void: # what you were told at the edge of the fire: a rough ring, and no name
	if Shore.here(world): return
	for q in Relics.all(world):
		if q.lead.is_empty() or q.known: continue
		var p := to_map(q.lead.pos)
		var r: float = q.lead.r * _k()
		for i in 14: draw_arc(p, r, i * TAU / 14.0, i * TAU / 14.0 + 0.28, 5, Color(Keepsakes.tint(q), 0.9), 2.4, true)
		draw_circle(p, r, Color(Keepsakes.tint(q), 0.07))
		if zoom > 1.3: draw_string(Ornament.serif(), p + Vector2(-110, 5), q.lead.text, HORIZONTAL_ALIGNMENT_CENTER, 220, 12, Color(0.95, 0.90, 0.76))
	for a in world.s.armies: # a host that is known to be always early
		if a.has("glass") and Relics.of_host(world, a).get("known", false) and (a.nation == G.nation() or a.known):
			var p := to_map(a.pos if a.nation == G.nation() else News.spot(a).pos) + Vector2(12, 4)
			draw_circle(p, 4.2, Color(0.08, 0.10, 0.06))
			draw_circle(p, 3.2, Color("#8fcf9a"))

const FATE := Color("#d9b8e0")
func fate_pins() -> Array: # where the next thing is, for each destiny that you have taken up
	var out := []
	if Shore.here(world): return out
	for q in Callers.marks(world):
		if not q.has("pos") or not q.mine: continue
		var at := to_map(q.pos)
		var pin := at + Vector2(0, 22.0)
		q = q.duplicate()
		q["pin"] = pin.clamp(Vector2(16, 16), size - Vector2(16, 16))
		q["at"] = at
		q["off"] = q.pin != pin
		out.append(q)
	return out
func _draw_fates(f: Font) -> void:
	for q in fate_pins():
		var p: Vector2 = q.pin
		if not q.off: draw_line(q.at, p, FATE, 2.0, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-15, 0), p + Vector2(0, -10), p + Vector2(15, 0), p + Vector2(0, 10)]), Color(0.10, 0.05, 0.12))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-12.5, 0), p + Vector2(0, -8), p + Vector2(12.5, 0), p + Vector2(0, 8)]), FATE)
		draw_circle(p, 4.0, Color(0.16, 0.08, 0.18))
		draw_circle(p + Vector2(-1.2, -1.2), 1.2, Color.WHITE)
		if zoom > 1.8 and not q.off:
			for i in 2:
				var line: String = [q.title, q.text][i]
				draw_string_outline(f, p + Vector2(-170, 23 + i * 14), line, HORIZONTAL_ALIGNMENT_CENTER, 340, 12, 5, Color.BLACK)
				draw_string(f, p + Vector2(-170, 23 + i * 14), line, HORIZONTAL_ALIGNMENT_CENTER, 340, 12, FATE if i == 0 else Color(0.94, 0.90, 0.92))

func _draw_quests(f: Font) -> void:
	for q in quest_pins():
		var p: Vector2 = q.pin
		if not q.off: draw_line(q.at, p, QUEST, 2.0, true)
		draw_circle(p, 10.5, Color(0.08, 0.06, 0.02))
		draw_circle(p, 9.0, QUEST if not q.get("rough", false) else QUEST.darkened(0.3))
		draw_string(f, p + Vector2(-10, 5), str(q.n), HORIZONTAL_ALIGNMENT_CENTER, 20, 14, Color(0.1, 0.07, 0.0))
		if zoom > 1.8 and not q.off:
			var words: String = q.c.text + (" (try near %s)" % q.name if q.get("rough", false) else "")
			draw_string_outline(f, p + Vector2(-150, -14), words, HORIZONTAL_ALIGNMENT_CENTER, 300, 12, 5, Color.BLACK)
			draw_string(f, p + Vector2(-150, -14), words, HORIZONTAL_ALIGNMENT_CENTER, 300, 12, QUEST)

func _operation_under(p: Vector2) -> Dictionary:
	for c in world.s.caravans:
		if to_map(c.pos).distance_to(p) < 9.0: return {"kind": "convoy", "id": c.id}
	for q in world.s.posts:
		if to_map(q.pos).distance_to(p) < 8.0: return {"kind": "post", "id": q.id}
	for b in world.s.battles:
		if b.get("clash", false) and to_map(b.pos).distance_to(p) < 11.0: return {"kind": "clash", "id": b.id}
	return {}

func _draw_supply_icons(f: Font) -> void:
	for p in world.s.posts:
		var at := to_map(p.pos)
		var col: Color = world.nation(p.owner).color.lightened(0.35) if p.owner >= 0 else Color.WHEAT
		draw_rect(Rect2(at - Vector2(6, 6), Vector2(12, 12)), Color(0.11, 0.10, 0.09))
		draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), col, false, 1.6)
		if zoom > 1.8: draw_string(f, at + Vector2(8, -4), Logistics.SITE_NAMES[p.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
	for c in world.s.caravans:
		var at := to_map(c.pos)
		var vectors := [Vector2(0, -7), Vector2(8, 0), Vector2(0, 7), Vector2(-8, 0)]
		var col: Color = world.nation(c.nation).color.lightened(0.43)
		draw_colored_polygon(vectors.map(func(v): return at + v * 1.34), Color(0.09, 0.08, 0.07))
		draw_colored_polygon(vectors.map(func(v): return at + v), col)
		draw_circle(at, 2.0, Color.ORANGE if c.wait > 0.0 else Color.WHEAT)
	for b in world.s.battles:
		if not b.get("clash", false): continue
		var at := to_map(b.pos)
		for sign_ in [-1, 1]: draw_line(at + Vector2(-7 * sign_, -7), at + Vector2(7 * sign_, 7), Color.ORANGE, 3.0, true)

func _draw() -> void:
	var f := get_theme_default_font()
	var route: Dictionary = world.s.get("regional_route", {})
	draw_rect(Rect2(Vector2.ZERO, size), Land.BIOME_COLORS[Land.Biome.WATER])
	draw_texture_rect(tex, Rect2(to_map(Vector2(-world.land.hx, -world.land.hz)), Vector2(world.land.hx, world.land.hz) * 2.0 * _k()), false)
	var pen := clampf(sqrt(zoom), 0.8, 1.9)
	if mode != 3 or zoom > 1.2: for q in _signs:
		var at := to_map(q[0])
		if at.x > -20 and at.y > -20 and at.x < size.x + 20 and at.y < size.y + 20: Ornament.terrain(self, at, q[1], pen * 0.92, q[2])
	for e in world.s.edges:
		var a: Vector2 = world.s.setts[e[0]].pos
		var b: Vector2 = world.s.setts[e[1]].pos
		var route_edge: bool = not route.is_empty() and route.market in e and route.village in e
		if route_edge or mode in [3, 4]:
			var points := PackedVector2Array()
			for i in 9: points.append(to_map(Land.road_point(a, b, i / 8.0)))
			if route_edge: draw_polyline(points, Color(0.21, 0.15, 0.08), 6.0, true)
			draw_polyline(points, Color.GOLD if route_edge else Color(0.82, 0.72, 0.53, 0.82), 3.0 if route_edge else 1.5, true)
		else:
			draw_line(to_map(a), to_map(b), Color(0.25, 0.18, 0.1, 0.45), 1.5)
	for river in world.land.rivers:
		var points := PackedVector2Array()
		for point in river.points: points.append(to_map(point))
		draw_polyline(points, Color(0.19, 0.47, 0.58, 0.95), 2.0, true)
	for e in world.s.ways: # ways people have worn for themselves, and bridges that are no longer there
		var q: Dictionary = world.s.ways[e]
		var rank := Country.rank(q.worn)
		if rank > 0:
			var points := PackedVector2Array()
			for p in Wayside.trail(world, e): points.append(to_map(p))
			draw_polyline(points, Color(0.62, 0.47, 0.27, 0.9), 0.8 + rank * 0.5, true)
			if zoom > 1.8: draw_string(f, points[points.size() / 2] + Vector2(6, -4), Country.TRAILS[rank], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.72, 0.5))
		if not q.cut.is_empty():
			var p := to_map(q.cut.at)
			for s in [-1, 1]: draw_line(p + Vector2(-4 * s, -4), p + Vector2(4 * s, 4), Color.SALMON, 2.0, true)
	for h in world.s.hamlets:
		if h.has("village") or not h.met and not Hamlets.home(h): continue
		var p := to_map(h.pos)
		var c := Color.GRAY if h.empty > 0.0 else Color.GOLD if Hamlets.home(h) else Color.WHEAT
		draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), c)
		if Hamlets.fenced(h): draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), c, false, 1.2)
		if zoom > 1.8: draw_string(f, p + Vector2(6, 4), h.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, c)
	if mode in [3, 4]:
		for q in world.land.bridges:
			if q.gone: continue
			var across: Vector2 = q.dir * maxf(q.half, 12.0 / zoom)
			draw_line(to_map(q.pos - across), to_map(q.pos + across), Color.WHEAT, 3.1, true)
	if not route.is_empty():
		var p := to_map(route.crossing)
		draw_circle(p, 7.0, Color(0.21, 0.15, 0.08))
		draw_circle(p, 4.5, Color.GOLD)
		draw_string_outline(f, p + Vector2(9, -8), "Bridge watch", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color.BLACK)
		draw_string(f, p + Vector2(9, -8), "Bridge watch", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHEAT)
	if mode == 4:
		for c in world.s.caravans:
			var points := PackedVector2Array([to_map(c.pos)])
			for i in range(c.leg + 1, c.path.size()):
				points.append(to_map(world.s.setts[c.path[i]].pos))
			draw_polyline(points, world.nation(c.nation).color.lightened(0.34), 1.8 if c.kind == "trade" else 3.0, true)
	var serif := Ornament.serif()
	for p in world.s.provinces:
		var c := Vector2.ZERO
		for cid in p.counties: c += world.s.counties[cid].pos / 3.0
		var sz := int(20 * sqrt(zoom))
		draw_string_outline(serif, to_map(c) - Vector2(150, 0), p.name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 300, sz, 6, Color(0, 0, 0, 0.35))
		draw_string(serif, to_map(c) - Vector2(150, 0), p.name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 300, sz, Color(1, 0.97, 0.88, 0.68))
	for q in world.s.pois:
		if not q.found: continue
		var p := to_map(q.pos)
		var c := Color.GRAY if q.cleared > 0.0 else Color.KHAKI
		draw_colored_polygon([p + Vector2(0, -6), p + Vector2(5, 4), p + Vector2(-5, 4)], c)
		if q.has("shaft"):
			var shaft := to_map(q.shaft)
			draw_dashed_line(p, shaft, Color.KHAKI, 1.3, 4.0)
			draw_circle(shaft, 3.3, Color.KHAKI)
			if zoom > 1.8: draw_string(f, shaft + Vector2(7, 4), "Far ledge", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.KHAKI)
		if zoom > 1.8: draw_string(f, p + Vector2(8, 4), q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, c)
	for g in world.s.get("graves", []): # a small cross where many fell, and a name if the ground has one
		var p := to_map(g.pos)
		var c := Color(0.85, 0.5, 0.45) if g.left > 0.0 else Color(0.75, 0.75, 0.75)
		draw_line(p + Vector2(0, -5), p + Vector2(0, 5), c, 1.6)
		draw_line(p + Vector2(-3, -2), p + Vector2(3, -2), c, 1.6)
		if zoom > 1.8 and g.has("place"): draw_string(f, p + Vector2(7, 4), g.place, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, c)
	var besieged := {}
	for a in world.s.armies:
		if a.state == "siege": besieged[a.target] = true
	for t in world.s.setts:
		var p := to_map(t.pos)
		var r: float = [4.5, 6.5, 9.0][t.type]
		var col: Color = world.nation(News.holder(world, t)).color
		if t.id == sel or t.id == hover: draw_circle(p, r + 5, Color(1, 1, 1, 0.8))
		Ornament.place(self, p, t.type, col, DB.COLORS[t.theme], 0.85 * pen)
		if t.seat: draw_arc(p, r + 3.5, 0, TAU, 18, Color(1, 0.9, 0.5), 1.5)
		if t.seat and Warden.is_capital(world, t): # a star for the city a province looks to
			var d := p + Vector2(-r - 7.0, -r - 1.0)
			var star := PackedVector2Array()
			for i in 10: star.append(d + Vector2.from_angle(-PI / 2 + i * PI / 5) * (6.5 if i % 2 == 0 else 2.8))
			draw_colored_polygon(star, Color("#f1d489"))
			star.append(star[0])
			draw_polyline(star, Color(0.12, 0.09, 0.05), 1.2, true)
		var won := Seats.with_us(t)
		if not won.is_empty(): for i in t.cause.of: # one bead for each quarter, bright where they are with you
			var d := p + Vector2.from_angle(-PI / 2 + (i - (t.cause.of - 1) * 0.5) * 0.5) * (r + 9.0)
			draw_circle(d, 3.6, Color(0, 0, 0, 0.7))
			draw_circle(d, 2.6, Color("#8fe07a") if i < won.size() else Color(0.45, 0.45, 0.42))
		var built := Seats.work(t)
		if not built.is_empty() and (t.owner == G.nation() or t.visited): # a small tower, hollow until it is finished
			var d := p + Vector2(r + 8.0, -r)
			var shape := PackedVector2Array([d + Vector2(-4, 5), d + Vector2(-2.6, -5), d + Vector2(2.6, -5), d + Vector2(4, 5), d + Vector2(-4, 5)])
			if built.state == "done": draw_colored_polygon(shape.slice(0, 4), Color("#f1d489"))
			draw_polyline(shape, Color(0.12, 0.09, 0.05) if built.state == "done" else Color("#f1d489"), 1.3, true)
		if mode == 4 and t.food < Logistics.STORAGE[t.type] * 0.30: draw_arc(p, r + 5, 0, TAU, 18, Color.SALMON, 2.0)
		if mode == 2 and fits[t.id] > 0.22: draw_arc(p, r + 6, 0, TAU, 20, Color(1, 0.85, 0.2, clampf(fits[t.id], 0.3, 1.0)), 2.5)
		if t.battle >= 0:
			for s in [-1, 1]: draw_line(p + Vector2(-11 * s, -11), p + Vector2(11 * s, 11), Color.ORANGE, 4)
		elif besieged.has(t.id):
			draw_arc(p, r + 6, 0, TAU, 24, Color.ORANGE, 2.5)
		if t.type == 2 or zoom > 1.5 or t.id == hover or t.id == sel:
			draw_string_outline(f, p + Vector2(-80, r + 15), t.name, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, 4, Color(0, 0, 0, 0.8))
			draw_string(f, p + Vector2(-80, r + 15), t.name, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, Color.WHITE)
	for a in world.s.armies:
		if not a.known and a.nation != G.nation(): continue
		var seen: Dictionary = News.spot(a) if a.nation != G.nation() else {"pos": a.pos, "h": -1.0, "men": a.men}
		var old: bool = seen.has("watch") or seen.h >= 0.0 and world.s.hour - seen.h > 6.0
		var p := to_map(seen.pos)
		var col: Color = world.nation(a.nation).color
		if old: # faded ink: this is where they were
			draw_rect(Rect2(p - Vector2(8, 5), Vector2(16, 10)), Color(col, 0.35))
			draw_rect(Rect2(p - Vector2(8, 5), Vector2(16, 10)), Color(0, 0, 0, 0.6), false, 1.0)
			draw_string(f, p + Vector2(-54, -8), "%s?  %s%s" % [int(seen.men), News.age(world, seen.h), " · watch" if seen.has("watch") else ""], HORIZONTAL_ALIGNMENT_CENTER, 108, 10, Color(1, 1, 1, 0.7))
			continue
		if a.target >= 0 and a.state != "retreat":
			var q := to_map(world.s.setts[a.target].pos)
			draw_dashed_line(p, q, col.lightened(0.5), 2.0, 7.0)
		draw_rect(Rect2(p - Vector2(9, 6), Vector2(18, 12)), Color.BLACK)
		draw_rect(Rect2(p - Vector2(8, 5), Vector2(16, 10)), col.lightened(0.2))
		draw_string_outline(f, p + Vector2(-20, -8), str(int(a.men)), HORIZONTAL_ALIGNMENT_CENTER, 40, 11, 4, Color(0, 0, 0, 0.8))
		draw_string(f, p + Vector2(-20, -8), str(int(a.men)), HORIZONTAL_ALIGNMENT_CENTER, 40, 11, Color.WHITE)
	var bad := Menace.now(world)
	if not bad.is_empty():
		var q := to_map(world.s.setts[bad.sid].pos)
		draw_arc(q, 19.0, 0, TAU, 28, Color("#e0633f"), 3.0, true)
		var said := "they come in %d days" % ceili((bad.day - world.s.hour) / 24.0) if bad.state == "laying" else "they are coming"
		draw_string_outline(serif, q + Vector2(-90, 36), said, HORIZONTAL_ALIGNMENT_CENTER, 180, 15, 5, Color(0, 0, 0, 0.8))
		draw_string(serif, q + Vector2(-90, 36), said, HORIZONTAL_ALIGNMENT_CENTER, 180, 15, Color("#f0a080"))
	if not Keys.mine(world).is_empty(): # a key beside the city that is yours to answer for
		var q := to_map(world.s.setts[world.s.keys.sid].pos) + Vector2(17, -15)
		for pass_ in [[5.0, Color(0.12, 0.09, 0.05)], [2.4, Color("#f1d489")]]:
			draw_arc(q, 4.5, 0, TAU, 16, pass_[1], pass_[0], true)
			draw_line(q + Vector2(4.5, 0), q + Vector2(16, 0), pass_[1], pass_[0], true)
			for x in [11.0, 15.0]: draw_line(q + Vector2(x, 0), q + Vector2(x, 5), pass_[1], pass_[0], true)
	for p in world.s.provinces: # three cities under one charter
		var q := Charter.of(world, p.id)
		if q.is_empty() or q.nation != world.s.player_nation: continue
		var at := Charter.seats(world, p.id).map(func(t): return to_map(t.pos))
		for i in 3:
			var signs: bool = q.state == "sworn" or q.parts[p.counties[i]].how != ""
			if signs and q.state == "sworn": draw_line(at[i], at[(i + 1) % 3], Color("#b3312f", 0.75), 3.0, true)
			else: draw_dashed_line(at[i], at[(i + 1) % 3], Color("#e6c56a" if signs else "#b3312f", 0.8), 2.0, 7.0)
	var plan := Campaign.now(world)
	if not plan.is_empty(): # the campaign, drawn the way generals draw them
		var q := to_map(world.s.setts[plan.next].pos)
		for a in world.s.armies: if a.id in plan.hosts and a.nation == plan.nation:
			var p := to_map(a.pos)
			if p.distance_to(q) < 24.0: continue
			var side := (q - p).orthogonal() * 0.16
			var line := PackedVector2Array()
			for i in 15: line.append(p.bezier_interpolate(p + (q - p) * 0.3 + side, p + (q - p) * 0.7 + side, q, i / 16.0))
			draw_polyline(line, Color(0.12, 0.09, 0.05, 0.8), 6.0, true)
			draw_polyline(line, Color("#e6c56a"), 3.2, true)
			var d := (q - line[-1]).normalized()
			draw_colored_polygon([line[-1] + d * 13, line[-1] + d.orthogonal() * 7, line[-1] - d.orthogonal() * 7], Color("#e6c56a"))
		if plan.next != plan.sid: # and from there to where it was all for
			draw_dashed_line(q, to_map(world.s.setts[plan.sid].pos), Color("#e6c56a"), 3.0, 8.0)
			q = to_map(world.s.setts[plan.sid].pos)
		draw_arc(q, 17.0, 0, TAU, 28, Color("#e6c56a"), 2.5, true)
		draw_string_outline(serif, q + Vector2(-90, -24), "in %d days" % ceili((plan.day - world.s.hour) / 24.0) if plan.state == "laying" else "under way", HORIZONTAL_ALIGNMENT_CENTER, 180, 15, 5, Color(0, 0, 0, 0.8))
		draw_string(serif, q + Vector2(-90, -24), "in %d days" % ceili((plan.day - world.s.hour) / 24.0) if plan.state == "laying" else "under way", HORIZONTAL_ALIGNMENT_CENTER, 180, 15, Color("#f1d489"))
	Ornament.rose(self, Vector2(size.x - 62, size.y - 66), 34.0)
	var km := 500.0 * _k() # a kilometre, and as many of them as fit in the corner
	var many := 1
	while km * many < 60.0: many *= 2
	var o := Vector2(22, size.y - 24)
	for i in 4: draw_rect(Rect2(o + Vector2(km * many * i / 4.0, 0), Vector2(km * many / 4.0, 6)), Color(0.92, 0.86, 0.70) if i % 2 else Ornament.INK)
	draw_rect(Rect2(o, Vector2(km * many, 6)), Ornament.INK, false, 1.0)
	draw_string_outline(serif, o + Vector2(0, -6), "%d km" % many, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.7))
	draw_string(serif, o + Vector2(0, -6), "%d km" % many, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.90, 0.76))
	Ornament.frame(self, Rect2(Vector2.ZERO, size))
	if mode == 4: _draw_supply_icons(f)
	_draw_dreams()
	_draw_fates(f)
	if Tale.on(world): for q in Story.dates(world): # a day that is on somewhere: a small lit window
		if q.q.get("at", "") == "you" or q.rec.pos == Vector2.INF: continue
		var at_ := to_map(q.rec.pos) + Vector2(0, -22)
		draw_rect(Rect2(at_ - Vector2(7, 9), Vector2(14, 18)), Color("#2b2118"))
		draw_rect(Rect2(at_ - Vector2(5, 7), Vector2(10, 14)), Color("#ffcf7a"))
		draw_line(at_ + Vector2(0, -7), at_ + Vector2(0, 7), Color("#2b2118"), 1.5)
		draw_line(at_ + Vector2(-5, 0), at_ + Vector2(5, 0), Color("#2b2118"), 1.5)
	if Soundings.on(world):
		var top := to_map(Soundings.at(world)) + Vector2(0, -20)
		draw_rect(Rect2(top - Vector2(7, 9), Vector2(14, 18)), Color("#2b2118"))
		for i in 3: draw_rect(Rect2(top + Vector2(-5 + i * 3.4, 4 - i * 4), Vector2(10 - i * 3.4, 3)), Color("#ffcf7a"))
	_draw_quests(f)
	if G.field:
		var pl: Player = G.field.player
		var p := to_map(G.field.flat(pl.position) if G.field.dungeon == null else G.field.dungeon.q.pos)
		var d := Vector2(-sin(pl.yaw), -cos(pl.yaw))
		draw_colored_polygon([p + d * 13, p + d.orthogonal() * 7 - d * 7, p - d.orthogonal() * 7 - d * 7], Color.WHITE)
		draw_arc(p, 15, 0, TAU, 20, Color.WHITE, 1.5)
	if G.ui.marker != Vector2.INF: draw_circle(to_map(G.ui.marker), 6, Color.CYAN)

	var tracked := world.logistics.convoy(G.ui.track_convoy)
	if not tracked.is_empty(): draw_arc(to_map(tracked.pos), 13.0, 0, TAU, 24, Color.CYAN, 2.0)
