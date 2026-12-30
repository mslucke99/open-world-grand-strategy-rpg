class_name Outside extends Node3D
## Draws the Skirts of one town: a dozen houses, an inn and a tannery on the roads at its gates, or what is left of them. See src/sim/skirts.gd.
const S := RegionalArt.Surface
var town: Town
var lots: Array = []      # like the plots of a plan, and q: at which gate
var _shown := ""
var _clock := 0.0
var _mi: MeshInstance3D
var _job := {}
var _smokes: Array = []
var _boards: Array = []
func own() -> int: return -5000000 - town.t.id

func _init(t: Town) -> void:
	town = t
	var land: Land = t.f.land
	var r := RandomNumberGenerator.new()
	r.seed = hash([t.f.world.s.seed, t.t.id, "skirts"])
	var rad: float = t.plan.rad
	var big: bool = t.plan.size == 2
	for g in 4:
		var d: Vector2 = t.plan.axis(g)
		for side in [-1.0, 1.0]:
			var along := rad + 15.0 + r.randf() * 3.0
			for k in (3 if big else 2):
				var use: String = "hovel" if r.randf() < 0.55 else "house"
				var first: bool = k == 0 and side > 0.0 and g % 2 == 0
				if first: use = "workshop" if g == 2 else "house"
				var w := r.randf_range(7.6, 8.6) if first else r.randf_range(4.6, 6.2)
				var deep := r.randf_range(6.4, 7.4) if first else r.randf_range(4.8, 6.0)
				along += w * 0.5
				var out: Vector2 = d.orthogonal() * side
				var c: Vector2 = d * along + out * (8.6 + r.randf_range(0.0, 1.8) + deep * 0.5)
				var p := {"pos": c, "w": w, "d": deep, "floors": 2 if first and g == 0 else 1, "rot": atan2(-out.x, -out.y) + r.randf_range(-0.09, 0.09), "use": use, "ward": -1,
					"side": 1.0 if r.randf() < 0.5 else -1.0, "gap": 1.6, "back": 0.5, "q": g, "inn": first and g == 0}
				along += w * 0.5 + r.randf_range(1.4, 3.4)
				if _fits(land, p): lots.append(p)
	show_()

func _fits(land: Land, p: Dictionary) -> bool:
	var most := -INF
	var least := INF
	for i in 9:
		var q: Vector2 = town.t.pos + p.pos + (Vector2.ZERO if i == 0 else Vector2.from_angle(i * TAU / 8.0 + p.rot) * maxf(p.w, p.d) * 0.62)
		var h := land.ground(q.x, q.y)
		most = maxf(most, h)
		least = minf(least, h)
		if h < 0.6 or land.has_road(q.x, q.y) or not land.river_at(q, 2.0).is_empty(): return false
	p["y"] = most - town._org.y
	p["deep"] = most - least
	if most - least > 1.5: return false
	return not (town.fields + town.ponds).any(func(x): return Vector2(x.c.x - town._org.x, x.c.z - town._org.z).distance_to(p.pos) < 8.6 + p.w * 0.5)

func _process(dt: float) -> void:
	if not _job.is_empty() and WorkerThreadPool.is_task_completed(_job.id): _take()
	_clock -= dt
	if _clock > 0.0 or town.f.player == null: return
	_clock = 1.0
	if _job.is_empty() and _state() != _shown: show_()
	var me: Vector2 = town.f.flat(town.f.player.position) - town.t.pos
	if lots.any(func(p): return p.pos.distance_to(me) < 11.0) and not town.f.talk.on() and town.t.battle < 0:
		var said := Skirts.says(town.f.world, town.t, Siege.facing(town.t, me))
		if said != "": town.f.talk.aside(said)
func _state() -> String:
	var out := "%s%s" % [Skirts.held(town.t), Skirts.others(town.t)]
	for q in 4: out += str(Skirts.look(town.f.world, town.t, q))
	return out

func show_() -> void: # as it is today
	_shown = _state()
	var f := town.f
	f.clear_obstacles(own())
	for s in _smokes: if is_instance_valid(s): s.queue_free()
	_smokes.clear()
	var how: Array = range(4).map(func(q): return Skirts.look(f.world, town.t, q))
	var held := Skirts.held(town.t)
	for p in lots:
		if how[p.q] in [Skirts.STANDS, Skirts.AGAIN]:
			f.add_obstacle([town._org.x + p.pos.x, town._org.z + p.pos.y, p.w * 0.5 - 0.1, p.d * 0.5 - 0.1, cos(-p.rot), sin(-p.rot), town.paint.height(p) + 1.0, own()])
			if (hash(p.pos) % 3 == 0 or p.inn) and not (town.t.has("siege") and not held and not Skirts.others(town.t)): _smokes.append(f.ambience.smoke(self, town.paint.mouth(p) + Vector3.UP * (0.3 + p.y)))
	var out := []
	var paint := town.paint
	var name_: String = town.t.get("skirts", {}).get("name", "")
	_job = {"out": out, "id": WorkerThreadPool.add_task(func() -> void: out.append(_draw_(paint, how, held, name_)))}
func _take() -> void:
	WorkerThreadPool.wait_for_task_completion(_job.id)
	if _mi: _mi.queue_free()
	_mi = MeshInstance3D.new()
	_mi.mesh = _job.out[0]
	_mi.visibility_range_end = 620.0
	add_child(_mi)
	for l in _boards: l.queue_free()
	_boards.clear()
	var name_: String = town.t.get("skirts", {}).get("name", "")
	for g in 4: if name_ != "" and Skirts.look(town.f.world, town.t, g) == Skirts.AGAIN: for s in [-1, 1]:
		var d: Vector2 = town.plan.axis(g)
		var c: Vector2 = d * (town.plan.rad + 14.0 + s * 0.05) + d.orthogonal() * 6.4
		var l := Label3D.new()
		l.text = name_
		l.font_size = 64
		l.pixel_size = 0.0036
		l.outline_size = 0
		l.modulate = Color("#2e241a")
		l.position = Vector3(c.x, _y(d * (town.plan.rad + 14.0) + d.orthogonal() * 6.4) + 1.6, c.y)
		l.rotation.y = atan2(d.x * s, d.y * s)
		l.visibility_range_end = 40.0
		add_child(l)
		_boards.append(l)
	_job = {}
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _job.is_empty(): WorkerThreadPool.wait_for_task_completion(_job.id)

func _draw_(paint: TownHouses, how: Array, held: bool, name_: String) -> Mesh:
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	for i in lots.size():
		var p: Dictionary = lots[i]
		r.seed = hash([p.pos, "skirts"])
		var since := b.mark()
		match how[p.q]:
			Skirts.WRECK: _wreck(b, p, r)
			Skirts.FRAME: _frame(b, p, r)
			_:
				paint.one(b, p, r)
				_yard(b, p, r, how[p.q] == Skirts.AGAIN)
				if p.inn: Town.Building.lantern(b, _at(p, p.w * 0.36, p.d * 0.5 + 0.5, 2.5), p.rot)
		b.lift(since, p.y)
		if p.deep > 0.05 and how[p.q] != Skirts.WRECK: b.box(Vector3(p.pos.x, p.y - p.deep * 0.5 - 0.2, p.pos.y), Vector3(p.w + 0.1, p.deep + 0.5, p.d + 0.1), Color("#8f8874"), Vector3(0, p.rot, 0))
	for g in 4:
		var mine := lots.filter(func(p): return p.q == g)
		if mine.is_empty(): continue
		var d: Vector2 = town.plan.axis(g)
		var x := d.orthogonal()
		var dirt := b.surface(RegionalArt.material(S.DIRT), 2.6)
		var tone := Color("#99805f")
		for i in 24: # what feet and wheels have made of it
			var ends := []
			for k in [i, i + 1]:
				var half := 3.3 + 0.7 * sin(k * 1.7 + g) - 2.6 * smoothstep(18.0, 24.0, k)
				for e in 5: ends.append(d * (town.plan.rad + 1.5 + k * 1.7) + x * (half * (e / 2.0 - 1.0) + 0.5 * sin(k * 0.6 + g * 2.0)))
			var flat := func(q: Vector2) -> Vector3: return Vector3(q.x, _y(q) + 0.05, q.y)
			for e in 4:
				var under: Vector3 = flat.call(ends[e]) + Vector3.DOWN * 9.0
				dirt.tri(flat.call(ends[e]), flat.call(ends[e + 1]), flat.call(ends[e + 5]), under, tone.darkened(0.05 * (i % 3)))
				dirt.tri(flat.call(ends[e + 1]), flat.call(ends[e + 6]), flat.call(ends[e + 5]), under, tone.darkened(0.05 * (i % 3)))
		var c := d * (town.plan.rad + 14.0) + d.orthogonal() * 6.4
		var y := _y(c)
		if how[g] == Skirts.AGAIN and name_ != "": # they have named it, and carved the name
			for s in [-1, 1]: b.cyl(Vector3(c.x, y, c.y) + Vector3(d.orthogonal().x, 0, d.orthogonal().y) * s * 0.8, 0.06, 0.05, 1.9, Dressing.WOOD, 6)
			b.box(Vector3(c.x, y + 1.6, c.y), Vector3(1.9, 0.42, 0.08), Dressing.WOOD.lightened(0.2), Vector3(0, atan2(d.x, d.y), 0))
		if held and how[g] == Skirts.STANDS: # a barrel, a cart, a door, and an address
			for k in 5:
				var q := d * (town.plan.rad + 33.0) + d.orthogonal() * ((k - 2) * 1.5 + 6.0)
				b.cyl(Vector3(q.x, _y(q), q.y), 0.42, 0.42, 1.0, Dressing.WOOD.darkened(0.05 * (k % 2)), 9)
				b.cyl(Vector3(q.x, _y(q) + 0.3, q.y), 0.45, 0.45, 0.09, Color("#3f3d3a"), 9)
	return b.mesh()
func _y(q: Vector2) -> float: return town.f.land.ground(town.t.pos.x + q.x, town.t.pos.y + q.y) - town._org.y
func _at(p: Dictionary, x: float, z: float, y: float) -> Vector3: return Vector3(p.pos.x, y, p.pos.y) + Basis(Vector3.UP, p.rot) * Vector3(x, 0, z)

func _yard(b: MB, p: Dictionary, r: RandomNumberGenerator, again: bool) -> void: # leeks, washing, hides on a rack
	if p.use == "workshop":
		for i in 3: # it was put outside the wall because of the smell
			var c := _at(p, (i - 1) * 2.4, -p.d * 0.5 - 2.2, 0.0)
			for s in [-1, 1]: b.cyl(c + Basis(Vector3.UP, p.rot) * Vector3(s * 0.8, 0, 0), 0.05, 0.05, 1.9, Dressing.WOOD, 5)
			b.box(c + Vector3.UP * 1.1, Vector3(1.4, 1.3, 0.05), Color("#a0754c").darkened(r.randf() * 0.3), Vector3(0.08, p.rot, 0))
	elif r.randf() < 0.6: Dressing.garden(b, _at(p, 0, -p.d * 0.5 - 2.4, 0.02), p.rot, p.w * 0.9, 3.0, r)
	else: Dressing.washing(b, _at(p, -p.w * 0.5, -p.d * 0.5 - 1.6, 0.0), _at(p, p.w * 0.5, -p.d * 0.5 - 1.9, 0.0), r)
	if again: for s in [-1, 1]: b.surface(RegionalArt.material(S.STONE), 2.0).box(_at(p, s * (p.w * 0.5 + 0.9), 0.6, 0.35), Vector3(0.34, 0.75, p.d + 1.6), Color("#a49c87").darkened(r.randf() * 0.1), Vector3(0, p.rot, 0)) # a wall round it, up to your belt

func _wreck(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void: # the chimney is always left
	var black := Color("#2b2622")
	var bs := Basis(Vector3.UP, p.rot)
	var o := Vector3(p.pos.x, 0, p.pos.y)
	b.cyl(o + Vector3.UP * 0.01, p.w * 0.62, p.w * 0.5, 0.05, Color("#3b342d"), 14)
	b.surface(RegionalArt.material(S.STONE), 2.0).box(o + bs * Vector3(p.side * p.w * 0.27, 1.9, -p.d * 0.18), Vector3(0.8, 4.0 + r.randf(), 0.8), Color("#7d7365"), Vector3(0, p.rot, 0))
	for sx in [-1, 1]: for sz in [-1, 1]:
		var h := r.randf_range(0.4, 2.3)
		b.box(o + bs * Vector3(sx * p.w * 0.47, h * 0.5, sz * p.d * 0.47), Vector3(0.2, h, 0.2), black, Vector3(r.randf_range(-0.12, 0.12), p.rot, r.randf_range(-0.12, 0.12)))
	for i in 5: b.box(o + bs * Vector3(r.randf_range(-0.4, 0.4) * p.w, 0.16 + 0.1 * i, r.randf_range(-0.4, 0.4) * p.d), Vector3(r.randf_range(1.6, 3.4), 0.16, 0.18), black.lightened(r.randf() * 0.08), Vector3(r.randf_range(-0.2, 0.2), r.randf() * TAU, r.randf_range(-0.16, 0.16)))
	for s in [-1, 1]: b.surface(RegionalArt.material(S.STONE), 2.0).box(o + bs * Vector3(s * p.w * 0.47, 0.22, 0), Vector3(0.3, 0.5, p.d * 0.9), Color("#6f675a"), Vector3(0, p.rot, 0))

func _frame(b: MB, p: Dictionary, r: RandomNumberGenerator) -> void: # new timber, no walls, and somebody's hat on a post
	var new := Color("#c79a62")
	var bs := Basis(Vector3.UP, p.rot)
	var o := Vector3(p.pos.x, 0, p.pos.y)
	var turn := Vector3(0, p.rot, 0)
	b.surface(RegionalArt.material(S.STONE), 2.0).box(o + bs * Vector3(p.side * p.w * 0.27, 1.9, -p.d * 0.18), Vector3(0.8, 4.2, 0.8), Color("#7d7365"), turn)
	for sx in [-1, 0, 1]: for sz in [-1, 1]: b.box(o + bs * Vector3(sx * p.w * 0.47, 1.35, sz * p.d * 0.47), Vector3(0.18, 2.7, 0.18), new.darkened(r.randf() * 0.1), turn)
	for sz in [-1, 1]: b.box(o + bs * Vector3(0, 2.7, sz * p.d * 0.47), Vector3(p.w, 0.18, 0.18), new, turn)
	for k in 4: for s in [-1, 1]:
		if k == 3 and s == 1: continue # not finished
		b.box(o + bs * Vector3((k / 3.0 - 0.5) * p.w * 0.94, 3.55, s * p.d * 0.25), Vector3(0.12, 0.14, p.d * 0.62), new.darkened(0.06), Vector3(s * 0.7, p.rot, 0))
	b.box(o + bs * Vector3(0, 4.4, 0), Vector3(p.w, 0.14, 0.14), new, turn)
	Dressing.woodpile(b, _at(p, -p.side * (p.w * 0.5 + 1.0), 0.0, 0.0), p.rot + PI / 2, 2.2)
