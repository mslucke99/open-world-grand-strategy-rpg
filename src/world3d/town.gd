class_name Town extends Node3D
const Building := preload("res://src/gfx/regional_building.gd")
var f: Node3D
var t: Dictionary
var gates: Array[Vector3] = []
var wall_r := 0.0
var services: Array = []   # {pos, label, do, room (id, if indoors), stand (the keeper), out (before the door)}
var rooms: Array = []      # {id, c, hx, hz, cos, sin, din, dout, roof}
var owner_shown := -1
var people := false
var homes: Array = []      # doorsteps
var houses: Array = []     # [foot, size, yaw] of each, in the town's own space
var held: Array = []       # where the works of defence stand
var wall_n := 1
var sails: Node3D          # the mill's, if there is one
var fields: Array = []     # {c, dir, spots}
var ponds: Array = []
var plan: TownPlan
var paint: TownHouses
var _square_lamps: Array = []
var _folk: Array = []      # {role, home, work, eve, from, to, off, actor, late, tool, face}
var _guards: Array = []
var _b: MB
var _org: Vector3
var style: RegionalArt.Style
var _street_lights: Array[OmniLight3D] = []
var ramparts: Ramparts        # gates that shut, walls that fall, ward-lanterns. Null in villages

func build(field: Node3D, sett: Dictionary) -> void:
	f = field
	t = sett
	owner_shown = t.owner
	style = RegionalArt.style_at(f.land, t.pos)
	position = f.at(t.pos)
	_org = position
	_b = MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash([G.world.s.seed, t.id, "town"])
	var size: int = t.type
	var rad := World.radius(t)
	var col: Color = G.world.nation(t.owner).color
	var th: Color = DB.COLORS[t.theme]
	var wallc: Color = RegionalArt.WALLS[style]
	var roofc: Color = RegionalArt.ROOFS[style]
	TownHouses.warm_up()
	plan = f.town_plan(t)
	plan.renew()
	plan.level(f.land, t.pos)
	paint = TownHouses.new(plan, style, hash([G.world.s.seed, t.id]), col, th, Manner.of(G.world, t))
	if size > 0 or not paint.way.is_empty():
		wallc = paint.walls[0]
		roofc = paint.roofs[0]
	# The square, with the banner of whoever holds the place.
	_b.cyl(Vector3.ZERO, 0.12, 0.1, 9.0, Models.WOOD, 6)
	Dressing.flag(_b, Vector3(0.1, 8.85, 0), Vector3(0.94, 0, 0.34), 3.4, 2.3, col, th)
	var step := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 2.0)
	step.cyl(Vector3.ZERO, 1.15, 1.10, 0.24, Color("#a49c87"), 8).cyl(Vector3.UP * 0.24, 0.75, 0.70, 0.24, Color("#b0a38d"), 8).cyl(Vector3.UP * 0.48, 0.34, 0.28, 0.5, Color("#a49c87"), 8)
	f.add_obstacle([_org.x, _org.z, 1.05, t.id])
	# Whoever serves the traveller has a building with a name on it.
	var kinds := [["site", ""], ["merchant", "%s, merchant" % t.merchant], ["tavern", "%s, tavern keeper" % t.keeper], ["trainer", "%s, master of %s" % [t.trainer.name, DB.SKILL_NAMES[t.trainer.skill]]], ["hall", "%s, %s" % [t.reeve, ["reeve", "castellan", "war council"][size]]]]
	kinds[0][1] = "%s (%s of %s)" % [DB.SITES[t.theme][t.site][0], DB.SITE_KIND[t.site], DB.SKILL_NAMES[t.theme]]
	var nr := RandomNumberGenerator.new()
	nr.seed = hash([G.world.s.seed, t.id, "signs"])
	var inn := "The %s %s" % [["Gilded", "Drunken", "Laughing", "Black", "Broken", "Weary", "Red", "Honest"][nr.randi() % 8], ["Boar", "Lantern", "Griffin", "Barrel", "Crown", "Pilgrim", "Goose", "Anvil"][nr.randi() % 8]]
	var store: String = "%s's %s" % [t.merchant.split(" ")[0], ["Goods", "Arms & Wares", "Emporium"][size]]
	kinds[2][1] = "%s, keeper of %s" % [t.keeper, inn]
	for i in kinds.size():
		var seat: Dictionary = plan.seats[kinds[i][0]]
		var p := Vector3(seat.pos.x, 0, seat.pos.y)
		var rot: float = seat.rot
		var face := Vector3(sin(rot), 0, cos(rot))
		var dir := -face
		var srv := {"pos": _org + p + face * [5.6, 6.0, 6.2][size], "face": dir, "label": kinds[i][1], "kind": kinds[i][0], "do": G.ui.open_town.bind(t.id, kinds[i][0])}
		match kinds[i][0]:
			"site":
				_site(p, rot, th, size)
				_sign(p, rot, [3.5, 3.0, 3.0][t.site], ["sanctum", "workshop", "barracks"][t.site], DB.SITES[t.theme][t.site][0], th)
			"hall":
				_sign(p, rot, 3.5, "hall", ["Reeve's House", "Town Hall", "War Council"][size], col, 1.16)
				_house(p, Vector3(8 + size * 2, 5 + size * 2, 7), rot, wallc, roofc.darkened(0.16))
				_hall(p, Vector3(8 + size * 2, 5 + size * 2, 7), rot, wallc)
				var out: float = [2.35, 4.15, 4.9][size] # the cloths hang clear of the windows
				for sx in [-1, 1]: Dressing.hanging(_b, p + Basis(Vector3.UP, rot) * Vector3(sx * out - 0.45, [4.3, 5.3, 6.6][size], 3.72), p + Basis(Vector3.UP, rot) * Vector3(sx * out + 0.45, [4.3, 5.3, 6.6][size], 3.72), 2.8 + size * 0.4, col, th)
			"tavern":
				_room(srv, p, Vector3(10.4, 3.5, 8.6), rot, wallc.darkened(0.08), roofc.darkened(0.08))
				_sign(p, rot, 4.62, "tavern", inn, Color(0.95, 0.75, 0.3))
			"merchant" when size > 0:
				_room(srv, p, Vector3(8.8, 3.5, 7.6), rot, wallc, roofc)
				_sign(p, rot, 4.12, "merchant", store, Color(0.95, 0.8, 0.35))
			"merchant":
				_sign(p, rot, 2.5, "merchant", store, Color(0.95, 0.8, 0.35))
				_house(p, Vector3(6, 3.6, 5), rot, wallc, roofc)
				if style == RegionalArt.Style.HIGHLAND:
					_roof(_b, p - dir * 2.9 + Vector3.UP * 2.48, Vector3(2.05, 0, 1.42), rot, roofc)
				else:
					_b.box(p - dir * 3.1 + Vector3.UP * 2.45, Vector3(3.8, 0.10, 1.65), Color("#a95a45"), Vector3(0.14, rot, 0))
			"trainer":
				_house(p, Vector3(6, 4, 5.5), rot, wallc.darkened(0.1), roofc.lerp(DB.COLORS[t.trainer.skill], 0.14))
				_sign(p, rot, 2.75, "trainer", "School of %s" % DB.SKILL_NAMES[t.trainer.skill], DB.COLORS[t.trainer.skill])
		services.append(srv)
	_square_details(size)
	held = _works(size, rad, col)
	if plan.keep != Vector2.INF:
		var kp := Vector3(plan.keep.x, plan.rise(plan.keep), plan.keep.y)
		var kr := atan2(-plan.keep.x, -plan.keep.y)
		var kc: Color = Color("#bdb29a") if style != RegionalArt.Style.HIGHLAND else Color("#8e8f86")
		if plan.crown != "": # a capital has something of its own there
			var kb := Basis(Vector3.UP, kr)
			for q in Crowning.solid(plan.crown):
				var at_: Vector3 = kp + kb * Vector3(q[0], 0, q[1])
				if q.size() == 4: f.add_obstacle([_org.x + at_.x, _org.z + at_.z, q[2], t.id])
				else: _obs(at_, q[2], q[3], kr + q[5], q[4])
			alive = Crowning.enliven(self, plan.crown, kp, kr)
		else:
			_obs(kp, 7.6, 7.6, kr, 15.0)
			for sx in [-1, 1]: for sz in [-1, 1]: _obs(kp + Basis(Vector3.UP, kr) * Vector3(sx * 7.6, 0, sz * 7.6), 2.2, 2.2, kr, 19.0)
		_send(func() -> Mesh:
			var b := MB.new()
			if plan.crown != "": Crowning.new().draw(plan.crown, b, kp, kr, col, Color(0.92, 0.86, 0.68), hash([G.world.s.seed, t.id, "crown"]))
			else: _keep(b, kp, kr, kc, col)
			return b.mesh())
	_first_wall()
	if size > 0: _walls(size, rad, col)
	_outskirts(size, rad, r)
	for i in 1 + size:
		var q := Vector2.from_angle(plan.turn + 0.5 + i * TAU / (1 + size)) * plan.sq * 0.74
		_square_lamps.append(Vector3(q.x, 0, q.y))
		_b.cyl(_square_lamps[i], 0.072, 0.065, 2.8, Models.WOOD, 6)
		Building.lantern(_b, _square_lamps[i] + Vector3.UP * 2.7, 0.0)
		Dressing.shine(_b, _square_lamps[i] + Vector3.UP * 0.115, 5.5)
		f.add_obstacle([_org.x + q.x, _org.z + q.y, 0.14, t.id])
	if t.seat and size > 0: plan.set_aside(Warden.is_capital(f.world, t))
	Yards.town(self, size, rad, col, th)
	_houses()
	if size > 0:
		outside = Outside.new(self)
		add_child(outside)
	var mi := _b.node()
	add_child(mi)
	for i in 1 + size:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.75, 0.45)
		l.omni_range = 15
		l.light_energy = 0.0
		l.position = _square_lamps[i] + Vector3.UP * 2.62
		l.distance_fade_enabled = true
		l.distance_fade_begin = 120
		add_child(l)
		_street_lights.append(l)
	var name_l := Label3D.new()
	name_l.text = t.name
	name_l.font_size = 96
	name_l.pixel_size = 0.03
	name_l.position.y = 21 if size == 2 else 14
	name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_l.modulate = col.lightened(0.5)
	name_l.outline_size = 20
	name_l.visibility_range_begin = 90
	name_l.visibility_range_end = 700
	add_child(name_l)
	_b = null

var outside: Outside          # the houses on the wrong side of the wall
var alive := {}               # what moves about a landmark
var _foot := 3.0
func _process(dt: float) -> void: # the mill goes round with the wind
	if not _jobs.is_empty(): _collect()
	if plan and plan.crown != "" and not t.has("stood"): # at the foot of it, once
		_foot -= dt
		if _foot <= 0.0:
			_foot = 0.7
			if f.live == null and f.player.position.distance_to(_org + Vector3(plan.keep.x, 0, plan.keep.y)) < 24.0 and not f.talk.on():
				t["stood"] = true
				f.talk.aside(Crowning.words(plan.crown, "near"))
	if alive.has("arm"): # a child at a window, who waves when somebody comes
		var near: bool = f.player.position.distance_to(alive.arm.global_position) < 46.0
		alive["t"] = alive.get("t", 0.0) + dt
		alive.arm.rotation.z = lerpf(alive.arm.rotation.z, (-0.35 + 0.55 * sin(alive.t * 7.0)) if near else -2.7, minf(dt * 8.0, 1.0))
	if sails: sails.rotate_object_local(Vector3.BACK, dt * [0.55, 0.8, 0.22, 1.5][G.world.logistics.weather()])

func set_lantern_light(strength: float) -> void:
	for light in _street_lights:
		light.light_energy = strength

var stalls := []      # [where the trader stands, which way they face], from the middle of town
var _children := false
func _square_details(size: int) -> void:
	var stone := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.6)
	var well := Vector3(plan.well.x, 0, plan.well.y)
	var vector := well.normalized()
	var across := vector.cross(Vector3.UP)
	var yaw := atan2(vector.x, vector.z)
	stone.cyl(well, 1.75, 1.7, 0.14, Color("#a49c87"), 12).cyl(well, 1.3, 1.25, 0.80, Color("#a49c87"), 12).cyl(well + Vector3.UP * 0.80, 1.36, 1.34, 0.13, Color("#b8ab94"), 12)
	_b.cyl(well + Vector3.UP * 0.925, 1.08, 1.08, 0.02, Color(0.10, 0.19, 0.24), 12)
	if size == 2: # a city can afford a fountain
		stone.cyl(well, 0.34, 0.22, 1.9, Color("#b8ab94"), 9).cyl(well + Vector3.UP * 1.8, 0.35, 0.82, 0.22, Color("#b8ab94"), 12).cyl(well + Vector3.UP * 1.95, 0.16, 0.12, 0.7, Color("#a49c87"), 8)
		_b.cyl(well + Vector3.UP * 2.03, 0.74, 0.74, 0.02, Color(0.24, 0.42, 0.50), 12)
		for i in 4: _b.cyl(well + Vector3(cos(i * PI / 2), 0, sin(i * PI / 2)) * 0.80 + Vector3.UP * 0.92, 0.03, 0.02, 1.08, Color(0.72, 0.84, 0.90), 4)
	else:
		_b.cyl(well + Vector3.UP * 1.95 - across * 1.05, 0.09, 0.09, 2.1, Models.WOOD.lightened(0.1), 8, Vector3(0, yaw, -PI / 2))
		_b.cyl(well + Vector3.UP * 1.18, 0.016, 0.016, 0.8, Color(0.72, 0.62, 0.42), 4)
		_b.cyl(well + Vector3.UP * 0.96, 0.13, 0.16, 0.26, Models.WOOD.lightened(0.15), 8)
		for side in [-1, 1]: _b.box(well + across * 0.98 * side + Vector3.UP * 1.35, Vector3(0.15, 2.7, 0.15), Models.WOOD, Vector3(0, yaw, 0))
		_roof(_b, well + Vector3.UP * 2.36, Vector3(2.9, 0, 2.25), yaw, RegionalArt.ROOFS[style])
	_obs(well, 1.12, 1.12, yaw, 3.2)
	for side in [-1, 1]: _b.box(well + across * 3.0 * side + Vector3.UP * 0.42, Vector3(1.8, 0.16, 0.49), Models.WOOD, Vector3(0, yaw, 0)).box(well + across * 3.0 * side + Vector3.UP * 0.2, Vector3(1.4, 0.4, 0.12), Models.WOOD, Vector3(0, yaw, 0))
	var rr := RandomNumberGenerator.new()
	rr.seed = hash([G.world.s.seed, t.id, "square"])
	var goods := ["food", "pots", "weaver"]
	for i in plan.stalls.size():
		var p := Vector3(plan.stalls[i].pos.x, 0, plan.stalls[i].pos.y)
		var turn: float = plan.stalls[i].rot
		var to := Vector3(sin(turn), 0, cos(turn))
		Sites.stall(_b, p, turn, [Color(0.62, 0.22, 0.18), Color(0.25, 0.40, 0.52), Color(0.55, 0.46, 0.20), Color(0.34, 0.45, 0.26)][(i + t.id) % 4], goods[(i + t.id) % 3], rr)
		_obs(p, 1.95, 1.05, turn, 1.1)
		stalls.append([p - to * 0.75, to])
	if size < 2: _seat_tree(Vector3(plan.well.x, 0, plan.well.y).rotated(Vector3.UP, 1.9) * 1.25, rr)

## The first wall, from when the city was smaller, and the old gates over the streets, which somebody lives in.
func _first_wall() -> void:
	if plan.old_wall.is_empty() and plan.arches.is_empty(): return
	var c := Color("#8d8674")
	for q in plan.old_wall: _obs(Vector3(q.pos.x, 0, q.pos.y), q.w * 0.5, 0.65, q.rot, q.high)
	for q in plan.arches:
		var d := Vector2(sin(q.rot), cos(q.rot)).orthogonal()
		for s in [-1, 1]: _obs(Vector3(q.pos.x, 0, q.pos.y) + Vector3(d.x, 0, d.y) * s * (q.half + 1.2), 1.35, 1.35, q.rot, 7.0)
	_send(func() -> Mesh:
		var b := MB.new()
		var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 2.3)
		var r := RandomNumberGenerator.new()
		r.seed = hash([G.world.s.seed, t.id, "first wall"])
		for q in plan.old_wall:
			var p := Vector3(q.pos.x, plan.rise(q.pos), q.pos.y)
			var bs := Basis(Vector3.UP, q.rot)
			var turn := Vector3(0, q.rot, 0)
			stone.box(p + Vector3.UP * (q.high * 0.5 - 0.7), Vector3(q.w + 0.1, q.high + 1.4, 1.2), c.darkened(r.randf() * 0.08), turn)
			for k in 3: # the top has been coming down for years
				var h := r.randf_range(0.2, 0.9)
				stone.box(p + bs * Vector3((k - 1) * q.w * 0.33, q.high + h * 0.5 - 0.1, 0), Vector3(q.w * 0.31, h, 1.1), c.lightened(r.randf() * 0.10), turn)
			if r.randf() < 0.34: Dressing.ivy(b, p + bs * Vector3(0, 0, 0.62), q.rot, q.w * 0.8, q.high * 0.9, r)
			elif r.randf() < 0.16: stone.box(p + bs * Vector3(r.randf_range(-1, 1), 0.25, 1.1), Vector3(0.9, 0.5, 0.7), c, Vector3(0, r.randf() * 3.0, 0))
		var i := 0
		for q in plan.arches:
			var p := Vector3(q.pos.x, plan.rise(q.pos), q.pos.y)
			var bs := Basis(Vector3.UP, q.rot)
			var turn := Vector3(0, q.rot, 0)
			for s in [-1, 1]:
				stone.box(p + bs * Vector3(s * (q.half + 1.2), 2.6, 0), Vector3(2.7, 8.6, 2.7), c, turn).box(p + bs * Vector3(s * (q.half + 1.2), 0.4, 0), Vector3(3.1, 1.4, 3.1), c.darkened(0.14), turn)
				Building.lantern(b, p + bs * Vector3(s * (q.half - 0.15), 3.4, 1.5), q.rot)
				if q.open:
					for k in 3: stone.box(p + bs * Vector3(s * (q.half + 0.5 + k * 0.8), 7.1 + 0.5 * k, 0.2 * (k - 1)), Vector3(0.9, 0.7 + k, 2.2), c.lightened(0.05 * k), turn)
					continue
				for k in 4: # the arch, stone by stone
					var w: float = q.half * [0.34, 0.22, 0.12, 0.05][k]
					stone.box(p + bs * Vector3(s * (q.half - w * 0.5), 5.0 + k * 0.45, 0), Vector3(w + 0.1, 0.47, 2.4), c.lightened(0.06 * (k % 2)), turn)
			if q.open: continue
			stone.box(p + Vector3.UP * 7.1, Vector3(q.half * 2.0 + 5.0, 0.8, 2.7), c.lightened(0.05), turn)
			var home := b.surface(RegionalArt.material(RegionalArt.Surface.PLASTER))
			var tone: Color = paint.walls[i % paint.walls.size()]
			home.box(p + Vector3.UP * 8.9, Vector3(q.half * 1.5 + 1.6, 2.9, 2.9), tone, turn)
			for x in [-1, 0, 1]: for z in [-1, 1]:
				b.box(p + bs * Vector3(x * q.half * 0.55, 9.0, z * 1.47), Vector3(0.85, 1.15, 0.06), Models.WOOD, turn)
				b.surface(Dressing.pane()).box(p + bs * Vector3(x * q.half * 0.55, 9.0, z * 1.50), Vector3(0.62, 0.92, 0.06), Color("#5a5247"), turn)
			_roof(b, p + Vector3.UP * 10.3, Vector3(3.9, 0, q.half * 1.5 + 2.4), q.rot + PI / 2, paint.roofs[i % paint.roofs.size()], tone)
			i += 1
		return b.mesh())

## Everything the plan has put along the streets. What is solid is known at once; how it looks is worked out on threads and shown when it is ready.
func _houses() -> void:
	for i in plan.plots.size():
		var p: Dictionary = plan.plots[i]
		var at_ := Vector3(p.pos.x, plan.step(p), p.pos.y)
		var face := Vector3(sin(p.rot), 0, cos(p.rot))
		if p.use == "merchants" or p.use != "poor": _obs(at_, p.w / 2 + 0.12, p.d / 2 + 0.12, p.rot, paint.height(p) + (0.9 if style == RegionalArt.Style.KETHRAN else 1.4))
		else: _obs(at_, p.w / 2 - 0.4, p.d / 2 - 0.4, p.rot, 0.9)
		if p.use in ["house", "shop", "hovel", "workshop"]:
			homes.append(_org + at_ + face * (p.d / 2 + 1.0))
			houses.append([at_, Vector3(p.w, paint.height(p), p.d), p.rot])
	var parts := {}
	for kind in ["plots", "greens", "wards"]:
		var list: Array = plan.get(kind)
		for i in list.size():
			var q: Vector2 = list[i].pos if kind == "plots" else list[i].c
			var k := 0 if plan.size == 0 else 9 if q.length() < plan.rad * 0.36 else int(fposmod(q.angle(), TAU) / (TAU / (6 if plan.size == 2 else 2)))
			parts.get_or_add(k, {"plots": [], "greens": [], "wards": []})[kind].append(i)
	for k in parts:
		var part: Dictionary = parts[k]
		_send(func() -> Mesh: return paint.draw(part.plots, part.greens, part.wards).mesh())
	var streets := Streets.new(plan, style, hash([G.world.s.seed, t.id]))
	var tints := [paint.col, paint.mark]
	_send(func() -> Mesh:
		var b := MB.new()
		streets.draw(b, tints[0], tints[1])
		return b.mesh())
	_orchards()

var _jobs: Array = []        # {id, out: [mesh once it is done]}
func _send(work: Callable) -> void:
	var out := []
	_jobs.append({"out": out, "id": WorkerThreadPool.add_task(func() -> void: out.append(work.call()))})

func _collect(all := false) -> void: # one finished part a frame
	for job in _jobs.duplicate():
		if not all and not WorkerThreadPool.is_task_completed(job.id): continue
		WorkerThreadPool.wait_for_task_completion(job.id)
		_jobs.erase(job)
		if not is_inside_tree() and not is_node_ready() and all: continue
		var mi := MeshInstance3D.new()
		mi.mesh = job.out[0]
		add_child(mi)
		if not all: return

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: for job in _jobs: WorkerThreadPool.wait_for_task_completion(job.id)

func _orchards() -> void: # many trees of a few kinds, drawn together
	var rows := {}
	var i := 0
	for q in paint.trees():
		q[1].y += plan.rise(Vector2(q[1].x, q[1].z))
		rows.get_or_add([q[0], i % 2], []).append(Transform3D(Basis(Vector3.UP, i * 1.9).scaled(Vector3.ONE * q[2]), q[1]))
		f.add_obstacle([_org.x + q[1].x, _org.z + q[1].z, 0.32, t.id])
		i += 1
	for key in rows:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Flora.mesh(key[0], key[1])
		mm.instance_count = rows[key].size()
		for k in rows[key].size(): mm.set_instance_transform(k, rows[key][k])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)

# ---------------------------------------------------------------- finding the way
var _nav: AStarGrid2D
var _paths := {}              # Vector4i(from, to, in cells of three metres) -> the way between them

func _find_ways() -> void:
	_nav = AStarGrid2D.new()
	var n := plan.n
	_nav.region = Rect2i(0, 0, n, n)
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.update()
	for j in n:
		for i in n: if plan.grid[j * n + i] == TownPlan.HOUSE: _nav.set_point_solid(Vector2i(i, j))
	for q in held: _bar(q[0], func(d: Vector2) -> bool: return d.length() < q[1], q[1])
	for o in f.owned(t.id): # and whatever else somebody could walk into, with room for their shoulders
		var c: Vector2 = Vector2(o[0], o[1]) - t.pos
		if c.length() > plan.rad - 2.5: continue # the walls come and go
		if o.size() < 6: _bar(c, func(d: Vector2) -> bool: return d.length() < o[2] + 0.55, o[2] + 0.55)
		else: _bar(c, func(d: Vector2) -> bool: return absf(d.x * o[4] + d.y * o[5]) < o[2] + 0.55 and absf(-d.x * o[5] + d.y * o[4]) < o[3] + 0.55, Vector2(o[2], o[3]).length() + 0.8)

func _bar(c: Vector2, inside: Callable, r: float) -> void:
	for i in range(floori(c.x - r), ceili(c.x + r) + 1): for j in range(floori(c.y - r), ceili(c.y + r) + 1):
		var q := Vector2i(i + plan.n / 2, j + plan.n / 2)
		if _nav.is_in_boundsv(q) and inside.call(Vector2(i + 0.5, j + 0.5) - c): _nav.set_point_solid(q)

func _cell(p: Vector3) -> Vector2i: return Vector2i(clampi(floori(p.x - position.x) + plan.n / 2, 0, plan.n - 1), clampi(floori(p.z - position.z) + plan.n / 2, 0, plan.n - 1))

func _open_cell(c: Vector2i) -> Vector2i: # the nearest place to stand
	if not _nav.is_point_solid(c): return c
	for r in range(1, 9):
		for i in range(-r, r + 1): for j in range(-r, r + 1):
			if maxi(absi(i), absi(j)) != r: continue
			var q := c + Vector2i(i, j)
			if _nav.is_in_boundsv(q) and not _nav.is_point_solid(q): return q
	return c

## The nearest place to stand that the streets lead to, as measured from the middle of the town.
func stand(q: Vector2) -> Vector2:
	if _nav == null: _find_ways()
	var half := plan.n / 2
	var from := _open_cell(Vector2i(floori(plan.well.x) + half, floori(plan.well.y) + half))
	var c := Vector2i(floori(q.x) + half, floori(q.y) + half)
	for r in 18:
		for i in range(-r, r + 1): for j in range(-r, r + 1):
			if maxi(absi(i), absi(j)) != r: continue
			var z := c + Vector2i(i, j)
			if not _nav.is_in_boundsv(z) or _nav.is_point_solid(z) or _nav.get_id_path(from, z).is_empty(): continue
			return q if r == 0 else Vector2(z.x - half + 0.5, z.y - half + 0.5)
	return q

func open_line(a: Vector3, z: Vector3) -> bool: # no house between them
	var far := Vector2(z.x - a.x, z.z - a.z).length()
	var k := int(far / 0.8)
	for i in range(1, k): if _nav.is_point_solid(_cell(a.lerp(z, float(i) / k))): return false
	return true

## The next corner on the way through the streets from one point inside the place to another.
func way(from: Vector3, to: Vector3) -> Vector3:
	if from.distance_squared_to(to) < 9.0: return to
	if _nav == null: _find_ways()
	if open_line(from, to): return to
	var a := _cell(from)
	var z := _cell(to)
	var key := Vector4i(a.x / 3, a.y / 3, z.x / 3, z.y / 3)
	if not _paths.has(key):
		if _paths.size() > 600: _paths.clear()
		_paths[key] = _nav.get_id_path(_open_cell(a), _open_cell(z), true)
	var best := _along(_paths[key], from)
	if best == Vector3.INF: best = _along(_nav.get_id_path(_open_cell(a), _open_cell(z), true), from) # from just here, then
	if best == Vector3.INF: return to
	return best

func _along(path: Array, from: Vector3) -> Vector3: # as far along it as can be seen
	var best := Vector3.INF
	var k := 0
	while k < path.size():
		var q := Vector3(position.x + path[k].x - plan.n / 2 + 0.5, from.y, position.z + path[k].y - plan.n / 2 + 0.5)
		if not open_line(from, q):
			if best != Vector3.INF: break
		elif Vector2(q.x - from.x, q.z - from.z).length() > 0.7: best = q
		elif k > 6: break
		k += 1 if k < 6 else 2 if k < 14 else 5
	return best

func _seat_tree(p: Vector3, r: RandomNumberGenerator) -> void:
	_b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.6).cyl(p, 1.12, 1.06, 0.42, Color("#a49c87"), 10)
	_b.cyl(p + Vector3.UP * 0.42, 0.90, 0.90, 0.03, Color(0.30, 0.23, 0.16), 10)
	for i in 10:
		var a := TAU * (i + 0.5) / 10.0
		_b.box(p + Vector3(cos(a), 0, sin(a)) * 1.08 + Vector3.UP * 0.46, Vector3(0.40, 0.08, 0.70), Models.WOOD.lightened(0.12), Vector3(0, -a, 0))
	Yards.tree(self, p + Vector3.UP * 0.35, "olive" if RegionalArt.abroad else "birch" if style == RegionalArt.Style.HIGHLAND else "oak", r.randi() % 3, 0.62)
	f.add_obstacle([_org.x + p.x, _org.z + p.z, 1.35, t.id])

func _obs(p: Vector3, hx: float, hz: float, rot: float, h: float) -> void:
	f.add_obstacle([_org.x + p.x, _org.z + p.z, hx, hz, cos(-rot), sin(-rot), h, t.id])

func _wall() -> MB:
	return _b.surface(RegionalArt.material(RegionalArt.WALL_SURFACES[style]))

func _roof(builder: MB, p: Vector3, size: Vector3, rot: float, tint: Color, wall := Color.TRANSPARENT) -> void:
	Building.roof(builder, p, size, rot, style, tint, wall)

func _trim(p: Vector3, s: Vector3, rot: float) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var trim: Color = RegionalArt.TRIM[style]
	if style == RegionalArt.Style.LOWLAND:
		var beams := _b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER), 1.9)
		for side in [-1, 1]:
			beams.box(p + bs * Vector3(0, s.y - 0.29, side * s.z * 0.5), Vector3(s.x + 0.10, 0.33, 0.18), trim, turn)
			for x in [-1, 1]:
				beams.box(p + bs * Vector3(x * s.x * 0.37, s.y * 0.52, side * (s.z * 0.5 + 0.02)), Vector3(0.17, s.y * 0.92, 0.16), trim, turn + Vector3(0, 0, side * x * 0.24))
	elif style == RegionalArt.Style.KETHRAN: # lime wash above, a dado of blue or ochre below
		var dado := trim if posmod(int(p.x) + int(p.z), 3) else Color(0.74, 0.50, 0.30)
		_wall().box(p + Vector3.UP * 0.35, Vector3(s.x + 0.07, 1.3, s.z + 0.07), dado, turn)
	else:
		var stone := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		for x in [-1, 1]:
			for z in [-1, 1]:
				stone.box(p + bs * Vector3(x * s.x * 0.48, 0.57, z * s.z * 0.48), Vector3(0.48, 1.2, 0.48), trim, turn)

func _house(p: Vector3, s: Vector3, rot: float, wall: Color, roofc: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	_wall().box(p + Vector3(0, s.y / 2 - 0.4, 0), Vector3(s.x, s.y + 0.8, s.z), wall, turn)
	_roof(_b, p + Vector3.UP * s.y, s, rot, roofc, wall)
	_trim(p, s, rot)
	if style == RegionalArt.Style.HIGHLAND:
		var chimney := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		chimney.box(p + bs * Vector3(s.x * 0.28, s.y + s.x * 0.30, -s.z * 0.26), Vector3(0.68, s.x * 0.31, 0.68), wall.darkened(0.2), turn)
		chimney.box(p + bs * Vector3(s.x * 0.28, s.y + s.x * 0.455, -s.z * 0.26), Vector3(0.87, 0.16, 0.87), wall.darkened(0.29), turn)
	Building.frontage(_b, p, s, rot, style, wall)
	for sx in [-1, 1]:
		var width := 0.43 if style == RegionalArt.Style.HIGHLAND else 0.82
		var window := Vector3(sx * s.x * 0.27, s.y * 0.62, s.z / 2 + 0.04)
		_b.box(p + bs * window, Vector3(width + 0.15, 0.94, 0.12), RegionalArt.TRIM[style], turn)
		var lit := posmod(int(p.x * 7.0 + p.z * 13.0) + sx, 3) != 0 # not everyone is up
		(_b.surface(Dressing.pane()) if lit else _b).box(p + bs * (window + Vector3(0, 0, 0.07)), Vector3(width, 0.76, 0.02), Color("#585044"), turn)
		_b.box(p + bs * (window + Vector3(0, -0.43, 0.05)), Vector3(width + 0.24, 0.09, 0.22), RegionalArt.TRIM[style], turn)
		var shutter := _b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER))
		var shutters := [-1, 1] if style != RegionalArt.Style.HIGHLAND else [sx]
		for side in shutters:
			shutter.box(p + bs * (window + Vector3(side * (width * 0.54 + 0.12), 0, 0.09)),
				Vector3(width * 0.35, 0.83, 0.09), RegionalArt.TRIM[style] if style == RegionalArt.Style.KETHRAN else roofc.lightened(0.20), turn)
	for q in [[0.0, -s.z / 2 - 0.03, PI], [s.x / 2 + 0.03, -s.z * 0.12, PI / 2], [-s.x / 2 - 0.03, s.z * 0.12, -PI / 2]]: _window(p + bs * Vector3(q[0], s.y * 0.62, q[1]), rot + q[2], roofc)
	_obs(p, s.x / 2 + 0.15, s.z / 2 + 0.15, rot, s.y + s.x * 0.3)
	homes.append(_org + p + bs * Vector3(0, 0, s.z / 2 + 1.0))
	houses.append([p, s, rot])

## What sets a hall apart from a house: steps, a porch, tall windows and fires by the door.
func _hall(p: Vector3, s: Vector3, rot: float, wall: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var stone := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 1.8)
	var wood := _b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER), 1.9)
	var trim: Color = RegionalArt.TRIM[style]
	stone.box(p + bs * Vector3(0, 0.16, 0), Vector3(s.x + 0.36, 0.95, s.z + 0.36), Color("#a49c87"), turn)
	for i in 2: stone.box(p + bs * Vector3(0, 0.08, s.z * 0.5 + 0.55 + i * 0.36), Vector3(3.4 + i * 0.5, 0.30 - i * 0.12, 1.1), Color("#b0a38d"), turn)
	for sx in [-1, 1]:
		wood.box(p + bs * Vector3(sx * 1.45, 1.55, s.z * 0.5 + 1.0), Vector3(0.20, 2.9, 0.20), trim, turn)
		Dressing.brazier(_b, p + bs * Vector3(sx * 2.5, 0, s.z * 0.5 + 1.6))
	_roof(_b, p + bs * Vector3(0, 3.0, s.z * 0.5 + 0.62), Vector3(2.7, 0, 0.75), rot, RegionalArt.ROOFS[style], wall)
	if s.y < 6.0: return
	for x in ([-1.7, 0.0, 1.7] if s.y < 8.0 else [-3.0, -1.0, 1.0, 3.0]): # an upper chamber, always lit
		var at := p + bs * Vector3(x, s.y - 1.55, s.z * 0.5 + 0.05)
		stone.box(at, Vector3(1.02, 1.75, 0.16), Color("#b0a38d"), turn)
		_b.surface(Dressing.pane()).box(at + bs * Vector3(0, 0, 0.08), Vector3(0.72, 1.45, 0.04), Color("#585044"), turn)
		_b.box(at + bs * Vector3(0, 0, 0.11), Vector3(0.06, 1.45, 0.04), trim, turn).box(at + bs * Vector3(0, 0.2, 0.11), Vector3(0.72, 0.06, 0.04), trim, turn)

func _window(at: Vector3, yaw: float, roofc: Color) -> void: # a small one, for the sides and the back
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	_b.box(at, Vector3(0.78, 0.84, 0.12), RegionalArt.TRIM[style], turn)
	var lit := posmod(int(at.x * 11.0 + at.z * 5.0), 3) == 0
	(_b.surface(Dressing.pane()) if lit else _b).box(at + bs * Vector3(0, 0, 0.06), Vector3(0.58, 0.64, 0.03), Color("#585044"), turn)
	_b.box(at + bs * Vector3(0, 0, 0.09), Vector3(0.05, 0.64, 0.03), RegionalArt.TRIM[style], turn)
	if style == RegionalArt.Style.LOWLAND:
		for k in [-1, 1]: _b.box(at + bs * Vector3(k * 0.56, 0, 0.05), Vector3(0.28, 0.80, 0.07), roofc.lightened(0.16), turn)

## The citadel: a landmark you can find your way by from anywhere in the city.
func _keep(b: MB, p: Vector3, rot: float, wall: Color, col: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var ashlar := b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 3.0)
	ashlar.box(p + Vector3(0, 7.0, 0), Vector3(15, 15, 15), wall, turn)
	for side in 4: for i in 3: for y in [5.0, 9.6]:
		if side == 0 and y < 9.0 and i == 1: continue
		var face := Basis(Vector3.UP, rot + side * PI / 2)
		var at := p + face * Vector3((i - 1) * 3.7, y, 7.52)
		b.box(at, Vector3(1.05, 2.0, 0.14), wall.darkened(0.25), Vector3(0, rot + side * PI / 2, 0))
		(b.surface(Dressing.pane()) if (i + side + int(y)) % 3 else b).box(at + face * Vector3(0, 0, 0.06), Vector3(0.62, 1.55, 0.08), Color("#585044"), Vector3(0, rot + side * PI / 2, 0))
	for i in 5: ashlar.box(p + bs * Vector3((i - 2) * 3.0, 15.0, 7.2), Vector3(1.5, 1.2, 0.7), wall, turn).box(p + bs * Vector3((i - 2) * 3.0, 15.0, -7.2), Vector3(1.5, 1.2, 0.7), wall, turn)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var q := p + bs * Vector3(sx * 7.6, 0, sz * 7.6)
			ashlar.cyl(q + Vector3(0, -0.5, 0), 2.5, 2.2, 19.5, wall.darkened(0.06), 12).cyl(q + Vector3(0, 18.2, 0), 2.2, 2.7, 0.9, wall, 12)
			b.surface(RegionalArt.material(RegionalArt.Surface.SLATE), 2.4).cyl(q + Vector3(0, 19.0, 0), 3.0, 0.0, 5.2, col.darkened(0.12), 12)
			b.cyl(q + Vector3(0, 23.6, 0), 0.05, 0.04, 2.6, Models.WOOD, 5)
			Dressing.flag(b, q + Vector3(0, 26.0, 0), Vector3(0.94, 0, 0.34), 2.2, 1.0, col, wall, true)
	var pale := Color("#b8ab94")
	for q in [[0.4, 15.7, 2.2], [4.0, 15.25, 0.32], [12.9, 15.5, 0.42]]: ashlar.box(p + Vector3.UP * q[0], Vector3(q[1], q[2], q[1]), pale if q[2] < 1.0 else wall.darkened(0.1), turn) # a splayed foot, and courses round it
	for side in 4: for x in [-3.7, 0.0, 3.7]:
		if side == 0 and x == 0.0: continue
		var fb := Basis(Vector3.UP, rot + side * PI / 2)
		ashlar.box(p + fb * Vector3(x + (1.85 if x <= 0.0 else -1.85), 5.6, 7.75), Vector3(0.75, 12.0, 0.75), wall.darkened(0.04), Vector3(0, rot + side * PI / 2, 0))
	for i in 9: # the arch of the door
		var a := PI * i / 8.0
		ashlar.box(p + bs * Vector3(cos(a) * 2.0, 2.6 + sin(a) * 2.0, 7.95), Vector3(0.62, 0.95, 0.75), pale, turn + Vector3(0, 0, a))
	for sx in [-1, 1]: ashlar.box(p + bs * Vector3(sx * 2.0, 1.2, 7.95), Vector3(0.62, 2.9, 0.75), pale, turn)
	b.box(p + bs * Vector3(0, 1.7, 7.62), Vector3(3.5, 3.9, 0.2), Models.WOOD, turn).cyl(p + bs * Vector3(0, 2.6, 7.52), 1.72, 1.72, 0.2, Models.WOOD, 16, Vector3(PI / 2, rot, 0))
	for y in [0.9, 2.3, 3.5]: b.box(p + bs * Vector3(0, y, 7.74), Vector3(3.3, 0.14, 0.05), Color("#352f2c"), turn)
	b.box(p + bs * Vector3(0, 2.2, 7.74), Vector3(0.07, 4.2, 0.06), Color("#241f1c"), turn)
	for i in 3: ashlar.box(p + bs * Vector3(0, 0.05, 8.3 + i * 0.45), Vector3(5.0 + i * 0.7, 0.5 - i * 0.15, 0.9), pale, turn)
	for sx in [-1, 1]: Dressing.brazier(b, p + bs * Vector3(sx * 3.9, 0, 9.4), 1.3)
	for sx in [-1, 1]: for sz in [-1, 1]: # slits in the towers, one of them lit
		var tq := p + bs * Vector3(sx * 7.6, 0, sz * 7.6)
		for i in 4:
			var ta := rot + atan2(sx, sz) + (i % 2 - 0.5) * 0.9
			var tb := Basis(Vector3.UP, ta)
			(b.surface(Dressing.pane()) if i == 1 else b).box(tq + tb * Vector3(0, 5.5 + i * 3.4, 2.38 - i * 0.03), Vector3(0.24, 1.4, 0.16), Color("#3c362f"), Vector3(0, ta, 0))
		ashlar.cyl(tq + Vector3.UP * 12.7, 2.36, 2.36, 0.4, pale, 12)
	for sx in [-1, 1]: Dressing.hanging(b, p + bs * Vector3(sx * 5.6 - 0.9, 13.4, 7.72), p + bs * Vector3(sx * 5.6 + 0.9, 13.4, 7.72), 7.5, col, Color(0.92, 0.86, 0.68))

## Farmland and a fishing pond on the levelled ground outside the houses.
func _outskirts(size: int, rad: float, r: RandomNumberGenerator) -> void:
	var fits := func(c: Vector2, reach: float) -> bool:
		for i in 9:
			var q: Vector2 = t.pos + c + (Vector2.ZERO if i == 0 else Vector2.from_angle(i * TAU / 8.0) * reach)
			var h: float = f.land.ground(q.x, q.y)
			if h < 0.6 or absf(h - _org.y) > 2.2 or f.land.has_road(q.x, q.y) or f.land.near_spur(q, 7.0) or not f.land.river_at(q).is_empty(): return false
		return true
	var gateward := func(c: Vector2) -> bool: # not across the way in
		if size == 0: return false
		for g in 4:
			var gd := Vector2.from_angle(g * PI / 2 + t.id)
			if c.dot(gd) > 0.0 and absf(c.cross(gd)) < 13.5: return true
		return false
	var turn := r.randf() * TAU
	var lanes := 9 if size == 0 else 13 if size == 1 else 20
	for i in lanes:
		var pond: bool = ponds.size() < (2 if size == 2 else 1) and i % 4 == 1
		if not pond and fields.size() >= [3, 4, 6][size]: continue
		var dir := Vector2.from_angle(turn + i * TAU / lanes)
		var c := dir * (rad + 11.5)
		if gateward.call(c) or not fits.call(c, 7.5): continue
		var across := dir.orthogonal()
		var y := func(q: Vector2) -> Vector3: return Vector3(q.x, f.land.ground(t.pos.x + q.x, t.pos.y + q.y) - _org.y, q.y)
		var rot := atan2(dir.x, dir.y)
		if pond:
			var top: float = maxf(y.call(c).y, maxf(y.call(c + dir * 4.0).y, y.call(c - dir * 4.0).y)) + 0.07
			_b.cyl(Vector3(c.x, top - 0.5, c.y), 6.0, 6.0, 0.5, Color(0.17, 0.36, 0.45), 18)
			for k in 18:
				var q := c + Vector2.from_angle(k * TAU / 18.0) * 6.1
				_b.ball(y.call(q), 0.55 + 0.2 * (k % 3), Color(0.5, 0.49, 0.45), 0.6, 5)
			var spots := []
			for k in 3: spots.append(_org + y.call(c + Vector2.from_angle(turn + i * TAU / lanes + PI + (k - 1) * 0.8) * 7.0))
			_b.box(Vector3(c.x, top + 0.05, c.y) + Vector3(-dir.x, 0, -dir.y) * 4.2, Vector3(1.6, 0.14, 4.6), Models.WOOD.lightened(0.1), Vector3(0, rot, 0))
			ponds.append({"c": _org + y.call(c), "spots": spots})
			continue
		var crop: Color = [Color(0.78, 0.66, 0.28), Color(0.38, 0.55, 0.24), Color(0.6, 0.62, 0.26)][r.randi() % 3]
		var spots := []
		for row in 7:
			for k in 5:
				var q := c + dir * ((row - 3) * 1.55) + across * ((k - 2) * 3.2)
				var at_: Vector3 = y.call(q)
				_b.box(at_ + Vector3(0, 0.04, 0), Vector3(3.25, 0.22, 1.5), Color(0.33, 0.23, 0.15).lightened(0.05 * (row % 2)), Vector3(0, rot, 0))
				for e in 3:
					var root := at_ + Vector3(across.x, 0, across.y) * ((e - 1) * 1.05) + Vector3.UP * 0.15
					_crop_leaves(root, crop, rot + row * 0.7 + e * 1.5)
				if row in [1, 3, 5] and k in [0, 2, 4]: spots.append(_org + at_ + Vector3(dir.x, 0, dir.y) * 0.78)
		fields.append({"c": _org + y.call(c), "spots": spots})

func _crop_leaves(root: Vector3, color: Color, turn: float) -> void:
	for i in 5:
		var angle := turn + i * TAU / 5.0
		var outward := Vector3(cos(angle), 0, sin(angle))
		var side := outward.cross(Vector3.UP) * (0.08 + (i % 2) * 0.026)
		var fold := root + outward * 0.23 + Vector3.UP * (0.39 + (i % 3) * 0.065)
		var tip := root + outward * (0.35 + (i % 2) * 0.08) + Vector3.UP * (0.55 - (i % 3) * 0.10)
		var shade := color.darkened(i * 0.044)
		_b.tri(root, fold - side, tip, fold - Vector3.UP, shade)
		_b.tri(tip, fold + side, root, fold - Vector3.UP, shade.lightened(0.12))

func paved(p: Vector2) -> bool: # nothing wild grows on worked land
	var here := Vector2(p.x - position.x, p.y - position.z)
	if here.length() < plan.rad:
		var what := plan.at(here)
		if what in [TownPlan.WAY, TownPlan.HOUSE] or what == TownPlan.KEPT or what == TownPlan.FREE and plan.size == 2 and here.length() < plan.rad * 0.5: return true
	for q in fields + ponds: if Vector2(q.c.x, q.c.z).distance_squared_to(p) < 100.0: return true
	if outside and here.length() < plan.rad + 60.0:
		for q in outside.lots: if q.pos.distance_squared_to(here) < 40.0: return true
		if here.length() < plan.rad + 39.0: for g in 4: if here.dot(plan.axis(g)) > 0.0 and absf(here.cross(plan.axis(g))) < 3.6: return true # the way in
	return false

func closest_gate_to(p: Vector2) -> Vector3:
	return gates.reduce(func(a: Vector3, b: Vector3): return b if f.flat(b).distance_squared_to(p) < f.flat(a).distance_squared_to(p) else a)

## Archer towers by the gates, barricades behind them, a ley circle and a war standard near the square.
func _works(size: int, rad: float, col: Color) -> Array:
	var out := []
	var put := func(kind: String, q: Vector2, dir: Vector2, theme := "any", h := 5.2) -> void:
		var w: Dictionary = f.add_work(t.id, kind, t.pos + q, dir, theme, h)
		f.draw_work(_b, w, w.pos - _org, col)
		out.append([q, {"tower": 1.9, "cover": 1.4}.get(kind, 0.6)])
	for g in (4 if size > 0 else 2):
		var gd := Vector2.from_angle((g * PI / 2 if size > 0 else g * PI + 0.9) + t.id)
		var across := gd.orthogonal()
		if size > 0 or g == 0: put.call("tower", gd * (rad - 5.5) + across * 7.5, -gd, "any", [4.8, 5.8, 8.6][size])
		put.call("cover", gd * (rad - 8.0) - across * 6.5, gd)
	if size == 2: # the market ward can be held as well
		for g in 4:
			var gd := Vector2.from_angle(g * PI / 2 + t.id)
			for sx in [-1, 1]: put.call("cover", gd * (rad * 0.52 - 5.0) + gd.orthogonal() * 7.0 * sx, gd)
	put.call("ley", plan.ley, Vector2.RIGHT, t.theme if t.theme in DB.MAGIC else "any")
	put.call("banner", plan.banner, -plan.banner.normalized())
	return out

## A board over the door with the name, and a painted sign on a bracket that can be read from down the street.
func _sign(p: Vector3, rot: float, front: float, icon: String, title: String, col: Color, porch := 0.0) -> void: # the name goes in front of a porch, not behind it
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var wide := clampf(title.length() * 0.21 + 0.5, 2.4, 5.2)
	var at := p + bs * Vector3(0, 2.85 if porch == 0.0 else 2.52, front + porch + 0.14)
	_b.box(at, Vector3(wide, 0.62, 0.12), Color(0.24, 0.15, 0.09), turn)
	_b.box(at + Vector3.UP * 0.35, Vector3(wide + 0.1, 0.08, 0.18), col, turn)
	var l := Label3D.new()
	l.text = title
	l.font_size = 64
	l.pixel_size = 0.0062
	l.outline_size = 10
	l.modulate = Color(1, 0.93, 0.75)
	l.double_sided = false
	l.position = at + bs * Vector3(0, 0, 0.08)
	l.rotation.y = rot
	l.visibility_range_end = 60
	add_child(l)
	var o := Vector3(-wide / 2 - 0.35 if porch == 0.0 else -2.15, 2.9, front + 1.0) # clear of the posts
	_b.box(p + bs * (o + Vector3(0, 0.68, -0.4)), Vector3(0.08, 0.08, 1.5), Color(0.15, 0.13, 0.12), turn)
	_b.box(p + bs * o, Vector3(0.1, 1.15, 1.15), Color(0.3, 0.19, 0.11), turn)
	for sx in [-1, 1]:
		var put := func(y: float, z: float, h: float, w: float, c: Color, tilt := 0.0) -> void: _b.box(p + bs * (o + Vector3(sx * 0.07, y, z)), Vector3(0.05, h, w), c, Vector3(tilt, rot, 0))
		match icon:
			"tavern":
				put.call(-0.05, 0.05, 0.55, 0.42, col)
				put.call(0.27, 0.05, 0.14, 0.5, Color.WHITE)
				put.call(-0.05, -0.27, 0.32, 0.1, col)
			"merchant":
				put.call(-0.12, 0.0, 0.5, 0.6, Color(0.55, 0.33, 0.16))
				put.call(0.2, 0.0, 0.16, 0.26, Color(0.75, 0.2, 0.15))
				for z in [-0.18, 0.0, 0.18]: put.call(-0.12, z, 0.15, 0.13, col)
			"trainer", "barracks":
				for a in [-0.75, 0.75]:
					put.call(0.0, 0.0, 0.95, 0.1, Models.STEEL, a)
					put.call(-0.2, 0.2 * signf(a), 0.08, 0.32, col, a)
			"hall":
				put.call(-0.18, 0.0, 0.25, 0.7, Color.GOLD)
				for z in [-0.28, 0.0, 0.28]: put.call(0.08, z, 0.35, 0.13, Color.GOLD)
			"workshop":
				put.call(0.18, 0.0, 0.3, 0.65, Models.STEEL)
				put.call(-0.15, 0.0, 0.55, 0.12, col)
			_:
				put.call(0.0, 0.0, 0.5, 0.5, col, PI / 4)
				put.call(0.0, 0.0, 0.8, 0.08, col.lightened(0.4))

## A shop you can walk into: real walls with a doorway, and a roof that lifts away while you are inside.
func _room(srv: Dictionary, p: Vector3, s: Vector3, rot: float, wall: Color, roofc: Color) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var hx := s.x / 2
	var hz := s.z / 2
	var h := s.y
	var door := 1.05
	var seg := (s.x - door * 2) / 2
	var id := "%d:%s" % [t.id, srv.kind]
	var walls := _wall()
	var put := func(c: Vector3, size_: Vector3, col: Color, solid := true, structural := false) -> void:
		(walls if structural else _b).box(p + bs * c, size_, col, turn)
		if solid: _obs(p + bs * c, size_.x / 2, size_.z / 2, rot, c.y + size_.y / 2)
	put.call(Vector3(0, h / 2 - 0.3, -hz), Vector3(s.x + 0.5, h + 0.6, 0.5), wall, true, true)
	for sx in [-1, 1]:
		put.call(Vector3(sx * hx, h / 2 - 0.3, 0), Vector3(0.5, h + 0.6, s.z), wall, true, true)
		put.call(Vector3(sx * (door + seg / 2), h / 2 - 0.3, hz), Vector3(seg, h + 0.6, 0.5), wall, true, true)
		var window := Vector3(sx * hx * 0.66, 1.85, hz + 0.24)
		put.call(window, Vector3(1.13, 0.93, 0.11), Models.WOOD, false)
		_b.surface(Dressing.pane()).box(p + bs * (window + Vector3(0, 0, 0.06)), Vector3(0.86, 0.70, 0.05), Color("#796a50"), turn)
		put.call(window + Vector3(0, 0, 0.10), Vector3(0.073, 0.80, 0.05), Models.WOOD, false)
		put.call(window + Vector3(0, -0.44, 0.09), Vector3(1.26, 0.11, 0.29), RegionalArt.TRIM[style], false)
		for sz in [-1, 1]: put.call(Vector3(sx * hx, h / 2, sz * hz), Vector3(0.6, h, 0.6), Models.WOOD, false)
	walls.box(p + bs * Vector3(0, (h + 2.4) / 2, hz), Vector3(door * 2, h - 2.4, 0.5), wall, turn)
	Building.frontage(_b, p, s + Vector3(0.45, 0, 0.5), rot, style, wall, door, false)
	_trim(p, s + Vector3(0.55, 0, 0.55), rot)
	_b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER, false)).box(p + Vector3(0, 0.03, 0), Vector3(s.x, 0.1, s.z), Color(0.59, 0.46, 0.32), turn)
	put.call(Vector3(0, 0.55, -hz * 0.35), Vector3(s.x * 0.55, 1.1, 0.6), Color(0.45, 0.3, 0.17))
	_b.box(p + bs * Vector3(0, 1.13, -hz * 0.35), Vector3(s.x * 0.58, 0.08, 0.75), Color(0.58, 0.4, 0.24), turn)
	var gr := RandomNumberGenerator.new()
	gr.seed = hash([t.id, srv.kind, "goods"])
	var inn: bool = srv.kind == "tavern"
	for y in [1.2, 2.0]: # shelves behind the counter
		_b.box(p + bs * Vector3(0, y, -hz + 0.5), Vector3(s.x * 0.75, 0.07, 0.45), Models.WOOD, turn)
		for i in [-1, 1]: _b.box(p + bs * Vector3(i * s.x * 0.33, y - 0.13, -hz + 0.42), Vector3(0.07, 0.22, 0.3), Models.WOOD, turn)
		for i in 11:
			var q := p + bs * Vector3((i - 5) * s.x * 0.066, y + 0.035, -hz + 0.5)
			var dye: Color = Wares.DYES[gr.randi() % 5]
			match gr.randi() % (3 if inn else 6):
				0, 1: for k in 2: Wares.bottle(_b, q + bs * Vector3(k * 0.18 - 0.09, 0, 0.04 * k), dye.lightened(0.05), gr.randf_range(0.9, 1.2))
				2: Wares.pot(_b, q, Color(0.62, 0.40, 0.26).lerp(dye, 0.35))
				3: Wares.books(_b, q, rot, gr)
				4: Wares.folded(_b, q, rot, gr)
				_: Dressing.crate(_b, q, rot, 0.28, dye)
	if inn: Wares.larder(_b, p + bs * Vector3(-s.x * 0.36, 3.05, -hz + 0.62), p + bs * Vector3(s.x * 0.36, 3.05, -hz + 0.62), gr)
	for x in [-1, 1]: Wares.candle(_b, p + bs * Vector3(x * s.x * 0.24, 1.17, -hz * 0.35))
	if inn: for i in 3: Wares.mug(_b, p + bs * Vector3(-0.9 + i * 0.32, 1.17, -hz * 0.35 + 0.1))
	else: # scales, and a book that is always open
		_b.cyl(p + bs * Vector3(-0.95, 1.17, -hz * 0.35), 0.10, 0.02, 0.34, Color(0.74, 0.58, 0.30), 7).box(p + bs * Vector3(-0.95, 1.49, -hz * 0.35), Vector3(0.52, 0.025, 0.03), Color(0.74, 0.58, 0.30), turn)
		for x in [-1, 1]: _b.cyl(p + bs * Vector3(-0.95 + x * 0.24, 1.30, -hz * 0.35), 0.05, 0.10, 0.04, Color(0.74, 0.58, 0.30), 8)
		for x in [-1, 1]: _b.box(p + bs * Vector3(0.85 + x * 0.12, 1.20, -hz * 0.35), Vector3(0.24, 0.05, 0.34), Color(0.88, 0.83, 0.70), turn + Vector3(0, 0, x * 0.10))
	Wares.rug(_b, p + bs * Vector3(0, 0.09, hz * 0.42), rot, s.x * 0.30, 1.9, Color(0.52, 0.20, 0.18) if inn else Color(0.22, 0.32, 0.42), Color(0.80, 0.68, 0.44))
	for x in [-1, 1]: for z in [-1, 1]: # hung with whatever the trade allows
		var wall_: Vector3 = p + bs * Vector3(x * (hx - 0.27), 2.35, z * hz * 0.5)
		var face: float = rot - x * PI / 2
		if inn and x < 0: continue # the hearth is there
		if (x + z) == 0: Wares.shield(_b, wall_, face, Wares.DYES[gr.randi() % 5], Wares.DYES[2])
		elif inn: Dressing.hanging(_b, wall_ + Basis(Vector3.UP, face) * Vector3(-0.6, 0.65, 0.05), wall_ + Basis(Vector3.UP, face) * Vector3(0.6, 0.65, 0.05), 1.3, Wares.DYES[gr.randi() % 5], Wares.DYES[2])
		else: for k in [-1, 1]: Wares.sword(_b, wall_, face, k * 0.7, Wares.DYES[gr.randi() % 5])
	var round_ := func(x: float, z: float, r: float) -> void:
		var q := p + bs * Vector3(x, 0, z)
		f.add_obstacle([_org.x + q.x, _org.z + q.z, r, t.id])
	if srv.kind == "tavern":
		for sx in [-1, 1]:
			var q := p + bs * Vector3(sx * hx * 0.6, 0, hz * 0.42)
			Wares.table(_b, q, gr)
			round_.call(sx * hx * 0.6, hz * 0.42, 0.75)
			for k in 3: Wares.keg(_b, p + bs * Vector3(sx * hx * 0.84 + (0.0 if k == 2 else (k - 0.5) * 0.74), 0.08 + (0.62 if k == 2 else 0.0), -hz * 0.76), rot)
		var blaze := Wares.hearth(_b, p + bs * Vector3(-hx + 0.66, 0, -0.3), rot + PI / 2)
		_obs(p + bs * Vector3(-hx + 0.66, 0, -0.3), 0.45, 1.1, rot, 2.0)
		f.ambience.flame(self, blaze, 0.8, false)
	else:
		for sx in [-1, 1]: # racks of arms and bolts of cloth
			put.call(Vector3(sx * (hx - 0.65), 0.45, hz * 0.2), Vector3(0.7, 0.9, hz * 0.95), Color(0.42, 0.29, 0.18))
			var top_ := p + bs * Vector3(sx * (hx - 0.65), 0.9, hz * 0.2)
			if sx > 0:
				Wares.rolls(_b, top_ + bs * Vector3(0, 0, -0.9), rot + PI / 2, 0.62, gr)
				Wares.folded(_b, top_ + bs * Vector3(0, 0, 0.0), rot + PI / 2, gr)
				Dressing.crate(_b, top_ + bs * Vector3(0, 0, 0.65), rot, 0.42, Color(0.72, 0.24, 0.18))
				Dressing.crate(_b, top_ + bs * Vector3(0, 0, 1.2), rot, 0.42, Color(0.82, 0.68, 0.30))
			else:
				for i in 4: _b.ball(top_ + bs * Vector3(0, 0.13, -1.1 + i * 0.42), 0.17, Models.STEEL.darkened(0.06 * i), 0.95, 8).box(top_ + bs * Vector3(0.16, 0.12, -1.1 + i * 0.42), Vector3(0.04, 0.2, 0.05), Models.STEEL.lightened(0.1), turn)
				for i in 3: Wares.pot(_b, top_ + bs * Vector3(0.0, 0, 0.65 + i * 0.33), Wares.DYES[i])
			Dressing.sacks(_b, p + bs * Vector3(sx * (hx - 0.75), 0.05, -hz * 0.42), rot + PI / 2)
	var top := MB.new()
	_roof(top, p + Vector3.UP * h, s + Vector3(0.5, 0, 0.5), rot, roofc, wall)
	var roof := top.node()
	add_child(roof)
	var lamp := OmniLight3D.new()
	var lamp_pos := p + bs * Vector3(0, 2.75, hz * 0.15)
	Building.lantern(_b, lamp_pos, rot)
	_b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER, false)).box(
		lamp_pos + Vector3.UP * 0.49, Vector3(0.10, 0.79, 0.10), Models.WOOD, turn)
	lamp.position = lamp_pos - Vector3.UP * 0.17
	lamp.light_color = Color(1, 0.78, 0.5)
	lamp.omni_range = 9
	lamp.light_energy = 1.6
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 40
	add_child(lamp)
	var w := func(x: float, z: float) -> Vector3: return _org + p + bs * Vector3(x, 0, z)
	rooms.append({"id": id, "c": _org + p, "hx": hx, "hz": hz, "cos": cos(-rot), "sin": sin(-rot), "din": w.call(0, hz - 1.1), "dout": w.call(0, hz + 1.6), "roof": roof})
	srv.pos = w.call(0, -hz * 0.35 + 1.2)
	srv["room"] = id
	srv["stand"] = w.call(0, -hz * 0.64)
	srv["out"] = w.call(0, hz + 2.0)
	if srv.kind == "tavern": srv["guests"] = [w.call(-hx * 0.6 + 1.3, hz * 0.42 - 0.6), w.call(hx * 0.6, hz * 0.42 - 1.3)]

func lift_roofs(p: Vector3) -> void:
	for q in rooms:
		var l: Vector2 = f.room_local(q, p)
		q.roof.visible = absf(l.x) > q.hx + 0.1 or absf(l.y) > q.hz + 0.4

func _site(p: Vector3, rot: float, col: Color, size: int) -> void:
	var stone := Color(0.6, 0.58, 0.56)
	match int(t.site):
		0:
			var h := 9.0 + size * 5.0
			var ashlar := _b.surface(RegionalArt.material(RegionalArt.Surface.STONE), 2.6)
			ashlar.cyl(p + Vector3(0, -0.4, 0), 3.4, 2.4, h, stone.lightened(0.18), 12).cyl(p + Vector3(0, h - 0.7, 0), 2.4, 3.1, 0.7, stone.lightened(0.24), 12)
			_b.surface(RegionalArt.material(RegionalArt.Surface.SLATE), 2.4).cyl(p + Vector3(0, h, 0), 3.3, 0.3, 3.4, col.darkened(0.25), 12)
			_b.ball(p + Vector3(0, h + 3.8, 0), 0.9, col, 1.0, 10)
			for i in 3: # bands of its own colour, and somebody up late behind the glass
				var y := h * (0.30 + i * 0.24)
				var wide := lerpf(3.4, 2.4, (y + 0.4) / h)
				_b.cyl(p + Vector3(0, y - 1.5, 0), wide + 0.16, wide + 0.12, 0.28, col.darkened(0.1), 12)
				for k in 4:
					var a := rot + k * PI / 2 + i * 0.5
					_b.surface(Dressing.pane()).box(p + Vector3(sin(a), 0, cos(a)) * (wide * 0.97) + Vector3.UP * y, Vector3(0.6, 1.5, 0.22), Color("#585044"), Vector3(0, a, 0))
			var l := OmniLight3D.new()
			l.light_color = col
			l.omni_range = 26
			l.light_energy = 3.0
			l.position = p + Vector3(0, h + 3.8, 0)
			add_child(l)
			_obs(p, 3.0, 3.0, rot, h)
		1:
			_house(p, Vector3(9, 4, 6), rot, stone, RegionalArt.ROOFS[style].lerp(col, 0.12))
			_b.cyl(p + Basis(Vector3.UP, rot) * Vector3(3, 2, -1), 0.8, 0.6, 7, stone.darkened(0.3), 6)
		2:
			_house(p, Vector3(11, 4.4, 6), rot, stone.darkened(0.1), RegionalArt.ROOFS[style].lerp(col, 0.12))
			for sx in [-1, 1]:
				var q := p + Basis(Vector3.UP, rot) * Vector3(sx * 5.8, 0, 3.4)
				_b.cyl(q, 0.08, 0.08, 6, Models.WOOD, 5).box(q + Vector3(0, 5, 0), Vector3(0.9, 1.6, 0.06), col, Vector3(0, rot, 0))

func _walls(size: int, rad: float, col: Color) -> void:
	wall_r = rad
	var n := (28 if size == 1 else 36) if not t.has("r") else 4 * roundi(TAU * rad / 42.4)
	wall_n = n
	var h := 3.4 if size == 1 else 6.5
	var c := Color(0.45, 0.33, 0.22) if size == 1 else Color(0.62, 0.61, 0.6)
	var stony := size == 2 or style != RegionalArt.Style.LOWLAND
	if stony: c = Color("#929181")
	var seg := TAU * rad / n
	var piece := func(b: MB, i: int) -> void: # one length of wall; Ramparts draws those that can be broken
		var a = i * TAU / n + plan.turn
		var p := Vector3(cos(a), 0, sin(a)) * rad
		var rot = -a + PI / 2
		if not stony:
			Sites.palisade(b, p, rot, seg + 0.4, h, c)
			return
		b.surface(RegionalArt.material(RegionalArt.Surface.STONE)).box(p + Vector3(0, h / 2 - 0.5, 0), Vector3(seg + 0.4, h + 1.0, 1.1 if size == 2 else 0.5), c.darkened(0.05 * (i % 2)), Vector3(0, rot, 0))
		var bs := Basis(Vector3.UP, rot)
		var turn := Vector3(0, rot, 0)
		var ash := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		var pale := c.lightened(0.48)
		if size < 2: # a low wall with a coping
			ash.box(p + bs * Vector3(0, h + 0.06, 0), Vector3(seg + 0.4, 0.24, 0.76), pale, turn).box(p + bs * Vector3(0, 0.3, 0.12), Vector3(seg + 0.4, 1.6, 0.66), c.darkened(0.14), turn)
			return
		for q in 5:
			var at := p + bs * Vector3((q - 2) * seg / 5.0, h + 0.42, 0.18)
			ash.box(at, Vector3(seg * 0.115, 0.95, 0.72), c, turn).box(at + Vector3.UP * 0.52, Vector3(seg * 0.115 + 0.14, 0.13, 0.86), pale, turn)
		ash.box(p + bs * Vector3(0, h - 0.55, 0.12), Vector3(seg + 0.4, 0.26, 1.14), pale, turn) # a course under the walk
		ash.box(p + bs * Vector3(0, 0.35, 0.22), Vector3(seg + 0.4, 1.9, 1.16), c.darkened(0.22), turn) # a splayed foot
		ash.box(p + bs * Vector3(0, h * 0.36, 0.62), Vector3(1.15, h * 0.82, 0.62), c.lightened(0.20), turn).box(p + bs * Vector3(0, h * 0.77 + 0.1, 0.56), Vector3(1.3, 0.2, 0.74), pale, turn)
		for sx in [-0.27, 0.27]: b.box(p + bs * Vector3(sx * seg, h * 0.56, 0.545), Vector3(0.17, 1.3, 0.05), Color("#2b2723"), turn).box(p + bs * Vector3(sx * seg, h * 0.56 + 0.1, 0.545), Vector3(0.52, 0.17, 0.05), Color("#2b2723"), turn)
	var corners: Array = ([n / 8 - 2, n / 8 + 1] if n < 64 else [4, n / 8 - 2, n / 8 + 1, n / 4 - 5]) if stony and size == 2 and n / 4 >= 9 else []
	for i in n:
		var a = i * TAU / n + plan.turn
		var p := Vector3(cos(a), 0, sin(a)) * rad
		var rot = -a + PI / 2
		if i % (n / 4) == 0:
			gates.append(_org + p)
			for sx in [-1, 1]:
				var q := p + Basis(Vector3.UP, rot) * Vector3(sx * (seg * 0.5 + 0.6), 0, 0)
				f.add_obstacle([_org.x + q.x, _org.z + q.z, 1.2, 1.2, 1.0, 0.0, h, t.id])
			continue
		if i % (n / 4) in corners:
			var ta: float = (i + 0.5) * TAU / n + plan.turn
			_obs(Vector3(cos(ta), 0, sin(ta)) * (rad + 0.35), 1.9, 1.9, -ta + PI / 2, h)
		if not Ramparts.breakable(i, n): _obs(p, seg / 2 + 0.2, 0.6, rot, h)
	for part in 4: _send(func() -> Mesh:
		var b := MB.new()
		_wall_part(b, part, n, seg, h, c, col, stony, corners, piece)
		return b.mesh())
	ramparts = Ramparts.new()
	add_child(ramparts)
	ramparts.build(self, n, h, seg, piece)

## One quarter of the ring, from its gate to the piece before the next.
func _wall_part(b: MB, part: int, n: int, seg: float, h: float, c: Color, col: Color, stony: bool, corners: Array, piece: Callable) -> void:
	var rad := wall_r
	var facing := b.surface(RegionalArt.material(RegionalArt.Surface.STONE if stony else RegionalArt.Surface.TIMBER))
	for i in range(part * n / 4, (part + 1) * n / 4):
		var a = i * TAU / n + plan.turn
		var p := Vector3(cos(a), 0, sin(a)) * rad
		var rot = -a + PI / 2
		if i % (n / 4) == 0:
			for sx in [-1, 1]:
				var q := p + Basis(Vector3.UP, rot) * Vector3(sx * (seg * 0.5 + 0.6), 0, 0)
				facing.cyl(q + Vector3(0, -0.5, 0), 1.55, 1.32, h + 3.0, c.lightened(0.04), 10).cyl(q + Vector3(0, h + 1.9, 0), 1.34, 1.66, 0.6, c, 10)
				b.surface(RegionalArt.material(RegionalArt.ROOF_SURFACES[style])).cyl(q + Vector3(0, h + 2.5, 0), 1.95, 0.0, 2.3, RegionalArt.ROOFS[style], 10)
				var gb := Basis(Vector3.UP, rot)
				for s in [-1, 1]: Dressing.hanging(b, q + gb * Vector3(-0.45 * s, h + 1.7, s * 1.52), q + gb * Vector3(0.45 * s, h + 1.7, s * 1.52), 2.0, col, Color(0.92, 0.86, 0.68))
				for s in [-1, 1]: Building.lantern(b, q + gb * Vector3(-sx * 0.75, 2.9, s * 1.42), rot)
			facing.box(p + Vector3(0, h + 0.7, 0), Vector3(seg, 1.2, 1.4), c, Vector3(0, rot, 0))
			_gatehouse(b, p, rot, seg, h, c, col, stony)
			continue
		if i % (n / 4) in corners: _wall_tower(b, rad, (i + 0.5) * TAU / n + plan.turn, h, c if plan.crown != "valmere" else Color("#5a5a60") if (i + part) % 5 == 1 else Color("#d6d3c8"), col) # white for a siege they relieved, black for one they did not
		if Ramparts.breakable(i, n): continue
		piece.call(b, i)

## A round tower at each end of the stretch that engines can bring down, so that a breach has shoulders.
func _wall_tower(b: MB, rad: float, a: float, h: float, c: Color, col: Color) -> void:
	var out := Vector3(cos(a), 0, sin(a))
	var p := out * (rad + 0.35)
	var ash := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	var pale := c.lightened(0.48)
	ash.cyl(p + Vector3.DOWN * 0.5, 2.55, 2.05, 2.1, c.darkened(0.12), 12).cyl(p + Vector3.UP * 1.5, 2.05, 1.95, h + 0.7, c.lightened(0.16), 12)
	ash.cyl(p + Vector3.UP * (h + 1.6), 1.97, 2.35, 0.55, pale, 12).cyl(p + Vector3.UP * (h + 2.1), 2.35, 2.35, 0.35, c, 12)
	for k in 8:
		var q := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0))
		ash.box(p + q * 2.12 + Vector3.UP * (h + 2.8), Vector3(0.95, 0.85, 0.42), c, Vector3(0, atan2(q.x, q.z), 0))
	for k in [-0.8, 0.0, 0.8]:
		var q := out.rotated(Vector3.UP, k)
		b.box(p + q * 2.0 + Vector3.UP * (h * 0.62), Vector3(0.17, 1.3, 0.12), Color("#2b2723"), Vector3(0, atan2(q.x, q.z), 0))
	b.cyl(p + Vector3.UP * (h + 2.3), 0.06, 0.04, 3.4, Models.WOOD, 5)
	Dressing.flag(b, p + Vector3.UP * (h + 5.6), Vector3(0.94, 0, 0.34), 1.6, 0.8, col, Color(0.92, 0.86, 0.68), true)

## What stands over a gate. +z is outside.
func _gatehouse(b: MB, p: Vector3, rot: float, seg: float, h: float, c: Color, col: Color, stony: bool) -> void:
	var bs := Basis(Vector3.UP, rot)
	var turn := Vector3(0, rot, 0)
	var half := seg * 0.5 - 0.7
	Dressing.shine(b, p + bs * Vector3(0, 0.12, 1.5), 6.0)
	if stony:
		var ash := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		var pale := c.lightened(0.48)
		for s in [-1, 1]: for k in 5: # the shoulders of an arch, course upon course
			var w: float = half * [0.34, 0.24, 0.16, 0.09, 0.04][k]
			ash.box(p + bs * Vector3(s * (half - w * 0.5 + 0.1), h + 0.1 - k * 0.38 - 0.19, 0), Vector3(w, 0.40, 1.3), pale.darkened(0.05 * (k % 2)), turn)
		for q in 7: ash.box(p + bs * Vector3((q - 3) * seg / 7.6, h + 1.75, 0.45), Vector3(seg * 0.075, 0.95, 0.5), c, turn)
		ash.box(p + bs * Vector3(0, h + 1.25, 0.1), Vector3(seg - 0.6, 0.22, 1.72), pale, turn)
		for q in 9: # the teeth of a portcullis, drawn up
			b.box(p + bs * Vector3((q - 4) * half * 0.15, h - 0.12, 0), Vector3(0.12, 0.75, 0.12), Color("#38332f"), turn)
		b.box(p + bs * Vector3(0, h - 0.05, 0), Vector3(half * 1.32, 0.13, 0.1), Color("#38332f"), turn)
	else:
		var wood := b.surface(RegionalArt.material(RegionalArt.Surface.TIMBER), 1.9)
		var dark := c.darkened(0.12)
		for s in [-1, 1]:
			Models._rod(b, p + bs * Vector3(s * half, h - 1.5, 0), p + bs * Vector3(s * (half - 1.6), h + 0.15, 0), 0.15, 0.15, dark, 5)
			for x in [0.98, 0.34]: wood.box(p + bs * Vector3(s * half * x, h + 2.1, 0.55), Vector3(0.18, 1.7, 0.18), dark, turn).box(p + bs * Vector3(s * half * x, h + 2.1, -0.55), Vector3(0.18, 1.7, 0.18), dark, turn)
		for q in 11: wood.box(p + bs * Vector3((q - 5) * half * 0.19, h + 1.75, 0.62), Vector3(half * 0.175, 1.0 + 0.10 * (q % 3), 0.10), c.lightened(0.05 * (q % 2)), turn) # a gallery of boards to stand behind
		_roof(b, p + Vector3.UP * (h + 2.9), Vector3(1.9, 0, half * 2.0 + 0.2), rot + PI / 2, RegionalArt.ROOFS[style], c)
	for s in [-1, 1]: # the arms of whoever holds it, inside and out
		var at := p + bs * Vector3(0, h + 0.72, s * 0.78)
		b.box(at + Vector3.UP * 0.12, Vector3(1.0, 0.85, 0.1), col, turn).box(at + Vector3.DOWN * 0.42, Vector3(0.62, 0.4, 0.1), col, turn).box(at + bs * Vector3(0, 0, s * 0.06), Vector3(0.22, 1.0, 0.05), Color(0.92, 0.86, 0.68), turn).box(at + Vector3.UP * 0.14 + bs * Vector3(0, 0, s * 0.06), Vector3(0.9, 0.2, 0.05), Color(0.92, 0.86, 0.68), turn)

# ---------------------------------------------------------------- the people
const HOURS := {"merchant": [8, 19], "trainer": [7, 18], "hall": [7, 18]}
const BEDTIME := 21.5
static var _tools := {}

static func closed(kind: String, hour: float) -> String: # "" while someone is there to serve you
	if not HOURS.has(kind): return ""
	var h := fmod(hour, 24.0)
	return "" if h >= HOURS[kind][0] and h < HOURS[kind][1] else "Closed until %02d:00" % HOURS[kind][0]

## Everyone has a doorstep, a day's work and an evening. In a fight they run for their own door.
func update_people(dist: float) -> void:
	var near_: float = World.radius(t) + 115.0
	if people and dist > near_ + 40.0: clear_people()
	elif not people and dist < near_: _populate()
	elif people: _daily_round(false)

func _populate() -> void:
	clear_people()
	people = true
	var r := RandomNumberGenerator.new()
	r.seed = hash([G.world.s.seed, t.id, "folk"])
	var seats := []
	var door := func(near_to: Vector3) -> Vector3: # people live close to their work
		var best := _org
		var bd := INF
		for i in 7:
			if homes.is_empty(): break
			var q: Vector3 = homes[r.randi() % homes.size()]
			if q.distance_squared_to(near_to) < bd:
				bd = q.distance_squared_to(near_to)
				best = q
		return best
	var add := func(role: String, work: Vector3, from: float, to: float, col: Color, face := Vector3.ZERO) -> Dictionary:
		var p := {"role": role, "home": door.call(work), "work": work, "eve": _square(r), "from": from, "to": to, "off": 0.0 if HOURS.has(role) or role == "tavern" else r.randf_range(-0.7, 0.7), "col": col, "face": face, "actor": null, "late": 0.0, "spots": []}
		_folk.append(p)
		return p
	for s in services:
		if s.kind == "site": continue
		var h: Array = HOURS.get(s.kind, [0, 24])
		add.call(s.kind, s.get("stand", s.pos), h[0] - 0.9, h[1] + 0.0, DB.COLORS[t.theme] if s.kind != "trainer" else DB.COLORS[t.trainer.skill], s.face)
		seats += s.get("guests", [])
	var cloth := func() -> Color: return Color.from_hsv(r.randf(), 0.35, r.randf_range(0.42, 0.6))
	for q in fields:
		for i in 2:
			var p: Dictionary = add.call("farmer", q.spots[r.randi() % q.spots.size()], 6.2, 17.5, Color(0.55, 0.45, 0.28).lerp(cloth.call(), 0.4))
			p.spots = q.spots
	for q in stalls: add.call("stall", _org + q[0], 7.6, 18.6, cloth.call(), q[1])
	for q in ponds:
		for i in 2: add.call("fisher", q.spots[i], 5.8, 16.5, Color(0.3, 0.42, 0.5).lerp(cloth.call(), 0.3), (q.spots[i] - q.c).normalized())
	for i in [4, 11, 24][t.type]: add.call("town", _square(r), 7.5, 18.0, cloth.call())
	var evening := _folk.filter(func(p): return p.role in ["farmer", "fisher", "town"])
	for i in mini(seats.size(), evening.size()): evening[i].eve = seats[i]
	_daily_round(true)
	Yards.beasts(self)

## Which of the named people of the place this is. Those of the right trade first, then whoever is free; crowds stay a crowd.
func _name(p: Dictionary) -> int:
	if p.has("pid"): return p.pid
	p["pid"] = -1
	var taken := _folk.map(func(q): return q.get("pid", -1))
	var trade: String = {"tavern": "brewer", "fisher": "fisher"}.get(p.role, "")
	if p.role in HOURS or p.role in ["farmer"]: return -1
	for q in Folk.about(G.world, t.id):
		if q.id in taken or f.citywork.is_voice(t.id, q.id) or Fair.on(G.world) and q.id in Fair.rec(G.world).values() or q.age < 15 or trade != "" and q.trade != trade or trade == "" and q.trade in ["brewer", "fisher"]: continue
		p["pid"] = q.id
		break
	return p.pid

var _dice := RandomNumberGenerator.new()
func _square(r: RandomNumberGenerator) -> Vector3: # somewhere to be: the square, a street, the court of a quarter
	var q := Vector2.from_angle(r.randf() * TAU) * plan.sq * r.randf_range(0.25, 0.9)
	if t.type > 0 and r.randf() < 0.55:
		if not plan.wards.is_empty() and r.randf() < 0.4:
			var w: Dictionary = plan.wards[r.randi() % plan.wards.size()]
			q = w.c - w.dir * w.r * 0.62 + Vector2(r.randf_range(-3, 3), r.randf_range(-3, 3))
		else:
			var w: Dictionary = plan.ways[r.randi() % plan.ways.size()]
			if w.rank < 2: q = w.pts[r.randi() % w.pts.size()].limit_length(plan.rad - 9.0)
	return spot(q)
func spot(q: Vector2) -> Vector3: return _org + Vector3(q.x, plan.rise(q), q.y) # on the ground, so far from the middle

## Where someone ought to be now, or their own doorstep if they should be indoors.
func _whereabouts(p: Dictionary) -> Vector3:
	if t.battle >= 0:
		if not p.has("shelter"): # any open door will do
			p["shelter"] = p.home
			if is_instance_valid(p.actor):
				for q in homes:
					if q.distance_squared_to(p.actor.position) < p.shelter.distance_squared_to(p.actor.position): p.shelter = q
		return p.shelter
	p.erase("shelter")
	if G.world.s.hour < t.get("empty", -1.0): return p.home # it is only a town, tonight
	if p.role == "tavern": return p.work
	var h: float = fmod(G.world.s.hour, 24.0) + p.off
	if h < p.from or h >= BEDTIME: return p.home
	if h >= p.to: return p.eve
	if p.role in ["farmer", "fisher"] and not G.world.besiegers(t.id).is_empty(): return p.eve # the gates are shut
	return p.work

func _daily_round(arriving: bool) -> void:
	var fight: bool = t.battle >= 0
	var hour: float = fmod(G.world.s.hour, 24.0)
	var out_: bool = not fight and G.world.s.hour >= t.get("empty", -1.0) and hour > 8.5 and hour < 18.2 and G.world.logistics.weather() != 3 and G.world.besiegers(t.id).is_empty()
	if out_ != _children: # they play in the square until they are called in
		_children = out_
		if out_: for i in [2, 4, 6][t.type]: f.critters.add("child", t.pos + Vector2.from_angle(i * 1.3 + t.id) * 6.0, 700000 + t.id, i)
		else: f.critters.drop(700000 + t.id)
	var hurry := 5.8 if fight else 2.5
	for p in _folk:
		var a: Actor = p.actor if is_instance_valid(p.actor) else null
		var to := _whereabouts(p)
		if fight or to == p.home:
			if a == null: continue
			p.late += 0.4
			if Vector2(a.position.x - to.x, a.position.z - to.z).length() < 1.7 or f.in_room(a.position) and fight or p.late > (26.0 if fight else 90.0):
				f.remove(a)
				p.actor = null
				continue
		else:
			p.late = 0.0
			if a == null:
				a = f.spawn("militia", -1, to if arriving else p.home)
				_dress(a, p.col, p.role, posmod(_folk.find(p) + t.id * 7, 997), _name(p))
				a.slot = 1
				a.pid = _name(p)
				p.actor = a
				_hand_tool(a, p.role)
		a.stride = hurry
		a.post = to if fight else f.occasion.make_way(to)
		var there := Vector2(a.position.x - to.x, a.position.z - to.z).length() < 1.0
		if not there or fight: continue
		if p.role == "farmer" and to == p.work:
			if randf() < 0.3: a.swing(0.9)
			if randf() < 0.06: p.work = p.spots.pick_random()
		elif to == p.work and p.face != Vector3.ZERO: a.rotation.y = lerp_angle(a.rotation.y, atan2(p.face.x, p.face.z), 0.5)
		elif p.role == "town" and randf() < 0.07:
			p.work = _square(_dice)
	_guards = _guards.filter(func(a): return is_instance_valid(a) and not a.dead)
	for a in _guards: if a.position.distance_to(f.player.position) < 9.0 and not f.in_danger and f.live == null: G.call_deferred("stopped", t)
	if fight:
		for a in _guards: f.remove(a) # they join the ranks
		_guards.clear()
	elif _guards.is_empty() and f.live == null: _post_guards()

func _post_guards() -> void:
	var posts: Array = gates if not gates.is_empty() else [_org + Vector3(8, 0, 8)]
	for g in posts:
		for k in 2:
			var a: Actor = f.spawn("spearman", t.owner, g + (g - _org).normalized().cross(Vector3.UP) * (k * 4.0 - 2.0) - (g - _org).normalized() * 3.0)
			a.calm = true
			a.rotation.y = atan2(-(g - _org).x, -(g - _org).z)
			_guards.append(a)

func _hand_tool(a: Actor, role: String) -> void:
	if not role in ["farmer", "fisher"]: return
	if not _tools.has(role):
		var m := MB.new()
		Models.tool(m, role)
		_tools[role] = m.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _tools[role]
	a.model.get_node("arm_r").add_child(mi)

## The same person always looks the same. Age shows in the hair, and a farmer's wife does not turn into the farmer overnight.
func _figure(n: int, pid: int) -> int:
	var h := posmod(hash([n if pid < 0 else pid, "figure"]), 100000)
	var skirts := h % 2 == 1
	var age := 20 + h / 7 % 45
	if pid >= 0:
		var who := Folk.person(G.world, pid)
		age = who.get("age", age)
		var first := World._FIRST.find(str(who.get("name", "")).get_slice(" ", 0))
		if first >= 0: skirts = first % 2 == 1
	var cut: int = [Models.Cut.LONG, Models.Cut.BRAID, Models.Cut.SCARF][h / 3 % 3] if skirts else [Models.Cut.SHORT, Models.Cut.BEARD, Models.Cut.CAP, Models.Cut.BEARD, Models.Cut.BALD if age > 40 else Models.Cut.SHORT][h / 3 % 5]
	return Models.looks(h / 11 % 4, 4 if age > 50 else h / 17 % 4, cut)

func _dress(a: Actor, col: Color, role: String, n: int, pid := -1) -> void:
	a.calm = true
	a.model.free()
	var highland := style == RegionalArt.Style.HIGHLAND
	if style == RegionalArt.Style.KETHRAN: col = col.lerp(Color(0.90, 0.84, 0.72), 0.45) # light cloth for a hot country
	var dye := col.lerp(Color(0.38, 0.42, 0.45) if highland else Color(0.56, 0.44, 0.30), 0.28)
	var outfit := "wool" if highland else "field" if role in ["farmer", "fisher"] else "plain"
	if role in ["stall", "shop", "tavern", "smith", "merchant", "healer"]: outfit = "apron"
	a.model = Models.person("civ", dye, dye.lightened(0.27), outfit, _figure(n, pid))
	a.model.scale = Vector3.ONE * (0.94 + posmod(hash([n, pid]), 13) * 0.01)
	a.add_child(a.model)

func clear_people() -> void:
	people = false
	f.critters.drop(t.id)
	f.critters.drop(700000 + t.id)
	_children = false
	for p in _folk: if is_instance_valid(p.actor) and not p.actor.dead: f.remove(p.actor)
	for a in _guards: if is_instance_valid(a) and not a.dead: f.remove(a)
	_folk.clear()
	_guards.clear()
