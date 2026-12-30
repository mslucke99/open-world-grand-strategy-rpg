class_name Roster extends RefCounted
## One soldier has stood every night for three hundred and ninety-eight years, and there were enough of them for four hundred. Since this year's thaw one is not
## enough, and whoever has them in charge is posting two. They stand where the land sleeps worst. world.s.roster = {left, posts: [{pos, n, who, home, real, met, how}], met: [n], ended}.
const FULL := 277            # the number on the tag of the first one you meet
const EACH := 2
const DUSK := 20.0
const NEAR := [260.0, 900.0]

static func words() -> Dictionary: return Content.file("sentries")
static func begin(w: World) -> void:
	if w.s.has("roster"): return
	w.s["roster"] = {"left": maxi(FULL - 1 - EACH * Almanac.days(w), 0), "posts": [], "met": []} # the first of them stood by himself, on the morning it all began
static func rec(w: World) -> Dictionary: return w.s.get("roster", {})
static func left(w: World) -> int: return rec(w).get("left", 0)
static func nights(w: World) -> int: return Tale.LAST + rec(w).get("more", 0) * 96 - Almanac.days(w) + 1 # to the end of the third year, tonight counted
static func more(w: World) -> void: # one more winter. She will find them from somewhere
	if not w.s.has("roster"): return
	rec(w)["more"] = rec(w).get("more", 0) + 1
	rec(w).left = maxi(left(w), 0) + 96 * EACH
	rec(w).erase("ended")
static func short(w: World) -> bool: return w.s.has("roster") and left(w) <= 0

static func tick(w: World) -> void: # once an hour
	if not Tale.on(w) or not w.s.has("roster"): return
	var h := fmod(w.s.hour, 24.0)
	if h >= DUSK and rec(w).get("night", -1) != Almanac.days(w) and left(w) > 0:
		rec(w)["night"] = Almanac.days(w)
		rec(w).posts = _post(w)

static func _post(w: World) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "night", Almanac.days(w)])
	var order := range(w.s.counties.size())
	order.sort_custom(func(a, b): return Sleep.of(w, a) + posmod(hash([a, Almanac.days(w)]), 100) * 0.0009 < Sleep.of(w, b) + posmod(hash([b, Almanac.days(w)]), 100) * 0.0009) # the worst sleepers, and among equals a different one every night
	var here: Vector2 = w.s.get("fire", w.s.setts[0].pos)
	var close: int = Sleep.county_at(w, here)
	var some := [order[0], order[mini(1, order.size() - 1)]]
	if not close in some and (order.find(close) < order.size() / 2 or r.randf() < 0.34): some[1] = close # the two of them have half the country each to walk to
	var out := []
	for i in mini(EACH, left(w)):
		var c: int = some[i]
		var at := _spot(w, c, r, here if c == close else Vector2.INF)
		if at.is_empty(): continue
		var who: int = r.randi() % words().people.size()
		if not out.is_empty() and who == out[0].who: who = (who + 1) % words().people.size()
		var real: Dictionary = w.nearest_sett(at.pos) if r.randf() < 0.45 else w.s.setts[r.randi() % w.s.setts.size()]
		var other: bool = r.randf() < 0.3
		out.append({"pos": at.pos, "kind": at.kind, "n": left(w) - i, "who": who, "real": real.id, "home": words().changed[r.randi() % words().changed.size()] if other else real.name, "other": other, "met": false, "how": ""})
	return out

static func _spot(w: World, county: int, r: RandomNumberGenerator, near: Vector2) -> Dictionary: # a rise, a ford, a crossroads: somewhere you would see somebody coming
	var o: Vector2 = near if near != Vector2.INF else w.s.setts[w.s.counties[county].seat].pos
	var best := {}
	var top := -INF
	var like: String = ["road", "water", "hill"][r.randi() % 3]
	for i in 36:
		var p: Vector2 = o + Vector2.from_angle(i * 0.71 + r.randf() * 0.4) * r.randf_range(NEAR[0], NEAR[1])
		if absf(p.x) > w.land.hx * 0.9 or absf(p.y) > w.land.hz * 0.9: continue
		var g := w.land.ground(p.x, p.y)
		if g < 1.0 or absf(w.land.ground(p.x + 6.0, p.y) - w.land.ground(p.x - 6.0, p.y)) + absf(w.land.ground(p.x, p.y + 6.0) - w.land.ground(p.x, p.y - 6.0)) > 4.2 or g - w.land.ground(o.x, o.y) > 34.0 or w.s.setts.any(func(t): return t.pos.distance_to(p) < World.radius(t) + 60.0): continue
		var kind := "road" if w.land.has_road(p.x, p.y) else "open"
		var stream := w.land.river_at(p, 26.0)
		if not stream.is_empty():
			if stream.distance < stream.width + 3.0: continue
			kind = "water"
		var round_ := (w.land.ground(p.x + 40.0, p.y) + w.land.ground(p.x - 40.0, p.y) + w.land.ground(p.x, p.y + 40.0) + w.land.ground(p.x, p.y - 40.0)) / 4.0
		if kind == "open" and g - round_ > 1.2: kind = "hill"
		var score: float = {"open": 0.0, "road": 2.0, "water": 2.0, "hill": 2.0}[kind] + (4.0 if kind == like else 0.0) + clampf(g - round_, -2.0, 4.0) * 0.4 + r.randf()
		if score > top:
			top = score
			best = {"pos": p, "kind": kind}
	return best

static func dawn(w: World) -> void: # they go off, and there is nobody after them
	if not w.s.has("roster"): return
	var q := rec(w)
	var last := Almanac.days(w) - 1
	if last < 0 or q.get("gone", -1) == last or q.has("ended"): return
	q["gone"] = last
	var stood: int = q.posts.filter(func(p): return p.how != "bed").size() if q.get("night", -1) == last else EACH # and if nobody was looking, they stood all the same
	q.left = maxi(q.left - stood, 0)
	for p in q.posts: if p.met:
		q.met.append(p.n)
		q["last"] = p
	q.posts = []
	if q.left <= 0 and not q.has("ended"):
		q["ended"] = w.s.hour
		Tale.mark(w, "short")

static func person(p: Dictionary) -> Dictionary: return words().people[p.who]
static func stands(w: World, p: Dictionary) -> String:
	return {"water": "Somebody is standing by the water. They are in mail of a sort that nobody makes, and they are looking at the other bank.", "hill": "Somebody is standing on the top of the rise, properly, as if it had been measured.",
		"road": "Somebody is standing beside the road. You would have said it was a post, until it moved its weight from the left to the right."}.get(p.kind, "Somebody is standing in the open, with nothing near them, looking at nothing.")
## What came of you and them: "no", "yes" (you stayed, after a fashion) or "bed" (you said all of it).
static func answer(w: World, p: Dictionary, how: String) -> void:
	if p.how == "bed" or p.how == how: return
	p.how = how
	var c := Sleep.county_at(w, p.pos)
	if how == "bed":
		Tale.rec(w).living = Tale.rec(w).get("living", 0) + 1
		Tale.mark(w, "relieved_one")
		Sleep.stir(w, c, 0.12)
	elif how == "yes": Sleep.stir(w, c, 0.04)
