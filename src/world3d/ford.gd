class_name Ford extends RefCounted
## The first thing in the game: fog, a river, a horse that will not go in, and somebody on the other side who has been hoping for you, or for whoever they thought
## you were. world.s.ford = {mid, dir, half, home, stage: cold, talk, over}. `dir` points across the water, towards the town.
var f: Node3D
var node: Node3D
var soldier: Actor
var _t := 0.0
var _dawn := 0.0             # hours of night still to be got through, while you watch
var _seen := 0.0
var _puffs := []

func _init(field: Node3D) -> void: f = field

## A quiet reach of the river that runs past the fair: shallow banks, no road, and near enough to hear the bell.
static func find(w: World) -> Dictionary:
	var a := People.stage(w)
	if a.has("none"): return {}
	var town: Dictionary = w.s.setts[a.fair]
	var q: Vector2 = w.land.bridges[a.bridge].pos
	var best := {}
	var top := INF
	for ring in 9:
		for k in 24:
			var p := q + Vector2.from_angle(k * TAU / 24.0 + ring * 0.13) * (110.0 + ring * 34.0)
			var r := w.land.river_at(p, 12.0)
			if r.is_empty(): continue
			var mid: Vector2 = r.point
			var dir := w.land.stream_dir(mid).orthogonal()
			if dir.dot(town.pos - mid) < 0.0: dir = -dir
			var bad := absf(mid.distance_to(q) - 210.0) * 0.012 + maxf(r.width - 5.0, 0.0) * 1.3
			if mid.distance_to(town.pos) < World.radius(town) + 90.0: bad += 9.0
			for s: float in [-1.0, 1.0]: for d: float in [3.0, 8.0, 16.0, 30.0]:
				var o: Vector2 = mid + dir * s * (r.width + d)
				if not w.land.river_at(o, 0.5).is_empty() or w.land.ground(o.x, o.y) < 0.2: bad += 6.0
				if w.land.has_road(o.x, o.y): bad += 2.0
				bad += absf(w.land.ground(o.x, o.y) - r.level - 0.6 - d * 0.06) * (0.5 if d < 20.0 else 0.15)
			for t in w.s.setts: if t.pos.distance_to(mid) < World.radius(t) + 50.0: bad += 8.0
			if bad < top:
				top = bad
				var home := w.nearest_sett(mid, func(x): return x.id != town.id)
				best = {"mid": mid, "dir": dir, "half": r.width, "home": home.id, "stage": "cold", "how": top}
	return best if top < 20.0 else {}

func _q() -> Dictionary: return f.world.s.get("ford", {})
func near_bank(d: float) -> Vector2: return _q().mid - _q().dir * (_q().half + d)
func far_bank(d: float) -> Vector2: return _q().mid + _q().dir * (_q().half + d)

func mist() -> float: # how thick it lies on the water before the sun is up
	var q := _q()
	if q.is_empty() or f.world.s.hour > 8.4: return 0.0
	var near: float = 1.0 - smoothstep(60.0, 260.0, f.flat(f.player.position).distance_to(q.mid))
	return 0.030 * near * (1.0 - smoothstep(6.4, 7.6, f.world.s.hour))

## The horse has its own opinion about that water, until somebody has finished standing beside it.
func balk(from: Vector3, to: Vector3) -> Vector3:
	var q := _q()
	if q.is_empty() or q.stage == "over" or not f.player.mounted: return to
	var o: Vector2 = f.flat(to) - q.mid
	if o.length_squared() > 8100.0 or f.land.river_at(f.flat(to), 1.6).is_empty(): return to
	_seen += 0.02
	f.player.vel = Vector3.ZERO
	return from

func tick(dt: float) -> void:
	var q := _q()
	if q.is_empty(): return
	if _dawn > 0.0:
		var step := minf(_dawn, dt * 0.085)
		_dawn -= step
		f.world.advance(step)
	_breathe(dt)
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	var here: Vector2 = f.flat(f.player.position)
	var d: float = here.distance_to(q.mid)
	if q.stage == "over":
		if q.has("wet"): return _clear(d)
		if f.in_water(f.player.position) and f.player.mounted:
			q["wet"] = true
			f.talk.aside("The horse walks into the water as though there had never been any difficulty.")
		return
	if d > 260.0: return
	if not is_instance_valid(node): _build()
	if q.stage == "cold" and f.talk.quiet() and here.distance_to(near_bank(0.0)) < 7.0:
		q.stage = "talk"
		f.talk.begin("ford", Content.file("scenes/ford"), {"soldier": soldier}, f.at(q.mid), {"cross": _cross, "tag": _tag, "sit": _sit, "sunrise": func(): _dawn = maxf(6.45 - fmod(f.world.s.hour, 24.0), 0.0), "gone": _gone, "bell": _bell}, _done, {"names": {"old_name": Afterwards.face().get("name", "")}, "facts": {"old_face": not Afterwards.face().is_empty()}})

func _clear(d: float) -> void:
	if d < 300.0: return
	if is_instance_valid(node): node.queue_free()
	node = null

func _build() -> void:
	var q := _q()
	var b := MB.new()
	var o: Vector3 = f.at(q.mid)
	var along: Vector2 = q.dir.orthogonal()
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, "ford"])
	var water: float = f.land.water_at(q.mid).get("level", o.y)
	var n := maxi(int(q.half * 2.0 / 1.15), 4)
	for i in n + 1: # stepping stones, a little upstream of where a horse would go
		var p: Vector2 = q.mid + q.dir * lerpf(-q.half, q.half, i / float(n)) + along * (3.0 + sin(i * 1.7) * 0.35)
		b.ball(Vector3(p.x - f.flat(o).x, water - o.y - 0.10, p.y - f.flat(o).y), r.randf_range(0.42, 0.58), Color("#77766f").darkened(r.randf() * 0.15), 0.52, 7)
	node = b.node()
	node.position = o
	f.outdoors.add_child(node)
	soldier = f.spawn("militia", -1, f.at(far_bank(2.4)))
	Cast.dress(soldier, {"skin": 0, "hair": 0, "cut": "long", "coat": "#6d737a", "trim": "#4a3f36", "hat": "old", "age": 41, "iris": "#7f8f98", "grey": 0.3})
	Afterwards.old(soldier)
	soldier.calm = true
	soldier.slot = 1
	soldier.stride = 1.4
	soldier.post = soldier.position
	soldier.rotation.y = atan2(q.dir.x, q.dir.y)
	soldier.set_meta("cast", "harrow")

func _cross() -> void: # by the stones, without looking at them
	var q := _q()
	var way := Curve3D.new()
	var along: Vector2 = q.dir.orthogonal()
	var side: Vector2 = f.flat(f.player.position) - q.mid
	for p in [far_bank(2.4), far_bank(0.4) + along * 3.0, near_bank(0.6) + along * 3.0, near_bank(0.5) + along * clampf(side.dot(along) + 2.7, -30.0, 30.0)]: way.add_point(f.at(p))
	soldier.post = Vector3.INF
	var tw := f.create_tween()
	var long := way.get_baked_length()
	var was := [soldier.position]
	tw.tween_method(func(x: float) -> void:
		if not is_instance_valid(soldier): return
		var p := way.sample_baked(x * long)
		p.y = maxf(p.y, f.land.water_at(f.flat(p)).get("level", -99.0) + 0.12)
		soldier.position = p
		var go: Vector3 = p - was[0]
		if go.length() > 0.02: soldier.rotation.y = lerp_angle(soldier.rotation.y, atan2(-go.x, -go.z), 0.2)
		was[0] = p
		soldier.moving = 1.5, 0.0, 1.0, long / 1.7)
	tw.finished.connect(func():
		if is_instance_valid(soldier):
			soldier.moving = 0.0
			soldier.post = soldier.position
		if f.talk.on() and f.talk.id == "ford": f.talk.held = false)
	f.talk.held = true
func _tag() -> void:
	G.hero.h["tag"] = 277
	Sfx.play("pin")
func _sit() -> void:
	soldier.hands = "sit"
	soldier.rotation.y = atan2(_q().dir.x, _q().dir.y) + PI
func _gone() -> void: # the sun has reached the bank
	if is_instance_valid(soldier):
		if soldier.hands in ["pull", "sit"]: _boot(soldier.position)
		f.talk.fade("soldier")
func _boot(p: Vector3) -> void:
	var b := MB.new()
	b.box(Vector3(0, 0.05, -0.05), Vector3(0.10, 0.09, 0.27), Color("#4b382a"), Vector3(0, 0.3, 0)).cyl(Vector3(0.012, 0.06, 0.04), 0.065, 0.082, 0.30, Color("#574131"), 8, Vector3(0.10, 0.3, 0))
	b.box(Vector3(0.04, 0.10, -0.13), Vector3(0.012, 0.012, 0.18), Color("#8d7a58"), Vector3(0.3, 0.9, 0))
	var n := b.node()
	n.position = p - node.position
	node.add_child(n)
	f.talk.point = p
func _bell() -> void: # eight, from behind the hill
	var t: Dictionary = f.world.s.setts[People.stage(f.world).fair]
	for i in 8: f.get_tree().create_timer(i * 1.5).timeout.connect(func(): if is_instance_valid(f): f.soundscape.call_out("bell", f.player.position + (f.at(t.pos) - f.player.position).limit_length(60.0), 0.8, 900.0))

func _done(_how: String) -> void:
	var q := _q()
	if q.is_empty(): return
	q.stage = "over"
	_dawn = maxf(minf(6.45 - fmod(f.world.s.hour, 24.0), 2.0), 0.0)
	if is_instance_valid(soldier): f.get_tree().create_timer(20.0).timeout.connect(func():
		if is_instance_valid(soldier) and not soldier.dead: f.remove(soldier))
	G.save_soon()

# ---------------------------------------------------------------- your breath smokes in the cold. The horse's does. Theirs does not
var _puff := 0.0
static var _mist: Mesh
func _breathe(dt: float) -> void:
	for x in _puffs.duplicate():
		x.t += dt
		if x.t > 1.5 or not is_instance_valid(x.n):
			if is_instance_valid(x.n): x.n.queue_free()
			_puffs.erase(x)
			continue
		x.n.position += (x.go + Vector3(0.10, 0.16, 0.05)) * dt
		x.go *= 1.0 - dt * 2.0
		x.n.scale = Vector3.ONE * (0.35 + x.t * 0.85) * x.big
		x.n.transparency = 0.62 + x.t * 0.25
	var hour := fmod(f.world.s.hour, 24.0)
	if f.dungeon or f.player.dead or not (hour < 7.2 and hour > 3.0 and int(f.world.s.hour / 24.0) == 0 or Country.season(f.world) == 3): return
	_puff -= dt
	if _puff > 0.0: return
	_puff = randf_range(1.7, 2.2) / (1.0 + minf(f.player.vel.length(), 8.0) * 0.12)
	if _mist == null:
		var m := QuadMesh.new()
		m.size = Vector2(0.34, 0.34)
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.0)
		g.gradient = Gradient.new()
		g.gradient.colors = [Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)]
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = g
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.albedo_color = Color(0.86, 0.90, 0.95)
		m.material = mat
		_mist = m
	var p: Player = f.player
	var ahead := -p.global_basis.z
	_out(p.position + Vector3.UP * (2.62 if p.mounted else 1.60) + ahead * 0.22, ahead * 0.5, 0.6)
	if p.mounted: for s in [-1, 1]: _out(p.position + Vector3.UP * 1.62 + ahead * 1.45 + p.global_basis.x * s * 0.08, ahead * 0.7 - Vector3.UP * 0.25, 1.0)
	for a in f.actors: if a.calm and a.near_by and a.model.visible and not a.has_meta("cast") or a.has_meta("cast") and a.get_meta("cast") != "harrow" and a.near_by: _out(a.position + Vector3.UP * 1.58 - a.global_basis.z * 0.2, -a.global_basis.z * 0.4, 0.5)
func _out(at_: Vector3, go: Vector3, big: float) -> void:
	if _puffs.size() > 24: return
	var n := MeshInstance3D.new()
	n.mesh = _mist
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at_
	n.scale = Vector3.ONE * 0.2
	f.outdoors.add_child(n)
	_puffs.append({"n": n, "go": go, "t": 0.0, "big": big})
