class_name Actor extends Node3D
## Any fighting body. Units run tick() below; Player overrides it. Movement uses the field's
## height map and obstacle hash instead of the physics engine, so sixty of these stay cheap.
const MONSTER := 9
var field: Node3D
var side := -1               # nation id, MONSTER, or -1 for townsfolk
var type := ""
var d := {}
var hp := 1.0
var max_hp := 1.0
var armor := 0.0
var dmg := 1.0
var crit := 0.04
var calm := false            # peaceful garrison and townsfolk: neither hits nor can be hit
var boss := false
var captain := {}            # a named commander, if this is one
var title := ""
var stride := 1.6            # walking pace of people about their business
var is_player := false
var dead := false
var dead_t := 0.0
var target: Actor
var leader: Actor            # set for the player's followers
var member := {}             # retinue record
var slot := 0
var post := Vector3.INF      # where to stand when nothing is happening
var aggro := 26.0
var in_battle := false
var objective_guard := false
var poi := -1
var army_id := -1
var expires := -1.0
var status := {}             # burn/poison/shock/mark/freeze -> seconds
var chill := 0.0             # 0..5 stacks
var dot := {}                # burn/poison -> dps
var dot_src: Actor
var stagger := 0.0
var absorb := 0.0
var buffs: Array = []        # [{mods, t}]
var model: Node3D
var radius := 0.4
var height := 1.8
var _cd := 0.0
var _think := 0.0
var _push := Vector3.ZERO
var _phase := randf() * 6.0
var _swing := 0.0
var _swing_len := 0.4
var _pending := -1.0
var _blind := 0.0         # seconds spent in range of a target that cannot be seen from here
var moving := 0.0
var seen := false            # not hidden behind a building, for bars and aim assist
var _mark: MeshInstance3D
# On horseback
const SEAT := 0.95
var mounted := false
var horse: Node3D
var pace := 0.0             # smoothed speed: what a charge is worth
var _head := Vector3.ZERO   # a horse cannot turn on the spot
var _ride := 0.0            # seconds left of riding clear after a blow
var _turn := 1.0 if randf() < 0.5 else -1.0
# Ground worth holding
var perch := {}             # the tower this one stands on: plain data, so it outlives a rebuilt town
var ley := ""               # element of the ley circle underfoot ("any" for a neutral one)
var cover := false
var banner := false
var _seek := {}
var _los := false
var _climb := -1.0
var _idle := 0.0
var patience := 12.0        # how long a shooter waits in position for the enemy to come
var _stuck := 0.0
var _detour := 0.0
# Battle sense
var smart := true           # off only for the tactics test, which pits one side's wits against the other's
var _shun := Vector3.ZERO   # the way out from under a falling spell
var _rally := 0.0           # seconds left of falling back to be seen to
var _haven: Actor
var _rallied := false
var _alert := randf() < 0.75 # not everyone is quick enough to get out of the way
var _pace := 1.0           # under 1 while waiting for the rest of the line

func setup(f: Node3D, t: String, s: int, power := 1.0) -> void:
	field = f
	type = t
	side = s
	d = DB.TROOPS[t]
	max_hp = d.hp * power
	dmg = d.dmg * power
	armor = d.armor
	var cloth := Color(0.4, 0.36, 0.3)
	var accent := Color(0.5, 0.42, 0.3)
	if s >= 0 and s < G.world.s.nations.size():
		accent = G.world.nation(s).color
		cloth = accent.darkened(0.45).lerp(Color(0.45, 0.4, 0.35), 0.45)
		if d.has("theme") and d.look == "staff": cloth = DB.COLORS[d.theme].darkened(0.35)
		_apply_boons()
	elif t == "wolf": cloth = Color(0.35, 0.34, 0.36)
	elif t == "spider": cloth = Color(0.2, 0.16, 0.2)
	elif t == "bones" or t == "skeleton": cloth = Color(0.75, 0.72, 0.62)
	elif t == "wraith": cloth = Color(0.2, 0.4, 0.5)
	hp = max_hp
	model = Models.person(d.look, cloth, accent)
	add_child(model)
	if d.get("mounted", false) and f.dungeon == null: # riders go on foot underground
		var coat: Color = DB.COLORS[d.theme].darkened(0.55).lerp(Color(0.3, 0.22, 0.16), 0.35) if d.has("theme") else Color(0.38, 0.27, 0.18)
		saddle(Models.person("warhorse" if d.armor >= 30 or d.look == "staff" else "horse", coat, accent))
	if t == "troll": scale_body(1.7)
	_think = randf() * 0.5

## Soldiers share a third of what the land gives, in their own line of fighting.
func _apply_boons() -> void:
	var m: Dictionary = G.world.boons(side).mods
	var k := Boons.ALLY_SHARE
	dmg *= 1.0 + k * (m.get("dmg_" + d.skill, 0.0) + m.get("dmg_all", 0.0))
	max_hp = max_hp * (1.0 + k * m.get("hp_pct", 0.0)) + k * m.get("hp", 0.0) * 0.5
	armor += k * m.get("armor", 0.0) * (1.0 if d.skill == "bulwark" else 0.5)
	crit += k * m.get("crit", 0.0)

func empower_retinue() -> void:
	var h: Hero = G.hero
	dmg *= (1.0 + h.st("retinue_dmg")) * (1.0 + h.h.level * 0.03)
	max_hp *= (1.0 + h.st("retinue_hp")) * (1.0 + h.h.level * 0.03)
	hp = max_hp

func saddle(h: Node3D) -> void:
	horse = h
	mounted = true
	radius = 0.7
	height = 2.7
	if horse.get_parent() == null: add_child(horse)

func unsaddle() -> void: # the horse bolts; the rider fights on
	if horse: horse.queue_free()
	horse = null
	mounted = false
	radius = 0.4
	height = 1.8
	for k in ["leg_l", "leg_r"]: model.get_node(k).rotation.z = 0.0

func level_with(o: Actor) -> bool: return absf(o.position.y - position.y) < 2.4
func reach() -> float: return d.range * (1.35 if not perch.is_empty() else 1.0)
func gallop() -> float: return clampf((pace - 5.0) / 5.0, 0.0, 1.0) if mounted else 0.0

func climb(w: Dictionary, at_once := false) -> void:
	_climb = 0.0 if at_once else 0.9
	_seek = w
	if at_once: _arrive()

func _arrive() -> void:
	_climb = -1.0
	if not is_player and field.crew(_seek).size() >= 4: return # no room at the top
	perch = _seek
	_seek = {}
	_idle = 0.0
	position = perch.top + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))

func descend() -> void:
	if perch.is_empty(): return
	position = perch.base
	perch = {}
	_idle = 0.0

func scale_body(k: float) -> void:
	model.scale = Vector3.ONE * k
	radius = 0.4 * k
	height = 1.8 * k

func make_boss() -> void:
	boss = true
	max_hp *= 3.2
	hp = max_hp
	dmg *= 1.5
	scale_body(model.scale.x * 1.35)

func mod(k: String) -> float:
	var v := 0.0
	for b in buffs: v += b.mods.get(k, 0.0)
	return v

func chest() -> Vector3: return position + Vector3(0, height * 0.6, 0)
func disabled() -> bool: return stagger > 0.0 or status.has("freeze")
func speed_mult() -> float: return maxf(0.35, 1.0 - chill * 0.11) * (1.0 + mod("move"))

func tick(dt: float) -> void:
	if dead:
		dead_t += dt
		model.rotation.x = minf(dead_t * 4.0, PI / 2)
		model.position.y = 0.15 - maxf(dead_t - 3.0, 0.0) * 0.6
		if horse:
			horse.rotation.z = model.rotation.x
			horse.position.y = 0.3 - maxf(dead_t - 3.0, 0.0) * 0.7
			model.position.x = -1.1
		return
	tick_status(dt)
	if dead: return
	if expires > 0.0:
		expires -= dt
		if expires <= 0.0:
			field.remove(self)
			return
	_cd -= dt
	var move := Vector3.ZERO
	if not disabled():
		_think -= dt
		if _think <= 0.0:
			_think = randf_range(0.35, 0.6)
			_choose()
		move = _act(dt)
		if _detour > 0.0: # snagged on a house: go round it
			_detour -= dt
			move = move.rotated(Vector3.UP, _turn * 1.35)
	else: _pending = -1.0
	step(move, dt)
	animate(dt)

func _choose() -> void:
	_push = Vector3.ZERO
	var near: Array = field.near(position, 2.2)
	for o in near:
		if o == self or o.dead: continue
		var v: Vector3 = position - o.position
		v.y = 0.0
		var l := v.length()
		var want: float = radius + o.radius + 0.35
		if l < want: _push += (v / l if l > 0.05 else Vector3(randf() - 0.5, 0, randf() - 0.5)) * (want - l) * 2.5
	_shun = Vector3.ZERO
	if calm: return
	if smart and side >= 0 and side != MONSTER: _take_stock()
	if d.ai == "heal" or d.has("heals"):
		var hurt: Actor = null
		for o in field.actors:
			if not o.dead and not o.calm and o.side == side and o != self and o.hp < o.max_hp * 0.75 and o.position.distance_to(position) < d.get("heals", d.range) and (hurt == null or o.hp / o.max_hp < hurt.hp / hurt.max_hp): hurt = o
		if hurt and _cd <= 0.0:
			_cd = d.cd
			swing(0.5)
			field.heal(hurt, dmg * 1.6 * (1.0 + Boons.ALLY_SHARE * G.world.boons(side).mods.get("heal", 0.0)) if side != MONSTER else dmg)
			field.fx_beam(chest(), hurt.chest(), DB.COLORS.faith)
	var from := position
	var range_ := aggro
	if field.dungeon == null and not in_battle:
		if G.world.logistics.weather() == 2: range_ *= 0.63
		if field.land.biome_at(position.x, position.z) == Land.Biome.WOODLAND: range_ *= 0.78
	if leader:
		from = leader.position
		range_ = 24.0
	var best: Actor = null
	var bd := INF
	for o in field.actors:
		if o.dead or o == self or not field.hostile(self, o): continue
		if objective_guard and o.position.distance_squared_to(post) > 1156.0: continue
		var dd: float = o.position.distance_to(position)
		if leader and o.position.distance_to(from) > range_ and (o != leader.target or not smart or o.position.distance_to(from) > range_ + 10.0): continue
		if dd > range_ and o != target: continue
		if o.is_player:
			if field.player.veil > 0.0: continue
			if field.player.walking and o != target and not in_battle and dd > range_ * 0.5: continue # a quiet step
			if field.player.taunt > 0.0 and dd < 16.0: dd *= 0.2
		if o == target: dd *= 0.75
		if d.ai == "melee" and not level_with(o): dd += 12.0 # someone up a tower is trouble to reach
		var score := _worth(o, dd) if smart else dd
		if score < bd and (field.dungeon == null or dd < 3.0 or o == target or field.dungeon.sees(position, o.position)):
			bd = score
			best = o
	target = best
	if _climb < 0.0: _seek = {}
	_los = false
	_pace = 1.0
	if target == null: return
	if smart and side >= 0 and side != MONSTER and d.ai == "melee" and not leader: _keep_step()
	if d.ai != "melee" or not perch.is_empty(): _los = field.clear_line(chest(), target.chest())
	if perch.is_empty() and not mounted and _climb < 0.0 and d.look in ["bow", "staff"]: _seek = field.good_ground(self)

## Which foe to go for: distance, bent by what this kind of fighter is good against. Lower is better.
func _worth(o: Actor, dd: float) -> float:
	var v := dd
	var look: String = o.d.get("look", "")
	if d.ai == "melee":
		if d.look == "spear" and o.mounted: v *= 0.6
		if mounted or d.look == "dagger": # flankers go after the shooters and keep off spear points
			if look in ["bow", "staff"]: v *= 0.65
			elif look == "spear": v *= 1.35
	elif o.d.get("ai", "") == "heal": v *= 0.7
	if leader: # guard your captain's back and strike what they strike
		if o.target == leader: v *= 0.6
		if o == leader.target: v *= 0.3
	if not o.is_player: v -= 4.0 * (1.0 - o.hp / o.max_hp) # finish what is started
	if o.is_player and captain.get("grudge", 0) > 0: v *= 0.2
	return v

## A company that arrives together wins: whoever has run ahead of the other blades and spears slows until they catch up.
func _keep_step() -> void:
	var mine := position.distance_to(target.position)
	if mine < 7.0 or mine > 40.0: return
	var sum := 0.0
	var n := 0
	for o in field.actors:
		if o != self and not o.dead and not o.calm and o.side == side and o.d.get("ai", "") == "melee" and not o.mounted and o.d.look != "dagger" and o.position.distance_to(position) < 40.0:
			sum += o.position.distance_to(target.position)
			n += 1
	if n >= 3 and sum / n > mine + 4.0: _pace = 0.3

## Notice a spell coming down, or, among your followers, that it is time to get bandaged.
func _take_stock() -> void:
	_shun = Vector3.ZERO
	if perch.is_empty() and _alert:
		for q in field.danger(self):
			var out: Vector3 = position - q.p
			out.y = 0.0
			_shun = out.normalized() if out.length() > 0.3 else Vector3(_turn, 0, 0)
	if _rallied or leader == null or boss or hp > max_hp * 0.3 or not perch.is_empty(): return
	var bd := 30.0
	for o in field.actors:
		if o == self or o.dead or o.calm or o.side != side or not (o.d.get("ai", "") == "heal" or o.d.has("heals")): continue
		if o.position.distance_to(position) < bd:
			bd = o.position.distance_to(position)
			_haven = o
	if _haven == null: _haven = leader
	_rallied = true # once only, or a fight could go on for ever
	_rally = 4.0

func _act(dt: float) -> Vector3:
	if _climb >= 0.0:
		_climb -= dt
		if _climb < 0.0: _arrive()
		return Vector3.ZERO
	if _pending >= 0.0:
		_pending -= dt
		if _pending < 0.0:
			_strike()
			if mounted and d.ai == "melee": _ride = randf_range(0.9, 1.5)
		return _head * d.speed * speed_mult() if mounted else Vector3.ZERO
	var spd: float = (d.speed if mounted or not d.get("mounted", false) else 5.4) * speed_mult()
	if not perch.is_empty(): return _hold_tower(dt)
	if _shun != Vector3.ZERO:
		face(_shun, dt)
		return _shun * spd
	if _rally > 0.0:
		_rally -= dt
		if is_instance_valid(_haven) and not _haven.dead:
			var spot := _haven.position
			if _haven == leader: spot += Basis(Vector3.UP, leader.rotation.y) * Vector3(0, 0, 4.0) # behind your captain
			if position.distance_to(spot) > 4.0:
				var back: Vector3 = field.waypoint(position, spot) - position
				back.y = 0.0
				face(back, dt)
				return back.normalized() * spd
		else: _rally = 0.0
	if target == null or target.dead or not is_instance_valid(target):
		target = null
		var goal := post
		if leader: goal = leader.position + Basis(Vector3.UP, leader.rotation.y) * Vector3(((slot % 4) - 1.5) * (3.4 if mounted else 1.7), 0, (5.5 if mounted else 2.4) + (slot / 4) * 1.7)
		if goal == Vector3.INF: return Vector3.ZERO
		var v := goal - position
		v.y = 0.0
		var l := v.length()
		if l < 0.7: return Vector3.ZERO
		if leader:
			if l < 25.0 and field.in_other_room(position, leader.position): return Vector3.ZERO # wait at the shop door
			if l > 60.0: position = leader.position + Vector3(randf() - 0.5, 0, 2)
			spd = maxf(spd, clampf(l * 1.6, 3.0, 20.0))
		elif calm: spd = stride
		var way: Vector3 = field.waypoint(position, goal) - position
		way.y = 0.0
		face(way, dt)
		return way.normalized() * minf(spd, l * 3.0)
	var to := target.position - position
	to.y = 0.0
	var dist := to.length() - target.radius
	if d.ai != "melee" and not mounted:
		if _los: _blind = maxf(_blind - dt * 2.0, 0.0)
		elif dist <= d.range: _blind = minf(_blind + dt, 12.0)
		else: _blind = maxf(_blind - dt, 0.0)
		if _blind > 2.0: _seek = {} # good ground is no use without a view
	if not _seek.is_empty(): # bows want towers and barricades, staves want ley circles
		var gv: Vector3 = (_seek.base if _seek.kind == "tower" else _seek.pos) - position
		gv.y = 0.0
		if gv.length() > (1.0 if _seek.kind == "tower" else _seek.r * 0.7):
			face(gv, dt)
			return gv.normalized() * spd
		if _seek.kind == "tower":
			climb(_seek)
			return Vector3.ZERO
		if dist > d.range and in_battle and patience > 0.0:
			patience -= dt
			face(to, dt)
			return Vector3.ZERO
	if d.ai == "melee" and not target.perch.is_empty(): # go up after them
		var bv: Vector3 = target.perch.base - position
		bv.y = 0.0
		if bv.length() < 1.3:
			if mounted: unsaddle()
			if field.crew(target.perch).size() < 4: climb(target.perch)
			return Vector3.ZERO
		var bw: Vector3 = field.waypoint(position, target.perch.base) - position
		bw.y = 0.0
		face(bw, dt)
		return bw.normalized() * spd
	var way: Vector3 = field.waypoint(position, target.position)
	var clear: bool = way == target.position if d.ai == "melee" else _los
	spd *= _pace
	if mounted: return _ride_down(dt, to, dist, way, clear, spd)
	face(to, dt)
	if dist <= d.range and clear: # never strike through a wall
		if _cd <= 0.0:
			_cd = d.cd * randf_range(0.9, 1.15) / (1.0 + mod("aspd"))
			swing(0.45)
			_pending = 0.22
		if d.ai != "melee" and dist < 7.0 and (smart or not leader) and _seek.is_empty(): return -to.normalized() * spd * 0.55
		return Vector3.ZERO
	var direct := way == target.position # not on the way to a gate or a door
	way -= position
	way.y = 0.0
	if _blind > 2.0 and direct: way = way.rotated(Vector3.UP, 1.0 if (get_instance_id() + int(field.world.s.hour * 6.0)) % 2 == 0 else -1.0) # work round whatever is in the way
	return way.normalized() * spd

## Lancers strike at the gallop, ride clear and come round again. Mounted bows and staves circle at a distance.
func _ride_down(dt: float, to: Vector3, dist: float, way: Vector3, clear: bool, spd: float) -> Vector3:
	var want := way - position
	want.y = 0.0
	want = want.normalized()
	if d.ai == "melee":
		if _ride > 0.0:
			_ride -= dt
			want = _head
		elif clear and _cd <= 0.0 and dist < d.range + pace * 0.18:
			_cd = d.cd * randf_range(0.9, 1.15) / (1.0 + mod("aspd"))
			swing(0.4)
			_pending = 0.16
		elif clear and _cd > 0.0 and dist < 2.5: _ride = 0.7
	else:
		if clear and dist < d.range * 0.8:
			want = to.normalized().rotated(Vector3.UP, _turn * (PI * 0.5 if dist > d.range * 0.45 else PI * 0.8))
			spd *= 0.8
		if clear and dist <= d.range and _cd <= 0.0:
			_cd = d.cd * randf_range(0.9, 1.15) / (1.0 + mod("aspd"))
			swing(0.45)
			_pending = 0.22
	if _head == Vector3.ZERO: _head = want
	_head = _head.slerp(want, minf(dt * 3.6, 1.0)).normalized() if _head.dot(want) > -0.98 else _head.rotated(Vector3.UP, _turn * dt * 3.6)
	_head.y = 0.0
	face(_head, dt)
	model.rotation.y = lerp_angle(model.rotation.y, 0.0 if d.ai == "melee" else atan2(-to.x, -to.z) - rotation.y, minf(dt * 8.0, 1.0)) # turn in the saddle to shoot
	return _head * spd

func _hold_tower(dt: float) -> Vector3:
	if target == null or not is_instance_valid(target) or target.dead:
		target = null
		_idle += dt
		if _idle > 2.0 and (leader or in_battle): descend()
		return Vector3.ZERO
	var to := target.position - position
	face(to, dt)
	if d.ai == "melee" and target.perch.get("id", "") != perch.id:
		descend()
		return Vector3.ZERO
	var dist := to.length() - target.radius
	if dist <= reach() and (_los or d.ai == "melee"):
		_idle = 0.0
		if _cd <= 0.0:
			_cd = d.cd * randf_range(0.9, 1.15) / (1.0 + mod("aspd"))
			swing(0.45)
			_pending = 0.22
	else:
		_idle += dt
		if _idle > (16.0 if in_battle and patience > 0.0 else 6.0):
			patience = 0.0
			descend()
	return Vector3.ZERO

func _strike() -> void:
	if target == null or not is_instance_valid(target) or target.dead: return
	var out := dmg * randf_range(0.85, 1.15) * (1.0 + mod("dmg_all"))
	var o := {"status": d.get("status", ""), "stagger": d.get("stagger", 0.0)}
	if d.ai == "melee":
		if position.distance_to(target.position) - target.radius <= d.range + (2.6 if mounted else 0.8) and level_with(target):
			field.hit(self, target, out, d.skill, o)
	else:
		var kind: String = "arrow" if d.look == "bow" else "orb"
		field.sound("bow" if kind == "arrow" else d.skill if d.skill in DB.MAGIC else "frost", position)
		var sp := 38.0 if kind == "arrow" else 24.0
		var aim := target.chest() - chest()
		aim = (aim + target.get("vel") * (aim.length() / sp) * 0.6).normalized() if target.is_player else aim.normalized()
		aim = aim.rotated(Vector3.UP, randf_range(-0.035, 0.035))
		o["skill"] = d.skill
		field.shoot(self, chest() + aim * 0.8, aim * sp, out, o, kind)

func face(v: Vector3, dt: float) -> void:
	if v.length_squared() > 0.001: rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.z), minf(dt * 9.0, 1.0))

func step(v: Vector3, dt: float) -> void:
	moving = v.length()
	pace = lerpf(pace, moving, minf(dt * 3.0, 1.0))
	var p := position + (v + _push) * dt
	if not perch.is_empty():
		position = on_perch(p)
		return
	p = field.resolve(p, radius)
	if moving > 1.5 and Vector2(p.x - position.x, p.z - position.z).length() < moving * dt * 0.35: _stuck += dt
	else: _stuck = maxf(_stuck - dt, 0.0)
	if _stuck > 0.3:
		if _detour > 0.0: _turn = -_turn # that way is blocked as well
		_stuck = 0.0
		_detour = randf_range(0.7, 1.4)
	p.y = lerpf(position.y, field.ground(p.x, p.z), minf(dt * 14.0, 1.0))
	position = p

func on_perch(p: Vector3) -> Vector3:
	var off := Vector3(p.x - perch.top.x, 0, p.z - perch.top.z)
	return perch.top + off.limit_length(1.25)

func tick_status(dt: float) -> void:
	stagger = maxf(stagger - dt, 0.0)
	if chill > 0.0: chill = maxf(chill - dt * 0.55, 0.0)
	for k in status.keys():
		status[k] -= dt
		if k in dot: field.dot_damage(self, dot[k] * dt, k)
		if dead: return
		if status[k] <= 0.0:
			status.erase(k)
			dot.erase(k)
	for b in buffs.duplicate():
		b.t -= dt
		if b.t <= 0.0: buffs.erase(b)
	var rg := mod("hp_regen")
	if rg > 0.0 and not is_player: hp = minf(hp + rg * dt, max_hp)
	if not member.is_empty():
		if not field.in_danger: hp = minf(hp + max_hp * 0.01 * dt, max_hp)
		member.hp = hp / max_hp
	_show_status()

func _show_status() -> void:
	var col := Color.TRANSPARENT
	if status.has("freeze"): col = Color(0.6, 0.9, 1)
	elif status.has("mark"): col = Color(0.8, 0.1, 0.6)
	elif status.has("burn"): col = Color(1, 0.45, 0.1)
	elif status.has("shock"): col = Color(0.8, 0.6, 1)
	elif status.has("poison"): col = Color(0.4, 0.8, 0.2)
	elif chill > 0.5: col = Color(0.5, 0.8, 1)
	if col.a == 0.0:
		if _mark: _mark.visible = false
		return
	if _mark == null:
		_mark = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.13
		s.height = 0.26
		s.radial_segments = 6
		s.rings = 3
		_mark.mesh = s
		_mark.position.y = height + 0.35
		add_child(_mark)
	_mark.visible = true
	_mark.material_override = field.glow(col)

func swing(t: float) -> void:
	_swing = t
	_swing_len = t

func animate(dt: float) -> void:
	_phase += dt * (3.0 + moving * 1.5)
	var a := sin(_phase) * minf(moving * 0.16, 0.85)
	var ll: Node3D = model.get_node_or_null("leg_l")
	if ll:
		ll.rotation.x = a
		model.get_node("leg_r").rotation.x = -a
	var ar: Node3D = model.get_node_or_null("arm_r")
	if ar:
		if _swing > 0.0:
			_swing -= dt
			var t := 1.0 - _swing / _swing_len
			ar.rotation.x = lerpf(2.6, -0.2, smoothstep(0.25, 0.7, t)) if t > 0.2 else lerpf(0.0, 2.6, t * 5.0)
		else: ar.rotation.x = lerpf(ar.rotation.x, -a * 0.6 + 0.25, minf(dt * 12.0, 1.0))
		var al: Node3D = model.get_node("arm_l")
		if not is_player: al.rotation.x = a * 0.6 + (0.5 if d.look in ["shield", "knight"] else 0.0)
	model.position.y = absf(sin(_phase)) * minf(moving * 0.008, 0.07)
	if mounted:
		model.position.y += SEAT
		horse.position.y = model.position.y - SEAT
		var gait := sin(_phase * 0.8) * minf(moving * 0.07, 0.8)
		horse.get_node("leg_l").rotation.x = gait
		horse.get_node("leg_r").rotation.x = -gait
		for k in ["leg_l", "leg_r"]:
			model.get_node(k).rotation = Vector3(0.35, 0, -0.55 if k == "leg_l" else 0.55)
	model.rotation.z = 0.12 * sin(dead_t) if dead else (sin(Time.get_ticks_msec() * 0.03) * 0.12 if stagger > 0.0 else 0.0)
