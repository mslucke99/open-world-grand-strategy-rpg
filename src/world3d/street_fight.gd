class_name StreetFight extends RefCounted
## The quarters of a place while a storm goes through it. Rules in StreetWar. If you attack, each has a flag and a few guards; stand under the flag with nobody
## left to stop you and it is yours. If you defend, they send torches into one after another.
const HOLD := 5.0            # seconds under a flag to turn it
const BURN := 13.0           # seconds a party needs with nobody in its way
const EVERY := 30.0
var f: Node3D
var L: LiveBattle
var town: Town
var at := {}                 # use: {ward, pos, r, men: [], p, node, smoke: [], party: a party is on its way or there}
var _wave := 8.0

func _init(field: Node3D) -> void: f = field
func tick(dt: float) -> void:
	if f.live == null or L != f.live:
		if L != null: clear()
		L = f.live
		return
	if L.ended or not L.my_side in [0, 1] or not StreetWar.on(f.world, L.b): return
	if at.is_empty(): _begin()
	for use in at: _contest(use, dt)
	if L.my_side == 1: _torches(dt)

func clear() -> void:
	for q in at.values():
		for a in q.men: if is_instance_valid(a) and not a.dead: f.remove(a)
		for n in q.smoke + [q.node]: if is_instance_valid(n): n.queue_free()
	at.clear()
	town = null
	_wave = 8.0

func _begin() -> void:
	town = f.towns[L.b.sid]
	var list: Array = town.plan.wards.filter(func(w): return w.use != "citadel") # the citadel is what the square is for
	var wards := StreetWar.lay(f.world, L.b, list.map(func(w): return w.use))
	for w in list:
		var c: Vector2 = town.stand(w.c - w.dir * w.r * 0.35)
		var p: Vector3 = town._org + Vector3(c.x, 0, c.y)
		p.y = f.ground(p.x, p.z)
		at[w.use] = {"ward": w, "pos": p, "r": maxf(w.r, 8.0), "men": [], "p": 0.0, "node": null, "smoke": [], "party": false}
		if L.my_side == 0 and wards[w.use].by == 1: for i in StreetWar.guards(f.world, L.b, w.use): _man(at[w.use], 1, p + Vector3(cos(i * 1.9), 0, sin(i * 1.9)) * 3.4)
		if wards[w.use].burnt: _burn(at[w.use])
		_flag(w.use)
	if at.is_empty(): return
	var ours: Array = at.keys().filter(func(u): return wards[u].by == 0)
	if L.my_side == 1: G.say("They are over the wall. Somebody has to keep the torches out of the streets", Color.ORANGE)
	elif ours.is_empty(): G.say("The streets are held against you, quarter by quarter. Every one you take loosens their hold on the square", Color.KHAKI)
	else: G.say("There are lamps in every window of %s. They said they would not stand in your way, and they are not" % G._and(ours.map(func(u): return at[u].ward.name)), Color.LIGHT_GREEN)

func _man(q: Dictionary, s: int, p: Vector3) -> void:
	var u: Actor = f.spawn(f.army_troop(L.nat(s)), L.nat(s), p, L._power(L.nat(s)))
	u.dmg *= 0.75
	u.max_hp *= 1.35
	u.hp = u.max_hp
	u.in_battle = true
	u.objective_guard = true
	u.aggro = 17.0
	u.post = f.resolve(q.pos + (p - q.pos).limit_length(4.0), 0.5)
	q.men.append(u)

func _flag(use: String) -> void:
	var q: Dictionary = at[use]
	if is_instance_valid(q.node): q.node.queue_free()
	var side: int = L.b.wards[use].by
	var col: Color = f.world.nation(L.nat(side)).color
	q.node = Node3D.new()
	f.outdoors.add_child(q.node)
	q.node.position = q.pos
	var m := MB.new()
	m.cyl(Vector3.ZERO, 0.07, 0.05, 5.2, Models.WOOD, 6)
	Dressing.flag(m, Vector3.UP * 5.1, Vector3.RIGHT, 1.7, 1.0, col, col.lightened(0.6), true)
	q.node.add_child(m.node())
	var l := Label3D.new()
	l.text = "%s\n%s" % [q.ward.name, "ours" if side == L.my_side else "theirs"]
	l.position.y = 6.3
	l.font_size = 40
	l.outline_size = 10
	l.pixel_size = 0.011
	l.visibility_range_begin = 7.0 # you know where you are standing
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color.LIGHT_GREEN if side == L.my_side else Color.SALMON
	q.node.add_child(l)

func _burn(q: Dictionary) -> void:
	if not q.smoke.is_empty() or town.houses.is_empty(): return
	var h: Array = town.houses.reduce(func(a, b): return a if Vector2(a[0].x, a[0].z).distance_squared_to(q.ward.c) < Vector2(b[0].x, b[0].z).distance_squared_to(q.ward.c) else b)
	q.smoke = f.ambience.blaze(town, h[0] + Vector3.UP * (h[1].y + 0.5), 0.9)

func _contest(use: String, dt: float) -> void:
	var q: Dictionary = at[use]
	for a in q.men.duplicate():
		if is_instance_valid(a) and not a.dead: continue
		q.men.erase(a)
		L._lose_men(1 - L.my_side, L.scales[1 - L.my_side])
	var foes := 0
	for a in q.men: if a.position.distance_to(q.pos) < q.r + 2.0: foes += 1
	var mine := 0
	if not f.player.dead and f.player.position.distance_to(q.pos) < q.r: mine += 1
	for a in f.actors: if not a.dead and a.leader == f.player and a.position.distance_to(q.pos) < q.r: mine += 1
	var by: int = L.b.wards[use].by
	if q.party and q.men.is_empty(): # nobody left to hold a torch
		q.party = false
		q.p = 0.0
		if by == L.my_side and f.player.position.distance_to(q.pos) < 45.0:
			L.b.wards[use].you = true
			G.hero.gain("command", 10.0, f.world)
			G.say("%s is still standing. Somebody throws you an apple" % q.ward.name, Color.LIGHT_GREEN)
	if by != L.my_side: q.p = clampf(q.p + (dt / HOLD if mine > 0 and foes == 0 else -dt / HOLD), 0.0, 1.0)
	else: q.p = clampf(q.p + (dt / BURN if foes > 0 and mine == 0 else -dt / BURN), 0.0, 1.0)
	if q.p < 1.0: return
	q.p = 0.0
	var you: bool = by != L.my_side
	StreetWar.turn(L.b, use, L.my_side if you else 1 - L.my_side, you, not you)
	_flag(use)
	if you:
		G.hero.gain("command", 14.0, f.world)
		Sfx.play("command")
		var n: int = at.keys().filter(func(u): return L.b.wards[u].by == L.my_side).size()
		G.say("%s is yours. %s  ·  %d of %d" % [q.ward.name, "Doors open, one at a time" if L.my_side == 0 else "It is still burning, but only the roofs", n, at.size()], Color.LIGHT_GREEN)
	else:
		_burn(q)
		G.say("%s is burning" % q.ward.name, Color.TOMATO)

func _torches(dt: float) -> void: # one quarter after another, and never more than two at a time
	_wave -= dt
	if _wave > 0.0: return
	_wave = EVERY
	var free: Array = at.keys().filter(func(u): return L.b.wards[u].by == 1 and not at[u].party and not L.b.wards[u].you)
	if free.is_empty() or at.values().filter(func(q): return q.party).size() > 1: return
	var gate: Vector3 = L._gate - L._approach * 9.0
	free.sort_custom(func(a, b): return at[a].pos.distance_to(gate) < at[b].pos.distance_to(gate))
	var q: Dictionary = at[free[0]]
	q.party = true
	for i in 3 + f.world.s.setts[L.b.sid].type: 
		_man(q, 0, gate + Vector3(cos(i * 1.7), 0, sin(i * 1.7)) * 2.5)
		if i % 2 == 0: f.ambience.flame(q.men.back(), Vector3(0.42, 1.95, -0.2), 0.7, false)
	G.say("Torches are going into %s" % q.ward.name, Color.ORANGE)

func over(atk_won: bool) -> void: # the storm has ended, one way or the other
	if at.is_empty() or L == null: return
	var me := L.my_side
	var names := {}
	for use in at: names[use] = at[use].ward.name
	var r := StreetWar.after(f.world, L.b, atk_won, me)
	if not r.saved.is_empty(): G.say("%s will not forget who came down %s street" % [G._and(r.saved.map(func(u): return names[u])), "its" if r.saved.size() == 1 else "their"], Color.LIGHT_GREEN)
	if not r.lost.is_empty(): G.say(("Nobody was in %s to say no, and the soldiers did as soldiers do" if me == 0 else "%s will have to be built again") % G._and(r.lost.map(func(u): return names[u])), Color.SALMON)
	clear()

func status() -> String:
	return "" if at.is_empty() or L == null else "Quarters: %d of %d are ours" % [at.keys().filter(func(u): return L.b.wards[u].by == L.my_side).size(), at.size()]
func marks() -> Array:
	var out := []
	if L == null: return out
	for use in at:
		var ours: bool = L.b.wards[use].by == L.my_side
		if ours and not at[use].party: continue
		out.append({"pos": f.flat(at[use].pos), "name": at[use].ward.name + (": torches" if ours else ""), "col": Color.ORANGE if ours else Color.SALMON})
	return out
