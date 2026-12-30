class_name Hud extends Control
signal used(label: String)   # [E], for the playtest recorder
var ui: CanvasLayer
var toasts: Array = []   # [text, color, time]
var hurt := 0.0
var _hp := 0.0
var _late := 0.0
var _spot := {}
var _t := 0.0

## Nothing is on the screen unless it has just changed or you have just asked. Four sheets come up by themselves and go away again; holding [Alt] brings all of them,
## and writes the names of places on the country. In the settings they can be told to stay.
const STAY := {"body": 5.0, "sky": 6.0, "jobs": 9.0, "way": 3.5} # seconds
var on: CanvasItem = self # the sheet that is being drawn
var sheets := {}
var _up := {}             # sheet -> seconds that it still has
var _said := {}           # sheet -> what it said last
var _yaw := 0.0
var _turned := 0.0
var _asked := 0.0         # how far [Alt] has brought things up
var _hour := 0.0

func _ready() -> void:
	for k in STAY:
		var c := Control.new()
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.modulate.a = 0.0
		c.draw.connect(func() -> void:
			if G.field == null: return
			on = c
			call("_" + k)
			on = self)
		add_child(c)
		sheets[k] = c

func stir(k: String, secs := 0.0) -> void: _up[k] = maxf(_up.get(k, 0.0), secs if secs > 0.0 else STAY[k])
func shown(k: String) -> bool: return sheets[k].modulate.a > 0.5

func _attend(dt: float) -> void: # what has just changed?
	var h: Hero = G.hero
	var p: Player = G.field.player
	var w: World = G.world
	var new_: bool = w.s.get("ford", {}).get("stage", "over") != "over" or not G.field.crossing.night.is_empty() or G.field.dungeon is Nights # the very first morning: nothing to read
	if new_: for k in STAY: _up[k] = 0.0
	elif _said.is_empty(): for k in STAY: stir(k, 16.0) # when you arrive you may look at all of it
	var tell := func(k: String, what: Variant) -> void:
		var now := str(what)
		if _said.get(k, now) != now: stir(k)
		_said[k] = now
	var fight: bool = G.field.live != null or G.field.in_danger or p.draw > 0.0 or p.blocking or not p.cds.is_empty()
	if fight or hurt > 0.0 or h.hp < h.st("max_hp") * 0.35 or h.sp < h.st("max_sp") * 0.5 or h.mp < h.st("max_mp") * 0.5: stir("body", 3.0)
	tell.call("body", [h.h.level, h.h.gold, int(h.h.influence), h.h.potions, h.h.hotbar, h.h.arrow, h.h.loadout, roundi(h.hp / 4.0)])
	if G.field.dungeon == null:
		var at: Vector2 = G.field.flat(p.position)
		if absf(w.s.hour - _hour) > 0.9: stir("sky") # you slept, or waited
		_hour = w.s.hour
		tell.call("sky", [w.land.county_at(at.x, at.y), w.logistics.weather(), World.daylight(w.s.hour)])
	tell.call("jobs", [h.h.contracts.map(func(c): return [c.text, c.get("n", 0)]), Callers.marks(w).map(func(q): return [q.title, q.mine, q.get("pos", 0)]), G.field.runner.line, h.h.attr_points])
	_turned = maxf(_turned - dt * 0.6, 0.0) + absf(wrapf(p.yaw - _yaw, -PI, PI)) # somebody who turns round is looking for something
	_yaw = p.yaw
	if _turned > 0.8 or G.field.live != null: stir("way")
	if not G.route_waypoint().is_empty() or w.logistics.convoy(ui.track_convoy).get("pledged", false) or not G.field.prowl.marks().is_empty(): stir("way", 1.0)
	tell.call("way", ui.marker)
	var asked: bool = Input.is_action_pressed("look") and not ui.panel.visible
	_asked = move_toward(_asked, 1.0 if asked else 0.0, dt * 5.0)
	if asked: h.h["looked"] = true
	elif Prefs.quiet and not h.h.has("looked") and _up.jobs > 0.0 and _up.jobs <= dt: # once, when it has all gone away for the first time
		h.h["looked"] = true
		G.say("Hold Alt to look round: how you are, what you have promised, and the names of places", Color.KHAKI)
	if new_ and not asked: for k in STAY: _up[k] = 0.0
	for k in STAY:
		_up[k] = maxf(_up.get(k, 0.0) - dt, 0.0)
		var c: Control = sheets[k]
		var want := 1.0 if asked or (not Prefs.quiet or _up[k] > 0.0) and not G.field.talk.on() else 0.0 # nobody reads a compass in the middle of a sentence
		c.modulate.a = move_toward(c.modulate.a, want, dt * (5.0 if want > 0.0 else 1.1))
		c.visible = c.modulate.a > 0.01
		if c.visible: c.queue_redraw()

func _far(m: float) -> String: # nobody here has ever said how many metres it was
	var w: World = G.world
	var hours := m / (11.0 if not G.field.player.dead and is_instance_valid(G.field.player.steed) or G.field.player.mounted else 6.0) * w.hours_per_second()
	var now := fmod(w.s.hour, 24.0)
	if hours < 0.25: return "close by"
	if hours < 0.8: return "within the hour"
	if World.daylight(now) and now + hours > World.DUSK: return "not before dark"
	if World.daylight(now) and now + hours > World.DUSK - 2.5: return "just before dark"
	if hours < 1.6: return "about an hour"
	return "%s hours" % ["two", "three", "four", "five", "six", "seven", "eight"][clampi(roundi(hours) - 2, 0, 6)] if hours < 8.5 else "tomorrow"

func _names(a: float) -> void: # written on the country, while you look round
	if G.field.dungeon: return
	var p: Player = G.field.player
	var here: Vector2 = G.field.flat(p.position)
	var list := []
	for t in G.world.s.setts:
		var d: float = t.pos.distance_to(here)
		if d < 3000.0 and d > World.radius(t): list.append([d, t.pos, t.name, G.world.nation(t.owner).color.lightened(0.55), 10.0 + 6.0 * t.type])
	for q in G.world.s.pois: if q.found and q.pos.distance_to(here) < 700.0: list.append([q.pos.distance_to(here), q.pos, q.name, Color(0.90, 0.84, 0.66), 8.0])
	for q in Callers.marks(G.world): if q.has("pos") and q.mine: list.append([q.pos.distance_to(here) - 400.0, q.pos, q.text.replace("  [J]", ""), Color.THISTLE, 26.0])
	list.sort_custom(func(x, y): return x[0] < y[0])
	var used := []
	var serif := Ornament.serif()
	for q in list:
		var at: Vector3 = G.field.at(q[1], q[4])
		if p.cam.is_position_behind(at): continue
		var s := p.cam.unproject_position(at)
		if s.x < 60.0 or s.x > size.x - 60.0 or s.y < 0.0 or s.y > size.y: continue
		s.y = clampf(s.y, 90.0, size.y * 0.7)
		var box := Rect2(s - Vector2(95, 20), Vector2(190, 40))
		while used.any(func(u): return u.intersects(box)) and box.position.y > 60.0: box.position.y -= 14.0
		if used.any(func(u): return u.intersects(box)): continue
		used.append(box)
		var m := box.get_center()
		if m.y < s.y - 26.0: draw_line(m + Vector2(0, 20), s, Color(0.95, 0.90, 0.76, 0.4 * a), 1.0, true)
		var big := 20 if q[0] < 900.0 else 16
		for k in 2:
			var words: String = [q[2], _far(maxf(q[1].distance_to(here), 0.0))][k]
			var y := m.y + k * 15.0
			draw_string_outline(serif, Vector2(m.x - 170, y), words, HORIZONTAL_ALIGNMENT_CENTER, 340, [big, 13][k], 5, Color(0.06, 0.05, 0.04, 0.75 * a))
			draw_string(serif, Vector2(m.x - 170, y), words, HORIZONTAL_ALIGNMENT_CENTER, 340, [big, 13][k], Color([q[3], Color(0.92, 0.88, 0.78)][k], a))
		if used.size() >= 11: break

func add_toast(text: String, col: Color) -> void:
	for t in toasts:
		if t[0] == text:
			t[2] = 6.0
			return
	toasts.append([text, col, 6.5])
	if toasts.size() > 7: toasts.pop_front()

func _process(dt: float) -> void:
	for t in toasts.duplicate():
		if G.field and G.field.talk.on(): break # it will keep
		t[2] -= dt
		if t[2] <= 0.0: toasts.erase(t)
	queue_redraw() # on the title too, or the last game's bars stay there and nobody sees a message
	if G.field == null: return
	_t -= dt
	if _t <= 0.0:
		_t = 0.12
		_spot = G.field.interact_spot()
	if G.hero.hp < _hp - 0.5: hurt = 0.5
	_hp = G.hero.hp
	var now: float = _hp / maxf(G.hero.st("max_hp"), 1.0)
	_late = now if _late < now else move_toward(_late, now, dt * (0.05 if hurt > 0.0 else 0.4)) # what the last blow took, for a moment
	hurt = maxf(hurt - dt, 0.0)
	_attend(dt)

func interact() -> void:
	if G.field.talk.on(): return G.field.talk.skip()
	if _spot.is_empty() or G.field.player.dead: return
	used.emit(_spot.label)
	_spot["do"].call()

func _text(p: Vector2, s: String, size_ := 16, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := get_theme_default_font()
	on.draw_string_outline(f, p, s, align, width, size_, 5, Color(0, 0, 0, 0.75))
	on.draw_string(f, p, s, align, width, size_, col)

func _bar(r: Rect2, v: float, m: float, col: Color, label := "", lost := 0.0) -> void:
	if r.size.y > 7.0: Ornament.bar(on, r, v / maxf(m, 1.0), col, lost)
	else:
		on.draw_rect(r.grow(1.5), Color(0, 0, 0, 0.6))
		on.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v / maxf(m, 1.0), 0, 1), r.size.y)), col)
	if label != "": _text(r.position + Vector2(0, r.size.y - 3), label, 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw() -> void:
	var w := size.x
	var hgt := size.y
	if G.field:
		var h: Hero = G.hero
		var p: Player = G.field.player
		if hurt > 0.0:
			for i in 5: draw_rect(Rect2(i * 14, i * 14, w - i * 28, hgt - i * 28), Color(0.8, 0.05, 0.05, hurt * 0.35), false, 14)
		if p.veil > 0.0: draw_rect(Rect2(0, 0, w, hgt), Color(0.12, 0.05, 0.25, 0.22))
		var mid := Vector2(w / 2, hgt / 2)
		if not G.field.talk.on(): draw_circle(mid, 2.0, Color(1, 1, 1, lerpf(0.22, 0.8, maxf(sheets.body.modulate.a, 1.0 if p.using_bow else 0.0))))
		if _asked > 0.02: _names(_asked)
		if p.draw > 0.0: draw_arc(mid, lerpf(26, 8, p.draw), 0, TAU, 24, Color(1, 0.9, 0.6) if p.draw >= 1.0 else Color(1, 1, 1, 0.6), 2)
		if G.field.live: _battle(w)
		if p.orders_t > 0.0:
			var line := ""
			for i in Player.ORDERS.size(): line += "[%d] %s    " % [i + 1, Player.ORDERS[i][1]]
			_text(Vector2(0, hgt * 0.7), line + ("[Tab] Call a hope" if G.field.live and G.field.live.staged() and G.field.live.my_side >= 0 else ""), 18, Color.WHEAT, HORIZONTAL_ALIGNMENT_CENTER, w)
		G.field.prowl.draw(self)
		if not _spot.is_empty() and not ui.lockpick.visible and not G.field.talk.on(): _text(Vector2(0, hgt * 0.64), "[E]  " + _spot.label, 20, Color(1, 0.95, 0.75), HORIZONTAL_ALIGNMENT_CENTER, w)
		var foe: Actor = null # health of the foe under the crosshair
		var bs := 90.0
		for a in G.field.actors:
			if a.dead or a.is_player or a.calm or not a.seen or a.position.distance_to(p.position) > 45.0 or p.cam.is_position_behind(a.position): continue
			var sp: Vector2 = p.cam.unproject_position(a.position + Vector3(0, a.height + 0.25, 0))
			var dd := sp.distance_to(size / 2)
			if G.field.hostile(p, a):
				if dd < bs:
					bs = dd
					foe = a
				if a.hp < a.max_hp or a.boss: _bar(Rect2(sp - Vector2(22, 0), Vector2(44, 4)), a.hp, a.max_hp, Color(0.85, 0.2, 0.15))
			elif a.side == p.side: _bar(Rect2(sp - Vector2(16, 0), Vector2(32, 3)), a.hp, a.max_hp, Color(0.3, 0.75, 0.9) if a.leader == p else Color(0.3, 0.6, 0.35))
		if foe:
			var fy := (166.0 if G.field.live.staged() else 138.0) if G.field.live else 64.0
			_text(Vector2(0, fy - 6), foe.title if foe.title != "" else ("%s (champion)" if foe.boss else "%s") % foe.d.name, 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
			_bar(Rect2(w / 2 - 130, fy, 260, 10), foe.hp, foe.max_hp, Color(0.8, 0.2, 0.15))
		if p.dead: _text(Vector2(0, hgt * 0.45), "You have fallen", 54, Color(0.9, 0.3, 0.25), HORIZONTAL_ALIGNMENT_CENTER, w)
	var ty := hgt - 160.0
	for i in range(toasts.size() - 1, -1, -1) if not (G.field and (G.field.talk.on() or G.field.dungeon is Nights)) else []:
		var t: Array = toasts[i]
		var f := get_theme_default_font()
		var tall := f.get_multiline_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, 560, 15).y # as many lines as it really takes
		ty -= maxf(tall, 20.0) if i < toasts.size() - 1 else maxf(tall, 20.0) - f.get_descent(15)
		var a := minf(t[2], 1.0)
		draw_multiline_string_outline(f, Vector2(28, ty), t[0], HORIZONTAL_ALIGNMENT_LEFT, 560, 15, -1, 5, Color(0, 0, 0, 0.8 * a))
		draw_multiline_string(f, Vector2(28, ty), t[0], HORIZONTAL_ALIGNMENT_LEFT, 560, 15, -1, Color(t[1], a))

# ---------------------------------------------------------------- sheets that come and go
func _body() -> void: # how you are, and what is in your hands
	var w := size.x
	var hgt := size.y
	var h: Hero = G.hero
	var p: Player = G.field.player
	_bar(Rect2(28, hgt - 92, 300, 20), h.hp, h.st("max_hp"), Color(0.75, 0.16, 0.16), "%d / %d%s" % [h.hp, h.st("max_hp"), "  +%d" % p.absorb if p.absorb > 1.0 else ""], _late)
	_bar(Rect2(28, hgt - 66, 260, 14), h.mp, h.st("max_mp"), Color(0.2, 0.4, 0.85), "%d" % h.mp)
	_bar(Rect2(28, hgt - 46, 230, 12), h.sp, h.st("max_sp"), Color(0.35, 0.7, 0.25))
	_text(Vector2(28, hgt - 104), "Level %d   %d gold   %d influence" % [h.h.level, h.h.gold, h.h.influence], 15, Color(0.95, 0.88, 0.65))
	_text(Vector2(28, hgt - 14), "[F] Health %d   [G] Mana %d%s" % [h.h.potions.health, h.h.potions.mana, "   [T] %s" % DB.ARROWS[h.h.arrow].name if p.using_bow else ""], 14)
	if h.h.loadouts.filter(func(l): return l.has("gear")).size() > 1: _text(Vector2(w / 2 + 210, hgt - 14), "[V] Loadout: %s" % h.loadout_name(h.h.loadout), 14, Color(0.9, 0.85, 0.7))
	var gt: String = G.field.ground_text(p)
	if gt != "": _text(Vector2(0, hgt - 92), gt, 15, Color(0.65, 0.95, 1.0), HORIZONTAL_ALIGNMENT_CENTER, w)
	var x := w / 2 - 6 * 33
	for i in 6: # hotbar
		var r := Rect2(x + i * 66, hgt - 78, 60, 60)
		on.draw_rect(r.grow(2), Color(0.05, 0.04, 0.03, 0.80))
		var id: String = h.h.hotbar[i]
		if id != "" and h.known.has(id):
			var a: Dictionary = DB.ABILITIES[id]
			var col: Color = DB.COLORS[a.skill]
			Ornament.icon(on, r, a)
			on.draw_rect(Rect2(r.position + Vector2(0, 47), Vector2(60, 13)), Color(0, 0, 0, 0.62))
			on.draw_rect(r, Color(Ornament.GOLD, 0.9) if a.i >= 2 else col.darkened(0.1), false, 2)
			var room: int = 10
			while room > 7 and get_theme_default_font().get_string_size(a.name, HORIZONTAL_ALIGNMENT_LEFT, -1, room).x > 58.0: room -= 1
			_text(r.position + Vector2(1, 57), a.name, room, Color(0.96, 0.92, 0.82), HORIZONTAL_ALIGNMENT_CENTER, 58)
			if (h.mp if a.res == "mp" else h.sp) < p.ability_cost(id): on.draw_rect(r, Color(0.1, 0.1, 0.2, 0.6))
			if p.cds.has(id):
				on.draw_rect(Rect2(r.position, Vector2(60, 60 * clampf(p.cds[id] / a.cd, 0, 1))), Color(0, 0, 0, 0.65))
				_text(r.position + Vector2(0, 38), "%.0f" % ceilf(p.cds[id]), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 60)
		else: on.draw_rect(r, Color(Ornament.GOLD, 0.35), false, 1)
		_text(r.position + Vector2(3, 13), str(i + 1), 12, Color(1, 1, 1, 0.8))
	var said := G.sentence()
	if not said.is_empty():
		var no: String = G.field.sentences.block(said)
		_text(Vector2(w / 2 - 330, hgt - 14), "[Y] %s, %s" % [said.verb.capitalize(), said.shape] + (" (held)" if not G.field.sentences.held.is_empty() else " (waiting)" if not G.field.sentences.armed.is_empty() else ""), 14, Color(0.5, 0.5, 0.5) if no != "" else DB.COLORS[Sentences.VERBS[said.verb].theme])

func _sky() -> void: # when it is, and where
	var w := size.x
	var hgt := size.y
	var h: Hero = G.hero
	var p: Player = G.field.player
	_text(Vector2(w - 330, 34), "%s   %s" % [G.day_text(), DB.DIFFS[G.world.s.diff].name], 16, Color(0.9, 0.9, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, 300)
	if G.field.dungeon == null:
		var place: Vector2 = G.field.flat(p.position)
		var c: Dictionary = G.world.s.counties[G.world.land.county_at(place.x, place.y)]
		var hold: int = G.world.county_holder(c.id)
		_text(Vector2(w - 430, 56), "%s, %s" % [c.name, G.world.s.provinces[c.province].name], 15, G.world.nation(hold).color.lightened(0.45) if hold >= 0 else Color.GRAY, HORIZONTAL_ALIGNMENT_RIGHT, 400)
		var biome: int = G.world.land.biome_at(place.x, place.y)
		var terrain := str(Land.BIOME_NAMES[biome])
		if G.world.land.bridge_height(G.field.flat(p.position)) > -INF: terrain = "Bridge"
		elif G.field.in_water(p.position): terrain = "Water"
		elif G.world.land.has_road(place.x, place.y): terrain += "  •  Road"
		terrain += "  •  " + Logistics.WEATHER[G.world.logistics.weather()]
		if p.walking: terrain = "Walking  •  " + terrain
		_text(Vector2(w - 430, 77), terrain, 14, Color.WHEAT, HORIZONTAL_ALIGNMENT_RIGHT, 400)

func _jobs() -> void: # what you have said that you would do
	var w := size.x
	var hgt := size.y
	var h: Hero = G.hero
	var p: Player = G.field.player
	var y := 105.0
	for i in h.h.contracts.size():
		var c: Dictionary = h.h.contracts[i]
		_text(Vector2(w - 430, y), "%d  " % (i + 1) + c.text + ("  %d/%d" % [c.n, c.need] if c.has("need") else ""), 13, Color(0.85, 0.82, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, 400)
		y += 18
	if G.field.runner.line != "" and h.h.contracts.size() < 4:
		_text(Vector2(w - 430, y), G.field.runner.line, 13, Color(0.68, 0.72, 0.62), HORIZONTAL_ALIGNMENT_RIGHT, 400)
		y += 18
	if not G.field.live and G.field.dungeon == null: _destinies(w, y + 8)
	if not h.open_perks().is_empty() or h.h.attr_points > 0: _text(Vector2(28, hgt - 126), "[C] Points or perks to spend", 15, Color.GOLD)

func _way() -> void: _compass(size.x, G.field.player)

func _battle(w: float) -> void:
	var L: LiveBattle = G.field.live
	var y := 62.0
	for s in 2:
		var nat: Dictionary = G.world.nation(L.b.atk if s == 0 else L.b.def)
		var r := Rect2(w / 2 - 310 if s == 0 else w / 2 + 10, y, 300, 14)
		Ornament.bar(self, r, 0.0, nat.color)
		var k := clampf(L.men(s) / maxf(L.men0(s), 1.0), 0, 1)
		if L.men0(s) <= 0.0: k = 1.0
		draw_rect(Rect2(r.position + Vector2(r.size.x * (1 - k) if s == 0 else 0.0, 0), Vector2(r.size.x * k, 14)), nat.color)
		_text(r.position + Vector2(0, 32), "%s %s: %d men%s" % [nat.adj, "attack" if s == 0 else "defence", L.men(s), ", +%d squads" % ceili(L.reserve(s) / float(L.SQUAD)) if L.b.sid >= 0 and L.reserve(s) > 0 else ""] if L.men0(s) > 0.0 else "You and %d followers" % G.hero.h.retinue.size(), 14, nat.color.lightened(0.5), HORIZONTAL_ALIGNMENT_RIGHT if s == 0 else HORIZONTAL_ALIGNMENT_LEFT, 300)
	for s in range(2, L.units.size()):
		if L.gone(s): continue
		var nat: Dictionary = G.world.nation(L.nat(s))
		var at := Rect2(w / 2 - 150, y + 82 + 34 * (s - 2), 300, 8)
		_bar(at, L.men(s), maxf(L.men0(s), 1.0), nat.color)
		_text(at.position + Vector2(0, 23), "%s, against both: %d men" % [nat.adj, L.men(s)], 14, nat.color.lightened(0.5), HORIZONTAL_ALIGNMENT_CENTER, 300)
	if L.staged():
		var distance: float = G.field.player.position.distance_to(L.objective_pos)
		var title := "%s  ·  %dm  ·  %s" % [G.world.objective(L.b), distance, L.front_status]
		_text(Vector2(w / 2 - 200, 116), title, 15, Color.WHEAT, HORIZONTAL_ALIGNMENT_CENTER, 400)
		_bar(Rect2(w / 2 - 100, 123, 200, 8), L.b.get("pressure", 0.0), 1.0, Color.GOLD)
		_text(Vector2(w / 2 - 200, 148), G.field.streetfight.status(), 14, Color.WHEAT, HORIZONTAL_ALIGNMENT_CENTER, 400)
		if L.hope and L.hope.over == "":
			var need: float = Hope.JOBS[L.hope.job].hold
			_text(Vector2(w - 430, 300), "%s  ·  %d with you  ·  %dm" % [Hope.JOBS[L.hope.job].name, L.hope.alive().size(), G.field.player.position.distance_to(L.hope.pos)], 15, Color.AQUAMARINE, HORIZONTAL_ALIGNMENT_RIGHT, 400)
			if need > 0.0: _bar(Rect2(w - 230, 308, 200, 7), L.hope.held, need, Color.AQUAMARINE)

func _destinies(w: float, y: float) -> void: # what has come looking for you, and the next thing to do about it
	var list := Callers.marks(G.world)
	for q in list.slice(0, 3):
		_text(Vector2(w - 430, y), q.title, 15, Color.THISTLE if q.mine else Color(0.72, 0.66, 0.72, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, 400)
		var far := ""
		if q.has("pos"):
			var m: float = q.pos.distance_to(G.field.flat(G.field.player.position))
			far = "  %dm" % m if m < 950.0 else "  %.1f km" % (m / 1000.0)
		_text(Vector2(w - 530, y + 17), q.text + far, 13, Color(0.88, 0.84, 0.78) if q.mine else Color(0.7, 0.68, 0.66, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, 500)
		y += 40

func _compass(w: float, p: Player) -> void:
	var c := Vector2(w / 2, 26)
	for i in 26: on.draw_rect(Rect2(c + Vector2(-260 + i * 20, -14), Vector2(20, 28)), Color(0.05, 0.04, 0.03, 0.55 * minf((13.0 - absf(i - 12.5)) / 5.0, 1.0)))
	for s in [-14, 13]: on.draw_line(c + Vector2(-215, s), c + Vector2(215, s), Color(Ornament.GOLD, 0.55), 1.0)
	for i in 24:
		var d := wrapf(p.yaw + i * TAU / 24.0, -PI, PI)
		if absf(d) < 1.1: on.draw_line(c + Vector2(d / 1.2 * 250, -13), c + Vector2(d / 1.2 * 250, -8 if i % 6 else -5), Color(1, 1, 1, 0.45), 1.0)
	on.draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -18), c + Vector2(5, -18), c + Vector2(0, -10)]), Ornament.GOLD)
	var used := []
	var mark := func(ang: float, text: String, col: Color, sz: int) -> void:
		var d := wrapf(ang, -PI, PI)
		if absf(d) > 1.15 or (sz < 15 and used.any(func(u): return absf(u - d) < 0.6)): return
		if sz < 15: used.append(d)
		_text(c + Vector2(d / 1.2 * 250 - 60, 6), text, sz, col, HORIZONTAL_ALIGNMENT_CENTER, 120)
	for i in 4: mark.call(p.yaw - i * PI / 2 if i % 2 == 0 else p.yaw + i * PI / 2, ["N", "E", "S", "W"][i], Color(1, 1, 1, 0.8), 17)
	if G.field.dungeon: return
	var here: Vector2 = G.field.flat(p.position)
	var show := func(pos: Vector2, text: String, col: Color) -> void:
		var v := pos - here
		mark.call(p.yaw + atan2(v.x, -v.y), text, col, 12)
	if G.field.live and G.field.live.staged():
		var v: Vector2 = G.field.flat(G.field.live.objective_pos) - here
		var heading := wrapf(p.yaw + atan2(v.x, -v.y), -PI, PI)
		if absf(heading) <= 1.15:
			var tip := c + Vector2(heading * 212.0, 14.0)
			on.draw_colored_polygon([tip, tip + Vector2(-5, 7), tip + Vector2(5, 7)], Color.GOLD)
	var by_dist: Array = G.world.s.setts.filter(func(t): return t.pos.distance_squared_to(here) < 422500.0)
	by_dist.sort_custom(func(a, b): return a.pos.distance_squared_to(here) < b.pos.distance_squared_to(here))
	var tracked := G.world.logistics.convoy(ui.track_convoy)
	if not tracked.is_empty():
		var distance: float = tracked.pos.distance_to(here)
		show.call(tracked.pos, "Caravan %dm" % distance, Color.CYAN)
		if tracked.pledged and distance < 150.0:
			_text(Vector2(c.x - 145.0, 41), "Escorting caravan" if distance < 58.0 else "Move closer to the caravan", 15, Color.CYAN, HORIZONTAL_ALIGNMENT_CENTER, 290)
	if ui.marker != Vector2.INF: show.call(ui.marker, "V %dm" % ui.marker.distance_to(here), Color.CYAN)
	for q in G.field.terrace.marks() + G.field.beacon.marks() + G.field.streetfight.marks() + G.field.breadline.marks() + G.field.prowl.marks() + G.field.guildwork.marks(): show.call(q.pos, "%s %dm" % [q.name, q.pos.distance_to(here)], q.get("col", Color.GOLD))
	for q in G.quest_spots():
		if not q.get("rough", false): show.call(q.pos, "Quest %d" % q.n, MapView.QUEST)
	for q in Callers.marks(G.world): # an eye over the bar, so that it is never hidden behind the name of a town
		if not q.has("pos") or not q.mine: continue
		var d := wrapf(p.yaw + atan2(q.pos.x - here.x, here.y - q.pos.y), -PI, PI)
		var tip := c + Vector2(clampf(d / 1.2, -0.9, 0.9) * 250.0, -21.0)
		on.draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, 0), tip + Vector2(0, -4.5), tip + Vector2(7, 0), tip + Vector2(0, 4.5)]), Color.THISTLE if absf(d) < 1.15 else Color(Color.THISTLE, 0.5))
		on.draw_circle(tip, 1.8, Color(0.16, 0.08, 0.18))
	if not G.field.live:
		var next := G.route_waypoint()
		if not next.is_empty():
			var dest: Vector2 = next.pos
			var route: Dictionary = G.world.s.regional_route
			var town: Town = G.field.towns.get(route.market)
			if route.stage == 0 and town and not town.gates.is_empty() and here.distance_to(town.t.pos) < town.wall_r + 1.5:
				dest = G.field.flat(town.closest_gate_to(dest))
				next.name = "Market gate"
			var heading := wrapf(p.yaw + atan2(dest.x - here.x, here.y - dest.y), -PI, PI)
			var left := "‹ " if heading < -1.15 else ""
			var right := " ›" if heading > 1.15 else ""
			var position_ := c + Vector2(clampf(heading / 1.2, -1.0, 1.0) * 175.0 - 94.0, 42.0 if tracked.get("pledged", false) else 23.0)
			_text(position_, "%s%s %dm%s" % [left, next.name, here.distance_to(dest), right], 13, Color.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 188)
	for t in by_dist:
		var d: float = t.pos.distance_to(here)
		if d < 650.0 and d > World.radius(t): show.call(t.pos, "%s %dm" % [t.name, d], Color.ORANGE if t.battle >= 0 else G.world.nation(t.owner).color.lightened(0.45))
	for q in G.world.s.pois:
		if q.found and q.cleared < 0.0 and q.pos.distance_to(here) < 400.0 and q.pos.distance_to(here) > 12.0: show.call(q.pos, "* %dm" % q.pos.distance_to(here), Color.KHAKI)
