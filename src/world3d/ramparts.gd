class_name Ramparts extends Node3D
## The part of a town's defences that a siege changes: gates that shut and break, a stretch of wall in each quarter that can
## come down, ward-lanterns, and whatever the besiegers have pushed up against it all. What stands is decided by Siege's `fort`
## and `siege` records; this only shows it and tells the field where people can pass.
const BREACH := 0.35          # a wall or gate weaker than this lets people through
static var _next_owner := -100000
var town: Town
var f: Node3D
var t: Dictionary
var h := 3.4
var n := 28
var seg := 8.0
var doors: Array = []         # per gate: {pos, dir, node, owner, shut, ajar}
var spans: Array = []         # per quarter: {pos, dir, whole, rubble, owner, down}
var lamps: Array = []         # per quarter: {pos, node, glow, lit, next}
var gear := {}                # siege work -> node
var ladders: Array = []       # {foot, top, inside}
var _t := 0.0
var _blazes: Array = []       # what burns inside while they throw stones and storm the wall
var _news := 0.0

static func breakable(i: int, count: int) -> bool: # the three pieces in the middle of each quarter
	return absi(i % (count / 4) - count / 8) <= 1

func build(owner_: Town, count: int, height: float, length: float, piece: Callable) -> void:
	town = owner_
	f = town.f
	t = town.t
	n = count
	h = height
	seg = length
	Siege.fort(f.world, t)
	for q in 4:
		var gate: Vector3 = town.gates[q] - town._org
		var out := gate.slide(Vector3.UP).normalized()
		doors.append({"pos": gate, "dir": out, "node": _door(gate, out), "owner": _own(), "shut": false, "ajar": 0.0})
		var mid := q * (n / 4) + n / 8
		var whole := MB.new()
		for i in range(mid - 1, mid + 2): piece.call(whole, i)
		var a: float = mid * TAU / n + t.id
		var dir := Vector3(cos(a), 0, sin(a))
		var node := whole.node()
		add_child(node)
		spans.append({"pos": dir * town.wall_r, "dir": dir, "whole": node, "rubble": null, "owner": _own(), "down": false, "mid": mid})
		_raise(spans[q])
		lamps.append(_lamp(dir, q))
	refresh(true)

static func _own() -> int:
	_next_owner -= 1
	return _next_owner

func _exit_tree() -> void:
	if not is_instance_valid(f): return
	for q in doors + spans: f.clear_obstacles(q.owner)

func _solid(owner_: int, p: Vector3, hx: float, dir: Vector3) -> void: # a stretch of wall across `dir`
	var o := town._org
	f.add_obstacle([o.x + p.x, o.z + p.z, hx, 0.6, -dir.z, dir.x, h, owner_])

func _raise(s: Dictionary) -> void:
	for i in range(s.mid - 1, s.mid + 2):
		var a: float = i * TAU / n + t.id
		var dir := Vector3(cos(a), 0, sin(a))
		_solid(s.owner, dir * town.wall_r, seg / 2 + 0.2, dir)

func _door(p: Vector3, out: Vector3) -> Node3D:
	var b := MB.new()
	var turn := Vector3(0, atan2(out.x, out.z), 0)
	var bs := Basis.from_euler(turn)
	for i in 5: b.box(p + bs * Vector3((i - 2) * seg * 0.2, h * 0.42, 0), Vector3(seg * 0.19, h * 0.95, 0.35), Models.WOOD.darkened(0.12 * (i % 2)), turn)
	for y in [0.22, 0.62]: b.box(p + bs * Vector3(0, h * y, 0.22), Vector3(seg * 0.96, 0.28, 0.14), Models.STEEL.darkened(0.4), turn)
	var node := b.node()
	node.visible = false
	add_child(node)
	return node

func _lamp(dir: Vector3, q: int) -> Dictionary:
	var p := dir * (town.wall_r - 0.4) + Vector3(0, h, 0)
	var b := MB.new()
	b.cyl(p, 0.12, 0.09, 2.6, Models.WOOD, 5).box(p + Vector3(0, 2.6, 0), Vector3(0.8, 0.1, 0.8), Models.STEEL.darkened(0.4))
	b.cyl(p + Vector3(0, 2.65, 0) + dir * -0.5, 0.03, 0.03, -h - 1.4, Models.WOOD, 3) # the chain it is lowered by
	var node := b.node()
	add_child(node)
	var col: Color = DB.COLORS.get(t.theme, Color.GOLD)
	var glow := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.36
	ball.height = 0.9
	ball.radial_segments = 6
	ball.rings = 3
	glow.mesh = ball
	glow.material_override = f.glow(col.lightened(0.3))
	glow.position = p + Vector3(0, 3.15, 0)
	glow.visibility_range_end = 420.0
	add_child(glow)
	return {"pos": glow.position, "foot": dir * (town.wall_r - 1.8), "node": node, "glow": glow, "lit": true, "next": randf_range(2.0, 6.0), "q": q}

func quarter(p: Vector3) -> int: # the wards, like the walls, run from one gate to the next
	var a := atan2(p.z - town._org.z, p.x - town._org.x) - fmod(t.id, TAU)
	return int(fposmod(a, TAU) / (PI / 2)) % 4

func besieged() -> bool: return t.has("siege") or f.world.staged(f.world.battle(t.battle))

## Brings what is seen and what is solid into line with the record.
func refresh(at_once := false) -> void:
	var fort: Dictionary = t.fort
	var b: Dictionary = f.world.battle(t.battle)
	var held: bool = besieged()
	for q in 4:
		var s: Dictionary = spans[q]
		var down: bool = fort.walls[q] <= BREACH
		if down != s.down:
			s.down = down
			s.whole.visible = not down
			if down:
				f.clear_obstacles(s.owner)
				if s.rubble == null: s.rubble = _rubble(s)
				if not at_once:
					f.soundscape.call_out("wall_fall", town._org + s.pos, 1.35, 150.0)
					for i in 4: f.fx_ball(town._org + s.pos + Vector3(randf_range(-6, 6), 1.5, randf_range(-6, 6)), 3.0, Color(0.6, 0.57, 0.5))
			else: _raise(s)
			if s.rubble: s.rubble.visible = down
		var d: Dictionary = doors[q]
		var sallied: bool = not b.is_empty() and f.world.staged(b) and b.get("phase", 0) == 0 and q == t.get("siege", {}).get("front", -1) # they hold the outworks: the gate behind them stays open
		var shut: bool = held and fort.gates[q] > BREACH and not sallied and d.ajar <= 0.0
		if not at_once and d.shut and fort.gates[q] <= BREACH:
			f.soundscape.call_out("gate_break", town._org + d.pos, 1.3, 125.0)
		if shut != d.shut:
			d.shut = shut
			d.node.visible = shut
			if shut: _solid(d.owner, d.pos, seg * 0.5 + 0.2, d.dir)
			else: f.clear_obstacles(d.owner)
		var lit: bool = fort.lanterns[q] > 0.05
		if lit != lamps[q].lit:
			lamps[q].lit = lit
			lamps[q].glow.visible = lit
	_gear()
	_burn(b, held)

func _rubble(s: Dictionary) -> Node3D:
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = t.id * 7 + s.mid
	var across := Vector3(-s.dir.z, 0, s.dir.x)
	for i in 26:
		var p: Vector3 = s.pos + across * r.randf_range(-1.5, 1.5) * seg + s.dir * r.randf_range(-2.4, 3.6)
		b.box(p + Vector3(0, r.randf_range(-0.1, 0.35), 0), Vector3(r.randf_range(0.5, 1.6), r.randf_range(0.4, 1.0), r.randf_range(0.5, 1.4)), Color(0.55, 0.53, 0.49).darkened(r.randf() * 0.25), Vector3(r.randf(), r.randf() * 3.0, r.randf()))
	var node := b.node()
	add_child(node)
	return node

func _theirs() -> Color: # the colour of whoever is outside
	for a in f.world.s.armies: if a.target == t.id and a.nation != t.owner: return f.world.nation(a.nation).color
	return Dressing.WOOD

func _burn(b: Dictionary, held: bool) -> void:
	var want := 0
	if held and t.get("siege", {}).get("works", {}).get("engines", 0.0) >= 1.0: want = 2
	if held and not b.is_empty() and f.world.staged(b): want += 1 + mini(b.get("phase", 0), 3)
	want = mini(want, town.houses.size() / 3)
	while _blazes.size() > want: for x in _blazes.pop_back(): x.queue_free()
	while _blazes.size() < want:
		var q: Array = town.houses[(t.id * 7 + _blazes.size() * 5) % town.houses.size()]
		_blazes.append(f.ambience.blaze(town, q[0] + Vector3.UP * (q[1].y + 0.5), 0.8 + 0.1 * (_blazes.size() % 3)))

## Ladders, a tower, a ram and stone throwers stand where they would be used.
func _gear() -> void:
	var works: Dictionary = t.get("siege", {}).get("works", {})
	var front: int = t.get("siege", {}).get("front", 0)
	for k in gear.keys():
		if works.get(k, 0.0) < 1.0:
			gear[k].queue_free()
			gear.erase(k)
	ladders = ladders.filter(func(l): return gear.has(l.kind))
	for k in ["ladders", "ram", "engines", "tower"]:
		if works.get(k, 0.0) < 1.0 or gear.has(k): continue
		var b := MB.new()
		var d: Dictionary = doors[front]
		var side := Vector3(-d.dir.z, 0, d.dir.x)
		match k:
			"ladders", "tower":
				for i in ([-1, 1] if k == "ladders" else [2]):
					var a: float = (front * (n / 4) + i * 1.6) * TAU / n + t.id
					var dir := Vector3(cos(a), 0, sin(a))
					var wall: Vector3 = dir * town.wall_r
					var foot := wall + dir * (h * 0.45 + 0.6 if k == "ladders" else 2.6)
					var yaw := atan2(dir.x, dir.z)
					if k == "ladders":
						var lean := Basis.from_euler(Vector3(-0.38, yaw, 0))
						for sx in [-0.45, 0.45]: b.box(foot + lean * Vector3(sx, h * 0.55, 0), Vector3(0.12, h * 1.16, 0.12), Models.WOOD, lean.get_euler())
						for y in int(h * 2.2): b.box(foot + lean * Vector3(0, y * 0.5 + 0.3, 0), Vector3(0.95, 0.09, 0.09), Models.WOOD.lightened(0.1), lean.get_euler())
					else:
						Sites.belfry(b, foot, yaw, h, _theirs())
					ladders.append({"kind": k, "foot": foot + dir * 0.6, "top": wall + Vector3(0, h + 0.3, 0), "inside": wall - dir * 2.2})
			"ram":
				var at_: Vector3 = d.pos + d.dir * 7.0
				Sites.ram(b, at_, atan2(d.dir.x, d.dir.z))
			"engines":
				for i in 2:
					var at_: Vector3 = d.dir * (town.wall_r + 52.0) + side * (i * 14.0 + 8.0)
					at_.y = f.ground(town._org.x + at_.x, town._org.z + at_.z) - town._org.y
					Sites.thrower(b, at_, atan2(d.dir.x, d.dir.z))
				var foot := func(out_: float, along: float) -> Vector3:
					var q: Vector3 = d.dir * (town.wall_r + out_) + side * along
					q.y = f.ground(town._org.x + q.x, town._org.z + q.z) - town._org.y
					return q
				var face := atan2(-d.dir.x, -d.dir.z)
				for i in 4: Sites.mantlet(b, foot.call(34.0 + (i % 2) * 3.0, 9.0 + i * 5.5), face + (i % 3 - 1) * 0.12)
				for i in 9: Sites.gabion(b, foot.call(46.5 + 0.2 * (i % 2), 6.5 + i * 1.15 + (4.5 if i > 4 else 0.0)), 1.0 + 0.08 * (i % 3))
				for i in 2: Sites.stakes(b, foot.call(43.5, 5.0 + i * 13.0), foot.call(43.5, 14.0 + i * 13.0), -d.dir)
				for i in 12: b.ball(foot.call(53.5 + (i % 3) * 0.75, 14.0 + (i / 3) * 0.72) + Vector3.UP * (0.3 + 0.12 * (i % 2)), 0.36, Color("#8b867a").darkened(0.07 * (i % 3)), 0.9, 6) # stones to throw
		var node := b.node()
		add_child(node)
		gear[k] = node

## Places where somebody of this side can get through the wall: [scene position on the line of the wall, extra trouble].
func ways(side: int) -> Array:
	var out := []
	for d in doors: if not d.shut: out.append([town._org + d.pos, 0.0])
	for s in spans: if s.down: out.append([town._org + s.pos, 4.0])
	if out.is_empty(): for d in doors: out.append([town._org + d.pos, 0.0])
	if side >= 0 and side != Actor.MONSTER and f.world.at_war(side, t.owner):
		for l in ladders: out.append([town._org + l.foot, 9.0])
	return out

func ladder_near(p: Vector3) -> Dictionary: # the foot of a ladder within a step
	for l in ladders: if Vector2(p.x - town._org.x - l.foot.x, p.z - town._org.z - l.foot.z).length() < 1.5: return l
	return {}

func _process(dt: float) -> void:
	_t -= dt
	_news -= dt
	for d in doors: d.ajar = maxf(d.ajar - dt, 0.0)
	var live: LiveBattle = f.live if f.live and f.live.b.sid == t.id else null
	if _t <= 0.0:
		_t = 0.25
		if town.position.distance_squared_to(f.player.position) < 250000.0:
			if besieged(): _gates(live)
			refresh()
	if live and live.staged(): for l in lamps: if l.lit: _strike(l, dt, live)

func _gates(live: LiveBattle) -> void:
	var p: Player = f.player
	for q in 4:
		var d: Dictionary = doors[q]
		if not d.shut: continue
		var here: Vector3 = town._org + d.pos
		var foes := 0
		if live and live.staged():
			for u in live.units[0]: if u.position.distance_squared_to(here) < 90.0 and not u.dead: foes += 1
			if not p.dead and live.my_side == 0 and p.position.distance_squared_to(here) < 60.0: foes += 4
			if foes > 0 and live.b.get("phase", 0) == 1:
				var hard := foes * 0.0016 * (3.0 if gear.has("ram") and q == t.siege.front else 1.0) * (1.6 if t.fort.flaw == "hinge" else 1.0)
				t.fort.gates[q] = maxf(t.fort.gates[q] - hard, 0.0)
				if t.fort.gates[q] <= BREACH:
					t.fort.gates[q] = 0.0
					G.say("The gate of %s gives way!" % t.name, Color.ORANGE)
				elif Time.get_ticks_msec() >= d.get("next_blow", 0):
					var ram: bool = gear.has("ram") and q == t.siege.front
					d.next_blow = Time.get_ticks_msec() + (1550 if ram else 950)
					f.soundscape.call_out("gate_hit", here, 1.2 if ram else 0.65, 95.0)
		elif not f.world.at_war(p.side, t.owner) and p.position.distance_squared_to(here) < 50.0: # the watch knows you
			if not f.actors.any(func(a): return not a.dead and not a.calm and a.side >= 0 and f.foes(a.side, t.owner) and a.position.distance_squared_to(here) < 500.0): d.ajar = 5.0

## A lit lantern strikes at whoever comes near the wall below it.
func _strike(l: Dictionary, dt: float, live: LiveBattle) -> void:
	l.next -= dt
	if l.next > 0.0: return
	l.next = randf_range(4.5, 7.5)
	var from: Vector3 = town._org + l.pos
	var best: Actor = null
	var bd := 26.0
	for a in f.near(from, bd):
		if a.dead or a.calm or not f.foes(a.side, t.owner) or a.is_player and a.veil > 0.0: continue
		var dd: float = a.position.distance_to(from)
		if dd < bd:
			bd = dd
			best = a
	if best == null: return
	f.fx_beam(from, best.chest(), DB.COLORS.get(t.theme, Color.GOLD))
	f.hit(null, best, 20.0 * live._power(t.owner) * (0.6 if best.is_player else 1.0), t.theme if t.theme in DB.MAGIC else "faith")

## Something flew from a to b. If a lantern was in the way it suffers for it.
func struck(a: Vector3, b: Vector3, by: Actor) -> bool:
	if by == null or not f.foes(by.side, t.owner): return false
	for l in lamps:
		if not l.lit: continue
		var p: Vector3 = town._org + l.pos
		if Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) > 0.75: continue
		douse(l.q, 0.5 if by.is_player else 0.2, by)
		return true
	return false

func douse(q: int, much: float, by: Actor) -> void:
	Siege.quench(f.world, t, q, much)
	f.fx_ball(town._org + lamps[q].pos, 1.6, DB.COLORS.get(t.theme, Color.GOLD))
	f.sound("clang", town._org + lamps[q].pos)
	if t.fort.lanterns[q] <= 0.05:
		if by and (by.is_player or by.leader == f.player):
			G.say("The ward-lantern goes out. Nothing shields this side of %s from magic now." % t.name, Color.LIGHT_GREEN)
			G.hero.gain("shadow", 30.0, G.world)
			G.gain_influence(3.0)
		refresh()

## How much of a hostile spell that covers ground gets through here: 1 with no ward.
func through(p: Vector3, skill: String) -> float:
	if Vector2(p.x - town._org.x, p.z - town._org.z).length() > town.wall_r + 5.0: return 1.0
	return lerpf(1.0, 0.12 if skill == t.theme else 0.22, t.fort.lanterns[quarter(p)])
