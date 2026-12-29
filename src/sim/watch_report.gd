class_name WatchReport extends RefCounted
## A lookout reports a sighting. It never tracks the live target after sending the report.
const RANGE := [1050.0, 710.0, 385.0, 300.0]
const SHIFT := 8.0

static func can_see(w: World, post: Dictionary, target: Vector2, weather: int, night: bool) -> bool:
	var start: Vector2 = post.pos
	var distance := start.distance_to(target)
	if distance > w.far(RANGE[weather]) * (0.63 if night else 1.0): return false
	var eye := w.land.raw(start.x, start.y) + 6.8
	var banner := w.land.raw(target.x, target.y) + 2.3
	var steps := clampi(ceili(distance / 30.0), 2, 56)
	for i in range(1, steps):
		var along := float(i) / steps
		var p := start.lerp(target, along)
		if w.land.raw(p.x, p.y) > lerpf(eye, banner, along): return false
	return true

static func scan(w: World, post: Dictionary) -> int:
	var nation: int = post.owner
	if post.kind != "watch" or nation < 0 or post.until <= w.s.hour: return 0
	var weather := w.logistics.weather()
	var night := not World.daylight(w.s.hour)
	var sent: Dictionary = post.get_or_add("watch_sent", {})
	for id in sent.keys(): if w.army(id).is_empty(): sent.erase(id) # that host is no more
	var count := 0
	for a in w.s.armies:
		if a.get("patrol", false) or not w.at_war(nation, a.nation): continue
		if not can_see(w, post, a.pos, weather, night): continue
		count += 1
		var old: Dictionary = sent.get(a.id, {})
		if old.get("nation") == nation and w.s.hour < old.h + SHIFT and a.pos.distance_squared_to(old.pos) < w.far(90.0) ** 2: continue
		var snapshot := {"army": a.id, "nation": nation, "pos": a.pos, "h": w.s.hour, "from": post.pos,
			"men": maxi(10, roundi(a.men / 10.0) * 10), "watch": post.id}
		sent[a.id] = snapshot
		if nation == w.s.player_nation:
			var pending: Array = w.s.get_or_add("watch_reports", [])
			pending.append(snapshot)
	return count

static func tick(w: World, player: Vector2) -> void:
	for post in w.s.posts:
		if post.owner != w.s.player_nation or post.kind != "watch" or post.get("watch_next", 0.0) > w.s.hour: continue
		post["watch_next"] = w.s.hour + SHIFT
		scan(w, post)
	deliver(w, player)

static func deliver(w: World, player: Vector2) -> void:
	var pending: Array = w.s.get("watch_reports", [])
	for report in pending.duplicate():
		if report.h + 96.0 < w.s.hour:
			pending.erase(report)
		elif player != Vector2.INF and report.nation == w.s.player_nation and w.s.hour >= News.due(w, report.from, player, report.h):
			pending.erase(report)
			var army := w.army(report.army)
			if army.is_empty() or army.get("spot", {}).get("h", -1.0) >= report.h: continue
			army.known = true
			army["spot"] = {"pos": report.pos, "h": report.h, "men": report.men, "watch": report.watch}
