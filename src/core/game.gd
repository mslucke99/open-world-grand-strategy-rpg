extends Node
## Session: owns the world, the hero, the clock, saving, and every action that links the two layers.
signal toast(text: String, color: Color)

var SAVE := "user://save.dat"
const HOURS_PER_SEC := 0.1   # one day = four minutes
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
	Sfx.setup(self)
	ui = load("res://src/ui/ui.gd").new()
	root.add_child(ui)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play"):
			var p: Node = load("res://src/tests/playtest.gd").new()
			p.mode = a.get_slice("=", 1)
			add_child(p)
			return
	ui.show_title()

func new_game(seed_: int, nation: int, diff: int, bg: String, nm: String) -> void:
	world = World.create(seed_, nation, diff, true)
	hero = Hero.create(bg, nm, rng)
	hero.h["pos"] = null
	_begin()
	# Start in a friendly town near the front, close enough to matter within minutes.
	var best := {}
	var bs := INF
	for t in world.s.setts:
		if t.owner != nation or t.battle >= 0 or t.type == 0: continue
		var foe := world.nearest_sett(t.pos, func(x): return x.owner != nation)
		var d: float = absf(foe.pos.distance_to(t.pos) - 750.0)
		if d < bs:
			bs = d
			best = t
	var spot: Vector2 = best.pos + Vector2(0, World.radius(best) * 0.45)
	field.place_player(spot)
	save_game()

func _begin() -> void:
	world.event.connect(_on_event)
	hero.skill_up.connect(func(k, l):
		say("%s rises to %d" % [DB.SKILL_NAMES[k], l], DB.COLORS[k])
		if l in Perks.LEVELS: say("A perk awaits in %s  [C]" % DB.SKILL_NAMES[k], Color.GOLD)
		Sfx.play("level"))
	hero.level_up.connect(func(l):
		say("You reach level %d. +2 attribute points  [C]" % l, Color.GOLD)
		hero.hp = minf(hero.hp + hero.st("max_hp") * (0.2 if field and field.live else 1.0), hero.st("max_hp"))) # no free recovery mid-battle
	_ver = world.s.version
	hero.refresh(world)
	hero.hp = hero.h.get("hp", hero.st("max_hp"))
	hero.mp = hero.h.get("mp", hero.st("max_mp"))
	hero.sp = hero.st("max_sp")
	world.land.bake(world)
	field = load("res://src/world3d/field.gd").new()
	root.add_child(field)
	ui.start_play()

func say(text: String, color := Color.WHITE) -> void: toast.emit(text, color)

func _on_event(kind: String, text: String, data: Dictionary) -> void:
	var mine: bool = data.get("to", -1) == world.s.player_nation
	match kind:
		"capture": say(text, Color.LIGHT_GREEN if mine else Color.SALMON)
		"council": say(text, Color.LIGHT_GREEN if data.get("good", false) else Color.GRAY)
		"battle": say(text, Color.ORANGE)
		"siege", "held", "field": say(text, Color(0.85, 0.8, 0.65))
		"end":
			say(text, Color.GOLD)
			ui.call_deferred("show_end")

func _process(dt: float) -> void:
	if world == null or field == null or get_tree().paused: return
	world.advance(dt * HOURS_PER_SEC)
	if world.s.version != _ver: on_control_changed()
	check_contracts_of_arms()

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
		if not before.has(id) and DB.ABILITIES[id].i >= 2: say("%s is ours: you can now use %s" % [hero.known[id], DB.ABILITIES[id].name], Color.AQUAMARINE)
	for id in before:
		if not hero.known.has(id): say("%s is lost, and %s with it" % [before[id], DB.ABILITIES[id].name], Color.TOMATO)
	for k in hero.stats:
		if k.begins_with("f_") and not k in flags: say("Relic power gained: " + DB.STATS[k].substr(1), Color.AQUAMARINE)
	for k in flags:
		if not hero.stats.has(k): say("Relic power lost: " + DB.STATS[k].substr(1), Color.TOMATO)
	ui.map_dirty = true

func nation() -> int: return world.s.player_nation
func day_text() -> String: return "Day %d, %02d:00" % [int(world.s.hour / 24.0) + 1, int(world.s.hour) % 24]

# ---------------------------------------------------------------- saving
func can_save() -> bool: return field != null and field.dungeon == null and field.live == null and hero.hp > 0.0

func save_game() -> bool:
	if not can_save(): return false
	hero.h["pos"] = Vector2(field.player.position.x, field.player.position.z)
	hero.h["hp"] = hero.hp
	hero.h["mp"] = hero.mp
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null: return false
	f.store_var({"v": 1, "world": world.to_save(), "hero": hero.h})
	f.close()
	return DirAccess.rename_absolute(SAVE + ".tmp", SAVE) == OK

## Leaving the game mid-battle or underground: step out first, so nothing earned is lost.
func save_and_leave() -> void:
	if field == null: return
	if field.live: field.live.release(true)
	if field.dungeon: field.leave_dungeon()
	if field.player.dead or hero.hp <= 0.0: field._respawn()
	save_game()

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE): return false
	var f := FileAccess.open(SAVE, FileAccess.READ)
	var d: Variant = f.get_var()
	if not d is Dictionary or d.get("v") != 1: return false
	end_session()
	for b in d.world.battles: b.live = false
	world = World.restore(d.world)
	hero = Hero.new()
	hero.h = d.hero
	hero.migrate()
	_begin()
	field.place_player(hero.h.pos)
	return true

func end_session() -> void:
	if field:
		field.queue_free()
		field = null
	world = null

# ---------------------------------------------------------------- money and influence
func price(base: float, sid: int) -> int:
	return maxi(1, roundi(base * world.price_mult(sid, nation()) * (1.0 - hero.st("price"))))
func sell_price(it: Dictionary, sid: int) -> int:
	return maxi(1, roundi(it.value * 0.38 / world.price_mult(sid, nation()) * (1.0 + hero.st("price"))))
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
	var v := n * (1.0 + hero.st("influence"))
	hero.h.influence += v
	return v

# ---------------------------------------------------------------- council
func petition_cost(sid: int) -> int: return roundi((8.0 + World.VALUE[world.s.setts[sid].type] * 0.8) * world.diff().petition)
func sway() -> float: return 5.0 + hero.lvl("command") * 0.12 + hero.h.attrs.presence * 0.5
func petition(kind: String, sid: int) -> void:
	var c := petition_cost(sid)
	if hero.h.influence < c:
		say("You need %d influence" % c, Color.TOMATO)
		return
	hero.h.influence -= c
	world.petition(nation(), kind, sid, sway())
	hero.gain("command", 14.0, world)
	say("Your petition to %s %s is before the council." % [kind, world.s.setts[sid].name], Color.KHAKI)

# ---------------------------------------------------------------- town deeds
func pass_time(hours: float) -> void:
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
		hero.h.retinue.append({"type": type, "name": world.person(), "hp": 1.0})
		field.sync_retinue()

## A hired band: five more swords than your name alone could hold, for two days.
const BAND := ["spearman", "spearman", "militia", "archer", "c_rider"]
func band_price(sid: int) -> int: return price(230 + hero.h.level * 12, sid)
func has_band() -> bool: return hero.h.retinue.any(func(r): return r.has("until"))
func hire_band(sid: int) -> void:
	if has_band() or not pay(band_price(sid)): return
	var kinds: Array = BAND.duplicate()
	if world.s.setts[sid].owner == nation(): kinds[2] = field.army_troop(nation())
	for k in kinds: hero.h.retinue.append({"type": k, "name": world.person(), "hp": 1.0, "until": world.s.hour + 48.0})
	field.sync_retinue()
	say("Five hired blades fall in behind you for two days.", Color.LIGHT_GREEN)

# ---------------------------------------------------------------- raids
func surprise(sid: int) -> float: # share of the garrison caught without its weapons
	var t: Dictionary = world.s.setts[sid]
	if world.s.hour < t.get("alert", -99.0): return 0.0
	var hr := fmod(world.s.hour, 24.0)
	return clampf(0.12 + hero.lvl("shadow") * 0.005 + hero.st("stealth") * 0.3 + (0.15 if hr < 5.0 or hr > 21.0 else 0.0), 0.0, 0.6)

func raid_block(sid: int) -> String: # why you cannot, or "" if you can
	var t: Dictionary = world.s.setts[sid]
	if field.live or field.dungeon: return "You are already in a fight."
	if t.owner == nation(): return "%s is ours." % t.name
	if t.battle >= 0: return "A battle is already under way there."
	if t.type >= 2: return "No band of raiders can take a city. That needs an army, so win over the council."
	if not field.towns.has(sid): return "Get closer first."
	return ""

func raid(sid: int) -> bool:
	if raid_block(sid) != "": return false
	var b := world.raid(sid, nation(), surprise(sid))
	if b.is_empty(): return false
	field.live = LiveBattle.new()
	field.live.start(field, b)
	return true

func sabotage_odds(sid: int) -> float:
	var t: Dictionary = world.s.setts[sid]
	return clampf(0.2 + hero.lvl("shadow") * 0.012 + hero.st("stealth") * 0.5 - t.type * 0.12, 0.05, 0.95)
func sabotage(sid: int) -> void: # the shadow build's lever on the war
	var t: Dictionary = world.s.setts[sid]
	if world.s.hour < t.get("sab", -99.0) + 24.0: return
	t["sab"] = world.s.hour
	if rng.randf() < sabotage_odds(sid):
		var n: float = t.garrison * rng.randf_range(0.25, 0.45)
		t.garrison -= n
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
			n = 6.0 + hero.lvl("faith") * 0.5 * (1.0 + hero.st("heal"))
			hero.gain("faith", 45.0, world)
		"drill":
			n = 6.0 + hero.lvl("command") * 0.5
			hero.gain("command", 45.0, world)
		"supply":
			if not pay(80): return
			n = 25.0
	t["aid"] = world.s.hour
	t.garrison = minf(t.garrison + n, World.CAP[t.type] * 1.7)
	say("%d more stand ready to defend %s. +%d influence" % [n, t.name, gain_influence(4.0 + n * 0.15)], Color.LIGHT_GREEN)
	pass_time(3.0)

# ---------------------------------------------------------------- rumours
func rumors(sid: int) -> Array:
	var t: Dictionary = world.s.setts[sid]
	var out := []
	var foes: Array = world.s.armies.filter(func(a): return a.nation != nation() and a.order == "attack" and a.state in ["muster", "march", "siege"])
	foes.sort_custom(func(a, b): return a.pos.distance_to(t.pos) < b.pos.distance_to(t.pos))
	for a in foes.slice(0, 2 + t.type):
		a.known = true
		var eta := eta_hours(a)
		if a.state == "siege": out.append({"text": "\"%s is under siege! The %s %s, some %d men, will storm it in about %d hours.\"" % [world.s.setts[a.target].name, world.nation(a.nation).adj, a.name, int(a.men / 10.0) * 10, eta], "sid": a.target, "danger": true})
		else: out.append({"text": "\"The %s %s under %s means to take %s.\" Some %d men, before the walls in about %d hours; the assault a day after at most." % [world.nation(a.nation).adj, a.name, a.commander, world.s.setts[a.target].name, int(a.men / 10.0) * 10, eta], "sid": a.target, "danger": true})
	for a in world.s.armies:
		if a.nation == nation() and a.order == "attack" and a.state in ["muster", "march", "siege"]: out.append({"text": ("Our %s lies before %s; the assault in about %d hours." if a.state == "siege" else "Our %s marches on %s; the assault in about %d hours.") % [a.name, world.s.setts[a.target].name, eta_hours(a) + (0 if a.state == "siege" else int(World.SIEGE_H))], "sid": a.target})
	var weak: Array = world.s.setts.filter(func(x): return x.owner != nation() and x.garrison < World.CAP[x.type] * 0.4 and x.pos.distance_to(t.pos) < 1500.0)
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
	var d := 0.0
	var p: Vector2 = a.pos
	for sid in a.path:
		d += p.distance_to(world.s.setts[sid].pos)
		p = world.s.setts[sid].pos
	return int(d / World.SPEED + (maxf(a.until - world.s.hour, 0.0) if a.state in ["muster", "siege"] else 0.0))

func best_target() -> int: # frontier settlement worth most to this build
	var best := -1
	var bv := 0.0
	for t in world.s.setts:
		if t.owner == nation() or not world.links[t.id].any(func(n): return world.s.setts[n].owner == nation()): continue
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
	var near: Array = world.s.pois.filter(func(p): return p.cleared < 0.0 and p.kind != "shrine" and p.pos.distance_to(t.pos) < 900.0)
	near.sort_custom(func(a, b): return a.pos.distance_to(t.pos) < b.pos.distance_to(t.pos))
	for p in near.slice(0, 2):
		out.append({"type": "clear", "poi": p.id, "gold": 90 + 60 * p.tier, "inf": 8 + 3 * p.tier, "text": "Clear %s" % p.name, "from": sid})
	var pals: Array = world.s.setts.filter(func(x): return x.owner == t.owner and x.id != sid and x.pos.distance_to(t.pos) < 1300.0)
	if not pals.is_empty():
		var d: Dictionary = pals[r.randi() % pals.size()]
		out.append({"type": "courier", "sid": d.id, "gold": 40 + int(d.pos.distance_to(t.pos) * 0.05), "inf": 5, "text": "Carry dispatches to %s" % d.name, "from": sid})
	if t.owner == nation():
		out.append({"type": "slay", "n": 0, "need": 8, "gold": 110, "inf": 12, "text": "Fell 8 enemy soldiers", "from": sid})
		var foes: Array = world.s.setts.filter(func(x): return x.owner != nation() and x.pos.distance_to(t.pos) < 1300.0)
		if not foes.is_empty():
			var d: Dictionary = foes[r.randi() % foes.size()]
			out.append({"type": "scout", "sid": d.id, "gold": 80, "inf": 10, "text": "Walk the streets of enemy-held %s and count its garrison" % d.name, "from": sid})
	return out.filter(func(o): return not hero.h.contracts.any(func(c): return c.text == o.text))

func accept(c: Dictionary) -> void:
	if hero.h.contracts.size() >= 6:
		say("Six contracts are enough for anyone", Color.GRAY)
		return
	hero.h.contracts.append(c)
	if c.has("poi"): world.s.pois[c.poi].found = true
	ui.map_dirty = true

func progress(type: String, key := -1) -> void:
	for c in hero.h.contracts.duplicate():
		if c.type != type: continue
		if type == "slay":
			c.n += 1
			if c.n < c.need: continue
		elif c.get("poi", c.get("sid", -2)) != key: continue
		hero.h.contracts.erase(c)
		say("Contract complete: %s.  +%d gold, +%d influence" % [c.text, earn(c.gold), gain_influence(c.inf)], Color.GOLD)
		hero.gain_level_xp(40.0)
		Sfx.play("level")

# ---------------------------------------------------------------- travel
func travel(sid: int) -> void:
	var t: Dictionary = world.s.setts[sid]
	if field.live or field.dungeon:
		say("Not now", Color.TOMATO)
		return
	var from := Vector2(field.player.position.x, field.player.position.z)
	var hours := from.distance_to(t.pos) / 170.0
	var risk := 0.0 if t.owner == nation() else 0.3
	pass_time(hours)
	var dir : Vector2 = (from - t.pos).normalized()
	if t.battle >= 0:
		field.place_player(t.pos + dir * (World.radius(t) + 110.0))
		return
	field.place_player(t.pos + dir * (World.radius(t) + 26.0))
	save_game()
	if rng.randf() < risk * (1.0 - minf(hero.st("stealth"), 0.8)):
		say("A patrol has picked up your trail!", Color.TOMATO)
		field.ambush(3, t.owner)
