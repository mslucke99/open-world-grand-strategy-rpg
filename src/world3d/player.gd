class_name Player extends Actor
var hero: Hero
var cam: Camera3D
var yaw := 0.0
var pitch := -0.28
var vel := Vector3.ZERO
var vy := 0.0
var airborne := false
var dodge_t := 0.0
var dodge_dir := Vector3.ZERO
var blocking := false
var steed: Node3D        # where your horse stands when you are not on it
var _coming := false
var _mount_cd := 0.0
var using_bow := false
var walking := false     # [Z] switches between a walk and a run
var draw := 0.0
var veil := 0.0
var taunt := 0.0
var cds := {}
var rage := 0
var rage_t := 0.0
var melee_count := 0
var channel := {}
var weapon_node: MeshInstance3D
var off_node: MeshInstance3D
const TRAVEL_CLOTH := Color(0.32, 0.34, 0.37)
var _held := []
var _wardrobe := []
var _appearance := 0
var _steed_phase := 0.0
var _step := 0.0
var _potion_cd := 0.0
var shake := 0.0
var lock_face := 0.0
var script_input := {}   # the playtest drives this; empty for a human

func setup_player(f: Node3D) -> void:
	field = f
	hero = G.hero
	is_player = true
	side = G.nation()
	type = "player"
	d = {"skill": "blade", "look": "player", "name": hero.h.name}
	_appearance = posmod(hero.h.name.hash(), Models.SKINS.size())
	model = Models.person("player", TRAVEL_CLOTH, G.world.nation(side).color, "", _appearance)
	add_child(model)
	weapon_node = MeshInstance3D.new()
	model.get_node("arm_r").add_child(weapon_node)
	off_node = MeshInstance3D.new()
	model.get_node("arm_l").add_child(off_node)
	steed = Models.person("horse", Color(0.41, 0.27, 0.18), G.world.nation(side).color, "", _appearance % 2)
	field.outdoors.add_child(steed)
	cam = Camera3D.new()
	cam.fov = 68
	cam.far = 2600
	field.add_child(cam)
	cam.make_current()
	show_gear()

func show_gear() -> void:
	if posing: return
	var gear: Dictionary = hero.h.gear
	var armor_item: Dictionary = gear.get("armor", {})
	var faction: Color = G.world.nation(side).color
	var outfit: String = armor_item.get("base", "")
	var clothing := TRAVEL_CLOTH
	if not armor_item.is_empty():
		var dye: Color = DB.COLORS.get(armor_item.get("theme", ""), TRAVEL_CLOTH)
		clothing = clothing.lerp(dye, 0.36 if outfit == "robe" else 0.16)
	var quiver: bool = gear.has("bow")
	var charm: bool = gear.has("charm")
	var wardrobe := [outfit, clothing, faction, quiver, charm]
	if wardrobe != _wardrobe:
		_wardrobe = wardrobe
		Models.dress(model, "player", clothing, faction, outfit, _appearance, quiver, charm)
	var w := hero.weapon("bow" if using_bow else "weapon")
	var off: Dictionary = gear.get("offhand", {}) if not using_bow and not hero.two_handed() else {}
	var weapon_grade := mini(2, int(w.get("tier", 0)) / 2)
	var off_grade := mini(2, int(off.get("tier", 0)) / 2)
	var key := [w.base, w.has("none"), w.get("theme"), weapon_grade, off.get("base"), off.get("theme"), off_grade, faction]
	if key == _held: return
	_held = key
	var weapon_color: Color = DB.COLORS.get(w.get("theme", "blade"), faction)
	weapon_node.mesh = null if w.has("none") else Models.equipment(DB.BASES[w.base].look, weapon_color, weapon_grade)
	var off_color: Color = faction if off.get("base") == "shield" else DB.COLORS.get(off.get("theme", ""), faction)
	off_node.mesh = null if off.is_empty() else Models.equipment(off.base, off_color, off_grade)

var posing := false       # you are somebody else, for one night: see Nights
func guise(look_: Dictionary) -> void:
	posing = not look_.is_empty()
	for n in [weapon_node, off_node]: n.get_parent().remove_child(n)
	_wardrobe = []
	_held = []
	draw = 0.0
	if posing: Cast.dress(self, look_)
	else:
		model.free()
		model = Models.person("player", TRAVEL_CLOTH, G.world.nation(side).color, "", _appearance)
		add_child(model)
	model.get_node("arm_r").add_child(weapon_node)
	model.get_node("arm_l").add_child(off_node)
	weapon_node.mesh = null
	off_node.mesh = null
	if not posing: show_gear()

func input_on() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not script_input.is_empty()
func act(a: String) -> bool:
	if G.ui.lockpick.visible: return false # your hands are full
	if not script_input.is_empty(): return script_input.get(a, false)
	return input_on() and Input.is_action_pressed(a)

func look(rel: Vector2) -> void:
	var turn := Prefs.turn(rel)
	yaw -= turn.x
	pitch = clampf(pitch - turn.y, -1.25, 0.75)

func on_action(a: String) -> void:
	if dead or posing and not a in ["jump", "walk"]: return
	match a:
		"jump":
			if not perch.is_empty(): # leap down
				perch = {}
				vy = 4.5
				airborne = true
				vel = (move_dir() if move_dir().length() > 0.1 else Basis(Vector3.UP, yaw) * Vector3.FORWARD) * 8.0
			elif not airborne and spend_sp(6):
				vy = 7.4 if mounted else 6.2
				airborne = true
		"dodge":
			if dodge_t <= 0.0 and not mounted and not disabled() and spend_sp(20):
				var m := move_dir()
				dodge_dir = m if m.length() > 0.1 else -global_basis.z
				dodge_t = 0.42
				field.sound("swing", position)
		"swap":
			using_bow = not using_bow and hero.h.gear.get("bow") != null
			if not using_bow and hero.h.gear.get("bow") == null: G.say("You have no bow", Color.GRAY)
			show_gear()
		"horse":
			ride()
		"walk":
			walking = not walking
			G.say("You walk. Quiet steps draw fewer eyes." if walking else "You run. Hold [Shift] to run flat out.", Color.GRAY)
		"loadout": swap_loadout()
		"raid": G.ui.open_raid()
		"speak": field.sentences.speak(G.sentence())
		"word":
			var mine: Array = hero.h.get("sentences", [])
			if mine.size() < 2: G.say("Put more sentences together under your character  [C]", Color.GRAY)
			else:
				hero.h["said"] = (hero.h.get("said", 0) + 1) % mine.size()
				G.say(Sentences.text(G.sentence()), DB.COLORS[Sentences.VERBS[G.sentence().verb].theme])
		"orders":
			if orders_t > 0.0 and field.live and field.live.my_side >= 0:
				orders_t = 0.0
				G.ui.open_hope()
			else: orders_t = 3.0
		"arrow":
			var keys: Array = hero.arrows.keys()
			hero.h.arrow = keys[(keys.find(hero.h.arrow) + 1) % keys.size()]
			G.say("Nocking %s: %s" % [DB.ARROWS[hero.h.arrow].name, DB.ARROWS[hero.h.arrow].desc], Color.WHEAT)
		"heal_potion", "mana_potion":
			var k := "health" if a == "heal_potion" else "mana"
			if _potion_cd > 0.0: return
			if hero.h.potions[k] <= 0: G.say("No %s potions left" % k, Color.GRAY)
			else:
				hero.h.potions[k] -= 1
				_potion_cd = 4.0
				Sfx.play("faith")
				if k == "health": hero.hp = minf(hero.hp + 40 + hero.st("max_hp") * 0.35, hero.st("max_hp"))
				else: hero.mp = minf(hero.mp + 40 + hero.st("max_mp") * 0.4, hero.st("max_mp"))
		_:
			if a.begins_with("slot") and orders_t > 0.0: give_order(ORDERS[int(a.substr(4)) - 1][0])
			elif a.begins_with("slot"):
				var id: String = hero.h.hotbar[int(a.substr(4)) - 1]
				if id != "": cast(id)

# ---------------------------------------------------------------- orders
const ORDERS := [["with", "With me"], ["hold", "Hold here"], ["shields", "Shields"], ["loose", "Loose"], ["go", "Go now"], ["back", "Fall back"]]
var orders_t := 0.0        # while the orders are up, the number keys give them
func give_order(what: String) -> void:
	orders_t = 0.0
	var there := position if what != "go" else aim_point(45.0)
	var n := 0
	for a in field.actors:
		if a.leader != self or a.dead: continue
		a.obey(what, field.at(field.flat(there)))
		n += 1
	swing(0.4)
	Sfx.play("command")
	for q in ORDERS: if q[0] == what: G.say(q[1] + "!" if n > 0 else "Nobody follows you.", Color.WHEAT)
	if field.live: field.live.call_change()

# ---------------------------------------------------------------- your horse
func set_mounted(on: bool) -> void:
	if on == mounted: return
	_coming = false
	if on:
		steed.get_parent().remove_child(steed)
		steed.transform = Transform3D.IDENTITY
		steed.visible = true
		saddle(steed)
		Sfx.play("step")
	else:
		mounted = false
		horse = null
		radius = 0.4
		height = 1.8
		remove_child(steed)
		field.outdoors.add_child(steed)
		steed.position = field.resolve(position + global_basis.x * 1.3, 0.7)
		steed.position.y = field.ground(steed.position.x, steed.position.z)
		steed.rotation = Vector3(0, rotation.y, 0)
		model.position = Vector3.ZERO
		model.rotation.y = 0.0
		for k in ["leg_l", "leg_r"]: model.get_node(k).rotation.z = 0.0

func ride() -> void: # H: get on, get off, or whistle
	if mounted: set_mounted(false)
	elif field.dungeon: G.say("No place for a horse", Color.GRAY)
	elif not perch.is_empty(): G.say("Climb down first", Color.GRAY)
	elif _mount_cd > 0.0: G.say("Your horse has bolted. It will be back in %d seconds." % ceili(_mount_cd), Color.GRAY)
	elif field.in_room(position): G.say("Not indoors", Color.GRAY)
	elif steed.position.distance_to(position) < 4.5: set_mounted(true)
	else:
		_coming = true
		if steed.position.distance_to(position) > 45.0: steed.position = position + Basis(Vector3.UP, yaw) * Vector3(6, 0, 34)
		G.say("You whistle for your horse", Color.GRAY)
		field.sentry.whistle()

func thrown() -> void:
	set_mounted(false)
	_mount_cd = 10.0
	stagger = maxf(stagger, 0.7)
	shake = 0.8
	G.say("You are thrown from the saddle!", Color.TOMATO)

func _tick_steed(dt: float) -> void:
	_mount_cd -= dt
	if mounted or field.dungeon: return
	var v := position - steed.position
	v.y = 0.0
	var trot := 0.0
	if _coming and _mount_cd <= 0.0:
		if v.length() < 2.6:
			if perch.is_empty() and not dead and not field.in_room(position): set_mounted(true)
			_coming = false
			return
		trot = 17.0
	elif _mount_cd > 0.0 and v.length() < 30.0:
		v = -v
		trot = 12.0
	if trot > 0.0:
		var p: Vector3 = field.resolve(steed.position + v.normalized() * trot * dt, 0.7)
		steed.rotation.y = lerp_angle(steed.rotation.y, atan2(-v.x, -v.z), minf(dt * 8.0, 1.0))
		steed.position = Vector3(p.x, field.ground(p.x, p.z), p.z)
	_steed_phase += dt * (2.0 + trot * 1.25)
	Models.pose_horse(steed, _steed_phase, trot)

## Next saved set of gear, abilities and arrows.
func swap_loadout(i := -1) -> void:
	if i < 0:
		for k in [1, 2]:
			var j: int = (hero.h.loadout + k) % 3
			if hero.h.loadouts[j].has("gear"):
				i = j
				break
	if i < 0: G.say("You have only one loadout. Set up another under gear  [I]", Color.GRAY)
	if i < 0 or i == hero.h.loadout: return
	using_bow = hero.use_loadout(i, using_bow, G.world)
	draw = 0.0
	_pending = -1.0
	channel = {}
	_cd = maxf(_cd, 0.9 if field.in_danger else 0.1)
	show_gear()
	Sfx.play("clang")
	G.say("Loadout: %s" % hero.loadout_name(i), Color.WHEAT)

func spend_sp(n: float) -> bool:
	if hero.sp < n: return false
	hero.sp -= n
	return true

func move_dir() -> Vector3:
	var v := Vector3(float(act("right")) - float(act("left")), 0, float(act("back")) - float(act("forward")))
	return (Basis(Vector3.UP, yaw) * v).normalized()

var carried := false # something else is moving you: see Crossing
func tick(dt: float) -> void:
	max_hp = hero.st("max_hp")
	hp = hero.hp
	if carried:
		if field.dungeon == null: field.crossing.carry(dt)
		if carried:
			moving = 0.0
			animate(dt)
			_camera(dt)
		return
	if dead:
		dead_t += dt
		model.rotation.x = minf(dead_t * 4.0, PI / 2)
		_camera(dt)
		return
	if _climbing(dt):
		_camera(dt)
		return
	_tick_steed(dt)
	if mounted and field.in_room(position): set_mounted(false)
	tick_status(dt)
	if dead: return
	armor = hero.st("armor") + mod("armor")
	_cd -= dt
	_potion_cd -= dt
	orders_t = maxf(orders_t - dt, 0.0)
	veil = maxf(veil - dt, 0.0)
	taunt = maxf(taunt - dt, 0.0)
	lock_face = maxf(lock_face - dt, 0.0)
	rage_t -= dt
	if rage_t <= 0.0: rage = 0
	for k in cds.keys():
		cds[k] -= dt
		if cds[k] <= 0.0: cds.erase(k)
	hero.hp = minf(hero.hp + (hero.st("hp_regen") * 0.6 + mod("hp_regen") + (0.0 if field.in_danger else 0.6)) * dt, max_hp)
	hero.mp = minf(hero.mp + (2.2 + hero.st("mp_regen") + (6.0 if ley != "" else 0.0)) * dt, hero.st("max_mp"))
	if banner: hero.sp = minf(hero.sp + 7.0 * dt, hero.st("max_sp"))
	if model.get_child_count() > 0: model.visible = veil <= 0.0 or fmod(veil, 0.24) < 0.07
	if not channel.is_empty():
		channel.t -= dt
		if channel.t <= 0.0:
			channel.n -= 1
			channel.t = 0.28
			_nova(channel.a)
			swing(0.26)
			if channel.n <= 0: channel = {}
	var dir := move_dir()
	blocking = not posing and act("block") and not using_bow and not mounted and not disabled() and dodge_t <= 0.0 and DB.BASES[hero.weapon().base].skill not in DB.MAGIC or (act("block") and _has_shield() and not using_bow)
	var sprint := act("sprint") and dir.length() > 0.1 and hero.sp > 1.0 and not blocking
	var fighting: bool = field.in_danger or field.live != null
	if sprint and walking: walking = false
	var spd := (2.1 if walking else 5.6 if fighting else 5.0) * (1.0 + hero.st("move")) * speed_mult()
	if mounted: spd = (4.0 if walking else (14.5 if sprint else 10.0) if fighting else (17.5 if sprint else 11.5)) * speed_mult() * (1.0 + 0.02 * Crafts.rank(hero.h, "riding"))
	elif sprint:
		spd *= 1.6 if fighting else 1.74
		hero.sp -= 7.0 * dt
	elif blocking or draw > 0.0: spd *= 0.5
	spd *= field.terrain_speed(position)
	field.wayside.current(dt)
	if not sprint: hero.sp = minf(hero.sp + (13.0 + hero.st("sp_regen")) * dt * (0.4 if blocking else 1.0), hero.st("max_sp"))
	if disabled(): dir = Vector3.ZERO
	var want := dir * spd
	if dodge_t > 0.0:
		dodge_t -= dt
		want = dodge_dir * 13.5
		model.rotation.x = -sin((0.42 - dodge_t) / 0.42 * PI) * 0.9
	else: model.rotation.x = 0.0
	vel = vel.lerp(want, minf(dt * (4.0 if mounted else 12.0), 1.0))
	if not disabled() and input_on() and not posing: _attack(dt)
	var busy := lock_face > 0.0 or blocking or draw > 0.0
	if mounted:
		face(vel, dt)
		model.rotation.y = lerp_angle(model.rotation.y, yaw - rotation.y if busy else 0.0, minf(dt * 14.0, 1.0)) # turn in the saddle
	elif busy: rotation.y = lerp_angle(rotation.y, yaw, minf(dt * 18.0, 1.0))
	else: face(vel, dt)
	_move(dt)
	animate(dt)
	var al: Node3D = model.get_node("arm_l")
	var aiming := using_bow and draw > 0.0
	var blend := minf(dt * 14.0, 1.0)
	al.rotation.x = lerpf(al.rotation.x, 1.13 if blocking or aiming else 0.3 - sin(_phase) * minf(moving * 0.1, 0.5), blend)
	al.rotation.y = lerpf(al.rotation.y, -1.05 if blocking and _has_shield() else 0.0, blend)
	if aiming: model.get_node("arm_r").rotation.x = 1.45
	if moving > 2.0 and not airborne and not mounted:
		_step -= dt * moving
		if _step <= 0.0:
			_step = 3.0
			Sfx.play("step_" + field.soundscape.footing(position))
	_camera(dt)

func _has_shield() -> bool:
	var o: Variant = hero.h.gear.get("offhand")
	return o != null and o.base == "shield" and not hero.two_handed()

func _move(dt: float) -> void:
	moving = vel.length()
	pace = lerpf(pace, moving, minf(dt * 4.0, 1.0))
	if not perch.is_empty():
		position = on_perch(position + vel * dt)
		return
	var p: Vector3 = field.ford.balk(position, field.resolve(position + vel * dt, radius))
	var g: float = field.ground(p.x, p.z)
	if airborne:
		vy -= 17.0 * dt
		p.y = position.y + vy * dt
		if p.y <= g and vy < 0.0:
			p.y = g
			airborne = false
	else: p.y = lerpf(position.y, g, minf(dt * 18.0, 1.0))
	position = p

var _side := 1.0
var _far := 3.0
func _camera(dt: float) -> void:
	shake = maxf(shake - dt * 2.0, 0.0)
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	var head := position + Vector3(0, 2.9 if mounted else 1.75, 0) + b.x * (0.0 if mounted else 0.55)
	var lean: float = smoothstep(0.0, 1.0, field.talk.lean) # somebody is speaking to you, and you are standing still
	var dist := lerpf(8.0, 6.2, lean) if mounted else (3.4 if draw > 0.0 else lerpf(5.4, 2.6, lean))
	if lean > 0.0: # you to one side of the picture, and whoever it is to the other
		var them: Vector3 = field.talk.focus()
		if them != Vector3.INF: _side = move_toward(_side, -1.0 if b.x.dot((them - position).normalized()) < -0.35 else 1.0, dt * 1.6)
		head += b.x * (0.98 * _side - 0.55) * lean - Vector3(0, 0.14 * lean, 0)
	else: _side = 1.0
	weapon_node.visible = lean < 0.3 # nobody chats with a sword in their hand
	off_node.visible = lean < 0.3
	if lean > 0.0 and field.talk.focus() != Vector3.INF: _far = lerpf(_far, clampf(field.talk.focus().distance_to(position), 2.0, 26.0), minf(dt * 1.5, 1.0))
	cam.fov = lerpf(68.0, remap(_far, 2.0, 26.0, 56.0 if mounted else 53.0, 34.0), lean) # further off, closer in
	if field.in_room(position) or field.dungeon and field.dungeon.indoors: dist = minf(dist, 2.9)
	var k := 0.6
	var close: bool = field.dungeon != null and field.dungeon.indoors
	var step := 0.1 if close else 0.3
	while k < dist: # pull in when a wall or hillside is in the way
		var q := head + b.z * (k + (0.25 if close else 0.0)) # in a small room the lens keeps off the wallpaper
		if field.solid(q) or q.y < field.ground(q.x, q.z) + 0.25: break
		k += step
	var want := head + b.z * maxf(k - step, 0.5)
	cam.position = cam.position.lerp(want, minf(dt * 22.0, 1.0)) if cam.position.distance_to(want) < 12.0 else want
	for a in field.actors: # nobody, and no horse, stands in front of the lens
		if a != self: a.visible = Vector2(a.position.x - cam.position.x, a.position.z - cam.position.z).length() > (2.4 if a.mounted else 1.1) or absf(a.position.y - cam.position.y) > 4.0
	if not mounted: steed.visible = Vector2(steed.position.x - cam.position.x, steed.position.z - cam.position.z).length() > 3.0
	cam.rotation = Vector3(pitch, yaw, 0) + Vector3(randf() - 0.5, randf() - 0.5, 0) * shake * 0.05
	var out: Vector3 = field.dungeon.eye if field.dungeon else Vector3.INF
	if out != Vector3.INF:
		cam.position = out
		cam.fov = field.dungeon.lens
	if posing: model.visible = out == Vector3.INF

## Where the crosshair points: a foe near the ray, else the ground.
func aim_point(max_d := 70.0) -> Vector3:
	var o := cam.position
	var v := -cam.basis.z
	var best := Vector3.INF
	var bs := 1.7
	for a in field.actors:
		if a.dead or not a.seen or not field.hostile(self, a): continue
		var to: Vector3 = a.chest() - o
		var along := to.dot(v)
		if along < 3.0 or along > max_d + 6.0: continue
		var off: float = (to - v * along).length() - a.radius * 0.5 - along * 0.012
		if off < bs:
			bs = off
			best = a.chest()
	if best != Vector3.INF: return best
	var t := 4.0
	while t < max_d:
		var p := o + v * t
		if p.y < field.ground(p.x, p.z) or field.solid(p): return p
		t += 0.8
	return o + v * max_d

func out_mult() -> float: return G.world.diff().out * (1.0 + mod("dmg_all") + rage * 0.08)
func damage(skill: String) -> float: return hero.base_damage(skill) * hero.power(skill) * out_mult()
func aspd() -> float: return 1.0 + hero.st("aspd") + mod("aspd")

func _attack(dt: float) -> void:
	var w := hero.weapon("bow" if using_bow else "weapon")
	var base: Dictionary = DB.BASES[w.base]
	if using_bow: # hold to draw, release to loose
		if act("attack") and _cd <= 0.0:
			if draw == 0.0: draw = 0.01
			draw = minf(draw + dt * aspd() / 0.75, 1.0)
			lock_face = 0.3
		elif draw > 0.0:
			if draw > 0.25: _loose(draw)
			draw = 0.0
			_cd = 0.25 / aspd()
		return
	if _pending >= 0.0:
		_pending -= dt * aspd()
		if _pending < 0.0: _melee(w, base)
	if act("attack") and _cd <= 0.0 and not blocking:
		_cd = base.cd / aspd()
		lock_face = 0.35
		swing(minf(base.cd * 0.9, 0.6) / aspd())
		if base.get("ranged", false):
			var dir := (aim_point() - chest()).normalized()
			field.sound(base.skill, position)
			field.shoot(self, chest() + dir * 0.9, dir * 34.0, damage(base.skill) * 0.75, {"skill": base.skill, "status": {"fire": "burn", "frost": "chill", "storm": "shock"}.get(base.skill, ""), "weak": true}, "orb")
			veil = 0.0
		else:
			_pending = base.cd * 0.3
			field.sound("swing", position)
			hero.sp = maxf(hero.sp - 3.0, 0.0)

func _melee(w: Dictionary, base: Dictionary) -> void:
	var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var struck := false
	var long: float = base.reach + (0.9 if mounted else 0.0)
	for a in field.near(position + fwd * long * 0.5, long + 1.5):
		if a.dead or not field.hostile(self, a) or not level_with(a): continue
		var to: Vector3 = a.position - position
		to.y = 0.0
		if to.length() - a.radius > long or to.normalized().dot(fwd) < 0.35 and to.length() > 1.0 or not field.clear_line(chest(), a.chest()): continue
		melee_hit(a, damage(w.skill), w.skill, {"stagger": base.get("stagger", 0.0)})
		struck = true
	if struck: shake = 0.25
	elif veil > 0.0 and veil < 1.0: veil = 0.0

func melee_hit(a: Actor, amount: float, skill: String, o := {}) -> void:
	o["melee"] = true
	field.hit(self, a, amount, skill, o)
	melee_count += 1
	if hero.flag("f_chain4") and melee_count % 4 == 0: field.chain(self, chest(), damage("storm") * 0.9, 4, 14.0, "shock")

func _loose(power: float) -> void:
	var dir := (aim_point(90.0) - chest()).normalized()
	field.sound("bow", position)
	_arrow(dir, damage("archery") * lerpf(0.4, 1.25, power), {})
	if hero.flag("f_double") and randf() < 0.25: _arrow(dir.rotated(Vector3.UP, 0.03), damage("archery") * power, {})

func _arrow(dir: Vector3, amount: float, o: Dictionary) -> void:
	var ar: Dictionary = DB.ARROWS[hero.h.arrow]
	o["skill"] = "archery"
	o["status"] = ar.get("status", "")
	if hero.flag("f_ignite_arrows"): o["status2"] = "burn"
	if hero.h.arrow == "bodkin":
		o["true"] = true
		amount *= 1.15
	if hero.flag("f_pierce"): o["pierce"] = true
	field.shoot(self, chest() + dir * 0.8, dir * o.get("speed", 58.0), amount, o, "arrow")

# ---------------------------------------------------------------- abilities
func ability_cost(id: String) -> float: return DB.ABILITIES[id].cost * (1.0 - hero.st("cost")) * (0.8 if DB.ABILITIES[id].skill == "shadow" and LooseEnds.lent(field.world) else 1.0)

const WARD := 0.7          # damage turned per point of mana spent
const WARD_MOST := 0.4     # of all the mana you can hold
func cast(id: String) -> void:
	if field.world.s.has("hushed"): return # there is nothing there to answer
	var a: Dictionary = DB.ABILITIES[id]
	if not hero.known.has(id) or cds.has(id) or disabled() or dead: return
	if field.sentences.mute > 0.0: return
	if a.skill == "shadow" and LooseEnds.asleep(field.world): return G.say(LooseEnds.book().lent_no, Color.GRAY)
	if a.res == "mp" and field.world.s.has("ash"): return G.say("You hold out your hands. They are only hands.", Color.GRAY)
	if mounted and a.kind == "dash": set_mounted(false)
	var c := ability_cost(id)
	if (hero.mp if a.res == "mp" else hero.sp) < c:
		G.say("Not enough %s" % ("mana" if a.res == "mp" else "stamina"), Color.GRAY)
		return
	var free = hero.flag("f_echo") and a.res == "mp" and randf() < 0.2
	if not free:
		if a.res == "mp":
			hero.mp -= c
			absorb = maxf(absorb, minf(absorb + c * WARD, hero.st("max_mp") * WARD_MOST)) # spent mana hangs about the caster as a ward
		else: hero.sp -= c
		cds[id] = a.cd * (1.0 - hero.st("cdr"))
	lock_face = 0.4
	swing(0.45)
	field.sound(a.skill if Sfx.DEFS.has(a.skill) else "swing", position)
	var amount: float = damage(a.skill) * a.get("dmg", 0.0)
	var o := {"skill": a.skill, "status": a.get("status", ""), "stagger": a.get("stagger", 0.0), "ability": true, "leech": a.get("leech", 0.0)}
	var rad: float = a.get("radius", 0.0) * (1.0 + hero.st("aoe"))
	match a.kind:
		"old": field.arts.use(id, a)
		"bolt", "blast", "volley":
			var dir := (aim_point() - chest()).normalized()
			if a.kind == "blast": o["blast"] = rad
			if a.get("pierce", false): o["pierce"] = true
			for i in a.get("n", 1):
				var dd := dir.rotated(Vector3.UP, (i - (a.get("n", 1) - 1) / 2.0) * 0.09)
				o["speed"] = a.speed
				if a.skill == "archery": _arrow(dd, amount, o.duplicate())
				else: field.shoot(self, chest() + dd, dd * a.speed, amount, o.duplicate(), "orb" if a.kind != "blast" else "big")
		"nova":
			if a.has("ticks"): channel = {"n": a.ticks, "t": 0.0, "a": id}
			else: _nova(id)
		"cone":
			var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
			field.fx_ring(position + fwd * rad * 0.5, rad * 0.6, DB.COLORS[a.skill])
			for e in field.near(position, rad + 1.0):
				if field.hostile(self, e) and ((e.position - position).normalized().dot(fwd) > 0.3 or e.position.distance_to(position) < 1.2): melee_hit(e, amount, a.skill, o.duplicate())
			shake = 0.4
		"chain": field.chain(self, chest(), amount, a.n, a.range, a.status, aim_point(a.range))
		"rain": field.rain(self, aim_point(45.0), rad, amount, a.ticks, a.dur, o)
		"dash":
			var m := move_dir()
			dodge_dir = m if m.length() > 0.1 and not a.has("dmg") else Basis(Vector3.UP, yaw) * Vector3.FORWARD
			if a.has("veil"): 
				if m.length() > 0.1: dodge_dir = m
				veil = a.veil
			dodge_t = 0.42
			if amount > 0.0:
				for e in field.near(position + dodge_dir * a.range * 0.5, a.range * 0.6 + 1.0):
					var rel: Vector3 = e.position - position
					if field.hostile(self, e) and (rel - dodge_dir * rel.dot(dodge_dir)).length() < rad + e.radius: melee_hit(e, amount, a.skill, o.duplicate())
		"heal":
			var amt: float = (a.heal + hero.lvl("faith") * 0.8) * (1.0 + hero.st("heal"))
			var healed: float = field.heal(self, amt)
			for e in field.near(position, rad):
				if e != self and e.side == side and not e.calm: healed += field.heal(e, amt * (1.0 if a.has("full") else 0.5))
			field.fx_ring(position, rad, DB.COLORS.faith)
			hero.gain("faith", healed * 0.22, G.world)
		"summon":
			var best := "spearman"
			var tr: Dictionary = G.world.boons(side).troops
			for k in tr:
				if best == "spearman" or tr[k] > tr[best]: best = k
			for i in a.n:
				var u: Actor = field.spawn(best, side, position + Vector3(i * 1.6 - 1.6, 0, 2.0), hero_power())
				u.leader = self
				u.slot = 8 + i
				u.expires = a.dur
				u.empower_retinue()
			hero.gain("command", 20.0, G.world)
		"buff":
			var crowd := [self]
			if a.has("ally"):
				for e in field.near(position, rad):
					if e != self and e.side == side and not e.calm: crowd.append(e)
				hero.gain("command" if a.skill == "command" else a.skill, 6.0 + crowd.size() * 2.0, G.world)
			else: hero.gain(a.skill, 7.0, G.world)
			var k := 1.0 + hero.st("dmg_" + a.skill) * 0.4
			var mods := {}
			for q in a.get("mods", {}): mods[q] = a.mods[q] * (1.0 if q.begins_with("f_") else k)
			for e in crowd: e.buffs.append({"mods": mods, "t": a.dur, "id": id})
			if a.has("veil"): veil = a.veil
			if a.has("absorb"): absorb = a.absorb * k
			if a.has("taunt"): taunt = a.dur
			field.fx_ring(position, maxf(rad, 2.5), DB.COLORS[a.skill])
	if a.kind in ["bolt", "blast", "volley", "nova", "cone", "chain", "rain"] and mod("f_unseen") <= 0.0: veil = minf(veil, 0.6) # the strike itself still counts as unseen

func hero_power() -> float: return 1.0 + hero.h.level * 0.02

func _nova(id: String) -> void:
	var a: Dictionary = DB.ABILITIES[id]
	var rad: float = a.radius * (1.0 + hero.st("aoe"))
	field.fx_ring(position, rad, DB.COLORS[a.skill])
	shake = 0.35
	for e in field.near(position, rad + 1.0):
		if field.hostile(self, e): field.hit(self, e, damage(a.skill) * a.dmg, a.skill, {"status": a.get("status", ""), "stagger": a.get("stagger", 0.0), "ability": true, "area": true, "melee": a.skill in ["blade", "great"]})
