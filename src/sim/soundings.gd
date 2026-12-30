class_name Soundings extends RefCounted
## The Matter of the Small Hours, and the stair that it is on. The stair stands somewhere along the coast of the far shore, wherever there was room for it: thirty-six flights
## beside six seas, one above the next, and the Courts at the top. The place is the far world's (w.s.stairs = {pos, dir}); how far the matter has got is written in the tale
## of the home world, as tale.far = {step, from}, because that is where it matters.
const FLIGHTS := 36
const STEPS := 9
const TREAD := 0.36
const UP := 0.16
const FLIGHT := 6.2                      # how far along it one flight takes you, with its landing
const RISE := UP * STEPS
const FOOT := 1.4                        # the quay
const LONG := FLIGHT * FLIGHTS
const TOP := FOOT + RISE * FLIGHTS
const SEAS := 6                          # and the real one at the bottom makes seven
const SEA := LONG / SEAS
const BANK := 10.0                       # from the middle of the stair to the edge of the water
const FAR := 104.0                       # and to the other side of it
const DEEP := 60.0                       # how far back the top goes
const ORDER := ["nets", "early", "qeb", "sit1", "sit2", "sit3", "sit4", "address", "tenth", "home"]

# ---------------------------------------------------------------- the ground. u: along the stair and up, v: to the right of it
static func to(s: Dictionary, p: Vector2) -> Vector2:
	var d: Vector2 = p - s.pos
	return Vector2(d.dot(s.dir), d.dot(right(s)))
static func right(s: Dictionary) -> Vector2: return Vector2(-s.dir.y, s.dir.x)
static func from(s: Dictionary, u: float, v: float) -> Vector2: return s.pos + s.dir * u + right(s) * v
static func stair(u: float) -> float: # the step that is under your feet
	if u <= 0.0: return FOOT
	if u >= LONG: return TOP
	var i := floorf(u / FLIGHT)
	return FOOT + i * RISE + minf(floorf((u - i * FLIGHT) / TREAD) + 1.0, STEPS) * UP
static func level(k: int) -> float: return 0.0 if k < 0 else FOOT + minf(k, SEAS) * RISE * FLIGHTS / SEAS + 2.2 # of each of the seas. After the last comes the lake behind the gate
static func sea(u: float) -> int: return clampi(floori(u / SEA), -1, SEAS)
static func ground(q: Vector2, was: float) -> float: # what the ground is here, instead of what it was
	var u := q.x
	var v := q.y
	var out_ := maxf(maxf(-64.0 - u, u - LONG - DEEP) / 90.0, maxf(-FAR - 22.0 - v, v - 46.0) / 80.0)
	if out_ >= 1.0: return was
	var h := FOOT + clampf(u, 0.0, LONG) * RISE / FLIGHT - 1.5 # under the stair, and the houses along it
	if u < -7.0 and v < 34.0: h = -5.0 # the harbour
	elif v < -BANK and u < LONG + DEEP - 14.0:
		h = level(sea(u - 6.0)) - 2.0
		if u < 6.0: h = -5.0 if u < 0.0 else 0.8
		if v < -FAR: h = level(sea(u)) + 1.6
	elif u >= LONG: h = TOP - 0.35
	if v > 20.0 and u > 0.0: h += (v - 20.0) * 0.10
	return lerpf(h, was, smoothstep(0.0, 1.0, maxf(out_, 0.0)))
static func near(s: Dictionary, p: Vector2) -> bool: # is this any of it
	var q := to(s, p)
	return q.x > -30.0 and q.x < LONG + DEEP + 8.0 and q.y > -FAR - 16.0 and q.y < 44.0
static func deck(s: Dictionary, p: Vector2) -> float: # what is built to be walked on
	var q := to(s, p)
	if q.x >= LONG and q.x < LONG + 42.0 and q.y > -9.0 and q.y < 36.0: return TOP
	if q.x > -8.0 and q.x <= 0.0 and q.y > -9.0 and q.y < 24.0: return FOOT
	if q.x > 0.0 and q.x < LONG and absf(q.y) < 3.2: return stair(q.x)
	if q.x > -34.0 and q.x <= -8.0 and absf(q.y - 6.0) < 1.9: return FOOT # the jetty
	return -INF
static func wet(s: Dictionary, p: Vector2) -> bool:
	var q := to(s, p)
	return q.x > 0.0 and q.x < LONG + DEEP - 20.0 and q.y < -BANK and q.y > -FAR

## Somewhere on the coast with the sea in front of it, and nothing in the way.
static func find(w: World) -> Dictionary:
	var ports: Array = Shore.harbours(w)
	if ports.is_empty(): return {}
	for room: float in [1.0, 0.72, 0.5, 0.36, 0.0]: # as far from everything as may be, and then a little less so
		for port in ports.slice(0, 4 if room > 0.6 else 99):
			var o: Vector2 = port.pos
			for i in range(1, 900 if room > 0.6 else 1600):
				var p := o + Vector2.from_angle(i * 2.399) * sqrt(i) * 62.0
				if absf(p.x) > w.land.hx - 300.0 or absf(p.y) > w.land.hz - 300.0: continue
				var g := w.land.raw(p.x, p.y)
				if g < -1.5 or g > 2.5: continue
				for k in 16:
					var s := {"pos": p, "dir": Vector2.from_angle(TAU * k / 16.0)}
					if _fits(w, s, room): return s
	return {}
static func _fits(w: World, s: Dictionary, room: float) -> bool:
	for v: float in [-90.0, -45.0, 0.0, 30.0]:
		for u: float in [-50.0, -110.0, -190.0]:
			var a := from(s, u, v)
			if w.land.raw(a.x, a.y) > (-0.5 if u > -60.0 else -2.0) * minf(room + 0.3, 1.0): return false
		for u: float in [50.0, 130.0, 210.0]:
			var a := from(s, u, v)
			if w.land.raw(a.x, a.y) < 0.8 * room: return false
	var mid := from(s, 110.0, -30.0)
	for t in w.s.setts: if t.pos.distance_to(mid) < World.radius(t) + maxf(330.0 * room, 190.0): return false
	for p in w.s.pois: if near(s, p.pos) or p.pos.distance_to(mid) < 170.0: return false
	for u in range(-60, 340, 40): for v in range(-150, 90, 40):
		if not w.land.river_at(from(s, u, v), 14.0 * room).is_empty(): return false
	for e in w.s.edges:
		var a: Vector2 = w.s.setts[e[0]].pos
		var b: Vector2 = w.s.setts[e[1]].pos
		if Geometry2D.get_closest_point_to_segment(mid, a, b).distance_to(mid) > 420.0 + a.distance_to(b) * 0.1: continue
		for i in 65: if Land.road_point(a, b, i / 64.0).distance_to(mid) < maxf(200.0 * room, 160.0): return false
	return true
static func lay(w: World) -> Dictionary: # it has always been there. This only finds out where
	if not Shore.here(w): return {}
	if not w.s.has("stairs"):
		w.s["stairs"] = find(w)
		if w.land.built(): w.land.bake(w)
	return w.s.stairs

# ---------------------------------------------------------------- the matter
static func tale(w: World) -> World: return w.far_world if Shore.here(w) and w.far_world != null else w # the world that the story is told in, wherever you stand
static func rec(h: World) -> Dictionary: return Tale.rec(h).get_or_add("far", {})
static func on(w: World) -> bool: return Shore.here(w) and w.far_world != null and Tale.on(w.far_world) and not w.s.get("stairs", {}).is_empty()
static func ready(h: World) -> bool: return Book.open(h) # you have the other half in your coat
static func step(w: World) -> String:
	var h := tale(w)
	if not Tale.did(h, "far_knew"): return "nets"
	var now_: String = rec(h).get("step", "early")
	return "qeb" if now_ == "early" and ready(h) else now_
static func go(h: World, to_: String, wait := 0.0) -> void:
	rec(h)["step"] = to_
	rec(h)["from"] = h.s.hour + wait
static func tomorrow(h: World) -> float: # how long until ten in the morning, and not this morning
	var left := fposmod(9.75 - fmod(h.s.hour, 24.0), 24.0)
	return left if left > 5.0 else left + 24.0
static func open(w: World) -> bool: # is there anybody there just now
	var h := tale(w)
	var s := step(w)
	var hour := fmod(h.s.hour, 24.0)
	if s in ["sit1", "sit2", "sit3", "sit4"]: return h.s.hour >= rec(h).get("from", 0.0) and hour >= 8.0 and hour < 19.0
	if s in ["qeb", "early"]: return hour >= 5.5 and hour < 20.5
	if s == "tenth": return hour >= 20.0 or hour < 4.0
	return true
static func at(w: World) -> Vector2: # where whatever comes next is
	var s: Dictionary = w.s.stairs
	match step(w):
		"nets", "home": return from(s, -4.0, 6.0)
		"early", "qeb", "address": return from(s, LONG + 9.0, 1.0)
		"tenth": return from(s, -1.0, 0.0)
	return from(s, LONG + 25.0, 14.0)
static func says(w: World) -> String: # for the journal, while you are over there
	var h := tale(w)
	match step(w):
		"nets": return "You are at the bottom of the big stairs. There is a girl on the quay, minding some nets."
		"early": return "Somebody at the top of the stairs would need to see the other half of it. You would know it if you had it."
		"qeb": return "The Courts of Soundings are at the top of the stairs. You take a number."
		"sit1", "sit2", "sit3", "sit4":
			var n: String = {"sit1": "first", "sit2": "second", "sit3": "third", "sit4": "last"}[step(w)]
			return "The %s sitting is %s, at the top of the stairs." % [n, "now" if open(w) else "tomorrow, at ten"]
		"address": return "Qeb would like a word, at his desk. It is about the other box."
		"tenth": return "Somebody ought to go down with the letters, after they shut. It is how %s went, every year. The foot of the stairs, after dark." % Story.names(h).went
		"home": return "Eyvind is at the quay. There is a tide."
	return ""

## What has come of it, once you are home: who is on their way.
static func sails(h: World) -> String:
	for k in ["names", "loan", "back", "run"]: if Tale.did(h, "went_" + k): return k
	return ""
