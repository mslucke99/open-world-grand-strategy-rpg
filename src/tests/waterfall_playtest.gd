extends RefCounted

static func run(test: Node) -> void:
	var seed := int(test.case) if str(test.case).is_valid_int() else 77
	G.new_game(seed, 0, 1, "ranger", "Tester")
	var f := G.field
	var w := G.world
	for nation in w.s.nations: nation.think = INF
	for army in w.s.armies: w._idle(army, 500.0)
	assert(not f.waterfalls.drops.is_empty())
	var best := 0
	for i in f.waterfalls.drops.size():
		if f.waterfalls.drops[i].fall > f.waterfalls.drops[best].fall: best = i
	var q: Dictionary = f.waterfalls.drops[best]
	assert(f.waterfalls.nearest(q.pos, 10.0) == q)
	for river in w.land.rivers:
		for i: int in river.points.size() - 1:
			for step: int in Land.WATER_STEPS:
				var fraction := (step + 0.5) / Land.WATER_STEPS
				var at: Vector2 = river.points[i].lerp(river.points[i + 1], fraction)
				var index := i * Land.WATER_STEPS + step
				var level: float = lerpf(river.profile[index], river.profile[index + 1], 0.5)
				var stream: Dictionary = w.land.river_at(at)
				assert(absf(level - stream.level) < 0.02)
				assert(river.profile[index] >= river.profile[index + 1])
	var downstream: Vector2 = f.land.stream_dir(q.pos)
	var bank: Vector2 = q.pos + q.across * (q.width + 12.0) + downstream * 26.0
	f.place_player(bank)
	var heading: Vector2 = bank.direction_to(q.pos)
	f.player.yaw = atan2(-heading.x, -heading.y)
	f.player.pitch = -0.15
	await test.wait(1.5)
	if DisplayServer.get_name() != "headless":
		assert(f.waterfalls.active.has(best))
		var spray: GPUParticles3D = f.waterfalls.active[best]
		assert(spray.emitting)
		var before: float = spray.position.y
		var old_water: float = w.s.water[q.river]
		w.s.water[q.river] = 0.7
		f.waterfalls.wait = 0.0
		f.waterfalls.tick(0.1)
		assert(is_equal_approx(spray.position.y, before + (0.7 - old_water) * Land.RISE))
		if test.out != "":
			var eye := Camera3D.new()
			eye.fov = 60.0
			f.add_child(eye)
			eye.position = f.scene(bank, maxf(f.at(bank).y + 2.0, q.height + 12.0))
			eye.look_at(f.scene(q.pos - downstream * 5.0, q.height + q.fall * 0.25))
			eye.make_current()
			await test.wait(1.0)
			await test.shot("waterfall")
			eye.queue_free()
		w.s.hour = 88.0 * 24.0 + 12.0
		f.waterfalls.wait = 0.0
		f.waterfalls.tick(0.1)
		assert(f.waterfalls.active.is_empty())
	print("waterfall ok: seed %d, %d drops, shared surface profile, spray, flood height and winter ice" % [seed, f.waterfalls.drops.size()])
