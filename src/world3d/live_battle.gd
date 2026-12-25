class_name LiveBattle extends RefCounted
## A strategic battle made flesh. Each soldier on the field stands for `scale` men; deaths are paid from the
## strategic strength, and whatever remains is handed back if the player leaves.
const CAP := 20
const SIEGE_CAP := [20, 25, 30]          # bodies per side on the field at once, by size of settlement
const SIEGE_MEN := 1.4                   # men each body stands for in a siege, at most
const SIEGE_BODIES := [70.0, 150.0, 260.0] # a thinly held place still fields its men one for one, up to this many
const SIEGE_MOST := [200.0, 300.0, 400.0]  # when whole hosts are shut inside, each body stands for more men instead
const SQUAD := 5                         # reserves come up together...
const WAVE := 7.5                        # ...with at least this many seconds between one squad and the next
var f: Node3D
var b: Dictionary
var units := [[], []]     # attackers, defenders
var scale := 5.0
var scales := [5.0, 5.0]
var zone := 12.0          # radius of the position being fought over
var captives: Array = []
var fallen: Array = []    # your followers who went down
var _captain_t := [6.0, 25.0]
var _captain_out := [false, false]
var _squad := [0, 0]
var _wave := [0.0, 0.0]
var center: Vector3
var r := 40.0
var _spawn_t := 0.0
var my_kills := 0
var age := 0.0
var my_side := -1         # 0 attacker, 1 defender
var ended := false
var towers: Array = []
var objective_pos := Vector3.INF
var front_status := ""
var _front_marker: Node3D
var _gate: Vector3
var _approach: Vector3
var _front_tick := 0.0
var _helped_hold := 0.0

func start(field: Node3D, battle: Dictionary) -> void:
	f = field
	b = battle
	b.live = true
	center = f.at(b.pos)
	if b.sid >= 0: r = World.radius(G.world.s.setts[b.sid])
	scale = clampf(maxf(b.atk0, b.def0) / 75.0, 1.5, 12.0)
	scales = [scale, scale]
	if raid(): scales = [2.5, maxf(clampf(b.def0 / (SIEGE_BODIES[_type()] * [0.8, 0.8, 0.6][_type()]), 1.0, 3.0), b.def0 / SIEGE_MOST[_type()])]
	elif staged():
		zone = [12.0, 14.0, 17.0][_type()]
		for s in 2: scales[s] = maxf(clampf(men0(s) / SIEGE_BODIES[_type()], 1.0, SIEGE_MEN), men0(s) / SIEGE_MOST[_type()])
	my_side = 0 if b.atk == G.nation() else 1
	for s in 2:
		var c := _captain_of(s)
		if c.get("debt", false) and s != my_side: # you once let this one go
			c.debt = false
			_captain_out[s] = true
			_lose_men(s, men(s) * 0.15)
			G.say("%s owes you their life, and will not draw against you. Some of their men leave the line." % Captains.title(c), Color.AQUAMARINE)
	_approach = Vector3(b.from.x, 0.0, b.from.y)
	if _approach.length_squared() < 0.1: _approach = Vector3.FORWARD
	if b.sid < 0: f.dig_in(b)
	var owner: int = b.sid if b.sid >= 0 else f.FIELD_OWNER
	towers = f.works.filter(func(w): return w.owner == owner and w.kind == "tower" and (b.sid >= 0 or (w.pos - center).dot(Vector3(b.from.x, 0, b.from.y)) < 0.0))
	if staged():
		var town: Town = f.towns[b.sid]
		_gate = center + _approach * r
		var best := INF
		for gate in town.gates:
			var distance := gate.distance_squared_to(_gate)
			if distance < best:
				best = distance
				_approach = (gate - center).slide(Vector3.UP).normalized()
		if not town.gates.is_empty(): _gate = center + _approach * town.wall_r
		_set_front()
	for s in 2:
		for i in _want(s): _spawn(s, true)
	Sfx.play("command")
	if b.sid >= 0: G.say("The battle for %s rages before you!" % G.world.s.setts[b.sid].name, Color.ORANGE)

func men(s: int) -> float: return b.atk_men if s == 0 else b.def_men
func men0(s: int) -> float: return b.atk0 if s == 0 else b.def0
func raid() -> bool: return b.get("raid", false)
func staged() -> bool: return G.world.staged(b)
func _type() -> int: return G.world.s.setts[b.sid].type
func _want(s: int) -> int: # a raided garrison turns out in handfuls, not in ranks
	var cap := CAP
	if raid(): cap = mini(5 + 4 * _type() + int(b.def0 / 48.0), [10, 14, 16][_type()])
	elif staged(): cap = SIEGE_CAP[_type()]
	return mini(cap, ceili(men(s) / scales[s]))
func reserve(s: int) -> int: return maxi(ceili(men(s) / scales[s]) - units[s].size(), 0)

func _lose_men(s: int, n: float) -> void:
	if s == 0: b.atk_men = maxf(b.atk_men - n, 0.0)
	else: b.def_men = maxf(b.def_men - n, 0.0)

## Where fresh men form up in a siege: back from the fighting, and never on top of the player.
func _muster(s: int, opening: bool) -> Vector3:
	var side := _approach.cross(Vector3.UP)
	var phase: int = b.get("phase", 0)
	var inside: bool = phase > 0 and objective_pos != _gate
	var p := objective_pos
	if s == 0: p += _approach * (minf(46.0, r * 0.5 if objective_pos != center else r - 8.0) if inside else 22.0 if opening else 50.0)
	elif phase == 0: p = _gate - _approach * 14.0 if not opening else objective_pos - _approach * 8.0
	elif objective_pos == center: p = center - _approach * minf(r * 0.6, 36.0)
	else: p -= _approach * (12.0 if opening else 38.0)
	p += side * randf_range(-1, 1) * (16.0 if not inside else 6.0) + _approach * randf_range(-4, 4)
	if not opening and p.distance_to(f.player.position) < 18.0: p += side * (26.0 if (p - f.player.position).dot(side) > 0.0 else -26.0)
	return p

func _captain_army(s: int) -> Dictionary:
	var best := {}
	for id in (b.armies if s == 0 else b.defenders):
		var a := G.world.army(id)
		if not a.is_empty() and Captains.fit(G.world, a) and (best.is_empty() or a.captain.rank > best.captain.rank): best = a
	return best
func _captain_of(s: int) -> Dictionary: return _captain_army(s).get("captain", {})

func _send_captain(s: int) -> void:
	_captain_out[s] = true
	var c := _captain_of(s)
	if c.is_empty(): return
	var nat: int = b.atk if s == 0 else b.def
	var p: Vector3 = _door() if raid() else _muster(s, false) if staged() else center + _approach * (34.0 if s == 0 else -26.0)
	var u: Actor = f.spawn("t_" + c.theme, nat, p, (f.foe_power() if nat != G.nation() else 1.0 + G.hero.h.level * 0.02) * (0.85 + 0.12 * c.rank))
	u.make_boss()
	u.dmg *= 0.8
	u.captain = c
	u.title = Captains.title(c)
	u.in_battle = true
	u.aggro = 60.0
	units[s].append(u)
	if staged(): _assign_front(u, s)
	var l := Label3D.new()
	l.text = "%s\n%s" % [c.name, c.epithet if c.epithet != "" else Captains.RANKS[c.rank]]
	l.font_size = 40
	l.pixel_size = 0.011
	l.outline_size = 9
	l.position.y = u.height + 0.95
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color.GOLD if nat != G.nation() else Color.LIGHT_SKY_BLUE
	l.visibility_range_end = 60
	u.add_child(l)
	if nat == G.nation(): G.say("%s, %s, fights beside you." % [u.title, Captains.RANKS[c.rank].to_lower()], Color.LIGHT_SKY_BLUE)
	elif c.grudge > 0:
		u.target = f.player
		u.aggro = 200.0
		G.say("%s has found you again. \"This time you do not walk away.\"" % u.title, Color.ORANGE_RED)
	else: G.say("%s, %s of the enemy, takes the field." % [u.title, Captains.RANKS[c.rank].to_lower()], Color.ORANGE)
	Sfx.play("command")

func _captain_down(u: Actor, s: int) -> void:
	_lose_men(s, men(s) * 0.08)
	var c: Dictionary = u.captain
	if s == my_side:
		c.until = G.world.s.hour + 72.0
		G.say("%s is carried from the field wounded. The line wavers." % u.title, Color.TOMATO)
		return
	for id in b.armies + b.defenders:
		var a := G.world.army(id)
		if a.get("captain", {}) == c: captives.append(Captains.taken(G.world, a))
	G.say("%s is beaten down and seized! Their men waver." % u.title, Color.GOLD)
	Sfx.play("level")

func _spawn(s: int, opening: bool) -> void:
	var dir := _approach
	var side := dir.cross(Vector3.UP)
	var spread := randf_range(-22, 22)
	var p: Vector3
	var post := {}
	if s == 1 and opening and not towers.is_empty() and units[1].size() % 3 == 1: post = towers.pop_front()
	if raid(): p = _door()
	elif staged(): p = _muster(s, opening)
	elif s == 0: p = center + dir * (r + (42.0 if opening else 62.0) + randf() * 8.0) + side * spread
	elif b.sid < 0: p = center - dir * (12.0 if opening else 34.0) + side * spread * 0.6
	elif opening and randf() < 0.65: p = center + dir * (r + 9.0 + randf() * 8.0) + side * spread
	else: p = center + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
	var nat: int = b.atk if s == 0 else b.def
	var u: Actor = f.spawn(f.army_troop(nat) if post.is_empty() else "archer", nat, p, f.foe_power() if nat != G.nation() else 1.0 + G.hero.h.level * 0.02)
	u.dmg *= 0.85 if raid() else 0.75 # ranks on a battlefield get in each other's way; men defending their homes do not
	u.max_hp *= 1.6 if staged() else 1.3
	if not raid():
		var readiness := G.world.logistics.battle_strength(b, s == 0)
		u.dmg *= readiness * (b.get("cover", 1.0) if s == 0 else 1.0)
		u.max_hp *= lerpf(0.70, 1.02, readiness)
	if raid() and G.world.s.setts[b.sid].type > 0: # a town pays real soldiers
		u.dmg *= 1.1 if _type() == 1 else 1.0
		u.max_hp *= 1.2 if _type() == 1 else 1.0
	if s == 1 and b.sid >= 0: u.armor += (8.0 * G.world.s.setts[b.sid].type if not staged() else _front_armor())
	u.hp = u.max_hp
	u.aggro = 400.0
	u.in_battle = true
	units[s].append(u)
	if staged(): _assign_front(u, s)
	if not post.is_empty(): u.climb(post, true)

func _front_armor() -> float:
	return (G.world.fortification(b) - 1.0) * 36.0

func _assign_front(u: Actor, side: int) -> void:
	var i: int = units[side].find(u)
	var here: Vector2 = f.flat(objective_pos)
	var ahead: Vector2 = f.flat(_approach)
	if i % 3 == 0: here += Vector2.from_angle(i * 2.4) * zone * randf_range(0.25, 0.75) # some hold the ground itself, the rest stand in ranks
	else: here += ahead * (4.0 + 3.4 * (i / 9)) * (1.0 if side == 0 else -1.0) + ahead.orthogonal() * ((i % 9) - 4) * 3.5
	u.post = f.at(here)
	if f.solid(u.post + Vector3(0, 0.5, 0)): u.post = f.at(f.flat(objective_pos) + Vector2.from_angle(i * 2.4) * zone * 0.4)
	u.objective_guard = side == 1
	u.aggro = 62.0 if side == 0 else 33.0

func _clear_front() -> void:
	if is_instance_valid(_front_marker): _front_marker.queue_free()
	_front_marker = null

func _set_front() -> void:
	_clear_front()
	front_status = "Move to the marked position" if my_side == 0 else "Protect the marked position"
	var phase: int = b.get("phase", 0)
	var points: Array = World.OBJECTIVES[G.world.s.setts[b.sid].type]
	objective_pos = center
	if phase == 0: objective_pos = f.at(f.flat(_gate + _approach * 25.0))
	elif phase == 1 and points.size() > 2: objective_pos = f.at(f.flat(_gate))
	elif phase < points.size() - 1: objective_pos = f.at(f.flat(center + _approach * r * 0.52))
	_front_marker = Node3D.new()
	f.outdoors.add_child(_front_marker)
	_front_marker.position = objective_pos
	var label := Label3D.new()
	label.text = G.world.objective(b)
	label.position.y = 8.0
	label.font_size = 64
	label.outline_size = 12
	label.pixel_size = 0.025
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color.WHEAT
	_front_marker.add_child(label)
	var bld := MB.new()
	for i in 30:
		var p: Vector2 = f.flat(objective_pos) + Vector2.from_angle(TAU * i / 30.0) * zone
		bld.cyl(f.at(p) - objective_pos, 0.14, 0.1, 0.55, Color.GOLD, 5)
	_front_marker.add_child(bld.node())
	for s in 2:
		for u in units[s]:
			if not u.perch.is_empty(): u.descend()
			u.target = null
			_assign_front(u, s)

func _on_point(p: Vector3) -> bool:
	return absf(p.y - objective_pos.y) < 6.0 and f.flat(p).distance_squared_to(f.flat(objective_pos)) < zone * zone

func _contest_front(dt: float) -> void:
	var control := [0, 0]
	for side in 2:
		for u in units[side]:
			if _on_point(u.position): control[side] += 1
		control[side] = mini(control[side], 9)
	if not f.player.dead:
		if _on_point(f.player.position) and f.player.veil <= 0.0:
			control[my_side] += 3
			_helped_hold += dt
		for u in f.actors:
			if not u.dead and u.leader == f.player and _on_point(u.position): control[my_side] += 1
	var lead: float = control[0] * G.world.logistics.battle_strength(b, true) - control[1] * G.world.logistics.battle_strength(b, false)
	front_status = "Contested"
	if lead > 0: front_status = "Attackers gaining ground"
	elif lead < 0: front_status = "Defenders holding"
	elif control[0] == 0: front_status = "Position unoccupied"
	var phase: int = b.get("phase", 0)
	var old_armor := _front_armor()
	if G.world.push_front(b, clampf(lead * 0.0032, -0.011, 0.0155) * dt / G.world.fortification(b)): # a minute or more for each position, however well it goes
		_finish(true)
	elif b.get("phase", 0) != phase:
		for u in units[1]: u.armor += _front_armor() - old_armor
		_set_front()

func _door() -> Vector3: # raided defenders come from their own doors and gates, never on top of you
	var t: Town = f.towns[b.sid]
	var spots: Array = t.services.map(func(s): return s.get("out", s.pos)) + t.gates.map(func(g): return g.lerp(t.position, 0.12))
	spots = spots.filter(func(q): return q.distance_to(f.player.position) > 14.0)
	var q: Vector3 = spots.pick_random() if not spots.is_empty() else center + Vector3(r * 0.7, 0, 0)
	return q + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))

func on_death(u: Actor, by: Actor) -> void:
	for s in 2:
		if not u in units[s]: continue
		units[s].erase(u)
		var loss: float = scales[s]
		if by == f.player or (by and is_instance_valid(by) and by.leader == f.player):
			if b.sid < 0: loss *= 1.6 # in the open, a champion breaks more than bodies
			my_kills += 1
		if u.captain.is_empty(): _lose_men(s, loss)
		else: _captain_down(u, s)

func tick(dt: float) -> void:
	if ended: return
	age += dt
	if f.player.position.distance_to(center) > r + (110.0 if raid() else 330.0):
		release(false)
		return
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = 1.8 if raid() else 0.45 if staged() else 0.7
		for s in 2:
			var short: int = _want(s) - units[s].size()
			if staged(): # they hold until a squad is ready, then come up together
				if _squad[s] == 0 and _wave[s] <= age and short >= mini(SQUAD, maxi(reserve(s), 1)):
					_squad[s] = mini(short, SQUAD + 2 + _type() * 2)
					_wave[s] = age + WAVE
				if _squad[s] == 0: continue
				_squad[s] -= 1
			if short > 0: _spawn(s, false)
	for s in 2:
		_captain_t[s] -= dt
		if not _captain_out[s] and (_captain_t[s] <= 0.0 or men(s) < men0(s) * 0.55): _send_captain(s)
	if staged():
		var outcome := G.world.assault_outcome(b)
		if outcome >= 0:
			_finish(outcome == 1)
			return
		_front_tick += dt
		if _front_tick >= 0.25:
			_contest_front(_front_tick)
			_front_tick = 0.0
		return
	var ar := men(0) / maxf(men0(0), 1.0)
	var dr := men(1) / maxf(men0(1), 1.0)
	if men0(1) > 0.0 and dr < 0.25: _finish(true)
	elif men0(0) > 0.0 and ar < 0.3: _finish(false)

func _finish(atk_won: bool) -> void:
	ended = true
	_clear_front()
	f.live = null
	b.live = false
	var won := atk_won == (my_side == 0)
	var name_: String = G.world.s.setts[b.sid].name if b.sid >= 0 else "the field"
	var had := men0(0) + men0(1)
	for c in captives:
		if won: G.world.s.get_or_add("captives", []).append(c)
		else: Captains.send_home(G.world, c, 1.0)
	if won and not captives.is_empty(): G.ui.call_deferred("open_captives")
	captives = []
	if won: # the field is yours, so your wounded can be found
		var up := 0
		for m in fallen:
			if randf() > 0.6: continue
			m.hp = 0.3
			G.hero.h.retinue.append(m)
			up += 1
		if up > 0:
			G.say("%d of your fallen are found alive among the wounded." % up, Color.LIGHT_GREEN)
			f.sync_retinue()
	if raid(): b["hold"] = 24.0 + 12.0 * G.hero.h.retinue.size() # your people raise a militia from the townsfolk
	G.world.end_battle(b, atk_won)
	var helped := not staged() or my_kills > 0 or _helped_hold >= 3.0
	if helped: G.hero.h.battles += 1
	if won and helped:
		if b.sid >= 0: my_kills = int(my_kills * 0.3) # in a long siege each kill earns less
		var inf := G.gain_influence(6.0 + had * 0.01 + my_kills * 1.2)
		var gold := G.earn(40.0 + had * 0.07 + my_kills * 8.0)
		G.hero.gain("command", 20.0 + my_kills * 3.0, G.world)
		G.hero.gain_level_xp(40.0 + my_kills * 6.0)
		G.say("Victory at %s! +%d influence, +%d gold" % [name_, inf, gold], Color.GOLD)
		Sfx.play("level")
	elif not won: G.say("Defeat at %s. The survivors scatter." % name_, Color.TOMATO)
	for s in 2:
		var lost: bool = (s == 0) != atk_won
		for u in units[s]:
			if not is_instance_valid(u) or u.dead: continue
			u.in_battle = false
			u.objective_guard = false
			if lost: # rout: run from the field and vanish
				u.calm = true
				u.post = u.position + (u.position - center).normalized() * 60.0
				u.expires = 5.0
			else:
				u.expires = 14.0 + randf() * 5.0
				u.aggro = 20.0
				if u.side != G.nation(): u.aggro = 14.0

func release(dead: bool) -> void:
	if ended: return
	ended = true
	_clear_front()
	b.live = false
	f.live = null
	for c in captives: Captains.send_home(G.world, c, 1.0)
	for s in 2:
		for u in units[s]:
			if is_instance_valid(u) and not u.dead: f.remove(u)
	if men0(0) <= 0.0 or b.sid < 0 and men(0) <= 0.0: # you were the whole attack
		G.world.end_battle(b, false)
		if not dead: G.say("You break off the attack.", Color.GRAY)
	elif not dead: G.say("You leave the field. The battle goes on without you.", Color.GRAY)
