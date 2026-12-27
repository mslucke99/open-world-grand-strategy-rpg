class_name Hope extends RefCounted
## The forlorn hope: a few volunteers sent at one thing that matters. Yours, or theirs.
## Each job is a place to reach and hold for a while; what it does is written into the battle and the town, not into a score.
const JOBS := {
	"winch": {"name": "Open the gate winch", "gain": "the whole army comes in", "hold": 9.0, "side": 0},
	"breach": {"name": "Hold the ground until the next wave", "gain": "the assault does not stall", "hold": 26.0, "side": -1},
	"lantern": {"name": "Quiet the ward-lantern", "gain": "magic can reach that quarter", "hold": 5.0, "side": 0},
	"engines": {"name": "Burn their engines", "gain": "the assault loses its key", "hold": 7.0, "side": 1},
	"granary": {"name": "Fire the granary", "gain": "hunger does the rest within days", "hold": 9.0, "side": 0},
	"captain": {"name": "Take the captain", "gain": "their men waver at once, and a captain is worth a ransom", "hold": 0.0, "side": -1},
	"banner": {"name": "Seize the banner", "gain": "every one of them loses heart, and what the place gives them falters", "hold": 8.0, "side": -1},
	"wounded": {"name": "Bring out the wounded", "gain": "they live, and everyone sees it", "hold": 10.0, "side": -1}}
var L: LiveBattle
var s := 0                  # whose
var job := ""
var men: Array = []
var asked := 0              # how many set out
var pos := Vector3.INF
var held := 0.0
var mine := false
var over := ""              # "", "done" or "lost"
var post: Node3D
var _t := 0.0

static func open_to(L_: LiveBattle, side: int) -> Array: # the jobs that make sense at this moment
	if L_ == null or L_.ended or not L_.staged() or not side in [0, 1]: return []
	return JOBS.keys().filter(func(k): return JOBS[k].side in [-1, side] and place(L_, side, k) != Vector3.INF)

static func place(L_: LiveBattle, side: int, k: String) -> Vector3:
	var f: Node3D = L_.f
	var town: Town = f.towns.get(L_.b.sid)
	if town == null: return Vector3.INF
	var t: Dictionary = town.t
	var r := town.ramparts
	var q: int = t.get("siege", {}).get("front", 0)
	match k:
		"winch": return Vector3.INF if r == null or not r.doors[q].shut else f.at(f.flat(town._org + r.doors[q].pos - r.doors[q].dir * 4.5))
		"lantern":
			if r == null: return Vector3.INF
			var lamp: Dictionary = r.lamps[q] if r.lamps[q].lit else r.lamps[(q + 3) % 4]
			return f.at(f.flat(town._org + lamp.foot)) if lamp.lit else Vector3.INF
		"engines":
			if r == null: return Vector3.INF
			for g in ["engines", "ram", "tower"]:
				if not r.gear.has(g): continue
				var d: Dictionary = r.doors[q]
				return f.at(f.flat(town._org + d.dir * (town.wall_r + (52.0 if g == "engines" else 8.0))))
			return Vector3.INF
		"granary": return Vector3.INF if t.food < 12.0 else f.at(f.flat(L_.center - L_._approach.rotated(Vector3.UP, 0.7) * L_.r * 0.45))
		"captain":
			for o in L_.units[1 - side]: if not o.dead and not o.captain.is_empty(): return o.position
			return Vector3.INF
		"banner": return Vector3.INF if L_.fled_banner[1 - side] else f.at(f.flat(L_.center + (L_._approach * (L_.r + 46.0) if side == 1 else -L_._approach * L_.r * 0.2)))
		"wounded": return L_.worst[side] if L_.fell[side] >= 6 else Vector3.INF
	return L_.objective_pos

## Who answers when you call. Nerve, your Command, and what they have heard about the last hope you led.
static func volunteers(L_: LiveBattle, side: int) -> Array:
	var h: Hero = G.hero
	var rec: Dictionary = h.h.get("hopes", {"led": 0, "sent": 0, "home": 0})
	var name_: float = 1.0 if rec.led == 0 else clampf(0.35 + 1.1 * rec.home / maxf(rec.sent, 1.0), 0.0, 1.5)
	if rec.led >= 2 and rec.home < rec.sent * 0.12: return [] # they have heard
	var n := clampi(roundi((3.0 + h.lvl("command") / 11.0) * name_), 1, 12)
	var near: Array = L_.units[side].filter(func(u): return not u.dead and u.mood <= 1 and u.captain.is_empty() and u.leader == null and u.perch.is_empty() and u.position.distance_to(L_.f.player.position) < 45.0)
	near.sort_custom(func(a, b): return a.nerve > b.nerve)
	return near.slice(0, n)

func start(battle: LiveBattle, side: int, what: String, who: Array, yours: bool) -> void:
	L = battle
	s = side
	job = what
	men = who
	mine = yours
	asked = men.size()
	pos = place(L, s, job)
	for i in men.size():
		var u: Actor = men[i]
		u.hope = true
		u.objective_guard = false
		u.grit += 0.12
		u.target = null
		if mine:
			u.leader = L.f.player
			u.slot = 10 + i
			u.order = "with"
			u.empower_retinue()
		else: u.post = pos + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	post = Node3D.new()
	L.f.outdoors.add_child(post)
	post.position = pos
	var tag := Label3D.new()
	tag.text = JOBS[job].name if mine else "Their hope: " + JOBS[job].name.to_lower()
	tag.position.y = 5.0
	tag.font_size = 54
	tag.outline_size = 11
	tag.pixel_size = 0.02
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.modulate = Color.AQUAMARINE if mine else Color.ORANGE_RED
	post.add_child(tag)
	Sfx.play("command")

func alive() -> Array: return men.filter(func(u): return is_instance_valid(u) and not u.dead and u.mood < 4)

func tick(dt: float) -> void:
	if over != "": return
	_t += dt
	if job == "captain":
		var p := place(L, s, job)
		if p != Vector3.INF: pos = p
		elif L.fallen_captains[1 - s] > 0:
			finish(true)
			return
		else: # they left the field another way
			finish(false)
			return
		post.position = pos
	elif job == "winch" and place(L, s, job) == Vector3.INF: # somebody else has opened it
		finish(true)
		return
	var left := alive()
	if not mine:
		for u in left: if job == "captain": u.post = pos
	var here := 0
	for u in left: if u.position.distance_squared_to(pos) < 49.0: here += 1
	if mine and not L.f.player.dead and L.f.player.position.distance_to(pos) < 7.0: here += 2
	var against := 0
	for u in L.f.near(pos, 6.0): if not u.dead and not u.calm and u.mood < 3 and L.f.foes(u.side, L.nat(s)): against += 1
	if here > 0 and JOBS[job].hold > 0.0:
		if against <= here + 1: held += dt
	else: held = maxf(held - dt * 0.5, 0.0)
	if held >= JOBS[job].hold and JOBS[job].hold > 0.0: finish(true)
	elif left.is_empty() and (not mine or L.f.player.dead or asked > 0 and _t > 4.0 and here == 0) or _t > (150.0 if mine else 75.0): finish(false)

func finish(won: bool) -> void:
	if over != "": return
	over = "done" if won else "lost"
	if is_instance_valid(post): post.queue_free()
	var w := G.world
	var t: Dictionary = w.s.setts[L.b.sid]
	var foe := 1 - s
	if won:
		L.shock(s, pos, 90.0, 0.14)
		match job:
			"winch":
				t.fort.gates[t.siege.front] = 0.0
				L.push(0.45)
			"breach": L.push(0.3 if s == 0 else -0.4)
			"lantern":
				var r: Ramparts = L.f.towns[t.id].ramparts
				r.douse(t.siege.front if t.fort.lanterns[t.siege.front] > 0.05 else (t.siege.front + 3) % 4, 1.0, L.f.player if mine else null)
			"engines":
				for g in ["engines", "ram", "tower"]:
					if t.siege.works.get(g, 0.0) >= 1.0:
						t.siege.works[g] = 0.0
						break
				L.push(-0.35)
				L.shock(foe, pos, 60.0, -0.15)
			"granary":
				t.food = minf(t.food, 4.0)
				if t.has("siege"): t.siege.will = maxf(t.siege.will - 0.3, 0.0)
				L.shock(foe, pos, 120.0, -0.12)
			"banner":
				L.fled_banner[foe] = true
				L.shock(foe, pos, 200.0, -0.2)
				for u in L.units[foe]: u.dmg *= 0.92
			"wounded":
				L.add_men(s, 0.06)
				L.shock(s, pos, 200.0, 0.1)
		for i in 3: L.f.fx_ball(pos + Vector3(randf_range(-3, 3), 1.0, randf_range(-3, 3)), 2.0, Color.ORANGE if job in ["engines", "granary"] else Color.GOLD)
		L.f.sound("boom" if job in ["engines", "granary", "winch"] else "command", pos)
	elif mine: L.shock(s, pos, 120.0, -0.08)
	if mine:
		var rec: Dictionary = G.hero.h.get_or_add("hopes", {"led": 0, "sent": 0, "home": 0})
		rec.led += 1
		rec.sent += asked
		rec["won"] = rec.get("won", 0) + int(won)
		if won:
			var inf := G.gain_influence(10.0 + 3.0 * t.type)
			G.hero.gain("command", 45.0, w)
			G.say("The hope has done it: %s. +%d influence" % [JOBS[job].gain, inf], Color.GOLD)
			for m in G.hero.h.retinue:
				if Company.legend(m, "%s, at %s" % [JOBS[job].name.to_lower(), t.name]):
					G.say("They will tell stories about %s after today." % Company.full(m), Color.GOLD)
					break
		else: G.say("The hope has failed.", Color.TOMATO)
		w.log_event("hope", "A forlorn hope %s at %s: %s." % ["succeeds" if won else "fails", t.name, JOBS[job].name.to_lower()], {"sid": t.id, "led": G.hero.h.name, "won": won, "home": alive().size()})
	elif won: G.say("Their hope has done it: %s." % JOBS[job].name.to_lower(), Color.TOMATO)
	for u in men: # back into the line
		if not is_instance_valid(u) or u.dead: continue
		u.grit = maxf(u.grit - 0.12, 0.0)
		if not mine:
			u.hope = false
			L._assign_front(u, s)

## At the end of the battle: who came home. They have names from now on.
func roll_call() -> Array:
	var out := []
	for u in alive():
		if not is_instance_valid(u): continue
		var m := Company.sign_on(G.world, {"type": u.type, "name": G.world.person(), "hp": clampf(u.hp / u.max_hp, 0.2, 1.0), "seen": 2, "grade": 1, "hopes": 1,
			"nick": Company.NICKS[randi() % Company.NICKS.size()]}, L.b.sid if s == 1 else -1)
		out.append(m)
	G.hero.h.hopes.home += out.size()
	return out
