class_name Founding extends RefCounted
## A hamlet of twelve houses that counts you as its own can be given a founding writ: a tradition, one building, a small garrison, and roads of its own.
## From then on it is a place like any other, to tax, feed, hold and lose. The hamlet stays in the list with `village` set, so that nothing that remembers it is lost.
## Whoever founds one has to rebuild the ground afterwards (World.restore): roads and level ground are part of the land.
const COST := 250
const DAYS := 3.0
const MEN := 60.0

static func ours(w: World, h: Dictionary) -> bool: return Hamlets.holder(w, h) == w.s.player_nation
static func made(w: World) -> Array: return w.s.setts.filter(func(t): return t.has("founded"))

## The places a road could be laid to without crossing another road, or somebody's yard. The nearest three.
static func roads(w: World, h: Dictionary) -> Array:
	var out := []
	var near: Array = w.s.setts.duplicate()
	near.sort_custom(func(a, b): return a.pos.distance_squared_to(h.pos) < b.pos.distance_squared_to(h.pos))
	for t in near.slice(0, 9):
		if out.size() >= 3: break
		if near.any(func(o): return o.id != t.id and _off(o.pos, h.pos, t.pos) < World.radius(o) + 60.0): continue
		if w.s.pois.any(func(q): return _off(q.pos, h.pos, t.pos) < 36.0) or w.s.hamlets.any(func(q): return q.id != h.id and not q.has("village") and _off(q.pos, h.pos, t.pos) < 50.0): continue
		if w.s.edges.any(func(e): return not t.id in e and Geometry2D.segment_intersects_segment(h.pos, t.pos, w.s.setts[e[0]].pos, w.s.setts[e[1]].pos) != null): continue
		if out.any(func(o): return absf((o.pos - h.pos).angle_to(t.pos - h.pos)) < 0.45): continue
		out.append(t)
	return out
static func _off(p: Vector2, a: Vector2, b: Vector2) -> float: return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)

static func block(w: World, h: Dictionary) -> String: # why not, or ""
	if not ours(w, h): return "Our realm does not hold this county"
	if h.right < Hamlets.HOME: return "They would want it from one of their own. You have not got hearthright here"
	if h.trouble != "": return "They have trouble enough for the moment"
	if w.s.setts.any(func(t): return t.pos.distance_to(h.pos) < World.radius(t) + World.RADII[0] + 90.0): return "It is too close to its neighbour to be anything but a suburb"
	if roads(w, h).is_empty(): return "No road could be laid here without crossing another"
	return ""

## The traditions somebody could be found to bring: the county's own, and those you know best yourself.
static func themes(w: World, h: Dictionary, skills: Dictionary) -> Array:
	var out := [w.s.counties[h.county].theme]
	var mine: Array = DB.SKILLS.duplicate()
	mine.sort_custom(func(a, b): return skills[a].lvl > skills[b].lvl)
	for k in mine: if out.size() < 4 and not k in out: out.append(k)
	return out

static func found(w: World, h: Dictionary, theme: String, site: int) -> Dictionary:
	var c: Dictionary = w.s.counties[h.county]
	var to := roads(w, h)
	var id: int = w.s.setts.size()
	var own := Hamlets.holder(w, h)
	var t := {"id": id, "name": h.name, "type": 0, "r": World.RADII[0], "pos": h.pos, "county": c.id, "province": w.s.setts[c.seat].province, "owner": own, "home": own,
		"theme": theme, "site": site, "seat": false, "garrison": MEN, "battle": -1, "visited": true, "trainer": {"name": w.person(), "skill": theme, "cap": 30},
		"merchant": w.person(), "keeper": w.person(), "reeve": "%s %s" % [h.face, w.person().get_slice(" ", 1)], "refugees": 0.0, "mood": 0.9, "founded": w.s.hour}
	w.s.get_or_add("first_roads", w.s.edges.size()) # the rivers were chosen by the roads there were then
	w.s.setts.append(t)
	c.setts.append(id)
	for o in to: w.s.edges.append([o.id, id])
	w._link()
	h["village"] = id
	h.empty = INF # nobody lives in the hamlet any more: they live in the village
	w.s.version += 1
	w.log_event("founded", "%s has a founding writ, a palisade and a road to %s. It is a village now, and it is on everybody's map." % [t.name, to[0].name], {"sid": id, "hamlet": h.id})
	return t
