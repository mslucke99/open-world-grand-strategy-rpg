extends CanvasLayer
## All menus. Panels are rebuilt from scratch by a builder function, so they always show current state.
var hud: Hud
var panel: PanelContainer
var body: VBoxContainer
var builder := Callable()
var marker := Vector2.INF
var map_dirty := false
var _title: Control
var _tab := ""
var _sel_sid := -1
var _map_mode := 0
var ng := {"seed": 0, "nation": 0, "diff": 1, "bg": "knight", "name": "Wayfarer"}
var _preview: World

const KEYS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "sprint": KEY_SHIFT, "jump": KEY_SPACE, "dodge": KEY_Q, "swap": KEY_X, "horse": KEY_H, "arrow": KEY_T, "loadout": KEY_V, "raid": KEY_R,
	"heal_potion": KEY_F, "mana_potion": KEY_G, "interact": KEY_E, "slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3, "slot4": KEY_4, "slot5": KEY_5, "slot6": KEY_6,
	"map": KEY_M, "character": KEY_C, "inventory": KEY_I, "realm": KEY_B, "journal": KEY_J, "help": KEY_F1, "quicksave": KEY_F5}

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
	panel = PanelContainer.new()
	panel.theme = th
	panel.visible = false
	add_child(panel)
	G.toast.connect(hud.add_toast)

func _theme() -> Theme:
	var t := Theme.new()
	var box := func(c: Color, border: Color, m := 8.0) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.border_color = border
		s.set_border_width_all(1)
		s.set_corner_radius_all(4)
		s.set_content_margin_all(m)
		return s
	var edge := Color(0.55, 0.45, 0.28)
	t.set_stylebox("panel", "PanelContainer", box.call(Color(0.1, 0.09, 0.085, 0.97), edge, 18.0))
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
	if G.field == null: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		G.field.player.look(e.relative)
		return
	if not e is InputEventKey or not e.pressed or e.echo: return
	if e.physical_keycode == KEY_ESCAPE:
		if panel.visible: close()
		else: open(pause_panel, Vector2(420, 480))
		get_viewport().set_input_as_handled()
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit: return
	var opens := {"map": open_map, "character": open_character, "inventory": open_inventory, "realm": open_realm, "journal": open_journal, "help": open_help}
	for a in opens:
		if e.is_action_pressed(a):
			if panel.visible and _tab == a: close()
			else:
				opens[a].call()
				_tab = a
			return
	if panel.visible: return
	if e.is_action_pressed("interact"): hud.interact()
	elif e.is_action_pressed("quicksave"): G.say("Saved" if G.save_game() else "You cannot save here", Color.KHAKI)
	else:
		for a in KEYS:
			if a in ["forward", "back", "left", "right", "sprint", "interact", "quicksave"] or opens.has(a): continue
			if e.is_action_pressed(a): G.field.player.on_action(a)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and G.field and not panel.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: open(pause_panel, Vector2(420, 480))
	if what == NOTIFICATION_WM_CLOSE_REQUEST and G.field: G.save_and_leave()

func start_play() -> void:
	if _title:
		_title.queue_free()
		_title = null
	close()

func open(b: Callable, size_ := Vector2(1100, 760)) -> void:
	_tab = ""
	builder = b
	panel.custom_minimum_size = size_
	panel.visible = true
	get_tree().paused = G.field != null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()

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
	for i in 3:
		panel.reset_size()
		await get_tree().process_frame

func close() -> void:
	if G.world and G.world.s.winner >= 0: G.world.s["epilogue"] = true # the world goes on after the peace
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
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else body).add_child(l)
	return l
func head(s: String, parent: Node = null) -> void: text("[color=#e8c873]%s[/color]" % s, parent, 22)
func button(s: String, f: Callable, parent: Node = null, off := false, stay := true) -> Button:
	var b := Button.new()
	b.text = s
	b.disabled = off
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Sfx.play("click")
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
		_title.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_title)
		move_child(_title, 0)
	open(_title_panel, Vector2(560, 430))
func _title_panel() -> void:
	text("[center][color=#e8c873]BANNERS & BOONS[/color][/center]", null, 40)
	text("[center]An open-world RPG inside a war that does not wait for you.\nThe land your side holds is the build you play.[/center]")
	button("New Game", func():
		ng.seed = randi() % 100000
		_preview = null
		open(_new_panel, Vector2(1180, 800)), null, false, false)
	button("Continue", func():
		if not G.load_game(): G.say("The save could not be read", Color.TOMATO), null, not FileAccess.file_exists(G.SAVE), false)
	button("Controls", func(): open(help_panel, Vector2(900, 700)), null, false, false)
	button("Quit", func(): get_tree().quit(), null, false, false)

func _new_panel() -> void:
	head("A new war")
	if _preview == null or _preview.s.seed != ng.seed: _preview = World.create(ng.seed, 0, 1, true)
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
	head("Your side", v)
	var nr := row(v)
	for n in _preview.s.nations:
		var bx := VBoxContainer.new()
		bx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nr.add_child(bx)
		_pick(bx, n.name, ng.nation == n.id, func(): ng.nation = n.id)
		var b := _preview.boons(n.id)
		var th: Array = DB.SKILLS.duplicate()
		th.sort_custom(func(x, y): return b.themes.get(x, 0) > b.themes.get(y, 0))
		var s := "Strongest traditions: " + ", ".join(th.slice(0, 4).map(func(k): return "%s (%d%% of the world's)" % [skill(k), b.wards[k] * 100]))
		for e in b.list:
			if e.tier == "province": s += "\n" + col(e.name, Color.AQUAMARINE)
		text(s, bx, 13)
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
		var theirs := Boons.fit(_preview.boons(1 - ng.nation).mods, sk)
		var note := col("This side's land suits you", Color.LIGHT_GREEN) if mine > theirs * 1.15 else (col("The enemy holds the land you need: a harder road", Color.SALMON) if theirs > mine * 1.15 else col("An even footing on either side", Color.KHAKI))
		text("%s\n%s\n%s" % [bg.desc, ", ".join(bg.skills.keys().map(func(q): return "%s %d" % [skill(q), bg.skills[q]])), note], bx, 13)
	var br := row()
	button("Back", show_title, br, false, false)
	var go := button("Begin", func(): G.new_game(ng.seed, ng.nation, ng.diff, ng.bg, ng.name if ng.name.strip_edges() != "" else "Wayfarer"), br, false, false)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _pick(p: Node, s: String, on: bool, f: Callable) -> void:
	var b := button(("> " if on else "") + s, f, p)
	if on: b.add_theme_color_override("font_color", Color.GOLD)

# ---------------------------------------------------------------- pause, help, end
func pause_panel() -> void:
	head("Paused")
	button("Resume", close, null, false, false)
	button("Save" if G.can_save() else "Save (not in battle or underground)", func(): G.say("Saved" if G.save_game() else "Could not save", Color.KHAKI), null, not G.can_save())
	button("Load last save", func(): G.load_game(), null, not FileAccess.file_exists(G.SAVE), false)
	button("Controls", open_help, null, false, false)
	var r := row()
	text("Volume", r)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = Sfx.volume
	s.custom_minimum_size.x = 220
	s.value_changed.connect(func(x): Sfx.volume = x)
	r.add_child(s)
	button("Full screen", func(): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN))
	button("Save and return to title", func():
		G.save_and_leave()
		G.end_session()
		show_title(), null, false, false)
	button("Save and quit", func():
		G.save_and_leave()
		get_tree().quit(), null, false, false)

func open_help() -> void: open(help_panel, Vector2(900, 740))
func help_panel() -> void:
	head("How to play")
	var v := scroll()
	text("""[b]WASD[/b] move   [b]Mouse[/b] look   [b]Shift[/b] sprint   [b]Space[/b] jump   [b]Q[/b] dodge (untouchable while rolling)
[b]Left click[/b] attack (hold and release with a bow)   [b]Right click[/b] block (needs a shield if you use a staff)
[b]X[/b] swap to bow and back   [b]T[/b] change arrows   [b]1-6[/b] abilities   [b]F / G[/b] health / mana potion   [b]H[/b] mount, dismount or whistle for your horse
[b]V[/b] next loadout   [b]R[/b] raid the enemy village or town you stand in   [b]E[/b] speak, enter, open, climb   [b]M[/b] map   [b]C[/b] character and perks   [b]I[/b] gear   [b]B[/b] what the realm gives you   [b]J[/b] journal   [b]F5[/b] save   [b]Esc[/b] menu

%s
Every settlement teaches one of ten traditions. While your nation holds it, you gain its boon in full and your soldiers gain about a third.
[b]Settlements[/b] give a small bonus and one of: a [i]Sanctum[/i] (unlocks an ability), a [i]Workshop[/i] (better wares, special arrows), or a [i]Barracks[/i] (a troop type).
[b]Counties[/b], held by their seat and most of their land, add a Doctrine and a mighty ability. Neighbouring counties of rival traditions feud and weaken each other.
[b]Provinces[/b], held whole, awaken a Relic that ties two traditions together.
Lose the land and you lose all of it. Gold-rimmed abilities on your bar depend on land.

%s
You do not command the army. Win battles and do deeds to earn influence, then petition the council from the map or a town hall. They weigh your plea against their own plans.
Ride to a friendly camp and you can talk its commander into marching at once. Join any battle by riding to it: each soldier stands for several men, and your kills count for more. Leave, and it goes on without you.
Tavern talk reveals enemy plans about a day before they land. Shadow builds can sabotage enemy towns; Faith and Command builds can strengthen their own.

%s
You may enter any settlement, even an enemy's, unless a battle is raging there. Prices follow who holds the settlement, its county and its province. Signs show each trade; taverns and larger shops are entered through the door.

%s
[b]R[/b] in an enemy village or town turns your own band on its garrison. No army will come to help, and falling or fleeing loses the fight, but win and the place changes hands. Go where defenders are few, by night, with followers. A tavern can hire you a whole mercenary band for two days. Cities are beyond any raid.

%s
[b]Archer towers[/b]: more range and force for shots, shelter from theirs; blades must climb up after you.
[b]Ley circles[/b]: stronger spells and fast mana, most of all for the circle's own element.
[b]Barricades[/b]: half damage from shots, more armour, and they stop a charge.   [b]War standards[/b]: harder melee blows and quick stamina.
Soldiers of both sides use them too.

%s
You can fight, shoot and cast from the saddle. Melee blows at the gallop hit much harder, but a heavy blow throws you, and spears are deadly to riders. Both nations field cavalry: light riders everywhere, and lancers, horse archers and mounted mages from towns with barracks and counties held whole.

%s
Under gear you can keep three loadouts, each with its own equipment, ability bar and arrows. Swapping in a fight costs you a moment. Merchants stock plain weapons of every trade.""" % [col("THE LAND IS YOUR BUILD", Color.GOLD), col("THE WAR", Color.GOLD), col("TOWNS", Color.GOLD), col("RAIDS", Color.GOLD), col("GOOD GROUND", Color.GOLD), col("HORSES", Color.GOLD), col("LOADOUTS", Color.GOLD)], v)
	button("Close", close if G.field else show_title, null, false, false)

func show_end() -> void: open(_end_panel, Vector2(640, 380))
func _end_panel() -> void:
	var won: bool = G.world.s.winner == G.nation()
	text("[center]%s[/center]" % col("VICTORY" if won else "DEFEAT", Color.GOLD if won else Color.TOMATO), null, 44)
	text("[center]%s has won the war on day %d.\n\n%s fought in %d battles, felled %d foes and reached level %d.[/center]" % [G.world.nation(G.world.s.winner).name, int(G.world.s.hour / 24) + 1, G.hero.h.name, G.hero.h.battles, G.hero.h.kills, G.hero.h.level])
	button("Keep wandering", func():
		G.world.s["epilogue"] = true
		close(), null, false, false)
	button("Title", func():
		G.end_session()
		show_title(), null, false, false)

# ---------------------------------------------------------------- map
func open_map() -> void: open(_map_panel, Vector2(1480, 850))
func _map_panel() -> void:
	var top := row()
	for i in 3: _pick(top, ["Who holds it", "What it teaches", "Worth to my build"][i], _map_mode == i, func(): _map_mode = i)
	text("Wheel zooms, drag pans, right-click sets a marker. Ring centre = tradition. Triangles = known sites.", top, 13)
	button("Wait 6 hours", func(): _wait(6.0), top)
	button("Close", close, top, false, false)
	var h := row()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mv := MapView.new()
	mv.mode = _map_mode
	mv.sel = _sel_sid
	h.add_child(mv)
	mv.setup(G.world)
	if _mv_state.size() > 0:
		mv.zoom = _mv_state[0]
		mv.pan = _mv_state[1]
	mv.tree_exiting.connect(func(): _mv_state = [mv.zoom, mv.pan])
	var side := scroll(h)
	mv.picked.connect(func(sid):
		_sel_sid = sid
		for c in side.get_children(): c.queue_free()
		_sett_info(side, sid))
	if _sel_sid >= 0: _sett_info(side, _sel_sid)
	else: _war_info(side)
var _mv_state := []

func _wait(hrs: float) -> void:
	if G.field.live or G.field.dungeon or G.field.in_danger: G.say("Not with foes about", Color.TOMATO)
	else: G.pass_time(hrs)

func _war_info(v: Node) -> void:
	head("The war", v)
	for n in G.world.s.nations: text("%s: %d%% of the land" % [col(n.name, n.color.lightened(0.4)), G.world.share(n.id) * 100], v)
	text("A nation reduced to 12% of the land, or with no city left, sues for peace.", v, 13)
	var b := G.best_target()
	if b >= 0: text("The frontier prize for your build is %s. Click it for the reasons." % col(G.world.s.setts[b].name, Color.GOLD), v)
	head("Lately", v)
	for l in G.world.s.log.slice(0, 14): text("Day %d: %s" % [int(l.h / 24) + 1, l.text], v, 13)

func _sett_info(v: Node, sid: int) -> void:
	var w: World = G.world
	var t: Dictionary = w.s.setts[sid]
	var c: Dictionary = w.s.counties[t.county]
	var p: Dictionary = w.s.provinces[t.province]
	var arch: Dictionary = DB.PROVINCES[p.arch]
	var me := G.nation()
	var mine: bool = t.owner == me
	head("%s%s" % [t.name, "  (capital)" if w.s.nations.any(func(n): return n.capital == sid) else ""], v)
	var known: bool = mine or t.visited
	text("%s%s of %s, %s\nHeld by %s\nGarrison: %s%s" % [World.TYPE_NAMES[t.type], ", county seat" if t.seat else "", c.name, p.name, col(w.nation(t.owner).name, w.nation(t.owner).color.lightened(0.4)),
		str(int(t.garrison)) if known else "unknown (visit it)", "  + armies" if not w.defenders(sid, t.owner).is_empty() and known else ""], v)
	if t.battle >= 0:
		var b := w.battle(t.battle)
		text(col("BATTLE: %d %s attack %d %s" % [b.atk_men, w.nation(b.atk).adj, b.def_men, w.nation(b.def).adj], Color.ORANGE), v)
	for a in w.s.armies:
		if a.target == sid and (a.known or a.nation == me) and a.order != "": text(col("The %s %s (%d men) means to %s it, in about %d hours" % [w.nation(a.nation).adj, a.name, a.men, a.order, G.eta_hours(a)], w.nation(a.nation).color.lightened(0.4)), v, 13)
	text("%s  %s\n%s" % [col(DB.SITES[t.theme][t.site][0], DB.COLORS[t.theme]), stars(Boons.fit(Boons.site_mods(t), G.hero.levels())), DB.mods_text(Boons.site_mods(t), w.diff().boon)], v)
	text(col(_site_unlock(t), Color.LIGHT_BLUE), v, 13)
	var d: Array = DB.DOCTRINES[c.theme][c.doctrine]
	var ca: Dictionary = DB.ABILITIES[DB.ability_of(c.theme, 3)]
	text("%s %s  %s\n%s\nUnlocks %s: %s" % [c.name, ["(not ours)", "(ours)", "(wholly ours)"][w.county_control(c.id, me)], col(d[0], DB.COLORS[c.theme]) + " " + stars(Boons.fit(d[1], G.hero.levels())), DB.mods_text(d[1], w.diff().boon), ca.name, ca.desc], v, 13)
	text("%s: %d of 3 counties ours\n%s\n%s" % [p.name, w.province_control(p.id, me), col(arch.relic, Color.AQUAMARINE) + " " + stars(Boons.fit(arch.mods, G.hero.levels())), DB.mods_text(arch.mods, w.diff().boon)], v, 13)
	var sw := Boons.swing(w, sid, me, G.hero.levels())
	if not sw.notes.is_empty(): text(col(("Losing" if mine else "Taking") + " this place alone would " + ("cost" if mine else "win") + " us: " + ", ".join(sw.notes), Color.GOLD), v)
	text("Prices here: %d%% of the usual" % (w.price_mult(sid, me) * 100), v, 13)
	button("Travel here (%.0f hours%s)" % [Vector2(G.field.player.position.x, G.field.player.position.z).distance_to(t.pos) / 170.0, "" if mine else ", risk of patrols"], func():
		close()
		G.travel(sid), v, G.field.live != null or G.field.dungeon != null, false)
	var kind := "defend" if mine else "attack"
	if mine or w.links[sid].any(func(n): return w.s.setts[n].owner == me):
		var cost := G.petition_cost(sid)
		var odds := w.petition_odds(me, kind, sid, G.sway())
		if odds <= 0.0: text(col("The council will not hear of it: " + ("a battle is already joined there." if t.battle >= 0 else "too few men are free to try those walls." if not mine else "nothing threatens it."), Color.GRAY), v, 13)
		else: button("Petition the council to %s (%d influence, %d%% they act)" % [kind, cost, odds * 100], func(): G.petition(kind, sid), v, G.hero.h.influence < cost)
	else: text("Too deep in enemy land for the council to consider.", v, 13)
	button("Set marker", func(): marker = t.pos, v)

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
	return "Barracks: %s fight in our armies and can join your retinue" % (DB.TROOPS["t_" + t.theme].name + "s")

# ---------------------------------------------------------------- character
func open_character() -> void: open(_char_panel, Vector2(1240, 820))
func _char_panel() -> void:
	var h: Hero = G.hero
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
		b.tooltip_text = "%s\n%s" % [a.desc, "From skill" if h.known[id] == "skill" else "From holding " + h.known[id]]
		b.add_theme_color_override("font_color", DB.COLORS[a.skill])
	var v := scroll(cols_)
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
	head("What the enemy has", v)
	if w.diff().ward > 0.0:
		var eb := w.boons(1 - G.nation())
		var th: Array = DB.SKILLS.duplicate()
		th.sort_custom(func(x, y): return eb.wards[x] > eb.wards[y])
		text("Their soldiers resist what their land teaches. Take it and the resistance fades: " + ", ".join(th.slice(0, 6).map(func(k): return "%s %d%%" % [skill(k), minf(eb.wards[k] * w.diff().ward, 0.6) * 100])), v)
	else: text("On Story difficulty the enemy gains no resistances.", v)
	button("Close", close, null, false, false)

func open_journal() -> void: open(_journal_panel, Vector2(900, 740))
func _journal_panel() -> void:
	head("Journal")
	var v := scroll()
	head("Contracts", v)
	if G.hero.h.contracts.is_empty(): text("None. Tavern keepers know who is paying.", v)
	for c in G.hero.h.contracts.duplicate():
		var r := row(v)
		text("%s%s   %s" % [c.text, " (%d/%d)" % [c.n, c.need] if c.has("need") else "", col("%d gold, %d influence" % [c.gold, c.inf], Color.GRAY)], r)
		if c.has("poi") or c.has("sid"): button("Mark", func(): marker = G.world.s.pois[c.poi].pos if c.has("poi") else G.world.s.setts[c.sid].pos, r)
		button("Abandon", func(): G.hero.h.contracts.erase(c), r)
	head("Known threats", v)
	var any := false
	for a in G.world.s.armies:
		if a.nation != G.nation() and a.known and a.order == "attack":
			any = true
			text("The %s (%d men) against %s, arriving in about %d hours" % [a.name, a.men, G.world.s.setts[a.target].name, G.eta_hours(a)], v)
	if not any: text("None you have heard of. Taverns hear first.", v)
	head("Chronicle", v)
	for l in G.world.s.log.slice(0, 40): text("Day %d, %02d:00   %s" % [int(l.h / 24) + 1, int(l.h) % 24, l.text], v, 13)
	button("Close", close, null, false, false)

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
	if not mine: text(col("Enemy-held. They will take your coin, at a price.", Color.SALMON), null, 13)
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

func _merchant(v: Node, t: Dictionary) -> void:
	text("Prices: %d%% of the usual. Holding the settlement, its county and its province each bring them down." % (G.world.price_mult(t.id, G.nation()) * (1.0 - G.hero.st("price")) * 100), v, 13)
	for k in ["health", "mana"]:
		var c := G.price(28, t.id)
		button("%s potion, %d gold (you have %d)" % [k.capitalize(), c, G.hero.h.potions[k]], func():
			if G.pay(c): G.hero.h.potions[k] += 1, v, G.hero.h.gold < c)
	for it in G.stock(t.id):
		var r := row(v)
		text(_item(it), r)
		button("Buy %d" % G.price(it.value, t.id), func(): G.buy(t.id, it), r, G.hero.h.gold < G.price(it.value, t.id))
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
	head("Beds", v)
	var c := G.price(8, t.id)
	var r2 := row(v)
	for hrs in [4, 8, 24]: button("Rest %d hours, %d gold" % [hrs, c], func():
		if G.pay(c):
			G.rest(hrs)
			_rumors = []
			if G.world.s.setts[_town].battle >= 0 or G.world.s.setts[_town].owner != t.owner: close(), r2)
	head("Work", v)
	for o in G.offers(t.id):
		var r := row(v)
		text("%s   %s" % [o.text, col("%d gold, %d influence" % [o.gold, o.inf], Color.GRAY)], r)
		button("Accept", func(): G.accept(o), r)
	head("Swords for hire", v)
	_hire(v)

func _hire(v: Node) -> void:
	text("Retinue %d / %d%s" % [G.hero.followers(), G.hero.retinue_cap(), "   and a hired band" if G.has_band() else ""], v)
	button("Hire a mercenary band: 5 fighters for 2 days, %d gold (beyond your retinue limit)" % G.band_price(_town), func(): G.hire_band(_town), v, G.has_band() or G.hero.h.gold < G.band_price(_town))
	for k in G.recruits(_town):
		var d: Dictionary = DB.TROOPS[k]
		button("%s, %d gold   (%d health, %d damage, %s)" % [d.name, G.price(d.cost, _town), d.hp, d.dmg, DB.SKILL_NAMES[d.skill]], func(): G.hire(_town, k), v, G.hero.followers() >= G.hero.retinue_cap() or G.hero.h.gold < G.price(d.cost, _town))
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
	if not mine:
		head("A stranger in %s" % t.name, v)
		text("About %d men hold this place." % t.garrison, v)
		var wait: bool = w.s.hour < t.get("sab", -99.0) + 24.0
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
	if t.type == 0:
		text("Towns and cities keep a seat for the war council.", v, 13)
		return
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
		var odds := w.petition_odds(G.nation(), o.kind, o.sid, G.sway())
		button("Petition: %d influence, %d%%" % [c, odds * 100] if odds > 0.0 else "Too few men free", func(): G.petition(o.kind, o.sid), r, odds <= 0.0 or G.hero.h.influence < c)

# ---------------------------------------------------------------- raids
func open_raid() -> void:
	var p := Vector2(G.field.player.position.x, G.field.player.position.z)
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
	head("Attack %s?" % t.name)
	text("%d men hold this %s%s. Falling on them unannounced leaves about %d who reach their weapons%s." % [men, World.TYPE_NAMES[t.type].to_lower(), ", soldiers of a resting army among them" if men > t.garrison + 1.0 else "", left, "" if hit_ > 0.0 else ": they are on their guard after the last attempt"])
	text("With you: %d follower%s. No army is coming. Night and the Shadow skill improve surprise." % [band, "" if band == 1 else "s"])
	var each: float = left * (1.0 + 0.4 * t.type) / (8.0 + band * 5.0 + G.hero.h.level * 1.2)
	text(col(["A fair fight.", "Dangerous.", "Very likely a disaster."][0 if each < 1.7 else 1 if each < 3.4 else 2], [Color.LIGHT_GREEN, Color.ORANGE, Color.TOMATO][0 if each < 1.7 else 1 if each < 3.4 else 2]), null, 18)
	text("They break when three quarters are down. If you fall or flee, the attack fails and they stay on guard for two days. If you win, %s is ours, held by about %d until an army relieves them." % [t.name, 13 + 4 * band])
	button("Attack", func():
		close()
		G.raid(_town), null, false, false)
	button("Not today", close, null, false, false)

# ---------------------------------------------------------------- friendly camps
var _army := {}
func open_camp(a: Dictionary) -> void:
	_army = a
	open(_camp_panel, Vector2(900, 640))
func _camp_panel() -> void:
	var w: World = G.world
	var a := _army
	head("%s, commander of the %s" % [a.commander, a.name])
	text("%d men. %s" % [a.men, {"idle": "Resting and refitting.", "muster": "Mustering to %s %s." % [a.order, w.s.setts[a.target].name if a.target >= 0 else ""], "siege": "Camped before %s." % (w.s.setts[a.target].name if a.target >= 0 else "")}.get(a.state, "On the move.")])
	var v := scroll()
	if a.state == "siege":
		button("\"Sound the assault. Now.\"  The battle for %s begins at once" % w.s.setts[a.target].name, func():
			close()
			w.start_assault(a)
			G.on_control_changed(), v, false, false)
		return
	head("Talk them into marching", v)
	text("They go when they like the odds or owe you enough. No council needed, but it costs influence, and they still take half a day on the road.", v, 13)
	var foes: Array = w.s.setts.filter(func(t): return t.owner != G.nation() and t.battle < 0 and w.links[t.id].any(func(n): return w.s.setts[n].owner == G.nation()) and t.pos.distance_to(a.pos) < 1100.0)
	foes.sort_custom(func(x, y): return x.pos.distance_to(a.pos) < y.pos.distance_to(a.pos))
	for t in foes.slice(0, 8):
		var ratio: float = a.men / maxf(w.defence(t.id), 1.0)
		var c := int(G.petition_cost(t.id) * clampf(2.0 - ratio, 0.5, 2.5))
		var sw := Boons.swing(w, t.id, G.nation(), G.hero.levels())
		var bad: bool = ratio < 0.5
		button("%s   %s%s   odds %.1f to 1   %s" % [t.name, "*".repeat(clampi(roundi(sw.value * 5), 0, 5)), DB.SKILL_NAMES[t.theme], ratio, "\"That is suicide.\"" if bad else "%d influence" % c], func():
			G.hero.h.influence -= c
			if w._order(a, "attack", t.id):
				a.until = w.s.hour + 1.0
				G.say("\"Break camp! We march on %s.\"" % t.name, Color.LIGHT_GREEN)
				G.hero.gain("command", 20.0, w)
			else: G.hero.h.influence += c
			close(), v, bad or G.hero.h.influence < c or a.state != "idle", false)
	if a.state != "idle": text("They already have their orders.", v, 13)
	button("Leave", close, null, false, false)
