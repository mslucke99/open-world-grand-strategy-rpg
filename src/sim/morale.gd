class_name Morale extends RefCounted
## Heart is what keeps a host together from day to day: army.heart, 0 to 1. Will, the same thing for a town, is kept by Siege.
## Nerve, from second to second in a fight, belongs to the soldiers on the field: see `tick` and LiveBattle.
const HEART := 0.7
const MOODS := ["eager", "steady", "wavering", "breaking", "routed"]
const EDGE := [0.86, 0.5, 0.3, 0.13]                  # nerve needed for each mood; under the last they run
const BLOW := [1.08, 1.0, 0.88, 0.72, 0.0]            # what a blow is worth in each

static func heart(a: Dictionary) -> float: return a.get("heart", HEART)
static func lift(a: Dictionary, by: float) -> void: a["heart"] = clampf(heart(a) + by, 0.0, 1.0)
static func strength(a: Dictionary) -> float: return lerpf(0.86, 1.06, heart(a))
static func word(a: Dictionary) -> String:
	var h := heart(a)
	return "in high spirits" if h > 0.85 else "in good heart" if h > 0.6 else "weary" if h > 0.4 else "close to refusing orders" if h > 0.2 else "deserting"

static func dawn(w: World) -> void: # what the last day did to every host
	var foul: bool = w.logistics.weather() in [1, 3]
	for a in w.s.armies:
		var by := 0.03 if a.state in ["idle", "muster"] and w.s.setts[a.loc].owner == a.nation else -0.012 # near a fire of their own, or far from it
		if a.supply < 30.0: by -= 0.07
		elif a.supply > 70.0: by += 0.015
		if foul and a.state in ["march", "siege", "retreat"]: by -= 0.01
		by += (HEART + Crowns.way(w, a.nation, "heart", 0.0) - (0.08 if Crowns.lost(w, "ysmerin") else 0.0) - heart(a)) * 0.04 # feelings fade
		lift(a, by)
		if heart(a) < 0.2 and not a.has("patrol"): a.men = maxf(a.men * 0.95, 60.0)

# ---------------------------------------------------------------- nerve
static func mood(nerve: float) -> int:
	for i in EDGE.size(): if nerve >= EDGE[i]: return i
	return 4

## What a soldier's nerve is settling toward, from where they stand. `near` are bodies within a few paces.
static func footing(u: Actor, L: LiveBattle, s: int, near: Array) -> float:
	var f: Node3D = u.field
	var friends := 0
	var foes := 0
	var v := 0.60 + (0.08 if u.d.look in ["knight", "shield"] else -0.05 if u.type == "militia" else 0.0)
	v += (L.spirit(s) - HEART) * 0.4
	if s == 1 and L.b.sid >= 0: v += 0.07 # their own street
	for o: Actor in near:
		if o == u or o.dead: continue
		if o.position.distance_squared_to(u.position) > 81.0: continue
		if f.foes(u.side, o.side):
			foes += 1
			if o.is_player: v -= 0.04 + 0.05 * G.hero.renown()
			elif o.boss: v -= 0.05
		elif not o.calm:
			friends += 1
			if o.is_player: v += 0.12 + G.hero.lvl("command") * 0.002
			elif not o.captain.is_empty(): v += 0.10
	v += 0.025 * mini(friends, 6) - 0.075 * clampi(foes - friends, 0, 4)
	if friends == 0 and foes > 0: v -= 0.08 # nobody at their shoulder
	if u.banner: v += 0.14
	if not u.perch.is_empty() or u.cover: v += 0.07
	if u.status.has("burn") and u.d.get("theme", "") != "fire": v -= 0.12
	v -= 0.5 * (1.0 - u.hp / u.max_hp)
	v -= 0.34 * maxf(0.75 - L.men(s) / maxf(L.men0(s), 1.0), 0.0)
	v += u.grit
	if u.d.get("theme", "") == "faith": v = maxf(v, 0.34) # zealots do not run
	return v
