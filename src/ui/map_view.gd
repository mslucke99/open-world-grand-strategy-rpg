class_name MapView extends Control
## The strategic map. Colour modes: who holds it, what it teaches, and what it is worth to your build.
signal picked(sid: int)
var mode := 0
var tex: ImageTexture
var zoom := 1.0
var pan := Vector2.ZERO
var sel := -1
var hover := -1
var fits := {}
var world: World
static var shade := PackedFloat32Array()
static var shade_seed := -1

func setup(w: World) -> void:
	world = w
	clip_contents = true
	custom_minimum_size = Vector2(1040, 780)
	for t in world.s.setts: fits[t.id] = Boons.swing(world, t.id, G.nation(), G.hero.levels()).value
	rebuild()

func rebuild() -> void:
	if shade_seed != world.s.seed or shade.is_empty():
		shade_seed = world.s.seed
		shade.resize(Land.CGX * Land.CGZ)
		for j in Land.CGZ:
			for i in Land.CGX:
				var h := world.land.ground(i * Land.CG - Land.HX, j * Land.CG - Land.HZ)
				var hx := world.land.ground(i * Land.CG - Land.HX + 12, j * Land.CG - Land.HZ + 12)
				shade[j * Land.CGX + i] = -1.0 if h < 0.2 else clampf(0.86 + (h - hx) * 0.045 + h * 0.0015, 0.5, 1.3)
	var cols: Array[Color] = []
	for c in world.s.counties:
		var col := Color(0.55, 0.52, 0.42)
		if mode == 0:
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
				img.set_pixel(i, j, Color(0.16, 0.26, 0.34))
				continue
			var id := world.land.county[k]
			var c: Color = cols[id]
			if i > 0 and j > 0:
				var a := world.land.county[k - 1]
				var b := world.land.county[k - Land.CGX]
				if a != id or b != id:
					var far: bool = world.s.counties[a].province != world.s.counties[id].province or world.s.counties[b].province != world.s.counties[id].province
					c = c.darkened(0.6 if far else 0.25)
			img.set_pixel(i, j, Color(c.r * s, c.g * s, c.b * s))
	tex = ImageTexture.create_from_image(img)
	queue_redraw()

func _k() -> float: return size.x / (Land.HX * 2.0) * zoom
func to_map(p: Vector2) -> Vector2: return (p - pan) * _k() + size / 2.0
func to_world(p: Vector2) -> Vector2: return (p - size / 2.0) / _k() + pan

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var at := to_world(e.position)
			zoom = clampf(zoom * (1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.87), 0.9, 5.0)
			pan += at - to_world(e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			sel = _under(e.position)
			if sel >= 0: picked.emit(sel)
		elif e.button_index == MOUSE_BUTTON_RIGHT: G.ui.marker = Vector2.INF if G.ui.marker != Vector2.INF else to_world(e.position)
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

func _draw() -> void:
	var f := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.26, 0.34))
	draw_texture_rect(tex, Rect2(to_map(Vector2(-Land.HX, -Land.HZ)), Vector2(Land.HX, Land.HZ) * 2.0 * _k()), false)
	for e in world.s.edges: draw_line(to_map(world.s.setts[e[0]].pos), to_map(world.s.setts[e[1]].pos), Color(0.25, 0.18, 0.1, 0.45), 1.5)
	for p in world.s.provinces:
		var c := Vector2.ZERO
		for cid in p.counties: c += world.s.counties[cid].pos / 3.0
		var sz := int(20 * sqrt(zoom))
		draw_string_outline(f, to_map(c) - Vector2(150, 0), p.name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 300, sz, 6, Color(0, 0, 0, 0.35))
		draw_string(f, to_map(c) - Vector2(150, 0), p.name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 300, sz, Color(1, 1, 1, 0.55))
	for q in world.s.pois:
		if not q.found: continue
		var p := to_map(q.pos)
		var c := Color.GRAY if q.cleared > 0.0 else Color.KHAKI
		draw_colored_polygon([p + Vector2(0, -6), p + Vector2(5, 4), p + Vector2(-5, 4)], c)
		if zoom > 1.8: draw_string(f, p + Vector2(8, 4), q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, c)
	for t in world.s.setts:
		var p := to_map(t.pos)
		var r: float = [4.5, 6.5, 9.0][t.type]
		var col: Color = world.nation(t.owner).color
		if t.id == sel or t.id == hover: draw_circle(p, r + 5, Color(1, 1, 1, 0.8))
		draw_circle(p, r + 2, Color(0.05, 0.05, 0.05))
		draw_circle(p, r, col)
		draw_circle(p, r * 0.5, DB.COLORS[t.theme])
		if t.seat: draw_arc(p, r + 3.5, 0, TAU, 18, Color(1, 0.9, 0.5), 1.5)
		if mode == 2 and fits[t.id] > 0.22: draw_arc(p, r + 6, 0, TAU, 20, Color(1, 0.85, 0.2, clampf(fits[t.id], 0.3, 1.0)), 2.5)
		if t.battle >= 0:
			for s in [-1, 1]: draw_line(p + Vector2(-11 * s, -11), p + Vector2(11 * s, 11), Color.ORANGE, 4)
		if t.type == 2 or zoom > 1.5 or t.id == hover or t.id == sel:
			draw_string_outline(f, p + Vector2(-80, r + 15), t.name, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, 4, Color(0, 0, 0, 0.8))
			draw_string(f, p + Vector2(-80, r + 15), t.name, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, Color.WHITE)
	for a in world.s.armies:
		if not a.known and a.nation != G.nation(): continue
		var p := to_map(a.pos)
		var col: Color = world.nation(a.nation).color
		if a.target >= 0 and a.state != "retreat":
			var q := to_map(world.s.setts[a.target].pos)
			draw_dashed_line(p, q, col.lightened(0.5), 2.0, 7.0)
		draw_rect(Rect2(p - Vector2(9, 6), Vector2(18, 12)), Color.BLACK)
		draw_rect(Rect2(p - Vector2(8, 5), Vector2(16, 10)), col.lightened(0.2))
		draw_string_outline(f, p + Vector2(-20, -8), str(int(a.men)), HORIZONTAL_ALIGNMENT_CENTER, 40, 11, 4, Color(0, 0, 0, 0.8))
		draw_string(f, p + Vector2(-20, -8), str(int(a.men)), HORIZONTAL_ALIGNMENT_CENTER, 40, 11, Color.WHITE)
	if G.field:
		var pl: Player = G.field.player
		var p := to_map(Vector2(pl.position.x, pl.position.z) if G.field.dungeon == null else G.field.dungeon.q.pos)
		var d := Vector2(-sin(pl.yaw), -cos(pl.yaw))
		draw_colored_polygon([p + d * 13, p + d.orthogonal() * 7 - d * 7, p - d.orthogonal() * 7 - d * 7], Color.WHITE)
		draw_arc(p, 15, 0, TAU, 20, Color.WHITE, 1.5)
	if G.ui.marker != Vector2.INF: draw_circle(to_map(G.ui.marker), 6, Color.CYAN)
