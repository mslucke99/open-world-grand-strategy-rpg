class_name Bedtime extends Control
## Going to bed, and getting up again. When you leave, whoever has first watch says so, and that is all. When you come back you are told where you were, in three
## sentences. The words are in content/lines: bed, before_where, before_did, before_next.
const HOLD := 2.6
var lines := []           # [text, size, colour]
var _t := 0.0
var _then := Callable()
var _long := HOLD
var _over := false        # drawn over the country, and not over the dark

# ---------------------------------------------------------------- what is true tonight
static func next(w: World, h: Dictionary) -> Dictionary: # {next, and names}: the one thing that is waiting
	if Shore.here(w): return {}
	var at: Vector2 = h.get("pos", w.s.get("fire", Vector2.ZERO))
	if not Callers.due(w, h).is_empty(): return {"next": "caller"}
	for m in h.get("retinue", []): if m.get("hp", 1.0) < 0.4: return {"next": "hurt", "mate": m.name.split(" ")[0]}
	for f in Callers.taken(w):
		var c := Callers.lead(w, f)
		if c.is_empty(): continue
		return {"next": "destiny" if Fate.at_least(f, "named") else "omen", "story": Fate.ALL[f.id].name, "who": Callers.whom(w, c).split(",")[0] if c.has("pid") else Callers.whom(w, c)}
	for b in w.s.battles: if b.pos.distance_to(at) < w.far(900.0): return {"next": "battle", "there": w.s.setts[b.sett].name if b.get("sett", -1) >= 0 else w.nearest_sett(b.pos).name}
	for c in h.get("contracts", []): return {"next": "contract", "job": c.text.left(1).to_lower() + c.text.substr(1)}
	return {}

static func facts(w: World, h: Dictionary) -> Dictionary: # {facts, names}
	var at: Vector2 = h.get("pos", Vector2.ZERO)
	var t := w.nearest_sett(at)
	var hour := fmod(w.s.hour, 24.0)
	var some: Array = h.get("retinue", []).filter(func(m): return not m.has("away") and not m.has("until"))
	var last: Array = h.get("deeds", [])
	var on := next(w, h)
	var out := {
		"in": "town" if at.distance_to(t.pos) < World.radius(t) else "road" if w.land.built() and w.land.has_road(at.x, at.y) else "open",
		"light": "night" if hour < 5.0 or hour >= 21.0 else "morning" if hour < 10.0 else "evening" if hour >= 17.0 else "day",
		"wet": w.logistics.weather() in [1, 3], "season": Country.season(w), "alone": some.is_empty(), "war": t.battle >= 0 and at.distance_to(t.pos) < World.radius(t) * 1.5,
		"next": on.get("next", ""), "did": last.back().kind if not last.is_empty() and w.s.hour - last.back().h < 24.0 * 4.0 else ""}
	return {"facts": out, "names": {"place": t.name, "mate": some[0].name.split(" ")[0] if not some.is_empty() else "Somebody", "at": last.back().place if not last.is_empty() else t.name}.merged(on, true)}

static func before(w: World, h: Dictionary) -> Array: # three sentences
	var q := facts(w, h)
	return ["before_where", "before_did", "before_next"].map(func(k): return Lines.say(w, k, q.facts, q.names, _dice())).filter(func(s): return s != "")

static func watcher(h: Dictionary) -> String: # whoever is up
	var some: Array = h.get("retinue", []).filter(func(m): return not m.has("away") and not m.has("until") and m.get("hp", 1.0) >= 0.4)
	some.sort_custom(func(a, b): return a.get("heart", 0.6) > b.get("heart", 0.6))
	return some[0].name.split(" ")[0] if not some.is_empty() else ""

static func good_night(w: World, h: Dictionary) -> Array: # {who, and the second thing they say}
	var q := facts(w, h)
	return [watcher(h), Lines.say(w, "bed", q.facts, q.names, _dice())]
static func _dice() -> RandomNumberGenerator: # none of this may move the dice that the war is thrown with
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r

# ---------------------------------------------------------------- on the screen
static func leave(ui: Node, said: Array, then: Callable) -> void:
	if DisplayServer.get_name() == "headless": return then.call()
	var c := Bedtime.new()
	c._then = then
	var warm := Color(0.96, 0.84, 0.60)
	c.lines = [["\"I have the watch. Go to bed.\"", 0.050, warm]]
	if said[1] != "": c.lines.append(["\"%s\"" % said[1], 0.026, Color(0.80, 0.72, 0.58)])
	c.lines.append([said[0] if said[0] != "" else "Nobody is there. But somebody said it.", 0.020, Color(0.62, 0.55, 0.45)])
	_put(ui, c)
static func recall(ui: Node, said: Array) -> void:
	if DisplayServer.get_name() == "headless" or said.is_empty(): return
	var c := Bedtime.new()
	c._over = true
	c._long = 3.0 + " ".join(said).length() * 0.045 # as long as it takes to read
	for s in said: c.lines.append([s, 0.027, Color(0.96, 0.90, 0.78)])
	_put(ui, c)
static func _put(ui: Node, c: Bedtime) -> void:
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	c.z_index = 60
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE if c._over else Control.MOUSE_FILTER_STOP
	ui.add_child(c)

func _input(e: InputEvent) -> void: # nobody has to wait for it
	if e.is_pressed() and not e.is_echo() and _t > 0.4 and (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton): _t = maxf(_t, _long - 0.35)

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()
	if _t < _long: return
	if _then.is_valid():
		var go := _then
		_then = Callable()
		go.call()
	queue_free()

func _draw() -> void:
	var up := smoothstep(0.0, 0.7, _t)
	var out := smoothstep(0.0, 0.5, _long - _t)
	var serif := Ornament.serif()
	if _over:
		var a := up * out
		var tall := size.y * (0.10 + 0.045 * lines.size())
		for i in 12: draw_rect(Rect2(0, size.y * 0.30 + tall * i / 12.0, size.x, tall / 12.0 + 1.0), Color(0.05, 0.04, 0.03, a * 0.66 * sin(PI * (i + 0.5) / 12.0)))
		for i in lines.size(): _line(serif, lines[i], size.y * (0.365 + i * 0.047), a * smoothstep(0.0, 0.8, _t - i * 0.9))
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.030, 0.034, up))
	var fire := Vector2(size.x * 0.5, size.y * 0.70)
	var flick := 1.0 + sin(_t * 9.0) * 0.03 + sin(_t * 23.0) * 0.02
	for i in 9: draw_circle(fire, size.y * (0.34 - i * 0.036) * flick, Color(0.85, 0.42, 0.12, 0.020 * up * out))
	for i in 3: # the last of it
		var f := fire + Vector2((i - 1) * size.y * 0.018, 0)
		var high: float = size.y * [0.030, 0.048, 0.026][i] * flick
		draw_colored_polygon(PackedVector2Array([f + Vector2(-size.y * 0.010, 0), f + Vector2(0, -high), f + Vector2(size.y * 0.010, 0)]), Color(0.98, 0.62 + i * 0.06, 0.22, up * out))
	for i in 2: draw_line(fire + Vector2(-size.y * 0.034, size.y * (0.010 - i * 0.012)), fire + Vector2(size.y * 0.034, size.y * (-0.002 + i * 0.012)), Color(0.20, 0.12, 0.08, up * out), size.y * 0.009)
	var y := size.y * 0.40
	for i in lines.size():
		_line(serif, lines[i], y, out * smoothstep(0.0, 0.6, _t - 0.25 - i * 0.55))
		y += size.y * [0.062, 0.050, 0.05][mini(i, 2)]

func _line(f: Font, l: Array, y: float, a: float) -> void:
	var big := int(size.y * l[1])
	draw_string_outline(f, Vector2(0, y), l[0], HORIZONTAL_ALIGNMENT_CENTER, size.x, big, 6, Color(0, 0, 0, 0.7 * a))
	draw_string(f, Vector2(0, y), l[0], HORIZONTAL_ALIGNMENT_CENTER, size.x, big, Color(l[2], a))
