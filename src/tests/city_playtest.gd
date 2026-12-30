extends RefCounted
## Every kind of work there is in the quarters of a town, done by a player who walks, runs and presses the button.
var p                         # the playtest node: wait(), shot()
var f
var cw: CityWork

func _init(node) -> void: p = node

func _use(like: String) -> bool: # press the button on a spot whose label begins so
	for s in cw.spots():
		if s.label.begins_with(like) and s.pos.distance_to(f.player.position) < s.r:
			s.do.call()
			return true
	return false

func _go(to: Callable, near := 2.0, sprint := false, most := 45.0, quiet := false) -> bool: # through the streets, as the bot walks
	var t := 0.0
	while t < most:
		var goal: Vector3 = to.call()
		var me: Vector3 = f.player.position
		if Vector2(goal.x - me.x, goal.z - me.z).length() < near:
			f.player.script_input = {"none": true}
			return true
		var v: Vector3 = f.waypoint(me, goal) - me
		f.player.yaw = atan2(-v.x, -v.z)
		f.player.script_input = {"none": true, "forward": true, "sprint": sprint}
		await p.wait(0.1)
		t += 0.1
	f.player.script_input = {"none": true}
	var me: Vector3 = f.player.position - cw.town._org
	if not quiet: print("  stuck at %s going to %s by %s" % [me.round(), (to.call() - cw.town._org).round(), (f.waypoint(f.player.position, to.call()) - cw.town._org).round()])
	return false

func _need(kind: String, hour: float) -> String: # wait until some quarter wants this
	var w: World = f.world
	for i in 400:
		w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 24.0 + hour
		for q in cw.town.plan.wards: if Quarters.need(w, cw.town.t.id, q.use).get("kind", "") == kind: return q.use
	return ""

func _choose(like: String) -> bool:
	for d in G.ui._deeds.list.call():
		if d.text.begins_with(like):
			assert(d.block == "", "%s: %s" % [d.text, d.block])
			d.do.call()
			return true
	return false

func run(seed_: int, only := "") -> void:
	G.new_game(seed_, 0, 1, "ranger", "Test")
	f = G.field
	cw = f.citywork
	var w: World = f.world
	for n in w.s.nations: n.think = INF
	for a in w.s.armies: w._idle(a, 90000.0)
	G.hero.h.gold = 900
	G.hero.h["grain"] = 60
	w.s.hour = 34.0
	var t: Dictionary = w.s.setts.filter(func(x): return x.owner == G.nation() and x.type == (1 if only == "bread" else 2))[0]
	f.place_player(t.pos + Vector2(3, 5))
	await p.wait(3.0)
	assert(cw.town != null and cw.folk.size() == cw.town.plan.wards.size(), "nobody speaks for some quarters")
	print("%s: %s" % [t.name, cw.town.plan.wards.map(func(x): return "%s (%s)" % [x.name, cw.folk[x.use].title])])
	for kind in ["bread", "quarrel", "parcel", "child", "fire", "thief"]:
		if only != "" and only != kind: continue
		if kind == "bread" and not cw.town.plan.wards.any(func(x): return "bread" in Quarters.NEEDS[x.use]): continue # nobody here is that poor, or that pious
		var t0: float = f.world.s.hour
		if kind == "fire":
			for i in 400:
				w.s.hour += 1.0
				if not Quarters.fire(w, t.id).is_empty(): break
			await p.wait(1.0)
			assert(cw.job.get("kind", "") == "fire", "no bells")
			var trips := 0
			while cw.job.get("kind", "") == "fire" and trips < 14:
				assert(await _go(func(): return cw.at(cw.town.plan.well), 3.6, true, 25.0), "cannot reach the well")
				assert(_use("Fill"))
				var there := await _go(func(): return cw.at(cw.job.door) if cw.job.has("door") else f.player.position, 4.5, true, 25.0)
				assert(there, "cannot reach the fire")
				if trips == 0:
					var back: Vector3 = (cw.at(cw.job.door) - cw.job.root.global_position).slide(Vector3.UP).normalized()
					var stood: Vector3 = f.player.position
					f.player.position = f.resolve(cw.at(cw.job.door) + back * 5.0, 0.5)
					await _look("fire", cw.job.root.global_position + Vector3.UP * 4.0)
					f.player.position = stood
				_use("Throw")
				await p.wait(0.2)
				if trips == 0: _use("Shout")
				trips += 1
			print("fire: %d buckets, quarter likes us %.0f" % [trips, t.quarters.values().map(func(q): return q.like).max()])
			assert(t.quarters.values().any(func(q): return q.like >= 25.0), "the fire was not put out")
			continue
		var use := _need(kind, 21.5 if kind == "thief" else 10.0)
		assert(use != "", "nobody ever wants " + kind)
		await p.wait(1.0)
		var before: float = Quarters.rec(t, use).like
		if kind == "thief":
			var c: Vector2 = cw.court(cw.ward(use))
			assert(await _go(func(): return cw.at(c), 9.0, true, 60.0), "cannot reach the court")
			var secs := 0.0
			var quiet := true
			while not G.ui.panel.visible and secs < 85.0:
				if cw.job.get("kind", "") != "thief": break
				await _go(func(): return cw.job.a.position if cw.job.has("a") and is_instance_valid(cw.job.a) else f.player.position, 1.9, true, 0.5, quiet)
				secs += 0.5
				if secs == 4.0: await p.shot("city-thief")
			print("thief: %s after %.0f s" % ["caught" if G.ui.panel.visible else "gone", secs])
			if G.ui.panel.visible:
				await p.wait(0.2)
				await p.shot("city-caught")
				assert(_choose("Take the sack back"))
				assert(Quarters.rec(t, use).like > before)
			continue
		assert(await _go(func(): return cw.folk[use].position, 2.4, true, 60.0), "cannot reach whoever speaks for " + use)
		assert(_use("Speak with"))
		await p.wait(0.2)
		await p.shot("city-" + kind)
		match kind:
			"bread": assert(_choose("Pay for supper"))
			"quarrel": assert(_choose(Quarters.QUARRELS[Quarters.need(w, t.id, use).seed / 7 % Quarters.QUARRELS.size()].say[1][0]))
			"parcel":
				assert(_choose("Take the parcel"))
				var goal: Vector3 = cw.job.spots.call()[0].pos
				var left: float = cw.job.left
				assert(await _go(func(): return goal, 2.4, false, 90.0), "cannot reach the door")
				print("parcel: %s with %.0f of %.0f s left" % [cw._state(), cw.job.get("left", -1.0), left])
				assert(cw._state() == "whole", "it broke at a walk")
				assert(_use("Hand over"))
			"child":
				assert(_choose("Go and look"))
				assert(await _go(func(): return cw.job.a.position, 2.2, true, 30.0), "cannot reach the child")
				assert(_use("Hold out"))
				await _look("led", cw.job.a.position + Vector3.UP)
				await _go(func(): return cw.at(cw.court(cw.ward(use))) if not cw.job.is_empty() else f.player.position, 1.5, false, 80.0)
				for i in 60:
					if cw.job.is_empty(): break
					await p.wait(0.1)
				assert(cw.job.is_empty(), "the child did not follow")
		G.ui.close()
		assert(Quarters.rec(t, use).like > before or kind == "quarrel", "nobody noticed: " + kind)
		assert(Quarters.need(w, t.id, use).is_empty(), "still wanted: " + kind)
		print("%s: %s thinks %.0f of us" % [kind, cw.ward(use).name, Quarters.rec(t, use).like])
	if only != "": return
	for use in Quarters.MODS: # every favour keeps its word
		if cw.ward(use).is_empty(): continue
		Quarters.like(w, t.id, use, 100.0)
		cw._favour(use)
	await p.wait(0.3)
	Quarters.dawn(w)
	assert(Quarters.rec(t, "merchants").owed > 5.0)
	G.hero.refresh(w)
	print("a friend of every quarter: ", DB.mods_text(Quarters.mods(w)))

func _look(nm: String, at_: Vector3) -> void:
	f.player.script_input = {"none": true}
	p.aim(at_)
	await p.wait(0.3)
	await p.shot("city-" + nm)
