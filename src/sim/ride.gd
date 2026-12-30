class_name Ride extends RefCounted
## Twice a year everybody who lives on horseback goes past, and it takes four days. Nobody has ever managed to fight a battle in it. It goes from one side of the country to the
## other by the towns, north in the spring and south in the autumn. Where it is comes from the date, and is written down nowhere.
const FAR := 1500.0          # nobody begins anything this near to it

static func way(w: World) -> Array: # the towns it passes, south to north
	var q := Tale.rec(w)
	if not q.has("ride"):
		var some: Array = w.s.setts.filter(func(t): return absf(t.pos.y) < w.land.hz * 0.8)
		some.sort_custom(func(a, b): return a.pos.y > b.pos.y)
		var out := [some[0].id]
		var last: Dictionary = some[0]
		var fair: Vector2 = w.s.setts[People.stage(w).get("fair", some[0].id)].pos
		for t in some.slice(1): # as straight as roads allow, and past where you began
			var line := lerpf(some[0].pos.x, fair.x, smoothstep(some[0].pos.y, fair.y, t.pos.y))
			if last.pos.y - t.pos.y > w.far(700.0) and absf(t.pos.x - line) < w.far(1400.0) and t.pos.distance_to(last.pos) < w.far(3200.0):
				out.append(t.id)
				last = t
		q["ride"] = out
	return q.ride
static func on(w: World) -> String:
	return "" if not Tale.on(w) else "ride_north" if Almanac.today(w, "ride_north") else "ride_south" if Almanac.today(w, "ride_south") else ""
static func where(w: World) -> Vector2: # the middle of it, now
	var k := on(w)
	if k == "": return Vector2.INF
	var t := clampf((fmod(Story.now(w), 96.0) - Almanac.FEASTS[k][0]) / 4.0, 0.0, 0.999)
	var ids := way(w)
	if k == "ride_south": t = 1.0 - t
	var x := t * (ids.size() - 1)
	var i := mini(int(x), ids.size() - 2)
	if i < 0: return w.s.setts[ids[0]].pos
	var a: Dictionary = w.s.setts[ids[i]]
	var b: Dictionary = w.s.setts[ids[i + 1]]
	return a.pos.lerp(b.pos, x - i) + (b.pos - a.pos).orthogonal().normalized() * (World.radius(a) + 40.0) * sin((x - i) * PI + 0.4)
static func near(w: World, p: Vector2) -> bool: return on(w) != "" and where(w).distance_to(p) < w.far(FAR)
