class_name Post extends RefCounted
## Everything that is on the road in somebody's pocket. Every message has a sender, a road and a time: news, reports from a lookout, letters to a host, votes and writs, and
## the orders in an enemy's satchel. How a rider rides, how far it is, and what may happen on the way are here, and nowhere else.
const RIDER := 4.5           # times the pace of a marching host: a rider who changes horses
const ALONE := 3.0           # and one who has to find somebody

# ---------------------------------------------------------------- the time
static func pace(w: World) -> float: return INF if w.s.diff == 0 else World.SPEED * w.pace() * RIDER
static func due(w: World, at: Vector2, to: Vector2, h := -1.0) -> float: # the hour that it gets there. On Story word is everywhere at once
	return (h if h >= 0.0 else w.s.hour) + (0.0 if w.s.diff == 0 else at.distance_to(to) / pace(w))
static func ride(w: World, from: Vector2, to: Vector2) -> float: return 1.0 + from.distance_to(to) / (World.SPEED * ALONE * w.pace()) # hours, and one to find out which tent
static func risk(w: World, from: Vector2, to: Vector2, nat: int) -> float: # what a rider has to pass: 0 to 0.7
	var n: int = w.s.armies.filter(func(o): return w.at_war(o.nation, nat) and Geometry2D.get_closest_point_to_segment(o.pos, from, to).distance_to(o.pos) < w.far(240.0)).size()
	return minf(0.03 + 0.17 * n, 0.7)

# ---------------------------------------------------------------- the road
static func road(w: World, from: int, to: int, nat: int) -> PackedVector2Array: # bends and all
	var out := PackedVector2Array()
	for id in w.path_to(from, to, nat):
		var x: Dictionary = w.s.setts[mini(from, id)]
		var y: Dictionary = w.s.setts[maxi(from, id)]
		for k in 13:
			var p := Land.road_point(x.pos, y.pos, (k if from < id else 12 - k) / 12.0)
			if out.is_empty() or out[-1].distance_to(p) > 1.0: out.append(p)
		from = id
	return out
static func length(line: PackedVector2Array) -> float:
	var n := 0.0
	for i in range(1, line.size()): n += line[i].distance_to(line[i - 1])
	return n
static func along(line: PackedVector2Array, far_: float) -> Vector2:
	for i in range(1, line.size()):
		var d := line[i].distance_to(line[i - 1])
		if far_ <= d: return line[i - 1].lerp(line[i], far_ / maxf(d, 0.01))
		far_ -= d
	return line[-1]

# ---------------------------------------------------------------- what you have sent, and have not heard about
## [{to, what, due, late}]. You are told when a rider ought to be there. You are not told that he has been caught: nobody could tell you that.
static func sent(w: World) -> Array:
	var out := []
	for a in w.s.armies:
		if a.nation != w.s.player_nation or not a.has("letter") or a.letter.has("got") or a.letter.has("feint"): continue
		out.append({"to": "%s, with the %s" % [a.commander, a.name], "what": "to %s %s" % [a.letter.task, w.s.setts[a.letter.sid].name], "due": a.letter.due, "host": a.id})
	for m in Chamber.docket(w, w.s.player_nation): if m.get("mine", {}).get("due", 0.0) > w.s.hour: out.append({"to": "the council", "what": "how you vote", "due": m.mine.due})
	for o in w.s.get("writs", []):
		if o.state == "riding" and o.by == "seal": out.append({"to": "whoever keeps the stores" if o.kind == "grain" else "a captain", "what": "a writ under your seal", "due": o.due})
	for q in out: q["late"] = w.s.hour > q.due + 1.0
	out.sort_custom(func(a, b): return a.due < b.due)
	return out
