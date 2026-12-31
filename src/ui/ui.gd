extends CanvasLayer
## All menus. Panels are rebuilt from scratch by a builder function, so they always show current state.
signal opened                # a panel, for the playtest recorder; so are the next two
signal picked(button: Button)
signal closing
var hud: Hud
var lockpick: LockPick
var panel: PanelContainer
var body: VBoxContainer
var builder := Callable()
var marker := Vector2.INF
var track_convoy := -1
var _convoy_id := -1
var _operation := {}
var map_dirty := false
var _title: Control
var _tab := ""
var _sel_sid := -1
var _map_mode := 0
var ng := {"seed": 0, "size": 0, "nation": 0, "diff": 1, "bg": "knight", "name": "Wayfarer", "realms": 10}
var _preview: World
var _runs := []              # every playthrough there is, the one played last first
var _sure := ""              # what has been pressed once, and has to be pressed again

const KEYS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "sprint": KEY_SHIFT, "jump": KEY_SPACE, "dodge": KEY_Q, "swap": KEY_X, "horse": KEY_H, "walk": KEY_Z, "arrow": KEY_T, "loadout": KEY_V, "raid": KEY_R,
	"heal_potion": KEY_F, "mana_potion": KEY_G, "interact": KEY_E, "slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3, "slot4": KEY_4, "slot5": KEY_5, "slot6": KEY_6,
	"speak": KEY_Y, "word": KEY_U, "look": KEY_ALT, "orders": KEY_TAB, "company": KEY_N, "map": KEY_M, "character": KEY_C, "inventory": KEY_I, "realm": KEY_B, "journal": KEY_J, "help": KEY_F1, "quicksave": KEY_F5}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in KEYS:
		InputMap.add_action(k)
		var e := InputEventKey.new()
		e.physical_keycode = KEYS[k]
		InputMap.action_add_event(k, e)
	for m in [["attack", MOUSE_BUTTON_LEFT], ["block", MOUSE_BUTTON_RIGHT]]:
		InputMap.add_action(m[0])
		var e := InputEventMouseButton.new()
		e.button_index = m[1]
		InputMap.action_add_event(m[0], e)
	var th := _theme()
	hud = Hud.new()
	hud.ui = self
	hud.theme = th
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	add_child(Speech.new())
	lockpick = LockPick.new()
	add_child(lockpick)
	panel = PanelContainer.new()
	panel.theme = th
	panel.visible = false
	panel.draw.connect(func(): Ornament.frame(panel, Rect2(Vector2.ZERO, panel.size)))
	add_child(panel)
	G.toast.connect(hud.add_toast)

func _theme() -> Theme:
	var t := Theme.new()
	var box := func(c: Color, border: Color, m := 8.0) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.border_color = border
		s.set_border_width_all(1)
		s.set_corner_radius_all(3)
		s.set_content_margin_all(m)
		return s
	var edge := Color(0.55, 0.45, 0.28)
	var board: StyleBoxFlat = box.call(Color(0.095, 0.082, 0.072, 0.975), edge, 24.0)
	board.shadow_color = Color(0, 0, 0, 0.55)
	board.shadow_size = 22
	board.set_border_width_all(2)
	t.set_stylebox("panel", "PanelContainer", board)
	var bar_: StyleBoxFlat = box.call(Color(0.42, 0.34, 0.20), Color(0.42, 0.34, 0.20), 3.0)
	t.set_stylebox("grabber", "VScrollBar", bar_)
	t.set_stylebox("grabber_highlight", "VScrollBar", bar_)
	t.set_stylebox("scroll", "VScrollBar", box.call(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 3.0))
	t.set_stylebox("normal", "LineEdit", box.call(Color(0.06, 0.05, 0.045), edge.darkened(0.3)))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.95, 0.80))
	t.set_stylebox("normal", "Button", box.call(Color(0.2, 0.17, 0.14), edge.darkened(0.3)))
	t.set_stylebox("hover", "Button", box.call(Color(0.32, 0.26, 0.18), edge.lightened(0.2)))
	t.set_stylebox("pressed", "Button", box.call(Color(0.42, 0.33, 0.18), Color.GOLD))
	t.set_stylebox("disabled", "Button", box.call(Color(0.13, 0.12, 0.11), Color(0.25, 0.22, 0.2)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.92, 0.87, 0.75))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.47, 0.42))
	t.set_color("default_color", "RichTextLabel", Color(0.88, 0.85, 0.78))
	t.default_font_size = 15
	return t

# ---------------------------------------------------------------- input
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.alt_pressed and e.physical_keycode == KEY_ENTER:
		Prefs.fill(not Prefs.full)
		if panel.visible and builder == _settings_panel: refresh()
		get_viewport().set_input_as_handled()
		return
	if G.field == null: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		G.field.player.look(e.relative)
		return
	if lockpick.visible and not panel.visible:
		if lockpick.input(e): get_viewport().set_input_as_handled()
		return
	if not e is InputEventKey or not e.pressed or e.echo: return
	if e.physical_keycode == KEY_ESCAPE:
		if panel.visible and builder in [_law_panel, _cell_panel, _duel_panel, _caught_panel]: pass # these want an answer
		elif panel.visible: close()
		else: open(pause_panel, Vector2(420, 480))
		get_viewport().set_input_as_handled()
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit: return
	var opens := {"map": open_map, "character": open_character, "inventory": open_inventory, "realm": open_realm, "journal": open_journal, "company": open_company, "help": open_help}
	for a in opens:
		if e.is_action_pressed(a):
			if panel.visible and _tab == a: close()
			else:
				opens[a].call()
				_tab = a
			return
	if panel.visible: return
	if not G.field.talk.options.is_empty() and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9:
		G.field.talk.pick(e.physical_keycode - KEY_1)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("interact"): hud.interact()
	elif e.is_action_pressed("quicksave"): G.say("Saved" if G.save_game(true, "quick") else "You cannot save here", Color.KHAKI)
	elif e.physical_keycode == KEY_K:
		var blocker := G.camp_blocker()
		if blocker == "": open(_field_camp_panel, Vector2(470, 320))
		else: G.say(blocker, Color.KHAKI)
	else:
		for a in KEYS:
			if a in ["forward", "back", "left", "right", "sprint", "interact", "quicksave"] or opens.has(a): continue
			if e.is_action_pressed(a): G.field.player.on_action(a)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and G.field and not panel.visible and not "--play" in " ".join(OS.get_cmdline_user_args()) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: open(pause_panel, Vector2(420, 480))
	if what == NOTIFICATION_WM_CLOSE_REQUEST and G.field: G.save_and_leave()

func start_play() -> void:
	track_convoy = -1
	_operation = {}
	_sel_sid = -1
	_mv_state = []
	if _title:
		_title.queue_free()
		_title = null
	close()
	if G.hero.h.has("cell"): call_deferred("open_cell")

func open(b: Callable, size_ := Vector2(1100, 760)) -> void:
	_tab = ""
	builder = b
	panel.custom_minimum_size = size_
	panel.visible = true
	get_tree().paused = G.field != null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()
	opened.emit()

func refresh() -> void:
	var old: float = 0.0
	if body:
		for c in body.get_children():
			if c is ScrollContainer: old = c.scroll_vertical
	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	panel.add_child(body)
	builder.call()
	_settle()
	for c in body.get_children():
		if c is ScrollContainer: c.set_deferred("scroll_vertical", int(old))

func _settle() -> void:
	var vp := get_viewport().get_visible_rect().size
	panel.position = ((vp - panel.custom_minimum_size) / 2.0).max(Vector2(8, 8))
	if _title and G.field == null and builder == _title_panel: panel.position.x = maxf(vp.x * 0.055, 8.0) # beside the picture, not over it
	for i in 3:
		panel.reset_size()
		await get_tree().process_frame

func close() -> void:
	if G.world and G.world.s.winner >= 0: G.world.s["epilogue"] = true # the world goes on after the peace
	if panel.visible: closing.emit()
	panel.visible = false
	_tab = ""
	get_tree().paused = false
	if G.field: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- widgets
func text(s: String, parent: Node = null, size_ := 15) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.text = s
	l.add_theme_font_size_override("normal_font_size", size_)
	l.add_theme_font_size_override("bold_font_size", size_)
	l.size.x = maxf(panel.custom_minimum_size.x - 80.0, 120.0) # near enough the width it will have, or it is measured one letter to a line and the page is too tall for a moment
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else body).add_child(l)
	return l
func head(s: String, parent: Node = null) -> void: text("[color=#e8c873]%s[/color]" % s, parent, 24).add_theme_font_override("normal_font", Ornament.serif())
func button(s: String, f: Callable, parent: Node = null, off := false, stay := true) -> Button:
	var b := Button.new()
	b.text = s
	b.disabled = off
	b.focus_mode = Control.FOCUS_NONE
	if builder == _title_panel:
		b.add_theme_font_override("font", Ornament.serif())
		b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func():
		Sfx.play("click")
		picked.emit(b)
		f.call()
		if stay and panel.visible: refresh())
	(parent if parent else body).add_child(b)
	return b
func row(parent: Node = null) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	(parent if parent else body).add_child(h)
	return h
func scroll(parent: Node = null) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	(parent if parent else body).add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	s.add_child(v)
	return v
func col(s: String, c: Color) -> String: return "[color=#%s]%s[/color]" % [c.to_html(false), s]
func skill(k: String) -> String: return col(DB.SKILL_NAMES[k], DB.COLORS[k])
func stars(v: float) -> String: return col("*".repeat(clampi(roundi(v * 5.0), 0, 5)) + " ", Color.GOLD) if v > 0.1 else ""

# ---------------------------------------------------------------- title and new game
func show_title() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _title == null:
		_title = ColorRect.new()
		_title.color = Color(0.09, 0.1, 0.13)
		if DisplayServer.get_name() != "headless" and G.field == null: # the hill, the rider and the town
			_title.color = Color(0, 0, 0, 0)
			_title.add_child(Overture.new())
			_title.draw.connect(func():
				var s := _title.size
				var shade := Color(0.05, 0.035, 0.03, 0.66)
				_title.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x * 0.5, 0), Vector2(s.x * 0.5, s.y), Vector2(0, s.y)]), PackedColorArray([shade, Color(shade, 0.0), Color(shade, 0.0), shade])))
		_title.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_title)
		move_child(_title, 0)
	hud.toasts.clear() # what the last game had to say
	hud._said.clear()
	_runs = Saves.runs()
	open(_title_panel, Vector2(540, 420))
func _title_panel() -> void:
	var name_ := text("[center][color=#f0d28a]The Tenth Chair[/color][/center]", null, 54)
	name_.add_theme_font_override("normal_font", Ornament.serif())
	var line := Control.new()
	line.custom_minimum_size = Vector2(0, 14)
	line.draw.connect(func() -> void: Ornament.rule(line, Vector2(30, 6), Vector2(line.size.x - 30, 6)))
	body.add_child(line)
	var rhyme := text("[center]%s[/center]" % col("Ten at the table, nine in the stone:\nkeep the chair warm till the captain comes home.", Color(0.86, 0.80, 0.66)), null, 17)
	rhyme.add_theme_font_override("normal_font", Ornament.serif())
	var road := func(): button("Market to Highland", func(): Curtain.over(self, "Market to Highland", G.start_regional_route), null, false, false)
	if _runs.is_empty():
		text("[center]%s[/center]" % col("New here? Begin with Market to Highland: a horse, one road, and the war on both sides of it.", Color("#f0d28a")))
		road.call()
	else:
		var q: Dictionary = _runs[0]
		var last: Dictionary = q.saves[q.last]
		button("\"I have the watch.\"", func(): _reload(last.story if last.story != "" else "Back to the war", q.own, q.last, true), null, false, false)
		text("[center]%s[/center]" % col("Go on with %s\n%s" % [Saves.whose(last), Saves.line(last)], Color(0.72, 0.68, 0.58)), null, 13)
	button("New Game", new_page, null, false, false)
	if not _runs.is_empty():
		road.call()
		button("Load Game", open_runs, null, false, false)
	button("Settings", open_settings, null, false, false)
	button("Controls", func(): open(help_panel, Vector2(900, 700)), null, false, false)
	button("Thanks", func(): open(_thanks_panel, Vector2(820, 700)), null, false, false)
	button("Quit", func(): get_tree().quit(), null, false, false)
	text("[center]%s[/center]" % col("Version %s%s" % [ProjectSettings.get_setting("application/config/version", ""), ".   F9 keeps a note when something goes wrong" if Prefs.notes else ""], Color(0.72, 0.68, 0.58)), null, 13)

func _thanks_panel() -> void: # whom we learned it from
	head("Thanks")
	var v := scroll()
	for q in Content.file("credits").parts:
		head(q.head, v)
		if q.text != "": text(col(q.text, Color.WHEAT), v, 14)
		for r in q.rows: text("%s  %s" % [r[0], col(r[1], Color.GRAY)], v, 14)
	text(col(Engine.get_license_text(), Color.GRAY), v, 11)
	button("Back", func(): open(_title_panel, Vector2(540, 420)), null, false, false)

func new_page() -> void:
	ng.seed = randi() % 100000
	_preview = null
	open(_new_panel, Vector2(1180, 800))
func _reload(words: String, own: String, kind: String, told := false) -> void:
	Curtain.over(self, words, func():
		G.SAVE = own
		if not G.load_game(kind): G.say("The save could not be read", Color.TOMATO)
		elif told: Bedtime.recall(self, Bedtime.before(G.world, G.hero.h)))

func open_runs() -> void: # every playthrough, from the title
	_sure = ""
	open(_runs_panel, Vector2(900, 720))
func _runs_panel() -> void:
	head("Load a game")
	var v := scroll()
	if _runs.is_empty(): text("Nothing is saved.", v)
	for q in _runs:
		if q != _runs[0]: v.add_child(HSeparator.new())
		var r := row(v)
		head(Saves.whose(q.saves[q.last]), r)
		button("Throw away" if _sure != q.own else "Throw all of it away?", func(): _twice(q.own, func():
			if not Saves.bin(q.own): G.say("It could not be thrown away", Color.TOMATO)
			_runs = Saves.runs()), r)
		_slots(q, v)
	text("What you throw away goes to the recycle bin.", null, 13)
	button("Back", show_title, null, false, false)

func open_saves() -> void: # the playthrough you are in, from the pause menu
	G.finish_saving()
	_sure = ""
	open(_saves_panel, Vector2(900, 480))
func _saves_panel() -> void:
	head("Save or load")
	_slots(Saves.run(G.SAVE), body)
	if not G.can_save(): text(col("You cannot save in a battle or underground.", Color.SALMON))
	text("The automatic save is made every few minutes, when you rest and when you leave. F5 makes the quick one. The slots are yours.", null, 13)
	button("Back", func(): open(pause_panel, Vector2(420, 480)), null, false, false)

func _slots(q: Dictionary, v: Node) -> void:
	for k in Saves.KINDS:
		var a: Dictionary = q.saves.get(k, {})
		var yours: bool = G.field != null and k in Saves.SLOTS
		if a.is_empty() and not yours: continue
		var r := row(v)
		text("%s\n%s" % [col(Saves.KINDS[k], Color("#f0d28a")), "Empty" if a.is_empty() else Saves.line(a)], r)
		if yours: button("Save here" if a.is_empty() else "Save over it" if _sure != k else "Really save over it?", func(): _twice("" if a.is_empty() else k, func():
			G.say("Saved in %s" % Saves.KINDS[k].to_lower() if G.save_game(true, k) else "Could not save", Color.KHAKI)), r, not G.can_save())
		if not a.is_empty(): button("Load", func(): _reload("Back to day %d" % [int(a.hour / 24.0) + 1], q.own, k), r, false, false)

func _twice(what: String, f: Callable) -> void: # a button that takes something away has to be pressed again
	if what != "" and _sure != what:
		_sure = what
		return
	_sure = ""
	f.call()

func _new_panel() -> void:
	head("A new war")
	if not ng.get("realms", 0) in World.choices_of(ng.size): ng["realms"] = World.choices_of(ng.size).back()
	if _preview == null or _preview.s.seed != ng.seed or _preview.s.size != ng.size or _preview.get_meta("realms", 0) != ng.realms:
		_preview = World.create(ng.seed, 0, 1, true, ng.realms, ng.size)
		_preview.set_meta("realms", ng.realms)
	ng.nation = mini(ng.nation, _preview.s.nations.size() - 1)
	var r := row()
	text("Name", r).custom_minimum_size.x = 60
	var le := LineEdit.new()
	le.text = ng.name
	le.custom_minimum_size.x = 220
	le.text_changed.connect(func(s): ng.name = s)
	r.add_child(le)
	text("World seed", r).custom_minimum_size.x = 90
	var se := LineEdit.new()
	se.text = str(ng.seed)
	se.custom_minimum_size.x = 120
	se.text_submitted.connect(func(s):
		ng.seed = absi(int(s))
		refresh())
	r.add_child(se)
	button("Reroll world", func(): ng.seed = randi() % 100000, r)
	var v := scroll()
	head("Difficulty", v)
	var dr := row(v)
	for i in 4: _pick(dr, DB.DIFFS[i].name, ng.diff == i, func(): ng.diff = i)
	text(DB.DIFFS[ng.diff].desc, v)
	head("The land", v)
	var zr := row(v)
	for i in Land.SIZES.size(): _pick(zr, Land.SIZES[i].name, ng.size == i, func(): ng.size = i)
	text("%.0f by %.0f km, %d places to hold, %d realms. %s" % [Land.SIZES[ng.size].hx / 500.0, Land.SIZES[ng.size].hz / 500.0, _preview.s.setts.size(), _preview.s.nations.size(), ["A brisk war: neighbours lie a minute's ride apart, and a day passes in ten.", "Two realms on a wide march. A long ride between places, and a day lasts half an hour.", "The full country. A long ride between places, and a day lasts half an hour."][ng.size]], v)
	head("Who holds it", v)
	var kr := row(v)
	for n in World.choices_of(ng.size): _pick(kr, {2: "Two realms", 3: "Three realms", 4: "Four realms", 6: "Six realms", 10: "All ten realms"}[n], ng.realms == n, func(): ng.realms = n)
	text("Equals, and all of them at war with each other from the first day to the last." if not Crowns.on(_preview) else "Large ones and small ones, most of them at peace on most days. Wars begin, and stop, and somebody new comes in. None of the small ones will ever win. They would be horrified.", v, 13)
	head("Where it begins", v)
	var fr := row(v)
	var start: String = ng.get("start", "ford")
	for k in [["ford", "Before dawn, at a ford"], ["", "In the war, a week old"], ["fair", "At the fair, on the last day of peace"], ["breach", "On a hill, above a siege"], ["dispatch", "At a beacon, with one horse left"], ["any", "Surprise me"]]: _pick(fr, k[1], start == k[0], func(): ng["start"] = k[0])
	if start == "breach": text("About twenty minutes. A town of yours is under siege, its Steward is missing, and five people on a hill have to send somebody to the council. What you do that day decides whether it is you. You can leave them to it at any time from the pause menu.", v, 13)
	elif start == "dispatch": text("About fifteen minutes. You begin as the realm's Marshal, on a hill that cannot be held, and choose what goes on the last horse. You will not survive it. After that you are the one on the horse, with the name and the trade you chose here.", v, 13)
	elif start == "any": text("The seed decides: in the war, at the fair, on the hill, or at the beacon.", v, 13)
	if start == "ford": text("The beginning. A river, a fair, and two pens that somebody has to hold at noon. You choose a side later, when somebody asks.", v, 13)
	if start == "fair": text("About twenty minutes: a fair, the first battle and the morning after. You choose your side when it is over, and can skip to that morning at any time from the pause menu.", v, 13)
	if start != "ford": head("Your side" if start != "fair" else "Whose town the fair is in", v)
	var nr: Container = row(v) if not Crowns.on(_preview) else GridContainer.new()
	if nr is GridContainer:
		nr.columns = 2
		nr.add_theme_constant_override("h_separation", 10)
		v.add_child(nr)
	for n in _preview.s.nations if start != "ford" else []:
		var bx := VBoxContainer.new()
		bx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nr.add_child(bx)
		_pick(bx, n.name, ng.nation == n.id, func(): ng.nation = n.id)
		var b := _preview.boons(n.id)
		var th: Array = DB.SKILLS.duplicate()
		th.sort_custom(func(x, y): return b.themes.get(x, 0) > b.themes.get(y, 0))
		var s := "Strongest traditions: " + ", ".join(th.slice(0, 4).map(func(k): return "%s (%d%% of the world's)" % [skill(k), b.wards[k] * 100]))
		if n.has("kind"): s = "%s\n%s %s\nStrong in %s." % [col("Who has to stay up tonight? " + Crowns.about(_preview, n.id).answer, Color.WHEAT), _size(_preview, n.id), Crowns.about(_preview, n.id).pledge, ", ".join(th.slice(0, 3).map(func(k): return skill(k)))]
		for e in b.list:
			if e.tier == "province": s += "\n" + col(e.name, Color.AQUAMARINE)
		text(s, bx, 13)
	head("Who is waiting for you to come home?", v)
	var wr := row(v)
	for k in Library.WAITS: _pick(wr, Library.WAITS[k][0], ng.get("waits", "nobody") == k, func(): ng["waits"] = k)
	text(Library.WAITS[ng.get("waits", "nobody")][1], v, 13)
	head("Who you were before the war", v)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	v.add_child(g)
	for k in DB.BACKGROUNDS:
		var bg: Dictionary = DB.BACKGROUNDS[k]
		var bx := VBoxContainer.new()
		bx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(bx)
		_pick(bx, bg.name, ng.bg == k, func(): ng.bg = k)
		var sk := {}
		for q in DB.SKILLS: sk[q] = bg.skills.get(q, 5)
		var mine := Boons.fit(_preview.boons(ng.nation).mods, sk)
		var theirs: float = _preview.s.nations.filter(func(n): return n.id != ng.nation).map(func(n): return Boons.fit(_preview.boons(n.id).mods, sk)).max()
		var note := col("This side's land suits you", Color.LIGHT_GREEN) if mine > theirs * 1.15 else (col("A rival holds the land you need: a harder road", Color.SALMON) if theirs > mine * 1.15 else col("An even footing on any side", Color.KHAKI))
		text("%s\n%s\n%s" % [bg.desc, ", ".join(bg.skills.keys().map(func(q): return "%s %d" % [skill(q), bg.skills[q]])), note], bx, 13)
	var br := row()
	button("Back", show_title, br, false, false)
	var go := button("Begin", func(): Curtain.over(self, "" if start == "ford" else "The last day of peace" if start == "fair" else "Somebody has to go" if start == "breach" else "One horse" if start == "dispatch" else _preview.nation(ng.nation).name, func():
		G.SAVE = Saves.fresh()
		G.new_game(ng.seed, ng.nation, ng.diff, ng.bg, ng.name if ng.name.strip_edges() != "" else "Wayfarer", false, ng.size, start, ng.realms)
		Library.wait_for(G.world, G.hero.h, ng.get("waits", "nobody"))), br, false, false)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _size(w: World, nat: int) -> String:
	var c: int = w.s.counties.filter(func(q): return w.s.setts[q.seat].owner == nat).size()
	var a: int = w.s.armies.filter(func(q): return q.nation == nat and not q.get("patrol", false)).size()
	return "%s, %s." % ["No county of its own" if c == 0 else "%s %s" % [Companies.count(c, true), "county" if c == 1 else "counties"], "no hosts" if a == 0 else "%s %s" % [Companies.count(a, true).to_lower(), "host" if a == 1 else "hosts"]]

## Everything that anybody could tell you about a realm. It is said the way people say it, and the numbers come last.
func open_crown(nat: int, back := Callable()) -> void: open(_crown_panel.bind(nat, back), Vector2(820, 720))
func _crown_panel(nat: int, back: Callable) -> void:
	var w: World = G.world
	var n := w.nation(nat)
	var q := Crowns.about(w, nat)
	var v := scroll()
	text(col(n.name, n.color.lightened(0.35)), v, 30)
	text("%s, %s." % [col(q.leader, Color.WHEAT), q.who], v)
	if n.has("fallen"): text(col("It fell on day %d. %s" % [int(n.fallen / 24) + 1, q.lost], Color.SALMON), v)
	head("Who has to stay up tonight?", v)
	text("%s\n%s %s" % [col(q.answer, Color("#f0d28a")), q.good, q.bad], v)
	head("The law", v)
	text(q.law, v)
	head("Who argues about it", v)
	for p in q.parties: text("%s %s." % [col(p[0], Color.WHEAT), p[1]], v)
	head("If you pledge to them", v)
	text(q.pledge, v)
	text("Proud of: %s%s" % [q.proud, "\nWhat nobody brings up: %s" % q.quiet if G.nation() == nat and not Unsworn.now(G.hero.h) else ""], v)
	if not n.has("fallen"):
		head("Where they stand", v)
		text("%s %d%% of the land. Their court sits at %s." % [_size(w, nat), roundi(w.share(nat) * 100), w.s.setts[n.capital].name], v)
		if Crowns.line(w, nat) != "": text(Crowns.line(w, nat), v)
		for x in Realms.living(w):
			if x.id == nat or Crowns.status(w, nat, x.id) == "at peace": continue
			var how: String = Crowns.status(w, nat, x.id)
			var why: String = w.s.many.get(Realms.pair(nat, x.id), {}).get("why", "")
			text("%s: %s%s" % [col(x.name, x.color.lightened(0.4)), col(how, Color.SALMON if how == "at war" else Color.AQUAMARINE), ". " + why if why != "" and how == "at war" else ""], v, 14)
		text("If they fell, %s." % q.short, v, 13)
	button("Back" if back.is_valid() else "Close", func():
		if back.is_valid(): back.call()
		else: close(), null, false, false)

func _pick(p: Node, s: String, on: bool, f: Callable) -> void:
	var b := button(("> " if on else "") + s, f, p)
	if on: b.add_theme_color_override("font_color", Color.GOLD)

# ---------------------------------------------------------------- pause, help, end
func pause_panel() -> void:
	head("Paused")
	button("Resume", close, null, false, false)
	button("Save or load", open_saves, null, false, false)
	button("Back to the last save", func(): _reload("Back to the last save", G.SAVE, G.last_kind), null, Saves.about(Saves.slot(G.SAVE, G.last_kind)).is_empty(), false)
	button("Settings", open_settings, null, false, false)
	button("Controls", open_help, null, false, false)
	if G.world.s.fair.stage in ["fair", "battle"]: button("Skip to the morning after" if G.field.live == null else "Skip to the morning after (not from inside the battle)", G.skip_fair, null, G.field.live != null, false)
	if Breach.on(G.world): button("Leave the siege to them, and hear how it ended" if G.field.live == null else "Leave the siege to them (not from inside the battle)", G.skip_breach, null, G.field.live != null, false)
	if Dispatch.on(G.world): button("Let somebody else carry it, and hear how it ended" if G.field.live == null else "Let somebody else carry it (not from inside a battle)", G.skip_dispatch, null, G.field.live != null, false)
	button("Save and return to title", func(): _to_bed(func():
		G.end_session()
		show_title()), null, false, false)
	button("Save and quit", func(): _to_bed(func(): get_tree().quit()), null, false, false)
	if Prefs.notes: text("[center]%s[/center]" % col("F9 keeps a note when something goes wrong", Color(0.72, 0.68, 0.58)), null, 13)

func _to_bed(then: Callable) -> void: # nobody asks if you are sure
	var said := Bedtime.good_night(G.world, G.hero.h)
	G.save_and_leave()
	Bedtime.leave(self, said, then)

func open_settings() -> void: open(_settings_panel, Vector2(620, 500))
func _settings_panel() -> void: # from the title and from the pause menu
	head("Settings")
	_slider("Overall volume", Sfx.volume, func(x):
		Sfx.volume = x
		Sfx.save_levels())
	_slider("Environmental volume", Sfx.ambience, func(x):
		Sfx.ambience = x
		Sfx.save_levels())
	_slider("Mouse speed", Prefs.mouse, func(x):
		Prefs.mouse = x
		Prefs.save(), Prefs.SLOWEST, Prefs.FASTEST)
	_slider("Size of what people say", Prefs.words, func(x):
		Prefs.words = x
		Prefs.save(), 0.8, 1.8)
	for q in [["To look up", ["Push the mouse away", "Pull it towards you"], int(Prefs.invert), func(i):
			Prefs.invert = i == 1
			Prefs.save()],
			["Graphics", Look.NAMES, Look.level, func(i): Look.choose(i, G.field)],
			["What is on the screen", ["Only what has changed", "All of it, always"], int(not Prefs.quiet), func(i):
			Prefs.quiet = i == 0
			Prefs.save()],
			["The three years", ["Go by", "Wait for you"], int(Prefs.unhurried), func(i):
			Prefs.unhurried = i == 1
			if G.world and Tale.on(G.world): Tale.rec(G.world)["unhurried"] = Prefs.unhurried
			Prefs.save()],
			["Remind me where I was going", ["No", "Yes"], int(Prefs.remind), func(i):
			Prefs.remind = i == 1
			Prefs.save()],
			["Screen", ["Window", "Full screen"], int(Prefs.full), func(i): Prefs.fill(i == 1)]]:
		var r := row()
		text(q[0], r)
		for i in q[1].size(): _pick(r, q[1][i], q[2] == i, q[3].bind(i))
	text("If the years wait for you, a feast that you miss comes round again. The war does not wait.", null, 13)
	text("Light graphics suit an older machine, and use plainer models in places loaded after you choose it. Alt and Enter together change between window and full screen at any time.", null, 13)
	button("Back", func():
		if G.field: open(pause_panel, Vector2(420, 480))
		else: show_title(), null, false, false)

func _slider(label: String, current: float, put: Callable, least := 0.0, most := 1.0) -> void:
	var r := row()
	text(label, r)
	var slider := HSlider.new()
	slider.min_value = least
	slider.max_value = most
	slider.step = 0.05
	slider.value = current
	slider.custom_minimum_size.x = 280
	slider.value_changed.connect(put)
	r.add_child(slider)

func open_help() -> void: open(help_panel, Vector2(900, 740))
func help_panel() -> void:
	head("How to play")
	var v := scroll()
	text("""[b]Hold Alt[/b] to look round: how you are, what time it is, what you have promised, and the names of places. It all goes away again when nothing is happening. You can keep it there in the settings.
[b]WASD[/b] move   [b]Mouse[/b] look   [b]Shift[/b] run flat out   [b]Z[/b] walk or run   [b]Space[/b] jump   [b]Q[/b] dodge (untouchable while rolling)
[b]Left click[/b] attack (hold and release with a bow)   [b]Right click[/b] block (needs a shield if you use a staff)
[b]X[/b] swap to bow and back   [b]T[/b] change arrows   [b]1-6[/b] abilities   [b]F / G[/b] health / mana potion   [b]H[/b] mount, dismount or whistle for your horse
[b]V[/b] next loadout   [b]R[/b] storm the enemy settlement you stand in with your own band   [b]E[/b] speak, enter, open, climb   [b]M[/b] map   [b]C[/b] character and perks   [b]I[/b] gear   [b]B[/b] what the realm gives you   [b]J[/b] journal   [b]N[/b] your company   [b]Tab[/b] orders   [b]Y[/b] speak your sentence of power   [b]U[/b] choose which   [b]F5[/b] save   [b]Esc[/b] menu

[b]K[/b] make camp on safe ground outside town. Rest for two hours, with the option to use an herb for more healing. Gather wild herbs with [b]E[/b] on foot. Discover settlements and sites to train Trailcraft. Follow roads to keep your pace across rough ground, and use the Terrain view in [b]M[/b] to plan the route.

%s
Every settlement teaches one of ten traditions. While your nation holds it, you gain its boon in full and your soldiers gain about a third.
[b]Settlements[/b] give a small bonus and one of: a [i]Sanctum[/i] (unlocks an ability), a [i]Workshop[/i] (better wares, special arrows), or a [i]Barracks[/i] (a troop type).
[b]Counties[/b], held by their seat and most of their land, add a Doctrine and a mighty ability. Neighbouring counties of rival traditions feud and weaken each other.
[b]Provinces[/b], held whole, awaken a Relic that ties two traditions together.
Lose the land and you lose all of it. Gold-rimmed abilities on your bar depend on land.

%s
You do not command the army. Win battles and do deeds to earn influence, then petition the council from the map or a town hall. They weigh your plea against their own plans.
Ride to a friendly camp and you can ask its commander to muster for a target you choose. Ride to a field battle to intervene. At a settlement assault, press [b]E[/b] at the outskirts or choose Join from the map nearby. Leave, and the fight goes on.
Armies muster, march, and prepare for several days before a major assault. Open a besieged settlement on the map to see the schedule. From nearby, you can send scouts ahead of a friendly assault or smuggle reservists into a besieged friendly garrison. Shadow builds can sabotage enemy towns; Faith and Command builds can strengthen their own.
Several realms want this land, and they do not all fight at once. When one grows too strong, the others may agree a truce: no attacks, and their roads open to each other's wagons until it ends. The [b]M[/b] map lists who is at war with whom. A third army sometimes falls on a battle between two others and fights them both.
At a settlement assault, fight for the marked position. The attackers advance by holding it, and the defenders push the attack back by taking it back. Troops at the position count toward control. A force can also win by routing the other side. Fresh squads keep coming up from the reserve, so a siege lasts minutes and is won by holding ground, not by one great spell.
Hosts march by day and camp from 20:00 to 06:00. Each dawn their commanders weigh the plan again, but they rarely drop it. Small patrols roam the frontier and ride to meet whatever they spot.

%s
What you do in towns decides the war as much as what you do on the wall. The map lists the nearest places where you could tip it.
[b]War tables[/b] stand outside the hall of every county seat you hold (a gold ring on the map). Their orders say in numbers what each job would change: burn a host's stores, raise a county, draw an enemy's walls, find a traitor, win over a city.
[b]Enemy cities[/b] can open their own gates. Help the people who speak for its quarters until they trust you, and ask each for one thing. With enough of them, you need no siege.
[b]Provincial capitals[/b] (a star) have a Warden, whose order the whole province keeps. Work done from a county's war table earns you that county's voice, and two voices settle what the order is. There you can also lay a [b]campaign[/b]: name an enemy town and a day, prepare it, and the hosts march on it together.
[b]They do the same to you.[/b] When an enemy council names one of your cities and a day, the journal lists five things it is counting on. Undo them and fewer hosts come.
A Warden can say no, when one place in the province could not bear the order. Give your word for it, and then look after that place. And once a campaign is named, two of your captains may [b]disagree[/b] about it: from a hollow above the enemy's town you can see which of them is right. A realm that has a truce with us, and none with the enemy, can be asked to march on the same day.
[b]Strikes[/b] in our cities slow the hosts nearby until somebody finds out what they are about. [b]A town that is starving[/b] behind its walls has a last week. Be there for the queue, for the sacks that do not add up, and for the vote: each quarter votes as it thinks of you. [b]Market day[/b] comes round once a week in every city. Bid for boots, oxen, spears and bread, and send them to a host; watch who else is bidding, and with whose money. [b]Once the gate has fallen[/b], every quarter has a flag. Stand under theirs with nobody left to stop you, or keep the torches out of your own: the square is easier to take, or to hold, and the quarter remembers. [b]The lanes[/b] of every city and county seat belong to somebody. After eight in the evening you can break their hold one quarter at a time, or buy bread past a ring, a gate that is not locked or news of every rider, and they take another street for it. [b]Enemy riders[/b] carry orders too: J says where one will pass. Bring him down, or block the road with three of your own, and keep the orders, warn the place, or change its name. [b]Written orders[/b] go to one captain, from their camp or by rider from a war table: take a place or hold one, when to give it up, and where to go then. In the camp they will tell you what is wrong with it. [b]Bread wagons[/b] can be asked for at a war table, and people remember who rode in with them. [b]Hamlets[/b] grow when they are left in peace, and faster if you bring them people who have no roof. One of twelve houses that counts you as its own can become a village, with a tradition and a building you choose.
[b]The keys of a city[/b] go to somebody who has done three things for it. Ask at its war table. You say what it works at and hear people out in front of its hall.
[b]A charter[/b] is for a province whose three cities are all ours. Ask its Warden, then go and settle what the cities have against each other.
[b]In a besieged town of ours[/b] the quartermaster by the hall has questions, and the nights bring tunnels and climbers. Each one you deal with makes the defenders count for more.
[b]Your own captains[/b] can come to know you. Fight beside them, eat with them at dusk, do what they ask, and they will march for less and join your campaigns.
The journal keeps a list of what you did and what came of it.

%s
Every host has a named captain, who takes the field in your battles. Beat one down and win, and you choose: [i]ransom[/i] them for gold and make a stronger enemy with a grudge, [i]release[/i] them so they stand aside next time, or [i]win them over[/i] to your retinue. Captains who strike you down boast of it and rise. The journal ([b]J[/b]) keeps track of the famous ones.
By night, walk ([b]Z[/b]) up to a sleeping enemy camp and you may get close enough to burn its stores. Attack before dawn and many of them never reach the line.

%s
Open the [b]Logistics[/b] map to track grain caravans and road posts. Speak to a friendly convoy to escort it, or ambush enemy supplies from cover or with two followers. A seized load is not lost: its captors drive it to their own nearest storehouse, and it can be taken back on the way. Secure bridge watches, ridge posts, and forest hideouts to control the roads. Rain and storms slow travel. Fog helps conceal ambushes.

Townsfolk keep hours. Farmers, fishers and shopkeepers work by day, meet in the square or tavern at dusk and sleep at night. Shops open around 07:00 or 08:00 and shut by 19:00; taverns never do. When fighting starts everyone runs for the nearest door.
You may enter any settlement, even an enemy's, unless a battle is raging there. Prices follow stocks, trade, and who holds the land. Merchants sell grain you can deliver to allied garrisons and armies. Signs show each trade; taverns and larger shops are entered through the door.
[b]Every other building[/b] has a door too. Knock by day and you may be asked in. A place where people do business lets you into its front room in working hours. Some houses stand empty, and not everything in them is dead or gone.

[b]Locks[/b] come in five kinds, from a latch to clockwork, and better doors have better locks. Hold [b]W[/b] to lift the pin that binds and let go when its cut is on the line. Hold too long and the pick breaks. Merchants sell picks. You can also let your hands do it, or your shoulder.
[b]Inside[/b], what you can do depends on where you are: read a merchant's ledger, burn a hall's tax roll, forge a letter with its seal, cut the bowstrings in an enemy barracks, copy the map in a keep. The eye at the top shows how close somebody is to noticing you. Walk, keep to the dark, and put out lamps.
[b]If you are seen[/b] you can talk, pay or put it back. If they shout, you have a little time before the watch comes. Stolen things sell to a fence, or to a merchant in a country that has not missed them. A fence also has work.

[b]Guilds.[/b] In every city two guilds want the same street, and hang their colours over its doors. Whoever gets it changes how the city holds, feeds or arms itself for forty days. Hang colours for one of them, fetch the other side's pattern book, order goods for a host, or sit both down at one table. In an enemy city, help the guild that helps them least.

%s
[b]R[/b] in an enemy settlement turns your own band on its garrison. This is work for a seasoned captain: a village asks level 5 and 4 fighters, a town level 10 and 8 and a way in: a flaw you have found, a breach, or a gate somebody leaves open. No band takes a city by itself. No army will come to help, and falling or fleeing loses the fight, but win and the place changes hands. Go where defenders are few, and by night. Taverns hire out bands of five, and from level 9 those in towns and cities offer companies of twelve.

%s
[b]Archer towers[/b]: more range and force for shots, shelter from theirs; blades must climb up after you.
[b]Casting[/b]: the mana you spend hangs about you as a ward and turns blows, so a caster in trouble should cast. Your frost and storm do more to anyone who is both chilled and shocked.
[b]Ley circles[/b]: stronger spells and fast mana, most of all for the circle's own element.
[b]Barricades[/b]: half damage from shots, more armour, and they stop a charge.   [b]War standards[/b]: harder melee blows and quick stamina.
Soldiers use them too.

%s
You can fight, shoot and cast from the saddle. Melee blows at the gallop hit much harder, but a heavy blow throws you, and spears are deadly to riders. Every realm fields cavalry: light riders everywhere, and lancers, horse archers and mounted mages from towns with barracks and counties held whole.

%s
[b]Beyond the war.[/b] The journal ([b]J[/b]) keeps what you have noticed about stories bigger than the war. Follow them, or another Freehand may settle them first. Harbour taverns sell passages, and past the last island there is a fog that turns ships back until you find a way through. When a war is over, the same world can go on sixty years later.
In a battle, [b]Tab[/b] gives your company orders, and pressing it twice calls for a forlorn hope.

Under gear you can keep three loadouts, each with its own equipment, ability bar and arrows. Swapping in a fight costs you a moment. Merchants stock plain weapons of every trade.""" % [col("THE LAND IS YOUR BUILD", Color.GOLD), col("THE WAR", Color.GOLD), col("YOUR HAND IN IT", Color.GOLD), col("CAPTAINS AND CAMPS", Color.GOLD), col("TOWNS", Color.GOLD), col("SOLO SIEGES", Color.GOLD), col("GOOD GROUND", Color.GOLD), col("HORSES", Color.GOLD), col("LOADOUTS", Color.GOLD)], v)
	button("Close", close if G.field else show_title, null, false, false)

func show_end() -> void: open(_end_panel, Vector2(640, 380))
func _end_panel() -> void:
	var won: bool = G.world.s.winner == G.nation()
	if G.world.s.has("peace"):
		var pc: Dictionary = G.world.s.peace
		text("[center]%s[/center]" % col("PEACE", Color.GOLD), null, 44)
		text("[center]%s on day %d.\n%s\n%s\n\n%s fought in %d battles and felled %d foes. %d people did not live to see it.[/center]" % [Congress.PEACES[pc.kind].name, int(pc.h / 24) + 1, Congress.PEACES[pc.kind].text, "\n".join(pc.clauses.map(func(k): return Congress.CLAUSES[k].text + ".")), G.hero.h.name, G.hero.h.battles, G.hero.h.kills, Graves.total(G.world)])
		button("See what comes after", func():
			G.world.s["epilogue"] = true
			close(), null, false, false)
		_age_button()
		button("Title", func():
			G.end_session()
			show_title(), null, false, false)
		return
	text("[center]%s[/center]" % col("VICTORY" if won else "DEFEAT", Color.GOLD if won else Color.TOMATO), null, 44)
	var last: bool = won or Realms.living(G.world).size() <= 2
	var tale := "%s has won the war on day %d." % [G.world.nation(G.world.s.winner).name, int(G.world.s.hour / 24) + 1] if last else "The %s fell on day %d. The others fight on over its land." % [G.world.nation(G.nation()).name, int(G.world.s.hour / 24) + 1]
	text("[center]%s\n\n%s fought in %d battles, felled %d foes and reached level %d.[/center]" % [tale, G.hero.h.name, G.hero.h.battles, G.hero.h.kills, G.hero.h.level])
	_age_button()
	button("Keep wandering", func():
		G.world.s["epilogue"] = true
		close(), null, false, false)
	button("Title", func():
		G.end_session()
		show_title(), null, false, false)

# ---------------------------------------------------------------- the opening
func open_fair() -> void: open(_fair_panel, Vector2(900, 700))
func _fair_panel() -> void:
	head("Register of Freehands")
	text("The clerk does not look up. \"Name I have. What did you do before you did this?\"")
	var hint := G.origin_hint()
	var v := scroll()
	for k in DB.BACKGROUNDS:
		var bg: Dictionary = DB.BACKGROUNDS[k]
		button("%s%s" % [bg.name, "  (now)" if G.hero.h.bg == k else "  (you seemed to enjoy that)" if k == hint else ""], func():
			G.choose_origin(k)
			close(), v, false, false)
		text("%s  %s" % [bg.desc, ", ".join(bg.skills.keys().map(func(q): return "%s %d" % [skill(q), bg.skills[q]]))], v, 13)
	button("Ask when the treaty is signed", func():
		G.say("In %d hours, in front of everybody. They ring the bell when it is done." % maxi(ceili(G.world.s.fair.bell - G.world.s.hour), 1), Color.WHEAT), null)
	button("Go and watch it now", func():
		close()
		G.pass_time(maxf(G.world.s.fair.bell - G.world.s.hour, 0.0) + 0.05), null, false, false)
	button("Later", close, null, false, false)
func open_purse() -> void: open(_purse_panel, Vector2(640, 320))
func _purse_panel() -> void:
	head("A purse in the mud")
	text("35 gold and a list of names. The gatekeeper by the arch is patting his coat for the third time.")
	for keep in [false, true]: button("Keep it" if keep else "Give it back", func():
		close()
		G.field.fairground.purse(keep), null, false, false)
## The hill above the siege.
func open_breach() -> void: open(_breach_panel, Vector2(900, 700))
func _breach_panel() -> void:
	var w: World = G.world
	var q := Breach.rec(w)
	var t := Breach.town(w)
	head("%s, from the terrace" % t.name)
	var v := scroll()
	for l in Breach.scene(w): text(l, v)
	if q.stage == "siege":
		head("Five people will choose", v)
		text("The council needs a Steward, and the town has a voice in it. They vote in %.0f hours, between you and %s, on what they have seen." % [maxf(q.vote - w.s.hour, 0.0), Breach.successor(w)], v)
		var list := Breach.views(w)
		for x in list: text("%s %s: \"%s\"" % [col("For you " if x.says > 0 else "Against", Color.LIGHT_GREEN if x.says > 0 else Color.SALMON), Folk.title(Folk.person(w, x.pid)), x.why], v, 14)
		button("\"You have seen enough. Vote now.\"", func():
			Breach.call_vote(w)
			refresh(), v)
	elif q.stage == "offer":
		head("They want you to go", v)
		for x in q.ballot: text("%s %s: \"%s\"" % [col("For you " if x.says > 0 else "Against", Color.LIGHT_GREEN if x.says > 0 else Color.SALMON), Folk.title(Folk.person(w, x.pid)), x.why], v, 14)
		text("No Whole person may keep a seal. You would be borrowing it. If you give no answer in %d hours, %s goes." % [maxf(q.vote + Breach.ANSWER - w.s.hour, 0.0), Breach.successor(w)], v)
		var store := Breach.reserve_at(w)
		for k in [["emergency", "Take it under the emergency clause", "Eight days. %s, and one envoy to the camp. The council votes on you before it runs out, and it dislikes the clause." % ("Two loads at %s under your own hand" % store.name if not store.is_empty() else "No store near here can spare a load")],
			["term", "Take it for a season, with a public account", "Twenty-four days. No store until the council votes one, no envoy. The other six think better of you for it."],
			["pass", "\"Not me. Send %s.\"" % Breach.successor(w), "They will remember who put the seal in their hand."]]:
			button(k[1], func():
				close()
				G.breach_answer(k[0]), v, false, false)
			text(k[2], v, 13)
	elif q.stage == "after":
		head("The seal is with %s" % ("you" if q.office != "other" else q.holder), v)
		if q.office != "other": _breach_seal(v)
	button("Close", close, null, false, false)
func _breach_seal(v: Node) -> void: # what an emergency seat has that no other has
	var w: World = G.world
	if Breach.on(w) and Chamber.holds(w, "Steward"):
		_seal_button(v, Breach.town(w))
		if Breach.rec(w).office == "emergency":
			var why := Breach.envoy_block(w)
			button("Send an envoy to the camp: two days without an assault", func():
				Breach.envoy(w)
				refresh(), v, why != "")
			text(why if why != "" else "If there are %d food in the store when the two days are up, %s keeps its gate shut. If not, it opens. There are %d." % [Breach.bread(w), Breach.town(w).name, Breach.town(w).food], v, 13)
func open_dispatch_end() -> void: open(_dispatch_end, Vector2(860, 600))
func _dispatch_end() -> void:
	var w: World = G.world
	Dispatch.rec(w).stage = "done"
	head("What was written down")
	var v := scroll()
	for l in Dispatch.account(w): text(l, v)
	if not Chamber.seal(w).is_empty(): text("You still hold the seal. The council can be reached from any town hall, and from your journal.", v)
	button("Go on", close, null, false, false)
func open_breach_end() -> void: open(_breach_end, Vector2(860, 640))
func _breach_end() -> void:
	var w: World = G.world
	var q := Breach.rec(w)
	q.stage = "done"
	head("What was written down")
	var v := scroll()
	for l in Breach.account(w): text(l, v)
	head("The five of them", v)
	for x in q.ballot: text("%s: \"%s\"" % [Folk.title(Folk.person(w, x.pid)), x.why], v, 14)
	if not Chamber.seal(w).is_empty(): text("You still hold the seal. The council can be reached from any town hall, and from your journal.", v)
	else: text("The council has a Steward. It has been known to need another.", v)
	button("Go on", close, null, false, false)
func open_morning() -> void: open(_morning_panel, Vector2(860, 720))
func _morning_panel() -> void:
	var w: World = G.world
	var q := Fair.rec(w)
	head("The morning after")
	var v := scroll()
	for l in Fair.account(w): text(l, v)
	head("The dead of %s" % w.s.setts[q.sid].name, v)
	if q.dead.is_empty(): text("Nobody from this town. The clerk checks the list again, to be sure.", v)
	for id in q.dead:
		var p := Folk.person(w, id)
		text("%s, %d" % [Folk.title(p), p.age], v)
	if q.has("pledged"): # it was said last night, beside a fire
		button("Get up", func():
			q.stage = "done"
			close(), v, false, false)
		return
	head("Two people are waiting to speak to you", v)
	button("Tell them both that you are sworn to nobody", func():
		close()
		G.first_pledge(-1), v, false, false)
	for n in Fair.offers(w):
		text({true: "\"You were in our town when it mattered. We would like you to be there on purpose.\"", false: "\"We were not there. We have read the account. We pay better than people who are grateful.\"" if n != q.foe else "\"You saw what we can do. You also saw us stop.\""}[n == q.host], v)
		button("Pledge to the %s, %d%% of the land" % [w.nation(n).name, w.share(n) * 100], func():
			close()
			G.first_pledge(n), v, false, false)

# ---------------------------------------------------------------- the Second Age
func _age_button() -> void:
	if Age.ready(G.world): button("Begin the Second Age, sixty years later", open_age, null, false, false)
func open_age() -> void:
	ng.nation = G.nation() if not G.world.nation(G.nation()).has("fallen") else Realms.living(G.world)[0].id
	open(_age_panel, Vector2(900, 700))
func _age_panel() -> void:
	head("Sixty years later")
	text("The same ground, and the borders this war left. Somebody else's turn. This campaign stays where it is: the Second Age is saved beside it.")
	var r := row()
	text("Name", r).custom_minimum_size.x = 60
	var le := LineEdit.new()
	le.text = ng.name
	le.custom_minimum_size.x = 220
	le.text_changed.connect(func(s): ng.name = s)
	r.add_child(le)
	var v := scroll()
	var dr := row(v)
	for i in 4: _pick(dr, DB.DIFFS[i].name, ng.diff == i, func(): ng.diff = i)
	head("Your side", v)
	for n in Realms.living(G.world): _pick(v, "%s, %d%% of the land" % [n.name, G.world.share(n.id) * 100], ng.nation == n.id, func(): ng.nation = n.id)
	head("Who you were", v)
	for k in DB.BACKGROUNDS: _pick(v, DB.BACKGROUNDS[k].name, ng.bg == k, func(): ng.bg = k)
	button("Begin", func():
		var w: World = G.world
		var h: Dictionary = G.hero.h
		G.save_game(true)
		close()
		G.begin_age(w, h, ng.nation, ng.diff, ng.bg, ng.name if ng.name.strip_edges() != "" else "Wayfarer"), null, false, false)
	button("Not yet", show_end, null, false, false)
func _annals(v: Node) -> void: # the years between, and what each came from
	if not Age.second(G.world): return
	var w: World = G.world
	head("The years between", v)
	for q in w.s.annals:
		text("Year %d. %s" % [q.year, q.text], v)
		text(q.why, v, 13)
	var here: Dictionary = w.nearest_sett(G.field.flat(G.field.player.position))
	var list := Age.changes(w, here.id)
	if not list.is_empty(): head("What became of %s" % here.name, v)
	for q in list:
		text(q.text, v)
		text(q.why, v, 13)
func _statue(v: Node, t: Dictionary) -> void:
	if not Age.second(G.world) or G.world.s.statue.sid != t.id: return
	var q: Dictionary = G.world.s.statue
	var past: Dictionary = G.world.s.first_age.hero
	text("In the square there is a statue of %s, holding %s. %s" % [col(past.name, Color.GOLD), q.holds, "\"Who %s.\"" % q.truth if q.right else "\"%s.\"" % q.text], v)
	if not q.right: button("Challenge the inscription (needs an archive: read the years between, 3 hours)", G.set_statue_right, v)
	var kin := Age.grandchild(G.world, t.id)
	if not kin.is_empty(): button("Talk to %s, whose grandparent %s ate at %s's fire" % [kin.name, kin.of, past.name.split(" ")[0]], G.hire_kin.bind(kin), v)

# ---------------------------------------------------------------- map
func open_map() -> void: open(_map_panel, Vector2(1480, 850))
func _map_panel() -> void:
	var top := row()
	for i in 5:
		_pick(top, ["Control", "Traditions", "Build value", "Terrain", "Logistics"][i], _map_mode == i, func():
			_map_mode = i
			_sel_sid = -1
			_operation = {})
	text("Scroll to zoom · Drag to pan · Right-click to mark", top, 13)
	button("Wait 6 hours", func(): _wait(6.0), top)
	button("Close", close, top, false, false)
	var h := row()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mv := MapView.new()
	mv.mode = _map_mode
	mv.sel = _sel_sid
	h.add_child(mv)
	mv.setup(G.world)
	_mv = mv
	var route: Dictionary = G.world.s.get("regional_route", {})
	if _mv_state.size() > 0:
		mv.zoom = _mv_state[0]
		mv.pan = _mv_state[1]
	elif not route.is_empty():
		mv.zoom = 4.0
		mv.pan = route.crossing
	mv.tree_exiting.connect(func(): _mv_state = [mv.zoom, mv.pan])
	var side := scroll(h)
	mv.picked.connect(func(sid):
		_sel_sid = sid
		_operation = {}
		for c in side.get_children(): c.queue_free()
		_sett_info(side, sid))
	mv.operation.connect(func(op):
		_operation = op
		_sel_sid = -1
		for c in side.get_children(): c.queue_free()
		_operation_info(side, op))
	mv.quest_picked.connect(func(q):
		marker = q.pos
		track_convoy = -1
		mv.queue_redraw())
	if _sel_sid >= 0: _sett_info(side, _sel_sid)
	elif _map_mode == 4 and not _operation.is_empty(): _operation_info(side, _operation)
	else:
		_quest_list(side, mv)
		if not route.is_empty():
			head("Market to Highland", side)
			text("%s → Bridge watch → %s" % [G.world.s.setts[route.market].name, G.world.s.setts[route.village].name], side)
			var waypoint := G.route_waypoint()
			text("Next stop: %s" % waypoint.name if not waypoint.is_empty() else "Route complete", side)
		_war_info(side)
var _mv_state := []
var _mv: MapView

func _quest_list(v: Node, mv: MapView) -> void:
	var called: Array = Callers.shown(G.world)
	if not called.is_empty(): head("What has come looking for you", v)
	for q in called:
		text("%s\n%s" % [col(q.title, MapView.FATE if q.mine else Color.GRAY), q.text.replace("  [J]", "")], v, 14)
		if q.has("pos"): button("Show and mark", func():
			marker = q.pos
			track_convoy = -1
			mv.zoom = maxf(mv.zoom, 2.4)
			mv.pan = q.pos
			mv.queue_redraw(), v)
	if G.hero.h.contracts.is_empty(): return
	head("Your quests", v)
	for q in G.quest_spots():
		var note: String = "\nAnywhere there are enemy soldiers; nearest known: %s" % q.name if q.get("rough", false) else ""
		text("%s  %s%s%s" % [col(str(q.n), MapView.QUEST), q.c.text, " (%d/%d)" % [q.c.n, q.c.need] if q.c.has("need") else "", col(note, Color.GRAY)], v, 14)
		button("Show and mark", func():
			marker = q.pos
			track_convoy = -1
			mv.zoom = maxf(mv.zoom, 2.4)
			mv.pan = q.pos
			mv.queue_redraw(), v)

## The journal's way to the map: centred on the quest, with the compass set to it.
func show_quest(c: Dictionary) -> void:
	var q := G.quest_spot(c)
	if q.is_empty(): return
	marker = q.pos
	track_convoy = -1
	_sel_sid = -1
	_operation = {}
	open_map()
	_mv.zoom = 2.4
	_mv.pan = q.pos
	_mv.queue_redraw()

func _wait(hrs: float) -> void:
	if G.field.live or G.field.dungeon or G.field.in_danger: G.say("Not with foes about", Color.TOMATO)
	else: G.pass_time(hrs)

func open_convoy(id: int) -> void:
	_convoy_id = id
	open(_roadside_panel, Vector2(640, 370))

func _roadside_panel() -> void:
	var c := G.world.logistics.convoy(_convoy_id)
	if not c.is_empty(): _convoy_info(body, c, true)
	button("Leave", close, null, false, false)

func _convoy_info(v: Node, c: Dictionary, roadside := false) -> void:
	var w := G.world
	head("%s caravan" % c.kind.capitalize(), v)
	text("%s • %d food\n%s to %s" % [w.nation(c.nation).name, c.food, w.s.setts[c.source].name, w.logistics.destination(c)], v)
	for e in c.get("story", []): text("Day %d, %02d:00   %s" % [int(e.h / 24) + 1, int(e.h) % 24, e.text], v, 13)
	if c.wait > 0.0: text(col("Held at a blockade. The convoy will be taken in about %d hours." % ceili(8.0 - c.wait), Color.SALMON), v, 14)
	var r := row(v)
	button("Track caravan", func(): track_convoy = c.id, r)
	if track_convoy == c.id: button("Stop tracking", func(): track_convoy = -1, r)
	var block := G.convoy_block(c)
	if not block.is_empty(): text(block, v, 13)
	if c.nation == G.nation():
		text("Stay within 58 m to escort it through a blockade. A successful delivery earns gold and influence.", v, 14)
		button("Escort pledged" if c.pledged else "Pledge escort", func():
			G.escort_convoy(c.id)
			if roadside: close(), v, c.pledged or not block.is_empty(), not roadside)
		if c.pledged:
			button("Travel together for 3 hours", func(): G.ride_with_convoy(c.id), v, not block.is_empty())
	elif not w.at_war(c.nation, G.nation()): text(G.truce_text(c.nation) + " Their wagons are safe from you.", v, 14)
	else:
		text("Take the wagons and your side drives them to its nearest storehouse. You keep some grain and earn gold and influence.", v, 14)
		button("Ambush caravan", func():
			G.ambush_convoy(c.id)
			if roadside: close(), v, not block.is_empty(), false if roadside else true)

func _operation_info(v: Node, op: Dictionary) -> void:
	button("All logistics", func(): _operation = {}, v)
	var w := G.world
	if op.kind == "convoy":
		var c := w.logistics.convoy(op.id)
		if c.is_empty(): text("This convoy has left the road.", v)
		else: _convoy_info(v, c)
	elif op.kind == "post":
		var p: Dictionary = w.s.posts[op.id]
		head(w.logistics.post_name(p), v)
		text("%s road" % (" – ".join([w.s.setts[p.a].name, w.s.setts[p.b].name])), v)
		if p.owner >= 0: text("%s holds it for %d more hours." % [w.nation(p.owner).name, ceili(p.until - w.s.hour)], v)
		else: text("Unoccupied", v)
		text({
			"watch": "A garrison here reveals nearby enemy armies. It stops hostile caravans and protects friendly supplies on this road.",
			"wood": "The hideout covers nearby ambushes. It stops hostile caravans and protects friendly supplies on this road.",
			"bridge": "The watch controls supplies using the crossing. Enemy caravans need an escort to pass."
		}[p.kind], v, 14)
		button("Mark post", func(): track_convoy = -1; marker = p.pos, v)
		var block := G.logistics_block(p.pos, 12.0)
		if not block.is_empty(): text(block, v, 13)
		button("Secure road post", func(): G.claim_road_post(p), v, not block.is_empty() or (p.owner == G.nation() and p.until > w.s.hour + 24.0))
	elif op.kind == "clash":
		var b := w.battle(op.id)
		if b.is_empty(): text("The field battle has ended.", v)
		else:
			head("Field battle", v)
			text("%s (%d) against %s (%d)" % [w.nation(b.atk).name, b.atk_men, w.nation(b.def).name, b.def_men], v)
			button("Mark battlefield", func(): track_convoy = -1; marker = b.pos, v)

func _logistics_info(v: Node) -> void:
	var w := G.world
	head("Roads and supplies", v)
	var sky := w.logistics.weather()
	text("%s • Convoy speed %d%%" % [Logistics.WEATHER[sky], Logistics.PACE[sky] * 100.0], v)
	text("Diamonds are caravans. Squares are road posts. Select either to see its route and available actions.", v, 14)
	var where: Vector2 = G.field.flat(G.field.player.position)
	head("Caravans nearby", v)
	var nearby: Array = w.s.caravans.duplicate()
	nearby.sort_custom(func(a, b): return a.pos.distance_squared_to(where) < b.pos.distance_squared_to(where))
	for c in nearby.slice(0, 7):
		button("%s %s → %s" % [w.nation(c.nation).adj, c.kind, w.logistics.destination(c)], func(): _operation = {"kind": "convoy", "id": c.id}, v)
	if nearby.is_empty(): text("No convoys underway.", v, 14)
	head("Road posts nearby", v)
	var posts: Array = w.s.posts.duplicate()
	posts.sort_custom(func(a, b): return a.pos.distance_squared_to(where) < b.pos.distance_squared_to(where))
	for p in posts.slice(0, 5):
		button(w.logistics.post_name(p), func(): _operation = {"kind": "post", "id": p.id}, v)

func _war_info(v: Node) -> void:
	if _map_mode == 4:
		_logistics_info(v)
		return
	if _map_mode == 3:
		head("Terrain", v)
		for biome in Land.BIOME_NAMES.size():
			var swatch: Color = Land.BIOME_COLORS[biome]
			text("%s  %s" % [col("■", swatch), Land.BIOME_NAMES[biome]], v, 14)
		text("Roads are quickest through rough country.", v, 13)
	head("The war", v)
	if Crowns.on(G.world): _ten(v)
	else: for n in G.world.s.nations: text("%s: %s" % [col(n.name, n.color.lightened(0.4)), "fallen on day %d" % (int(n.fallen / 24) + 1) if n.has("fallen") else "%d%% of the land%s" % [roundi(G.world.share(n.id) * 100), _standing(n.id)]], v)
	for k in G.world.s.truces:
		if not G.nation() in [k.x, k.y] and not is_inf(G.world.s.truces[k]): text("%s and %s: truce for %d more days" % [G.world.nation(k.x).name, G.world.nation(k.y).name, ceili((G.world.s.truces[k] - G.world.s.hour) / 24.0)], v, 13)
	if not Crowns.on(G.world): text("A realm reduced to %d%% of the land, or with no city left, falls, and its neighbours divide the rest. The war ends when one is left, or when yours is gone." % roundi(Realms.BREAKING / G.world.s.nations.size() * 100), v, 13)
	var b := G.best_target()
	if b >= 0: text("The frontier prize for your build is %s. Click it for the reasons." % col(G.world.s.setts[b].name, Color.GOLD), v)
	_menace(v)
	_strike(v)
	_campaign(v)
	_tables(v)
	head("Lately", v)
	for l in G.world.s.log.slice(0, 14): text("Day %d: %s" % [int(l.h / 24) + 1, l.text], v, 13)

func _ten(v: Node) -> void: # who there is, largest first, and who is fighting whom over what
	var w: World = G.world
	var all: Array = w.s.nations.duplicate()
	all.sort_custom(func(a, b): return w.share(a.id) > w.share(b.id) if a.has("fallen") == b.has("fallen") else b.has("fallen"))
	for n in all:
		var r := row(v)
		var l := text("%s: %s" % [col(n.name, n.color.lightened(0.4)), "fallen on day %d" % (int(n.fallen / 24) + 1) if n.has("fallen") else "%d%%%s" % [roundi(w.share(n.id) * 100), _standing(n.id)]], r, 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if n.has("kind"): button("About", open_crown.bind(n.id, open_map), r, false, false)
	head("Who is at war", v)
	if w.s.many.is_empty(): text("Nobody. It is very quiet.", v)
	for k in w.s.many:
		var q: Dictionary = w.s.many[k]
		text("%s and %s, for %s.%s" % [col(Crowns.plain(w, k.x), w.nation(k.x).color.lightened(0.4)), col(Crowns.plain(w, k.y), w.nation(k.y).color.lightened(0.4)), "a day" if w.s.hour < q.since + 48.0 else "%d days" % ((w.s.hour - q.since) / 24.0),
			" " + q.why if q.why != "" else " They came in because somebody was growing too large." if q.how == "league" else " Somebody crossed a line." if q.how == "line" else ""], v, 14)

func _tables(v: Node) -> void: # what the nearest war tables would like somebody to do
	if G.outlaw() or G.field == null: return
	var w: World = G.world
	var me: Vector2 = w.s.get("fire", Vector2.ZERO)
	var near: Array = w.s.setts.filter(func(t): return t.seat and t.type > 0 and t.owner == G.nation() and t.battle < 0)
	near.sort_custom(func(a, b): return a.pos.distance_squared_to(me) < b.pos.distance_squared_to(me))
	if near.is_empty(): return
	head("Where you could tip it", v)
	var said := []
	for t in near.slice(0, 3):
		var list: Array = Seats.orders(w, t.id).filter(func(o): return not o.text in said and not G.hero.h.contracts.any(func(c): return c.text == o.text))
		if list.is_empty(): continue
		var o: Dictionary = list[0] if list[0].type == "stores" else list[said.size() % list.size()]
		said.append(o.text)
		var r := row(v)
		text("%s\n%s" % [o.text, col("Ask at the war table in %s" % t.name, Color.GRAY)], r, 14)
		button("Mark", func(): marker = t.pos, r)

func _standing(n: int) -> String: # how things stand between a realm and ours
	if n == G.nation(): return "  (ours)"
	if G.world.at_war(n, G.nation()): return col("  at war with us", Color.SALMON)
	if is_inf(Realms.truce_until(G.world, n, G.nation())): return col("  at peace with us", Color.AQUAMARINE)
	return col("  truce, %d days left" % ceili((Realms.truce_until(G.world, n, G.nation()) - G.world.s.hour) / 24.0), Color.AQUAMARINE)

func _seat_info(v: Node, t: Dictionary, mine: bool) -> void: # what you have going on in this place
	var w: World = G.world
	var q := Seats.work(t)
	if not q.is_empty(): text(col("%s, %s: across %s, %s" % [WarTable._big(Seats.WORKS[q.kind].name), "finished" if q.state == "done" else "%d%% built" % (q.part * 100.0), Seats.county(w, t).name, Seats.WORKS[q.kind].does], Color.KHAKI), v, 14)
	elif mine and t.seat and t.type > 0: text("There is a war table outside the hall.", v, 13)
	if t.seat and Warden.is_capital(w, t):
		var e := Warden.order(w, t.province)
		text(col("The city all of %s looks to. %s" % [w.s.provinces[t.province].name, "Its Warden's order: %s. Across the province, %s." % [Warden.EDICTS[e.kind].name.to_lower(), Warden.EDICTS[e.kind].does] if mine and not e.is_empty() else "If it falls, the rest of the province loses heart." if not mine else "There is no order on the board."], Color("#f1d489")), v, 14)
		if mine and not G.outlaw(): text("%d of the %d counties you need would speak for you. War table work earns a county's voice." % [mini(Warden.voices(w, t.province, t.owner).size(), Warden.needed(w, t.province, t.owner)), Warden.needed(w, t.province, t.owner)], v, 13)
	if Warden.shaken(w, t): text(col("They have not got over losing %s." % Warden.capital(w, t.province).name, Color.LIGHT_GREEN if not mine else Color.SALMON), v, 14)
	if mine and t.has("mole"): text(col("Somebody inside has been bought by the %s." % w.nation(t.mole.nation).adj, Color.SALMON), v, 14)
	var with := Seats.with_us(t)
	if not with.is_empty(): text(col("%d of its %d quarters have promised you something. With %d, it can be opened from inside." % [with.size(), t.cause.of, Seats.enough(t.cause.of)], Color.LIGHT_GREEN), v, 14)
	if not mine and t.type > 0 and w.at_war(t.owner, G.nation()): text("If our hosts within reach stormed it today: %s" % Seats.pct(Seats.storm(w, t.id, G.nation())), v, 13)
	for x in Seats.hand(w, t.id).slice(0, 3): text(col("Day %d: %s." % [int(x.h / 24.0) + 1, x.text], Color.GOLD if x.came != "" else Color.WHEAT), v, 13)

func _sett_info(v: Node, sid: int) -> void:
	var w: World = G.world
	var t: Dictionary = w.s.setts[sid]
	var c: Dictionary = w.s.counties[t.county]
	var p: Dictionary = w.s.provinces[t.province]
	var arch: Dictionary = DB.PROVINCES[p.arch]
	var me := G.nation()
	var mine: bool = t.owner == me
	head("%s%s" % [t.name, "  (capital)" if w.s.nations.any(func(n): return n.capital == sid and not n.has("fallen")) else ""], v)
	for q in G.quest_spots():
		if q.get("sid", -1) == sid: text(col("Quest %d: %s" % [q.n, q.c.text], MapView.QUEST), v, 14)
	var crown := Crowns.built(w, t)
	if crown != "":
		text(Crowning.words(crown, "shape"), v, 15)
		if t.visited: for k in ["wall", "below", "joke"]: if k != "below" or t.has("stood"): text(("Below: " if k == "below" else "") + Crowning.words(crown, k), v, 13)
	_seat_info(v, t, mine)
	var known: bool = mine or t.visited
	if _map_mode == 4 or t.battle >= 0 or not w.besiegers(sid).is_empty():
		_settlement_logistics(v, t)
	if _map_mode == 3: text(str(Land.BIOME_NAMES[w.land.rough_biome(t.pos.x, t.pos.y)]), v, 14)
	text("%s%s of %s, %s\nHeld by %s\nGarrison: %s%s" % [World.TYPE_NAMES[t.type], ", county seat" if t.seat else "", c.name, p.name, col(w.nation(t.owner).name, w.nation(t.owner).color.lightened(0.4)) + ("" if mine else _standing(t.owner)),
		str(int(t.garrison)) if known else "unknown (visit it)", "  + armies" if not w.defenders(sid, t.owner).is_empty() and known else ""], v)
	if known: text(Companies.at_home(w, sid), v, 13)
	if known and t.type > 0:
		head("The wall", v)
		for l in Posts.lines(w, t, me): text(l, v, 13)
	if t.battle >= 0:
		var b := w.battle(t.battle)
		text(col("%d %s attackers against %d %s defenders" % [b.atk_men, w.nation(b.atk).adj, b.def_men, w.nation(b.def).adj], Color.ORANGE), v)
		for g in b.get("others", []): if not g.gone: text(col("%d %s soldiers fight them both" % [g.men, w.nation(g.nation).adj], Color.ORANGE), v)
		if w.staged(b):
			var phases: Array = World.OBJECTIVES[t.type]
			text("%s  ·  Position %d of %d  ·  %d%% taken" % [w.objective(b), b.get("phase", 0) + 1, phases.size(), 100 * b.get("pressure", 0.0)], v, 14)
			var hate_a: bool = w.at_war(me, b.atk)
			var hate_d: bool = w.at_war(me, b.def)
			var third: bool = b.get("others", []).any(func(g): return g.nation == me and not g.gone)
			button("Join our third front" if third else "Enter the battle. Both sides are enemies" if hate_a and hate_d else "Join assault" if hate_d else "Join defence", func(): G.field.join_siege(b.id), v, not G.field.siege_join_block(b).is_empty(), false)
	var siege := w.besiegers(sid)
	if t.battle < 0 and not siege.is_empty():
		head("Siege preparations", v)
		for a in siege:
			text("%s %s  ·  %d men  ·  Assault planned in about %d hours" % [w.nation(a.nation).adj, a.name, a.men, G.eta_hours(a)], v, 14)
		_siege_operation(v, t)
	if mine and Chamber.holds(w, "Marshal") and not siege.is_empty(): _seal_button(v, t)
	var relief := G.relief_host(t)
	if not relief.is_empty():
		var price := G.petition_cost(sid)
		button("Send the %s to relieve it  ·  %d influence" % [relief.name, price], func():
			G.commission_relief(t), v, G.hero.h.influence < price)
	for a in w.s.armies:
		if a.target == sid and (a.known or a.nation == me) and a.state in ["muster", "march"]: text(col("The %s %s (%d men) is due in about %d hours to %s it." % [w.nation(a.nation).adj, a.name, a.men, G.eta_hours(a), a.order], w.nation(a.nation).color.lightened(0.4)), v, 13)
	text("%s  %s\n%s" % [col(DB.SITES[t.theme][t.site][0], DB.COLORS[t.theme]), stars(Boons.fit(Boons.site_mods(t), G.hero.levels())), DB.mods_text(Boons.site_mods(t), w.diff().boon)], v)
	text(col(_site_unlock(t), Color.LIGHT_BLUE), v, 13)
	var d: Array = DB.DOCTRINES[c.theme][c.doctrine]
	var ca: Dictionary = DB.ABILITIES[DB.ability_of(c.theme, 3)]
	text("%s %s  %s\n%s\nUnlocks %s: %s" % [c.name, ["(not ours)", "(ours)", "(wholly ours)"][w.county_control(c.id, me)], col(d[0], DB.COLORS[c.theme]) + " " + stars(Boons.fit(d[1], G.hero.levels())), DB.mods_text(d[1], w.diff().boon), ca.name, ca.desc], v, 13)
	text("%s: %d of 3 counties ours\n%s\n%s" % [p.name, w.province_control(p.id, me), col(arch.relic, Color.AQUAMARINE) + " " + stars(Boons.fit(arch.mods, G.hero.levels())), DB.mods_text(arch.mods, w.diff().boon)], v, 13)
	var sw := Boons.swing(w, sid, me, G.hero.levels())
	if not sw.notes.is_empty(): text(col(("Losing" if mine else "Taking") + " this place alone would " + ("cost" if mine else "win") + " us: " + ", ".join(sw.notes), Color.GOLD), v)
	text("Prices here: %d%% of the usual" % (w.price_mult(sid, me) * 100), v, 13)
	button("Travel here (%.0f hours%s)" % [G.travel_hours(t.pos), ", risk of patrols" if w.at_war(t.owner, me) else ""], func():
		close()
		G.travel(sid), v, G.field.live != null or G.field.dungeon != null, false)
	var kind := "defend" if mine else "attack"
	if not mine and not w.at_war(t.owner, me): text(G.truce_text(t.owner) + " The council will not break it.", v, 13)
	elif mine or w.links[sid].any(func(n): return w.s.setts[n].owner == me):
		var cost := G.petition_cost(sid)
		var odds := w.petition_odds(me, kind, sid, G.sway() * Court.weight(G.world, G.nation(), kind, sid))
		if odds <= 0.0: text(col("The council will not hear of it: " + ("a battle is already joined there." if t.battle >= 0 else "too few men are free to try those walls." if not mine else "nothing threatens it."), Color.GRAY), v, 13)
		else:
			_votes(v, kind, sid)
			button("Petition the council to %s (%d influence, %d%% they act)" % [kind, cost, odds * 100], func(): G.petition(kind, sid), v, G.hero.h.influence < cost or G.outlaw())
	else: text("Too deep in enemy land for the council to consider.", v, 13)
	button("Set marker", func(): marker = t.pos, v)

func _settlement_logistics(v: Node, t: Dictionary) -> void:
	var w := G.world
	var food: float = t.food / Logistics.STORAGE[t.type]
	text("Food %d / %d   •   Trade %d%%" % [t.food, Logistics.STORAGE[t.type], t.trade * 100.0], v)
	if food < 0.28: text(col("Short rations are weakening the garrison and slowing recruitment.", Color.SALMON), v, 13)
	if t.type > 0:
		var roads: int = w.links[t.id].filter(func(sid): return w.s.setts[sid].owner == t.owner).size()
		if roads == 0: text(col("Isolated from friendly markets.", Color.SALMON), v, 13)
	for a in w.s.armies:
		if a.target == t.id and a.order == "attack" and a.state in ["siege", "fight"]:
			text("%s • Rations %d%%" % [a.name, a.supply], v, 14)
	for c in w.s.caravans:
		if c.dest == t.id: button("Track %s convoy" % c.kind, func(): track_convoy = c.id, v)
	if t.owner == G.nation() and Chamber.holds(w, "Steward") and (not w.besiegers(t.id).is_empty() or w.staged(w.battle(t.battle))): _seal_button(v, t)
	var dispatch := G.relief_convoy_plan(t)
	if not dispatch.is_empty():
		button("Order relief convoy · 8 influence", func(): G.commission_relief_convoy(t), v, G.hero.h.influence < 8.0)
		text("%s can send %d food." % [dispatch.source.name, Logistics.CARGO.relief], v, 13)
	var carried: int = G.hero.h.get("grain", 0)
	if t.owner == G.nation() and carried >= 20:
		button("Donate 20 grain (%d carried)" % carried, func(): G.deliver_grain(t), v,
			t.food + 20.0 > Logistics.STORAGE[t.type] or not G.logistics_block(t.pos, World.radius(t) + 14.0).is_empty())

func _siege_operation(v: Node, t: Dictionary) -> void:
	var mine: bool = t.owner == G.nation()
	var cost := G.siege_operation_cost(t)
	var label := "Smuggle reservists  ·  %d gold" % cost if mine else "Scout the approach  ·  %d influence" % cost
	text("Bring %d extra defenders to the assault." % World.RELIEF[t.type] if mine else "Start the assault halfway through taking the first position.", v, 13)
	var blocker := G.siege_operation_block(t)
	button(label, func(): G.prepare_siege(t), v, blocker != "")
	if blocker != "": text(blocker, v, 13)
	if t.has("siege"): button("See how the siege stands", func(): open_siege(t), v, false, false)

var _siege_of := {}
func open_siege(t: Dictionary) -> void:
	_siege_of = t
	open(_siege_panel, Vector2(860, 720))
func _siege_panel() -> void:
	var t := _siege_of
	head("The siege of %s" % t.name)
	var v := scroll()
	if not t.has("siege"):
		text("It is over. %s is in the hands of the %s." % [t.name, G.world.nation(t.owner).name], v)
		button("Close", close, null, false, false)
		return
	for l in SiegeJobs.report(t): text(l, v)
	head("What you can do", v)
	var jobs := SiegeJobs.list(t)
	if jobs.is_empty(): text("This is not your siege.", v)
	for j in jobs:
		var why := SiegeJobs.block(t, j)
		button("%s%s%s" % [j.text, "   %d %s" % [j.cost, j.coin] if j.cost > 0 else "", "   %d hour%s" % [j.hours, "" if j.hours == 1.0 else "s"] if j.hours > 0.0 else ""], func(): SiegeJobs.act(t, j), v, why != "")
		if why != "" or j.note != "": text(j.note if why == "" else why, v, 13)
	if not t.siege.log.is_empty(): head("So far", v)
	for l in t.siege.log: text("Day %d, %02d:00   %s" % [int(l.h / 24) + 1, int(l.h) % 24, l.text], v, 13)
	button("Close", close, null, false, false)

# ---------------------------------------------------------------- hamlets
var _hamlet_of := {}
func open_hamlet(h: Dictionary) -> void:
	_hamlet_of = h
	open(_hamlet_panel, Vector2(780, 560))
func _hamlet_panel() -> void:
	var h := _hamlet_of
	head(Hamlets.title(h))
	var v := scroll()
	if h.get("folk", "") == "wood": text(Marks.folk(G.world, h), v)
	elif h.empty > 0.0: text("Doors stand open. Somebody left bread on the table. They fled the soldiers, and should be back in about %d days." % ceili(h.empty), v)
	else:
		text("%s speaks for the %d houses here. They live by %s. %s" % [h.face, h.houses, Hamlets.KINDS[h.kind].trade, "Their barn is nearly empty." if h.stores < 20.0 else "The barn is full." if h.stores > 75.0 else "The barn is half full."], v)
		text("\"%s\"" % ["We do not know you.", "You are the one who stops to talk.", "Sit down. You have earned a chair here."][0 if h.right < 15.0 else 1 if h.right < Hamlets.HOME else 2], v)
		text(Companies.at_home(G.world, Companies.key(h)), v)
		if h.has("folk"): text(Marks.folk(G.world, h), v)
		if Hamlets.fenced(h): text("There is a fence round it. Soldiers get less out of a place with a fence, and its bread and its young people go to %s." % G.world.s.setts[G.world.s.counties[h.county].seat].name, v)
		text("You have hearthright here: %s, whoever rules the county." % DB.mods_text(Hamlets.KINDS[h.kind].mods) if Hamlets.home(h) else "Hearthright: %d of %d. It would give you %s, whoever rules the county." % [maxf(h.right, 0.0), Hamlets.HOME, DB.mods_text(Hamlets.KINDS[h.kind].mods)], v, 13)
	for d in G.hamlet_deeds(h):
		if d.note != "": text(d.note, v, 13)
		button(d.text, d.do, v, d.block != "")
		if d.block != "": text(d.block, v, 13)
	button("Leave", close, null, false, false)

var _writ := ""
func open_writ(h: Dictionary) -> void:
	_writ = ""
	open_deeds("A writ for %s" % h.name, func(): return "\"What should we be known for?\" says %s. Behind the door the other eleven houses are pretending not to listen." % h.face if _writ == "" else "\"%s. Good. And what do we build first? We can afford one thing, and we would like it to have a roof.\"" % DB.SKILL_NAMES[_writ], func(): return _writ_deeds(h))
func _writ_deeds(h: Dictionary) -> Array:
	if _writ == "": return Founding.themes(G.world, h, G.hero.h.skills).map(func(k): return {"text": DB.SKILL_NAMES[k], "note": "The tradition of this county." if k == G.world.s.counties[h.county].theme else "", "block": "", "do": func():
		_writ = k
		open(_deeds_panel, Vector2(820, 560))})
	var teach := ["It teaches %s." % DB.ABILITIES[DB.ability_of(_writ, DB.SITE_ABILITY)].name, "It makes wares of its own.", "It trains a soldier of its own: %s." % DB.TROOPS["t_" + _writ].name]
	return range(3).map(func(i): return {"text": DB.SITES[_writ][i][0], "note": "%s %s, for as long as we hold it." % [teach[i], DB.mods_text(DB.SITES[_writ][i][1])], "block": "", "do": G.found_village.bind(h, _writ, i)})

# ---------------------------------------------------------------- your company
func open_company() -> void: open(_company_panel, Vector2(980, 740))
func _company_panel() -> void:
	var h: Hero = G.hero
	var c: int = h.h.get("company", 0)
	head("Your %s   %d of %d" % [Company.TIERS[c].name.to_lower(), h.followers(), h.retinue_cap()])
	var due := Company.upkeep(h)
	text("%s%s" % ["It costs %d gold a day to feed and pay. " % due if due > 0 else "", "To become a %s: %s." % [Company.TIERS[c + 1].name, Company.TIERS[c + 1].need] if c < 3 else ""], null, 14)
	var v := scroll()
	if h.h.retinue.is_empty(): text("Nobody follows you yet. Taverns are full of people who might.", v)
	for m in h.h.retinue.duplicate():
		text("%s   %s%s" % [col(Company.full(m), Color.GOLD if Company.grade(m) >= 3 else Color.WHEAT), Company.title(m), "   from %s" % Shore.sett(G.world, m.home, m.get("far", false)).get("name", "far away") if m.has("home") else ""], v)
		var line := "Battles %d   Hopes %d" % [m.get("seen", 0), m.get("hopes", 0)]
		if m.has("deed"): line += "   Known for: " + m.deed
		if m.has("until"): line = "Hired, for %d more hours" % (m.until - G.world.s.hour)
		if m.has("away"): line = "Away for %d more hours%s" % [m.away.until - G.world.s.hour, ", on a job" if m.away.why == "job" else ""]
		text(line, v, 13)
		if Company.grade(m) >= 2 and not m.has("spec"):
			var r := row(v)
			for k in Company.choices(m): button("%s: %s" % [Company.SPECS[k].name.capitalize(), Company.SPECS[k].desc], func():
				m["spec"] = k
				G.field.sync_retinue(), v)
		var q: Dictionary = m.get("wish", {})
		if not q.is_empty() and not q.get("done", false):
			text(col("%s %s" % [m.name, q.text], Color.LIGHT_GREEN), v, 14)
			if q.kind == "money": button("Give 120 gold", func(): Company.grant(G.world, h, m), v, h.h.gold < q.gold)
			elif q.kind == "leave" and not m.has("away"): button("Let them go for three days", func():
				Company.grant(G.world, h, m)
				G.field.sync_retinue(), v)
		if Company.can_send(h, m) and not h.h.contracts.is_empty():
			for j in h.h.contracts.filter(func(c): return c.type in ["clear", "courier", "slay", "scout"]).slice(0, 3): button("Send them, with three others: %s" % j.text, func():
				Company.send(G.world, h, m, j, 20.0 + 0.004 * G.world.s.setts[j.from].pos.distance_to(G.quest_spot(j).get("pos", G.world.s.setts[j.from].pos)))
				G.field.sync_retinue(), v)
	button("Close", close, null, false, false)

func open_callers() -> void: open(_callers_panel, Vector2(760, 560))
func _callers_panel() -> void:
	head("Those who came home")
	text("They went first because you asked. Some of them would go again.")
	var v := scroll()
	for m in G.hero.h.get("callers", []).duplicate():
		button("%s, %s, from %s. Take them on (%d of %d)" % [Company.full(m), DB.TROOPS[m.type].name.to_lower(), Shore.sett(G.world, m.home, m.get("far", false)).get("name", "far away"), G.hero.followers(), G.hero.retinue_cap()], func():
			G.hero.h.callers.erase(m)
			G.hero.h.retinue.append(m)
			G.field.sync_retinue(), v, G.hero.followers() >= G.hero.retinue_cap())
	button("Thank them all, and let the rest go home", func():
		G.hero.h.erase("callers")
		close(), null, false, false)

# ---------------------------------------------------------------- the forlorn hope
func open_hope() -> void: open(_hope_panel, Vector2(820, 620))
func _hope_panel() -> void:
	var L: LiveBattle = G.field.live
	head("Call a forlorn hope")
	if L == null or L.my_side < 0 or not L.staged():
		text("There is no assault here to lead one in.")
		button("Close", close, null, false, false)
		return
	var who := Hope.volunteers(L, L.my_side)
	var rec: Dictionary = G.hero.h.get("hopes", {})
	text("Volunteers who go first into the worst of it. Taking them leaves a hole in the line.%s" % ("" if rec.is_empty() else "   You have led %d, and brought home %d of %d." % [rec.led, rec.home, rec.sent]))
	if L.hope and L.hope.over == "": text("Your hope is already out: %s." % Hope.JOBS[L.hope.job].name.to_lower())
	elif who.is_empty(): text(col("You raise your standard, and nobody near you steps forward.", Color.TOMATO))
	else:
		text(col("%d step forward." % who.size(), Color.LIGHT_GREEN))
		for k in Hope.open_to(L, L.my_side): button("%s.   If it works, %s." % [Hope.JOBS[k].name, Hope.JOBS[k].gain], func():
			L.hope = Hope.new()
			L.hope.start(L, L.my_side, k, who, true)
			G.say("Follow me!", Color.AQUAMARINE)
			close(), null, false, false)
	button("Not now", close, null, false, false)

func _site_unlock(t: Dictionary) -> String:
	match int(t.site):
		0:
			var a: Dictionary = DB.ABILITIES[DB.ability_of(t.theme, 2)]
			return "Sanctum: holding it unlocks %s. %s (needs %s 12)" % [a.name, a.desc, DB.SKILL_NAMES[t.theme]]
		1:
			var s := "Workshop: fine wares of this tradition"
			for k in DB.ARROWS:
				if DB.ARROWS[k].get("theme", "") == t.theme: s += "; unlocks %s" % DB.ARROWS[k].name
			return s
	return "Barracks: %s fight in our armies and can join your retinue" % DB.many(DB.TROOPS["t_" + t.theme].name)

# ---------------------------------------------------------------- character
func _field_camp_panel() -> void:
	head("Make camp")
	text("Rest for %d hours. Recover stamina and up to half your mana." % G.CAMP_HOURS)
	text("Herbs in your pack   %d%s" % [G.hero.h.herbs, "   Somebody has made soup. Nobody saw who." if G.soup() else ""])
	var late := Keepsakes.night(G.world)
	for use_herb in [false, true]:
		var label := "Rest with an herb" if use_herb else "Rest"
		button("%s  ·  Recover up to %d%% health" % [label, roundi(100 * G.hero.camp_recovery(use_herb or G.soup()))], func():
			if late: open(Keepsakes.watch_panel.bind(self, use_herb), Vector2(560, 470))
			elif G.camp_rest(use_herb): close(), null, use_herb and G.hero.h.herbs < 1, false)
	button("Leave", close, null, false, false)

func open_character() -> void: open(_char_panel, Vector2(1240, 820))
func _leaves(now: String) -> void: # the character is several pages
	var r := row()
	for q in [["Character", open_character], ["Crafts and scars", open_crafts], ["Words", open_words], ["Lessons", open_school], ["Orders", open_orders], ["Keepsakes", Keepsakes.open]]:
		button(q[0], func():
			q[1].call()
			_tab = "character", r, q[0] == now, false)

func open_crafts() -> void: open(_crafts_panel, Vector2(1080, 800))
func _crafts_panel() -> void:
	var h: Dictionary = G.hero.h
	_leaves("Crafts and scars")
	var v := scroll()
	head("Crafts", v)
	text("No stone holds these and no army can take them. New and difficult work teaches the most.", v, 13)
	for k in Crafts.LIST:
		var q := Crafts.rec(h, k)
		var most := Crafts.roof(h, k)
		var line := "%d/%d" % [q.xp, Crafts.need(q.rank)] if q.rank < most else "As far as you can go alone" if most < Crafts.TOP else "Mastered"
		text("[b]%s[/b]  Rank %d   %s\n%s" % [Crafts.LIST[k].name, q.rank, col(line, Color.GRAY), col(Crafts.LIST[k].desc + " " + Crafts.LIST[k].how, Color.GRAY)], v, 14)
		if q.rank >= 3 and most < Crafts.TOP:
			var who := Crafts.living(G.world, k)
			text("Nobody alive knows the rest of it. Something may be left in a ruin." if who.is_empty() else "People say %s of %s knows the rest." % [Folk.person(G.world, who[0].pid).name, G.world.s.setts[who[0].sid].name], v, 13)
	head("Weaves", v)
	if h.get("weaves", []).is_empty(): text("Two skills can meet in one hand. You have not seen anybody do it yet. Other Freehands do.", v, 13)
	for k in h.get("weaves", []):
		var q: Dictionary = Crafts.WEAVES[k]
		text("%s. %s   %s" % [col(q.name, Color.GOLD if Crafts.woven(h, k) else Color.GRAY), q.desc, "" if Crafts.woven(h, k) else "Needs %s %d and %s %d." % [DB.SKILL_NAMES.get(q.a, ""), q.la, DB.SKILL_NAMES.get(q.b, Crafts.LIST.get(q.b, {"name": ""}).name), q.lb]], v, 14)
	head("Scars", v)
	if h.get("scars", []).is_empty(): text("None that show.", v, 13)
	for i in h.get("scars", []).size():
		var s: Dictionary = Crafts.SCARS[h.scars[i].kind]
		text("%s. %s  %s" % [col(s.name, Color.SALMON), s.desc, col(DB.mods_text(s.mods), Color.GRAY)], v, 14)
		button("Treat it yourself: a day", G.treat_scar.bind(i), v, G.craft("medicine") < 4 or G.in_danger())
	head("At a fire", v)
	var r := row(v)
	for k in ["health", "mana"]: button("Brew a %s potion: 3 herbs" % k, G.brew.bind(k), r, h.herbs < 3 or G.in_danger())
	button("Close", close, null, false, false)

var _say := {"verb": "burn", "shape": "bolt", "bind": "now", "price": "mana"}
func open_words() -> void: open(_words_panel, Vector2(1080, 800))
func _words_panel() -> void:
	var h: Dictionary = G.hero.h
	_leaves("Words")
	var v := scroll()
	text("A spell is a sentence: what, where, when, and what you will give for it. Speak it with  [Y]. Change sentence with  [U].", v)
	var pick := func(title: String, key: String, all: Dictionary, ok: Callable, tell: Callable) -> void:
		head(title, v)
		var r := HFlowContainer.new()
		v.add_child(r)
		for k in all:
			if not ok.call(k): continue
			button(("[x] " if _say[key] == k else "") + tell.call(k), func(): _say[key] = k, r)
	pick.call("What", "verb", Sentences.VERBS, func(_k): return true, func(k): return k + (" (quiet)" if Sentences.voice(G.world, h, k) == "" else ""))
	var from := Sentences.voice(G.world, h, _say.verb)
	text("%s %s" % [Sentences.VERBS[_say.verb].text, "It comes from %s." % from if from != "" else "It is quiet. You need %s 12, and a sanctum of that tradition on your side." % DB.SKILL_NAMES[Sentences.VERBS[_say.verb].theme]], v, 13)
	pick.call("Where", "shape", Sentences.SHAPES, func(k): return k in Sentences.words(h), func(k): return "%s: %s" % [k, Sentences.SHAPES[k].text])
	pick.call("When", "bind", Sentences.BINDS, func(k): return k in Sentences.words(h), func(k): return Sentences.BINDS[k].text)
	pick.call("Paid with", "price", Sentences.PRICES, func(_k): return true, func(k): return Sentences.PRICES[k].text)
	text("Words you have not found: %d. Marvels, old shrines and the Tenth Chair have them." % Sentences.unknown(h).size(), v, 13)
	var mine: Array = h.get_or_add("sentences", [])
	button("Learn it by heart: %s (%d %s)" % [Sentences.text(_say), Sentences.cost(G.hero, _say), "mana" if _say.price != "health" else "health"], func():
		mine.append(_say.duplicate())
		h["said"] = mine.size() - 1, v, mine.size() >= 6)
	head("By heart", v)
	for i in mine.size():
		var r := row(v)
		text(("> " if i == h.get("said", 0) else "") + Sentences.text(mine[i]), r, 14)
		button("Use", func(): h["said"] = i, r)
		button("Forget", func():
			mine.remove_at(i)
			h["said"] = 0, r)
	button("Close", close, null, false, false)

var _paying := {}
func open_price(s: Dictionary, p: Dictionary) -> void:
	_paying = {"s": s, "p": p}
	open(_price_panel, Vector2(760, 400))
func _price_panel() -> void:
	var p: Dictionary = _paying.p
	head("The price is %s" % p.name)
	text("You will not know %s of %s when you next see them. What they said, what you did for them, why it mattered. They will still know you. It is written in your journal, in handwriting you will not trust." % [p.name, G.world.s.setts[p.sid].name])
	if not p.mem.is_empty(): text("The last thing they remember of you: \"%s\"" % p.mem[0].text, null, 14)
	button("Say it anyway", func():
		close()
		p["forgotten"] = true
		G.hero.h.get_or_add("forgotten", []).append({"name": p.name, "sid": p.sid, "h": G.world.s.hour})
		G.field.sentences.speak(_paying.s, true), null, false, false)
	button("No. Not that", close, null, false, false)

func open_school() -> void: open(_school_panel, Vector2(980, 760))
func _school_panel() -> void:
	var h: Dictionary = G.hero.h
	_leaves("Lessons")
	var v := scroll()
	if h.get("lessons", []).is_empty(): text("Nothing yet that is worth teaching. Hold a breach, bring a beaten company home, do something with a bow that people talk about.", v)
	for l in h.get("lessons", []):
		var q: Dictionary = School.KINDS[l.kind]
		var k := School.strength(G.world, l, G.nation())
		text("%s, from %s. %s" % [col(l.name, Color.GOLD), l.where, q.text], v)
		text("You could do it anywhere, for anybody." if l.dry else "The word behind it comes from %s.%s" % [School.hearth(G.world, l) if School.hearth(G.world, l) != "" else "nowhere anybody can name", "" if k >= 1.0 else " That stone is not ours now, and most of it has gone quiet. Somebody you taught may still have the rest."], v, 13)
		button("Your side drills this" if h.get("drill", "") == l.kind else "Drill your side in this instead", func(): h["drill"] = l.kind, v, h.get("drill", "") == l.kind)
	head("Those you taught", v)
	for q in School.pupils(G.world):
		text("%s of %s: %s. %s" % [q.name, G.world.s.setts[q.sid].name, q.lesson.name, {"student": "Still falling over.", "watch": "Drills the watch there.", "host": "Commands a host of the %s." % G.world.nation(q.nation).name, "dead": "Dead."}[q.state] + (" " + q.change.capitalize().left(1) + q.change.substr(1) + "." if q.change != "" else "")], v, 14)
	button("Close", close, null, false, false)

func open_orders() -> void: open(_orders_panel, Vector2(980, 760))
func _orders_panel() -> void:
	var h: Dictionary = G.hero.h
	_leaves("Orders")
	var v := scroll()
	for id in Brotherhoods.LIST:
		var q: Dictionary = Brotherhoods.LIST[id]
		var k := Brotherhoods.rank(h, id)
		var at := Brotherhoods.houses(G.world, id)
		text("%s  %s\n%s %s" % [col(q.name, Color.GOLD if k >= 0 else Color.WHEAT), "%s, %.0f" % [Brotherhoods.RANKS[k][1], Brotherhoods.standing(h, id)] if k >= 0 else "", q.what, col(q.gift, Color.GRAY)], v, 14)
		text("Houses in %s." % " and ".join(at.map(func(s): return G.world.s.setts[s].name)) if not at.is_empty() else "Every house they had is ash.", v, 13)
	button("Close", close, null, false, false)

func sentence_of(verb: String) -> Dictionary: # do you say this word at all?
	for s in G.hero.h.get("sentences", []): if s.verb == verb: return s
	return {}
func _houses(v: Node, t: Dictionary) -> void: # orders that keep a house here
	for id in Brotherhoods.here(G.world, t.id):
		var q: Dictionary = Brotherhoods.LIST[id]
		head(q.name, v)
		text("%s They keep a house here with a green door." % q.what, v, 13)
		if Brotherhoods.rank(G.hero.h, id) < 0:
			var why := Brotherhoods.block(G.world, G.hero.h, id)
			button("Knock, and ask to join" if why == "" else why, G.join_order.bind(id), v, why != "")
		else:
			_split(v, id)
			var can := G.order_favour(id, t)
			var soon: bool = G.world.s.hour < G.hero.h.get("favours", {}).get(id, -999.0) + 144.0
			if id == "quiet": button("See the one in the back room", open_fence.bind(t.id), v, false, false)
			if can != "": button(can if not soon else "They have done enough for you this week", G.ask_favour.bind(id, t), v, soon)

func _split(v: Node, id: String) -> void: # the day on which they cannot agree, and you are one of them
	if not Powers.arguing(G.world, id): return
	var q := Powers.split(id)
	text(col(leaned(Powers.called(G.world, id, q.ask)), Color("#d5c7a5")), v, 15)
	for k in ["a", "b"]: button("\"%s\"" % q[k].say, G.order_side.bind(id, k), v)
	text(col("They will settle it without you, in %s." % _days(G.world.s.splits[id].h + Powers.TALK * 24.0 - G.world.s.hour), Color.GRAY), v, 13)

func _char_panel() -> void:
	var h: Hero = G.hero
	_leaves("Character")
	head("%s, level %d %s    (%d / %d xp)" % [h.h.name, h.h.level, DB.BACKGROUNDS[h.h.bg].name, h.h.xp, h.need_level()])
	var cols_ := row()
	cols_.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 360
	cols_.add_child(left)
	text("Attribute points: %s" % col(str(h.h.attr_points), Color.GOLD), left)
	for a in DB.ATTRS:
		var r := row(left)
		text("%s %d\n%s" % [a.capitalize(), h.h.attrs[a], col(DB.ATTR_HELP[a], Color.GRAY)], r, 13)
		button("+", func():
			h.h.attrs[a] += 1
			h.h.attr_points -= 1
			h.refresh(G.world), r, h.h.attr_points <= 0)
	text("Health %d   Mana %d   Stamina %d\nArmour %d (%d%% less damage)   Crit %d%%\nRetinue %d / %d" % [h.st("max_hp"), h.st("max_mp"), h.st("max_sp"), h.st("armor"), 100 - 10000.0 / (100.0 + h.st("armor")), h.st("crit") * 100, h.followers(), h.retinue_cap()], left)
	text(col("ABILITIES", Color.GOLD) + "  click to place in the first free slot, or remove", left, 13)
	var av := scroll(left)
	for id in h.known:
		var a: Dictionary = DB.ABILITIES[id]
		var at: int = h.h.hotbar.find(id)
		var b := button("%s%s" % ["[%d] " % (at + 1) if at >= 0 else "", a.name], func():
			if at >= 0: h.h.hotbar[at] = ""
			else:
				var fr: int = h.h.hotbar.find("")
				if fr >= 0: h.h.hotbar[fr] = id
				else: G.say("Remove one from the bar first", Color.GRAY), av)
		b.tooltip_text = "%s\n%s" % [a.desc, {"skill": "From skill", "night": "From a night a very long time ago, with a book"}.get(h.known[id], "From holding " + h.known[id])]
		b.add_theme_color_override("font_color", DB.COLORS[a.skill])
	var v := scroll(cols_)
	head("Minor skills", v)
	var benefits := {
		"trailcraft": "Discover places to reduce rough-ground slowdown. Penalty reduced by %d%%." % roundi((h.minor_rank("trailcraft") - 1) * 12.5),
		"foraging": "Gather wild plants. Yield per patch %d  ·  Herbs in your pack %d." % [h.forage_yield(), h.h.herbs],
		"camping": "Rest outdoors [K]. Recover up to %d%% health before using an herb." % roundi(h.camp_recovery(false) * 100),
	}
	for k in Hero.MINOR_SKILLS:
		var progress: Dictionary = h.h.minor_skills[k]
		var xp := "%d/%d XP" % [progress.xp, h.minor_need(k)] if progress.rank < Hero.MAX_MINOR_RANK else "Mastered"
		text("[b]%s[/b]  Rank %d  ·  %s\n%s" % [Hero.MINOR_SKILLS[k], progress.rank, xp, col(benefits[k], Color.GRAY)], v, 14)
	head("Traditions", v)
	for k in DB.SKILLS:
		var s: Dictionary = h.h.skills[k]
		text("%s  [b]%d[/b]   %s   %s" % [skill(k), s.lvl, col("%d/%d" % [s.xp, h.need(s.lvl)], Color.GRAY), col("power x%.2f" % (h.power(k) if k != "command" else 1.0 + h.st("retinue_dmg")), Color.LIGHT_GREEN)], v)
		text(col(DB.SKILL_HELP[k], Color.GRAY), v, 12)
		var pr := GridContainer.new()
		pr.columns = 4
		v.add_child(pr)
		for t in 4:
			for c in 2:
				var id := "%s:%d:%d" % [k, t, c]
				var perk := Perks.get_perk(id)
				var owned: bool = id in h.h.perks
				var can: bool = s.lvl >= Perks.LEVELS[t] and not h.has_tier(k, t)
				var b := button("%d: %s%s" % [Perks.LEVELS[t], perk[0], "\n" + DB.mods_text(perk[1]) if can else ""], func():
					h.h.perks.append(id)
					h.refresh(G.world), pr, not can)
				b.tooltip_text = DB.mods_text(perk[1]) + ("" if owned or can else "\n(needs %s %d, and only one of each pair)" % [DB.SKILL_NAMES[k], Perks.LEVELS[t]])
				b.custom_minimum_size.x = 196
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.add_theme_font_size_override("font_size", 12)
				if owned: b.add_theme_color_override("font_disabled_color", Color.GOLD)
				elif can: b.add_theme_color_override("font_color", Color.LIGHT_GREEN)
	button("Close", close, null, false, false)

func open_inventory() -> void: open(_inv_panel, Vector2(1100, 780))
func _inv_panel() -> void:
	var h: Hero = G.hero
	head("Gear    %d gold" % h.h.gold)
	var lr := row()
	for i in 3:
		var set_up: bool = h.h.loadouts[i].has("gear") or i == h.h.loadout
		var b := button("%s%s" % [h.loadout_name(i), "  (in use)" if i == h.h.loadout else "" if set_up else "  (new: copies this one)"], func(): _switch(i), lr, i == h.h.loadout)
		b.tooltip_text = "Equipment, ability bar, arrows and whether your bow is out"
	var nm := LineEdit.new()
	nm.placeholder_text = "Name this loadout"
	nm.text = h.h.loadouts[h.h.loadout].get("name", "")
	nm.max_length = 16
	nm.custom_minimum_size.x = 190
	nm.text_changed.connect(func(s): h.h.loadouts[h.h.loadout]["name"] = s)
	lr.add_child(nm)
	text(col("Changes below belong to the loadout in use. [V] swaps between them, even in a fight. The ability bar is set under [C].", Color.GRAY), null, 13)
	var v := scroll()
	for s in DB.SLOTS:
		var it: Variant = h.h.gear.get(s)
		var gr := row(v)
		text("%s: %s" % [s.capitalize(), _item(it) if it else col("empty", Color.GRAY)], gr)
		if it: button("Take off", func():
			h.unequip(s)
			if s == "bow": G.field.player.using_bow = false
			h.refresh(G.world)
			G.field.player.show_gear(), gr)
	if h.two_handed(): text(col("A two-handed weapon leaves no hand for a shield; the off-hand's bonuses still count.", Color.GRAY), v, 12)
	head("Bag", v)
	text("Grain  %d / 60" % h.h.get("grain", 0), v, 14)
	var recovered: Dictionary = h.h.get("recovered_grain", {})
	if not recovered.is_empty():
		text("Relief grain  %d sacks from %s. Unload at a friendly town square." % [ceili(recovered.food), recovered.name], v, 14)
	if h.h.bag.is_empty(): text("Nothing. Clear sites, win battles or visit merchants.", v)
	for it in h.h.bag.duplicate():
		var r := row(v)
		text(_item(it) + (col("   kept for a loadout", Color.WHEAT) if h.in_loadout(it) else ""), r)
		button("Equip", func():
			h.equip(it)
			h.refresh(G.world)
			G.field.player.show_gear(), r)
	button("Close", close, null, false, false)

func _switch(i: int) -> void:
	var p: Player = G.field.player
	if G.hero.h.loadouts[i].has("gear"): p.swap_loadout(i)
	else: G.hero.use_loadout(i, p.using_bow, G.world)

func _item(it: Dictionary) -> String:
	var lines := DB.item_text(it).split("\n")
	return "%s   %s\n%s" % [col(it.name, DB.RARITY_COLORS[it.rarity]), col(lines[0], Color.GRAY), lines[1] if lines.size() > 1 else ""]

# ---------------------------------------------------------------- realm: where your power comes from
func open_realm() -> void: open(_realm_panel, Vector2(1100, 800))
func _realm_panel() -> void:
	var w: World = G.world
	var b := w.boons(G.nation())
	var lv := G.hero.levels()
	head("What the realm gives you")
	text("Stars mark what suits your skills. Your soldiers get about a third of these. Lose the land and you lose the boon.", null, 13)
	var v := scroll()
	for tier in [["province", "Relics of whole provinces"], ["accord", "Accords (two matching counties)"], ["county", "County doctrines"], ["settlement", "Settlements"]]:
		var list: Array = b.list.filter(func(e): return e.tier == tier[0])
		if list.is_empty(): continue
		list.sort_custom(func(x, y): return Boons.fit(x.mods, lv) * x.k > Boons.fit(y.mods, lv) * y.k)
		head(tier[1], v)
		for e in list: text("%s%s   %s" % [stars(Boons.fit(e.mods, lv) * e.k), col(e.name, DB.COLORS[e.theme]), DB.mods_text(e.mods, e.k * w.diff().boon)], v, 13)
	head("What the others have", v)
	if w.diff().ward > 0.0: text("Their soldiers resist what their land teaches. Take it and the resistance fades.", v)
	if w.diff().ward > 0.0: for n in Realms.living(w).filter(func(x): return x.id != G.nation()):
		var eb := w.boons(n.id)
		var th: Array = DB.SKILLS.duplicate()
		th.sort_custom(func(x, y): return eb.wards[x] > eb.wards[y])
		text("%s%s: " % [col(n.name, n.color.lightened(0.4)), _standing(n.id)] + ", ".join(th.slice(0, 6).map(func(k): return "%s %d%%" % [skill(k), minf(eb.wards[k] * w.diff().ward, 0.6) * 100])), v)
	else: text("On Story difficulty the enemy gains no resistances.", v)
	button("Close", close, null, false, false)

func open_journal() -> void: open(_journal_panel, Vector2(900, 740))
func _journal_panel() -> void:
	head("Journal")
	var v := scroll()
	if not Chamber.seal(G.world).is_empty(): button("The council: you hold the seal of the %s" % Chamber.seal(G.world).office, open_chamber, v, false, false)
	_dates(v)
	_wonder(v)
	_known(v)
	_post(v)
	_threads(v)
	head("Contracts", v)
	if G.hero.h.contracts.is_empty(): text("None. Tavern keepers know who is paying.", v)
	for c in G.hero.h.contracts.duplicate():
		var r := row(v)
		text("%s%s   %s" % [c.text, " (%d/%d)" % [c.n, c.need] if c.has("need") else "", col("%d gold, %d influence" % [c.gold, c.inf], Color.GRAY)], r)
		button("Show on map", func(): show_quest(c), r)
		button("Abandon", func(): G.hero.h.contracts.erase(c), r)
	Strangers.panel(v, self)
	Keepsakes._eleventh(self, v, G.world)
	Keepsakes._elsewhere(self, v, G.world)
	_summons(v)
	_menace(v)
	_word(v)
	_strike(v)
	_letters(v)
	_campaign(v)
	_charters(v)
	_keys(v)
	_hand(v)
	_annals(v)
	var crates: Array = Shore.home(G.world).get("crates", [])
	if not crates.is_empty(): head("Sent over the sea", v)
	for c in crates.slice(-3):
		text("%d crates of %s, %s" % [c.n, c.goods, col(Shore.where(G.world, c), Color.KHAKI)], v)
		for l in c.log: text("Day %d. %s" % [int(l.h / 24.0) + 1, l.text], v, 13)
	head("Known threats", v)
	var any := false
	for a in G.world.s.armies:
		if a.nation != G.nation() and a.known and a.order == "attack" and a.state in ["muster", "march", "siege"] and G.world.s.setts[a.target].owner == G.nation():
			any = true
			var t: Dictionary = G.world.s.setts[a.target]
			var action := "assault planned" if a.state == "siege" else "arrival expected"
			var r := row(v)
			text("The %s %s (%d men) against %s, %s in about %d hours" % [G.world.nation(a.nation).adj, a.name, a.men, t.name, action, G.eta_hours(a)], r)
			button("Mark", func(): marker = t.pos, r)
	if not any: text("None you have heard of. Taverns hear first.", v)
	if not G.world.s.get("captives", []).is_empty(): button("Decide the fate of %d captured commander%s" % [G.world.s.captives.size(), "" if G.world.s.captives.size() == 1 else "s"], open_captives, v)
	var known: Array = Comrades.ours(G.world)
	var lost: Array = G.world.s.get("comrades_lost", [])
	if not known.is_empty() or not lost.is_empty(): head("Captains who know you", v)
	for a in known.slice(0, 6): text("%s, of the %s (%d men). %s, and %s." % [col(Captains.title(a.captain), Color.WHEAT), a.name, a.men, Comrades.TEMPER[Comrades.temper(a.captain)].is.capitalize(), Comrades.how(a.captain) + ("" if Turns.fame(a.captain) == "" else ". " + Turns.fame(a.captain))], v, 14)
	for q in lost.slice(-4): text(col("%s died on day %d%s." % [q.name, int(q.h / 24.0) + 1, q.where], Color.GRAY), v, 13)
	head("Enemy commanders of note", v)
	var names: Array = G.world.s.armies.filter(func(a): return a.nation != G.nation() and (a.captain.met or a.captain.epithet != "")).map(func(a): return [a.captain, a])
	names.sort_custom(func(x, y): return x[0].rank > y[0].rank)
	if names.is_empty(): text("None has made a name yet.", v)
	for q in names.slice(0, 8):
		var c: Dictionary = q[0]
		text("%s, %s of the %s %s. %s, battles won: %d.%s" % [col(Captains.title(c), DB.COLORS[c.theme]), Captains.RANKS[c.rank].to_lower(), G.world.nation(c.nation).adj, q[1].name, skill(c.theme), c.wins, col("  Bears you a grudge.", Color.SALMON) if c.grudge > 0 else col("  Owes you their life.", Color.AQUAMARINE) if c.debt else "" if Turns.fame(c) == "" else "  %s." % Turns.fame(c)], v, 14)
	head("Assaults under way", v)
	for b in G.world.s.battles:
		if not G.world.staged(b): continue
		var t: Dictionary = G.world.s.setts[b.sid]
		var r := row(v)
		text("%s  ·  %s  ·  %d attackers / %d defenders" % [t.name, G.world.objective(b), b.atk_men, b.def_men], r)
		button("Mark", func(): marker = t.pos, r)
	text("%d people have died in this war so far." % Graves.total(G.world), v)
	head("What people say of you", v)
	text(G.standing_words() + " " + G.warrant_words() + ".", v)
	for c in G.world.s.get("clauses", []): if c.state != "void": text("Written at %s: %s. %s" % [G.world.s.setts[c.sid].name, Custody.TERMS[c.kind].text, col("Broken. Go back and make them keep it.", Color.SALMON) if c.state == "broken" else "Kept so far."], v, 13)
	head("News that has reached you", v)
	var here: Vector2 = G.world.s.get("fire", Vector2.ZERO)
	for q in News.known(G.world, here).slice(0, 10): text("%s  %s" % [col(News.age(G.world, q.h), Color.GRAY), leaned(q.text)], v, 13)
	head("Chronicle", v)
	for l in G.world.s.log.slice(0, 40): text("Day %d, %02d:00   %s" % [int(l.h / 24) + 1, int(l.h) % 24, l.text], v, 13)
	_shelf(v)
	button("Close", close, null, false, false)

func _known(v: Node) -> void: # what somebody asked you to do, and the way to the page about them
	var w: World = G.world
	for id in Powers.open(w):
		var q := Powers.rec(w, id)
		var r := row(v)
		text("%s, for %s.  %s" % [Powers.what(w, id), Powers.entry(id).face.name, col("%s left" % _days(q.task.until - w.s.hour), Color.GRAY)], r, 14)
		if q.task.has("pos"): button("Mark", func(): marker = q.task.pos, r)
	for id in Brotherhoods.LIST: if Brotherhoods.rank(G.hero.h, id) >= 0 and Powers.arguing(w, id):
		var r := row(v)
		text("%s cannot agree about something, in %s. You are one of them.  %s" % [Brotherhoods.LIST[id].name, w.s.setts[w.s.splits[id].sid].name, col("%s left" % _days(w.s.splits[id].h + Powers.TALK * 24.0 - w.s.hour), Color.GRAY)], r, 14)
		button("Mark", func(): marker = w.s.setts[w.s.splits[id].sid].pos, r)
	var n := Powers.known(w, G.hero.h).size()
	if n > 0: button("People who know me", func(): open(_known_panel, Vector2(860, 760)), v, false, false)
func _wonder(v: Node) -> void: # questions, in your own hand. It never says what to do next
	var w: World = G.world
	if not Between.on(w): return
	var some := Between.open(w)
	var old := Between.closed(w)
	if some.is_empty() and old.is_empty(): return
	head("Things I am wondering about", v)
	for id in some:
		var r := Between.rec(w, id)
		text(col(Between.entry(id).q.format(Between.names(w, id)), Color("#f1e3bd")), v, 16)
		for q in r.notes.slice(-4): text("%s  %s" % [col("Day %d." % (int(q[0] / 24.0) + 1), Color.GRAY), q[1]], v, 13)
		if not Prefs.remind: continue
		var line := row(v)
		var at_: Vector2 = Between.spot(w, id)
		text(col("%s%s" % [w.nearest_sett(at_).name, "" if Between.left(w, id) > 5.0 else ". It will not wait for ever"], Color.GRAY), line, 13)
		button("Mark", func():
			marker = at_
			G.say("It is on your compass", Color.WHEAT), line)
	for id in old.slice(-8): text("[s]%s[/s]\n%s" % [col(Between.entry(id).q.format(Between.names(w, id)), Color.GRAY), col(Between.thought(w, id), Color("#b9ab8c"))], v, 13)
func _post(v: Node) -> void: # what you have sent, and nobody has answered
	var all := Post.sent(G.world).filter(func(q): return not q.has("host")) # letters to a host are further down, with what is in them
	if all.is_empty(): return
	head("On the road", v)
	for q in all: text("To %s: %s.  %s" % [q.to, q.what, col("A rider should have been there by now" if q.late else "about %d hours yet" % ceili(q.due - G.world.s.hour), Color.SALMON if q.late else Color.GRAY)], v, 13)
func _known_panel() -> void: # a name, where you met, and what they would remember. No bars, and no numbers
	head("People who know me")
	var v := scroll()
	for q in Powers.known(G.world, G.hero.h):
		var r := row(v)
		text("%s%s\n%s" % [col(q.name, Color("#f1e3bd")), col(", " + q.place, Color.GRAY) if q.place != "" else "", col(leaned(q.text), Color("#d5c7a5"))], r, 15)
		if q.sid >= 0: button("Mark", func(): marker = G.world.s.setts[q.sid].pos, r)
	button("Close", open_journal, null, false, false)

func _dates(v: Node) -> void: # the almanac, and what is on
	var w: World = G.world
	if Soundings.on(w) and Soundings.says(w) != "":
		var r := row(v)
		text(Soundings.says(w), r, 14)
		button("Mark", func():
			marker = Soundings.at(w)
			G.say("It is on your compass", Color.WHEAT), r)
	if not Tale.on(w): return
	head("%s, %d" % [Almanac.said(w), Almanac.FIRST + Almanac.year(w)], v)
	if Book.open(w): button("The Book of Nights: %s of ninety-six" % Story.spell(Book.count(w)), func(): open(_book_panel, Vector2(1080, 800)), v, false, false)
	for q in Story.dates(w):
		var r := row(v)
		text("%s  %s" % [q.text, col("Tonight is the last of it." if q.left < 1.0 else "%d days more." % ceili(q.left), Color.GRAY)], r, 14)
		if q.q.get("at", "") != "you" and q.rec.pos != Vector2.INF: button("Mark", func():
			marker = q.rec.pos
			G.say("It is on your compass", Color.WHEAT), r)
	for id in Almanac.FEASTS:
		var left := Almanac.until(w, id)
		if left > 0 and left <= 6: text(col("%s: %s." % ["Tomorrow" if left == 1 else "In %s days" % Story.spell(left), Almanac.FEASTS[id][2]], Color.GRAY), v, 13)
func _book_panel() -> void: # ninety-six ruled lines, in a clerk's hand
	var w: World = G.world
	head("The Book of Nights")
	text(col("A year has ninety-six nights. Each of them wants a place that will sit up, and nobody can be told to. %s." % ["Every line is full"] if Book.count(w) >= Book.LINES else "A year has ninety-six nights. Each of them wants a place that will sit up, and nobody can be told to. Still empty: %s." % Story.spell(Book.LINES - Book.count(w)), Color.GRAY))
	var v := scroll()
	for s in 4:
		head(Country.SEASONS[s].capitalize(), v)
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 26)
		v.add_child(g)
		for i in 24:
			var q := Book.on(w, s * 24 + i)
			var l := text("%s  %s" % [col("%d" % (i + 1), Color("#a5834f")), col("." .repeat(46), Color(1, 1, 1, 0.16)) if q.is_empty() else "%s  %s" % [col(q.who + ".", Color("#f1e3bd")), col(leaned(q.note), Color("#b9ad92"))]], g, 14)
			l.custom_minimum_size.x = 490
	button("Close", close, null, false, false)
static func leaned(s: String) -> String: # *so*, for a line of a panel
	var bits := s.split("*")
	var out := ""
	for i in bits.size(): out += bits[i] if i % 2 == 0 else "[i]%s[/i]" % bits[i]
	return out
func _shelf(v: Node) -> void: # what you have read, to be read again
	var w: World = G.world
	var small: Array = Eight.notes(G.hero.h)
	if not small.is_empty(): head("Things you heard, and wrote down", v)
	for q in small: text("%s   %s" % [col("%s, day %d" % [Almanac.DAYS[posmod(int(q.h / 24.0 + w.s.get("born", 0.0)), 96) % 8], int(q.h / 24.0) + 1], Color.GRAY), leaned(q.text)], v, 14)
	var had: Dictionary = G.hero.h.get("read", {})
	var ids: Array = had.keys().filter(func(id): return Library.all().has(id) and not Library.all()[id].kind in ["stone", "sign", "wall", "notice"])
	if ids.is_empty(): return
	head("What you have read", v)
	ids.sort_custom(func(a, b): return had[a] > had[b])
	var here := w.nearest_sett(w.s.get("fire", Vector2.ZERO)) if not w.s.setts.is_empty() else {}
	for id in ids.slice(0, 14):
		var r := row(v)
		text("%s   %s" % [Library.all()[id].title, col(News.age(w, had[id]), Color.GRAY)], r, 14)
		button("Read it again", func():
			close()
			Reader.open(self, Library.pages(w, here, id)), r)

func _menace(v: Node) -> void: # what is coming for you, and what you have done about it
	var w: World = G.world
	var q := Menace.now(w)
	if q.is_empty(): return
	var t: Dictionary = w.s.setts[q.sid]
	head("They are coming for %s" % t.name, v)
	if q.state == "marching": text(col("%d hosts of the %s are on their way." % [q.hosts.size(), w.nation(q.nation).name], Color.SALMON), v, 14)
	else: text("The %s march in %s. As things stand, %d host%s will come." % [w.nation(q.nation).name, _days(q.day - w.s.hour), Menace.want(w), "" if Menace.want(w) == 1 else "s"], v, 14)
	for k in Menace.WORK:
		var how: String = Menace.WORK[k].how
		text("%s  %s" % [col("undone" if q.undone.has(k) else "ready", Color.LIGHT_GREEN if q.undone.has(k) else Color.SALMON), "%s. %s" % [Menace.WORK[k].text, how % t.name if "%s" in how else how] if not q.undone.has(k) else q.undone[k].left(1).to_upper() + q.undone[k].substr(1)], v, 13)
	button("Show and mark %s" % t.name, func():
		marker = t.pos
		open_map(), v)

func _calls(v: Node, from: Vector2) -> void: # what wants somebody just now, out of the world itself
	var list := Summons.calls(G.world, from)
	if list.is_empty(): return
	head("What wants you now", v)
	for c in list.slice(0, 4):
		var r := row(v)
		text("%s%s\n%s" % [c.text, col("  %s left" % _days(c.soon), Color.SALMON if c.soon < 72.0 else Color.GRAY) if c.soon < INF else "", col(c.why, Color.GRAY)], r, 14)
		button("Mark", func(): marker = c.pos, r)

func _summons(v: Node) -> void: # one suggestion, from somebody who has noticed you
	var w: World = G.world
	var q := Summons.of(w)
	if not q.read: return
	if q.off:
		button("Ask the officers what you could do next", func():
			q.off = false
			refresh(), v)
		return
	var k := Summons.now(w)
	var from: Vector2 = G.field.flat(G.field.player.position) if G.field else Vector2.ZERO
	_calls(v, from)
	if k == "": return
	head("What you could do next", v)
	text(Summons.text(w, k, from), v)
	text(col(Summons.ABOUT[k].why, Color.GRAY), v, 13)
	var at := Summons.where(w, k, from)
	var r := row(v)
	if not at.is_empty(): button("Show and mark %s" % at.name, func():
		marker = at.pos
		open_map(), r)
	button("No more letters", func():
		q.off = true
		refresh(), r)

func _word(v: Node) -> void: # what you answer for
	for p in G.world.s.provinces:
		var q: Dictionary = p.get("vouch", {})
		if q.is_empty() or q.nation != G.nation(): continue
		var t: Dictionary = G.world.s.setts[q.sid]
		var at := Warden.level(t, q.what)
		head("Your word in %s" % p.name, v)
		text("You told the Warden that \"%s\" would do no harm. %s of %s stand at %s, and may not fall below %d in a hundred. %s left." % [Warden.EDICTS[q.kind].name, "The stores" if q.what == "bread" else "The hearts", t.name,
			col("%d" % roundi(at * 100.0), Color.LIGHT_GREEN if at > q.floor + 0.03 else Color.SALMON), roundi(q.floor * 100.0), _days(q.until - G.world.s.hour)], v, 13)
		var on := Relief.coming(G.world, t.id)
		text("Wagons are on their way there with %d food." % on.food if not on.is_empty() else "%s A Warden or a war table will send wagons, and a sack of grain can be bought in any market." % ("Bread is what it wants." if q.what == "bread" else "Hearts follow bread, slowly, and jump when somebody is seen to bring it. Its people have other troubles as well, if you ask."), v, 13)
		button("Mark %s" % t.name, func(): marker = t.pos, v)

func _strike(v: Node) -> void:
	var w: World = G.world
	var q := Strike.now(w)
	if q.is_empty():
		var last: Dictionary = w.s.get("strike", {})
		if last.get("work", 0.0) > w.s.hour: text(col("The %s of %s are working nights: %s, for %s." % [Strike.TRADES[last.trade].who, w.s.setts[last.sid].name, Strike.TRADES[last.trade].good, _days(last.work - w.s.hour)], Color.LIGHT_GREEN), v, 13)
		return
	var t: Dictionary = w.s.setts[q.sid]
	head(Strike.TRADES[q.trade].head % t.name, v)
	text("They have put down their tools, and %s. Left alone it will last %s." % [Strike.TRADES[q.trade].bad, _days(q.until - w.s.hour)], v, 13)
	text(col("You know why: %s. Say so on the steps of the hall." % Strike.PARTS[q.why].found, Color.LIGHT_GREEN) if Strike.known(w) else "Somebody there knows why: a clerk, a woman in the poor quarter, or the loudest one at the fire. %d of 3 asked." % q.heard.size(), v, 13)
	button("Mark %s" % t.name, func(): marker = t.pos, v)

func _keys(v: Node) -> void:
	var w: World = G.world
	var q := Keys.mine(w)
	if q.is_empty(): return
	var t: Dictionary = w.s.setts[q.sid]
	head("The keys of %s" % t.name, v)
	text("%s %s. It works at %s." % [t.name, Keys.word(q.trust), Keys.RULES[q.rule].name.to_lower()], v, 13)
	if t.has("siege"): text(col("It is besieged, and they are asking where you are.", Color.SALMON), v, 13)
	elif not q.waiting.is_empty(): text(col("%d people are waiting to be heard. They go home in %s." % [q.waiting.size(), _days(q.next - w.s.hour)], Color.WHEAT), v, 13)
	else: text("The next hearing is in %s." % _days(maxf(q.next - w.s.hour, 1.0)), v, 13)
	button("Show and mark %s" % t.name, func():
		marker = t.pos
		open_map(), v)

func _charters(v: Node) -> void: # who will not sign, and why
	var w: World = G.world
	for p in w.s.provinces:
		var q := Charter.of(w, p.id)
		if q.is_empty() or q.nation != G.nation(): continue
		var k: Dictionary = Charter.KINDS[q.kind]
		head("%s, %s" % [k.name, p.name], v)
		if q.state == "sworn":
			text("Sworn. %s%s." % [k.does.left(1).to_upper() + k.does.substr(1), ", for %s more" % _days(q.until - w.s.hour) if q.until < INF else ""], v, 13)
			continue
		for cid in q.parts:
			var x: Dictionary = q.parts[cid]
			var t: Dictionary = w.s.setts[w.s.counties[cid].seat]
			var o: Dictionary = w.s.setts[x.against]
			var g: Dictionary = Charter.GRIEVANCES[x.g]
			if x.how != "": text("%s  %s" % [col("signs", Color.LIGHT_GREEN), t.name], v, 13)
			else:
				text("%s  %s, over %s. %s" % [col("refuses", Color.SALMON), t.name, g.head, "Take back what you heard to the delegate by its hall." if x.heard else "Ask the delegate by its hall, or look for %s in %s." % [g.who, o.name]], v, 13)
				button("Mark %s" % (t if x.heard else o).name, func(): marker = (t if x.heard else o).pos, v)
		if Charter.ready(w, p.id): text("All three will sign. Tell the Warden in %s." % Warden.capital(w, p.id).name, v, 13)

func _rides(q: Dictionary) -> String: return "A rider should have been there by now." if G.world.s.hour > q.due + 1.0 else "The rider has about %d hours to go." % ceili(maxf(q.due - G.world.s.hour, 1.0))
func _letters(v: Node) -> void: # what you have in writing, and with whom
	var w: World = G.world
	var list := Letter.out(w)
	if list.is_empty(): return
	head("Your letters", v)
	for a in list: text("%s, of the %s: \"%s\" %s" % [col(a.commander, Color.WHEAT), a.name, Letter.text(w, a.letter), "On their way home, %d men." % a.men if a.letter.has("home") else "They have it, and %d men." % a.men if a.letter.has("got") else "The rider should be there by now." if a.letter.due <= w.s.hour else _rides(a.letter)], v, 14)

func _campaign(v: Node) -> void: # the one you laid, what is done for it and what is not
	var w: World = G.world
	var q := Campaign.now(w)
	if q.is_empty(): return
	var t: Dictionary = w.s.setts[q.sid]
	head("The campaign against %s" % t.name, v)
	if q.state == "marching":
		var on: Array = Campaign.marching(w)
		text("%d hosts are at it: %s." % [on.size(), ", ".join(on.map(func(a): return "%s (%d, %s)" % [a.name, a.men, {"siege": "at the walls", "fight": "fighting", "march": "on the road"}.get(a.state, "making ready")]))] if not on.is_empty() else "The hosts are getting their breath back.", v, 14)
		if q.next != q.sid: text("%s stands in the way, and comes first." % w.s.setts[q.next].name, v, 13)
	else: text("The hosts march in %s. As things stand, %d will go." % [_days(q.day - w.s.hour), Campaign.want(w)], v, 14)
	for k in Campaign.WORK:
		var ok := Campaign.done(w, k)
		text("%s  %s" % [col("done" if ok else "to do", Color.LIGHT_GREEN if ok else Color.SALMON), Campaign.WORK[k].text + (": " + Campaign.WORK[k].does if ok else ". " + (Campaign.WORK[k].how % t.name if "%s" in Campaign.WORK[k].how else Campaign.WORK[k].how))], v, 13)
	var pact := Accord.now(w)
	if not pact.is_empty(): text(col("The %s march on the same day%s." % [w.nation(pact.nation).adj, ", on %s" % w.s.setts[pact.aim].name if pact.aim >= 0 else ""], Color.LIGHT_GREEN), v, 13)
	for n in Accord.willing(w):
		text("The %s have a truce with us, and none with the %s. Their marshal is in %s, and could be asked to march on the same day." % [n.adj, w.nation(t.owner).adj, w.s.setts[n.capital].name], v, 13)
		button("Mark %s" % w.s.setts[n.capital].name, func(): marker = w.s.setts[n.capital].pos, v)
	var d := Dissent.now(w)
	if not d.is_empty():
		for s in d.sides:
			var p: Dictionary = Dissent.PLANS[s.plan]
			var seen: Dictionary = d.seen.get(s.plan, {})
			text("%s wants: %s. It works if %s%s" % [s.name, p.name.left(1).to_lower() + p.name.substr(1), p.claim, "." if seen.is_empty() else col(", and it was so when you looked." if seen.so else ", and it was not so when you looked.", Color.LIGHT_GREEN if seen.so else Color.SALMON)], v, 13)
		if d.pick == "":
			text(col("They are waiting for you in front of the hall of %s. You can see for yourself from a hollow above %s." % [w.s.setts[q.from].name, t.name], Color.WHEAT), v, 13)
			button("Mark the hollow", func(): marker = Council.place(w, t), v)
		elif d.pick != "none": text("You said: %s." % Dissent.PLANS[d.pick].name, v, 13)
	button("Show and mark", func():
		marker = t.pos
		open_map(), v)
func _days(h: float) -> String: return "%d days" % ceili(h / 24.0) if h > 24.0 else "%d hours" % maxi(ceili(h), 1)

func _hand(v: Node) -> void: # what you did, and what the war did with it
	var all: Array = G.world.s.get("ledger", [])
	head("Your hand in the war", v)
	if all.is_empty(): text("Nothing yet that a general would notice. Every county seat has a war table outside its hall. Ask there.", v, 13)
	for q in all.slice(0, 9): text("Day %d, %s: %s.%s" % [int(q.h / 24.0) + 1, G.world.s.setts[q.sid].name, q.text, col("  %s." % q.came, Color.GOLD) if q.came != "" else ""], v, 13)

# ---------------------------------------------------------------- the thread board
func _threads(v: Node) -> void:
	var list: Array = Fate.all(G.world).filter(func(f): return Fate.at_least(f, "named") or f.stage == "omens" and not Fate.found(f).is_empty())
	if list.is_empty(): return
	head("What has come looking for you", v)
	list.sort_custom(func(a, b): return _weight(a) > _weight(b))
	for f in list:
		if Callers.mine(f) and not Shore.here(G.world):
			var on := Callers.goal(G.world, f)
			text("%s  %s. %d of 12 threads.\n%s" % [col(Callers.title(f), Color.THISTLE), "It is yours", Fate.found(f).size(), col(on.text.replace("  [J]", ""), Color.WHEAT)], v)
			var both := row(v)
			button("Look closely", open_fate.bind(f), both, false, false)
			if on.has("pos"): button("Mark it on the map", func():
				marker = on.pos
				track_convoy = -1
				G.say("%s. It is on your compass" % on.text, Color.THISTLE), both, false, false)
			continue
		var r := row(v)
		var n: int = Fate.found(f).size()
		if f.stage == "omens": text("%s  %d odd thing%s, pinned close together" % [col("No name yet.", Color.THISTLE), n, "" if n == 1 else "s"], r)
		else: text("%s  %s" % [col(Fate.ALL[f.id].name, Color.THISTLE), f.tale if f.stage == "resolved" else "%d threads. It has begun." % n if Fate.active(f) else "%d threads. It has a name, and has not moved yet." % n], r)
		button("Look closely", open_fate.bind(f), r, false, false)
func _weight(f: Dictionary) -> int: return 0 if f.stage == "resolved" else (4 if Callers.mine(f) else 0) + (2 if Fate.active(f) else 1)
var _fate := {}
func open_fate(f: Dictionary) -> void:
	_fate = f
	open(_fate_panel, Vector2(980, 780))
func _fate_panel() -> void:
	var f := _fate
	var w: World = G.world.far_world if Shore.here(G.world) else G.world # stories belong to the home shore
	head(Fate.ALL[f.id].name if Fate.at_least(f, "named") else "Something without a name")
	var v := scroll()
	if Fate.at_least(f, "named"): text(Fate.ALL[f.id].page, v)
	if f.stage == "resolved": text(col(f.tale, Color.GOLD), v)
	elif Fate.at_least(f, "named"):
		var says := Callers.names(w, G.hero.h, f)
		text(col(Callers.fill(Callers.of(f).yours, says), Color.THISTLE), v)
		text(col(Callers.fill(Callers.of(f).after, says), Color.KHAKI), v)
	if f.stage != "resolved" and not Shore.here(G.world):
		var other := Callers.rival(w, f)
		var stance := row(v)
		if Callers.mine(f):
			text("%s  %s" % [col("It is yours.", Color.GOLD), Callers.goal(w, f).text.replace("  [J]", "")], stance)
			if not other.is_empty() and not f.get("forced", false): button("Leave it to %s" % other.name, func():
				Callers.hand_over(w, f)
				map_dirty = true
				G.say("You write it all down, and send it to %s. What it is after will be theirs" % other.name, Color.THISTLE)
				refresh(), stance, false, false)
		else:
			text("%s is looking into it." % other.name if f.get("stance", "") == "theirs" and not other.is_empty() else "Nobody has said that they will see to it.", stance)
			button("Take it up", func():
				Callers.take_up(w, f)
				Callers.lead(w, f)
				map_dirty = true
				refresh(), stance, false, false)
	for c in Fate.found(f): text("%s  %s" % [col("Day %d" % (int(c.get("h", 0.0) / 24.0) + 1), Color.GRAY), c.text], v)
	var gap: Array = f.clues.filter(func(c): return not c.found)
	if not gap.is_empty() and f.stage != "resolved": # where something is missing, not what
		var where := {}
		for c in gap: where[w.nearest_sett(c.pos).name] = c.get("lead", false) or where.get(w.nearest_sett(c.pos).name, false)
		var known: Array = where.keys().filter(func(k): return where[k])
		text(col("%d places on the board are empty.%s" % [gap.size(), " People have talked about %s." % ", ".join(known.slice(0, 4)) if not known.is_empty() else " Taverns would know who has been telling odd stories."], Color.GRAY), v, 13)
	if f.has("suspects") and Fate.at_least(f, "named"):
		var left := Fate.left(f)
		text("%s could still be the one.%s" % ["Only one of six people" if left.size() == 1 else "%d of six people" % left.size(), " All your threads point at %s." % Folk.person(w, left[0].pid).name if left.size() == 1 else ""], v)
		for c in f.suspects: if c.seen: text("%s: %s%s" % [Folk.person(w, c.pid).name, " ".join(["ink", "hand", "moon", "scent"].map(func(k): return Fate.ASIDE[c[k]])), "" if c in left else col("  Not them.", Color.GRAY)], v, 13)
	if f.get("settled_by", -1) >= 0: text("It was settled by %s. They will still talk about it over a drink, and they have kept their casebook." % Rivals.by_id(w, f.settled_by).name, v)
	if f.stage != "resolved":
		var list := Destinies.deeds(f)
		if not list.is_empty(): head("What you could do", v)
		for d in list:
			if d.note != "": text(d.note, v, 13)
			button(d.text, d.do, v, d.block != "")
			if d.block != "": text(d.block, v, 13)
	button("Back", open_journal, null, false, false)
var _deeds := {}
func open_deeds(title: String, words: Callable, list: Callable) -> void: # somebody, what they say, and what you can answer
	_deeds = {"title": title, "words": words, "list": list}
	open(_deeds_panel, Vector2(820, 560))
func _deeds_panel() -> void:
	head(_deeds.title)
	var v := scroll()
	text(_deeds.words.call(), v)
	for d in _deeds.list.call():
		if d.note != "": text(d.note, v, 13)
		button(d.text, d.do, v, d.block != "")
		if d.block != "": text(d.block, v, 13)
	button("Leave", close, null, false, false)

# ---------------------------------------------------------------- towns
var _town := -1
var _kind := ""
var _rumors := []
func open_town(sid: int, kind: String) -> void:
	_town = sid
	_kind = kind
	_rumors = []
	open(_town_panel, Vector2(1060, 780))
func _town_panel() -> void:
	var t: Dictionary = G.world.s.setts[_town]
	var mine: bool = t.owner == G.nation()
	head("%s    %s" % [t.name, col("%d gold   %d influence" % [G.hero.h.gold, G.hero.h.influence], Color.GRAY)])
	if not mine and G.world.at_war(t.owner, G.nation()): text(col("Held by the %s. They will take your coin, at a price." % G.world.nation(t.owner).name, Color.SALMON), null, 13)
	elif not mine: text(col("Held by the %s. %s" % [G.world.nation(t.owner).name, G.truce_text(t.owner)], Color.AQUAMARINE), null, 13)
	var v := scroll()
	match _kind:
		"merchant": _merchant(v, t)
		"tavern": _tavern(v, t, mine)
		"trainer": _trainer(v, t)
		"hall": _hall(v, t, mine)
		"site":
			text("%s of the %s tradition." % [DB.SITE_KIND[t.site], skill(t.theme)], v)
			text(DB.mods_text(Boons.site_mods(t), G.world.diff().boon), v)
			text(_site_unlock(t), v)
			text(col("Its gifts are ours." if mine else "Its gifts go to %s while they hold it." % G.world.nation(t.owner).name, Color.LIGHT_GREEN if mine else Color.SALMON), v)
			if t.site == 2: _hire(v)
	button("Leave", close, null, false, false)

# ---------------------------------------------------------------- named people
var _person := {}
func open_person(p: Dictionary) -> void:
	_person = p
	open(_person_panel, Vector2(820, 620))
func _person_panel() -> void:
	var p := _person
	var w: World = G.world
	head(Folk.title(p) if not p.get("forgotten", false) else "Somebody who seems to know you")
	var v := scroll()
	text(Folk.greeting(w, p), v)
	if p.get("forgotten", false):
		text("You have no idea who this is. They are waiting for you to say their name.", v, 13)
		button("\"Tell me how we met.\"", func():
			p.erase("forgotten")
			p.regard = maxf(p.regard - 10.0, 5.0)
			G.say("It takes %s most of an hour. You believe about half. It is a good story, and you are in it." % p.name, Color.WHEAT), v)
	var kin := Folk.family(w, p).filter(func(o): return o.state != "dead")
	var hh := Folk.house(w, p)
	var purse := "They look well fed." if hh.purse > 60.0 else "They get by." if hh.purse > 12.0 else "The coat has been mended more than once." if hh.purse > -5.0 else "They are not eating enough."
	text("%s%s" % [purse, "  With %s at home." % ", ".join(kin.map(func(o): return o.name.split(" ")[0])) if not kin.is_empty() else "  They live alone."], v, 13)
	var plea := Folk.plea(w, p)
	if plea != "" and p.state == "here": text(plea, v)
	for d in G.person_deeds(p):
		if d.note != "": text(d.note, v, 13)
		button(d.text, d.do, v, d.block != "")
		if d.block != "": text(d.block, v, 13)
	for q in hh.get("grew", []): text("%s  %s" % [q.text, col(q.why, Color.KHAKI) if p.regard >= 0.0 else ""], v, 13)
	if not hh.log.is_empty() and p.regard >= 10.0:
		head("What has happened to the family", v)
		for l in hh.log.slice(0, 5): text("%s: %s" % [News.age(w, l.h).capitalize(), l.text], v, 13)
	button("Goodbye", close, null, false, false)

func _people(v: Node, t: Dictionary) -> void:
	head("People", v)
	if t.has("last_deed"): text("They still talk about it here: you %s." % t.last_deed if not t.last_deed.begins_with("You") else "They still talk about it here. \"%s\"" % t.last_deed, v, 13)
	for p in Folk.about(G.world, t.id):
		if p.age < 14 and p.want.is_empty(): continue
		var note := "  " + col({"taken": "held here", "hurt": "hurt"}.get(p.state, "has something to ask"), Color.GOLD) if p.state != "here" or not p.want.is_empty() else ""
		var r := row(v)
		text(Folk.title(p) + note + ("  " + col("a friend", Color.LIGHT_GREEN) if p.regard >= 40.0 else "  " + col("wants nothing to do with you", Color.SALMON) if p.regard <= -25.0 else ""), r, 14)
		button("Talk", open_person.bind(p), r, false, false)

var _law := []
func open_law(t: Dictionary, list: Array) -> void:
	_law = [t, list]
	open(_law_panel, Vector2(800, 520))
func _law_panel() -> void:
	var t: Dictionary = _law[0]
	var list: Array = _law[1]
	var g := Law.grade(list)
	head("\"Stop there.\"")
	var v := scroll()
	for c in list: text("%s, in %s, %s. %s" % [Law.KINDS[c.kind].text.capitalize(), G.world.s.setts[c.sid].name, News.age(G.world, c.h), "They saw your face." if c.face else "They saw a %s cloak." % Law.CLOAKS[c.look]], v)
	text("This is worth %s in %s." % [Law.SENTENCE[g], t.name], v)
	button("Pay the fine: %d gold" % Law.fine(list), func():
		close()
		G.law_answer(t, list, "pay"), v, g > 1 or G.hero.h.gold < Law.fine(list), false)
	button("Work it off on the walls: %d hours" % (10 + 10 * g), func():
		close()
		G.law_answer(t, list, "labour"), v, g > 1, false)
	button("Stand trial (%d%% to walk free)" % (G.trial_odds(t, list) * 100), func():
		close()
		G.law_answer(t, list, "trial"), v, false, false)
	var pals := G.friends(t.id)
	text("%d people here would speak for you%s." % [pals.size(), ": " + ", ".join(pals.slice(0, 3).map(func(p): return p.name)) if not pals.is_empty() else ""], v, 13)
	button("Run", func():
		close()
		G.law_answer(t, list, "run"), null, false, false)

func open_cell() -> void: open(_cell_panel, Vector2(800, 460))
func _cell_panel() -> void:
	var q: Dictionary = G.hero.h.cell
	var t: Dictionary = G.world.s.setts[q.sid]
	head("The cells of %s" % t.name)
	var v := scroll()
	text("A bench, a bucket, a window the size of a loaf. %.0f days to go. The war carries on without you." % ceilf((q.until - G.world.s.hour) / 24.0), v)
	var held: Array = Folk.town(G.world, t.id).people.filter(func(p): return p.state == "jailed")
	if not held.is_empty(): text("%s is in here too, and knows which guard drinks." % held[0].name, v)
	for x in [["serve", "Sit it out", true], ["friend", "Get word to %s" % (G.friends(t.id)[0].name if not G.friends(t.id).is_empty() else "a friend"), not G.friends(t.id).is_empty()], ["pick", "Work on the lock with a spoon", true], ["blind", "Let your hands do it (%d%%)" % (G.pick_odds() * 100), true]]:
		button(x[1], func():
			close()
			if x[0] == "pick": G.work_cell_lock()
			else: G.leave_cell("pick" if x[0] == "blind" else x[0]), v, not x[2], false)

var _caught := []
func open_caught(t: Dictionary, p: Dictionary) -> void:
	_caught = [t, p]
	open(_caught_panel, Vector2(760, 380))
func _caught_panel() -> void:
	head("On a roof, with a ham")
	text("It is %s. The ham is not theirs. \"The children have not had meat since the road closed.\" The sergeant is one street behind you." % Folk.title(_caught[1]))
	for x in [["Call the sergeant", true], ["Look the other way", false]]: button(x[0], func():
		close()
		G.caught(_caught[0], _caught[1], x[1]), null, false, false)

# ---------------------------------------------------------------- three nights
var _gaol := false
var _terms := []
func open_custody() -> void:
	if Custody.current(G.world).is_empty(): return
	_terms = []
	_gaol = false
	open(_custody_panel, Vector2(900, 660))
func _custody_panel() -> void:
	var q := Custody.current(G.world)
	if q.is_empty():
		text("It is over.")
		button("Close", close, null, false, false)
		return
	var t: Dictionary = G.world.s.setts[q.sid]
	var night: int = mini(q.night, 2)
	head("%s, night %d of three: %s" % [t.name, night + 1, Custody.NIGHTS[night]])
	var v := scroll()
	match night:
		0:
			text("Nobody has slept. The garrison still has its weapons, and somebody has to pay the bakers. The Statute gives you three days. Who holds the keys?", v)
			button("The gaol stays shut" if not _gaol else "The gaol will be opened", func(): _gaol = not _gaol, v)
			text("Somebody in there knows where the treasury went. Others in there are there for a reason.", v, 13)
			for k in Custody.KEYS:
				button(Custody.KEYS[k][0], func():
					close()
					G.keys(k, _gaol), v, false, false)
				text(Custody.KEYS[k][1], v, 13)
			head("Or", v)
			button("Let your people have the houses for three days", func():
				close()
				G.sack_town(), v, false, false)
			text("About %d gold. The town pays for it, the Assize hears of it, and every other town learns how you treat those who lose." % (160 + 170 * int(t.type)), v, 13)
		1:
			text("Three people are waiting in the hall, on chairs as far apart as the room allows.", v)
			for c in Custody.claims(G.world):
				text("%s\n%s" % [col(c.name, Color.GOLD), c.text], v)
				if c.id in q.heard: text(c.weak, v, 13)
				else: button("Ask what they are not saying", func(): q.heard.append(c.id), v)
			button("Hear them all out, and sleep on it", func():
				q.night = 2
				for c in Custody.claims(G.world): if c.pid >= 0: Folk.remember(G.world, Folk.person(G.world, c.pid), "You let me finish my sentence, in the hall.", 8.0)
				close(), null, false, false)
			return
		2:
			text("Decide what goes on the paper, then whose banner goes on the wall. You may write two terms, and people will hold you to them.", v)
			for k in Custody.TERMS:
				var on: bool = k in _terms
				button(("[x]  " if on else "[  ]  ") + Custody.TERMS[k].text, func():
					if on: _terms.erase(k)
					else: _terms.append(k), v, not on and _terms.size() >= 2)
				text("For %s." % Custody.TERMS[k].who, v, 13)
			var give := func(to: String) -> void:
				close()
				G.hand_over(to, _terms.duplicate())
			button("Hand the keys to the %s" % G.world.nation(q.nation).name, give.bind("sponsor"), v, false, false)
			if not G.world.nation(q.from).has("fallen"): button("Give it back to the %s, on these terms" % G.world.nation(q.from).name, give.bind("back"), v, false, false)
			button("Keep it", func():
				close()
				G.keep_crown(), v, G.world.s.nations.size() >= Realms.crowns(G.world) + 5, false)
			text("Your own banner, and its gifts half again as strong. The Statute forbids it. Every crown will come for you, and stop fighting each other to do it.", v, 13)
	button("Not yet (%.0f hours left)" % maxf(Custody.left(G.world), 0.0), close, null, false, false)

func _clauses(v: Node, t: Dictionary) -> void: # what was promised here, and whether it is kept
	var list: Array = G.world.s.get("clauses", []).filter(func(c): return c.sid == t.id and c.state != "void")
	if list.is_empty(): return
	head("The paper with your name on it", v)
	for c in list:
		text("%s. %s" % [Custody.TERMS[c.kind].text, col("Kept.", Color.LIGHT_GREEN) if c.state == "kept" else col("The Warden %s." % Custody.TERMS[c.kind].breach, Color.SALMON)], v)
		if c.state != "broken": continue
		for how in Custody.remedies(G.world, c, G.hero.h, G.hero.h.attrs.presence):
			button("%s: %d hours (%d%%)" % [how.text, how.hours, how.odds * 100], func():
				close()
				G.enforce(c, how), v, false, false)
			text(how.note, v, 13)

var _duel := {}
func open_duel(q: Dictionary) -> void:
	_duel = q
	open(_duel_panel, Vector2(720, 320))
func _duel_panel() -> void:
	head("%s is on the ground" % _duel.name)
	text("\"Well,\" they say, to the sky. \"That was embarrassing.\"")
	for x in [["Offer them a hand up", true], ["Finish it", false]]: button(x[0], func():
		close()
		G.duel_end(_duel, x[1]), null, false, false)

func _freehands(v: Node, t: Dictionary) -> void:
	var list := Rivals.here(G.world, t.id)
	if list.is_empty(): return
	head("At the good table", v)
	for q in list:
		text("%s, Freehand, %s of level %d, pledged to the %s. %s %s." % [col(q.name, Color.GOLD), q["class"], q.level, G.world.nation(q.nation).name, q.name.split(" ")[0], Rivals.TEMPERS[q.temper]], v)
		if not q.deeds.is_empty(): text("Lately they %s." % q.deeds[0].text, v, 13)
		Keepsakes.rival(self, v, q)
		var r := row(v)
		button("Buy them a drink: 6 gold", func(): if G.pay(6): G.rival_drink(q), r, G.world.s.hour < q.get("drank", -99.0) + 40.0 or G.hero.h.gold < 6)
		if q.nation != G.nation(): button("Offer them your side's pledge: %d gold" % G.rival_price(q), func(): G.rival_hire(q), r, G.hero.h.gold < G.rival_price(q))
		button("Ask them outside", func(): G.duel(q), r, G.field.in_danger, false)
		var book: int = 0
		for f in Fate.all(G.world): if f.rival == q.id or f.get("settled_by", -1) == q.id: for c in Fate.casebook(f): if not c.found: book += 1
		if book > 0 and not Shore.here(G.world): button("Ask to read their casebook%s" % ("" if q.regard >= 20.0 else ": 60 gold"), func():
			if q.regard >= 20.0 or G.pay(60): G.say("%d things you had not heard, in very small writing  [J]" % Fate.read_casebook(G.world, q), Color.THISTLE), r, q.regard < 20.0 and G.hero.h.gold < 60)

# ---------------------------------------------------------------- councils and tables
func _council(v: Node) -> void:
	var c := Court.of(G.world, G.nation())
	head("The council of the %s" % G.world.nation(G.nation()).name, v)
	text(["Nobody at this table is tired yet.", "They have begun to count what it costs.", "They would sign almost anything that ends this."][0 if c.weary < 0.3 else 1 if c.weary < 0.6 else 2], v, 13)
	button("The docket: what is before the council, and who may vote on it", open_chamber, v, false, false)
	for q in c.seats:
		if q.has("you"):
			text("%s, %s. Your own chair." % [col(q.name, Color.GOLD), q.seat], v, 14)
			continue
		var why := Court.can_please(G.world, G.nation(), q, G.hero.h)
		var r := row(v)
		text("%s, %s. %s%s" % [col(q.name, Color.GOLD), q.seat + (" for now" if q.has("vacant") else ""), Court.WANTS[q.seat].text.capitalize().left(1) + Court.WANTS[q.seat].text.substr(1) + ".", "  " + col("On your side.", Color.LIGHT_GREEN) if q.regard > 20.0 else ""], r, 14)
		button("Give" if why == "" else why, G.please_seat.bind(q), r, why != "")

## Motions, seats and seals.
func open_chamber() -> void: open(_chamber_panel, Vector2(1080, 800))
func _chamber_panel() -> void:
	var w: World = G.world
	var me := G.nation()
	var ch := Chamber.charter(w, me)
	var at := Chamber.hall(w, me)
	var seal := Chamber.seal(w)
	head("%s of the %s" % [ch.name.left(1).to_upper() + ch.name.substr(1), w.nation(me).name])
	text(ch.text + (" It is the %s's season." % Chamber.chair(w, me) if ch.weights.has("chair") else ""), null, 13)
	text("They sit at %s.   You have %d influence." % [at.get("name", "no fixed place"), G.hero.h.influence], null, 13)
	var v := scroll()
	if not seal.is_empty(): _seal_info(v, seal)
	var list := Chamber.docket(w, me)
	head("Before the council", v)
	if list.is_empty(): text("Nothing. %s" % ("They look for business every few days, or you can bring some." if not seal.is_empty() else "They run most things through the Marshal, and a petition reaches the Marshal."), v)
	for m in list: _motion(v, m, not seal.is_empty())
	if seal.is_empty(): _seat_offer(v)
	elif not Chamber.suspended(w): _motions_to_lay(v)
	var past: Array = Court.of(w, me).get("past", [])
	if not past.is_empty(): head("Decided", v)
	for m in past.slice(0, 6):
		text("%s  %s: %s. (%s)" % [col(News.age(w, m.at).capitalize(), Color.GRAY), Chamber.title(w, m), col({"carried": "carried", "lost": "voted down", "dropped": "dropped"}[m.state], Color.LIGHT_GREEN if m.state == "carried" else Color.SALMON), m.tally], v, 13)
	var out: Array = w.s.get("writs", []).filter(func(o): return o.nation == me)
	if not out.is_empty(): head("Orders sent", v)
	for o in out.slice(0, 6):
		var to: String = w.s.setts[o.dest].name
		text("%s  %s %s. %s" % [col(News.age(w, o.h).capitalize(), Color.GRAY), {"grain": "Grain for", "defend": "A host to relieve", "attack": "A host against"}[o.kind], to, "The rider is on the road, and arrives %s." % G.ride_words(o.due) if o.state == "riding" else col(o.note, Color.SALMON if o.state in ["lost", "refused", "revoked"] else Color.KHAKI)], v, 13)
	button("Close", close, null, false, false)

func _seal_info(v: Node, q: Dictionary) -> void:
	var w: World = G.world
	head("Your seat: %s" % q.office, v)
	if Chamber.suspended(w): text(col("The Assize has your warrant. Until it is mended you have no voice here and nobody will open your letters.", Color.SALMON), v)
	text("You may %s. %s" % [Chamber.OFFICES[q.office].may, Chamber.OFFICES[q.office].ask], v)
	text("Your term ends in %d days. %s sponsored you. %s does the work when you are away%s." % [ceili((q.until - w.s.hour) / 24.0), q.sponsor, q.deputy, ", and people have begun to say so" if q.credit > 3 else ""], v, 13)
	var r := Chamber.reserve(w, q.nation)
	if q.office == "Steward": text("The reserve: %s" % ("nothing. Lay it before them." if r.is_empty() else "%d loads at %s, where there is %d food. %s keeps the key. It lapses in %d days." % [r.loads, w.s.setts[r.sid].name, w.s.setts[r.sid].food, Chamber.keeper(w, r.sid), ceili((r.until - w.s.hour) / 24.0)]), v)
	if q.office == "Steward" and not r.is_empty() or q.office == "Marshal":
		var any := false
		for t in w.s.setts: if t.owner == q.nation and (not w.besiegers(t.id).is_empty() or w.staged(w.battle(t.battle))):
			any = true
			_seal_button(v, t)
		if not any: text("Nobody of ours is under siege today.", v, 13)
	text("When a vote comes and nobody has heard from you, %s should" % q.deputy, v, 13)
	var pr := row(v)
	for k in [["relief", "speak for relief"], ["caution", "speak against new attacks"], ["none", "say nothing"]]: _pick(pr, k[1], q.instruct == k[0], func(): q.instruct = k[0])
	for l in q.record.slice(0, 5): text("%s  %s" % [col(News.age(w, l.h).capitalize(), Color.GRAY), l.text], v, 13)
	if Breach.rec(w).get("office", "") == "emergency" and Breach.envoy_block(w) == "": _breach_seal(v)
	button("Give back the seal", G.resign_seat, v)

func _seal_button(v: Node, t: Dictionary) -> void: # what your office can do for a place under siege
	var w: World = G.world
	var steward := Chamber.holds(w, "Steward")
	if not steward and not Chamber.holds(w, "Marshal"): return
	var why := Chamber.grain_block(w, t.id) if steward else Chamber.host_block(w, t.id)
	button("By your seal: send %s a load from the reserve" % t.name if steward else "By your seal: send a host to relieve %s" % t.name, (G.seal_grain if steward else G.seal_host).bind(t), v, why != "")
	if why != "": text(why, v, 13)

func _motion(v: Node, m: Dictionary, seated: bool) -> void:
	var w: World = G.world
	var t := Chamber.count(w, G.nation(), m)
	text("%s   %s" % [col(Chamber.title(w, m), Color.GOLD), col("moved by %s, voted on in %d hours%s" % [m.by if m.by != "you" else "your sponsor", maxf(ceilf(m.sits - w.s.hour), 0.0), ", at a second sitting" if m.round > 1 else ""], Color.GRAY)], v, 17)
	text(Chamber.terms(w, G.nation(), m), v, 13)
	text("If they voted now: %d for, %d against%s. %s" % [t.yes, t.no, ", %d silent" % t.none if t.none > 0 else "", col("Too few would speak: it needs %d." % t.quorum, Color.KHAKI) if t.cast < t.quorum else col("It would carry, and the %s would send it back once." % Chamber.charter(w, G.nation()).veto, Color.KHAKI) if t.checked else col("It would carry.", Color.LIGHT_GREEN) if t.carried else col("It would fail.", Color.SALMON)], v, 14)
	var yours: Array = t.list.filter(func(x): return x.get("you", false) and not x.has("aside"))
	if seated and not yours.is_empty() and not Chamber.suspended(w):
		var r := row(v)
		var set_: Dictionary = m.get("mine", {})
		for k in [[1, "Vote for"], [-1, "Vote against"], [0, "Stay silent"]]: _pick(r, k[1], set_.get("vote", 9) == k[0], G.cast_vote.bind(m, k[0]))
		text("You are here, and can argue it yourself." if Chamber.present(w, G.nation()) else "You are not in %s. Your voice goes by letter, and %s reads it out." % [Chamber.hall(w, G.nation()).name, Chamber.seal(w).deputy], v, 13)
	for x in t.list:
		var r := row(v)
		text("%s %s%s: \"%s\"" % [col({1: "For", 0: "Silent", -1: "Against"}[x.says], [Color.SALMON, Color.GRAY, Color.LIGHT_GREEN][x.says + 1]), x.name + ", " + x.seat, " (%d voices)" % x.weight if x.weight > 1.0 else "", x.why], r, 13)
		if x.get("you", false): continue
		var cost := Chamber.press_cost(w, G.nation(), x.seat)
		if m.lean.has(x.seat): text(col("You have had your say with them.", Color.GRAY), r, 13)
		else: for s in [[1, "Ask for a yes: %d" % cost], [-1, "Ask for a no: %d" % cost]]: if s[0] != x.says: button(s[1], G.press_voice.bind(m, x.seat, s[0]), r, G.hero.h.influence < cost)

func _seat_offer(v: Node) -> void:
	var w: World = G.world
	head("A seat of your own", v)
	text("No Whole person may hold land or inherit a crown. They may borrow a seal, if somebody at the table puts their name to it and the council votes for it. The seal gives you a voice, an office and nothing you can keep.", v, 13)
	for k in Chamber.OFFICES:
		var q := Court.seat(w, G.nation(), k)
		var why := Chamber.seat_block(w, k)
		text("%s. You could %s. %s" % [col(k, Color.GOLD), Chamber.OFFICES[k].may, "The chair is empty: %s %s. %s keeps the seal until the council chooses." % [q.vacant.was, q.vacant.why, q.name] if q.has("vacant") else "%s sits in it, and would rather go on doing so." % q.name], v)
		button("Ask to be heard: %d influence" % G.seat_fee() if why == "" else why, G.ask_seat.bind(k), v, why != "" or G.hero.h.influence < G.seat_fee())

func _motions_to_lay(v: Node) -> void: # any member may bring business, and it costs nothing
	var w: World = G.world
	var me := G.nation()
	head("Bring something before them", v)
	if not Chamber.yours(w).is_empty():
		text("They hear one matter from you at a time.", v)
		return
	var lay := func(kind: String, t: Dictionary, note_: String) -> void:
		if Chamber.same(w, me, kind, t.id): return
		button("%s%s" % [Chamber.title(w, {"kind": kind, "sid": t.id}), note_], G.lay_motion.bind(kind, t.id), v)
	if Chamber.reserve(w, me).is_empty(): for t in Chamber.stores(w, me).slice(0, 3): lay.call("reserve", t, "   (%d food in store)" % t.food)
	for t in w.s.setts: if t.owner == me and not w.besiegers(t.id).is_empty():
		if not w.logistics.relief_plan(t.id, me).is_empty(): lay.call("relief", t, "")
		if not Chamber.free_host(w, t.id, me).is_empty(): lay.call("defend", t, "")
	for o in w.options(me).filter(func(x): return x.kind == "attack").slice(0, 3): lay.call("attack", w.s.setts[o.sid], "   (odds %.1f to 1)" % o.ratio)

func _votes(v: Node, kind: String, sid: int) -> void:
	var list := Court.votes(G.world, G.nation(), kind, sid)
	text("%d of 7 are for it. %s" % [Court.tally(list), "  ".join(list.map(func(q): return col(q.seat, Color.LIGHT_GREEN if q.vote > 0.0 else Color.SALMON)))], v, 13)
	var no: Array = list.filter(func(q): return q.vote <= 0.0)
	no.sort_custom(func(a, b): return a.vote > b.vote)
	if not no.is_empty(): text("%s, %s: \"%s\"" % [no[0].name, no[0].seat, no[0].why], v, 13)

var _table := []
var _table_with := -1
func open_table(other: int) -> void:
	_table = []
	_table_with = other
	open(_table_panel, Vector2(860, 600))
func _table_panel() -> void:
	var w: World = G.world
	head("A table with the %s" % w.nation(_table_with).name)
	var v := scroll()
	var q := Court.tie(w, G.nation(), _table_with)
	text("Between you: %s." % ("little trust" if q.trust < 0.3 else "some trust" if q.trust < 0.6 else "a habit of kept promises"), v)
	for m in q.memory: text("%s: %s" % [News.age(w, m.h).capitalize(), m.text], v, 13)
	head("What do you put on the table? Two things at most.", v)
	for e in Court.evidence(w, G.nation(), _table_with, G.hero.h):
		var on: bool = e.id in _table
		button(("[x]  " if on else "[  ]  ") + e.text, func():
			if on: _table.erase(e.id)
			else: _table.append(e.id), v, e.block != "" or not on and _table.size() >= 2)
		if e.block != "": text(e.block, v, 13)
	button("Say it (%d%% that they sign)" % (Court.talk(w, G.nation(), _table_with, _table, G.hero.h) * 100), func():
		close()
		G.peace_talk(_table_with, _table), null, _table.is_empty(), false)
	button("Not today", close, null, false, false)

var _peace := []
func open_congress() -> void:
	_peace = []
	open(_congress_panel, Vector2(940, 740))
func _congress_panel() -> void:
	var w: World = G.world
	head("The peace congress")
	var v := scroll()
	if not w.s.has("congress"):
		text("The hall is empty.", v)
		button("Close", close, null, false, false)
		return
	text("%s  The delegates will wait %.0f more days, then settle it without you." % ["  ".join(Congress.crowned(w).map(func(n): return "%s %d%%" % [col(n.name, n.color.lightened(0.4)), w.share(n.id) * 100])), maxf(Congress.ALONE - (w.s.hour - w.s.congress.h) / 24.0, 0.0)], v)
	head("Two clauses you will stand behind", v)
	for k in Congress.CLAUSES:
		var on: bool = k in _peace
		button(("[x]  " if on else "[  ]  ") + Congress.CLAUSES[k].text, func():
			if on: _peace.erase(k)
			else: _peace.append(k), v, not on and _peace.size() >= 2)
	head("The peace you argue for", v)
	for o in Congress.possible(w, G.hero.h):
		text("%s. %s %s" % [col(Congress.PEACES[o.kind].name, Color.GOLD), Congress.PEACES[o.kind].text, o.why], v)
		button("Argue for it: 10 hours (%d%%)" % (o.odds * 100), func():
			close()
			G.congress_push(o, _peace.duplicate()), v, false, false)
	button("Listen, and say nothing yet", close, null, false, false)

func open_fence(sid: int) -> void:
	var t: Dictionary = G.world.s.setts[sid]
	open_deeds("The back room", func() -> String: return "A lamp with a green shade, and somebody who looks at your hands before your face. \"%s\"" % ("What have you got?" if not Swag.list(G.hero.h).is_empty() else "Empty hands. Then you are here for work."), G.fence_deeds.bind(t.id))

func _merchant(v: Node, t: Dictionary) -> void:
	text("Prices are %d%% of usual. Food stocks, trade and local control shape the price." % (G.world.price_mult(t.id, G.nation()) * (1.0 - G.hero.st("price")) * 100), v, 13)
	var carried: int = G.hero.h.get("grain", 0)
	var cost := G.grain_price(t.id)
	button("Buy 20 grain for %d gold (%d / 60 carried)" % [cost, carried], func(): G.buy_grain(t.id), v, carried > 40 or t.food < 28.0 or G.hero.h.gold < cost)
	for k in ["health", "mana"]:
		var c := G.price(28, t.id)
		button("%s potion, %d gold (you have %d)" % [k.capitalize(), c, G.hero.h.potions[k]], func():
			if G.pay(c): G.hero.h.potions[k] += 1, v, G.hero.h.gold < c)
	var pc := G.price(Locks.PICK_PRICE * 1.5, t.id)
	button("A lockpick, \"for your own doors\": %d gold (you have %d)" % [pc, Locks.carried(G.hero.h)], func():
		if G.pay(pc): G.hero.h["picks"] = Locks.carried(G.hero.h) + 1, v, G.hero.h.gold < pc or Locks.carried(G.hero.h) >= Locks.MOST)
	button("A new cloak: %d gold (yours is %s)" % [G.price(18, t.id), Law.CLOAKS[G.hero.h.get("cloak", 0)]], G.change_cloak.bind(t.id), v, G.hero.h.gold < G.price(18, t.id))
	if not Shore.here(G.world) and Shore.way(G.world, G.hero.h) != "" and int(t.site) == 1: button("Send twelve crates of %s to the Far Shore: 110 gold" % Shore.GOODS[t.theme][0], G.send_crate.bind(t), v, G.hero.h.gold < 110)
	if t.has("imports"): text("On the shelf: %s from %s, over the water. The lid has a thumb pressed into the wax." % [t.imports.goods, t.imports.from], v, 13)
	for it in G.stock(t.id):
		var r := row(v)
		text(_item(it), r)
		button("Buy %d" % G.price(it.value, t.id), func(): G.buy(t.id, it), r, G.hero.h.gold < G.price(it.value, t.id))
	for g in Swag.list(G.hero.h).duplicate():
		var r := row(v)
		var no := Swag.honest(G.world, t, g)
		var n := int(g.worth * 0.6)
		text(g.name + (col("   " + no, Color.SALMON) if no != "" else ""), r)
		button("Sell %d" % n, func():
			G.hero.h.gold += n
			Swag.list(G.hero.h).erase(g)
			Sfx.play("coin"), r, no != "")
	if G.hero.h.bag.is_empty(): return
	head("Sell", v)
	for it in G.hero.h.bag.duplicate():
		var r := row(v)
		text(_item(it) + (col("   kept for a loadout", Color.WHEAT) if G.hero.in_loadout(it) else ""), r)
		button("Sell %d" % G.sell_price(it, t.id), func():
			G.hero.h.gold += G.sell_price(it, t.id)
			G.hero.h.bag.erase(it)
			Sfx.play("coin"), r)

func _tavern(v: Node, t: Dictionary, mine: bool) -> void:
	if _rumors.is_empty(): _rumors = G.rumors(t.id)
	head("What people are saying", v)
	for q in _rumors:
		var r := row(v)
		text(col(q.text, Color.SALMON if q.has("danger") else Color(0.88, 0.85, 0.78)), r)
		button("Mark", func(): marker = G.world.s.setts[q.sid].pos if q.has("sid") else G.world.s.pois[q.poi].pos, r)
	var met := LooseEnds.table(G.world, t.id)
	if met != "": text(met, v)
	if G.world.s.get("exile", {}).get("sid", -1) == t.id: _back_room(v)
	_statue(v, t)
	_harbour(v, t)
	_freehands(v, t)
	_houses(v, t)
	if Crafts.woven(G.hero.h, "rumour") and G.world.at_war(t.owner, G.nation()): button("Start a rumour: 4 hours", G.plant_rumour.bind(t), v, G.world.s.hour < t.get("rumoured", -999.0) + 144.0)
	_people(v, t)
	head("Beds", v)
	var c := G.price(8, t.id)
	var r2 := row(v)
	for hrs in [4, 8, 24]: button("Rest %d hours, %d gold" % [hrs, c], func():
		if G.pay(c):
			Marks.again(G.world, "table", t.id)
			Marks.warm(G.world, t.id, 0.3)
			if not Marks.peg(G.world, t.id).is_empty(): Sleep.stir(G.world, t.county, 0.02) # you sleep better, and so does whatever is under the floor
			G.rest(hrs)
			_rumors = []
			if G.world.s.setts[_town].battle >= 0 or G.world.s.setts[_town].owner != t.owner: close(), r2)
	button("Leave the price of a supper, for whoever comes next: 4 gold", func():
		if G.pay(4):
			Marks.again(G.world, "supper", t.id)
			G.say(["\"Who for?\" says %s. You say that you do not know." % t.keeper, "%s puts it in a different jar." % t.keeper, "%s writes it down, and looks at you, and writes something else." % t.keeper][int(G.world.s.hour) % 3], Color.WHEAT), v, G.hero.h.gold < 4)
	head("Work", v)
	for o in G.offers(t.id):
		var r := row(v)
		text("%s   %s" % [o.text, col("%d gold, %d influence" % [o.gold, o.inf], Color.GRAY)], r)
		button("Accept", func(): G.accept(o), r)
		text(col(Seats.PROMISE[o.type], Color(0.62, 0.72, 0.58)), v, 13)
	head("Swords for hire", v)
	_hire(v)

func _back_room(v: Node) -> void: # five people and a stove. They were a country
	var w: World = G.world
	var q: Dictionary = w.s.exile
	var h: Dictionary = G.hero.h
	head(LooseEnds.book().exile.head, v)
	text(LooseEnds.say(w, "room" if q.reports < LooseEnds.TRUST else "room2"), v)
	var r := row(v)
	button(LooseEnds.say(w, "report"), func():
		var got := LooseEnds.report(w, h)
		h.gold += got
		if got > 0: Sfx.play("coin")
		G.say(LooseEnds.say(w, "paid" if got > 0 else "soon"), Color.WHEAT), r)
	button(LooseEnds.say(w, "rent"), func():
		if not G.pay(LooseEnds.RENT): return
		q.reports += 2
		h["honour"] = h.get("honour", 0.0) + 2.0
		G.say(LooseEnds.say(w, "rented"), Color.WHEAT), r, h.gold < LooseEnds.RENT)
	var to := LooseEnds.would(w)
	var no: String = LooseEnds.say(w, "early") if q.reports < LooseEnds.TRUST else LooseEnds.say(w, "nowhere") if to.is_empty() else ""
	button(LooseEnds.say(w, "home"), func():
		if h.influence < 30.0: return
		h.influence -= 30.0
		if LooseEnds.back(w):
			h.erase("old_pledge")
			h.erase("unsworn")
			G.on_control_changed()
			map_dirty = true
			close(), v, no != "" or h.influence < 30.0)
	text(no if no != "" else LooseEnds.say(w, "where", {"place": to.name, "men": int(to.garrison)}), v, 13)
	button(LooseEnds.say(w, "leave"), func():
		G.say(LooseEnds.say(w, "left"), Color.WHEAT)
		w.s.erase("exile"), v)

func _harbour(v: Node, t: Dictionary) -> void:
	var w: World = G.world
	var q := Shore.harbour(w, t.id)
	if q.is_empty(): return
	head("On the quay", v)
	for o in Shore.harbours(w):
		if o.sid == t.id: continue
		var to: Dictionary = w.s.setts[o.sid]
		var hrs := Shore.hours(w, q.pos, o.pos)
		button("Passage to %s: %d hours, %d gold%s" % [to.name, hrs, G.passage_price(hrs), "  (enemy harbour)" if w.at_war(to.owner, G.nation()) else ""], G.sail.bind(t, to), v, G.hero.h.gold < G.passage_price(hrs), false)
	var how := Shore.way(w, G.hero.h)
	if how == "": text("Past the last island there is fog. Ships that go into it come out facing home. Nobody here can say why.", v, 13)
	else:
		text("%s. Six days, one wreck in %d." % [how, maxi(roundi(1.0 / maxf(Shore.risk(w, G.hero.h, true), 0.01)), 2)], v, 13)
		button("Cross the fog %s: 120 gold" % ("home" if Shore.here(w) else "to the Far Shore"), func(): Curtain.over(self, "Into the fog", G.cross_sea.bind(t)), v, G.hero.h.gold < 120, false)
		if not Shore.here(w): button("Carry embers from the hearth: 40 gold", G.buy_embers, v, G.hero.h.gold < 40 or G.hero.h.get("embers", 0.0) > w.s.hour + 240.0)
	var c := Shore.crew(w, t.id)
	if not c.is_empty():
		text("The crew of %s is ashore. %s talks about %s. %s disagrees, at length." % [c.ship, col(c.captain, Color.GOLD), Shore.ARTS[c.art].name, c.doubter], v)
		button("Sail a day with them and learn %s" % Shore.ARTS[c.art].name, G.learn_art.bind(c), v, c.art in G.hero.h.get("arts", []))

func open_captives() -> void: open(_captives_panel, Vector2(860, 560))
func _captives_panel() -> void:
	head("Captured commanders")
	var v := scroll()
	var list: Array = G.world.s.get("captives", [])
	if list.is_empty(): text("You hold no one.", v)
	for c in list.duplicate():
		text("%s\n%s of the %s, battles won: %d. Fights in the %s tradition.%s" % [col(Captains.title(c), Color.GOLD), Captains.RANKS[c.rank], G.world.nation(c.nation).adj, c.wins, skill(c.theme), "  They came looking for you." if c.grudge > 0 else ""], v)
		button("Ransom them: %d gold. They will return harder, and with a grudge." % G.ransom_price(c), func(): G.captive_choice(c, "ransom"), v)
		button("Let them go: influence now, and they will not fight you when next you meet.", func(): G.captive_choice(c, "release"), v)
		button("Win them over: %d influence. They join your retinue (%d / %d)." % [G.recruit_price(c), G.hero.followers(), G.hero.retinue_cap()], func(): G.captive_choice(c, "recruit"), v, G.hero.h.influence < G.recruit_price(c) or G.hero.followers() >= G.hero.retinue_cap())
	text("You can also decide later from the journal.", v, 13)
	button("Close", close, null, false, false)

func _hire(v: Node) -> void:
	text("Retinue %d / %d%s" % [G.hero.followers(), G.hero.retinue_cap(), "   and a hired band" if G.has_band() else ""], v)
	button("Hire a mercenary band: 5 fighters for 2 days, %d gold (beyond your retinue limit)" % G.band_price(_town), func(): G.hire_band(_town), v, G.has_band() or G.hero.h.gold < G.band_price(_town))
	if G.world.s.setts[_town].type > 0: button("Hire a mercenary company: 12 fighters for 3 days, %d gold%s" % [G.band_price(_town, true), "" if G.hero.h.level >= G.COMPANY_LEVEL else " (they follow no one below level %d)" % G.COMPANY_LEVEL], func(): G.hire_band(_town, true), v, G.has_band() or G.hero.h.level < G.COMPANY_LEVEL or G.hero.h.gold < G.band_price(_town, true))
	for k in G.recruits(_town):
		var d: Dictionary = DB.TROOPS[k]
		button("%s, %d gold   (%d health, %d damage, %s)" % [d.name, G.price(d.cost, _town), d.hp, d.dmg, DB.SKILL_NAMES[d.skill]], func(): G.hire(_town, k), v, G.hero.followers() >= G.hero.retinue_cap() or G.hero.h.gold < G.price(d.cost, _town))
	button("See your company  [N]", open_company, v, false, false)
	for m in G.hero.h.retinue.duplicate(): button("Dismiss %s the %s" % [m.name, DB.TROOPS[m.type].name], func():
		G.hero.h.retinue.erase(m)
		G.field.sync_retinue(), v)

func _trainer(v: Node, t: Dictionary) -> void:
	var tr: Dictionary = t.trainer
	var l := G.hero.lvl(tr.skill)
	text("%s teaches %s up to %d. You stand at %d." % [tr.name, skill(tr.skill), tr.cap, l], v)
	button("Train one level: %d gold, 2 hours" % G.train_price(t.id), func(): G.train(t.id), v, l >= tr.cap or G.hero.h.gold < G.train_price(t.id))
	if t.type == 2:
		head("Unlearn", v)
		text("Forget a perk and choose again. This is how you follow the war.", v, 13)
		for id in G.hero.h.perks.duplicate():
			var c := G.price(60 + 60 * int(id.get_slice(":", 1)), t.id)
			button("Unlearn %s (%s): %d gold" % [Perks.get_perk(id)[0], DB.SKILL_NAMES[id.get_slice(":", 0)], c], func():
				if G.pay(c):
					G.hero.h.perks.erase(id)
					G.hero.refresh(G.world), v, G.hero.h.gold < c)

func _hall(v: Node, t: Dictionary, mine: bool) -> void:
	var w: World = G.world
	if w.s.get("congress", {}).get("sid", -1) == t.id: button("Take your seat at the peace congress", open_congress, v, false, false)
	if Custody.current(w).get("sid", -1) == t.id: button("The keys are on the table", open_custody, v, not Custody.due(w), false)
	if t.has("founded"): text("Your writ hangs over the fire, in a frame somebody made for it. %s" % ("%s can say it by heart, and does." % t.reeve if mine else "The %s have not taken it down. Nobody here will tell them who signed it." % w.nation(t.owner).adj), v)
	if Unsworn.now(G.hero.h):
		text("There is a list on the wall, by the door, with a pencil on a string.", v)
		button("Put your name down for the %s" % w.nation(t.owner).name, func():
			close()
			G.pledge(t.owner), v, G.outlaw(), false)
	_clauses(v, t)
	Keepsakes.library(self, v, t, mine)
	if t.type == 2 and w.s.warrant < 60.0: button("Answer the Assize: one day (%d%% they accept your account)" % (G.hearing_odds() * 100), func():
		close()
		G.hearing(), v, false, false)
	if not mine and t.type > 0:
		if w.at_war(t.owner, G.nation()): button("Ask for a table: speak for peace", open_table.bind(t.owner), v, w.s.hour < G.hero.h.get("talked", -999.0) + 96.0, false)
		if not w.nation(G.nation()).has("own"):
			button("Offer them your pledge instead", func():
				close()
				G.pledge(t.owner), v, G.outlaw(), false)
			text("You would fight for the %s. The gifts of the land you serve now fade over three days.%s" % [w.nation(t.owner).name, "" if Country.season(w) == 3 else " Leaving before midwinter puts a stain on your warrant."], v, 13)
	if not mine:
		head("A stranger in %s" % t.name, v)
		text("About %d men hold this place." % t.garrison, v)
		if not w.at_war(t.owner, G.nation()):
			text(G.truce_text(t.owner) + " You are a guest here.", v)
			return
		var wait: bool = w.s.hour < t.get("sab", -99.0) + 24.0
		if t.type > 0: button("Buy a gate left unbarred for a day: %d gold (%d%% to succeed)" % [G.plot_price(t.id), G.plot_odds(t.id) * 100], func():
			close()
			G.plot(t.id), v, G.world.s.hour < t.get("plotted", -99.0) + 48.0 or G.hero.h.gold < G.plot_price(t.id), false)
		button("Sabotage the garrison (%d%% to succeed; failure means a fight)" % (G.sabotage_odds(t.id) * 100), func():
			close()
			G.sabotage(t.id), v, wait, false)
		if wait: text("They are on their guard. Try again in a day.", v, 13)
		var why := G.raid_block(t.id)
		if why == "": button("Attack the garrison with your own band...", open_raid, v)
		else: text(col(why, Color.GRAY), v, 13)
		return
	head("Lend a hand", v)
	text("Garrison: %d. Each settlement can take one kind of help a day." % t.garrison, v, 13)
	var spent: bool = w.s.hour < t.get("aid", -99.0) + 20.0
	button("Tend the wounded (Faith), 3 hours", func(): G.aid(t.id, "heal"), v, spent)
	button("Drill the militia (Command), 3 hours", func(): G.aid(t.id, "drill"), v, spent)
	button("Pay for arms, 80 gold, 3 hours", func(): G.aid(t.id, "supply"), v, spent or G.hero.h.gold < 80)
	button("Forge arms yourself (Smithing), 5 hours", G.forge.bind(t), v, spent)
	if t.refugees > 15.0 or t.has("siege") or Folk.town(w, t.id).people.any(func(p): return p.want.get("kind", "") == "fever"): button("Treat the fever: 6 herbs, 8 hours", G.physic.bind(t), v, G.hero.h.herbs < 6)
	var arm := G.hero.weapon()
	if not arm.has("none") and t.type > 0:
		button("Temper your %s: 5 hours" % arm.name, G.temper.bind(arm), v, 0.015 * G.craft("smithing") <= arm.get("temper", 0.0) + 0.001)
		if not arm.has("word"): for k in Sentences.VERBS: if not sentence_of(k).is_empty() and Sentences.voice(w, G.hero.h, k) != "": button("Have \"%s\" carved into it: 150 gold" % k, G.carve.bind(arm, k), v, G.hero.h.gold < 150)
	for c in w.s.caravans: if c.kind == "trade" and c.source == t.id and c.leg == 0 and not c.has("share"):
		button("Buy a share in the load for %s: 100 gold" % w.s.setts[c.dest].name, G.buy_share.bind(c), v, G.hero.h.gold < 100)
		break
	head("Work in the town", v)
	var mood: float = t.get("mood", 0.5)
	text("%s" % ["Shutters stay closed and people talk low. They would not hold a siege for long.", "The market is thin but open. People are holding on.", "The streets are busy and somebody is singing. They would stand on the wall for this place."][0 if mood < 0.35 else 1 if mood < 0.65 else 2], v, 13)
	if MarketDay.has(w, t): text("Market day %s, from eight until three. Boots, oxen, spears and bread for whoever bids the most." % ["is today", "is tomorrow"][MarketDay.due(w, t)] if MarketDay.due(w, t) < 2 else "Market day is in %d days." % MarketDay.due(w, t), v, 13)
	if Guilds.has(t):
		var gq := Guilds.own(w, t)
		text("%s and %s both want the same street. Whoever gets it runs the city their way for a season" % [Guilds._cap(Guilds.KINDS[gq.a].name), Guilds.KINDS[gq.b].name] if gq.won == "" else "%s hold the guild street: %s" % [Guilds._cap(" and ".join(Guilds.holders(t).map(func(k): return Guilds.KINDS[k].name))), ", and ".join(Guilds.holders(t).map(func(k): return Guilds.KINDS[k].bad if gq.out > w.s.hour else Guilds.KINDS[k].gift))], v, 13)
	if Lanes.grip(t) > 0: text("%s %s, and %s." % [Lanes.gang(w, t).left(1).to_upper() + Lanes.gang(w, t).substr(1), "run the lanes for you" if Lanes.rec(t).mine else ["", "hold one quarter", "hold two quarters", "hold three quarters"][Lanes.grip(t)], "nobody mentions it" if Lanes.rec(t).mine else "can be found there after dark"], v, 13)
	for d in G.town_jobs(t):
		button(d.text, func():
			close()
			d.do.call(), v, d.block != "", false)
		text(d.block if d.block != "" else d.note, v, 13)
	if t.type == 0:
		text("Towns and cities keep a seat for the war council.", v, 13)
		return
	if G.outlaw():
		text(col("The usher looks at your warrant, and then for the guard. No council will hear you.", Color.SALMON), v)
		return
	if t.seat: text("The war table of %s stands outside the door. Whoever runs it can tell you what is worth doing, and what it would change." % w.s.counties[t.county].name, v, 13)
	_council(v)
	head("The mood of the council", v)
	text("What they lean toward now. Marshal %s listens to those with influence (yours: %d)." % [w.nation(G.nation()).marshal, G.hero.h.influence], v, 13)
	var opts := w.options(G.nation()).slice(0, 9)
	var best := G.best_target()
	if best >= 0 and not opts.any(func(o): return o.sid == best): opts.append({"kind": "attack", "sid": best, "score": 0.0, "ratio": 0.0})
	for o in opts:
		var x: Dictionary = w.s.setts[o.sid]
		var r := row(v)
		var sw := Boons.swing(w, o.sid, G.nation(), G.hero.levels())
		text("%s %s%s   %s%s" % ["Attack" if o.kind == "attack" else "Defend", col(x.name, w.nation(x.owner).color.lightened(0.4)), "" if o.ratio <= 0.0 else col("  (odds %.1f to 1)" % o.ratio, Color.GRAY), stars(sw.value), skill(x.theme) + ("" if sw.notes.is_empty() else col("  wins " + ", ".join(sw.notes) if x.owner != G.nation() else "  guards " + ", ".join(sw.notes), Color.GOLD))], r, 14)
		var c := G.petition_cost(o.sid)
		var odds := w.petition_odds(G.nation(), o.kind, o.sid, G.sway() * Court.weight(G.world, G.nation(), o.kind, o.sid))
		button("Petition: %d influence, %d%%" % [c, odds * 100] if odds > 0.0 else "Too few men free", func(): G.petition(o.kind, o.sid), r, odds <= 0.0 or G.hero.h.influence < c)

# ---------------------------------------------------------------- raids
func open_raid() -> void:
	var p: Vector2 = G.field.flat(G.field.player.position)
	var t := G.world.nearest_sett(p)
	if G.field.dungeon or t.pos.distance_to(p) > World.radius(t) + 25.0:
		G.say("Raid from inside an enemy village or town, or right at its edge", Color.GRAY)
		return
	var why := G.raid_block(t.id)
	if why != "":
		G.say(why, Color.GRAY)
		return
	_town = t.id
	open(_raid_panel, Vector2(720, 480))

func _raid_panel() -> void:
	var t: Dictionary = G.world.s.setts[_town]
	var men: float = t.garrison
	for a in G.world.defenders(_town, t.owner): men += a.men
	var hit_ := G.surprise(_town)
	var left := men * (1.0 - hit_)
	var band: int = G.hero.h.retinue.size()
	head("Storm %s?" % t.name)
	text("%d men hold this %s%s. Falling on them unannounced leaves about %d who reach their weapons%s." % [men, World.TYPE_NAMES[t.type].to_lower(), ", soldiers of a resting army among them" if men > t.garrison + 1.0 else "", left, "" if hit_ > 0.0 else ": they are on their guard after the last attempt"])
	text("With you: %d follower%s. No army is coming. Night and the Shadow skill improve surprise." % [band, "" if band == 1 else "s"])
	var each: float = left * (1.0 + 0.1 * t.type) / (24.0 + band * 15.0 + G.hero.h.level * 3.6) # set against scripted solo sieges
	var risk := 0 if each < 0.7 else 1 if each < 1.25 else 2
	text(col(["A fair fight.", "Dangerous. It could go either way.", "A desperate gamble."][risk], [Color.LIGHT_GREEN, Color.ORANGE, Color.TOMATO][risk]), null, 18)
	text("They break when three quarters are down. If you fall or flee, the attack fails and they stay on guard for two days. If you win, %s is ours, held by up to %d if your band lives, until an army relieves them." % [t.name, 39 + 12 * band])
	button("Attack", func():
		close()
		G.raid(_town), null, false, false)
	button("Not today", close, null, false, false)

# ---------------------------------------------------------------- friendly camps
var _army := {}
func open_camp(a: Dictionary) -> void:
	_army = a
	open(_camp_panel, Vector2(900, 640))
func _captain_deeds(v: Node, a: Dictionary) -> void: # who they are to you, and what you can do about it by their fire
	var w: World = G.world
	var c: Dictionary = a.captain
	var k := Comrades.temper(c)
	text("%s, of %s, is %s, and likes %s. %s %s." % [c.name, Comrades.home(w, c).name, Comrades.TEMPER[k].is, Comrades.TEMPER[k].likes, c.name.split(" ")[0], col(Comrades.how(c), Color.GOLD if Comrades.friend(a) else Color.WHEAT)], v, 14)
	if Comrades.trust(c) >= 1.0: text("They will listen for %d%% less influence%s." % [roundi((1.0 - Comrades.price(a)) * 100.0), ", storm sooner on your word, and come on any campaign you lay" if Comrades.friend(a) else ""], v, 13)
	var h := fmod(w.s.hour, 24.0)
	var no := "They eat at dusk, from five until eleven" if h < 17.0 or h > 23.0 else "You have eaten with them" if w.s.hour < c.get("supped", -99.0) + 36.0 else ""
	button("Sit down to supper with them", func():
		var said := Comrades.supper(w, a)
		G.pass_time(1.0)
		G.did("speak", "supper" + c.name)
		G.say(said, Color.WHEAT)
		refresh(), v, no != "", false)
	if no != "": text(no, v, 13)
	if w.s.hour < c.get("supped", -99.0) + 5.0: text(col(c.said, Color.WHEAT), v, 15)
	var q := Comrades.wish(w, a)
	if q.is_empty() or G.hero.h.contracts.any(func(x): return x.get("cap", "") == c.name): return
	text(q.says, v, 14)
	button(q.text, func():
		q.erase("says")
		G.accept(q)
		refresh(), v)

var _company := -99          # whose fire you are sitting at
func _companies(v: Node, a: Dictionary) -> void: # a host is made of villages
	var w: World = G.world
	Companies.settle(w, a)
	if a.companies.is_empty(): return
	head("Who they are", v)
	for c in Companies.biggest(a, 14):
		var sick: String = Companies.mood(w, a, c)
		button(Companies.line(w, a, c), func():
			_company = c.at if _company != c.at else -99
			refresh(), v, false, false)
		if c.at != _company: continue
		text(col(Companies.feel(w, a, c), Color.WHEAT if sick in ["fine", "new", "behind"] else Color.SALMON), v, 14)
		if c.at == Companies.NONE: continue
		text("By their fire: %s." % "; ".join(range(3).map(func(k): 
			var p := Companies.living(w, c.at, posmod(hash([a.id, int(w.s.hour / 24.0), k]), 400))
			return "%s, %s, %s" % [p.name, Companies.count(p.age), p.trade])), v, 13)
		if c.h > w.s.hour - 24.0 * 20.0 and c.fell >= 1.0:
			var gone := Companies.fallen(w, c.at, 3)
			text("They lost %s %s. %s" % [Companies.count(roundi(c.fell)), c.where, "%s was one of them." % gone[0].name if not gone.is_empty() else ""], v, 13)

func _camp_panel() -> void:
	var w: World = G.world
	var a := _army
	head("%s, commander of the %s" % [a.commander, a.name])
	text("%d men. %s" % [a.men, {"idle": "Resting and refitting.", "muster": "Mustering to %s %s." % [a.order, w.s.setts[a.target].name if a.target >= 0 else ""], "siege": "Camped before %s." % (w.s.setts[a.target].name if a.target >= 0 else "")}.get(a.state, "On the move.")])
	var v := scroll()
	text("Rations %d%%" % a.supply, v)
	_companies(v, a)
	_captain_deeds(v, a)
	Keepsakes.camp(self, v, a)
	if G.hero.h.get("grain", 0) >= 20: button("Give 20 grain", func(): G.deliver_grain({}, a), v, a.supply > 76.0)
	if a.state == "siege":
		var t: Dictionary = w.s.setts[a.target]
		text("The assault on %s is planned in about %d hours." % [t.name, G.eta_hours(a)], v)
		_siege_operation(v, t)
		var ready: bool = t.get("siege_plan", {}).get("scouted", false) or a.until - w.s.hour <= w.siege_hours(t.type) * (0.8 if Comrades.friend(a) else 0.5)
		button("Sound the assault now", func():
			var b := w.start_assault(a)
			if not b.is_empty(): G.field.join_siege(b.id), v, not ready or t.battle >= 0, false)
		if not ready: text("Scout the approach or wait until the siege preparations are halfway done.", v, 13)
		button("Leave", close, v, false, false)
		return
	if a.has("letter"): text("Your letter is inside %s's coat. \"%s\"" % [a.commander, Letter.text(w, a.letter)], v, 14)
	else: button("Write their orders down: what, until when, and where to go then", G.field.writing.start.bind(a), v, a.state != "idle", false)
	head("Talk them into marching", v)
	text("Spend influence to choose this host's target. It musters in one day, then marches and lays siege.", v, 13)
	var foes: Array = w.s.setts.filter(func(t): return w.at_war(t.owner, G.nation()) and t.battle < 0 and w.links[t.id].any(func(n): return w.s.setts[n].owner == G.nation()) and t.pos.distance_to(a.pos) < 1100.0 * w.land.scale)
	foes.sort_custom(func(x, y): return x.pos.distance_to(a.pos) < y.pos.distance_to(a.pos))
	for t in foes.slice(0, 8):
		var ratio: float = a.men / maxf(w.defence(t.id), 1.0)
		var c := int(G.petition_cost(t.id) * clampf(2.0 - ratio, 0.5, 2.5) * Comrades.price(a))
		var sw := Boons.swing(w, t.id, G.nation(), G.hero.levels())
		var bad: bool = ratio < 0.5
		button("%s   %s%s   odds %.1f to 1   %s" % [t.name, "*".repeat(clampi(roundi(sw.value * 5), 0, 5)), DB.SKILL_NAMES[t.theme], ratio, "\"That is suicide.\"" if bad else "%d influence" % c], func():
			G.hero.h.influence -= c
			if w._order(a, "attack", t.id):
				a.until = w.s.hour + 24.0
				G.say("\"We muster at once for %s.\"" % t.name, Color.LIGHT_GREEN)
				G.hero.gain("command", 20.0, w)
			else: G.hero.h.influence += c
			close(), v, bad or G.hero.h.influence < c or a.state != "idle", false)
	if a.state != "idle": text("They already have their orders.", v, 13)
	button("Leave", close, null, false, false)
