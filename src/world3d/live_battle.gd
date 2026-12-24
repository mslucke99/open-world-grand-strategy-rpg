class_name LiveBattle extends RefCounted
## A strategic battle made flesh. Each soldier on the field stands for `scale` men; deaths are paid from the
## strategic strength, and whatever remains is handed back if the player leaves.
const CAP := 20
var f: Node3D
var b: Dictionary
var units := [[], []]     # attackers, defenders
var scale := 5.0
var center: Vector3
var r := 40.0
var _spawn_t := 0.0
var my_kills := 0
var my_side := -1         # 0 attacker, 1 defender
var ended := false
var towers: Array = []

func start(field: Node3D, battle: Dictionary) -> void:
	f = field
	b = battle
	b.live = true
	center = f.at(b.pos)
	if b.sid >= 0: r = World.radius(G.world.s.setts[b.sid])
	scale = clampf(maxf(b.atk0, b.def0) / 75.0, 1.5, 12.0)
	my_side = 0 if b.atk == G.nation() else 1
	if b.sid < 0: f.dig_in(b)
	var owner: int = b.sid if b.sid >= 0 else f.FIELD_OWNER
	towers = f.works.filter(func(w): return w.owner == owner and w.kind == "tower" and (b.sid >= 0 or (w.pos - center).dot(Vector3(b.from.x, 0, b.from.y)) < 0.0))
	for s in 2:
		for i in _want(s): _spawn(s, true)
	Sfx.play("command")
	if b.sid >= 0: G.say("The battle for %s rages before you!" % G.world.s.setts[b.sid].name, Color.ORANGE)

func men(s: int) -> float: return b.atk_men if s == 0 else b.def_men
func men0(s: int) -> float: return b.atk0 if s == 0 else b.def0
func raid() -> bool: return b.get("raid", false)
func _want(s: int) -> int: # a raided garrison turns out in handfuls, not in ranks
	var cap := CAP
	if raid(): cap = mini(4 + 4 * G.world.s.setts[b.sid].type + int(b.def0 / 16.0), 16)
	return mini(cap, ceili(men(s) / scale))

func _spawn(s: int, opening: bool) -> void:
	var dir := Vector3(b.from.x, 0, b.from.y)
	var side := dir.cross(Vector3.UP)
	var spread := randf_range(-22, 22)
	var p: Vector3
	var post := {}
	if s == 1 and opening and not towers.is_empty() and units[1].size() % 3 == 1: post = towers.pop_front()
	if raid(): p = _door()
	elif s == 0: p = center + dir * (r + (42.0 if opening else 62.0) + randf() * 8.0) + side * spread
	elif b.sid < 0: p = center - dir * (12.0 if opening else 34.0) + side * spread * 0.6
	elif opening and randf() < 0.65: p = center + dir * (r + 9.0 + randf() * 8.0) + side * spread
	else: p = center + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
	var nat: int = b.atk if s == 0 else b.def
	var u: Actor = f.spawn(f.army_troop(nat) if post.is_empty() else "archer", nat, p, f.foe_power() if nat != G.nation() else 1.0 + G.hero.h.level * 0.02)
	u.dmg *= 1.3 if raid() else 0.75 # ranks on a battlefield get in each other's way; men defending their homes do not
	u.max_hp *= 1.3
	if raid() and G.world.s.setts[b.sid].type > 0: # a town pays real soldiers
		u.dmg *= 1.3
		u.max_hp *= 1.35
	if s == 1 and b.sid >= 0: u.armor += 14.0 * G.world.s.setts[b.sid].type
	u.hp = u.max_hp
	u.aggro = 400.0
	u.in_battle = true
	units[s].append(u)
	if not post.is_empty(): u.climb(post, true)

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
		var loss := scale
		if by == f.player or (by and is_instance_valid(by) and by.leader == f.player):
			if not raid(): loss *= 1.6 # a champion breaks more than bodies
			my_kills += 1
		if s == 0: b.atk_men = maxf(b.atk_men - loss, 0.0)
		else: b.def_men = maxf(b.def_men - loss, 0.0)

func tick(dt: float) -> void:
	if ended: return
	if f.player.position.distance_to(center) > r + (110.0 if raid() else 330.0):
		release(false)
		return
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = 1.8 if raid() else 0.7
		for s in 2:
			if units[s].size() < _want(s): _spawn(s, false)
	var ar := men(0) / maxf(men0(0), 1.0)
	var dr := men(1) / maxf(men0(1), 1.0)
	if men0(1) > 0.0 and dr < 0.25: _finish(true)
	elif men0(0) > 0.0 and ar < 0.3: _finish(false)

func _finish(atk_won: bool) -> void:
	ended = true
	f.live = null
	b.live = false
	var won := atk_won == (my_side == 0)
	var name_: String = G.world.s.setts[b.sid].name if b.sid >= 0 else "the field"
	var had := men0(0) + men0(1)
	if raid(): b["hold"] = 8.0 + 4.0 * G.hero.h.retinue.size() # your people raise a militia from the townsfolk
	G.world.end_battle(b, atk_won)
	G.hero.h.battles += 1
	if won:
		if raid(): my_kills = int(my_kills * 0.4) # every raider's kill is your own band's, so each earns less
		var inf := G.gain_influence(6.0 + had * 0.02 + my_kills * 1.2)
		var gold := G.earn(40.0 + had * 0.15 + my_kills * 8.0)
		G.hero.gain("command", 20.0 + my_kills * 3.0, G.world)
		G.hero.gain_level_xp(40.0 + my_kills * 6.0)
		G.say("Victory at %s! +%d influence, +%d gold" % [name_, inf, gold], Color.GOLD)
		Sfx.play("level")
	else: G.say("Defeat at %s. The survivors scatter." % name_, Color.TOMATO)
	for s in 2:
		var lost: bool = (s == 0) != atk_won
		for u in units[s]:
			if not is_instance_valid(u) or u.dead: continue
			u.in_battle = false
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
	b.live = false
	f.live = null
	for s in 2:
		for u in units[s]:
			if is_instance_valid(u) and not u.dead: f.remove(u)
	if men0(0) <= 0.0 or b.sid < 0 and men(0) <= 0.0: # you were the whole attack
		G.world.end_battle(b, false)
		if not dead: G.say("You break off the attack.", Color.GRAY)
	elif not dead: G.say("You leave the field. The battle goes on without you.", Color.GRAY)
