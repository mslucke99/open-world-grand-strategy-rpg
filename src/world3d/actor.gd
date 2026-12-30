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
var yours := false           # calm to everybody else, but you could
var boss := false
var brain: Boss              # a fighter with a plan of their own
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
var hunt := -1               # the hamlet this wolf came down on
var pid := -1                # which named person this is
var rival := -1              # which Freehand this is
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
var company := {}           # in a battle: which village they came with, {army, at}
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
var _way := Vector3.ZERO    # the route last asked for, where to, and how long it holds
var _way_goal := Vector3.INF
var _way_t := 0.0
var _pace := 1.0           # under 1 while waiting for the rest of the line
var nerve := 0.75          # only soldiers in a live battle lose it: see Morale
var mood := 1
var grit := 0.0            # what long service adds
var _flee := Vector3.INF   # where a routed one is running to
var _caught := 0.0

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
	var outfit := "plate" if d.armor >= 30 else ""
	var appearance := posmod(hash([t, s]), 4)
	if d.look != "bones" and not d.get("beast", false): appearance = Models.anyone(posmod(hash([t, s]), 7) + (get_instance_id() / 2 % 3) * 21)
	model = Models.person(d.look, cloth, accent, outfit, appearance)
	add_child(model)
	if d.get("mounted", false) and f.dungeon == null: # riders go on foot underground
		var coat: Color = DB.COLORS[d.theme].darkened(0.55).lerp(Color(0.3, 0.22, 0.16), 0.35) if d.has("theme") else Color(0.38, 0.27, 0.18)
		saddle(Models.person("warhorse" if d.armor >= 30 else "horse", coat, accent, "", appearance % 2))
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
	if not member.is_empty(): # what they have come through with you
		var g := Company.grade(member)
		max_hp *= Company.MIGHT[g]
		hp = max_hp
		dmg *= Company.MIGHT[g] * (1.25 if member.get("spec", "") == "duellist" else 1.0)
		grit = Company.GRIT[g] + (0.08 if Company.has(h, "sergeant") else 0.0)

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

## Up a ladder and down the other side of the wall. Whoever is up there can be shot off it.
var _over := []             # [from, top, inside, seconds so far]
func scale_wall(top: Vector3, inside: Vector3) -> void:
	if not _over.is_empty(): return
	if mounted and is_player: call("set_mounted", false)
	elif mounted: unsaddle()
	_over = [position, top, inside, 0.0]

func _climbing(dt: float) -> bool:
	if _over.is_empty(): return false
	_over[3] += dt
	var t: float = _over[3] / 2.6
	if stagger > 0.0 and t < 0.55: # knocked off
		position = Vector3(_over[0].x, field.ground(_over[0].x, _over[0].z), _over[0].z)
		_over = []
		return false
	position = _over[0].lerp(_over[1], t / 0.62) if t < 0.62 else _over[1].lerp(Vector3(_over[2].x, field.ground(_over[2].x, _over[2].z), _over[2].z), minf((t - 0.62) / 0.38, 1.0))
	moving = 3.0
	if t >= 1.0: _over = []
	return true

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
	if dead and spared: return field.arts.sit_out(self, dt)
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
	if _climbing(dt):
		animate(dt)
		return
	_cd -= dt
	_way_t -= dt
	var move := Vector3.ZERO
	if brain and brain.wants():
		stagger = 0.0
		move = brain.tick(dt)
	elif not disabled():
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
	for o: Actor in field.around(position, position, 2.4):
		if o == self or o.dead or o.position.distance_squared_to(position) >= 4.84: continue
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
		for o: Actor in field.ranks(side):
			if not o.dead and not o.calm and o != self and o.hp < o.max_hp * 0.75 and o.position.distance_to(position) < d.get("heals", d.range) and (hurt == null or o.hp / o.max_hp < hurt.hp / hurt.max_hp): hurt = o
		if hurt and _cd <= 0.0:
			_cd = d.cd
			swing(0.5)
			field.heal(hurt, dmg * 1.6 * (1.0 + Boons.ALLY_SHARE * G.world.boons(side).mods.get("heal", 0.0)) if side != MONSTER else dmg)
			field.fx_beam(chest(), hurt.chest(), DB.COLORS.faith)
	var from := position
	var range_ := aggro
	if field.dungeon == null and not in_battle:
		if G.world.logistics.weather() == 2: range_ *= 0.63
		if field.land.biome_at(position.x + field.origin.x, position.z + field.origin.y) == Land.Biome.WOODLAND: range_ *= 0.78
	if leader:
		from = mark if order in ["hold", "go"] and mark != Vector3.INF else leader.position
		range_ = _reach()
		if range_ <= 0.0:
			target = null
			return
	if in_battle or leader:
		if field.live and field.live.quiet() and brain == null: # both lines have stepped back: only somebody who comes to them gets hit
			range_ = 0.0 if field.live.pulse.since < 5.0 else 4.0
			if range_ == 0.0 and target and target.is_player and target.position.distance_to(position) < 3.0: return
			if range_ == 0.0: target = null
			if target and (not is_instance_valid(target) or target.position.distance_to(position) > 7.0): target = null
	var best: Actor = null
	var bd := INF
	var least := 0.0 if leader else 0.39 if mounted else 0.6 # the most that _worth() can shorten a distance
	var foes := []
	for s in field.enemies(side): foes.append_array(field.ranks(s))
	for o: Actor in foes:
		if o.dead or o.calm: continue
		if objective_guard and o.position.distance_squared_to(post) > 1156.0: continue
		var dd: float = o.position.distance_to(position)
		if leader and o.position.distance_to(from) > range_ and (o != leader.target or not smart or o.position.distance_to(from) > range_ + 10.0): continue
		if dd > range_ and o != target: continue
		if o != target and not o.is_player and dd * least - 4.0 > bd: continue # cannot be the best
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

## What those who follow the player have been told to do. "with" is the rule; the rest hold until the next order.
var order := "with"
var mark := Vector3.INF     # the spot an order was given at
var hope := false           # a volunteer in a forlorn hope
func obey(what: String, at_: Vector3) -> void:
	order = what
	mark = at_
	if _climb < 0.0: _seek = {} # let those on a ladder finish
	if what == "back":
		target = null
		_rally = 0.0
	_think = 0.0

func _reach() -> float: # how far from their captain a follower will go for a foe
	return {"with": 24.0, "hold": 11.0, "shields": 6.0, "loose": 38.0 if d.ai != "melee" else 14.0, "go": 46.0, "back": 0.0}.get(order, 24.0)

func _station() -> Vector3: # where a follower stands when there is nobody to hit
	var gap := 1.0 if order == "shields" else 1.7
	var spot := Vector3(((slot % 4) - 1.5) * (3.4 if mounted else gap), 0, (5.5 if mounted else 2.4) + (slot / 4) * gap)
	if order == "shields": spot.z = -spot.z * 0.8 # in front of you
	if mark != Vector3.INF and order in ["hold", "go"]: return mark + Vector3(spot.x, 0, spot.z - 2.4)
	return leader.position + Basis(Vector3.UP, leader.rotation.y) * spot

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
	for o: Actor in field.ranks(side):
		if o != self and not o.dead and not o.calm and o.d.get("ai", "") == "melee" and not o.mounted and o.d.look != "dagger" and o.position.distance_to(position) < 40.0:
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
	for o: Actor in field.ranks(side):
		if o == self or o.dead or o.calm or not (o.d.get("ai", "") == "heal" or o.d.has("heals")): continue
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
	if mood == 4:
		if not perch.is_empty(): descend()
		var off: Vector3 = field.waypoint(position, _flee, side) - position
		off.y = 0.0
		face(off, dt)
		return off.normalized() * spd * 1.12 if off.length() > 1.0 else Vector3.ZERO
	if not perch.is_empty(): return _hold_tower(dt)
	if mood == 3 and target != null and is_instance_valid(target) and not target.dead and not mounted and target.position.distance_to(position) < 9.0 and _pending < 0.0 and _cd > 0.0: # giving ground, face to the enemy
		var back := (position - target.position).slide(Vector3.UP)
		face(-back, dt)
		return back.normalized() * spd * 0.5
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
		if leader: goal = _station()
		if goal == Vector3.INF: return Vector3.ZERO
		var v := goal - position
		v.y = 0.0
		var l := v.length()
		if l < 0.7: return Vector3.ZERO
		if leader:
			if l < 25.0 and field.in_other_room(position, leader.position): return Vector3.ZERO # wait at the shop door
			if l > 60.0 and not hope and not order in ["hold", "go"]: position = leader.position + Vector3(randf() - 0.5, 0, 2)
			spd = maxf(spd, clampf(l * 1.6, 3.0, 9.0 if hope else 20.0)) if order != "shields" else minf(spd, clampf(l * 1.6, 2.0, 5.0))
		elif calm: spd = stride
		elif in_battle and field.live and field.live.quiet(): spd *= 0.55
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
	var way := _route(target.position)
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
	var out: float = dmg * randf_range(0.85, 1.15) * (1.0 + mod("dmg_all")) * Morale.BLOW[mood] * (0.4 if d.skill in DB.MAGIC and field.world.s.has("ash") else 1.0) # there is nothing in the ground to lend them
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

## The way to a goal. In battle it is asked for ten times a second, not every frame: walls and gates do not move.
func _route(goal: Vector3) -> Vector3:
	if not in_battle or field.dungeon: return field.waypoint(position, goal, side)
	var rung: Dictionary = field.ladder_for(self, goal)
	if not rung.is_empty(): scale_wall(rung.top, rung.inside)
	if _way_t <= 0.0 or goal.distance_squared_to(_way_goal) > 1.0:
		_way_goal = goal
		_way = field.waypoint(position, goal, side)
		_way_t = randf_range(0.08, 0.12)
	return goal if _way == _way_goal else _way

func on_perch(p: Vector3) -> Vector3:
	var off := Vector3(p.x - perch.top.x, 0, p.z - perch.top.z)
	return perch.top + off.limit_length(1.25)

func tick_status(dt: float) -> void:
	stagger = maxf(stagger - dt, 0.0)
	if chill > 0.0: chill = maxf(chill - dt * 0.55, 0.0)
	if status.is_empty() and buffs.is_empty() and member.is_empty() and chill <= 0.5: # most people, most of the time
		if _mark: _mark.visible = false
		return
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

# ---------------------------------------------------------------- what makes somebody a person: a head that turns, a face, and something to do with their hands
var near_by := false        # near enough to be worth it. Field looks every so often
var gaze := Vector3.INF     # what they are looking at
var gazing := false         # at you, because you came near
var mien := ""              # glad, sad, cross, afraid, wry, tired, shut (asleep)
var hands := ""             # see _busy
var lift := 0.0           # they are standing on something, or up it
var spared := false       # out of it, and quite all right: see OldArts
var _blink := randf_range(1.0, 5.0)
var _brow := Vector3.ZERO   # left, right, height
var _lid := 0.0
const MIENS := {"": [0.0, 0.0, 0.0, 0.0], "glad": [0.10, 0.10, 0.006, 0.12], "sad": [0.34, 0.34, 0.002, 0.30], "cross": [-0.34, -0.34, -0.007, 0.16], "afraid": [0.26, 0.26, 0.012, -0.1],
	"wry": [-0.16, 0.22, 0.004, 0.22], "tired": [0.14, 0.14, -0.002, 0.46], "shut": [0.05, 0.05, -0.001, 1.0]} # how the brows lean, how high they are, how far the lids are down

func _manner(dt: float) -> void:
	var head: Node3D = model.get_node_or_null("head")
	if head == null: return
	var t := Time.get_ticks_msec() * 0.001
	var yaw_ := 0.0
	var tilt := 0.0
	if gaze != Vector3.INF and mien != "shut":
		var to := model.global_transform.basis.orthonormalized().inverse() * (gaze - (position + Vector3(0, height * 0.9, 0)))
		yaw_ = clampf(atan2(-to.x, -to.z), -1.15, 1.15) if absf(atan2(-to.x, -to.z)) < 2.2 else 0.0 # nobody looks over their own back for long
		tilt = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.4)
	elif moving < 0.3: # they look about them a little
		yaw_ = sin(t * 0.31 + slot * 2.1 + get_instance_id() % 17) * 0.35
	if mien == "shut": tilt = -0.42
	elif mien in ["sad", "tired"]: tilt -= 0.14
	elif hands in ["mend", "count", "test", "write", "pull", "rub"] and gaze == Vector3.INF: tilt -= 0.34
	head.rotation = Vector3(lerp_angle(head.rotation.x, tilt, minf(dt * 5.0, 1.0)), lerp_angle(head.rotation.y, yaw_, minf(dt * 5.0, 1.0)), lerpf(head.rotation.z, sin(t * 0.23 + get_instance_id() % 7) * 0.05, minf(dt * 3.0, 1.0)))
	var lids: Node3D = head.get_node_or_null("lids")
	if lids:
		var m: Array = MIENS.get(mien, MIENS[""])
		_blink -= dt
		if _blink < -0.13: _blink = randf_range(1.6, 6.0)
		_lid = lerpf(_lid, 1.0 if _blink < 0.0 or mien == "shut" else clampf(m[3], 0.04, 0.9), minf(dt * 26.0, 1.0))
		lids.scale.y = maxf(_lid, 0.04)
		_brow = _brow.lerp(Vector3(m[0], m[1], m[2]), minf(dt * 9.0, 1.0))
		head.get_node("brow_l").rotation.z = _brow.x
		head.get_node("brow_r").rotation.z = -_brow.y
		var up: float = head.get_node("brow_l").get_meta("y", head.get_node("brow_l").position.y)
		for k in ["brow_l", "brow_r"]:
			head.get_node(k).set_meta("y", up)
			head.get_node(k).position.y = up + _brow.z
	if hands != "" and moving < 0.4 and _swing <= 0.0: _busy(t)
	else: for k in ["arm_r", "arm_l"]:
		var arm: Node3D = model.get_node(k)
		if arm.rotation.z != 0.0: arm.rotation.z = move_toward(arm.rotation.z, 0.0, dt * 3.0)
		if arm.has_node("fore"): arm.get_node("fore").rotation.x = lerpf(arm.get_node("fore").rotation.x, 0.24 + minf(moving, 4.0) * 0.14, minf(dt * 8.0, 1.0))

func _busy(t: float) -> void: # [right arm forward, right arm in, left arm forward, left arm in, right elbow, left elbow]
	var a := [0.1, 0.0, 0.1, 0.0]
	var sit := 0.0
	var lean := 0.0
	match hands:
		"rub": a = [0.62 + sin(t * 2.6) * 0.03, 0.02 + sin(t * 2.6) * 0.12, 0.06, 0.0, 0.85, 0.2]
		"wring": a = [0.34 + sin(t * 2.2) * 0.04, 0.34, 0.34 - sin(t * 2.2) * 0.04, 0.34, 1.35, 1.35]
		"count": a = [0.52 + maxf(sin(t * 3.4), 0.0) * 0.10, 0.26, 0.42, 0.26, 1.30 + maxf(sin(t * 3.4), 0.0) * 0.18, 1.30]
		"tuck": a = [0.42, 0.42, 0.42, 0.42, 1.95, 1.95]
		"lean": a = [0.9, -0.25, 0.10, 0.0, 0.5, 0.2]; lean = 0.10
		"test": a = [0.70, 0.26 + sin(t * 1.5) * 0.08, 0.66, 0.26, 1.10, 1.05]
		"mend": a = [0.52 + sin(t * 5.0) * 0.05, 0.30 + cos(t * 5.0) * 0.05, 0.48, 0.30, 1.40 + sin(t * 5.0) * 0.12, 1.35]
		"hide": a = [-0.42, 0.24, -0.42, 0.24, 0.35, 0.35]
		"write": a = [0.60, 0.26 + sin(t * 9.0) * 0.03 * signf(sin(t * 0.8)), 0.50, 0.30, 1.15, 1.25]
		"hold": a = [0.95, 0.10, 0.08, 0.0, 0.55, 0.2]
		"both": a = [0.80, 0.10, 0.80, 0.10, 0.75, 0.75]
		"up": a = [2.65, -0.22, 2.65, -0.22, 0.5, 0.5]
		"wave": a = [2.5, -0.20, 0.08, 0.0, 0.35 + sin(t * 8.0) * 0.35, 0.2]
		"hips": a = [-0.30, -0.62, -0.30, -0.62, 1.55, 1.55]
		"sit": a = [0.50, 0.10, 0.50, 0.10, 0.75, 0.75]; sit = 1.0
		"kneel": a = [0.34, 0.30, 0.34, 0.30, 0.95, 0.95]; sit = 1.0 # on one knee. It is harder than it looks
		"seat": a = [0.72, 0.16, 0.72, 0.16, 0.95, 0.95]; sit = 1.0 # on a chair or a bench, with their elbows near a table
		"pull": a = [1.00 + sin(t * 4.0) * 0.10, 0.20, 1.00 + cos(t * 4.0) * 0.10, 0.20, 0.35, 0.35]; sit = 1.0; lean = -0.16
		"sleep": a = [0.40, 0.30, 0.40, 0.30, 1.30, 1.30]; sit = 1.0; lean = -0.10
		"lie": a = [2.75, 0.10, 0.55, 0.25, 0.9, 0.9]
		"hammer": a = [0.55 + maxf(sin(t * 4.2), -0.3) * 1.0, 0.10, 0.60, 0.22, 0.95, 1.0]
		"feed": a = [0.70 + sin(t * 1.4) * 0.14, 0.02, 0.48, 0.24, 0.60 + sin(t * 1.4) * 0.2, 1.3]
	var ar: Node3D = model.get_node("arm_r")
	var al: Node3D = model.get_node("arm_l")
	for i in 2:
		var fore: Node3D = [ar, al][i].get_node_or_null("fore")
		if fore: fore.rotation.x = lerpf(fore.rotation.x, a[4 + i] if a.size() > 4 else 0.22, 0.2)
	ar.rotation = Vector3(lerpf(ar.rotation.x, a[0], 0.2), 0, lerpf(ar.rotation.z, -a[1], 0.2)) # each arm turns in towards the middle
	al.rotation = Vector3(lerpf(al.rotation.x, a[2], 0.2), 0, lerpf(al.rotation.z, a[3], 0.2))
	if sit > 0.0:
		model.position.y = (-0.36 if hands != "seat" else -0.10) + lift
		for k in ["leg_l", "leg_r"]: model.get_node(k).rotation.x = (1.42 if hands != "seat" else 1.02) if hands != "kneel" else -1.36 # both knees, and the rest of it behind them
	model.rotation.x = -lean if sit > 0.0 else 0.0
	model.rotation.z = lean if hands == "lean" else 0.0
	if hands == "lie": # on their side, with an arm under their head
		model.rotation.z = -PI / 2.0
		model.position.y = 0.27 + lift
		model.get_node("leg_l").rotation.x = 0.55
		model.get_node("leg_r").rotation.x = 0.30

var _limbs := []            # leg_l, leg_r, arm_r, arm_l of the model below
var _limbs_of: Node3D
func animate(dt: float) -> void:
	if _limbs_of != model:
		_limbs_of = model
		_limbs = ["leg_l", "leg_r", "arm_r", "arm_l", "hind_l", "hind_r", "tail", "body"].map(func(k): return model.get_node_or_null(k))
	_phase += dt * (3.0 + moving * 1.5)
	var a := sin(_phase) * minf(moving * 0.16, 0.85)
	var ll: Node3D = _limbs[0]
	if ll:
		ll.rotation.x = a
		_limbs[1].rotation.x = -a
	if _limbs[4]: # on four legs
		var run := smoothstep(3.5, 7.0, moving)
		_limbs[4].rotation.x = sin(_phase + lerpf(PI, PI * 0.72, run)) * minf(moving * 0.16, 0.85)
		_limbs[5].rotation.x = sin(_phase + lerpf(0.0, PI * 0.55, run)) * minf(moving * 0.16, 0.85)
		_limbs[1].rotation.x = lerpf(-a, a * 0.8, run)
		_limbs[6].rotation = Vector3(0.2 - run * 0.9, sin(_phase * 0.7) * 0.25, 0)
	if _limbs[2] == null and _swing > 0.0: # it throws its whole weight at you
		_swing -= dt
		var t := 1.0 - _swing / _swing_len
		_limbs[7].rotation.x = sin(t * PI) * 0.35
		_limbs[7].position.z = -sin(t * PI) * 0.45
	var ar: Node3D = _limbs[2]
	if ar:
		if _swing > 0.0:
			_swing -= dt
			var t := 1.0 - _swing / _swing_len
			ar.rotation.x = lerpf(2.6, -0.2, smoothstep(0.25, 0.7, t)) if t > 0.2 else lerpf(0.0, 2.6, t * 5.0)
		else: ar.rotation.x = lerpf(ar.rotation.x, -a * 0.6 + 0.25, minf(dt * 12.0, 1.0))
		var al: Node3D = _limbs[3]
		if not is_player: al.rotation.x = a * 0.6 + (0.5 if d.look in ["shield", "knight"] else 0.0)
		if mood >= 2: # it shows: they hunch and look behind them, and those who run throw up their arms
			model.rotation.y = sin(_phase * 0.5) * (0.5 if mood == 2 else 0.8) if mood < 4 and not mounted else 0.0
			if mood == 4:
				al.rotation.x = 2.4 + a
				ar.rotation.x = 2.4 - a
		elif not mounted and not is_player: model.rotation.y = 0.0
	model.position.y = absf(sin(_phase)) * minf(moving * 0.008, 0.07) + lift
	if near_by or is_player and hands != "": _manner(dt)
	if mounted:
		horse.position.y = Models.pose_horse(horse, _phase * 0.8, moving)
		model.position.y = SEAT + horse.position.y
		_limbs[0].rotation = Vector3(0.30, 0, -0.44)
		_limbs[1].rotation = Vector3(0.30, 0, 0.44)
	if not hands in ["lean", "lie"] or not near_by: model.rotation.z = 0.12 * sin(dead_t) if dead else (sin(Time.get_ticks_msec() * 0.03) * 0.12 if stagger > 0.0 else 0.0)
