extends Node
## Session: owns the world, the hero, the clock, saving, and every action that links the two layers.
signal toast(text: String, color: Color)

const SAVE_FORMAT := 2      # saves of the first draft (1) stay with that version, under their own names
const ROUTE_SEED := 4242
const ROUTE_MARKET := 56
const ROUTE_VILLAGE := 130
var SAVE := ""               # the playthrough: where its automatic save is. See Saves
var last_kind := "auto"      # which of its saves was made or opened last
const CAMP_HOURS := 2.0
const TRAVEL := 230.0        # metres per hour when travelling by map, on the small map
var world: World
var hero: Hero
var field: Node3D
var ui: CanvasLayer
var root: Node
var rng := RandomNumberGenerator.new()
var _ver := -1

func boot(r: Node) -> void:
	root = r
	rng.randomize()
	if not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--play")): Saves.bring_over()
	Sfx.setup(self)
	Prefs.setup()
	ui = load("res://src/ui/ui.gd").new()
	root.add_child(ui)

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play"):
			var p: Node = load("res://src/tests/playtest.gd").new()
			p.mode = a.get_slice("=", 1)
			add_child(p)
			return
	ui.show_title()

func new_game(seed_: int, nation: int, diff: int, bg: String, nm: String, regional_route := false, size := 0, start := "", realms := 0) -> void: # start: "" in the war, "fair", "breach", or "any" to let the world choose
	if start == "any": start = ["", "fair", "breach", "dispatch"][posmod(hash([seed_, "origin"]), 4)] # not the roll that hides its Destinies
	var at_fair := start in ["fair", "ford"]
	if start == "ford": World.begin_at = 5.1 # before it is light
	world = World.create(seed_, nation, diff, not at_fair, realms if realms > 0 else World.realms_of(size), size)
	World.begin_at = 8.0
	hero = Hero.create(bg, nm, rng)
	hero.h["pos"] = null
	if start == "ford":
		var a := People.stage(world)
		world.land.bake(world)
		var ford := Ford.find(world)
		if not a.has("none") and not ford.is_empty():
			world.s.player_nation = world.s.setts[a.fair].owner # until noon you are the guest of whoever holds the town
			Fair.peace(world, a.fair)
			world.s.fair.merge({"story": true, "foe": world.s.setts[a.wall].owner, "bell": 12.0}, true)
			world.s["ford"] = ford
			world.s["sky"] = {"is": 2, "until": 8.4}
			_begin()
			field.place_player(ford.mid - ford.dir * (ford.half + 27.0))
			field.player.yaw = atan2(-ford.dir.x, -ford.dir.y)
			field.player.rotation.y = field.player.yaw
			field.player.set_mounted(true)
			Prelude.play(ui)
			save_game()
			return
	if at_fair: # the last day of peace. Nobody has your pledge yet
		var fair := Fair.peace(world)
		_begin()
		field.place_player(fair.pos + Vector2(0, 7))
		say("%s, at %s. %s The treaty is renewed this afternoon." % [Fair.KINDS[world.s.fair.kind].name.capitalize(), fair.name, Fair.KINDS[world.s.fair.kind].why], Color.GOLD)
		say("The stalls are outside the gate that faces the %s  [M]" % world.nation(world.s.fair.foe).name, Color.WHEAT)
		save_game()
		return
	if start == "breach":
		var q := Breach.begin(world)
		if not q.is_empty():
			_begin()
			field.place_player(q.at)
			var toward: Vector2 = q.at.direction_to(world.s.setts[q.sid].pos)
			field.player.yaw = atan2(-toward.x, -toward.y)
			say("%s, from the terrace. You have worked this hill since spring. This morning there is an army in front of it." % world.s.setts[q.sid].name, Color.GOLD)
			say("Two people by the fire know more than you do  [E]", Color.WHEAT)
			save_game()
			return
	if start == "dispatch":
		var q := Dispatch.begin(world, bg, nm)
		if not q.is_empty():
			hero.h = _marshal(q.marshal)
			_begin()
			field.place_player(q.at + (world.s.setts[q.sid].pos - q.at).normalized() * 8.0 + (world.s.setts[q.sid].pos - q.at).normalized().orthogonal() * 6.5) # with the fire at your left hand
			var toward: Vector2 = q.at.direction_to(world.s.setts[q.sid].pos)
			field.player.yaw = atan2(-toward.x, -toward.y)
			say("The beacon above %s. You are %s, Marshal of the %s, and you have been awake for two days." % [world.s.setts[q.sid].name, q.marshal, world.nation(nation).name], Color.GOLD)
			say("There is an army on the road below, and one horse. The strongbox is behind you  [E]", Color.WHEAT)
			save_game()
			return
	if regional_route:
		var route := market_route(world)
		if not route.is_empty():
			world.s["regional_route"] = route
			var town: Dictionary = world.s.setts[route.market]
			var toward: Vector2 = town.pos.direction_to(route.crossing)
			_begin()
			field.place_player(town.pos + toward * 8.0)
			field.player.yaw = atan2(-toward.x, -toward.y)
			say("Follow the road to the bridge watch. [M] shows the route.", Color.GOLD)
			save_game()
			return
	_begin()
	# Start in a friendly town near the front, close enough to matter within minutes.
	var best := {}
	var bs := INF
	for t in world.s.setts:
		if t.owner != nation or t.battle >= 0 or t.type == 0: continue
		var foe := world.nearest_sett(t.pos, func(x): return world.at_war(x.owner, nation))
		var d: float = absf(foe.pos.distance_to(t.pos) - world.far(750.0))
		if d < bs:
			bs = d
			best = t
	var spot: Vector2 = best.pos + Vector2(0, 7)
	field.place_player(spot)
	save_game()

static func market_route(w: World) -> Dictionary: # the road from the market up to the highland village
	var edge := Vector2i(ROUTE_MARKET, ROUTE_VILLAGE)
	for bridge in w.land.bridges:
		if bridge.edge != edge and bridge.edge != Vector2i(edge.y, edge.x): continue
		return {"market": edge.x, "village": edge.y, "crossing": bridge.pos, "stage": 0}
	return {}

func start_regional_route() -> void:
	SAVE = Saves.fresh()
	new_game(ROUTE_SEED, route_nation(), 1, "ranger", "Rowan", true)

## Rowan has pledged to whichever realm holds the market at the start of the road.
static func route_nation() -> int: return World.create(ROUTE_SEED, 0, 1, false).s.setts[ROUTE_MARKET].owner

func route_waypoint() -> Dictionary:
	var route: Dictionary = world.s.get("regional_route", {})
	if route.is_empty() or route.stage >= 2: return {}
	if route.stage == 0: return {"name": "Bridge watch", "pos": route.crossing}
	var village: Dictionary = world.s.setts[route.village]
	return {"name": village.name, "pos": village.pos}

func _visit_route(here: Vector2) -> void:
	var route: Dictionary = world.s.get("regional_route", {})
	if route.is_empty(): return
	if route.stage == 0 and here.distance_squared_to(route.crossing) <= 5.0 * 5.0:
		route.stage = 1
		say("Bridge watch reached. Follow the road uphill to %s." % world.s.setts[route.village].name, Color.GOLD)
	elif route.stage == 1 and here.distance_squared_to(world.s.setts[route.village].pos) <= 23.0 * 23.0:
		route.stage = 2
		say("You reached %s from the lowland market." % world.s.setts[route.village].name, Color.GOLD)

func _begin() -> void:
	_unsaved = 0.0
	world.event.connect(_on_event)
	hero.skill_up.connect(func(k, l):
		say("%s rises to %d" % [DB.SKILL_NAMES[k], l], DB.COLORS[k])
		if l in Perks.LEVELS: say("A perk awaits in %s  [C]" % DB.SKILL_NAMES[k], Color.GOLD)
		Sfx.play("level"))
	hero.minor_skill_up.connect(func(k, rank):
		say("%s reaches rank %d  [C]" % [Hero.MINOR_SKILLS[k], rank], Color.LIGHT_GREEN))
	hero.level_up.connect(func(l):
		say("You reach level %d. +2 attribute points  [C]" % l, Color.GOLD)
		hero.hp = minf(hero.hp + hero.st("max_hp") * (0.2 if field and field.live else 1.0), hero.st("max_hp"))) # no free recovery mid-battle
	_ver = world.s.version
	hero.refresh(world)
	hero.hp = hero.h.get("hp", hero.st("max_hp"))
	hero.mp = hero.h.get("mp", hero.st("max_mp"))
	hero.sp = hero.st("max_sp")
	if not world.land.built(): world.land.bake(world)
	field = load("res://src/world3d/field.gd").new()
	root.add_child(field)
	ui.start_play()

func say(text: String, color := Color.WHITE) -> void: toast.emit(text.replace("*", ""), color) # nobody leans on a word in the corner of the screen

var digest := Digest.new()
func worth(kind: String, data: Dictionary) -> bool: # saying aloud, or only writing down
	if field == null or field.player == null or Digest.matters(world, hero.h, field.flat(field.player.position), kind, data): return true
	digest.note(world, kind, data)
	return false

func echo(kind: String, data: Dictionary) -> void: # the war has turned on something you did, and somebody says so
	var q := Seats.echo(world, kind, data)
	if not q.is_empty(): say("%s +%d influence" % [q.text, gain_influence(5.0 * q.n)], Color.GOLD)

func _on_event(kind: String, text: String, data: Dictionary) -> void:
	var mine: bool = data.get("to", -1) == world.s.player_nation
	if world.s.fair.has("story") and world.s.fair.stage in ["fair", "after", "telling"] and not kind in ["fair", "bell"]: return # you are nobody's yet, and nobody tells you things
	if kind in ["truce", "war", "fall"]:
		var ours: bool = world.s.player_nation in data.get("between", [])
		say(text, Color.AQUAMARINE if ours and kind == "truce" else Color.ORANGE if ours else Color.WHEAT)
		if ours: ui.map_dirty = true
		if kind == "fall" and world.s.has("orphan"): orphaned()
		return
	if kind == "lost": return say(text, Color.ORANGE)
	if kind == "delivery" and data.get("escorted", false) and mine:
		var gold := earn(24 if data.kind == "trade" else 42, false)
		var influence := gain_influence(3.0 if data.kind == "trade" else 6.0)
		hero.practice("trailcraft", 9)
		if data.kind == "relief": # whoever signed for the wagons hears who rode beside them. The rest of the table does not
			var q := Court.seat(world, nation(), "Steward")
			if not q.has("you"): q.regard = minf(q.regard + 8.0, 100.0)
		say("%s  +%d gold, +%.0f influence" % [text, gold, influence], Color.LIGHT_GREEN)
		return
	if kind == "capture" and world.s.diff > 0 and field and data.has("sid"): # word of it has to ride to you
		var at: Vector2 = world.s.setts[data.sid].pos
		if Post.due(world, at, world.s.get("fire", at)) > world.s.hour + 0.5:
			News.add(world, "capture", text, at, data)
			return
	echo.call_deferred(kind, data)
	if not worth(kind, data): return
	if kind == "convoy_lost" and data.get("by", -1) == world.s.player_nation and not "raiders" in text: say(text, Color.LIGHT_GREEN)
	if kind in ["convoy", "convoy_lost", "delivery", "prize", "logistics"] and mine: say(text, Color.WHEAT)
	match kind:
		"capture": say(text, Color.LIGHT_GREEN if mine else Color.SALMON)
		"council": say(text, Color.LIGHT_GREEN if data.get("good", false) else Color.GRAY)
		"battle", "fray": say(text, Color.ORANGE)
		"siege", "held", "field", "front", "reinforce": say(text, Color(0.85, 0.8, 0.65))
		"season", "hearthright", "clause", "custody", "congress", "dawn_word": say(text, Color.KHAKI)
		"share":
			if data.gold > 0.0: hero.h.gold += int(data.gold * (1.0 + 0.03 * craft("trade")))
			say(text + (" +%d gold" % (data.gold * (1.0 + 0.03 * craft("trade"))) if data.gold > 0.0 else ""), Color.GOLD if data.gold > 0.0 else Color.SALMON)
		"edict": if mine and world.s.provinces[world.s.setts[data.sid].province].edict.by == "you" or field and field.citywork.town and field.citywork.town.t.id == data.sid: say(text, Color.KHAKI)
		"campaign":
			if mine:
				say(text, Color.GOLD if data.good else Color.SALMON)
				Sfx.play("command")
				if data.get("early", false): gain_influence(Campaign.PRICE)
				if data.get("won", false):
					say("You named the place and the day, and it was so. +%d gold, +%d influence" % [earn(260.0), gain_influence(35.0)], Color.GOLD)
					hero.gain_level_xp(150.0)
				ui.map_dirty = true
		"toll": say(text, Color.SALMON)
		"comrade":
			say(text, Color.SALMON)
			Sfx.play("command")
			var h: Dictionary = world.s.setts[data.sid]
			if hero.h.contracts.size() < 6 and not world.at_war(h.owner, nation()): accept({"type": "courier", "sid": h.id, "gold": 0, "inf": 10, "cap": data.name, "last": true, "text": "Take home what %s left, to %s" % [data.name, h.name]})
		"market":
			if mine: say(text, Color.LIGHT_GREEN)
		"satchel":
			if mine: say(text, Color.LIGHT_GREEN if data.good else Color.SALMON)
			ui.map_dirty = true
		"letter":
			if data.nation == nation(): say(text, Color.KHAKI if data.good == null else Color.LIGHT_GREEN if data.good else Color.SALMON)
			ui.map_dirty = true
		"accord":
			if mine: say(text, Color.LIGHT_GREEN if data.good else Color.SALMON)
			ui.map_dirty = true
		"vouch":
			if mine:
				say(text, Color.GOLD if data.good else Color.SALMON)
				if data.good:
					say("+%d influence" % gain_influence(20.0), Color.GOLD)
					hero.gain_level_xp(120.0)
				else: hero.h["honour"] = hero.h.get("honour", 0.0) - 5.0
			ui.map_dirty = true
		"dissent":
			if mine: say(text, Color.ORANGE if not data.has("good") else Color.LIGHT_GREEN if data.good else Color.SALMON)
			ui.map_dirty = true
		"strike":
			if mine: say(text, Color.ORANGE)
			ui.map_dirty = true
		"keys":
			say(text, Color.LIGHT_GREEN if data.get("held", false) else Color.ORANGE_RED if data.get("bad", false) else Color.ORANGE)
			if data.get("bad", false): Sfx.play("command")
			if data.get("lost", false): hero.h["honour"] = hero.h.get("honour", 0.0) - 6.0
			if data.get("held", false):
				say("The whole of %s is in the square. +%d influence" % [world.s.setts[data.sid].name, gain_influence(20.0)], Color.GOLD)
				Seats.mark(world, "guard", data.sid, "you had its keys when they came")
			ui.map_dirty = true
		"charter":
			if mine: say(text, Color.SALMON if data.has("over") else Color.GOLD)
			ui.map_dirty = true
		"ring": if field and field.flat(field.player.position).distance_to(world.s.setts[data.sid].pos) < World.radius(world.s.setts[data.sid]) + 60.0: say(text, Color.ORANGE)
		"menace":
			say(text, Color.LIGHT_GREEN if data.get("held", false) else Color.ORANGE_RED if data.has("over") else Color.ORANGE)
			Sfx.play("command")
			ui.map_dirty = true
			if data.get("held", false) and data.n > 0: say("You took it apart before it came. +%d gold, +%d influence" % [earn(40.0 * data.n), gain_influence(6.0 * data.n)], Color.GOLD)
		"shaken": say(text, Color.LIGHT_GREEN if mine else Color.SALMON)
		"unrest", "work", "cause", "mole": if mine: say(text, Color.WHEAT)
		"beacon", "promise":
			if mine: say(text, Color.KHAKI)
			ui.map_dirty = true
		"fate", "art", "bell": say(text, Color.GOLD)
		"horn", "maudie", "mere": say(text, Color.WHEAT)
		"glass": say(text, Keepsakes.SAND)
		"relic":
			say(text, Color.GOLD)
			hero.refresh(world)
		"fair", "fairday", "feast": say(text, Color.WHEAT)
		"breach", "dispatch": say(text, Color.LIGHT_GREEN if data.get("good", false) else Color.WHEAT)
		"crate":
			if data.has("paid") and not Shore.here(world): hero.h.gold += data.paid
			say(text, Color.GOLD if data.has("paid") else Color.SALMON)
		"unmade", "oldhost", "reavers", "double": News.add(world, "omen", text, world.s.setts[data.sid].pos if data.has("sid") else Vector2.ZERO, data)
		"flood", "bridge_lost", "bridge_built", "trail", "refugees", "hamlet_back", "hamlet_grown", "fort_lost", "path_lost": # country news travels as far as a day's walk
			ui.map_dirty = true
			var at: Vector2 = data.get("pos", world.s.setts[data.sid].pos if data.has("sid") else Vector2.INF)
			if field and at.distance_to(field.flat(field.player.position)) < world.far(900.0): say(text, Color.WHEAT)
		"end":
			say(text, Color.GOLD)
			if not Shore.here(world): ui.call_deferred("show_end") # their peace is not the end of your war

func _process(dt: float) -> void:
	if world == null or field == null or get_tree().paused: return
	var here: Vector2 = field.flat(field.player.position) if field.dungeon == null and not field.player.dead else Vector2.INF
	if here != Vector2.INF: world.s["fire"] = here # where you are is where news has to reach
	if not field.dungeon is Nights: world.advance(dt * world.hours_per_second() * (0.15 if field.talk.on() else 1.0) * (0.28 if world.s.fair.stage == "fair" and world.s.fair.has("story") else 0.4 if (world.s.fair.stage == "fair" or Breach.rec(world).get("stage", "") == "siege" and Breach.rec(world).wagon != "rolling" or Dispatch.on(world) and Dispatch.rec(world).office == "") and not world.wide() else 1.0), here) # the last day of peace is a long one
	_riders()
	if here != Vector2.INF and world.s.has("regional_route"): _visit_route(here)
	if world.s.version != _ver: on_control_changed()
	check_contracts_of_arms()
	if _light != World.daylight(world.s.hour): # some things on your wrists only work after dark
		_light = not _light
		hero.refresh(world)
	_company_dawn()
	custody_night()
	_autosave(dt)

var _light := false
var _rode := 0.0
func _riders() -> void: # news that has caught up with you
	if world.s.hour < _rode: return
	_rode = world.s.hour + 0.5
	settle_orders()
	for q in world.s.get("news", []):
		if q.told or world.s.hour < Post.due(world, q.pos, world.s.get("fire", q.pos), q.h): continue
		q.told = true
		if q.kind == "capture":
			if worth(q.kind, q.data): say(q.text + ("" if world.s.hour - q.h < 24.0 else "  (%s)" % News.age(world, q.h)), Color.LIGHT_GREEN if q.data.get("to", -1) == nation() else Color.SALMON)
			echo(q.kind, q.data)
			ui.map_dirty = true
		elif q.kind != "rumour" and q.pos.distance_to(world.s.get("fire", q.pos)) < world.far(500.0): say(q.text, Color.WHEAT)

func _company_dawn() -> void: # once a day, wherever the day came from
	var day := int(world.s.hour / 24.0)
	if day <= hero.h.get("day", day):
		hero.h["day"] = day
		return
	var n: int = hero.h.retinue.size()
	var out_: int = hero.h.retinue.filter(func(m): return m.has("away")).size()
	for i in mini(day - hero.h.day, 10):
		for said in Company.dawn(world, hero): if said[0] != "": say(said[0], said[1])
		_oath()
		_camp_talk()
	hero.h.day = day
	for x in Relics.gather(world, hero.h):
		say("%s has left. They put %s on your blanket before they went" % [x[1], Relics.name_of(x[0])], Color.WHEAT)
		hero.refresh(world)
	for x in Callers.press(world, hero.h): say(x, Color.SALMON)
	var word := digest.morning()
	if word != "": say(word, Color(0.85, 0.8, 0.65))
	if field and not field.live and (hero.h.retinue.size() != n or hero.h.retinue.filter(func(m): return m.has("away")).size() != out_): field.sync_retinue()

func check_contracts_of_arms() -> void: # hired bands leave when their time is up, but never mid-fight
	if field == null or field.live: return
	var gone: Array = hero.h.retinue.filter(func(r): return r.has("until") and r.until < world.s.hour)
	if gone.is_empty(): return
	for r in gone: hero.h.retinue.erase(r)
	say("Your hired blades have served their time and take their leave.", Color.GRAY)
	field.sync_retinue()

func on_control_changed() -> void:
	var before := hero.known.duplicate()
	var flags := hero.stats.keys().filter(func(k): return k.begins_with("f_"))
	_ver = world.s.version
	hero.refresh(world)
	for id in hero.known:
		if not before.has(id) and DB.ABILITIES[id].i in [2, 3]: say("%s is ours: you can now use %s" % [hero.known[id], DB.ABILITIES[id].name], Color.AQUAMARINE)
	for id in before:
		if not hero.known.has(id): say("%s is lost, and %s with it" % [before[id], DB.ABILITIES[id].name], Color.TOMATO)
	for k in hero.stats:
		if k.begins_with("f_") and not k in flags: say("Relic power gained: " + DB.STATS[k].substr(1), Color.AQUAMARINE)
	for k in flags:
		if not hero.stats.has(k): say("Relic power lost: " + DB.STATS[k].substr(1), Color.TOMATO)
	ui.map_dirty = true

func nation() -> int: return world.s.player_nation
func day_text() -> String: return ("%s, %d" % [Almanac.said(world), Almanac.FIRST + Almanac.year(world)] if not Shore.here(world) else Country.date(world)) + "   " + "Day %d, %02d:00" % [int(world.s.hour / 24.0) + 1, int(world.s.hour) % 24]

# ---------------------------------------------------------------- saving
func can_save() -> bool: return field != null and field.dungeon == null and field.live == null and hero.hp > 0.0

var _writing := -1       # the job writing a save
var _wrote := true

func save_soon() -> void: _unsaved = maxf(_unsaved, AUTOSAVE) # something was said that ought not to be lost
const AUTOSAVE := 240.0  # seconds of play. Copying the world holds the picture up for a frame or two, so it waits up to a minute more for you to stand still
var _unsaved := 0.0
func _autosave(dt: float) -> void:
	_unsaved += dt
	if _unsaved < AUTOSAVE or field.in_danger or not can_save(): return
	if _unsaved > AUTOSAVE + 60.0 or field.player.vel.length() < 0.5: save_game()

## Copies the state at once and writes it in the background. With `wait`, answers whether it is safely on the disk.
func save_game(wait := false, kind := "auto") -> bool:
	if not can_save(): return false
	_unsaved = 0.0
	last_kind = kind
	hero.h["pos"] = field.flat(field.player.position)
	hero.h["hp"] = hero.hp
	hero.h["mp"] = hero.mp
	finish_saving()
	var d := {"v": SAVE_FORMAT, "world": world.to_save(), "hero": hero.h}
	_writing = WorkerThreadPool.add_task(_write.bind(Saves.slot(SAVE, kind), var_to_bytes(d), var_to_bytes(Saves.tell(d, Time.get_unix_time_from_system()))))
	return finish_saving() if wait else true

## A copy of the campaign as it stands, for a playtest report. Unlike a save it can be made in a battle or underground: it opens again beside the battle, or at
## the entrance.
func save_copy(path: String) -> bool:
	if field == null or world == null: return false
	finish_saving()
	var kept := _wrote
	var h := hero.h.duplicate()
	h["pos"] = field.dungeon.q.pos if field.dungeon else field.flat(field.player.position)
	h["hp"] = maxf(hero.hp, 1.0)
	h["mp"] = hero.mp
	var d := {"v": SAVE_FORMAT, "world": world.to_save(), "hero": h}
	_write(path, var_to_bytes(d), var_to_bytes(Saves.tell(d, Time.get_unix_time_from_system())))
	var ok := _wrote
	_wrote = kept
	return ok

func finish_saving() -> bool:
	if _writing >= 0:
		WorkerThreadPool.wait_for_task_completion(_writing)
		_writing = -1
		if not _wrote: say("The game could not be saved", Color.TOMATO)
	return _wrote

const SAVE_MARK := 0x32424e42 # "BNB2"
func _write(path: String, data: PackedByteArray, about: PackedByteArray) -> void:
	_wrote = false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_32(Saves.MARK)
	f.store_32(about.size())
	f.store_buffer(about)
	f.store_32(SAVE_MARK)
	f.store_32(data.size())
	f.store_buffer(_digest(data))
	f.store_buffer(data.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()
	if f.get_error() != OK or _read(path + ".tmp").is_empty(): return
	if FileAccess.file_exists(path) and not _read(path).is_empty(): DirAccess.rename_absolute(path, path + ".bak") # a broken save never replaces a good backup
	_wrote = DirAccess.rename_absolute(path + ".tmp", path) == OK

static func _digest(data: PackedByteArray) -> PackedByteArray:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_MD5)
	c.update(data)
	return c.finish()

## What a save holds, or nothing if it is missing, damaged or of another draft.
static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 24: return {}
	var d: Variant = null
	var mark := f.get_32()
	var plain := not mark in [Saves.MARK, SAVE_MARK] # the first days of the second draft wrote those
	if mark == Saves.MARK:
		f.seek(mini(f.get_32() + 8, f.get_length()))
		mark = f.get_32()
	if mark == SAVE_MARK:
		var size := f.get_32()
		var sum := f.get_buffer(16)
		var data := f.get_buffer(f.get_length() - f.get_position()).decompress(size, FileAccess.COMPRESSION_ZSTD)
		if data.size() == size and _digest(data) == sum: d = bytes_to_var(data)
	elif plain:
		f.seek(0)
		d = f.get_var()
	return d if d is Dictionary and d.get("v") == SAVE_FORMAT else {}

## Leaving the game mid-battle or underground: step out first, so nothing earned is lost.
func save_and_leave() -> void:
	if field == null: return
	if field.live: field.live.release(true)
	if field.dungeon: field.leave_dungeon()
	if field.player.dead or hero.hp <= 0.0: field._respawn()
	save_game(true)

func load_game(kind := "auto") -> bool:
	finish_saving()
	var path := Saves.slot(SAVE, kind)
	var d := _read(path)
	var spare := d.is_empty()
	if spare: d = _read(path + ".bak")
	if d.is_empty(): return false
	if kind != "auto" and can_save(): save_game(true) # so that where you were is kept too
	last_kind = Saves.go_back(SAVE, kind)
	end_session()
	if spare: say("The last save was damaged. This is the one before it.", Color.ORANGE)
	for b in d.world.battles: b.live = false
	world = World.restore(d.world)
	hero = Hero.new()
	hero.h = d.hero
	hero.migrate()
	_begin()
	field.place_player(hero.h.pos)
	return true

func leave_for_new() -> void: # your turn
	end_session()
	ui.show_title()
	ui.new_page()
func end_session() -> void:
	finish_saving()
	if field:
		field.queue_free()
		field = null
	if world: world.land.finish()
	world = null

func _exit_tree() -> void:
	finish_saving()
	if world: world.land.finish()

# ---------------------------------------------------------------- money and influence
func price(base: float, sid: int) -> int:
	return maxi(1, roundi(base * world.price_mult(sid, nation()) * (1.0 - hero.st("price")) * (0.86 if _read_ledger(sid) else 1.0)))
func _read_ledger(sid: int) -> bool: return world.s.setts[sid].get("ledger", -1.0) > world.s.hour # you have seen what it cost them
func sell_price(it: Dictionary, sid: int) -> int:
	return maxi(1, roundi(it.value * 0.38 / world.price_mult(sid, nation()) * (1.0 + hero.st("price") + 0.02 * craft("trade") + (0.14 if _read_ledger(sid) else 0.0))))
func pay(n: int) -> bool:
	if hero.h.gold < n:
		say("Not enough gold", Color.TOMATO)
		return false
	hero.h.gold -= n
	Sfx.play("coin")
	return true
func earn(n: float, mult := true) -> int:
	var g := int(n * (1.0 + hero.st("gold") if mult else 1.0))
	hero.h.gold += g
	return g
func gain_influence(n: float) -> float:
	var v := n * (1.0 + hero.st("influence")) if n > 0.0 else -minf(-n, maxf(hero.h.influence, 0.0)) # being well known does not cost you more, and nobody owes any
	hero.h.influence += v
	return v

# ---------------------------------------------------------------- council
func petition_cost(sid: int) -> int: return roundi((8.0 + World.VALUE[world.s.setts[sid].type] * 0.8) * world.diff().petition)
func sway() -> float: return 9.0 + hero.lvl("command") * 0.20 + hero.h.attrs.presence * 0.75
func petition(kind: String, sid: int) -> void:
	if Unsworn.now(hero.h): return say("You are sworn to nobody. No council has to listen to you", Color.TOMATO)
	var c := petition_cost(sid)
	if hero.h.influence < c:
		say("You need %d influence" % c, Color.TOMATO)
		return
	hero.h.influence -= c
	world.petition(nation(), kind, sid, sway() * Court.weight(world, nation(), kind, sid))
	hero.gain("command", 14.0, world)
	say("Your petition to %s %s is before the council." % [kind, world.s.setts[sid].name], Color.KHAKI)

## Standing for a seat, and what the seat lets you do. The rules are in Chamber; an order under your seal costs no influence.
func service() -> float: return clampf(hero.h.level * 0.008 + hero.h.get("honour", 0.0) * 0.003 + hero.h.battles * 0.004 + 0.008 * craft("speech"), -0.2, 0.32) # what you have to show the council
func ask_seat(k: String) -> void:
	var cost := seat_fee()
	if Chamber.seat_block(world, k) != "" or hero.h.influence < cost: return
	var m := Chamber.ask_seat(world, k, service())
	hero.h.influence -= cost
	m["name"] = hero.h.name
	say("%s lays your name before the council. They vote in %d hours." % [m.sponsor, m.sits - world.s.hour], Color.KHAKI)
func seat_fee() -> int: return roundi(Chamber.FEE * world.diff().petition)
func lay_motion(kind: String, sid: int) -> void:
	if Chamber.seal(world).is_empty() or Chamber.suspended(world) or not Chamber.yours(world).is_empty() or Chamber.same(world, nation(), kind, sid): return
	var m := Chamber.lay(world, nation(), kind, {"sid": sid, "yours": true}, hero.h.name, kind in ["relief", "defend"])
	Chamber.cast(world, m, 1, craft("speech"))
	hero.gain("command", 10.0, world)
	say("Before the council in %d hours: %s." % [m.sits - world.s.hour, Chamber.title(world, m).to_lower()], Color.KHAKI)
func cast_vote(m: Dictionary, vote: int) -> void:
	Chamber.cast(world, m, vote, craft("speech"))
	if not m.mine.here: say("Your letter goes to %s%s." % [Chamber.seal(world).deputy, "" if m.mine.due <= m.sits else ", and will come too late"], Color.WHEAT if m.mine.due <= m.sits else Color.SALMON)
func press_voice(m: Dictionary, seat: String, sense: int) -> void:
	var cost := Chamber.press_cost(world, nation(), seat)
	if hero.h.influence < cost or not Chamber.press(m, seat, sense, 0.16 + 0.012 * craft("speech") + 0.008 * hero.h.attrs.presence): return
	hero.h.influence -= cost
	did("speak", "press%d%s" % [m.id, seat])
	say("They hear you out. It is still their vote.", Color.WHEAT)
func seal_grain(t: Dictionary) -> void:
	var o := Chamber.send_grain(world, t.id)
	if not o.is_empty(): say("Sealed. %s at %s has it %s." % [Chamber.keeper(world, o.source), world.s.setts[o.source].name, ride_words(o.due)], Color.LIGHT_GREEN)
func seal_host(t: Dictionary) -> void:
	var o := Chamber.send_host(world, t.id)
	if not o.is_empty(): say("Sealed. The %s has it %s." % [world.army(o.host).name, ride_words(o.due)], Color.LIGHT_GREEN)
func ride_words(due: float) -> String: return "within the hour" if due - world.s.hour < 1.0 else "in %d hours" % ceili(due - world.s.hour)
func resign_seat() -> void:
	Chamber.rise(world, "Gave back the seal, and was thanked for it.")
	say("You put the seal on the table. It is lighter than you remember.", Color.WHEAT)

func siege_operation_cost(t: Dictionary) -> int:
	return (55 + 30 * t.type) if t.owner == nation() else 10 + 4 * t.type

func siege_operation_block(t: Dictionary) -> String:
	if field == null or field.live or field.dungeon or field.in_danger or field.player.dead:
		return "Find safety before preparing the siege."
	if t.battle >= 0 or world.besiegers(t.id).is_empty(): return "The operation needs an active siege before the assault."
	var defending: bool = t.owner == nation()
	if not defending and world.besiegers(t.id).all(func(a): return world.at_war(a.nation, nation())): return "This is not our siege."
	if t.get("siege_plan", {}).has("relief" if defending else "scouted"):
		return "Your side has already prepared for this siege."
	if field.flat(field.player.position).distance_to(t.pos) > World.radius(t) + 145.0:
		return "Approach the settlement or its siege camp first."
	var cost := siege_operation_cost(t)
	if (hero.h.gold if defending else hero.h.influence) < cost:
		return "You need %d %s." % [cost, "gold" if defending else "influence"]
	return ""

func prepare_siege(t: Dictionary) -> void:
	var blocker := siege_operation_block(t)
	if blocker != "":
		say(blocker, Color.KHAKI)
		return
	var defending: bool = t.owner == nation()
	if not world.prepare_siege(t.id, nation()): return
	var cost := siege_operation_cost(t)
	if defending:
		hero.h.gold -= cost
		say("Supplies reach %s. %d more defenders will answer the muster." % [t.name, World.RELIEF[t.type]], Color.LIGHT_GREEN)
	else:
		hero.h.influence -= cost
		say("Scouts report back from %s. The attack begins halfway through the first objective." % t.name, Color.LIGHT_GREEN)

func relief_host(t: Dictionary) -> Dictionary:
	if t.owner != nation(): return {}
	var b := world.battle(t.battle)
	if world.besiegers(t.id).is_empty() and (b.is_empty() or not world.staged(b)): return {}
	var best := {}
	var distance := INF
	for a in world.s.armies:
		if a.nation != nation() or a.state != "idle" or a.loc == t.id or a.men < World.ARMY_MAX * 0.45 or a.get("patrol", false): continue
		var path := world.path_to(a.loc, t.id, nation())
		if path.is_empty(): continue
		var p: Vector2 = a.pos
		var travel := 0.0
		for sid in path:
			var stop: Vector2 = world.s.setts[sid].pos
			travel += p.distance_to(stop)
			p = stop
		if travel < distance:
			best = a
			distance = travel
	return best

func commission_relief(t: Dictionary) -> void:
	var host := relief_host(t)
	var cost := petition_cost(t.id)
	if host.is_empty() or hero.h.influence < cost: return
	if world._order(host, "defend", t.id):
		hero.h.influence -= cost
		say("The %s will relieve %s. Arrival in about %d hours." % [host.name, t.name, eta_hours(host)], Color.LIGHT_GREEN)

# ---------------------------------------------------------------- town deeds
func logistics_block(pos: Vector2, reach: float) -> String:
	if not field or field.dungeon or field.live or field.player.dead or field.in_danger: return "Get clear of danger first."
	if field.flat(field.player.position).distance_to(pos) > reach: return "Travel to the marked location."
	return ""

func relief_convoy_plan(t: Dictionary) -> Dictionary:
	return world.logistics.relief_plan(t.id, nation())

func commission_relief_convoy(t: Dictionary) -> void:
	var plan := relief_convoy_plan(t)
	if plan.is_empty() or hero.h.influence < 8.0: return
	var c := world.logistics._send(plan.source, t.id, "relief", plan.path)
	if c.is_empty(): return
	hero.h.influence -= 8.0
	if ui: ui.track_convoy = c.id

func convoy_block(c: Dictionary) -> String:
	if c.is_empty(): return "The convoy has already moved on."
	var local := logistics_block(c.pos, 29.0)
	if not local.is_empty(): return local
	if world.at_war(c.nation, nation()) and not world.logistics.covered(c.pos, nation()) and hero.h.retinue.size() < 2:
		return "Bring two followers, or strike from woodland, fog, or a friendly watch."
	return ""

func escort_convoy(id: int) -> void:
	var c := world.logistics.convoy(id)
	if c.is_empty() or c.nation != nation() or not convoy_block(c).is_empty(): return
	c.pledged = true
	ui.track_convoy = id
	say("Escort pledged. Stay within 58 metres, especially at blockades.", Color.WHEAT)

func ask_bread(sid: int) -> void: # a supply train for one named place, with you beside it if you like
	var t: Dictionary = world.s.setts[sid]
	if Relief.block(world, t, hero.h.gold) != "" or not pay(Relief.PRICE): return
	var c := Relief.send(world, t)
	if c.is_empty():
		hero.h.gold += Relief.PRICE
		return
	c.pledged = true
	ui.track_convoy = c.id
	ui.map_dirty = true
	did("speak", "bread")
	Sfx.play("command")
	say("The wagons leave %s for %s now, with %d food. They are marked on your map. Catch them up and stay within 58 metres" % [world.s.setts[c.source].name, t.name, c.food], Color.GOLD)
	ui.close()

func ride_with_convoy(id: int) -> void:
	var c := world.logistics.convoy(id)
	if c.is_empty() or c.nation != nation() or not c.pledged or not convoy_block(c).is_empty(): return
	for step in 6:
		if world.logistics.convoy(id).is_empty(): break
		world.advance(0.5, c.pos)
	if world.s.version != _ver: on_control_changed()
	field.place_player(c.pos)
	field.after_time_skip()

func ambush_convoy(id: int) -> void:
	var c := world.logistics.convoy(id)
	if c.is_empty() or not world.at_war(c.nation, nation()) or not convoy_block(c).is_empty(): return
	var kind: String = c.kind
	if not world.logistics.raid(c, nation()): return
	var gold := earn(22 if kind == "trade" else 34, false)
	var influence := gain_influence(3.0 if kind == "trade" else 5.0)
	var sacks := mini(mini(20, 60 - hero.h.get("grain", 0)), int(c.food)) # out of the wagon and into your saddlebags
	c.food -= sacks
	hero.h["grain"] = hero.h.get("grain", 0) + sacks
	hero.practice("trailcraft", 8)
	say("Convoy taken. +%d gold, +%.0f influence, and %d grain for yourself." % [gold, influence, sacks], Color.GOLD)
	if world.logistics.convoy(id).is_empty(): return
	c.pledged = true
	ui.track_convoy = id
	say("Your people drive the wagons to %s. Ride with them, or they may be taken back." % world.s.setts[c.dest].name, Color.WHEAT)

func claim_road_post(p: Dictionary) -> void:
	if not logistics_block(p.pos, 12.0).is_empty(): return
	if not world.logistics.claim(p, nation()): return
	if p.kind == "watch": read_watch(p)
	var bad := Menace.now(world)
	if not bad.is_empty() and p.pos.distance_to(world.s.setts[bad.sid].pos) < world.far(900.0): spoil("road", "you took the road from them")
	for c in hero.h.contracts.duplicate(): if c.get("post", -1) == p.id: finish(c, "The road is open. Wagons that were going round are turning back already.")
	if world.s.hour - p.rewarded < 108.0: return
	p.rewarded = world.s.hour
	var influence := gain_influence(4.0)
	hero.practice("trailcraft", 12)
	say("%s secured. +%.0f influence." % [world.logistics.post_name(p), influence], Color.LIGHT_GREEN)

func read_watch(p: Dictionary) -> void:
	if p.owner != nation() or p.until <= world.s.hour or not logistics_block(p.pos, 12.0).is_empty(): return
	var count := WatchReport.scan(world, p)
	WatchReport.deliver(world, p.pos)
	if count > 0:
		say("%s. Sightings are marked on your map." % ["One host in sight" if count == 1 else "%d hosts in sight" % count], Color.KHAKI)
	else:
		say("No enemy hosts are visible from this watch.", Color.KHAKI)

func grain_price(sid: int) -> int: return price(13.0, sid)

func buy_grain(sid: int) -> void:
	var t: Dictionary = world.s.setts[sid]
	var carried: int = hero.h.get("grain", 0)
	if t.food < 28.0 or carried > 40 or not pay(grain_price(sid)): return
	t.food -= 20.0
	hero.h["grain"] = carried + 20

func deliver_grain(t: Dictionary, a := {}) -> void:
	var carried: int = hero.h.get("grain", 0)
	if carried < 20: return
	if a.is_empty():
		if t.owner != nation() or t.food + 20.0 > Logistics.STORAGE[t.type]: return
		if not logistics_block(t.pos, World.radius(t) + 14.0).is_empty(): return
		t.food += 20.0
		say("You delivered 20 food to %s." % t.name, Color.LIGHT_GREEN)
	else:
		if a.nation != nation() or a.supply > 76.0 or not logistics_block(a.pos, 30.0).is_empty(): return
		a.supply += 24.0
		say("You replenished the %s's rations." % a.name, Color.LIGHT_GREEN)
		Comrades.gain(a.captain, 9.0 if Comrades.temper(a.captain) == "kind" else 6.0)
	hero.h.grain -= 20

func pass_time(hours: float) -> void:
	if field: hours = field.gatehouse.woken(hours)
	world.advance(hours)
	if world.s.version != _ver: on_control_changed()
	if field: field.after_time_skip()

func rest(hours: float) -> void:
	hero.hp = hero.st("max_hp")
	hero.mp = hero.st("max_mp")
	for r in hero.h.retinue: r.hp = 1.0
	pass_time(hours)
	if field:
		field.sync_retinue()
		save_game() # inns and roads are natural resting points, so they autosave
		if hours >= 4.0: field.caller.at_rest.call_deferred()

func camp_blocker() -> String:
	if field == null or field.player.dead or field.live or field.in_danger:
		return "You need a quiet place to camp."
	var p: Vector3 = field.player.position
	if field.dungeon or not field.player.perch.is_empty() or field.player.airborne or field.in_water(p):
		return "Find dry, open ground to camp."
	var t := world.nearest_sett(field.flat(p))
	if field.in_room(p) or t.pos.distance_to(field.flat(p)) < World.radius(t):
		return "Pitch camp outside the settlement."
	return ""

func soup() -> bool: # Burn's band is awake, and near a fire of yours
	return Relics.company(world, hero.h).any(func(q): return q.id == "burn" and q.nights >= Relics.WAKES)

func camp_rest(use_herb: bool) -> bool:
	var blocker := camp_blocker()
	if blocker != "":
		say(blocker, Color.KHAKI)
		return false
	if use_herb and hero.h.herbs < 1: return false
	if use_herb: hero.h.herbs -= 1
	field.player.set_mounted(false)
	var care := (1.5 if Company.has(hero, "cook") else 1.0) * (1.25 if hero.h.get("company", 0) >= 1 else 1.0)
	hero.hp = minf(hero.hp + hero.st("max_hp") * hero.camp_recovery(use_herb or soup()) * care, hero.st("max_hp"))
	for m in hero.h.retinue: m.hp = minf(m.hp + (0.35 if not soup() else 0.8) * care, 1.0)
	if Company.has(hero, "cook"):
		for a in world.s.armies: if a.nation == nation() and a.pos.distance_to(field.flat(field.player.position)) < 160.0: Morale.lift(a, 0.06)
	hero.mp = minf(hero.mp + hero.st("max_mp") * 0.5, hero.st("max_mp"))
	hero.sp = hero.st("max_sp")
	if world.s.hour - hero.h.last_camp_practice >= 6.0:
		hero.h.last_camp_practice = world.s.hour
		hero.practice("camping", 10)
	pass_time(CAMP_HOURS)
	say("You rest for %d hours%s." % [CAMP_HOURS, " and dress your wounds with herbs" if use_herb else ""], Color.KHAKI)
	field.caller.at_rest.call_deferred()
	return true

func train(sid: int) -> void:
	var tr: Dictionary = world.s.setts[sid].trainer
	var l := hero.lvl(tr.skill)
	if l >= tr.cap: return
	if pay(train_price(sid)):
		hero.raise(tr.skill, world)
		pass_time(2.0)
func train_price(sid: int) -> int: return price(25 + pow(hero.lvl(world.s.setts[sid].trainer.skill), 1.45) * 2.0, sid)

func stock(sid: int) -> Array:
	var t: Dictionary = world.s.setts[sid]
	var r := RandomNumberGenerator.new()
	var week := int(world.s.hour / 72.0)
	r.seed = hash([world.s.seed, sid, week])
	var out := []
	var friendly: bool = t.owner == nation()
	var tier: int = t.type + (1 if t.site == 1 else 0) + mini(hero.h.level / 8, 2)
	for i in 4 + t.type * 2:
		var th: String = t.theme if r.randf() < 0.6 else world.s.counties[t.county].theme if r.randf() < 0.6 else DB.SKILLS[r.randi() % 10]
		out.append(DB.make_item(r, th, clampi(r.randi_range(tier - 1, tier), 0, 5)))
	# Plain goods, so anyone can pick up a weapon outside their usual trade.
	out.append(DB.make_item(r, "archery", mini(t.type, 1), "bow", 0))
	for i in 1 + t.type:
		var plain: String = ["sword", "axe", "dagger", "shield", "light", "plate", "staff_fire", "staff_frost", "staff_storm", "staff_faith"][r.randi() % 10]
		out.append(DB.make_item(r, DB.BASES[plain].skill if DB.BASES[plain].skill != "" else "blade", mini(t.type, 1), plain, 0))
	# The best wares are kept for friends, and the finest only surface when the whole county is ours.
	if t.site == 1 and friendly: out.append(DB.make_item(r, t.theme, clampi(tier + 1, 0, 5), "", 2))
	if t.type == 2 and world.county_control(t.county, nation()) == 2: out.append(DB.make_item(r, t.theme, clampi(tier + 1, 0, 5), "", 3))
	var bought: Array = hero.h.get_or_add("bought", [])
	return out.filter(func(it): return not [sid, week, it.name, it.value] in bought)

func buy(sid: int, it: Dictionary) -> void:
	if pay(price(it.value, sid)):
		hero.h.bought.append([sid, int(world.s.hour / 72.0), it.name, it.value])
		hero.h.bag.append(it)

func recruits(sid: int) -> Array: # troop types for hire here
	var t: Dictionary = world.s.setts[sid]
	var out := ["militia"]
	if t.type > 0: out += ["spearman", "archer", "c_rider"]
	if t.owner == nation():
		if t.site == 2:
			out.append("t_" + t.theme)
			if t.type > 0: out.append("c_" + t.theme)
		if t.type == 2:
			for k in world.boons(nation()).troops:
				if not k in out: out.append(k)
	return out

func hire(sid: int, type: String) -> void:
	if hero.followers() >= hero.retinue_cap():
		say("Your retinue is full (raise Command or hold Command lands)", Color.TOMATO)
		return
	if pay(price(DB.TROOPS[type].cost, sid)):
		hero.h.retinue.append(Company.sign_on(world, {"type": type, "name": world.person()}, sid))
		field.sync_retinue()

## A hired band: five more swords than your name alone could hold, for two days.
const BAND := ["spearman", "spearman", "militia", "archer", "c_rider"]
const COMPANY := ["spearman", "spearman", "spearman", "spearman", "militia", "militia", "archer", "archer", "archer", "c_rider", "c_rider", "spearman"]
const COMPANY_LEVEL := 9
func band_price(sid: int, big := false) -> int: return price((680 + hero.h.level * 30 if big else 230 + hero.h.level * 12) * (1.0 - 0.11 * maxi(Brotherhoods.rank(hero.h, "exchange"), 0)), sid)
func has_band() -> bool: return hero.h.retinue.any(func(r): return r.has("until"))
func hire_band(sid: int, big := false) -> void:
	if has_band() or big and (hero.h.level < COMPANY_LEVEL or world.s.setts[sid].type == 0) or not pay(band_price(sid, big)): return
	var kinds: Array = (COMPANY if big else BAND).duplicate()
	if world.s.setts[sid].owner == nation(): kinds[2] = field.army_troop(nation())
	for k in kinds: hero.h.retinue.append({"type": k, "name": world.person(), "hp": 1.0, "until": world.s.hour + (72.0 if big else 48.0)})
	field.sync_retinue()
	say("%s hired blades fall in behind you for %s days." % (["Twelve", "three"] if big else ["Five", "two"]), Color.LIGHT_GREEN)

# ---------------------------------------------------------------- captured commanders
func ransom_price(c: Dictionary) -> int: return 90 + 70 * c.rank
func captive_choice(c: Dictionary, what: String) -> void:
	world.s.captives.erase(c)
	match what:
		"ransom":
			c.grudge += 1
			c.rank = mini(c.rank + 1, Captains.MAX_RANK)
			Captains.send_home(world, c, 4.0)
			say("%d gold changes hands. %s rides off without a backward glance." % [earn(ransom_price(c), false), Captains.title(c)], Color.GOLD)
		"release":
			c.debt = true
			c.grudge = 0
			Captains.send_home(world, c, 3.0)
			say("\"I will not forget this.\" %s goes free. +%d influence" % [Captains.title(c), gain_influence(8.0 + 3.0 * c.rank)], Color.AQUAMARINE)
		"recruit":
			if hero.h.influence < recruit_price(c) or hero.followers() >= hero.retinue_cap():
				world.s.captives.append(c)
				return
			hero.h.influence -= recruit_price(c)
			hero.h.retinue.append({"type": "t_" + c.theme, "name": Captains.title(c), "hp": 1.0, "rank": c.rank})
			field.sync_retinue()
			say("%s takes your hand, and your side." % Captains.title(c), Color.LIGHT_GREEN)
func recruit_price(c: Dictionary) -> int: return 25 + 15 * c.rank

# ---------------------------------------------------------------- raids
const SOLO := [[5, 4], [10, 8], [16, 14]] # level and fighters needed to storm a village, town or city on your own
func surprise(sid: int) -> float: # share of the garrison caught without its weapons
	var t: Dictionary = world.s.setts[sid]
	if world.s.hour < t.get("alert", -99.0): return 0.0
	var hr := fmod(world.s.hour, 24.0)
	return clampf(0.12 + (0.08 if Company.has(hero, "scout") else 0.0) + hero.lvl("shadow") * 0.005 + hero.st("stealth") * 0.3 + (0.15 if hr < 5.0 or hr > 21.0 else 0.0), 0.0, 0.6)

func raid_block(sid: int) -> String: # why you cannot, or "" if you can
	var t: Dictionary = world.s.setts[sid]
	if field.live or field.dungeon: return "You are already in a fight."
	if t.owner == nation(): return "%s is ours." % t.name
	if not world.at_war(t.owner, nation()): return truce_text(t.owner)
	if t.battle >= 0: return "A battle is already under way there."
	if not field.towns.has(sid): return "Get closer first."
	if t.type == 2: return "No company ever took a city by itself. Go in with an army, and open a gate for it."
	if t.type == 1 and not way_in(t): return "The gates of %s are shut to you. Find a way in first: a flaw in the walls, a breach, or a gate somebody leaves open." % t.name
	var need: Array = SOLO[t.type]
	if hero.h.level < need[0] or hero.h.retinue.size() < need[1]:
		return "To storm a %s without an army you need level %d and %d fighters at your back. You are level %d with %d." % [World.TYPE_NAMES[t.type].to_lower(), need[0], need[1], hero.h.level, hero.h.retinue.size()]
	return ""

func way_in(t: Dictionary) -> bool: # is there a hole in the walls that you know of?
	var f := Siege.fort(world, t)
	return f.get("opened", -99.0) > world.s.hour or f.walls.any(func(x): return x <= Ramparts.BREACH) or f.flaw in ["postern", "hinge"] and nation() in f.known

func truce_text(nat: int) -> String:
	if is_inf(Realms.truce_until(world, nat, nation())): return "We are at peace with the %s." % Crowns.plain(world, nat)
	return "Our truce with the %s holds for %d more days." % [world.nation(nat).name, ceili((Realms.truce_until(world, nat, nation()) - world.s.hour) / 24.0)]

func raid(sid: int) -> bool:
	if raid_block(sid) != "": return false
	var b := world.raid(sid, nation(), surprise(sid))
	if b.is_empty(): return false
	field.live = LiveBattle.new()
	field.live.start(field, b)
	return true

## Four hours with a spade. People on every side notice.
func bury(g: Dictionary) -> void:
	var hands: int = hero.h.retinue.filter(func(m): return not m.has("away")).size()
	var done := Graves.bury(world, g, hands)
	pass_time(4.0)
	if not done:
		say("You dig until your hands bleed. %d are still waiting." % g.left, Color.WHEAT)
		return
	hero.h["buried"] = hero.h.get("buried", 0) + int(g.n)
	Marks.again(world, "bury", world.nearest_sett(g.pos).id)
	did("bury", str(g.id))
	for a in world.s.armies: if a.pos.distance_to(g.pos) < world.far(900.0): Morale.lift(a, 0.08 if a.nation == nation() else 0.03)
	say("The last of them is under the ground, theirs and yours alike. +%d influence" % gain_influence(4.0 + minf(g.n * 0.02, 10.0)), Color.LIGHT_GREEN)
	hero.gain("faith", 60.0, world)

# ---------------------------------------------------------------- crafts, orders, lessons and words
## You did something that people notice and that teaches you something. `context` is where or on what, so repetition is worth less.
func did_tell(kind: String, place := "") -> void: # one more thing that you could tell somebody
	Deeds.keep(world, hero.h, kind, world.s.get("fire", Vector2.ZERO), place)
	if field and not Shore.here(world) and not kind in ["burgle", "pocket", "beaten", "fire", "stopped"]:
		var by := world.nearest_sett(field.flat(field.player.position))
		if by.pos.distance_to(field.flat(field.player.position)) < World.radius(by) + 60.0: Marks.warm(world, by.id, 0.8)
	for id in Powers.heard(world, kind): power_done(id)
func power_done(id: String) -> void: # what somebody asked you for is done
	say("%s: that is done. %s will hear of it." % [Powers.what(world, id), Powers.entry(id).face.short], Color.GOLD)
	gain_influence(4.0)
	save_soon()
func order_side(id: String, which: String) -> void: # you said what you think, and they listened
	if not Powers.arguing(world, id): return
	say(Powers.side(world, id, which, true), Color.GOLD)
	hero.h.orders[id] = clampf(hero.h.orders[id] + 6.0, 0.0, 150.0)
	hero.refresh(world)
	ui.refresh()
	save_soon()
func did(kind: String, context := "") -> void:
	did_tell(kind)
	var q: Dictionary = Brotherhoods.DEEDS[kind]
	if q.has("craft") and Crafts.learn(hero.h, q.craft, q.xp * world.diff().xp, kind + context, world.s.hour):
		say("%s reaches rank %d  [C]" % [Crafts.LIST[q.craft].name, Crafts.rank(hero.h, q.craft)], Color.LIGHT_GREEN)
		hero.refresh(world)
	for x in Brotherhoods.hear(hero.h, kind):
		say("%s: you are now %s to them" % [Brotherhoods.LIST[x[0]].name, Brotherhoods.RANKS[x[1]][1].to_lower()], Color.GOLD)
		hero.refresh(world)
func craft(k: String) -> int: return Crafts.rank(hero.h, k)
func sentence() -> Dictionary:
	var mine: Array = hero.h.get("sentences", [])
	return {} if mine.is_empty() else mine[clampi(hero.h.get("said", 0), 0, mine.size() - 1)]
func learn_word(how: String) -> void:
	var left := Sentences.unknown(hero.h)
	if left.is_empty(): return
	var k: String = left[rng.randi() % left.size()]
	Sentences.words(hero.h).append(k)
	say("%s: \"%s\". You can use it in a sentence  [C]" % [how, k if Sentences.SHAPES.has(k) else Sentences.BINDS[k].text], Color.AQUAMARINE)

func christen(kind: String, about: String) -> void:
	var it := Crafts.christen(hero, kind, about, world.s.hour)
	if it.is_empty(): return
	hero.refresh(world)
	say("They have a name for it now: %s. %s" % [it.deed.name, it.deed.text], Color.GOLD)

func discover(kind: String, at: Vector2, where: String) -> void:
	var l := School.discover(world, hero.h, kind, at, where)
	if l.is_empty(): return
	hero.h["drill"] = kind if hero.h.get("drill", "") == "" else hero.h.drill
	say("You will want to remember how that went. They are calling it %s. You could teach it to somebody  [C]" % l.name, Color.GOLD)
	if School.hearth(world, l) != "": say("The word behind it comes from the stone at %s." % School.hearth(world, l), Color.WHEAT)

func find_manual(q: Dictionary) -> void: # what the war took, a ruin may still have on a shelf
	if craft("lore") < 3: return
	for k in Crafts.LIST: if not k in hero.h.get("mastered", []) and Crafts.living(world, k).is_empty():
		hero.h.get_or_add("mastered", []).append(k)
		say("A mouldy book in %s, with most of its pages. Nobody alive could have taught you the rest of %s." % [q.name, Crafts.LIST[k].name], Color.GOLD)
		return

func master_price(k: String) -> int: return 120 + 25 * craft(k)
func learn_from(p: Dictionary) -> void:
	if not pay(master_price(p.master)): return
	pass_time(24.0)
	hero.h.get_or_add("mastered", []).append(p.master)
	var q := Crafts.rec(hero.h, p.master)
	q.rank = mini(q.rank + 1, Crafts.TOP)
	for w_ in Crafts.WEAVES: if Crafts.WEAVES[w_].b == p.master and Crafts.show(hero.h, w_):
		say("They do something you have never seen anybody do: %s. %s" % [Crafts.WEAVES[w_].name, Crafts.WEAVES[w_].desc], Color.AQUAMARINE)
		break
	Folk.remember(world, p, "You held it wrong for a whole day, and you came back after lunch.", 15.0)
	hero.refresh(world)
	say("%s shows you what the books leave out. Nothing stops you now but practice." % p.name, Color.LIGHT_GREEN)

func teach(p: Dictionary, l: Dictionary) -> void:
	pass_time(6.0)
	School.teach(world, p, l)
	say("%s falls over twice, swears, and then does it. In a week or so they will not need you." % p.name, Color.LIGHT_GREEN)
func relearn(p: Dictionary, q: Dictionary) -> void:
	pass_time(6.0)
	if School.relearn(world, hero.h, q): say("\"No. Like this. You told me like this.\" You have %s back, and this time it is yours, whoever holds the stone." % q.lesson.name, Color.GOLD)

func join_order(id: String) -> void:
	hero.h.get_or_add("orders", {})[id] = 0.0
	say("%s write your name down, in pencil." % Brotherhoods.LIST[id].name, Color.LIGHT_GREEN)
func order_favour(id: String, t: Dictionary) -> String: # what the house can do for you today, or "" 
	if Brotherhoods.rank(hero.h, id) < 1: return ""
	match id:
		"red": return "Have a scar seen to" if not hero.h.get("scars", []).is_empty() else ""
		"chair": return "Ask for a word" if not Sentences.unknown(hero.h).is_empty() else ""
		"threads": return "Ask after the missing" if hero.h.contracts.any(func(c): return c.get("pid", -1) >= 0 and Folk.person(world, c.pid).get("state", "") == "missing") else ""
		"wayfarers": return "Ask for a path nobody has drawn" if world.s.hamlets.any(func(h): return not h.get("met", false)) else ""
		"riders": return "Ask them to stand for you" if world.s.warrant < 80.0 else ""
		"lantern": return "Ask about the walls of %s" % t.name if t.owner == nation() and not nation() in Siege.fort(world, t).known else ""
	return ""
func ask_favour(id: String, t: Dictionary) -> void:
	hero.h.get_or_add("favours", {})[id] = world.s.hour
	pass_time(3.0)
	match id:
		"red": treat_scar(0, true)
		"chair": learn_word("They argue about the vowel for an hour, and then agree on")
		"threads": for c in hero.h.contracts: if c.get("pid", -1) >= 0 and Folk.person(world, c.pid).get("state", "") == "missing":
			Folk.find(world, Folk.person(world, c.pid))
			did("found")
			break
		"wayfarers":
			for h in world.s.hamlets: if not h.get("met", false):
				h["met"] = true
				ui.marker = h.pos
				say("They draw it on your wrist: %s. Your map has a mark on it now." % h.name, Color.AQUAMARINE)
				break
		"riders":
			stain(-8.0 * Brotherhoods.rank(hero.h, id), "")
			say("Two Riders sit down on either side of you, in front of everyone.", Color.LIGHT_GREEN)
		"lantern":
			Siege.fort(world, t).known.append(nation())
			say("\"%s. Now have it mended, and do not ask me about anybody else's.\"" % Siege.FLAWS[t.fort.flaw].text.capitalize(), Color.KHAKI)

func treat_scar(i: int, free := false) -> void:
	if hero.h.get("scars", []).size() <= i: return
	if not free:
		pass_time(24.0)
		did("heal", "scar")
	var s: Dictionary = hero.h.scars.pop_at(i)
	hero.refresh(world)
	say("%s: gone, or as good as. You find you miss it a little." % Crafts.SCARS[s.kind].name, Color.LIGHT_GREEN)

func forge(t: Dictionary) -> void: # arms for a garrison, by your own hand
	pass_time(5.0)
	var n := 14.0 + 7.0 * craft("smithing")
	t["aid"] = world.s.hour
	t.garrison = minf(t.garrison + n, world.full(t) * 1.7)
	did("forge", str(t.id))
	say("%d pike heads, some of them straight. +%d influence" % [n, gain_influence(3.0 + n * 0.05)], Color.LIGHT_GREEN)
func temper(it: Dictionary) -> void:
	pass_time(5.0)
	var by: float = 0.015 * craft("smithing") - it.get("temper", 0.0)
	it["dmg"] = roundf(it.dmg * (1.0 + by) * 10.0) / 10.0
	it["temper"] = it.get("temper", 0.0) + by
	did("forge", str(it.uid))
	hero.refresh(world)
	say("%s comes out of the water singing" % it.name, Color.LIGHT_GREEN)
func carve(it: Dictionary, verb: String) -> void:
	if not pay(150): return
	it["word"] = verb
	say("\"%s\" is in the steel now. It will answer you wherever the stone is." % verb.capitalize(), Color.AQUAMARINE)
func brew(kind: String) -> void:
	hero.h.herbs -= 3
	var n := 1 + int(craft("alchemy") >= 3) + int(craft("alchemy") >= 7)
	hero.h.potions[kind] += n
	did("brew", kind)
	say("%d %s potion%s, and a smell that will follow you" % [n, kind, "" if n == 1 else "s"], Color.PLUM)
func physic(t: Dictionary) -> void: # a town with the fever
	pass_time(8.0)
	hero.h.herbs -= 6
	did("heal", str(t.id))
	did("brew", "physic")
	t["mood"] = minf(t.get("mood", 0.5) + 0.15, 1.0)
	t.refugees = maxf(t.refugees - 10.0, 0.0)
	for p in Folk.town(world, t.id).people: if p.want.get("kind", "") == "fever": Folk.remember(world, p, "You sat up with ours all night.", 25.0)
	for p in Folk.town(world, t.id).people: if p.want.get("kind", "") == "fever": p.want = {}
	t["last_deed"] = "sat up with the sick"
	say("By morning four of them are asking for breakfast. +%d influence" % gain_influence(10.0), Color.LIGHT_GREEN)
func plant_rumour(t: Dictionary) -> void:
	pass_time(4.0)
	t["rumoured"] = world.s.hour
	t["mood"] = maxf(t.get("mood", 0.5) - 0.14, 0.0)
	if t.has("siege"): t.siege.will = maxf(t.siege.will - 0.08, 0.0)
	did("speak", "rumour%d" % t.id)
	say("By evening somebody tells it to you, with improvements.", Color.KHAKI)
func buy_share(c: Dictionary) -> void:
	if not pay(100): return
	c["share"] = 100.0
	did("share", str(c.id))
	say("A hundred gold, on a cart, on a road, in a war.", Color.WHEAT)

## Falling is not the end. Sometimes it is a ditch, and somebody's barn. Sometimes it is a cell.
func woke_elsewhere(lost: int) -> bool:
	var here: Vector2 = field.flat(field.player.position)
	var d: int = world.s.diff
	if d > 0 and rng.randf() < 0.4:
		var k := Crafts.scar(hero.h, rng)
		if k != "":
			hero.h.get_or_add("scars", []).append({"kind": k, "h": world.s.hour})
			hero.refresh(world)
			say("You will carry this one: %s. %s" % [Crafts.SCARS[k].name.to_lower(), Crafts.SCARS[k].desc], Color.SALMON)
	var foe := world.nearest_sett(here, func(t): return world.at_war(t.owner, nation()) and t.type > 0 and t.battle < 0)
	if d > 0 and hero.h.get("taken_by", -1) >= 0 and not foe.is_empty() and foe.pos.distance_to(here) < world.far(900.0) and rng.randf() < 0.35:
		hero.h.taken_by = -1
		field.place_player(foe.pos + Vector2(0, 7))
		say("You wake in %s, %d gold lighter, with a chain on." % [foe.name, lost], Color.SALMON)
		jail(foe, [], 2.0)
		return true
	var h: Dictionary = {}
	for x in world.s.hamlets: if x.empty <= 0.0 and x.pos.distance_to(here) < world.far(450.0) and (h.is_empty() or x.pos.distance_to(here) < h.pos.distance_to(here)): h = x
	if h.is_empty() or rng.randf() < 0.4: return false
	h["met"] = true
	field.place_player(h.pos + Vector2(0, 7))
	say("You wake in a barn in %s, %d gold lighter. %s found you in a ditch, and says you talk in your sleep." % [h.name, lost, h.face], Color.KHAKI)
	return true

# ---------------------------------------------------------------- crowns, keys and warrants
func stain(by: float, why: String) -> void: # your standing with the Assize
	var was: float = world.s.get("warrant", 70.0)
	world.s["warrant"] = clampf(was - by, -20.0, 100.0)
	if by > 0.0: say("The Assize writes it down: %s" % why, Color.SALMON)
	if was > 0.0 and world.s.warrant <= 0.0:
		say("Your warrant is broken. No council will hear you, no hearthstone but your own will answer you, and somebody has been paid to find you.", Color.TOMATO)
		hero.refresh(world)
	elif was <= 0.0 and world.s.warrant > 0.0: hero.refresh(world)
func outlaw() -> bool: return world.s.get("warrant", 70.0) <= 0.0
func warrant_words() -> String:
	var q: float = world.s.get("warrant", 70.0)
	return "Your warrant is broken. Any Freehand may collect the price on you" if q <= 0.0 else "The Assize wants a word with you" if q < 45.0 else "Your warrant is good" if q < 85.0 else "Your warrant opens gates by itself"

func take_keys(t: Dictionary, from: int) -> void: # a place has fallen, and it was your doing
	if t.owner != nation() or world.s.has("peace"): return
	if world.nation(nation()).has("own"): return
	Custody.open(world, t, nation(), from)
	ui.open_custody()

func custody_night() -> bool: # called while you stand in the place you hold
	if not Custody.due(world) or field == null or field.live or ui.panel.visible: return false
	var t: Dictionary = world.s.setts[Custody.current(world).sid]
	if t.pos.distance_to(field.flat(field.player.position)) > World.radius(t) + 30.0 or in_danger(): return false
	ui.open_custody()
	return true
func in_danger() -> bool: return field != null and field.in_danger

func keys(how: String, gaol: bool) -> void:
	var said := Custody.answer_keys(world, how, gaol)
	if said != "": say(said, Color.WHEAT)
	if gaol: say("One of them kept the treasury's second ledger. +%d gold" % earn(Custody.current(world).gold), Color.GOLD)
	hero.h["honour"] = hero.h.get("honour", 0.0) + 6.0

func sack_town() -> void:
	var t: Dictionary = world.s.setts[Custody.current(world).sid]
	world.s.erase("custody")
	sack(t, "sack")
	stain(25.0, "three days in %s" % t.name)

func hand_over(to: String, terms: Array) -> void:
	say(Custody.settle(world, to, terms), Color.LIGHT_GREEN)
	stain(-6.0 - 3.0 * terms.size(), "")
	gain_influence(8.0 if to == "sponsor" else 0.0)
	if to == "back":
		for q in Court.of(world, nation()).seats: q.regard -= 6.0
		say("Your own council will want a word. The other side is already having one.", Color.WHEAT)
	on_control_changed()

func enforce(c: Dictionary, how: Dictionary) -> void:
	pass_time(how.hours)
	if Custody.enforce(world, c, how):
		did("enforce", str(c.id))
		christen("word", world.s.setts[c.sid].name)
		say("They read the paper twice. Then they do what it says. +%d influence" % gain_influence(12.0), Color.LIGHT_GREEN)
		stain(-5.0, "")
		hero.h["honour"] = hero.h.get("honour", 0.0) + 8.0
	else: say("\"Paper,\" says the Warden, and goes back to lunch.", Color.SALMON)

## Keep it. The first crown on a Whole head in four hundred years.
func keep_crown() -> void:
	var q := Custody.current(world)
	var t: Dictionary = world.s.setts[q.sid]
	var old := nation()
	world.s.erase("custody")
	var id := Realms.found(world, "%s's Realm" % str(hero.h.name).split(" ")[0], t.name, Color(0.62, 0.35, 0.8), [t.id], hero.h.name)
	world.nation(id)["own"] = true
	for n in Realms.living(world): if n.id != id:
		if Crowns.on(world) and Crowns.touch(world, n.id, id) == 0: # too far off to come and object
			world.s.truces[Realms.pair(n.id, id)] = INF
			continue
		world.s.truces.erase(Realms.pair(n.id, id))
		for m in Realms.living(world): if m.id != id and m.id > n.id: Realms.sign_truce(world, n.id, m.id, 25.0, "to deal with you first")
	Chamber.rise(world, "Kept a town, and with it the chair of nobody's council.")
	world.s.player_nation = id
	hero.h["old_pledge"] = {"nation": old, "until": world.s.hour + 72.0}
	stain(40.0, "keeping what the Statute says nobody Whole may keep")
	for a in world.s.armies: if a.nation == id: a.known = true
	say("In the morning the banner has taken root. Everybody can feel it. Everybody is coming.", Color.GOLD)
	world.s.version += 1
	on_control_changed()

func pledge(nat: int) -> void:
	var old := nation()
	if Unsworn.now(hero.h): # there was nothing to leave
		hero.h.erase("unsworn")
		world.s.player_nation = nat
		world.s.version += 1
		on_control_changed()
		field.sync_retinue()
		say("\"There,\" says the clerk, and rules a line under it. You are pledged to the %s." % world.nation(nat).name, Color.AQUAMARINE)
		return
	hero.h["old_pledge"] = {"nation": old, "until": world.s.hour + 72.0}
	for q in Court.of(world, old).seats: q.regard -= 25.0
	Chamber.rise(world, "Gave up the seal with the pledge it rested on.")
	world.s.player_nation = nat
	world.s.petitions = world.s.petitions.filter(func(p): return p.nation != old)
	stain(12.0, "leaving a pledge before midwinter") if Country.season(world) != 3 else null
	hero.h.contracts = hero.h.contracts.filter(func(c): return not c.type in ["slay", "scout", "stores", "raise", "walls", "cause", "wreck", "post", "master", "mole"])
	world.s.version += 1
	on_control_changed()
	field.sync_retinue()
	say("You are pledged to the %s. The old gifts will take three days to leave you." % world.nation(nat).name, Color.AQUAMARINE)

func hearing_odds() -> float: return clampf(0.3 + 0.025 * craft("speech") + 0.08 * maxi(Brotherhoods.rank(hero.h, "riders"), 0) + hero.h.get("honour", 0.0) * 0.006 + hero.h.attrs.presence * 0.02 + Court.seat(world, nation(), "Justiciar").regard * 0.004 + 0.02 * hero.h.get("buried", 0) / 50.0, 0.05, 0.95)
func hearing() -> void:
	pass_time(24.0)
	if rng.randf() < hearing_odds():
		stain(world.s.warrant - 65.0, "")
		say("\"The warrant is restored, with a note.\" You are not shown the note.", Color.LIGHT_GREEN)
	else:
		pay(mini(hero.h.gold, 200))
		stain(-10.0, "")
		say("Two hundred gold and an apology to every town named in the docket. It is something.", Color.WHEAT)

func please_seat(seat: Dictionary) -> void:
	Court.please(world, nation(), seat, hero.h)
	say("%s, the %s, will remember who brought it" % [seat.name, seat.seat], Color.LIGHT_GREEN)

func peace_talk(other: int, chosen: Array) -> void:
	var odds := Court.talk(world, nation(), other, chosen, hero.h)
	did("table", str(other))
	pass_time(6.0)
	if "captive" in chosen:
		var held: Array = world.s.captives.filter(func(c): return c.nation == other)
		if not held.is_empty():
			world.s.captives.erase(held[0])
			Captains.send_home(world, held[0], 1.0)
			Court.recall(world, nation(), other, "sent %s home without a price" % held[0].name, 0.12)
	hero.h["talked"] = world.s.hour
	if rng.randf() < odds and Realms.sign_truce(world, nation(), other, 14.0 + rng.randi_range(0, 10), "after a long night at one table"):
		Court.recall(world, nation(), other, "signed at your table", 0.1)
		stain(-8.0, "")
		say("Nobody shakes hands. Everybody signs. +%d influence" % gain_influence(20.0), Color.GOLD)
	else: say("They thank you for coming a long way", Color.WHEAT)

func duel(q: Dictionary) -> void:
	ui.close()
	var p: Vector3 = field.player.position + Vector3(-sin(field.player.yaw), 0, -cos(field.player.yaw)) * 11.0
	var skill: String = {"knight": "bulwark", "reaver": "great", "ranger": "archery", "pyromancer": "fire", "stormfrost": "storm", "warpriest": "faith", "nightblade": "shadow", "captain": "command"}[q["class"]]
	var a: Actor = field.spawn("t_" + skill, Actor.MONSTER, p, 0.85 + 0.035 * q.level)
	a.make_boss()
	a.rival = q.id
	a.post = p
	q.state = "duel"
	q.until = world.s.hour + 6.0
	say("%s bows, and draws" % q.name, Color.ORANGE)

func duel_won(id: int) -> void: ui.call_deferred("open_duel", Rivals.by_id(world, id))
func duel_end(q: Dictionary, spare: bool) -> void:
	Rivals.beaten(world, q, spare)
	did("duel", str(q.id))
	did("spare" if spare else "murder", str(q.id))
	christen("duel", q.name)
	Crafts.show(hero.h, Crafts.of_rival(q))
	q.met = true
	hero.gain_level_xp(60.0 + q.level * 6.0)
	hero.h["dread"] = hero.h.get("dread", 0.0) + (3.0 if spare else 15.0)
	hero.h["honour"] = hero.h.get("honour", 0.0) + (6.0 if spare else -10.0)
	Keepsakes.duel(q, spare)
	say("%s gets up slowly, and laughs" % q.name if spare else "Another Freehand is dead, and it was you", Color.KHAKI if spare else Color.SALMON)

func rival_drink(q: Dictionary) -> void:
	q["drank"] = world.s.hour
	var wv := Crafts.of_rival(q)
	if Crafts.show(hero.h, wv): say("%s shows you a thing they do: %s. %s" % [q.name, Crafts.WEAVES[wv].name, Crafts.WEAVES[wv].desc], Color.AQUAMARINE)
	q.regard = minf(q.regard + 12.0, 100.0)
	for x in world.s.setts: if x.pos.distance_to(q.pos) < world.far(900.0) and x.has("fort") and not nation() in x.fort.known and world.at_war(x.owner, nation()):
		x.fort.known.append(nation())
		say("\"%s? %s. Everybody who has tried it knows.\"" % [x.name, Siege.FLAWS[x.fort.flaw].text.capitalize()], Color.KHAKI)
		return
	say("\"I heard you were taller.\"", Color.KHAKI)

func rival_hire(q: Dictionary) -> void:
	if not pay(rival_price(q)): return
	q.nation = nation()
	q.regard += 5.0
	q.until = world.s.hour + 24.0
	say("%s takes your side's pledge. Every siege they ride to will feel it." % q.name, Color.LIGHT_GREEN)
func rival_price(q: Dictionary) -> int: return int(180.0 + q.level * 22.0 - q.regard * 1.5)

func congress_push(o: Dictionary, clauses: Array) -> void:
	pass_time(10.0)
	if not world.s.has("congress"): return
	if rng.randf() < o.odds:
		Congress.settle(world, o, clauses)
		on_control_changed()
	else:
		world.s.congress["tries"] = world.s.congress.get("tries", 0) + 1
		say("Three chairs go over. Somebody will have to start again tomorrow.", Color.SALMON)
		if world.s.congress.tries >= 3:
			world.s.erase("congress")
			world.s["walked_out"] = world.s.hour
			say("They walk out. The war goes on until they are more tired than this.", Color.TOMATO)

# ---------------------------------------------------------------- people who have names
func witness(at: Vector3) -> Dictionary: # {pid, face}: who saw that, if anybody did
	var best := {"pid": -1, "face": false, "seen": false}
	for a in field.actors:
		if a.dead or not a.calm or a == field.player: continue
		var d: float = a.position.distance_to(at)
		if d > 17.0 or rng.randf() > (1.0 - d / 19.0) * (0.95 if World.daylight(world.s.hour) else 0.4) * (1.0 - minf(hero.st("stealth"), 0.75)): continue
		if not best.seen or a.pid >= 0: best = {"pid": a.pid, "face": d < 7.0, "seen": true}
	return best

func crime(sid: int, kind: String, worth: float, at: Vector3) -> bool: # true when somebody saw
	var saw := witness(at)
	var c := Law.commit(world, sid, kind, worth, hero.h.get("cloak", 0), saw.face, saw.pid if saw.pid >= 0 else 0 if saw.seen else -1)
	if saw.seen:
		say("Somebody saw you", Color.SALMON)
		Folk.remember(world, Folk.person(world, saw.pid), "I saw what you did.", -25.0) if saw.pid >= 0 else null
	hero.h["dread"] = hero.h.get("dread", 0.0) + (12.0 if kind == "murder" else 1.0)
	hero.h["honour"] = hero.h.get("honour", 0.0) - (20.0 if kind == "murder" else 3.0)
	return c.state == "open"

func pick_odds() -> float: return clampf(0.3 + 0.03 * craft("larceny") + 0.03 * maxi(Brotherhoods.rank(hero.h, "quiet"), 0) + hero.lvl("shadow") * 0.012 + hero.st("stealth") * 0.4 + hero.h.attrs.agility * 0.01, 0.1, 0.95)
## A hand in a pocket. `who`: the named person, or {} for somebody you have never seen. True when it went well.
func rob(p: Dictionary, bonus := 0.0) -> bool:
	var hh := Folk.house(world, p) if not p.is_empty() else {}
	var worth := clampf(hh.purse * 0.3, 2.0, 30.0) if not hh.is_empty() else rng.randf_range(3.0, 14.0)
	if rng.randf() < pick_odds() + bonus:
		if not hh.is_empty(): hh.purse -= worth
		hero.h.gold += int(worth)
		hero.gain("shadow", 15.0, world)
		did("pocket", str(p.get("id", -1)))
		say("+%d gold" % worth, Color.GOLD)
		if not p.is_empty() and p.get("at", p.sid) == p.sid and field: field.prowl.lift_key(p.sid, p.hh)
		return true
	if p.is_empty(): return false
	Folk.remember(world, p, "You had your hand in my coat.", -40.0)
	Law.commit(world, p.get("at", p.sid), "theft", worth, hero.h.get("cloak", 0), true, p.id)
	say("%s has you by the wrist. \"Thief!\"" % p.name, Color.SALMON)
	return false

## The one who buys what nobody else will, and knows what they would like to have next.
func fence_deeds(sid: int) -> Array:
	var t: Dictionary = world.s.setts[sid]
	var out := []
	var like: float = Lanes.rec(t).get("like", 0.0) if Lanes.has(t) else 0.0
	var goods: Array = Swag.list(hero.h)
	var put := func(text: String, what: Callable, note := "", block := "") -> void: out.append({"text": text, "note": note, "block": block, "do": what})
	for c in hero.h.contracts.duplicate(): if c.type == "lift" and not c.has("guild") and c.sid == sid and Swag.holds(hero.h, c): put.call("Hand over %s" % c.item, func():
		Swag.deliver(hero.h, c)
		world.s.setts[sid]["lifted"] = c.week
		did("burgle", c.text)
		finish(c, "It goes under the counter without a word.")
		ui.refresh())
	var sale := goods.filter(func(g): return not g.has("job"))
	var all := 0
	for g in sale: all += Swag.offer(world, t, g, craft("larceny"), like)
	if sale.size() > 1: put.call("Sell them everything: %d gold" % all, func():
		hero.h.gold += all
		for g in sale: goods.erase(g)
		Sfx.play("coin")
		ui.refresh())
	for g in sale:
		var n := Swag.offer(world, t, g, craft("larceny"), like)
		put.call("Sell %s: %d gold" % [g.name, n], func():
			hero.h.gold += n
			goods.erase(g)
			Sfx.play("coin")
			ui.refresh(), "They would be recognised on the way home. In another town they are worth more." if g.sid == sid and Swag.hot(world, g) else "")
	var k := Swag.job(world, t, field.town_plan(t), field.prowl.homes(sid)) if field else {}
	if not k.is_empty() and not hero.h.contracts.any(func(c): return c.text == k.text):
		put.call("\"I might know somebody.\" %s: %d gold%s" % [k.item.left(1).to_upper() + k.item.substr(1), k.gold, ", %d influence" % k.inf if k.inf > 0 else ""], func():
			accept(k)
			ui.refresh(), "%s. There is %s on that door.%s" % [k.text, Locks.title(k.grade), " Somebody on our side is asking." if k.inf > 0 else ""], "You have enough to do" if hero.h.contracts.size() >= 6 else "")
	put.call("Three picks: %d gold" % (Locks.PICK_PRICE * 3), func():
		hero.h.gold -= Locks.PICK_PRICE * 3
		hero.h["picks"] = Locks.carried(hero.h) + 3
		ui.refresh(), "You have %d." % Locks.carried(hero.h), "You have not got the gold" if hero.h.gold < Locks.PICK_PRICE * 3 else "You have as many as you can keep quiet" if Locks.carried(hero.h) + 3 > Locks.MOST else "")
	return out

## What you can do with somebody: [{text, note, block, do}]
func person_deeds(p: Dictionary) -> Array:
	var out := thread_deeds("pid", p.id) + Keepsakes.person(p)
	var put := func(text: String, what: Callable, block := "", note := "") -> void: out.append({"text": text, "do": what, "block": block, "note": note})
	var here: int = p.get("at", p.sid)
	if p.state == "taken":
		put.call("Pay for their freedom: 60 gold", free_person.bind(p, "gold"), "You have not got 60 gold" if hero.h.gold < 60 else "")
		put.call("Come back for them after dark (%d%%)" % (pick_odds() * 100), free_person.bind(p, "night"), "It is still light" if World.daylight(world.s.hour) else "")
		return out
	if p.state == "hurt":
		put.call("Take them home: a day on the road", free_person.bind(p, "cart"))
		return out
	match p.want.get("kind", ""):
		"find":
			var lost := Folk.person(world, p.want.who)
			var mine: bool = hero.h.contracts.any(func(c): return c.get("pid", -1) == lost.id)
			if lost.state == "missing" and lost.has("found_dead"): put.call("Tell them", tell_family.bind(p, lost))
			elif not mine: put.call("I will look for %s" % lost.name, take_search.bind(p, lost))
		"debt": put.call("Lend them 40 gold", help_person.bind(p), "You have not got 40 gold" if hero.h.gold < 40 else "")
		"grain": put.call("Hand over 20 grain", help_person.bind(p), "You carry no grain" if hero.h.get("grain", 0) < 20 else "")
		"fever": put.call("Give them 2 herbs", help_person.bind(p), "You need two bundles of herbs" if hero.h.herbs < 2 else "")
		"son": put.call("Speak to the captain: 6 influence", help_person.bind(p), "They would not listen to you yet" if hero.h.influence < 6 else "The captain does not answer to your side" if world.s.setts[here].owner != nation() else "")
		"letter": put.call("Carry the letter to %s" % world.s.setts[p.want.sid].name, take_letter.bind(p), "You have it already" if hero.h.contracts.any(func(c): return c.get("pid", -1) == p.id) else "")
		"feud":
			var other := Folk.person(world, p.rival)
			put.call("\"You are right.\"", settle_feud.bind(p, other, true))
			put.call("\"Stop. Both of you.\" (%d%%)" % (feud_odds() * 100), settle_feud.bind(p, other, false))
		"thief":
			var saw: Array = Folk.town(world, p.sid).people.filter(func(o): return o.saw.any(func(s): return s.get("who", -1) == p.want.who and s.get("heard", false)))
			if saw.is_empty(): put.call("I will ask around", say.bind("Somebody will have seen something. Ask people whether they saw anything.", Color.WHEAT))
			else:
				var who := Folk.person(world, p.want.who)
				put.call("\"It was %s.\"" % who.name, name_thief.bind(p, who, true))
				put.call("\"Leave it. They were hungry. I will pay for it: 25 gold\"", name_thief.bind(p, who, false), "You have not got 25 gold" if hero.h.gold < 25 else "")
	for s in p.saw:
		if not s.get("heard", false): put.call("\"Seen anything lately?\"", func():
			s["heard"] = true
			say("\"%s\"" % s.text, Color.KHAKI))
		break
	var last: float = p.get("worked", -99.0)
	if p.age > 15 and not p.trade in ["child", "parent", "widow"]: put.call("Work a shift beside them: 5 hours, 12 gold", work_shift.bind(p), "They have had enough of your help for one day" if world.s.hour < last + 20.0 else "" if World.daylight(world.s.hour) else "Not at this hour")
	if p.has("master") and not p.master in hero.h.get("mastered", []):
		put.call("Ask %s to teach you %s properly: a day, %d gold" % [p.name.split(" ")[0], Crafts.LIST[p.master].name, master_price(p.master)], learn_from.bind(p),
			"\"Come back when you know what you do not know.\" You need rank 3" if craft(p.master) < 3 else "You have not got the gold" if hero.h.gold < master_price(p.master) else "", "One of the two people alive who know it to the end.")
	var pup := School.pupil(world, p.id)
	if pup.is_empty() and p.age > 15 and p.state == "here":
		for l in hero.h.get("lessons", []):
			put.call("Teach them %s: 6 hours" % l.name, teach.bind(p, l), "\"From you? We have hardly met.\"" if p.regard < 10.0 else "The word has gone out of it. You would be teaching them the shape of a thing" if School.strength(world, l, nation()) < 1.0 else "", School.KINDS[l.kind].text)
	elif not pup.is_empty():
		var mine := School.lesson(hero.h, pup.lesson.kind)
		if pup.change != "": put.call("\"I hear you do it differently now.\"", say.bind("\"It was good. It was not finished.\" In %s %s." % [world.s.setts[p.sid].name, pup.change], Color.KHAKI))
		if not mine.is_empty() and School.strength(world, mine, nation()) < 1.0: put.call("\"Show me how it goes. I have lost it.\" 6 hours", relearn.bind(p, pup))
	if p.regard >= 35.0 and p.secret != "" and not p.get("told", false): put.call("\"Tell me something nobody knows.\"", func():
		p["told"] = true
		say("%s %s." % [p.name, p.secret], Color.KHAKI)
		if p.secret.begins_with("saw who"): _tell_flaw(here))
	put.call("Pick their pocket (%d%%)" % (pick_odds() * 100), rob.bind(p))
	return out

func _tell_flaw(sid: int) -> void:
	var f := Siege.fort(world, world.s.setts[sid])
	if not nation() in f.known: f.known.append(nation())
	say("And they know this about the walls: %s." % Siege.FLAWS[f.flaw].text, Color.KHAKI)

func _thanked(p: Dictionary, what: String, regard: float) -> void:
	p.want = {}
	Folk.remember(world, p, what, regard)
	var f := Folk.person(world, p.friend)
	if not f.is_empty(): Folk.remember(world, f, "%s told me what you did for them." % p.name.split(" ")[0], regard * 0.3)
	var t: Dictionary = world.s.setts[p.sid]
	t["mood"] = minf(t.get("mood", 0.5) + 0.03, 1.0)
	t["last_deed"] = what
	hero.h["honour"] = hero.h.get("honour", 0.0) + 2.0
	say("%s will remember. +%d influence" % [p.name, gain_influence(3.0)], Color.LIGHT_GREEN)

func help_person(p: Dictionary) -> void:
	var hh := Folk.house(world, p)
	match p.want.kind:
		"debt":
			pay(40)
			hh.purse += 40.0
			hh["owes"] = world.s.hour + 24.0 * 12.0
			_thanked(p, "You lent us forty gold when nobody else would.", 30.0)
		"grain":
			hero.h.grain -= 20
			world.s.setts[p.sid].food += 20.0
			hero.h.gold += grain_price(p.sid)
			_thanked(p, "You brought grain when the stones were still.", 25.0)
		"fever":
			hero.h.herbs -= 2
			_thanked(p, "The little one is up and shouting. That was your herbs.", 40.0)
		"son":
			hero.h.influence -= 6
			world.s.setts[p.sid].garrison = maxf(world.s.setts[p.sid].garrison - 1.0, 0.0)
			_thanked(p, "He is asleep upstairs. He should be on that wall, and he is not.", 45.0)

func feud_odds() -> float: return clampf(0.35 + 0.025 * craft("speech") + hero.h.attrs.presence * 0.03 + hero.lvl("command") * 0.005, 0.1, 0.95)
func settle_feud(p: Dictionary, other: Dictionary, side: bool) -> void:
	if side:
		_thanked(p, "You took my side about the fence.", 18.0)
		Folk.remember(world, other, "You took their side about the fence.", -18.0)
	elif rng.randf() < feud_odds():
		_thanked(p, "We share the fence now. You did that.", 22.0)
		Folk.remember(world, other, "We share the fence now. You did that.", 22.0)
		p.rival = p.friend
	else:
		p.want = {}
		Folk.remember(world, p, "You told me to stop. I did not ask for a sermon.", -8.0)

func name_thief(p: Dictionary, who: Dictionary, tell: bool) -> void:
	if tell:
		who.state = "jailed"
		who["until"] = world.s.hour + 24.0 * 10.0
		who["truth"] = "hurt"
		who["since"] = world.s.hour
		_thanked(p, "You found out who had been in my store.", 25.0)
		for o in Folk.family(world, who): Folk.remember(world, o, "You gave %s to the watch. We were hungry." % who.name.split(" ")[0], -50.0)
	else:
		pay(25)
		_thanked(p, "You paid for what was taken, and would not say whose hands they were.", 12.0)
		Folk.house(world, who).purse += 15.0
		Folk.remember(world, who, "You knew it was me, and you paid.", 60.0)

func work_shift(p: Dictionary) -> void:
	p["worked"] = world.s.hour
	pass_time(5.0)
	hero.h.gold += 12
	Folk.house(world, p).purse += 6.0
	Folk.remember(world, p, {"carter": "You loaded that wagon wrong, twice, and stayed to do it again.", "smith": "You held the tongs. Not well.", "baker": "You burnt one tray. We ate it anyway."}.get(p.trade, "You worked a day here and did not complain."), 9.0)
	say("Five hours, sore hands, 12 gold. %s nods at you." % p.name, Color.KHAKI)

# ---------------------------------------------------------------- the missing carter
func take_search(p: Dictionary, lost: Dictionary) -> void:
	if hero.h.contracts.size() >= 6:
		say("Six contracts are enough for anyone", Color.GRAY)
		return
	hero.h.contracts.append({"type": "find", "pid": lost.id, "asked": p.id, "gold": 25, "inf": 6, "from": p.sid, "text": "Find %s, carter of %s" % [lost.name, world.s.setts[p.sid].name]})
	Folk.remember(world, p, "You said you would look.", 6.0)
	ui.map_dirty = true

func hear_witness(h: Dictionary) -> void:
	var s: Dictionary = h.saw[0]
	s["heard"] = true
	say("\"%s\"" % s.text, Color.KHAKI)
	Folk.find(world, Folk.person(world, s.pid))
	ui.map_dirty = true

func bury_carter(p: Dictionary) -> void:
	pass_time(2.0)
	p["found_dead"] = true
	say("You bury %s where the wheel ruts end. Someone at home does not know yet." % p.name, Color.LIGHT_GRAY)

func tell_family(p: Dictionary, lost: Dictionary) -> void:
	Folk.dead(world, lost, "on the road, and was buried properly")
	_thanked(p, "You came back to tell us, and you did not send a letter.", 40.0)
	_found(lost)

func free_person(p: Dictionary, how: String) -> void:
	var at: int = p.get("at", p.sid)
	match how:
		"gold": pay(60)
		"cart": pass_time(10.0)
		"night": if rng.randf() > pick_odds():
			say("A lantern, a shout, and you are over the wall alone", Color.SALMON)
			Law.commit(world, at, "escape", 40.0, hero.h.get("cloak", 0), true, -1)
			return
	Folk.home(world, p, {"gold": "bought back by a stranger", "cart": "on a stranger's cart", "night": "over a wall, in the dark"}[how])
	Folk.remember(world, p, "You came and got me.", 70.0)
	for o in Folk.family(world, p): Folk.remember(world, o, "You brought %s home." % p.name.split(" ")[0], 55.0)
	var t: Dictionary = world.s.setts[p.sid]
	t["mood"] = minf(t.get("mood", 0.5) + 0.05, 1.0)
	t["last_deed"] = "brought %s home" % p.name
	hero.h["honour"] = hero.h.get("honour", 0.0) + 5.0
	_found(p)

func _found(p: Dictionary) -> void:
	for c in hero.h.contracts.duplicate(): if c.get("pid", -1) == p.id and c.type == "find":
		hero.h.contracts.erase(c)
		did("found", str(p.id))
		say("%s.  +%d gold, +%d influence" % [c.text, earn(c.gold), gain_influence(c.inf)], Color.GOLD)
		hero.gain_level_xp(40.0)

func search_spot(c: Dictionary) -> Dictionary: # where the search stands now
	var p := Folk.person(world, c.pid)
	var h: Dictionary = world.s.hamlets[p.hamlet] if p.get("hamlet", -1) >= 0 else {}
	if p.state == "missing" and p.has("found_dead"): return {"pos": world.s.setts[p.sid].pos, "sid": p.sid, "name": "tell the family"}
	if p.state == "missing" and not h.is_empty() and h.get("saw", []).any(func(s): return s.pid == p.id and s.get("heard", false)): return {"pos": p.pos, "name": "where the wagons were stopped"}
	if p.state == "taken": return {"pos": world.s.setts[p.at].pos, "sid": p.at, "name": world.s.setts[p.at].name}
	if p.state in ["missing", "hurt"] and not h.is_empty(): return {"pos": h.pos, "name": h.name, "rough": p.state == "missing"}
	return {"pos": world.s.setts[p.sid].pos, "sid": p.sid, "name": world.s.setts[p.sid].name}

func take_letter(p: Dictionary) -> void:
	accept({"type": "courier", "sid": p.want.sid, "pid": p.id, "gold": 18, "inf": 3, "text": "Carry a letter from %s to %s" % [p.name, world.s.setts[p.want.sid].name], "from": p.sid})
	_thanked(p, "You took my letter.", 14.0)

# ---------------------------------------------------------------- work for the town
func town_jobs(t: Dictionary) -> Array:
	var out := []
	var spent := "You have done your share here today" if world.s.hour < t.get("jobbed", -99.0) + 16.0 else ""
	var add := func(id: String, text: String, note: String, block := "") -> void: out.append({"text": text, "note": note, "block": spent if spent != "" else block, "do": do_job.bind(t, id)})
	add.call("round", "Walk the night round with the watch: 5 hours, 30 gold", "Lanterns, cold feet, and now and then somebody on a roof.", "The round starts after dark" if World.daylight(world.s.hour) else "")
	if t.food < Logistics.STORAGE[t.type] * 0.45: add.call("queue", "Calm the queue at the granary: 3 hours", "It has been getting louder since morning.")
	if t.refugees > 8.0: add.call("refugees", "Find roofs for %d people from the country: 4 hours, 30 gold" % t.refugees, "They have been sleeping in the market.", "You have not got 30 gold" if hero.h.gold < 30 else "")
	if t.type > 0 and Siege.fort(world, t).walls.min() < 0.95: add.call("mortar", "Find out who has been selling the wall's mortar: 5 hours", "The wall is thinner than the ledger says.")
	return out

func do_job(t: Dictionary, id: String) -> void:
	t["jobbed"] = world.s.hour
	var way := clampf(0.45 + 0.025 * craft("speech") + hero.h.attrs.presence * 0.03, 0.2, 0.95)
	var mood := 0.05
	match id:
		"round":
			pass_time(5.0)
			hero.h.gold += 30
			hero.gain("shadow", 20.0, world)
			var poor: Array = Folk.town(world, t.id).homes.filter(func(h): return h.purse < 0.0)
			if poor.is_empty(): say("A quiet night. +30 gold", Color.KHAKI)
			else:
				var who: Array = Folk.town(world, t.id).people.filter(func(p): return p.hh == poor[0].id and p.state == "here" and p.age > 10)
				if not who.is_empty():
					ui.open_caught(t, who[0])
					return
		"queue":
			pass_time(3.0)
			if rng.randf() < way:
				say("You make them laugh, then you make them line up. Nobody goes home hurt.", Color.LIGHT_GREEN)
				mood = 0.12
			else:
				say("Somebody throws a turnip. It gets worse from there.", Color.SALMON)
				mood = -0.05
		"refugees":
			pass_time(4.0)
			pay(30)
			t.refugees = maxf(t.refugees - 18.0, 0.0)
			t.garrison = minf(t.garrison + 6.0, world.full(t))
			say("Barns, attics, a chapel floor. Six of them ask where they can sign up.", Color.LIGHT_GREEN)
			mood = 0.1
		"mortar":
			pass_time(5.0)
			for i in 4: t.fort.walls[i] = minf(t.fort.walls[i] + 0.12, 1.0)
			say("A clerk, a cousin and a very good price. The mortar goes back in the wall.", Color.LIGHT_GREEN)
	t["mood"] = clampf(t.get("mood", 0.5) + mood, 0.0, 1.0)
	gain_influence(4.0)

func caught(t: Dictionary, p: Dictionary, arrest: bool) -> void:
	if arrest:
		p.state = "jailed"
		p["until"] = world.s.hour + 240.0
		p["truth"] = "hurt"
		p["since"] = world.s.hour
		for o in Folk.family(world, p): Folk.remember(world, o, "You took %s to the cells." % p.name.split(" ")[0], -45.0)
		say("The sergeant is pleased. Nobody else on that street is. +%d influence" % gain_influence(6.0), Color.WHEAT)
	else:
		Folk.remember(world, p, "You had me by the collar, and let go.", 55.0)
		say("You look at the sky until the footsteps stop", Color.KHAKI)

# ---------------------------------------------------------------- the law
var _stopped := -99.0
func stopped(t: Dictionary) -> void: # a guard has had a good look at you
	if t.id >= world.s.setts.size() or not is_same(world.s.setts[t.id], t): return # he was looking at you on another shore, or in another game
	if absf(world.s.hour - _stopped) < 3.0 or ui.panel.visible: return
	var list := Law.wanted(world, t.id)
	if list.is_empty() or Quarters.forgets(world, t.id): return
	_stopped = world.s.hour
	var fit := 0.0
	for c in list: fit = maxf(fit, Law.match_(c, hero.h.get("cloak", 0)))
	if rng.randf() < fit: ui.open_law(t, list)
	else: say("A guard looks at you a moment too long, and walks on", Color.WHEAT)

func law_answer(t: Dictionary, list: Array, how: String) -> void:
	var g := Law.grade(list)
	match how:
		"pay":
			pay(Law.fine(list))
			Law.close(world, list)
			say("Paid, stamped, and written in a book", Color.WHEAT)
		"labour":
			pass_time(10.0 + 10.0 * g)
			for i in Siege.fort(world, t).walls.size(): t.fort.walls[i] = minf(t.fort.walls[i] + 0.06, 1.0)
			Law.close(world, list)
			say("You carry stone until they say stop. The wall is better for it.", Color.WHEAT)
		"run":
			if rng.randf() < clampf(0.35 + hero.lvl("shadow") * 0.008 + hero.st("move") + (0.2 if not World.daylight(world.s.hour) else 0.0), 0.1, 0.9):
				var away := Vector2.from_angle(rng.randf() * TAU)
				field.place_player(t.pos + away * (World.radius(t) + 60.0))
				list[0].face = true
				say("Over the fish stalls, through somebody's kitchen, and out. They know your face now.", Color.KHAKI)
			else: jail(t, list, 2.0)
		"trial":
			pass_time(6.0)
			var odds := trial_odds(t, list)
			if rng.randf() < odds:
				Law.close(world, list)
				say("\"Not shown,\" says the reeve, and looks disappointed.", Color.LIGHT_GREEN)
			else: jail(t, list, 2.0 + 3.0 * g)

func trial_odds(t: Dictionary, list: Array) -> float: # the evidence against you, and who will speak for you
	var o: float = 0.55 + hero.h.attrs.presence * 0.02 + hero.h.get("honour", 0.0) * 0.004
	for c in list: o -= (0.22 if c.face else 0.08) + (0.1 if c.witness > 0 and Folk.person(world, c.witness).get("state", "") == "here" else 0.0)
	o += 0.09 * mini(friends(t.id).size(), 4) + 0.02 * craft("speech")
	return clampf(o, 0.05, 0.95)
func friends(sid: int) -> Array: return Folk.town(world, sid).people.filter(func(p): return p.state == "here" and p.regard >= 40.0)

func jail(t: Dictionary, list: Array, days: float) -> void:
	hero.h["cell"] = {"sid": t.id, "until": world.s.hour + days * 24.0, "cases": list.map(func(c): return c.id)}
	ui.open_cell()

## A cell door, with a bent spoon. The lock is as good as the town is big.
func work_cell_lock() -> void:
	var q: Dictionary = hero.h.cell
	var grade: int = 1 + world.s.setts[q.sid].type
	var had := Locks.carried(hero.h)
	hero.h["picks"] = 2 # they took the good ones
	ui.lockpick.begin(Locks.make(hash([q.sid, q.until]), grade, field.prowl.skill()), "The cell door", func() -> void:
		hero.h["picks"] = had
		leave_cell("out"), func() -> void:
		hero.h["picks"] = had
		_spoon())
func _spoon() -> void:
	hero.h.cell.until += 24.0
	say("They find the spoon. One more day.", Color.SALMON)
	ui.open_cell()

func leave_cell(how: String) -> void:
	var q: Dictionary = hero.h.cell
	var t: Dictionary = world.s.setts[q.sid]
	var list: Array = world.s.get("cases", []).filter(func(c): return c.id in q.cases)
	match how:
		"serve":
			pass_time(maxf(q.until - world.s.hour, 1.0))
			Law.close(world, list)
			say("They give you back your boots. The war did not wait.", Color.WHEAT)
		"friend":
			pass_time(8.0)
			Law.close(world, list, "open")
			Folk.remember(world, friends(t.id)[0], "I left a door open for you. Do not make me sorry.", -20.0)
			say("A door that should be locked, and is not", Color.KHAKI)
		"pick":
			pass_time(6.0)
			if rng.randf() > pick_odds(): return _spoon()
			return leave_cell("out")
		"out":
			Law.commit(world, t.id, "escape", 0.0, hero.h.get("cloak", 0), true, -1)
			hero.gain("shadow", 80.0, world)
			say("Out by the coal chute, black from head to foot", Color.KHAKI)
	hero.h.erase("cell")
	field.place_player(t.pos + Vector2.from_angle(1.0) * (World.radius(t) + 40.0))

func change_cloak(sid: int) -> void:
	if not pay(price(18, sid)): return
	hero.h["cloak"] = (hero.h.get("cloak", 0) + 1) % Law.CLOAKS.size()
	say("You walk out in a %s cloak. Somebody else, from behind." % Law.CLOAKS[hero.h.cloak], Color.KHAKI)

## The first night in a taken town. What you allow your people to do.
func sack(t: Dictionary, how: String) -> void:
	t.erase("sackable")
	match how:
		"hold":
			hero.h["honour"] = hero.h.get("honour", 0.0) + 12.0
			t["mood"] = clampf(t.get("mood", 0.5) + 0.1, 0.0, 1.0)
			t["last_deed"] = "kept the soldiers out of the houses"
			say("You stand in the street all night with your sword across your knees. In the morning somebody brings you bread.", Color.LIGHT_GREEN)
		"sack":
			did("sack")
			for q in Relics.sacked(world, t.id): say("The library burned for a day. Somebody was seen on the road with %s under their coat" % Relics.name_of(q), Color.SALMON)
			for id in Brotherhoods.sacked(world, t.id): say("The house of %s burned with the rest." % Brotherhoods.LIST[id].name, Color.SALMON)
			var gold := 160 + 170 * int(t.type)
			hero.h.gold += gold
			hero.h["honour"] = hero.h.get("honour", 0.0) - 30.0
			hero.h["dread"] = hero.h.get("dread", 0.0) + 30.0
			Folk.stormed(world, t, true)
			t["mood"] = 0.0
			t.food *= 0.5
			t["last_deed"] = "burned the lower town"
			var to := world.nearest_sett(t.pos, func(x): return x.id != t.id)
			to.refugees += 20.0 + 20.0 * t.type
			for x in world.s.setts: if world.at_war(x.owner, nation()) and x.type > 0: x["mood"] = minf(x.get("mood", 0.5) + 0.06, 1.0) # they know now what giving in means
			News.add(world, "sack", "%s was sacked for three days after it fell. Everybody is repeating your name." % t.name, t.pos, {"sid": t.id})
			say("Three days. +%d gold. People will cross the road." % gold, Color.SALMON)

func standing_words() -> String:
	var r := hero.renown()
	var ho: float = hero.h.get("honour", 0.0)
	var d: float = hero.h.get("dread", 0.0)
	return "%s. %s. %s." % ["Nobody has heard of you" if r < 0.12 else "Some have heard your name" if r < 0.4 else "Most people know your name" if r < 0.75 else "Children play at being you",
		"Your word is worth nothing" if ho < -25.0 else "People count their change after you" if ho < 0.0 else "Your word is as good as the next" if ho < 25.0 else "Your word opens doors",
		"Nobody is afraid of you" if d < 12.0 else "Some lower their voice when you come in" if d < 40.0 else "Mothers use you to get children to bed"]

# ---------------------------------------------------------------- the country and its small places
func mend_bridge(b: Dictionary) -> void:
	var hands: int = hero.h.retinue.filter(func(m): return not m.has("away")).size()
	did("bridge", str(b.edge))
	pass_time(4.0)
	if Country.mend(world, b.edge, 0.12 + 0.025 * craft("engineering") + 0.02 * hands):
		say("The last plank goes down. Two towns can reach each other again. +%d influence" % gain_influence(10.0), Color.LIGHT_GREEN)
		for sid in [b.edge.x, b.edge.y]: world.s.setts[sid].trade = minf(world.s.setts[sid].trade + 0.25, 1.0)
	hero.practice("trailcraft", 10)

func break_bridge(b: Dictionary) -> void:
	pass_time(3.0)
	Country.cut(world, b, "broken")
	hero.practice("trailcraft", 6)

## What you can do in a hamlet: [{text, note, block, do}]
func _levy_deeds(h: Dictionary, c: Dictionary) -> Array: # three ways to ask a hamlet for its people
	var n := Seats.comers(h)
	var some := ceili(n * 1.5)
	var ask := func(men: int, home: int, like: float, said: String) -> void:
		c.asked.append(h.id)
		c.men += men
		c["home"] = c.get("home", 0) + home
		Hamlets.like(world, h, like)
		did("speak", "levy%d" % h.id)
		ui.map_dirty = true
		var left: int = world.s.hamlets.filter(func(x): return x.county == h.county and x.empty <= 0.0 and not x.id in c.asked).size()
		say(said + " %d so far. %s" % [c.men, "%d more to ask" % left if left > 0 else "Take them to the war table in %s" % world.s.setts[c.sid].name], Color.LIGHT_GREEN)
	return [{"text": "\"One month. You will be home for your own harvest.\"  (%d come)" % n, "note": "You have been sent to ask %s for people." % h.name, "block": "", "do": ask.bind(n, n, 4.0, "They ask you to say it again, and somebody writes it down.")},
		{"text": "\"Three gold a head, now.\"  (%d come, %d gold)" % [n, n * 3], "note": "They will stay until the war is over.", "block": "You have not got it" if hero.h.gold < n * 3 else "", "do": func(): if pay(n * 3): ask.call(n, 0, 0.0, "It is counted out on a barn door.")},
		{"text": "Read them the order  (%d come)" % some, "note": "It has a seal on it. They cannot say no, and they will remember that they could not.", "block": "", "do": func():
			hero.h["honour"] = hero.h.get("honour", 0.0) - 3.0
			ask.call(some, 0, -22.0, "Nobody argues. Nobody looks at you, either.")}]

func hamlet_deeds(h: Dictionary) -> Array:
	var out := thread_deeds("hamlet", h.id) + Keepsakes.hamlet(h)
	var k: Dictionary = Hamlets.KINDS[h.kind]
	for c in hero.h.contracts: if c.type == "raise" and h.empty <= 0.0 and h.county == world.s.setts[c.sid].county and not h.id in c.asked: out.append_array(_levy_deeds(h, c))
	if h.empty > 0.0: return [{"text": "Leave 20 grain in the barn for when they come home", "note": "They have fled the war. Food brings them back sooner.", "block": "You carry no grain" if hero.h.get("grain", 0) < 20 else "", "do": func():
		hero.h.grain -= 20
		h.empty = maxf(h.empty - 12.0, 0.5)
		Hamlets.like(world, h, 20.0)}]
	if h.trouble != "":
		var why := ""
		match h.trouble:
			"hunger": if hero.h.get("grain", 0) < 20: why = "You carry no grain"
			"debt": if hero.h.gold < 80: why = "You have not got 80 gold"
			"fever": if hero.h.herbs < 2: why = "You need two bundles of herbs"
			"tithe": if hero.h.influence < 8.0: why = "Nobody at the quartermaster's would listen to you yet"
			"wolves": if World.daylight(world.s.hour): why = "Wolves come after dark"
		out.append({"text": Hamlets.TROUBLES[h.trouble].do, "note": Hamlets.TROUBLES[h.trouble].text, "block": why, "do": help_hamlet.bind(h)})
	if h.get("saw", []).any(func(s): return not s.get("heard", false)): out.append({"text": "\"Did anything happen on the road down there?\"", "note": "", "block": "", "do": hear_witness.bind(h)})
	for k2 in world.s.get("folk", {}): for p in world.s.folk[k2].people:
		if p.state == "hurt" and p.get("hamlet", -1) == h.id: out.append({"text": "Take %s home to %s: a day on the road" % [p.name, world.s.setts[p.sid].name], "note": "The carter is in the back room, bored and in pain.", "block": "", "do": free_person.bind(p, "cart")})
	if Tale.on(world) and Book.open(world) and not Book.has_who(world, h.name): out.append({"text": "Ask them to sit up, one night in the year", "note": "", "block": "", "do": field.third.ask_hamlet.bind(h)})
	if h.right >= 25.0 and not h.told: out.append({"text": "Ask what they do not tell strangers", "note": "Every place keeps something back.", "block": "", "do": hear_hamlet.bind(h)})
	var wait: float = h.used + 96.0 - world.s.hour
	out.append({"text": k.offer, "note": "", "block": "Come back in %d hours" % ceili(wait) if wait > 0.0 else "They do not know you well enough" if h.right < 15.0 else "", "do": use_hamlet.bind(h)})
	var from := Hamlets.roofless(world, h)
	if not from.is_empty() and h.houses < Hamlets.MOST:
		var no := "They do not know you well enough" if h.right < 15.0 else "They have one lot to find room for already" if world.s.hour < h.get("came", -999.0) + 96.0 else "Their barn would not feed them" if h.stores < 30.0 else "They have enough to worry about just now" if h.trouble != "" else ""
		out.append({"text": "\"There are people sleeping in the street in %s.\"" % from.name, "note": "%d people from the country have no roof there. Six of them could be here by tonight, and there would be a new house. It takes eight hours.%s" % [from.refugees, " With nine houses they would put up a fence, and send bread and people to the county seat." if h.houses < Hamlets.FENCED else ""], "block": no, "do": bring_home.bind(h, from)})
	if h.houses >= Hamlets.MOST:
		var no := Founding.block(world, h)
		if no == "" and not thread_deeds("hamlet", h.id).is_empty(): no = "Something else here comes first"
		if no == "" and hero.h.gold < Founding.COST: no = "You have not got %d gold" % Founding.COST
		if no == "" and not can_save(): no = "Not now"
		out.append({"text": "\"This is a village. Somebody ought to say so.\"  ·  %d gold" % Founding.COST, "note": "A founding writ: a palisade, %d soldiers, roads to %s, and one building of your choosing. It takes three days, and from then on the enemy can want it too." % [Founding.MEN, _and(Founding.roads(world, h).map(func(t): return t.name))] if no == "" else "", "block": no, "do": ui.open_writ.bind(h)})
	if hero.h.get("grain", 0) >= 20: out.append({"text": "Share 20 grain", "note": "They will remember it.", "block": "", "do": func():
		hero.h.grain -= 20
		h.stores = minf(h.stores + 20.0, 100.0)
		Hamlets.like(world, h, 14.0)
		hero.refresh(world)})
	return out

func bring_home(h: Dictionary, from: Dictionary) -> void:
	ui.close()
	pass_time(8.0)
	if h.empty > 0.0 or from.refugees < 1.0: return say("When you get there, they have gone", Color.SALMON)
	Hamlets.bring(world, h, from)
	Hamlets.like(world, h, 10.0)
	did("speak", "roof%d" % h.id)
	hero.gain_level_xp(60.0)
	say("Six people from %s sleep under a roof in %s tonight. It is not finished, and nobody minds. +%d influence" % [from.name, h.name, gain_influence(7.0)], Color.LIGHT_GREEN)
	hero.refresh(world)

func _and(names: Array) -> String: return "nowhere" if names.is_empty() else names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + str(names[-1])

func found_village(h: Dictionary, theme: String, site: int) -> void:
	if not can_save() or not pay(Founding.COST): return
	ui.close()
	pass_time(Founding.DAYS * 24.0)
	if not can_save() or h.empty > 0.0 or Founding.block(world, h) != "":
		hero.h.gold += Founding.COST
		return say("The war came through before the ink was dry. They gave you your money back", Color.SALMON)
	var t := Founding.found(world, h, theme, site)
	_relay()
	field.place_player(t.pos + Vector2(0, 7))
	did("speak", "writ%d" % h.id)
	hero.gain_level_xp(400.0)
	say("%s of %s is reading the writ aloud for the third time. Nobody has told them to stop. +%d influence" % [t.reeve, t.name, gain_influence(40.0)], Color.GOLD)
	save_game()

func _relay() -> void: # the same world, with the ground made afresh: new roads are part of the land
	hero.h["hp"] = hero.hp
	hero.h["mp"] = hero.mp
	finish_saving()
	var w := world
	var h: Dictionary = hero.h
	field.process_mode = Node.PROCESS_MODE_DISABLED
	field.queue_free()
	field = null
	w.land.finish()
	for c in w.event.get_connections(): w.event.disconnect(c.callable)
	world = World.restore(w.to_save())
	hero = Hero.new()
	hero.h = h
	_begin()
	ui.map_dirty = true

func help_hamlet(h: Dictionary) -> void:
	match h.trouble:
		"hunger":
			hero.h.grain -= 20
			h.stores = minf(h.stores + 30.0, 100.0)
		"debt": pay(80)
		"fever": hero.h.herbs -= 2
		"tithe": hero.h.influence -= 8.0
		"wolves":
			ui.close()
			h["hunt"] = 0
			for i in 5 + hero.h.level / 8:
				var u: Actor = field.spawn("wolf", Actor.MONSTER, field.at(h.pos + Vector2.from_angle(i * 1.1) * 30.0), field.foe_power())
				u.hunt = h.id
				u.post = field.at(h.pos)
				h.hunt += 1
			say("They come down out of the dark", Color.SALMON)
			return
	_helped(h)

func wolf_down(id: int) -> void:
	var h: Dictionary = world.s.hamlets[id]
	h["hunt"] = h.get("hunt", 1) - 1
	if h.hunt == 0 and h.trouble == "wolves": _helped(h)

func _helped(h: Dictionary) -> void:
	h.trouble = ""
	Hamlets.like(world, h, 30.0)
	hero.refresh(world)
	say("%s will not forget it. +%d influence" % [h.name, gain_influence(5.0)], Color.LIGHT_GREEN)

func hear_hamlet(h: Dictionary) -> void:
	say(Hamlets.tell(world, h), Color.KHAKI)
	if h.secret == "cache": say("You dig where they say. +%d gold" % earn(120), Color.GOLD)
	ui.map_dirty = true

func use_hamlet(h: Dictionary) -> void:
	h.used = world.s.hour
	Hamlets.like(world, h, 5.0)
	var mine := func(a): return a.nation == nation()
	var hosts: Array = world.s.armies.filter(mine)
	hosts.sort_custom(func(a, b): return a.pos.distance_to(h.pos) < b.pos.distance_to(h.pos))
	match h.kind:
		"drovers":
			for q in world.s.pois: if q.county == h.county: q.found = true
			for o in world.s.hamlets: if o.county == h.county: o.met = true
			say("They draw the whole county for you in the dust, wells and all.", Color.KHAKI)
		"charcoal":
			var t := world.nearest_sett(h.pos, func(x): return x.has("siege") and world.s.armies.any(func(a): return a.nation == nation() and a.target == x.id and a.state == "siege"))
			if t.is_empty():
				say("We have no siege under way. They promise the next load to it, and give you 40 gold of iron.", Color.WHEAT)
				earn(40)
			else:
				if t.siege.job != "": t.siege.works[t.siege.job] = minf(t.siege.works.get(t.siege.job, 0.0) + 0.35, 1.0)
				say("Coal and iron go to the lines before %s." % t.name, Color.LIGHT_GREEN)
		"ferry", "smugglers", "camp":
			var seen := 0
			for a in world.s.armies: if world.at_war(a.nation, nation()) and a.pos.distance_to(h.pos) < world.far(1900.0):
				a.known = true
				seen += 1
			say("%d enemy host%s passed by lately. They are on your map." % [seen, "" if seen == 1 else "s"], Color.KHAKI)
			if h.kind == "smugglers": say("And 90 gold for what you would rather not explain. +%d" % earn(90), Color.GOLD)
		"herbs":
			hero.h.herbs += 4
			say("+4 herbs", Color.LIGHT_GREEN)
		"quarry":
			for e in world.s.ways: if not world.s.ways[e].cut.is_empty() and world.s.ways[e].cut.at.distance_to(h.pos) < world.far(1200.0) and Country.mend(world, e, 0.5): return
			var t := world.nearest_sett(h.pos, func(x): return x.owner == nation() and x.type > 0)
			if not t.is_empty():
				for i in 4: Siege.fort(world, t).walls[i] = minf(t.fort.walls[i] + 0.35, 1.0)
				say("Masons are on the road to %s." % t.name, Color.LIGHT_GREEN)
		"veterans":
			var green: Array = hero.h.retinue.filter(func(m): return not m.has("away"))
			green.sort_custom(func(a, b): return Company.grade(a) < Company.grade(b))
			if not green.is_empty(): green[0]["seen"] = green[0].get("seen", 0) + 2
			say("They shout at %s all afternoon. It helps." % Company.full(green[0]) if not green.is_empty() else "They tell you about a war nobody won. You learn more than you expected.", Color.KHAKI)
			hero.gain("command", 60.0, world)
		"hermit":
			pass_time(10.0)
			hero.hp = hero.st("max_hp")
			for k in ["faith", "shadow"]: hero.gain(k, 70.0, world)
			say("You say nothing for a day. It is harder than it looks, and worth it.", Color.KHAKI)
		"weavers", "mourners":
			if not hosts.is_empty():
				Morale.lift(hosts[0], 0.15)
				say("The %s march a little straighter." % hosts[0].name, Color.LIGHT_GREEN)
		_:
			hero.hp = hero.st("max_hp")
			say("Soup, bread and an argument about sheep. You feel better than you have in weeks.", Color.KHAKI)
	hero.refresh(world)

## Pay somebody inside to leave a gate unbarred. It serves your own company, or the host camped outside.
func plot_price(sid: int) -> int: return price(260.0 + 140.0 * world.s.setts[sid].type, sid)
func plot_odds(sid: int) -> float:
	return clampf(0.3 + hero.lvl("shadow") * 0.009 + hero.h.attrs.presence * 0.02 + (0.6 - world.s.setts[sid].get("siege", {}).get("will", 0.6)) * 0.6 - 0.1 * world.s.setts[sid].type, 0.05, 0.9)
func plot(sid: int) -> void:
	var t: Dictionary = world.s.setts[sid]
	if t.type == 0 or world.s.hour < t.get("plotted", -99.0) + 48.0 or not world.at_war(t.owner, nation()) or not pay(plot_price(sid)): return
	t["plotted"] = world.s.hour
	if rng.randf() < plot_odds(sid):
		var f := Siege.fort(world, t)
		f["opened"] = world.s.hour + 30.0
		if t.has("siege"): f.gates[t.siege.front] = 0.0
		Seats.mark(world, "gate", sid, "you bought one of its gates")
		say("A groom, a key, a price. A gate of %s will stand unbarred until this time tomorrow." % t.name, Color.LIGHT_GREEN)
		hero.gain("shadow", 80.0, world)
	else:
		say("Your friend at the gate had other friends. Run!", Color.TOMATO)
		field.ambush(5 + t.type, t.owner)

func sabotage_odds(sid: int) -> float:
	var t: Dictionary = world.s.setts[sid]
	return clampf(0.2 + hero.lvl("shadow") * 0.012 + hero.st("stealth") * 0.5 - t.type * 0.12, 0.05, 0.95)
func sabotage(sid: int) -> void: # the shadow build's lever on the war
	var t: Dictionary = world.s.setts[sid]
	if world.s.hour < t.get("sab", -99.0) + 24.0 or not world.at_war(t.owner, nation()): return
	t["sab"] = world.s.hour
	if rng.randf() < sabotage_odds(sid):
		var n: float = t.garrison * rng.randf_range(0.25, 0.45)
		t.garrison -= n
		Seats.mark(world, "sabotage", sid, "you put %d of its garrison out of the fight" % n)
		say("The granary burns. %d of the garrison of %s will not fight. +%d influence" % [n, t.name, gain_influence(8 + t.type * 5)], Color.LIGHT_GREEN)
		hero.gain("shadow", 60.0 + 30.0 * t.type, world)
	else:
		say("Discovered! Guards are upon you.", Color.TOMATO)
		field.ambush(4 + t.type, t.owner)
	world.advance(1.0)

func aid(sid: int, kind: String) -> void: # faith heals, command drills, coin feeds
	var t: Dictionary = world.s.setts[sid]
	if world.s.hour < t.get("aid", -99.0) + 20.0:
		say("%s has had what help it can use today" % t.name, Color.GRAY)
		return
	var n := 0.0
	match kind:
		"heal":
			did("heal", str(sid))
			n = 18.0 + 5.0 * craft("medicine") + hero.lvl("faith") * 1.5 * (1.0 + hero.st("heal"))
			hero.gain("faith", 45.0, world)
		"drill":
			n = 18.0 + hero.lvl("command") * 1.5
			hero.gain("command", 45.0, world)
		"supply":
			if not pay(80): return
			n = 75.0
	t["aid"] = world.s.hour
	t.garrison = minf(t.garrison + n, world.full(t) * 1.7)
	Seats.mark(world, "aid", sid, "you put %d more on its walls" % n)
	say("%d more stand ready to defend %s. +%d influence" % [n, t.name, gain_influence(4.0 + n * 0.05)], Color.LIGHT_GREEN)
	pass_time(3.0)

# ---------------------------------------------------------------- rumours
# ---------------------------------------------------------------- threads
func thread_deeds(key: String, id: int) -> Array: # something odd, if they have seen something odd
	var q := Fate.clue_at(world, key, id)
	if q.is_empty(): return []
	return [{"text": "\"You look like somebody with something on their mind.\"", "note": "", "block": "", "do": func(): find_thread(q)}]
func find_thread(q: Dictionary) -> void:
	var before: String = q.f.stage
	Fate.find(world, q.f, q.c)
	did("speak", str(q.f.id) + str(int(world.s.hour)))
	say(q.c.text, Color.THISTLE)
	if Callers.mine(q.f): # it is yours, so there is always somebody else to ask
		var on := Callers.goal(world, q.f)
		say("%s: %s" % [Callers.title(q.f), on.text], Color.KHAKI)
	if before == "omens" and q.f.stage == "omens": say("You write it down. %s  [J]" % ["It does not fit anywhere yet", "It goes next to the other one", "Three odd things. Somebody ought to be counting", "One more and there would be a shape"][clampi(Fate.found(q.f).size() - 1, 0, 3)], Color.GRAY)
func leads(sid: int) -> Array: # taverns know who has been telling odd stories
	if Shore.here(world): return []
	var t: Dictionary = world.s.setts[sid]
	var list := []
	for f in Fate.all(world): if f.stage in ["omens", "named", "rising", "crisis"]: for c in f.clues: if not c.found and c.pos.distance_to(t.pos) < world.far(1700.0): list.append(c)
	list.sort_custom(func(a, b): return a.pos.distance_to(t.pos) < b.pos.distance_to(t.pos))
	var out := []
	for c in list.slice(0, 2):
		c["lead"] = true
		if c.has("pid"):
			var p := Folk.person(world, c.pid)
			if p.state == "here": out.append({"text": "\"%s has been telling an odd story to anybody who will sit still.\"" % (Folk.title(p) + (", here in town," if p.sid == sid else " of %s" % world.s.setts[p.sid].name)), "sid": p.sid})
		elif c.has("hamlet"): out.append({"text": "\"They have seen something at %s. They will not say what.\"" % Hamlets.title(world.s.hamlets[c.hamlet]), "sid": world.nearest_sett(c.pos).id})
		else: out.append({"text": "\"Somebody came back from %s and has not said a word since.\"" % world.s.pois[c.poi].name, "poi": c.poi})
	return out
func _oath() -> void: # one of your own is not who they said
	var f := Fate.by_id(world, "oath")
	if f.is_empty() or f.has("who") or not Fate.at_least(f, "omens"): return
	var list: Array = hero.h.retinue.filter(func(m): return not m.has("until"))
	if list.is_empty(): return
	list.sort_custom(func(a, b): return a.get("days", 0) > b.get("days", 0))
	f["who"] = list[0].name
	f["truth"] = ["the heir to a throne two borders away", "a spy, until the second winter", "a sergeant from the enemy's own guard", "a priest who had taken a vow and then a purse"][int(world.s.seed) % 4]
	for c in f.clues: c.text = c.text.replace("They ", f.who.split(" ")[0] + " ") if c.text.begins_with("They ") else c.text
func _camp_talk() -> void: # what you notice about somebody you eat with
	var f := Fate.by_id(world, "oath")
	if f.is_empty() or not f.has("who") or not hero.h.retinue.any(func(m): return m.name == f.who) or rng.randf() > 0.14: return
	var left: Array = f.clues.filter(func(c): return not c.found)
	if not left.is_empty() and Fate.at_least(f, "omens") and f.stage != "resolved": find_thread({"f": f, "c": left[0]})

func rumors(sid: int) -> Array:
	var t: Dictionary = world.s.setts[sid]
	var out := leads(sid) + Between.rumours(world, sid)
	var foes: Array = world.s.armies.filter(func(a): return a.nation != nation() and a.order == "attack" and a.state in ["muster", "march", "siege"])
	foes.sort_custom(func(a, b): return a.pos.distance_to(t.pos) < b.pos.distance_to(t.pos))
	for a in foes.slice(0, 2 + t.type):
		a.known = true
		var eta := eta_hours(a)
		if a.state == "siege": out.append({"text": "\"%s is under siege! The %s %s, some %d men, will storm it in about %d hours.\"" % [world.s.setts[a.target].name, world.nation(a.nation).adj, a.name, int(a.men / 10.0) * 10, eta], "sid": a.target, "danger": true})
		else: out.append({"text": "\"The %s %s under %s means to take %s.\" Some %d men, before the walls in about %d hours." % [world.nation(a.nation).adj, a.name, a.commander, world.s.setts[a.target].name, int(a.men / 10.0) * 10, eta], "sid": a.target, "danger": true})
	for a in world.s.armies:
		if a.nation == nation() and a.order == "attack" and a.state in ["muster", "march", "siege"]:
			var action := "plans an assault on" if a.state == "siege" else "is due before"
			out.append({"text": "Our %s %s %s in about %d hours." % [a.name, action, world.s.setts[a.target].name, eta_hours(a)], "sid": a.target})
	var weak: Array = world.s.setts.filter(func(x): return world.at_war(x.owner, nation()) and x.garrison < world.full(x) * 0.4 and x.pos.distance_to(t.pos) < world.far(1500.0))
	if not weak.is_empty(): out.append({"text": "\"%s is all but undefended. Barely %d on the walls.\"" % [weak[0].name, weak[0].garrison], "sid": weak[0].id})
	var best := best_target()
	if best >= 0: out.append({"text": "A veteran eyes your gear. \"Someone who fights like you ought to want %s in our hands.\"" % world.s.setts[best].name, "sid": best})
	var pois: Array = world.s.pois.filter(func(p): return not p.found)
	pois.sort_custom(func(a, b): return a.pos.distance_to(t.pos) < b.pos.distance_to(t.pos))
	if not pois.is_empty():
		pois[0].found = true
		out.append({"text": "\"Folk avoid %s. They say it hides something of the old %s masters.\" (marked on your map)" % [pois[0].name, DB.SKILL_NAMES[pois[0].theme]], "poi": pois[0].id})
	ui.map_dirty = true
	return out

func eta_hours(a: Dictionary) -> int:
	if a.state == "siege": return ceili(maxf(a.until - world.s.hour, 0.0))
	var d := 0.0
	var p: Vector2 = a.pos
	for sid in a.path:
		var t: Dictionary = world.s.setts[sid]
		var dest: Vector2 = t.pos + (World.camp_offset(t) if sid == a.path.back() else Vector2.ZERO)
		d += p.distance_to(dest)
		p = dest
	var wait := maxf(a.until - world.s.hour, 0.0) if a.state == "muster" else 0.0
	return ceili(wait + World.march_hours(d, World.SPEED * world.pace() * world.logistics.road_factor(a.state != "retreat"), world.s.hour + wait))

func best_target() -> int: # frontier settlement worth most to this build
	var best := -1
	var bv := 0.0
	for t in world.s.setts:
		if not world.at_war(t.owner, nation()) or not world.links[t.id].any(func(n): return world.s.setts[n].owner == nation()): continue
		var v: float = Boons.swing(world, t.id, nation(), hero.levels()).value
		if v > bv:
			bv = v
			best = t.id
	return best

# ---------------------------------------------------------------- contracts
func offers(sid: int) -> Array:
	var t: Dictionary = world.s.setts[sid]
	var r := RandomNumberGenerator.new()
	r.seed = hash([world.s.seed, sid, int(world.s.hour / 48.0), "jobs"])
	var out := []
	var near: Array = world.s.pois.filter(func(p): return p.cleared < 0.0 and not DB.POIS[p.kind].foes.is_empty() and p.pos.distance_to(t.pos) < world.far(900.0))
	near.sort_custom(func(a, b): return a.pos.distance_to(t.pos) < b.pos.distance_to(t.pos))
	for p in near.slice(0, 2):
		out.append({"type": "clear", "poi": p.id, "gold": 90 + 60 * p.tier, "inf": 8 + 3 * p.tier, "text": "Clear %s" % p.name, "from": sid})
	var pals: Array = world.s.setts.filter(func(x): return x.owner == t.owner and x.id != sid and x.pos.distance_to(t.pos) < world.far(1300.0))
	if not pals.is_empty():
		var d: Dictionary = pals[r.randi() % pals.size()]
		out.append({"type": "courier", "sid": d.id, "gold": 40 + int(d.pos.distance_to(t.pos) * 0.05), "inf": 5, "text": "Carry dispatches to %s" % d.name, "from": sid})
	if t.owner == nation():
		out.append({"type": "slay", "n": 0, "need": 8, "gold": 110, "inf": 12, "text": "Fell 8 enemy soldiers", "from": sid})
		var foes: Array = world.s.setts.filter(func(x): return world.at_war(x.owner, nation()) and x.pos.distance_to(t.pos) < world.far(1300.0))
		if not foes.is_empty():
			var d: Dictionary = foes[r.randi() % foes.size()]
			out.append({"type": "scout", "sid": d.id, "gold": 80, "inf": 10, "text": "Walk the streets of enemy-held %s and count its garrison" % d.name, "from": sid})
	return out.filter(func(o): return not hero.h.contracts.any(func(c): return c.text == o.text))

## Where a contract is to be done. A head count has no one place, so it points at the nearest foe you know of.
func quest_spot(c: Dictionary) -> Dictionary:
	if c.type == "find": return search_spot(c)
	if c.has("army"):
		var a := world.army(c.army)
		return {"pos": a.pos, "army": a.id, "name": a.name} if not a.is_empty() else {}
	if c.has("post"): return {"pos": world.s.posts[c.post].pos, "name": world.logistics.post_name(world.s.posts[c.post])}
	if c.type == "raise":
		for h in world.s.hamlets: if h.county == world.s.setts[c.sid].county and h.empty <= 0.0 and not h.id in c.asked: return {"pos": h.pos, "name": h.name}
	if c.has("poi"): return {"pos": world.s.pois[c.poi].pos, "poi": c.poi, "name": world.s.pois[c.poi].name}
	if c.has("sid"): return {"pos": world.s.setts[c.sid].pos, "sid": c.sid, "name": world.s.setts[c.sid].name}
	var from: Vector2 = world.s.setts[c.from].pos
	if field: from = field.dungeon.q.pos if field.dungeon else field.flat(field.player.position)
	var best := {}
	var bd := INF
	for a in world.s.armies:
		if world.at_war(a.nation, nation()) and a.known and a.pos.distance_to(from) < bd:
			bd = a.pos.distance_to(from)
			best = {"pos": a.pos, "army": a.id, "name": a.name, "rough": true}
	for t in world.s.setts:
		if world.at_war(t.owner, nation()) and t.pos.distance_to(from) < bd:
			bd = t.pos.distance_to(from)
			best = {"pos": t.pos, "sid": t.id, "name": t.name, "rough": true}
	return best

## Every active contract that can be put on the map, numbered as the journal lists them.
func quest_spots() -> Array:
	var out := []
	for i in hero.h.contracts.size():
		var q := quest_spot(hero.h.contracts[i])
		if q.is_empty(): continue
		q["n"] = i + 1
		q["c"] = hero.h.contracts[i]
		out.append(q)
	return out

func accept(c: Dictionary) -> void:
	if hero.h.contracts.size() >= 6:
		say("Six contracts are enough for anyone", Color.GRAY)
		return
	hero.h.contracts.append(c)
	if c.has("poi"): world.s.pois[c.poi].found = true
	ui.map_dirty = true

## An order from the war table is carried out. `came` says what it did to the war, in numbers.
func finish(c: Dictionary, came: String) -> void:
	if not c in hero.h.contracts: return
	hero.h.contracts.erase(c)
	did("contract", c.text)
	say("%s  +%d gold, +%d influence" % [came, earn(c.gold), gain_influence(c.inf)], Color.GOLD)
	hero.gain_level_xp(60.0)
	var voice := Warden.lend(world, c.get("from", -1)) if c.get("from", -1) >= 0 else ""
	if voice != "": say(voice, Color.KHAKI)
	if c.has("cap"): say(Comrades.kept(world, c), Color.LIGHT_GREEN)
	ui.map_dirty = true
	Sfx.play("level")
func settle_orders() -> void: # some are done by other people, and some stop mattering
	for c in hero.h.contracts.duplicate():
		var why := Seats.stale(world, c)
		if why != "":
			hero.h.contracts.erase(c)
			say("%s. (%s)" % [why, c.text], Color.GRAY)
			ui.map_dirty = true
		elif c.type == "cause" and world.s.setts[c.sid].owner == nation(): finish(c, "%s is ours, and most of it is glad." % world.s.setts[c.sid].name if world.s.setts[c.sid].get("mood", 0.5) > 0.6 else "%s is ours." % world.s.setts[c.sid].name)
func spoil(what: String, how: String) -> void: # something the other side was counting on
	var said := Menace.undo(world, what, how)
	if said != "":
		say(said, Color.GOLD)
		ui.map_dirty = true
func stores_burned(a: Dictionary) -> void:
	if a.nation == Menace.now(world).get("nation", -1): spoil("bread", "you burned what they were going to eat")
	say("The stores of the %s go up in flames. They have food for %.1f days now. +%d influence" % [a.name, Seats.stay(world, a), gain_influence(9.0)], Color.LIGHT_GREEN)
	if a.target >= 0: Seats.mark(world, "stores", a.target, "you burned the wagons of the %s" % a.name)
	for c in hero.h.contracts.duplicate(): if c.type == "stores" and c.army == a.id: finish(c, "%s will hear of this before breakfast." % world.s.setts[c.sid].name)

func progress(type: String, key := -1) -> void:
	for c in hero.h.contracts.duplicate():
		if c.type != type: continue
		if type == "slay":
			c.n += 1
			if c.n < c.need: continue
		elif c.get("poi", c.get("sid", -2)) != key: continue
		hero.h.contracts.erase(c)
		did("contract", str(c.get("sid", c.get("poi", 0))))
		var came := Seats.felt(world, c)
		say("Contract complete: %s.  +%d gold, +%d influence" % [c.text, earn(c.gold), gain_influence(c.inf)], Color.GOLD)
		if came != "": say(came, Color.LIGHT_GREEN)
		if c.has("cap"): say(Comrades.kept(world, c), Color.LIGHT_GREEN)
		hero.gain_level_xp(40.0)
		Sfx.play("level")

# ---------------------------------------------------------------- travel
func travel_hours(to: Vector2) -> float:
	return field.flat(field.player.position).distance_to(to) * (0.9 if Company.has(hero, "horsemaster") else 1.0) * (1.0 - 0.015 * craft("riding")) / (TRAVEL * (3.3 if world.wide() else 1.0))

func travel(sid: int) -> void:
	var t: Dictionary = world.s.setts[sid]
	if field.live or field.dungeon:
		say("Not now", Color.TOMATO)
		return
	var from: Vector2 = field.flat(field.player.position)
	var hours := travel_hours(t.pos)
	var risk := 0.3 if world.at_war(t.owner, nation()) else 0.0
	pass_time(hours)
	var dir : Vector2 = (from - t.pos).normalized()
	if t.battle >= 0:
		field.place_player(t.pos + dir * (World.radius(t) + 110.0))
		return
	field.place_player(t.pos + dir * (World.radius(t) + 26.0))
	if hours > 3.0: did("ride", str(sid))
	save_game()
	if rng.randf() < risk * (1.0 - minf(hero.st("stealth"), 0.8)):
		say("A patrol has picked up your trail!", Color.TOMATO)
		field.ambush(3, t.owner)

# ---------------------------------------------------------------- the sea
func passage_price(hrs: float) -> int: return int(8.0 + hrs * 1.6)
func sail(t: Dictionary, to: Dictionary) -> void: # a passage along the coast
	var a := Shore.harbour(world, t.id)
	var b := Shore.harbour(world, to.id)
	var hrs := Shore.hours(world, a.pos, b.pos)
	if not pay(passage_price(hrs)): return
	ui.close()
	if rng.randf() < Shore.risk(world, hero.h, false):
		pass_time(hrs * 0.7)
		_wreck(a.pos.lerp(b.pos, 0.6))
		return
	pass_time(hrs)
	field.place_player(to.pos + Vector2(0, 7))
	did("sail", to.name)
	say("%s, after %d hours at the rail" % [to.name, hrs], Color.LIGHT_SKY_BLUE)
func _wreck(near: Vector2) -> void: # ashore somewhere, wet, with less than you had
	var spot: Dictionary = Shore.harbours(world).reduce(func(x, y): return x if x.pos.distance_to(near) < y.pos.distance_to(near) else y)
	var shore_: Vector2 = spot.pos + (spot.pos - world.s.setts[spot.sid].pos).orthogonal().normalized() * 90.0
	if world.land.ground(shore_.x, shore_.y) < 0.5: shore_ = spot.pos
	var lost: int = hero.h.gold / 6
	hero.h.gold -= lost
	hero.h["grain"] = hero.h.get("grain", 0) / 2
	hero.hp = maxf(hero.hp * 0.5, 1.0)
	field.place_player(shore_)
	did("wreck", str(int(world.s.hour)))
	say("The ship strikes in the dark. You come ashore near %s with sand in your teeth and %d gold less" % [world.s.setts[spot.sid].name, lost], Color.SALMON)

func buy_embers() -> void:
	if not pay(40): return
	hero.h["embers"] = world.s.hour + 24.0 * 30.0
	say("Embers from the hearth, in an iron box. Thirty days, if you keep them fed", Color.GOLD)

func cross_sea(t: Dictionary) -> void: # to the other shore, whichever that is
	if not can_save() or not pay(120): return
	ui.close()
	if world.far_world == null: Shore.open(world, Shore.way(world, hero.h))
	var wrecked := rng.randf() < Shore.risk(world, hero.h, true)
	did("sail", "the crossing")
	_change_shores(Shore.DAYS, t.id)
	if wrecked: _wreck(world.s.setts[Shore.harbour(world, world.s.get("quay", -1)).get("sid", Shore.harbours(world)[0].sid)].pos)
	_ashore()
func voyage(out: bool) -> void: # rowed there and back, by people who have been waiting to be asked
	if field.live or field.dungeon or hero.hp <= 0.0: return
	ui.close()
	if field.talk.on(): field.talk.stop("")
	if out:
		Tale.mark(world, "rowed")
		if world.far_world == null: Shore.open(world, "Eyvind Ten-Oars can steer by the bell of a buoy")
		world.s.get_or_add("fog_open", "Eyvind Ten-Oars can steer by the bell of a buoy")
	did("sail", "the crossing")
	var rec := Soundings.rec(Soundings.tale(world))
	var days := Shore.DAYS if out else 2.0 if rec.has("wind") else 3.0 # the flood is behind you, going home, and somebody may have asked the wind
	if out and world.far_world.s.get("stairs", {}).is_empty(): Soundings.lay(world.far_world)
	_change_shores(days, Shore.harbours(world).reduce(func(a, b): return a if a.pos.distance_to(field.flat(field.player.position)) < b.pos.distance_to(field.flat(field.player.position)) else b).sid)
	if out and not world.s.get("stairs", {}).is_empty():
		if field.crossing.node == null: field.crossing._build(world.s.stairs)
		field.place_player(Soundings.from(world.s.stairs, -22.0, 6.0))
		field.player.yaw = atan2(-world.s.stairs.dir.x, -world.s.stairs.dir.y)
		field.player.rotation.y = field.player.yaw
		world.s["sky"] = {"is": 0, "until": world.s.hour + 30.0} # they are quite firm about this
	if not out: rec.erase("wind")
	_ashore()
func _change_shores(days: float, port: int) -> void:
	world.advance(days * 24.0)
	hero.h["hp"] = hero.hp
	hero.h["mp"] = hero.mp
	Shore.leave(world, hero.h) # errands stay on the shore they belong to
	finish_saving()
	var w := world
	var h: Dictionary = hero.h
	field.process_mode = Node.PROCESS_MODE_DISABLED # it still stands on the old shore until it is gone
	field.queue_free()
	field = null
	w.land.finish()
	for c in w.event.get_connections(): w.event.disconnect(c.callable)
	world = Shore.cross(w)
	Shore.pick_up(world, h)
	hero = Hero.new()
	hero.h = h
	var land: Dictionary = Shore.harbours(world)[0]
	if world.s.has("quay"): land = Shore.harbour(world, world.s.quay)
	else: if Shore.here(world): world.s.player_nation = world.s.setts[land.sid].owner # you are the guest of whoever holds the harbour
	w.s["quay"] = port
	Soundings.lay(world)
	if land.is_empty(): land = Shore.harbours(world)[0]
	_begin()
	field.place_player(world.s.setts[land.sid].pos + Vector2(0, 7))
	ui.map_dirty = true
	say("%s. %s" % ["Kethra: dry, tall, and stepped like a stair" if Shore.here(world) else "Home, and smaller than you remember it", "The %s hold%s this harbour, and you are their guest." % [nation_name(), "" if nation_name().ends_with("s") else "s"] if Shore.here(world) else ""], Color.GOLD)
func _ashore() -> void:
	if not Shore.here(world):
		var far: Dictionary = world.far_world.s
		var owed: int = far.get("owed", 0)
		far.erase("owed")
		if owed > 0:
			hero.h.gold += owed
			say("Somebody on the quay has been holding %d gold for you, and wants to talk about it" % owed, Color.GOLD)
		if world.s.winner >= 0 and not world.s.get("epilogue", false): ui.call_deferred("show_end")
	save_game()
func nation_name() -> String: return world.nation(nation()).name

func send_crate(t: Dictionary) -> void:
	if not pay(110): return
	var c := Shore.ship(world, t, hero.h)
	if c.is_empty():
		hero.h.gold += 110
		say("No harbour will take it while the coast is in enemy hands", Color.GRAY)
		return
	did("crate", str(c.id))
	say("Twelve crates of %s, for whoever wants %s on the far side of the sea. Press your thumb into the wax: you will know it again  [J]" % [c.goods, c.goods], Color.GOLD)
func learn_art(q: Dictionary) -> void:
	pass_time(24.0)
	hero.h.get_or_add("arts", []).append(q.art)
	did("art", q.art)
	hero.refresh(world)
	say("%s. %s" % [Shore.ARTS[q.art].name, Shore.ARTS[q.art].you], Color.AQUAMARINE)
	say("%s says you have it wrong. %s says that is how it starts." % [q.doubter, q.captain], Color.WHEAT)
func teach_art(t: Dictionary, art: String) -> void:
	pass_time(48.0)
	t["art"] = art
	did("art", art + t.name)
	hero.h["honour"] = hero.h.get("honour", 0.0) + 4.0
	Folk.remember(world, Folk.town(world, t.id).people[0], "You taught us %s. It is how we do things now." % Shore.ARTS[art].name, 12.0)
	world.log_event("art", "%s has learnt %s from over the sea. %s." % [t.name, Shore.ARTS[art].name, Shore.ARTS[art].town], {"sid": t.id})

# ---------------------------------------------------------------- the Second Age
func begin_age(old: World, old_hero: Dictionary, nat: int, diff: int, bg: String, nm: String) -> void:
	var n := Age.turn(old, old_hero, nat, diff)
	end_session()
	if Saves.is_ours(SAVE): SAVE = Saves.fresh() # beside the first age, never over it
	world = n
	hero = Hero.create(bg, nm, rng)
	hero.h["pos"] = null
	_begin()
	var t: Dictionary = world.s.setts[world.s.statue.sid]
	if world.at_war(t.owner, nat): t = world.s.setts[world.nation(nat).capital]
	field.place_player(t.pos + Vector2(0, 7))
	say("Sixty years later. The street has changed, and every change has a reason  [J]", Color.GOLD)
	save_game()
func set_statue_right() -> void:
	var q: Dictionary = world.s.statue
	pass_time(3.0)
	q.right = true
	gain_influence(10)
	hero.h["honour"] = hero.h.get("honour", 0.0) + 3.0
	world.log_event("art", "The inscription in %s has been cut again. It says that %s %s." % [world.s.setts[q.sid].name, world.s.first_age.hero.name, q.truth], {"sid": q.sid})
func hire_kin(q: Dictionary) -> void:
	if hero.followers() >= hero.retinue_cap():
		say("Your retinue is full", Color.TOMATO)
		return
	world.s["kin_hired"] = true
	hero.h.retinue.append(Company.sign_on(world, {"type": q.type, "name": q.name, "of": q.of}, world.s.statue.sid))
	field.sync_retinue()
	say("%s puts down a cup. \"%s told me what the work is like. I am coming anyway.\"" % [q.name, q.of], Color.GOLD)

# ---------------------------------------------------------------- the opening
func choose_origin(bg: String) -> void: # the clerk's form: who you were before the war
	field.fairground.give_back()
	var old: Dictionary = hero.h
	var h := Hero.create(bg, old.name, rng).h
	for k in ["gold", "honour", "contracts", "crafts", "cloak"]: if old.has(k): h[k] = old[k]
	h["hp"] = null
	h.erase("hp")
	hero.h = h
	hero.refresh(world)
	hero.hp = hero.st("max_hp")
	hero.mp = hero.st("max_mp")
	Fair.act(world, "clerk")
	field.sync_retinue()
	say("%s, %s. The clerk blots it, and reads you the Statute: you may fight for anybody, and nobody may order you to" % [h.name, DB.BACKGROUNDS[bg].name], Color.GOLD)
func origin_hint() -> String: # what you took to at the fair
	var taste: Dictionary = field.fairground.taste
	if taste.is_empty(): return ""
	var worth := func(k: String) -> float:
		var v := 0.0
		for q in DB.BACKGROUNDS[k].skills: v += taste.get(q, 0.0) * DB.BACKGROUNDS[k].skills[q]
		return v
	return DB.BACKGROUNDS.keys().reduce(func(a, b): return b if worth.call(b) > worth.call(a) else a)
func _marshal(nm: String) -> Dictionary: # whoever holds that hill has held others
	var x := Hero.create("knight", nm, rng)
	x.h.level = 12
	for k in ["blade", "bulwark", "command"]: x.h.skills[k].lvl = 42
	for k in ["might", "vigor"]: x.h.attrs[k] += 6
	x.h.potions = {"health": 4, "mana": 2}
	for i in 3: x.h.retinue.append(Company.sign_on(world, {"type": ["spearman", "militia", "spearman"][i], "name": world.person()}))
	return x.h
func dispatch_fall() -> void:
	Dispatch.fall(world, field.beacon.stood)
	dispatch_swap()
var _swapping := false
func dispatch_swap(then := Callable()) -> void: # from here on you are the one on the horse
	if _swapping: return
	_swapping = true
	ui.close()
	Curtain.over(ui, "Whoever was on the horse", func():
		var q := Dispatch.rec(world)
		q["swapped"] = true
		hero.h = Hero.create(q.you.bg, q.you.name, rng).h
		hero.refresh(world)
		hero.hp = hero.st("max_hp")
		hero.mp = hero.st("max_mp")
		_relay()
		_swapping = false
		if q.stage != "ride": return field.place_player(world.s.setts[q.town].pos + Vector2(0, 7))
		var p := Post.along(q.line, q.from + 70.0)
		var toward := p.direction_to(Post.along(q.line, q.from + 110.0))
		field.place_player(p)
		field.player.yaw = atan2(-toward.x, -toward.y)
		field.player.rotation.y = field.player.yaw
		field.player.set_mounted(true)
		say("You are %s. You kept the beacon's goats until this morning. Now you have a horse that is not yours, and %s." % [q.you.name, Dispatch.THINGS[q.sent].what], Color.GOLD)
		say("The road goes to %s" % world.s.setts[q.town].name if q.sent != "flour" else "%s is over the hill. It is on your compass" % Dispatch.hamlet(world).name, Color.WHEAT)
		if then.is_valid(): then.call()
		else: save_game())
func skip_dispatch() -> void: # somebody else carries it, and you hear about it in the town
	ui.close()
	if field.live: return
	if Dispatch.rec(world).has("swapped"): return _dispatch_over()
	Dispatch.fall(world)
	dispatch_swap(_dispatch_over)
func _dispatch_over() -> void:
	var q := Dispatch.rec(world)
	field.player.set_mounted(false)
	Dispatch.skip(world)
	field.beacon.clear()
	world.advance(fposmod(7.0 - world.s.hour, 24.0))
	field.after_time_skip()
	if world.s.version != _ver: on_control_changed()
	var home := world.nearest_sett(world.s.setts[q.town].pos, func(x): return not world.at_war(x.owner, nation()) and x.battle < 0)
	if not home.is_empty(): field.place_player(home.pos + Vector2(0, 7))
	ui.open_dispatch_end()
func breach_answer(how: String) -> void:
	Breach.take(world, how, hero.h.name)
	hero.gain("command", 14.0, world)
	save_game()
func skip_breach() -> void: # the people on the hill settle it, and you hear about it at the store
	ui.close()
	if field.live: return
	field.terrace.clear()
	field.place_player(world.s.setts[Breach.rec(world).store].pos + Vector2(0, 7))
	Breach.skip(world)
	world.advance(fposmod(7.0 - world.s.hour, 24.0))
	field.after_time_skip()
	if world.s.version != _ver: on_control_changed()
	var near := world.nearest_sett(field.flat(field.player.position), func(x): return not world.at_war(x.owner, nation()))
	if world.at_war(world.s.setts[Breach.rec(world).store].owner, nation()) and not near.is_empty(): field.place_player(near.pos + Vector2(0, 7))
	ui.open_breach_end()
func skip_fair() -> void: # the same people settle their own business
	field.fairground.clear()
	field.fairground.give_back()
	ui.close()
	if field.live: return
	field.place_player(_beyond(world.s.setts[world.s.fair.sid]))
	Fair.skip(world)
	fair_morning()
func _beyond(t: Dictionary) -> Vector2: # out of the way, on your own side
	var foe := world.nearest_sett(t.pos, func(x): return x.owner == world.s.fair.foe)
	return t.pos - (foe.pos - t.pos).normalized() * (World.radius(t) + 330.0)
func fair_night() -> void: # everybody who is left finds a fire. If it was fought until daylight, it is the evening after
	var q: Dictionary = world.s.fair
	if q.stage != "after": return
	if q.has("pledged"): return fair_morning()
	var h := fmod(world.s.hour, 24.0)
	q.stage = "night"
	Curtain.over(ui, "That night", func() -> void:
		if h >= 3.0 and h < 20.8: world.advance(20.8 - h)
		q["camp"] = FirstCamp.find(world)
		field.after_time_skip()
		if world.s.version != _ver: on_control_changed()
		field.place_player(q.camp + Vector2(1.5, 12.0))
		field.player.yaw = 0.0
		hero.hp = maxf(hero.hp, hero.st("max_hp") * 0.5)
		ui.close())
func fair_morning() -> void:
	if world.s.fair.stage != "after": return
	world.s.fair.stage = "telling"
	Fair.morning(world)
	field.after_time_skip()
	if world.s.version != _ver: on_control_changed()
	ui.open_morning()
func first_pledge(nat: int) -> void: # below nought: to nobody
	if world.s.fair.stage == "telling": world.s.fair.stage = "done"
	world.s.fair["pledged"] = nat
	if nat < 0:
		Unsworn.begin(world, hero.h)
		world.s.player_nation = Unsworn.host(world, field.flat(field.player.position))
	else: world.s.player_nation = nat
	world.s.petitions = []
	world.s.version += 1
	on_control_changed()
	field.sync_retinue()
	hero.refresh(world)
	var here := world.nearest_sett(field.flat(field.player.position), func(_x): return true)
	if nat >= 0 and world.at_war(here.owner, nat): field.place_player(world.nearest_sett(field.flat(field.player.position), func(x): return x.owner == nat).pos + Vector2(0, 7)) # they ride you back to their own lines
	if nat < 0: say("You are pledged to nobody. You are the guest of whoever holds the ground you stand on. Any town hall has a list.", Color.GOLD)
	else: say("You are pledged to the %s. The war is a day old." % world.nation(nat).name, Color.GOLD)
	save_game()
func orphaned() -> void: # the realm you were pledged to is no more, and you still are
	var was: Dictionary = world.nation(world.s.orphan)
	world.s.erase("orphan")
	Unsworn.begin(world, hero.h)
	hero.h["old_pledge"] = {"nation": was.id, "until": world.s.hour + 72.0}
	hero.h.get_or_add("served", []).append(was.name)
	LooseEnds.exile(world, was.id)
	world.s.version += 1
	say("A clerk you have never met gives you a receipt for your pledge, and goes home. You are sworn to nobody now.", Color.SALMON)
	ui.map_dirty = true
func cross_border() -> void: # for somebody who is sworn to nobody
	if not Unsworn.follow(world, hero.h, field.flat(field.player.position)): return
	on_control_changed()
	field.sync_retinue()
	say("This is %s ground. You are their guest now." % world.nation(nation()).adj, Color.WHEAT)
