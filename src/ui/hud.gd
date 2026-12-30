class_name Hud extends Control
signal used(label: String)   # [E], for the playtest recorder
var ui: CanvasLayer
var toasts: Array = []   # [text, color, time]
var hurt := 0.0
var _hp := 0.0
var _late := 0.0
var _spot := {}
var _t := 0.0

func add_toast(text: String, col: Color) -> void:
	for t in toasts:
		if t[0] == text:
			t[2] = 6.0
			return
	toasts.append([text, col, 6.5])
	if toasts.size() > 7: toasts.pop_front()

func _process(dt: float) -> void:
	for t in toasts.duplicate():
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

func interact() -> void:
	if _spot.is_empty() or G.field.player.dead: return
	used.emit(_spot.label)
	_spot["do"].call()

func _text(p: Vector2, s: String, size_ := 16, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := get_theme_default_font()
	draw_string_outline(f, p, s, align, width, size_, 5, Color(0, 0, 0, 0.75))
	draw_string(f, p, s, align, width, size_, col)

func _bar(r: Rect2, v: float, m: float, col: Color, label := "", lost := 0.0) -> void:
	if r.size.y > 7.0: Ornament.bar(self, r, v / maxf(m, 1.0), col, lost)
	else:
		draw_rect(r.grow(1.5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v / maxf(m, 1.0), 0, 1), r.size.y)), col)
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
			draw_rect(r.grow(2), Color(0.05, 0.04, 0.03, 0.80))
			var id: String = h.h.hotbar[i]
			if id != "" and h.known.has(id):
				var a: Dictionary = DB.ABILITIES[id]
				var col: Color = DB.COLORS[a.skill]
				Ornament.icon(self, r, a)
				draw_rect(Rect2(r.position + Vector2(0, 47), Vector2(60, 13)), Color(0, 0, 0, 0.62))
				draw_rect(r, Color(Ornament.GOLD, 0.9) if a.i >= 2 else col.darkened(0.1), false, 2)
				var room: int = 10
				while room > 7 and get_theme_default_font().get_string_size(a.name, HORIZONTAL_ALIGNMENT_LEFT, -1, room).x > 58.0: room -= 1
				_text(r.position + Vector2(1, 57), a.name, room, Color(0.96, 0.92, 0.82), HORIZONTAL_ALIGNMENT_CENTER, 58)
				if (h.mp if a.res == "mp" else h.sp) < p.ability_cost(id): draw_rect(r, Color(0.1, 0.1, 0.2, 0.6))
				if p.cds.has(id):
					draw_rect(Rect2(r.position, Vector2(60, 60 * clampf(p.cds[id] / a.cd, 0, 1))), Color(0, 0, 0, 0.65))
					_text(r.position + Vector2(0, 38), "%.0f" % ceilf(p.cds[id]), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 60)
			else: draw_rect(r, Color(Ornament.GOLD, 0.35), false, 1)
			_text(r.position + Vector2(3, 13), str(i + 1), 12, Color(1, 1, 1, 0.8))
		var said := G.sentence()
		if not said.is_empty():
			var no: String = G.field.sentences.block(said)
			_text(Vector2(w / 2 - 330, hgt - 14), "[Y] %s, %s" % [said.verb.capitalize(), said.shape] + (" (held)" if not G.field.sentences.held.is_empty() else " (waiting)" if not G.field.sentences.armed.is_empty() else ""), 14, Color(0.5, 0.5, 0.5) if no != "" else DB.COLORS[Sentences.VERBS[said.verb].theme])
		var mid := Vector2(w / 2, hgt / 2)
		draw_circle(mid, 2.0, Color(1, 1, 1, 0.8))
		if p.draw > 0.0: draw_arc(mid, lerpf(26, 8, p.draw), 0, TAU, 24, Color(1, 0.9, 0.6) if p.draw >= 1.0 else Color(1, 1, 1, 0.6), 2)
		_compass(w, p)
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
		var y := 105.0
		for i in h.h.contracts.size():
			var c: Dictionary = h.h.contracts[i]
			_text(Vector2(w - 430, y), "%d  " % (i + 1) + c.text + ("  %d/%d" % [c.n, c.need] if c.has("need") else ""), 13, Color(0.85, 0.82, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, 400)
			y += 18
		if G.field.runner.line != "" and h.h.contracts.size() < 4:
			_text(Vector2(w - 430, y), G.field.runner.line, 13, Color(0.68, 0.72, 0.62), HORIZONTAL_ALIGNMENT_RIGHT, 400)
			y += 18
		if not G.field.live and G.field.dungeon == null: _destinies(w, y + 8)
		if G.field.live: _battle(w)
		if p.orders_t > 0.0:
			var line := ""
			for i in Player.ORDERS.size(): line += "[%d] %s    " % [i + 1, Player.ORDERS[i][1]]
			_text(Vector2(0, hgt * 0.7), line + ("[Tab] Call a hope" if G.field.live and G.field.live.staged() and G.field.live.my_side >= 0 else ""), 18, Color.WHEAT, HORIZONTAL_ALIGNMENT_CENTER, w)
		if not h.open_perks().is_empty() or h.h.attr_points > 0: _text(Vector2(28, hgt - 126), "[C] Points or perks to spend", 15, Color.GOLD)
		G.field.prowl.draw(self)
		if not _spot.is_empty() and not ui.lockpick.visible: _text(Vector2(0, hgt * 0.64), "[E]  " + _spot.label, 20, Color(1, 0.95, 0.75), HORIZONTAL_ALIGNMENT_CENTER, w)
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
	for i in range(toasts.size() - 1, -1, -1):
		var t: Array = toasts[i]
		var f := get_theme_default_font()
		var tall := f.get_multiline_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, 560, 15).y # as many lines as it really takes
		ty -= maxf(tall, 20.0) if i < toasts.size() - 1 else maxf(tall, 20.0) - f.get_descent(15)
		var a := minf(t[2], 1.0)
		draw_multiline_string_outline(f, Vector2(28, ty), t[0], HORIZONTAL_ALIGNMENT_LEFT, 560, 15, -1, 5, Color(0, 0, 0, 0.8 * a))
		draw_multiline_string(f, Vector2(28, ty), t[0], HORIZONTAL_ALIGNMENT_LEFT, 560, 15, -1, Color(t[1], a))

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
	for i in 26: draw_rect(Rect2(c + Vector2(-260 + i * 20, -14), Vector2(20, 28)), Color(0.05, 0.04, 0.03, 0.55 * minf((13.0 - absf(i - 12.5)) / 5.0, 1.0)))
	for s in [-14, 13]: draw_line(c + Vector2(-215, s), c + Vector2(215, s), Color(Ornament.GOLD, 0.55), 1.0)
	for i in 24:
		var d := wrapf(p.yaw + i * TAU / 24.0, -PI, PI)
		if absf(d) < 1.1: draw_line(c + Vector2(d / 1.2 * 250, -13), c + Vector2(d / 1.2 * 250, -8 if i % 6 else -5), Color(1, 1, 1, 0.45), 1.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -18), c + Vector2(5, -18), c + Vector2(0, -10)]), Ornament.GOLD)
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
			draw_colored_polygon([tip, tip + Vector2(-5, 7), tip + Vector2(5, 7)], Color.GOLD)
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
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, 0), tip + Vector2(0, -4.5), tip + Vector2(7, 0), tip + Vector2(0, 4.5)]), Color.THISTLE if absf(d) < 1.15 else Color(Color.THISTLE, 0.5))
		draw_circle(tip, 1.8, Color(0.16, 0.08, 0.18))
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
