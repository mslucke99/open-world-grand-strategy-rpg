class_name DelveCache extends RefCounted
## Stolen grain is tracked once at the source, then carried by the hero until it is delivered.
const WOOD := Color("#584032")

static func furnish(dungeon: Node3D, at: Vector3) -> void:
	var cache := MB.new()
	var timber := cache.surface(RegionalArt.material(RegionalArt.Surface.TIMBER, false))
	timber.box(at + Vector3(0, 0.15, -0.7), Vector3(3.5, 0.3, 1.5), WOOD)
	for x in [-1.53, 1.53]:
		timber.box(at + Vector3(x, 0.57, -0.7), Vector3(0.26, 0.66, 1.5), WOOD.lightened(0.10))
	var sacks := MB.new()
	if not dungeon.q.get("cache_taken", false):
		for i in 6:
			var bag := at + Vector3((i % 3 - 1) * 0.83, 0.46 + (0.37 if i > 2 else 0.0), -0.67 + (0.24 if i > 2 else -0.16))
			sacks.ball(bag, 0.42, Color("#b5a078").darkened(i * 0.025), 0.66, 8)
		var load := sacks.node()
		dungeon.add_child(load)
		var relief := {"pos": at + Vector3(2.0, 0, 1.4), "r": 2.6, "label": "Pack the stolen grain for a settlement"}
		var provisions := {"pos": at + Vector3(-2.0, 0, 1.4), "r": 2.6, "label": "Take the stolen grain for your company"}
		var spots := [relief, provisions]
		relief["do"] = _take.bind(dungeon, spots, load, true)
		provisions["do"] = _take.bind(dungeon, spots, load, false)
		dungeon.f.spots.append_array(spots)
	dungeon.add_child(cache.node())
	dungeon.props.append([at.x - 0.90, at.z - 0.7, 0.94])
	dungeon.props.append([at.x + 0.90, at.z - 0.7, 0.94])
	dungeon.lamp(at + Vector3(0, 2.8, -0.7), Color("#ffbf6e"), 7.0, 1.8, true)

static func _take(dungeon: Node3D, spots: Array, load: Node3D, relief: bool) -> void:
	if dungeon.q.get("cache_taken", false): return
	if relief and G.hero.h.has("recovered_grain"):
		G.say("You are already carrying a relief load. Deliver it first.", Color.KHAKI)
		return
	var left: int = dungeon.q.get("cache_food", 36 + 8 * dungeon.q.tier)
	var grain: int = G.hero.h.get("grain", 0)
	var amount := left if relief else mini(left, 60 - grain)
	if amount <= 0:
		G.say("Your saddlebags are full. You can still set the grain aside for relief.", Color.KHAKI)
		return
	dungeon.q["cache_food"] = left - amount
	if dungeon.q.cache_food == 0:
		dungeon.q["cache_taken"] = true
		for spot in spots: dungeon.f.spots.erase(spot)
		load.queue_free()
	if relief:
		G.hero.h["recovered_grain"] = {"site": dungeon.q.id, "name": dungeon.q.name, "food": amount, "credited": false}
		var near := G.world.nearest_sett(dungeon.q.pos, func(t): return t.owner == G.nation())
		G.say("%d sacks ready to deliver at a friendly town square%s." % [amount, ", nearest is " + near.name if not near.is_empty() else ""], Color.KHAKI)
	else:
		G.hero.h["grain"] = grain + amount
		G.say("You take %d sacks for your company." % amount, Color.KHAKI)
	Sfx.play("coin")

static func handover_spot(field: Node3D) -> Dictionary:
	var load: Dictionary = G.hero.h.get("recovered_grain", {})
	if load.is_empty() or field.player.dead: return {}
	var sett := G.world.nearest_sett(field.flat(field.player.position))
	if sett.is_empty() or sett.owner != G.nation() or not field.towns.has(sett.id): return {}
	if field.flat(field.player.position).distance_squared_to(sett.pos) >= 81.0: return {}
	return {"pos": field.at(sett.pos), "r": 9.0, "label": "Unload recovered grain at %s (%d sacks)" % [sett.name, ceili(load.food)],
		"do": _unload.bind(field, sett.id)}

static func _unload(field: Node3D, sid: int) -> void:
	var load: Dictionary = G.hero.h.get("recovered_grain", {})
	var town: Dictionary = G.world.s.setts[sid]
	if load.is_empty() or field.dungeon or field.live or field.in_danger or field.player.dead or town.owner != G.nation(): return
	if field.flat(field.player.position).distance_squared_to(town.pos) >= 81.0: return
	var amount := minf(load.food, maxf(Logistics.STORAGE[town.type] - town.food, 0.0))
	if amount < minf(load.food, 1.0):
		G.say("%s's stores are full. Your sacks stay with you." % town.name, Color.KHAKI)
		return
	town.food += amount
	load.food -= amount
	var influence := 0.0
	if not load.credited:
		load.credited = true
		influence = G.gain_influence(5.0)
	if load.food <= 0.001: G.hero.h.erase("recovered_grain")
	var report := "%s received %d sacks recovered from %s." % [town.name, roundi(amount), load.name]
	G.world.log_event("recovered_grain", report, {"to": town.owner, "sid": town.id, "site": load.site})
	G.say(report + (" +%.0f influence" % influence if influence > 0.0 else ""), Color.LIGHT_GREEN)
	Sfx.play("coin")
