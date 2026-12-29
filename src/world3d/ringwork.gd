class_name RingWork extends RefCounted
## Being inside a town with the enemy round it: the quartermaster by the hall who wants an answer, bowls of water along the wall when somebody is digging
## under it, and climbers at the gate on other nights. What it all does to the siege is in Ring.
const BOWLS := [0.2, 0.4, 0.6, 0.8]
const OWNER := -7400000
var f: Node3D
var cw: CityWork
var town: Town
var who: Actor               # the quartermaster
var job := {}                # {kind: "dig" or "climb", t, foes, ours, left, bar, at, wrong, bowls: [{q, water, node, heard}]}
var _t := 0.0
var _clock := 0.0
func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork

func on() -> bool: return is_instance_valid(town) and town == cw.town and Ring.open(f.world, town.t)
func tick(dt: float) -> void:
	_clock += dt
	if not job.is_empty(): _press(dt)
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	if cw.town != town:
		_stop()
		_drop()
		town = cw.town
	if not on():
		_stop()
		return _drop()
	if Ring.now(f.world, town.t).is_empty(): _drop()
	elif not is_instance_valid(who) or who.dead:
		var d := town.plan.hall_dir()
		who = cw._somebody(cw._open(town.plan.seats.hall.pos + d * 9.0 + d.orthogonal() * 2.6), 811 + town.t.id, Color("#54503f"), 1.02, false)
		who.title = "Quartermaster"
		who.rotation.y = atan2(-d.x, -d.y)
	if job.is_empty() and cw.job.is_empty() and f.wartable.fight.is_empty() and cw._me().length() < town.plan.rad:
		match Ring.night(f.world, town.t):
			"dig": _dig()
			"climb": _climb()

func _drop() -> void:
	if is_instance_valid(who) and not who.dead: f.remove(who)
	who = null
func _stop() -> void: # nobody won and nobody lost: the siege is over, or you are not there
	if job.is_empty(): return
	for u in job.foes + job.ours: if is_instance_valid(u) and not u.dead: f.remove(u)
	for b in job.bowls: if is_instance_valid(b.node): b.node.queue_free()
	if is_instance_valid(job.get("sign")): job.sign.queue_free()
	job = {}

func spots() -> Array:
	var out := []
	if not on(): return out
	if is_instance_valid(who) and not who.dead: out.append({"pos": who.position, "r": 3.4, "label": "Hear what they need to know", "do": hear})
	if job.get("kind", "") == "dig" and job.foes.is_empty(): for b in job.bowls:
		out.append({"pos": cw.at(b.q), "r": 2.4, "label": "Dig here" if b.heard else "Kneel by the bowl", "do": (dig if b.heard else listen).bind(b)})
	return out

# ---------------------------------------------------------------- questions
func hear() -> void:
	var t: Dictionary = town.t
	var q := Ring.now(f.world, t)
	if q.is_empty(): return
	G.ui.open_deeds(q.head, func() -> String: return q.text, func() -> Array:
		var out := []
		for i in q.say.size():
			var a: Array = q.say[i]
			var cost: int = -a[2].get("gold", 0)
			out.append({"text": "\"%s\"" % a[0], "note": Ring.does(a).capitalize().left(1) + Ring.does(a).substr(1), "block": "You have not got %d gold" % cost if G.hero.h.gold < cost else "", "do": reply.bind(i)})
		return out)
func reply(i: int) -> void:
	var t: Dictionary = town.t
	if Ring.now(f.world, t).is_empty(): return
	var r := Ring.answer(f.world, t, i)
	G.ui.close()
	if r.gold < 0: G.pay(-r.gold)
	if r.honour != 0.0: G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + r.honour
	Seats.mark(f.world, "guard", t.id, "you were there when they had to choose")
	G.did("speak", "ring%d" % t.id)
	G.say("%s +%d influence" % [r.said, G.gain_influence(5.0)], Color.WHEAT)
	_drop()
	if r.hours > 0.0: G.pass_time(r.hours)

# ---------------------------------------------------------------- under the wall
func _along(s: float, off: float) -> Vector2: # a place inside the stretch of wall that faces the camp
	return town.plan.axis(town.t.siege.front).rotated(s * PI / 2) * (town.plan.rad - off)
func _begin(kind: String) -> void:
	Ring.begun(f.world, town.t)
	job = {"kind": kind, "t": town.t, "foes": [], "ours": [], "left": 260.0 if kind == "dig" else 150.0, "bar": 0.0, "wrong": 0, "rest": 3 + mini(G.hero.h.level / 5, 5), "bowls": []}

func _dig() -> void:
	_begin("dig")
	var real := Ring.where(f.world, town.t)
	for s in BOWLS:
		var q := cw._open(_along(s, 9.0))
		var b := MB.new()
		var clay := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
		clay.cyl(Vector3.ZERO, 0.3, 0.46, 0.2, Color("#8a5a3c"), 12)
		var n := Node3D.new()
		town.add_child(n)
		n.position = Vector3(q.x, 0.02, q.y)
		var m := MeshInstance3D.new()
		m.mesh = b.mesh()
		n.add_child(m)
		var water := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.4
		disc.bottom_radius = 0.4
		disc.height = 0.02
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#6f93a8")
		mat.roughness = 0.08
		mat.metallic = 0.4
		disc.material = mat
		water.mesh = disc
		water.position.y = 0.17
		n.add_child(water)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#ffc777")
		lamp.omni_range = 6.0
		lamp.light_energy = 1.3
		lamp.position = Vector3(0.7, 1.1, 0.2)
		n.add_child(lamp)
		job.bowls.append({"q": q, "s": s, "far": absf(s - real), "water": water, "node": n, "heard": false})
	Sfx.play("command")
	G.say("The watch has set bowls of water along the wall that faces the camp. Somebody is digging under it. Find the bowl that shakes most", Color.ORANGE)

func call_out() -> void: # you asked to stand a night on the wall, and there is something to hear
	var h := fmod(f.world.s.hour, 24.0)
	if h > 4.0 and h < 21.5: G.pass_time(21.75 - h)
	if on() and job.is_empty() and Ring.under(town.t): _dig()

func listen(b: Dictionary) -> void:
	b.heard = true
	var best: bool = job.bowls.all(func(o): return o.far >= b.far)
	G.say("The water jumps. You can feel it in your knees" if best and b.far < 0.07 else "It shivers, all the time" if b.far < 0.16 else "A ring runs across it, now and then" if b.far < 0.34 else "Nothing. It is a bowl of water", Color.WHEAT)
	b["sign"] = cw._sign("jumping" if best and b.far < 0.07 else "shivering" if b.far < 0.16 else "a ring, now and then" if b.far < 0.34 else "still", b.q, 1.6)

func dig(b: Dictionary) -> void:
	if job.bowls.any(func(o): return o.far < b.far):
		job.wrong += 1
		b.heard = false
		G.pass_time(0.5)
		if job.is_empty(): return
		if job.wrong >= 2: return _over(false)
		return G.say("Earth, and more earth. They are somewhere else along the wall. You have lost half an hour", Color.SALMON)
	job["at"] = b.q
	job.ours = f.wartable._somebodies(3, G.nation(), ["militia", "spearman"], b.q, 3.5, f.foe_power())
	job.foes = f.wartable._somebodies(5 + mini(G.hero.h.level / 5, 4), Siege.leader(Siege.crew(f.world, town.t)).nation, ["militia", "spearman", "militia"], b.q, 2.4, f.foe_power())
	job.left = 120.0
	Sfx.play("command")
	G.say("The ground gives way, and there are people in it with picks!", Color.ORANGE)

# ---------------------------------------------------------------- over the wall
func _climb() -> void:
	var lead := Siege.leader(Siege.crew(f.world, town.t))
	if lead.is_empty(): return
	_begin("climb")
	var a := town.plan.axis(town.t.siege.front)
	job["at"] = cw._open(a * (town.plan.rad - 9.0))
	job.foes = f.wartable._somebodies(6 + mini(G.hero.h.level / 4, 5), lead.nation, ["militia", "spearman", "archer"], job.at, 3.0, f.foe_power())
	for u in job.foes: u.aggro = 14.0 # they have something else to do
	job.ours = f.wartable._somebodies(3, G.nation(), ["militia"], job.at - a * 9.0, 2.5, f.foe_power())
	job["sign"] = cw._sign("", job.at, 5.0)
	Sfx.play("command")
	G.say("Bells! They are over the wall in the dark, and they are at the bar of the gate. Run!", Color.ORANGE)

func _press(dt: float) -> void:
	if f.player.dead: return _over(false)
	if not on(): return _stop()
	for b in job.bowls: if is_instance_valid(b.water): # the nearer they are, the more it shakes
		var much := clampf(1.0 - b.far * 2.4, 0.0, 1.0)
		b.water.position.y = 0.17 + sin(_clock * 31.0) * 0.025 * much * much
		b.water.rotation.x = sin(_clock * 23.0) * 0.09 * much * much
	job.left -= dt
	if job.left <= 0.0: return _over(false)
	if job.kind == "dig" and job.foes.is_empty(): return
	var up: Array = job.foes.filter(func(u): return is_instance_valid(u) and not u.dead)
	if up.is_empty():
		if job.rest == 0: return _over(true)
		var lead := Siege.leader(Siege.crew(f.world, town.t))
		if lead.is_empty(): return _over(true)
		job.foes = f.wartable._somebodies(job.rest, lead.nation, ["t_" + lead.get("captain", {}).get("theme", "blade"), "spearman", "militia"], job.at, 3.5, f.foe_power())
		job.rest = 0
		Sfx.play("command")
		return G.say("Those were the diggers. The ones behind them have brought swords" if job.kind == "dig" else "Another ladder, and better armour. They want that gate", Color.ORANGE)
	if job.kind != "climb": return
	var free := up.filter(func(u): return u.position.distance_to(cw.at(job.at)) < 9.0).size()
	job.bar = minf(job.bar + dt / 75.0 * clampf(free / 4.0, 0.0, 1.4), 1.0)
	if is_instance_valid(job.sign): job.sign.text = "the bar: %d%% off" % (job.bar * 100)
	if job.bar >= 1.0: _over(false)

func _over(won: bool) -> void:
	var kind: String = job.kind
	var t: Dictionary = job.t
	_stop()
	cw_signs_clear()
	if kind == "dig":
		Ring.dug(f.world, t, won)
		if won: G.say("Pitch, straw and a torch. The tunnel roars like a chimney, and then it is not there. +%d influence" % G.gain_influence(12.0), Color.GOLD)
		else: G.say("The water goes on shaking until morning, and then it stops. That is worse", Color.SALMON)
	else:
		Ring.climbed(f.world, t, won)
		if won: G.say("The bar goes back, and stays there. +%d influence" % G.gain_influence(10.0), Color.GOLD)
		else: G.say("The bar comes down and they break the hinges. The gate can be pushed open by anybody now", Color.SALMON)
	if won:
		Seats.mark(f.world, "guard", t.id, "you broke into the tunnel under its wall" if kind == "dig" else "you kept its gate shut in the dark")
		G.did("works", "ring%d" % t.id)
	G.ui.map_dirty = true
func cw_signs_clear() -> void: # the ones by the bowls belong to nobody else: no errand runs while a night does
	if not cw.job.is_empty(): return
	for n in cw._signs: if is_instance_valid(n): n.queue_free()
	cw._signs.clear()
