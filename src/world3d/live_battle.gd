class_name LiveBattle extends RefCounted
## A strategic battle made flesh. Each soldier on the field stands for `scale` men; deaths are paid from the
## strategic strength, and whatever remains is handed back if the player leaves.
## Soldiers are kept in groups: 0 the attackers, 1 the defenders, and one more for each third realm that joins (battle.others).
## Who fights whom is never decided here: it follows from the realms being at war or not (Field.foes).
const CAP := 20
static var SIEGE_CAP := [20, 25, 30]     # (tests raise it) bodies per side on the field at once, by size of settlement
const SIEGE_MEN := 1.4                   # men each body stands for in a siege, at most
const SIEGE_BODIES := [70.0, 150.0, 260.0] # a thinly held place still fields its men one for one, up to this many
const SIEGE_MOST := [200.0, 300.0, 400.0]  # when whole hosts are shut inside, each body stands for more men instead
const SQUAD := 5                         # reserves come up together...
const WAVE := 7.5                        # ...with at least this many seconds between one squad and the next
var f: Node3D
var b: Dictionary
var units := [[], []]     # by group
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
var my_side := -1         # the player's group, or -1 when both sides are enemies
var ended := false
var towers: Array = []
var objective_pos := Vector3.INF
var front_status := ""
var _front_marker: Node3D
var _gate: Vector3
var _approach: Vector3
var _front_tick := 0.0
var _nerve_i := 0
var felt := [0, 0, 0, 0, 0] # how often each mood was found, for the tests
var ran := [0, 0]          # by group: bodies that broke and left the field
var taken := [0, 0]        # ...and those run down and made prisoner
var _helped_hold := 0.0
var hope: Hope             # yours, once called
var their_hope: Hope       # one sent by either side without you
var _hope_t := 70.0
var fell := [0, 0]         # bodies down on each side, and where it was worst
var worst := [Vector3.INF, Vector3.INF]
var fled_banner := [false, false]
var fallen_captains := [0, 0]
var pulse: Pulse           # rushes and rests, in the open
var great: GreatLive       # what a city has under it
var bells: Bells           # and when to give a place up
var hinge: Hinge
var beside := {}           # the company of somebody who went down at your elbow, until their name has been said
func quiet() -> bool: return pulse != null and pulse.quiet()
func hit(army: int, at_: int) -> float: return b.get("hits", {}).get(army, {}).get(at_, 0.0) # men a company has lost here so far
func _mark(c: Dictionary, n: float) -> void:
	if c.is_empty(): return
	var h: Dictionary = b.get_or_add("hits", {}).get_or_add(c.army, {})
	h[c.at] = h.get(c.at, 0.0) + n
func strike(s: int, army: int, at_: int, n: float) -> void: # something has happened to one company
	_mark({"army": army, "at": at_}, n)
	_lose_men(s, n)
func spare(army: int, at_: int, share: float) -> void: # and somebody else does not have to pay for it
	if hit(army, at_) > 0.0: b.hits[army][at_] *= 1.0 - share

func start(field: Node3D, battle: Dictionary) -> void:
	f = field
	b = battle
	b.live = true
	center = f.at(b.pos)
	if b.sid >= 0: r = World.radius(G.world.s.setts[b.sid])
	scale = clampf(maxf(b.atk0, b.def0) / 75.0, 1.5, 12.0)
	scales = [scale, scale]
	if raid(): scales = [2.5, maxf(clampf(b.def0 / (SIEGE_BODIES[_type()] * [0.8, 0.6, 0.6][_type()]), 1.0, 3.0), b.def0 / SIEGE_MOST[_type()])]
	elif staged():
		zone = [12.0, 14.0, 17.0][_type()]
		for s in 2: scales[s] = maxf(clampf(men0(s) / SIEGE_BODIES[_type()], 1.0, SIEGE_MEN), men0(s) / SIEGE_MOST[_type()])
	for i in b.get_or_add("others", []).size(): _add_group(i)
	my_side = _side_of(G.nation())
	for s in units.size():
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
	Reason.of(G.world, b)
	if b.sid < 0 and not raid():
		pulse = Pulse.new(self)
		hinge = Turning.new(self)
	for s in units.size():
		for i in _want(s): _spawn(s, true)
	Sfx.play("command")
	_say_why()
	_know_them()
	if my_side < 0: G.say("The %s and the %s are at each other's throats. Neither is a friend of yours." % [G.world.nation(b.atk).name, G.world.nation(b.def).name], Color.ORANGE)
	elif b.sid >= 0: G.say("The battle for %s rages before you!" % G.world.s.setts[b.sid].name, Color.ORANGE)

func _say_why() -> void: # whoever rides beside you says it, as people do
	if my_side < 0 or raid(): return
	var says: String = "\"%s\"" % Reason.says(G.world, b, my_side)
	var by: Array = G.hero.h.retinue
	f.get_tree().create_timer(2.2).timeout.connect(func(): if is_instance_valid(f) and f.live == self: f.talk.remark(by[0].name if not by.is_empty() else "Somebody beside you", says))

## A third realm has come onto the field, perhaps while you were fighting.
func _add_group(i: int) -> void:
	units.append([])
	scales.append(maxf(scales[0], b.others[i].men0 / (SIEGE_BODIES[_type()] if staged() else 75.0)))
	_captain_t.append(12.0)
	_captain_out.append(false)
	_squad.append(0)
	_wave.append(0.0)
	ran.append(0)
	taken.append(0)
	fell.append(0)
	worst.append(Vector3.INF)
	fled_banner.append(false)
	fallen_captains.append(0)

func nat(s: int) -> int: return b.atk if s == 0 else b.def if s == 1 else b.others[s - 2].nation
func hosts(s: int) -> Array: return b.armies if s == 0 else b.defenders if s == 1 else b.others[s - 2].armies
func gone(s: int) -> bool: return s > 1 and b.others[s - 2].gone

## Your own realm's group; failing that, the side your realm has a truce with against the other.
func _side_of(me: int) -> int:
	for s in units.size(): if nat(s) == me and not gone(s): return s
	for s in units.size(): if hosts(s).any(func(id): return G.world.army(id).get("nation", -1) == me): return s
	var w := G.world
	if w.at_war(me, b.atk) == w.at_war(me, b.def): return -1
	return 1 if w.at_war(me, b.atk) else 0

func men(s: int) -> float: return b.atk_men if s == 0 else b.def_men if s == 1 else 0.0 if gone(s) else b.others[s - 2].men
func men0(s: int) -> float: return b.atk0 if s == 0 else b.def0 if s == 1 else b.others[s - 2].men0
func raid() -> bool: return b.get("raid", false)
func staged() -> bool: return G.world.staged(b)
func _type() -> int: return G.world.s.setts[b.sid].type
func _want(s: int) -> int: # a raided garrison turns out in handfuls, not in ranks
	var cap := CAP
	if raid(): cap = mini(5 + 4 * _type() + int(b.def0 / 48.0), [10, 10, 16][_type()])
	elif staged(): cap = SIEGE_CAP[_type()]
	if s > 1: cap = cap * 2 / 3
	return mini(cap, ceili(men(s) / scales[s]))
func reserve(s: int) -> int: return maxi(ceili(men(s) / scales[s]) - units[s].size(), 0)

## The heart of the hosts on this side, by numbers. A garrison has its town's will.
func spirit(s: int) -> float:
	var sum := 0.0
	var n := 0.0
	for id in hosts(s):
		var a := G.world.army(id)
		if a.is_empty(): continue
		sum += Morale.heart(a) * a.men
		n += a.men
	if s == 1 and b.sid >= 0:
		sum += lerpf(0.45, 0.85, G.world.s.setts[b.sid].get("siege", {}).get("will", 0.7)) * b.garrison0
		n += b.garrison0
	return sum / n if n > 0.0 else Morale.HEART

## Everyone of this group who can see it feels it. Courage and panic both travel by sight.
func shock(s: int, p: Vector3, reach: float, by: float) -> void:
	for u in units[s]:
		if u.mood < 4 and u.captain.is_empty() and u.position.distance_squared_to(p) < reach * reach: u.nerve = clampf(u.nerve + by, 0.0, 1.0)

const STAGGER := 8                       # a share of the soldiers thinks about it each frame
func _tick_nerve(dt: float) -> void:
	_nerve_i = (_nerve_i + 1) % STAGGER
	var step := dt * STAGGER
	for s in units.size():
		for i in range(units[s].size() - 1, -1, -1):
			if i % STAGGER != _nerve_i: continue
			var u: Actor = units[s][i]
			if u.dead or not u.captain.is_empty() or u.boss: continue
			var near: Array = f.around(u.position, u.position, 9.0)
			if u.mood == 4:
				_running(u, s, near, step)
				continue
			var to := clampf(Morale.footing(u, self, s, near), 0.0, 1.0)
			u.nerve = move_toward(u.nerve, to, step * (0.10 if to > u.nerve else 0.24)) # courage goes faster than it comes
			felt[u.mood] += 1
			var was := u.mood
			u.mood = Morale.mood(u.nerve)
			if u.mood == 4:
				u._flee = _refuge(s, u)
				u.target = null
				u.expires = 14.0 # nobody runs for ever
				if u.position.distance_to(f.player.position) < 35.0: f.sound("hurt", u.position)
				shock(s, u.position, 9.0, -0.05)
			elif was != u.mood and u.mood == 3: shock(s, u.position, 6.0, -0.02)

## The fight for this position tips one way at a stroke.
func push(by: float) -> void:
	if not staged() or ended: return
	var phase: int = b.get("phase", 0)
	if G.world.push_front(b, by): _finish(true)
	elif b.get("phase", 0) != phase:
		if bells: bells.fell(phase)
		_set_front()

func add_men(s: int, share: float) -> void:
	if s == 0: b.atk_men = minf(b.atk_men + men0(0) * share, men0(0))
	elif s == 1: b.def_men = minf(b.def_men + men0(1) * share, men0(1))

## Captains on both sides send hopes of their own. You may be what stands in the way.
func _call_hope(dt: float) -> void:
	_hope_t -= dt
	if _hope_t > 0.0: return
	_hope_t = randf_range(80.0, 130.0)
	if their_hope and their_hope.over == "": return
	var pressed: float = b.get("pressure", 0.0) # whoever is getting nowhere tries it first
	var s := 1 if pressed > 0.25 or randf() < 0.5 else 0
	if hope and hope.over == "" and s == my_side or gone(s) or units[s].size() < 9: return
	var jobs := Hope.open_to(self, s).filter(func(k): return k in ["winch", "lantern", "engines", "banner", "captain"])
	if jobs.is_empty(): return
	var who: Array = units[s].filter(func(u): return not u.dead and u.mood <= 1 and u.captain.is_empty() and u.leader == null and u.perch.is_empty() and not u.hope)
	who.sort_custom(func(x, y): return x.nerve > y.nerve)
	if who.size() < 4: return
	their_hope = Hope.new()
	their_hope.start(self, s, jobs[randi() % jobs.size()], who.slice(0, 5), false)
	G.say("A hope goes out from the %s side: they mean to %s." % [G.world.nation(nat(s)).adj, Hope.JOBS[their_hope.job].name.to_lower()], Color.ORANGE if s != my_side else Color.LIGHT_SKY_BLUE)

func _refuge(s: int, u: Actor) -> Vector3: # away from the fight, by the way they came
	var out := _approach * (r + 70.0) if s == 0 else -_approach * r * 0.7 if s == 1 and b.sid >= 0 else (u.position - center).slide(Vector3.UP).normalized() * 80.0
	return center + out + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))

func _running(u: Actor, s: int, near: Array, step: float) -> void:
	var friends := 0
	var held := false
	var hunted := false
	for o: Actor in near:
		if o == u or o.dead: continue
		if f.foes(u.side, o.side):
			if o.position.distance_to(u.position) < 2.3 and o.mood < 3: hunted = true
		elif o.mood <= 1 and not o.calm:
			friends += 1
			if o.is_player or not o.captain.is_empty(): held = true
	u._caught = u._caught + step if hunted else maxf(u._caught - step, 0.0)
	if u._caught > 1.1: # ridden down: they throw down their arms
		taken[s] += 1
		_gone(u, s, scales[s])
	elif held or friends >= 5: # rallied
		u.nerve = 0.55
		u.mood = 1
		u.expires = -1.0
		if held and s == my_side and u.position.distance_to(f.player.position) < 9.0: G.hero.gain("command", 6.0, G.world)
	elif u.expires < 1.0 or u.position.distance_to(u._flee) < 4.0:
		ran[s] += 1
		_gone(u, s, scales[s] * 0.75)

func _gone(u: Actor, s: int, cost: float) -> void:
	units[s].erase(u)
	_mark(u.company, cost)
	_lose_men(s, cost)
	f.remove(u)

func _lose_men(s: int, n: float) -> void:
	if s == 0: b.atk_men = maxf(b.atk_men - n, 0.0)
	elif s == 1: b.def_men = maxf(b.def_men - n, 0.0)
	else: b.others[s - 2].men = maxf(b.others[s - 2].men - n, 0.0)

## Where fresh men form up in a siege: back from the fighting, and never on top of the player.
func _muster(s: int, opening: bool) -> Vector3:
	var side := _approach.cross(Vector3.UP)
	var phase: int = b.get("phase", 0)
	var inside: bool = phase > 0 and objective_pos != _gate
	var p := objective_pos
	if s > 1: # a third realm comes in from the flank, off the line between the two
		p += side * ((34.0 if opening else 54.0) if not inside else 20.0) * (1.0 if s % 2 == 0 else -1.0)
		return p + _approach * randf_range(-12, 12) + side * randf_range(-5, 5)
	if s == 0: p += _approach * (minf(46.0, r * 0.5 if objective_pos != center else r - 8.0) if inside else 22.0 if opening else 50.0)
	elif phase == 0: p = _gate - _approach * 14.0 if not opening else objective_pos - _approach * 8.0
	elif objective_pos == center: p = center - _approach * minf(r * 0.6, 36.0)
	else: p -= _approach * (12.0 if opening else 38.0)
	p += side * randf_range(-1, 1) * (16.0 if not inside else 6.0) + _approach * randf_range(-4, 4)
	if not opening and p.distance_to(f.player.position) < 18.0: p += side * (26.0 if (p - f.player.position).dot(side) > 0.0 else -26.0)
	return p

func _captain_army(s: int) -> Dictionary:
	var best := {}
	for id in hosts(s):
		var a := G.world.army(id)
		if not a.is_empty() and Captains.fit(G.world, a) and (best.is_empty() or a.captain.rank > best.captain.rank): best = a
	return best
func _captain_of(s: int) -> Dictionary: return _captain_army(s).get("captain", {})

func _send_captain(s: int) -> void:
	_captain_out[s] = true
	var c := _captain_of(s)
	if c.is_empty(): return
	var foe: bool = G.world.at_war(c.nation, G.nation())
	var p: Vector3 = _door() if raid() else _muster(s, false) if staged() else center + _approach * (34.0 if s == 0 else -26.0) if s < 2 else center + _approach.cross(Vector3.UP) * 36.0
	var u: Actor = f.spawn("t_" + c.theme, c.nation, p, _power(c.nation) * (0.85 + 0.12 * c.rank))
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
	l.modulate = Color.GOLD if foe else Color.LIGHT_SKY_BLUE
	l.visibility_range_end = 60
	u.add_child(l)
	if not foe: G.say("%s, %s, fights beside you." % [u.title, Captains.RANKS[c.rank].to_lower()], Color.LIGHT_SKY_BLUE)
	if foe and my_side >= 0 and (c.grudge > 0 or c.wins >= 3 or c.rank >= 5): Boss.raise(u, "captain", {"name": u.title}) # you made them famous, one way or the other
	if not foe: pass
	elif c.grudge > 0:
		u.target = f.player
		u.aggro = 200.0
		G.say("%s has found you again. \"This time you do not walk away.\"" % u.title, Color.ORANGE_RED)
	else: G.say("%s, %s of the enemy, takes the field." % [u.title, Captains.RANKS[c.rank].to_lower()], Color.ORANGE)
	Sfx.play("command")

func _captain_down(u: Actor, s: int) -> void:
	_lose_men(s, men(s) * 0.08)
	var c: Dictionary = u.captain
	if hinge: for id in hosts(s): if G.world.army(id).get("captain", {}) == c and hinge.down(u, s, G.world.army(id)): return
	if s == my_side:
		c.until = G.world.s.hour + 72.0
		G.say("%s is carried from the field wounded. The line wavers." % u.title, Color.TOMATO)
		return
	var foe: bool = G.world.at_war(u.side, G.nation())
	for s2 in units.size():
		for id in hosts(s2):
			var a := G.world.army(id)
			if not a.is_empty() and a.captain == c:
				if foe and my_side >= 0: captives.append(Captains.taken(G.world, a))
				else: c.until = G.world.s.hour + 72.0 # borne off by their own, or by the other side
	G.say("%s is beaten down and seized! Their men waver." % u.title, Color.GOLD)
	Sfx.play("level")

# ---------------------------------------------------------------- what they have been taught
var shots := 0                           # felled by your bow
var charge := 0                          # riders felled by you
var _called := 0
## Which technique this side has been drilled in, and by whom: {kind, k, pupil}
func drill(s: int) -> Dictionary:
	if s == my_side:
		var l := School.lesson(G.hero.h, G.hero.h.get("drill", ""))
		if not l.is_empty(): return {"kind": l.kind, "k": 0.5 * School.strength(G.world, l, G.nation()), "pupil": {}}
	for id in hosts(s):
		var q := School.of_host(G.world, G.world.army(id))
		if not q.is_empty(): return {"kind": q.lesson.kind, "k": 0.6, "pupil": q}
	if s == 1 and b.sid >= 0:
		var q := School.of_town(G.world, b.sid)
		if not q.is_empty(): return {"kind": q.lesson.kind, "k": 0.5, "pupil": q}
	return {}
func _drilled(u: Actor, s: int) -> void:
	var q := drill(s)
	if q.is_empty(): return
	var m: Dictionary = School.KINDS[q.kind].mods
	u.dmg *= 1.0 + m.get("dmg", 0.0) * q.k
	u.max_hp *= 1.0 + m.get("hp", 0.0) * q.k
	u.armor += m.get("armor", 0.0) * q.k
	u.nerve = clampf(u.nerve + m.get("nerve", 0.0) * q.k, 0.0, 1.0)
	u.hp = u.max_hp
func _know_them() -> void: # you have seen that footwork before. You invented it
	for s in units.size():
		if s == my_side: continue
		var q := drill(s)
		if q.is_empty() or q.pupil.is_empty(): continue
		var name_: String = School.KINDS[q.kind].name
		if G.world.at_war(nat(s), G.nation()): G.say("That is %s. You taught it to %s. Give any order  [Tab]  to call the change." % [name_, q.pupil.name], Color.ORANGE)
		else: G.say("That is %s. You taught it to %s." % [name_, q.pupil.name], Color.LIGHT_SKY_BLUE)
func call_change() -> bool: # once it breaks them. The second time they were waiting for it
	for s in units.size():
		if s == my_side or my_side < 0: continue
		var q := drill(s)
		if q.is_empty() or q.pupil.is_empty() or not G.world.at_war(nat(s), G.nation()): continue
		_called += 1
		if _called == 1:
			for u in units[s]: u.buffs.append({"mods": {"dmg_all": -0.25, "armor": -10.0}, "t": 25.0, "id": "read"})
			shock(s, f.player.position, 120.0, -0.1)
			G.say("You call the step before they take it. Their line opens like a gate.", Color.GOLD)
			return true
		if _called == 2:
			shock(my_side, f.player.position, 60.0, -0.05)
			G.say("%s has changed the step. They knew you would call it." % q.pupil.name, Color.SALMON)
	return false

## What this fight has taught you, and what your things will be called after it.
func _lessons(won: bool, name_: String) -> void:
	var here: Vector2 = G.world.s.setts[b.sid].pos if b.sid >= 0 else b.pos
	var followers: int = G.hero.h.retinue.size()
	var mine_ := clampi(my_side, 0, 1)
	var found := ""
	if raid() and won: found = "quiet"
	elif _helped_hold >= 20.0: found = "breach"
	elif men(mine_) < men0(mine_) * 0.55 and followers >= 3: found = "wall"
	elif shots >= 8: found = "volley"
	elif charge >= 4: found = "pikes"
	elif won and followers >= 4 and Crafts.rank(G.hero.h, "medicine") >= 1: found = "dressing"
	if found != "": G.discover(found, here, name_)
	if _helped_hold >= 20.0 and won and mine_ == 1: G.christen("gate", name_)
	if shots >= 14: G.christen("hail", name_)
	if won and hope != null and hope.over == "done" and hope.mine: G.christen("hope", name_)

func _spawn(s: int, opening: bool) -> void:
	var dir := _approach
	var side := dir.cross(Vector3.UP)
	var spread := randf_range(-22, 22)
	var p: Vector3
	var post := {}
	if s == 1 and opening and not towers.is_empty() and units[1].size() % 3 == 1: post = towers.pop_front()
	if raid(): p = _door()
	elif staged(): p = _muster(s, opening)
	elif s > 1: p = center + side * ((36.0 if opening else 52.0) + randf() * 8.0) * (1.0 if s % 2 == 0 else -1.0) + dir * spread * 0.6
	elif s == 0: p = center + dir * (r + (42.0 if opening else 62.0) + randf() * 8.0) + side * spread
	elif b.sid < 0: p = center - dir * (12.0 if opening else 34.0) + side * spread * 0.6
	elif opening and randf() < 0.65: p = center + dir * (r + 9.0 + randf() * 8.0) + side * spread
	else: p = center + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
	var who := _banner(s)
	var u: Actor = f.spawn(f.army_troop(who) if post.is_empty() else "archer", who, p, _power(who))
	if pulse:
		var line := pulse.enlist(s, u)
		if line != Vector3.INF and post.is_empty(): u.position = f.at(f.flat(line + dir * ((9.0 if opening else 26.0) + randf() * 6.0) * (1.0 if s == 0 else -1.0) + side * randf_range(-5.0, 5.0)))
		if quiet(): u.post = line if line != Vector3.INF else p
	u.dmg *= 0.85 if raid() else 0.75 # ranks on a battlefield get in each other's way; men defending their homes do not
	u.max_hp *= 1.6 if staged() else 1.3
	if not raid():
		var readiness := G.world.logistics.battle_strength(b, s == 0) if s < 2 else 1.0
		u.dmg *= readiness * (b.get("cover", 1.0) if s == 0 else 1.0) * (Relics.force(G.world, b, s == 0) if s < 2 else 1.0)
		u.max_hp *= lerpf(0.70, 1.02, readiness)
	if raid() and _type() == 1: u.max_hp *= 1.08 # a town pays real soldiers, and in its streets every one of them reaches you
	if s == 1 and b.sid >= 0: u.armor += (8.0 * G.world.s.setts[b.sid].type if not staged() else _front_armor())
	u.hp = u.max_hp
	u.aggro = 400.0
	u.in_battle = true
	units[s].append(u)
	u.nerve = clampf(0.72 + (spirit(s) - Morale.HEART) * 0.4, 0.4, 0.95)
	if not u.company.is_empty(): # who they are, and what sort of evening they had
		var host := G.world.army(u.company.army)
		var c := Companies.of(host, u.company.at)
		if not c.is_empty():
			u.grit += Companies.stand(G.world, host, c)
			if c.get("sat", -99.0) > G.world.s.hour - 30.0: u.grit += 0.05
			if c.get("beside", -99.0) > G.world.s.hour - 30.0: u.grit += 0.06 + (0.08 if f.player.position.distance_to(u.position) < 25.0 else 0.0)
	if staged(): _assign_front(u, s)
	_drilled(u, s)
	if not post.is_empty(): u.climb(post, true)

func _power(who: int) -> float: return f.foe_power() if G.world.at_war(who, G.nation()) else 1.0 + G.hero.h.level * 0.02

## Allied hosts fight under their own colours, in proportion to their numbers.
func _banner(s: int) -> int:
	var total := 0.0
	var allies: Array = hosts(s).map(func(id): return G.world.army(id)).filter(func(a): return not a.is_empty())
	if not allies.any(func(a): return a.nation != nat(s)): return nat(s)
	for a in allies: total += a.men
	var roll: float = randf() * (total + (b.garrison0 if s == 1 else 0.0))
	for a in allies:
		roll -= a.men
		if roll < 0.0: return a.nation
	return nat(s)

func _front_armor() -> float:
	return (G.world.hold(b) - 1.0) * 36.0

func _assign_front(u: Actor, side: int) -> void:
	var i: int = units[side].find(u)
	var here: Vector2 = f.flat(objective_pos)
	var ahead := Vector2(_approach.x, _approach.z)
	if side > 1: here += Vector2.from_angle(i * 2.4) * zone * randf_range(0.3, 1.1)
	elif i % 3 == 0: here += Vector2.from_angle(i * 2.4) * zone * randf_range(0.25, 0.75) # some hold the ground itself, the rest stand in ranks
	else: here += ahead * (4.0 + 3.4 * (i / 9)) * (1.0 if side == 0 else -1.0) + ahead.orthogonal() * ((i % 9) - 4) * 3.5
	u.post = f.at(here)
	if f.solid(u.post + Vector3(0, 0.5, 0)): u.post = f.at(f.flat(objective_pos) + Vector2.from_angle(i * 2.4) * zone * 0.4)
	u.objective_guard = side == 1
	u.aggro = 62.0 if side != 1 else 33.0

func _clear_front() -> void:
	if is_instance_valid(_front_marker): _front_marker.queue_free()
	_front_marker = null

func _set_front() -> void:
	_clear_front()
	front_status = "Move to the marked position" if my_side == 0 else "Protect the marked position" if my_side == 1 else "Others fight for this place"
	var phase: int = b.get("phase", 0)
	var points: Array = World.OBJECTIVES[G.world.s.setts[b.sid].type]
	objective_pos = center
	if phase == 0: objective_pos = f.at(f.flat(_gate + _approach * 25.0))
	elif phase == 1 and points.size() > 2:
		objective_pos = f.at(f.flat(_gate))
		var town: Town = f.towns[b.sid]
		var q: int = G.world.s.setts[b.sid].get("siege", {}).get("front", 0)
		if town.ramparts.spans[q].down and town.ramparts.doors[q].shut: objective_pos = f.at(f.flat(town._org + town.ramparts.spans[q].pos)) # go where the wall is down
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
		var foot: Vector3 = f.at(p) - objective_pos
		if i % 3: # a rope pegged out between pennants
			bld.cyl(foot, 0.035, 0.025, 0.45, Models.WOOD.lightened(0.2), 4)
			continue
		var along: Vector3 = (f.at(f.flat(objective_pos) + Vector2.from_angle(TAU * (i + 1) / 30.0) * zone) - f.at(p)).normalized()
		bld.cyl(foot, 0.035, 0.025, 1.3, Models.WOOD, 5)
		Dressing.flag(bld, foot + Vector3.UP * 1.27, along, 0.6, 0.27, Color(0.88, 0.68, 0.22), Color(0.98, 0.90, 0.62), true)
	_front_marker.add_child(bld.node())
	for s in units.size():
		for u in units[s]:
			if u.hope: continue
			if not u.perch.is_empty(): u.descend()
			u.target = null
			_assign_front(u, s)

func _on_point(p: Vector3) -> bool:
	return absf(p.y - objective_pos.y) < 6.0 and f.flat(p).distance_squared_to(f.flat(objective_pos)) < zone * zone

func _contest_front(dt: float) -> void:
	var control := []
	for side in units.size():
		var n := 0
		for u in units[side]:
			if _on_point(u.position): n += 1
		control.append(mini(n, 9))
	if not f.player.dead and my_side >= 0:
		if _on_point(f.player.position) and f.player.veil <= 0.0:
			control[my_side] += 3
			_helped_hold += dt
		for u in f.actors:
			if not u.dead and u.leader == f.player and not u.hope and _on_point(u.position): control[my_side] += 1
	var lead: float = control[0] * G.world.logistics.battle_strength(b, true) - control[1] * G.world.logistics.battle_strength(b, false)
	var third := 0 # while a third banner holds the ground, neither side can claim it
	for side in range(2, units.size()): if control[side] > control[third] or third == 0 and control[side] > 0: third = side
	if third > 0 and control[third] >= maxi(control[0], control[1]): lead = 0.0
	front_status = "Contested"
	if third > 0 and lead == 0.0: front_status = "%s soldiers hold the ground" % G.world.nation(nat(third)).adj
	elif lead > 0: front_status = "Attackers gaining ground"
	elif lead < 0: front_status = "Defenders holding"
	elif control[0] == 0: front_status = "Position unoccupied"
	var phase: int = b.get("phase", 0)
	var old_armor := _front_armor()
	if G.world.push_front(b, clampf(lead * 0.0032, -0.011, 0.0155) * dt / G.world.hold(b)): # a minute or more for each position, however well it goes
		_finish(true)
	elif b.get("phase", 0) != phase:
		if bells: bells.fell(phase)
		shock(1, objective_pos, 60.0, -0.12)
		shock(0, objective_pos, 60.0, 0.12)
		for u in units[1]: u.armor += _front_armor() - old_armor
		_set_front()

func _door() -> Vector3: # raided defenders come from their own doors and gates, never on top of you
	var t: Town = f.towns[b.sid]
	var spots: Array = t.services.map(func(s): return s.get("out", s.pos)) + t.gates.map(func(g): return g.lerp(t.position, 0.12))
	spots = spots.filter(func(q): return q.distance_to(f.player.position) > 14.0)
	var q: Vector3 = spots.pick_random() if not spots.is_empty() else center + Vector3(r * 0.7, 0, 0)
	return q + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))

func on_death(u: Actor, by: Actor) -> void:
	for s in units.size():
		if not u in units[s]: continue
		units[s].erase(u)
		if s == my_side and pulse and beside.is_empty() and not u.company.is_empty() and u.company.at != Companies.NONE and u.position.distance_to(f.player.position) < 4.5: beside = u.company
		var loss: float = scales[s]
		if u.spared: taken[s] += 1
		else: fell[s] += 1
		worst[s] = f.at(f.flat(u.position if worst[s] == Vector3.INF else worst[s].lerp(u.position, 0.35)))
		if by == f.player or (by and is_instance_valid(by) and by.leader == f.player):
			if b.sid < 0: loss *= 1.6 # in the open, a champion breaks more than bodies
			my_kills += 1
			if by == f.player:
				if by.using_bow: shots += 1
				if u.d.get("mounted", false): charge += 1
				if not u.captain.is_empty(): G.christen("captain", u.captain.name)
		if u.captain.is_empty():
			_lose_men(s, loss)
			_mark(u.company, loss)
			shock(s, u.position, 9.0, -0.045 if by == null or not by.is_player else -0.075)
		else:
			fallen_captains[s] += 1
			_captain_down(u, s)
			shock(s, u.position, 45.0, -0.28)
			for s2 in units.size(): if s2 != s and G.world.at_war(nat(s2), nat(s)): shock(s2, u.position, 45.0, 0.12)

func tick(dt: float) -> void:
	if ended: return
	age += dt
	if f.player.position.distance_to(center) > r + (110.0 if raid() else 330.0):
		release(false)
		return
	while units.size() < b.others.size() + 2:
		_add_group(units.size() - 2)
		var s := units.size() - 1
		G.say("%s banners on the flank! A third army joins the battle." % G.world.nation(nat(s)).adj, Color.ORANGE)
		Sfx.play("command")
		if nat(s) == G.nation(): my_side = s
	for s in range(2, units.size()): if not gone(s) and men(s) < men0(s) * 0.35: _drive_off(s)
	_tick_nerve(dt)
	if pulse:
		pulse.tick(dt)
		hinge.tick(dt)
		if ended: return
	if staged():
		_great(dt)
		if bells == null: bells = Bells.new(self)
		bells.tick(dt)
	if hope: hope.tick(dt)
	if their_hope: their_hope.tick(dt)
	if staged(): _call_hope(dt)
	if ended: return
	_spawn_t -= dt
	if _spawn_t <= 0.0 and not (pulse and (pulse.going >= 0 or pulse.rest and pulse.since < 9.0)): # the second rank comes up while the first drinks
		_spawn_t = [1.8, 2.3, 2.3][_type()] if raid() else 0.45 if staged() else 0.7
		for s in units.size():
			var short: int = _want(s) - units[s].size()
			if staged(): # they hold until a squad is ready, then come up together
				if _squad[s] == 0 and _wave[s] <= age and short >= mini(SQUAD, maxi(reserve(s), 1)):
					_squad[s] = mini(short, SQUAD + 2 + _type() * 2)
					_wave[s] = age + WAVE
				if _squad[s] == 0: continue
				_squad[s] -= 1
			if short > 0: _spawn(s, false)
	for s in units.size():
		_captain_t[s] -= dt
		if not _captain_out[s] and not gone(s) and (_captain_t[s] <= 0.0 or men(s) < men0(s) * 0.55): _send_captain(s)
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

## The third army has had enough: what is left of it runs, and the battle goes on without it.
func _great(dt: float) -> void: # what the hearth of a city does about it
	var t: Dictionary = G.world.s.setts[b.sid]
	if great:
		if Great.awake(G.world, t): great.tick(dt)
		else:
			great.clear()
			great = null
		return
	if not Great.has(t) or not t.has("siege") or not f.towns.has(b.sid) or f.towns[b.sid].ramparts == null: return
	var due: int = 2 if t.theme == "shadow" else 0 if t.theme in ["fire", "frost", "archery", "storm", "bulwark"] else 1 # each has its place
	if not Great.awake(G.world, t):
		if b.get("phase", 0) != due or age < 14.0 or not Great.can(t) or b.get("pressure", 0.0) < 0.3 and age < 60.0: return
		Great.wake(G.world, t)
	elif b.get("phase", 0) < due: return
	great = GreatLive.new(self)

func _drive_off(s: int) -> void:
	for u in units[s]: if is_instance_valid(u) and not u.dead: _rout(u)
	units[s] = []
	G.world.leave_fray(b, b.others[s - 2], true)
	if my_side == s: my_side = -1

func _rout(u: Actor) -> void: # run from the field and vanish
	u.in_battle = false
	u.objective_guard = false
	u.calm = true
	u.post = u.position + (u.position - center).normalized() * 60.0
	u.expires = 5.0

func _finish(atk_won: bool) -> void:
	if great: great.clear()
	if bells: bells.clear()
	ended = true
	f.soundscape.hush = 1.0
	if hinge: hinge.clear()
	for g in units: for u in g: if is_instance_valid(u): u.post = Vector3.INF
	_clear_front()
	f.live = null
	b.live = false
	if my_side in [0, 1]: b["you"] = atk_won == (my_side == 0) # whoever was there has to explain where it was
	var home: Array = []
	if hope:
		if hope.over == "": hope.finish(my_side >= 0 and atk_won == (my_side == 0))
		home = hope.roll_call()
	if their_hope and is_instance_valid(their_hope.post): their_hope.post.queue_free()
	var won: bool = my_side in [0, 1] and atk_won == (my_side == 0) and not b.has("horn")
	var third := not my_side in [0, 1] # neither army was yours: you can thin them, but not win
	var name_: String = G.world.s.setts[b.sid].name if b.sid >= 0 else "the field"
	var had := men0(0) + men0(1)
	for c in captives:
		if won: G.world.s.get_or_add("captives", []).append(c)
		else: Captains.send_home(G.world, c, 1.0)
	if won and not captives.is_empty(): G.ui.call_deferred("open_captives")
	captives = []
	var worn: Array = Relics.company(G.world, G.hero.h)
	var table := Relics.table(G.world, G.hero.h) # all ten in one company: nobody in it is let go of
	var hands := 0.5 if worn.any(func(q): return q.id == "dale" and q.nights >= Relics.WAKES) else 1.0
	if Relics.on(G.world, "neck").get("id", 0) == 4: hands *= 0.67
	if won or table: # the field is yours, so your wounded can be found
		var up := 0
		for m in fallen:
			if not table and randf() < hands and randf() > minf((0.88 if Company.has(G.hero, "surgeon") else 0.6) + 0.02 * Crafts.rank(G.hero.h, "medicine") + 0.03 * maxi(Brotherhoods.rank(G.hero.h, "red"), 0), 0.95): continue
			m.hp = 0.3
			G.hero.h.retinue.append(m)
			up += 1
		if up > 0:
			G.say("%d of your fallen are found alive among the wounded." % up, Color.LIGHT_GREEN)
			f.sync_retinue()
	if raid(): b["hold"] = 24.0 + 12.0 * G.hero.h.retinue.size() # your people raise a militia from the townsfolk
	if my_side in [0, 1] and not b.has("horn"):
		_lessons(won, name_)
		G.did_tell("battle" if won else "beaten", name_ if b.sid >= 0 else "")
	var helped := not staged() or my_kills > 0 or _helped_hold >= 3.0
	var friends := Comrades.beside(G.world, hosts(my_side), won) if helped and my_side >= 0 else []
	if not friends.is_empty(): G.say("%s saw what you did, and %s." % [friends[0].name, Comrades.how(friends[0])], Color.KHAKI)
	b["you"] = my_side
	var lost_ := 1.0 - men(my_side) / maxf(men0(my_side), 1.0) if my_side in [0, 1] else 0.0
	G.world.end_battle(b, atk_won)
	if my_side in [0, 1] and not raid() and age > 20.0:
		if b.sid < 0: Morrow.after(G.world, b, hosts(my_side), hosts(1 - my_side), won, nat(my_side), nat(1 - my_side))
		if Morrow.rec(G.world).get("pos", Vector2.INF) == b.pos: f.get_tree().create_timer(11.0).timeout.connect(func(): if is_instance_valid(f) and f.live == null: G.say("There will be people out on this field in the morning, from first light until noon. Some of them could use a hand.", Color.KHAKI))
		var day := Turns.day(G.world, b, won, lost_)
		var tells: String = Content.file("battles").how[day.how].pick_random()
		f.get_tree().create_timer(4.5).timeout.connect(func(): if is_instance_valid(f) and f.live == null: f.talk.aside(tells))
	for x in Relics.gather(G.world, G.hero.h, not won): G.say("%s was wearing %s. It is lying out there somewhere" % [x[1], Relics.name_of(x[0])] if not won else "You find %s. It had come off by itself" % Relics.name_of(x[0]), Color.SALMON if not won else Color.WHEAT)
	f.streetfight.over(atk_won)
	if helped:
		G.hero.h.battles += 1
		var mine_: int = clampi(my_side, 0, 1)
		for said in Company.blooded(G.world, G.hero, men(mine_) < men0(mine_) * 0.6, hope != null): G.say(said[0], said[1])
	if not home.is_empty():
		G.hero.h["callers"] = home # they ask to stay with you
		G.say("%d of your hope came home, and have names now." % home.size(), Color.AQUAMARINE)
		if captives.is_empty(): G.ui.call_deferred("open_callers")
	if won and helped and my_side == 0 and b.sid >= 0 and G.world.s.setts[b.sid].owner == G.nation(): G.call_deferred("take_keys", G.world.s.setts[b.sid], b.def)
	if won and helped:
		if b.sid >= 0: my_kills = int(my_kills * 0.3) # in a long siege each kill earns less
		var inf := G.gain_influence(6.0 + had * 0.01 + my_kills * 1.2)
		var gold := G.earn(40.0 + had * 0.07 + my_kills * 8.0)
		G.hero.gain("command", 20.0 + my_kills * 3.0, G.world)
		G.hero.gain_level_xp(40.0 + my_kills * 6.0)
		G.say("Victory at %s! +%d influence, +%d gold" % [name_, inf, gold], Color.GOLD)
		if Menace.now(G.world).get("nation", -1) in [b.atk, b.def]: G.spoil("people", "you beat them at %s" % name_)
		Sfx.play("level")
	elif third:
		var inf := G.gain_influence(my_kills * 0.8)
		if inf >= 1.0: G.hero.h.battles += 1
		G.say("The %s hold %s.%s" % [G.world.nation(b.atk if atk_won else b.def).name, name_, " You bled both armies. +%d influence" % inf if inf >= 1.0 else ""], Color.KHAKI)
	elif b.has("horn"): G.say("Nobody has won anything. Everybody is going home.", Color.KHAKI)
	elif not won: G.say("Defeat at %s. The survivors scatter." % name_, Color.TOMATO)
	for s in units.size():
		var lost: bool = s < 2 and (s == 0) != atk_won or b.has("horn")
		for u in units[s]:
			if not is_instance_valid(u) or u.dead: continue
			if lost: _rout(u)
			else:
				u.in_battle = false
				u.objective_guard = false
				u.expires = 14.0 + randf() * 5.0
				u.aggro = 20.0
				if G.world.at_war(u.side, G.nation()): u.aggro = 14.0

func release(dead: bool) -> void:
	if great: great.clear()
	if bells: bells.clear()
	if ended: return
	ended = true
	_clear_front()
	b.live = false
	f.live = null
	for x in [hope, their_hope]: if x and is_instance_valid(x.post): x.post.queue_free()
	if hope and hope.over == "" : # you walked away from them
		var rec: Dictionary = G.hero.h.get_or_add("hopes", {"led": 0, "sent": 0, "home": 0})
		rec.led += 1
		rec.sent += hope.asked
	for c in captives: Captains.send_home(G.world, c, 1.0)
	for s in units.size():
		for u in units[s]:
			if is_instance_valid(u) and not u.dead: f.remove(u)
	if men0(0) <= 0.0 or b.sid < 0 and men(0) <= 0.0: # you were the whole attack
		G.world.end_battle(b, false)
		if not dead: G.say("You break off the attack.", Color.GRAY)
	elif not dead: G.say("You leave the field. The battle goes on without you.", Color.GRAY)
