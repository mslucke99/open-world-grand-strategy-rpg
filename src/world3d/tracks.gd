class_name TrailSigns extends RefCounted
## Recent marks are snapshots of movement, never a pointer to a live army.
const KEEP_HOURS := 36.0
const LIMIT := 240
const STEP := 45.0
var f: Node3D
var last := {}
var nodes := {}
var wait := 0.0

func _init(field: Node3D) -> void: f = field

func tick(dt: float) -> void:
	wait -= dt
	if wait > 0.0: return
	wait = 0.5
	var w: World = f.world
	var signs: Array = w.s.get_or_add("track_signs", [])
	var now: float = w.s.hour
	for q in signs.duplicate():
		if expired(w, q, now):
			signs.erase(q)
	var nearby: Vector2 = f.flat(f.player.position)
	var seen := {}
	for a in w.s.armies:
		if a.state in ["march", "retreat"] and a.men > 0.0 and a.pos.distance_squared_to(nearby) < 1300.0 ** 2:
			_sample("a%d" % a.id, a.pos, now, "host", a.men, signs, seen)
	for c in w.s.caravans:
		if c.pos.distance_squared_to(nearby) < 1300.0 ** 2:
			_sample("c%d" % c.id, c.pos, now, "wagon", 0.0, signs, seen)
	for key in last.keys(): if not seen.has(key): last.erase(key)
	while signs.size() > LIMIT: signs.pop_front()
	if f.dungeon == null: _sync(signs, nearby)

## Integrate the weather windows and season boundaries that actually passed.
static func weather_wear(w: World, from: float, to: float) -> float:
	var at := from
	var wear := 0.0
	while at < to:
		var day := fposmod(at / 24.0 + w.s.get("born", 0.0), Country.YEAR)
		var next_season := at + (Country.YEAR / 4.0 - fmod(day, Country.YEAR / 4.0)) * 24.0
		var next_window := (floorf(at / 18.0) + 1.0) * 18.0
		var until := minf(to, minf(next_season, next_window))
		if until <= at: until = minf(to, at + 0.001)
		wear += (until - at) * [1.0, 1.8, 1.0, 3.0][w.logistics.weather_at((at + until) * 0.5)]
		at = until
	return wear

static func expired(w: World, q: Dictionary, now: float) -> bool:
	return now < q.h or now - q.h > KEEP_HOURS or weather_wear(w, q.h, now) > KEEP_HOURS

func _sample(key: String, pos: Vector2, now: float, kind: String, men: float, signs: Array, seen: Dictionary) -> void:
	seen[key] = true
	var previous: Dictionary = last.get(key, {})
	if previous.is_empty():
		last[key] = {"pos": pos, "h": now}
		return
	var distance: float = previous.pos.distance_to(pos)
	var elapsed: float = now - previous.h
	if elapsed < 0.0 or elapsed > 3.0 or distance > 250.0:
		last[key] = {"pos": pos, "h": now}
		return
	if distance < STEP: return
	last[key] = {"pos": pos, "h": now}
	if f.land.ground(pos.x, pos.y) < 1.0 or not f.land.river_at(pos, 1.0).is_empty() or f.land.bridge_height(pos) > -INF: return
	if f.world.s.setts.any(func(t): return t.pos.distance_squared_to(pos) < (World.radius(t) + 15.0) ** 2): return
	var seq: int = f.world.s.get("track_sequence", 0) + 1
	f.world.s["track_sequence"] = seq
	signs.append({"id": seq, "pos": pos, "dir": (pos - previous.pos).normalized(), "h": now, "kind": kind, "men": men, "source": key, "read": false})

func _sync(signs: Array, nearby: Vector2) -> void:
	var present := {}
	for q in signs:
		if q.pos.distance_squared_to(nearby) > 95.0 ** 2: continue
		present[q.id] = true
		if not nodes.has(q.id): nodes[q.id] = _make(q)
	for id in nodes.keys():
		if present.has(id): continue
		if is_instance_valid(nodes[id]): nodes[id].queue_free()
		nodes.erase(id)

func _make(q: Dictionary) -> MeshInstance3D:
	var b := MB.new()
	var anchor: Vector3 = f.at(q.pos)
	var side: Vector2 = q.dir.orthogonal()
	var shade := Color("#534a37")
	if q.kind == "wagon":
		for offset in [-0.85, 0.85]:
			for i in 4:
				var p: Vector2 = q.pos + side * offset + q.dir * (i * 0.55 - 0.8)
				var local: Vector3 = f.at(p, 0.025) - anchor
				b.box(local, Vector3(0.10, 0.02, 0.48), shade, Vector3(0, atan2(q.dir.x, q.dir.y), 0))
	else:
		for i in 7:
			var p: Vector2 = q.pos + side * (0.22 if i % 2 else -0.22) + q.dir * (i * 0.32 - 1.0)
			var local: Vector3 = f.at(p, 0.025) - anchor
			b.box(local, Vector3(0.14, 0.02, 0.25), shade, Vector3(0, atan2(q.dir.x, q.dir.y), 0))
	var n := b.node()
	n.position = anchor
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 75.0
	f.outdoors.add_child(n)
	return n

func spots() -> Array:
	var result := []
	var me: Vector2 = f.flat(f.player.position)
	for q in f.world.s.get("track_signs", []):
		if q.pos.distance_squared_to(me) > 16.0: continue
		if expired(f.world, q, f.world.s.hour): continue
		result.append({"pos": f.at(q.pos), "r": 3.5, "label": "Examine the tracks", "do": read.bind(q)})
	return result

func describe(q: Dictionary) -> String:
	var age: float = maxf(f.world.s.hour - q.h, 0.0)
	var when := "within the last few hours" if age < 6.0 else "earlier today" if age < 18.0 else "about a day ago" if age < 30.0 else "more than a day ago"
	var index := posmod(roundi(atan2(q.dir.x, -q.dir.y) / (PI / 4.0)), 8)
	var direction: String = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][index]
	var what := "Wagon wheels and hooves" if q.kind == "wagon" else "Many bootprints"
	var detail := ""
	var scouts: Array = G.hero.h.retinue.filter(func(m): return m.get("spec", "") == "scout" and not m.has("away"))
	if q.kind == "host" and (G.hero.minor_rank("trailcraft") >= 3 or not scouts.is_empty()):
		detail = " A small band." if q.men < 180.0 else " Several hundred passed." if q.men < 700.0 else " A large host passed."
	var reader := "%s, your scout, studies the ground. " % Company.full(scouts[0]) if not scouts.is_empty() else ""
	return "%s%s went %s, %s.%s" % [reader, what, direction, when, detail]

func read(q: Dictionary) -> void:
	G.say(describe(q), Color.KHAKI)
	if not q.read:
		q.read = true
		var lessons: Dictionary = G.hero.h.get_or_add("track_lessons", {})
		for source in lessons.keys():
			if f.world.s.hour - lessons[source] > KEEP_HOURS: lessons.erase(source)
		if f.world.s.hour >= lessons.get(q.source, -24.0) + 24.0:
			lessons[q.source] = f.world.s.hour
			G.hero.practice("trailcraft", 3)
