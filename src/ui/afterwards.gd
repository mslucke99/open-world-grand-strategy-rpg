class_name Afterwards extends Control
## Morning. Then the year goes by, one line of the Book after another. Then sixty years, and a hearth, and somebody old in a chair who has nearly finished. The words are in
## content/after.json. Any key turns the page.
static func path() -> String: return Saves.root + "-face.dat" # who is at the ford, next time
var pages: Array = []        # [[seconds, words, kind]]: "" said by the teller, "line" a line of the Book, "dark" an empty one, "voice" somebody in the room
var how := ""
var w: World
var at_ := 0
var _t := 0.0
var _in := 0.0
var _end := false
var _lamps: Array = []       # one on the hills for each night that somebody has given
static var _soft: GradientTexture2D

static func play(ui: Node, world: World, how_: String) -> void:
	var o := Afterwards.new()
	o.w = world
	o.how = how_
	o.pages = script_for(world, how_, G.hero.h)
	if DisplayServer.get_name() == "headless": return
	o.z_index = 49
	ui.add_child(o)
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	G.ui.close()
	o.get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Every page of it. Kept apart from the drawing, so that it can be read by a test.
static func script_for(world: World, how_: String, h: Dictionary) -> Array:
	var all: Dictionary = Content.file("after")
	var names := Story.names(world)
	names["you"] = h.get("name", "somebody")
	names["waits"] = String(h.get("waits", {}).get("who", "somebody"))
	var told: Array = Tale.rec(world).get("last", {}).get("told", [])
	names["told_it"] = "about %s" % ", and about ".join(told.slice(0, 2).map(func(d): return String(d.place))) if not told.is_empty() else "nothing much"
	var out := []
	var add := func(list: Array, where: String) -> void:
		for s in list: out.append([page_time(s), String(s).format(names), "voice" if String(s).begins_with("\"") else "", where])
	add.call(all.morning.get(how_, all.morning.any), "snow")
	if how_ in ["rota", "no", "land"]:
		add.call(all.year, "hills")
		var full := 0
		var empty := 0
		var dark := _shuffled(all.dark, world.s.seed)
		var nights := _shuffled(all.nights, world.s.seed + 1)
		for d in range(Book.LINES):
			var q := Book.on(world, d)
			if q.is_empty():
				if empty < 6 and posmod(hash([world.s.seed, d]), 4) == 0:
					empty += 1
					var s: String = "%s. Nobody. %s" % [Book.when(d), dark[empty % dark.size()]]
					out.append([page_time(s), s, "dark", "hills"])
			elif full < 12 and posmod(hash([world.s.seed, d]), maxi(Book.count(world) / 12, 1)) == 0:
				full += 1
				var s: String = "%s. %s. %s" % [Book.when(d), q.who, nights[full % nights.size()]]
				out.append([page_time(s), s, "line", "hills"])
	if h.has("waits"): add.call(all.waits, "snow")
	add.call(["Sixty years went by."], "hills")
	add.call(all.after[how_].sixty, "hills")
	if world.s.has("eleven"): add.call([String(Eleven.words().sixty).format({"hamlet": world.s.eleven.name})], "hills")
	add.call(all.after[how_].hearth, "hearth")
	if all.after[how_].get("door", true): add.call(all.door, "hearth")
	return out
static func _shuffled(list: Array, by: int) -> Array:
	var order := range(list.size())
	order.sort_custom(func(a, b): return hash([by, a]) < hash([by, b]))
	return order.map(func(i): return list[i])
static func page_time(s: String) -> float: return 1.6 + s.length() * 0.052

static func keep_face(h: Dictionary) -> void: # whoever sat down will be at the water when the next one comes to it
	var file := FileAccess.open(path(), FileAccess.WRITE)
	if file: file.store_var({"name": h.get("name", ""), "gear": h.get("gear", {}), "faction": G.world.nation(G.nation()).color})
static func old(a: Actor) -> void: # puts it on somebody
	var q := face()
	if q.is_empty(): return
	var armor: Dictionary = q.gear.get("armor", {})
	var cloth := Color(0.32, 0.34, 0.37).lerp(DB.COLORS.get(armor.get("theme", ""), Color(0.32, 0.34, 0.37)), 0.36 if armor.get("base", "") == "robe" else 0.16)
	var who := posmod(String(q.name).hash(), Models.SKINS.size())
	if is_instance_valid(a.model): a.model.free()
	a.model = Models.person("player", cloth, q.faction, "", who)
	a.add_child(a.model)
	Models.dress(a.model, "player", cloth, q.faction, armor.get("base", ""), who, q.gear.has("bow"), q.gear.has("charm"))
static func face() -> Dictionary:
	var file := FileAccess.open(path(), FileAccess.READ)
	if file == null or file.get_length() < 8: return {}
	var got: Variant = file.get_var()
	return got if got is Dictionary else {}

func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = w.s.seed
	var many := {"rota": 96, "sit": 5, "isaude": 60, "tam": 5, "crown": 0, "notyet": 5, "ash": 0, "sell": 96, "land": 48, "back": 96, "no": 60}
	for i in many.get(how, 0): _lamps.append([r.randf(), r.randi() % 3, r.randf() * TAU, i < Book.count(w) or how != "rota"])
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
func _process(dt: float) -> void:
	_in = minf(_in + dt / 2.5, 1.0)
	if not _end and _in >= 1.0:
		_t += dt
		if _t > pages[at_][0] + 0.7: _turn()
	queue_redraw()
func _turn() -> void:
	_t = 0.0
	at_ += 1
	if at_ >= pages.size(): _finish()
func _input(e: InputEvent) -> void:
	if _end or _in < 1.0 or not (e is InputEventKey or e is InputEventMouseButton) or not e.pressed or e.is_echo(): return
	accept_event()
	if e is InputEventKey and e.physical_keycode == KEY_ESCAPE: return _finish()
	if _t > 0.35: _turn()
func _finish() -> void: # it is the New Game button
	if _end: return
	_end = true
	at_ = pages.size()
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var b := func(s: String, work: Callable, sz: int) -> void:
		var x := Button.new()
		x.text = s
		x.flat = true
		x.focus_mode = Control.FOCUS_NONE
		x.add_theme_font_override("font", Ornament.serif())
		x.add_theme_font_size_override("font_size", sz)
		x.add_theme_color_override("font_color", Color("#f1e3bd"))
		x.pressed.connect(work)
		v.add_child(x)
	b.call("Your turn.", _again, 54)
	if how not in ["sit", "crown"]: b.call("Stay a little longer", _stay, 22)
func _stay() -> void: # it is still that morning, if you like
	get_tree().paused = false
	queue_free()
	if how == "notyet": Story.again(w)
	G.save_soon()
	if G.field: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _again() -> void:
	get_tree().paused = false
	if how == "notyet": Story.again(w)
	if how not in ["sit", "crown"]: G.save_game()
	queue_free()
	G.leave_for_new()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.010, 0.010, _in))
	if _in < 1.0: return
	match pages[at_][3] if at_ < pages.size() else "hearth":
		"hills": _hills(at_ < pages.size() and pages[at_][2] == "dark")
		"hearth": _hearth()
		_: _glow(Vector2(size.x * 0.5, 0.0), Vector2(size.x * 0.9, size.y * 0.5), Color(0.42, 0.47, 0.56, 0.30)) # snow light, from the top of a window
	if at_ >= pages.size(): return
	var q: Array = pages[at_]
	var a := minf(minf(_t * 2.4, (q[0] + 0.7 - _t) * 2.0), 1.0)
	var big := roundi((27 if q[2] != "line" and q[2] != "dark" else 24) * Prefs.words)
	var c := Color("#eddcc0")
	if q[2] == "line": c = Color("#d9c79a")
	elif q[2] == "dark": c = Color("#8b93a3")
	elif q[2] == "voice": c = Color("#f7f0df")
	var wide := minf(820.0, size.x - 80.0)
	var tall := Ornament.leaned(self, Vector2.ZERO, q[1], wide, big, Color.WHITE, false)
	Ornament.leaned(self, Vector2((size.x - wide) * 0.5, size.y * 0.36 - tall * 0.5), q[1], wide, big, Color(c, a))

func _glow(mid: Vector2, r: Vector2, c: Color) -> void:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 256
		_soft.height = 256
	draw_texture_rect(_soft, Rect2(mid - r, r * 2.0), false, c)
func _ridge(row: int, x: float) -> float: # how high the ground is there, on the nearest hill or the farthest
	var k: float = x * (3.1 - row * 0.6) + row * 2.3
	return size.y * (0.66 + row * 0.10 - (0.055 - row * 0.008) * (sin(k * 2.0) + 0.5 * sin(k * 5.3 + 1.0) + 0.25 * sin(k * 11.7)))
func _hills(dark: bool) -> void: # the country at night, and whoever is up
	var now := Time.get_ticks_msec() * 0.001
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([Color("#04060c"), Color("#04060c"), Color("#141b2b"), Color("#141b2b")]))
	var r := RandomNumberGenerator.new()
	r.seed = 96
	for i in 90: draw_circle(Vector2(r.randf() * size.x, r.randf() * size.y * 0.6), r.randf_range(0.6, 1.4), Color(0.8, 0.85, 1.0, r.randf_range(0.15, 0.5) * (0.8 + 0.2 * sin(now * 2.0 + i))))
	for row in 3:
		var pts := PackedVector2Array()
		for i in 65: pts.append(Vector2(size.x * i / 64.0, _ridge(row, i / 64.0)))
		pts.append(size)
		pts.append(Vector2(0, size.y))
		draw_colored_polygon(pts, [Color("#0f1625"), Color("#0a0f1b"), Color("#060a12")][row])
		for q in _lamps: if q[1] == row and q[3]:
			var p := Vector2(q[0] * size.x, _ridge(row, q[0]) + 5.0 + row * 5.0)
			var k: float = (0.8 + 0.2 * sin(now * 5.0 + q[2])) * (0.35 if dark else 1.0)
			_glow(p, Vector2.ONE * (13.0 + row * 7.0), Color(1.0, 0.62, 0.26, 0.5 * k))
			draw_circle(p, 1.3 + row * 0.6, Color(1.0, 0.86, 0.6, k))
func _hearth() -> void: # a fire, a chair on either side of it, and somebody old in one of them
	var now := Time.get_ticks_msec() * 0.001
	var o := Vector2(size.x * 0.5, size.y * 0.93)
	var u := size.y / 720.0
	var cold: bool = how in ["ash", "crown"]
	var k := 0.8 + 0.12 * sin(now * 7.3) * sin(now * 3.1)
	if cold: _glow(o + Vector2(0, -120) * u, Vector2(620, 330) * u, Color(0.20, 0.27, 0.40, 0.42))
	else:
		_glow(o, Vector2(760, 420) * u, Color(0.85, 0.34, 0.10, 0.42 * k))
		_glow(o + Vector2(0, -20) * u, Vector2(210, 150) * u, Color(1.0, 0.62, 0.22, 0.7 * k))
		for i in 5:
			var x := (i - 2) * 26.0 * u
			var h := (92.0 - absf(i - 2) * 20.0) * u * (0.82 + 0.26 * sin(now * (5.0 + i) + i * 2.1))
			var lean := sin(now * 3.0 + i) * 9.0 * u
			draw_colored_polygon(PackedVector2Array([o + Vector2(x - 17 * u, 0), o + Vector2(x - 12 * u, -h * 0.42), o + Vector2(x + lean, -h), o + Vector2(x + 13 * u, -h * 0.38), o + Vector2(x + 17 * u, 0)]), Color(1.0, 0.66 + 0.07 * (i % 2), 0.28, 0.85))
		for i in 3: draw_line(o + Vector2(-70 + i * 12, 4 - i * 9) * u, o + Vector2(66 - i * 9, 8 - i * 11) * u, Color("#1c0f08"), 15.0 * u)
	draw_rect(Rect2(0, o.y + 8 * u, size.x, size.y), Color("#0b0706"))
	for s: float in [-1.0, 1.0]:
		if cold and s > 0.0: continue
		var c := o + Vector2(s * 285.0, 8.0) * u
		var ink := Color("#070504")
		var rim := Color(0.95, 0.52, 0.22, 0.55 * k) if not cold else Color(0.5, 0.6, 0.8, 0.35)
		var back := PackedVector2Array([c + Vector2(s * 66, 0) * u, c + Vector2(s * 84, -212) * u, c + Vector2(s * 58, -224) * u, c + Vector2(s * 36, -92) * u, c + Vector2(-s * 44, -88) * u, c + Vector2(-s * 46, 0) * u, c + Vector2(-s * 34, 0) * u, c + Vector2(-s * 32, -66) * u, c + Vector2(s * 48, -66) * u, c + Vector2(s * 54, 0) * u])
		draw_colored_polygon(back, ink)
		draw_polyline(PackedVector2Array([c + Vector2(s * 58, -224) * u, c + Vector2(s * 36, -92) * u, c + Vector2(-s * 44, -88) * u, c + Vector2(-s * 46, 0) * u]), rim, 1.6 * u, true)
		if s > 0.0: continue # that one is yours
		var lap := PackedVector2Array([c + Vector2(s * 38, -90) * u, c + Vector2(s * 50, -168) * u, c + Vector2(s * 34, -190) * u, c + Vector2(s * 8, -186) * u, c + Vector2(-s * 6, -160) * u, c + Vector2(-s * 6, -122) * u, c + Vector2(-s * 56, -112) * u, c + Vector2(-s * 70, -96) * u, c + Vector2(-s * 74, -6) * u, c + Vector2(-s * 98, 0) * u, c + Vector2(-s * 52, 0) * u, c + Vector2(-s * 48, -86) * u])
		draw_colored_polygon(lap, ink)
		var nod := sin(now * 0.7) * 1.6
		draw_circle(c + Vector2(s * 20, -212 + nod) * u, 23.0 * u, ink)
		draw_arc(c + Vector2(s * 20, -212 + nod) * u, 23.0 * u, -0.9, 1.0, 12, rim, 1.8 * u, true)
		draw_polyline(PackedVector2Array([c + Vector2(s * 8, -186) * u, c + Vector2(-s * 6, -160) * u, c + Vector2(-s * 6, -122) * u, c + Vector2(-s * 56, -112) * u, c + Vector2(-s * 70, -96) * u, c + Vector2(-s * 74, -6) * u]), rim, 1.8 * u, true)
