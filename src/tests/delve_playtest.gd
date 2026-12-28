extends RefCounted

static func run(test: Node) -> void:
	var fixed: bool = test.case == "route"
	G.new_game(G.ROUTE_SEED if fixed else 77, G.route_nation() if fixed else 1, 1, "ranger", "Tester", fixed)
	var field := G.field
	var world := G.world
	for nation in world.s.nations: nation.think = INF
	_check_plans()
	for kind in ["barrow", "cave", "ruin"]:
		var site: Dictionary = world.s.pois.filter(func(p): return p.kind == kind and p.cleared < 0.0)[0]
		field.place_player(site.pos + Vector2(0, 7))
		field.enter_dungeon(site)
		var dungeon: Dungeon = field.dungeon
		assert(is_instance_valid(dungeon.boss) and not dungeon.boss.dead)
		if kind == "barrow":
			for label in ["Say the names", "Read the keeper", "Read the roll", "Say the names"]:
				var rite: Dictionary = field.spots.filter(func(s): return s.label.begins_with(label))[0]
				field.player.position = rite.pos
				var choice: Dictionary = field.interact_spot()
				assert(choice == rite)
				choice["do"].call()
			assert(site.quieted and site.cleared >= 0.0)
			assert(field.actors.all(func(a): return a.side != Actor.MONSTER))
		if kind != "ruin":
			field.leave_dungeon()
			continue
		var spot: Dictionary = field.spots.filter(func(s): return s.label.begins_with("Pack the stolen"))[0]
		field.player.position = spot.pos
		var store: Vector2i = dungeon.rooms_[4].get_center()
		var view: Vector3 = spot.pos.direction_to(dungeon._c(store.x, store.y))
		field.player.yaw = atan2(-view.x, -view.z)
		for foe in field.actors:
			if foe != field.player: foe.calm = true
		await test.shot("bandit-stores")
		var action: Dictionary = field.interact_spot()
		assert(action == spot)
		action["do"].call()
		assert(site.cache_taken and G.hero.h.recovered_grain.food == 36 + site.tier * 8)
		assert(not dungeon.boss.dead and site.cleared < 0.0)
		field.leave_dungeon()
		field.enter_dungeon(site)
		assert(field.spots.all(func(s): return not s.label.contains("stolen grain")))
		field.leave_dungeon()
		assert(G.save_game())
		assert(G.load_game())
		world = G.world
		field = G.field
		assert(world.s.pois[site.id].cache_taken)
		var town: Dictionary = world.s.setts[world.s.regional_route.market] if fixed else world.nearest_sett(site.pos, func(t): return t.owner == G.nation())
		field.place_player(town.pos + Vector2(4, 0))
		field.in_danger = false
		var amount: float = G.hero.h.recovered_grain.food
		var influence: float = G.hero.h.influence
		var capacity: float = Logistics.STORAGE[town.type]
		var enemy: Dictionary = world.s.armies.filter(func(a): return world.at_war(a.nation, town.owner) and not a.get("patrol", false))[0]
		enemy.state = "siege"
		enemy.target = town.id
		assert(not world.besiegers(town.id).is_empty())
		town.food = capacity - 6.0
		var handover: Dictionary = field.interact_spot()
		assert(handover.get("label", "").begins_with("Unload recovered grain"))
		handover["do"].call()
		assert(is_equal_approx(town.food, capacity) and is_equal_approx(G.hero.h.recovered_grain.food, amount - 6.0))
		var earned: float = G.hero.h.influence - influence
		assert(earned > 0.0)
		handover["do"].call()
		assert(is_equal_approx(G.hero.h.recovered_grain.food, amount - 6.0))
		town.food = 10.0
		handover["do"].call()
		assert(not G.hero.h.has("recovered_grain") and is_equal_approx(town.food, amount + 4.0))
		assert(is_equal_approx(G.hero.h.influence, influence + earned))
		print("DELVE PASS seed %d: %.0f sacks reached %s during a siege, keep captain still alive" % [world.s.seed, amount, town.name])

static func _check_plans() -> void:
	for kind in DelvePlan.PLANS:
		for seed in 64:
			var plan := DelvePlan.new(kind, seed, seed % 4)
			var grid := AStarGrid2D.new()
			grid.region = Rect2i(0, 0, DelvePlan.SIZE, DelvePlan.SIZE)
			grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
			grid.update()
			for z in DelvePlan.SIZE:
				for x in DelvePlan.SIZE:
					if not plan.cells[z * DelvePlan.SIZE + x]: grid.set_point_solid(Vector2i(x, z))
			var start := plan.rooms[0].get_center()
			for room in plan.rooms:
				assert(not grid.get_id_path(start, room.get_center()).is_empty(), "%s seed %d room %s" % [kind, seed, room])
			grid.fill_solid_region(plan.rooms[1], true)
			if kind == "ruin":
				assert(not grid.get_id_path(start, plan.rooms[4].get_center()).is_empty())
			else:
				# Both branches of a cave or barrow join after the first public chamber.
				grid.fill_solid_region(plan.rooms[1], false)
				grid.fill_solid_region(plan.rooms[2], true)
				var branch: Vector2i = plan.rooms[3].get_center()
				assert(not grid.get_id_path(start, branch).is_empty())
	print("192 delve layouts checked")
