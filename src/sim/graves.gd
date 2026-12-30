class_name Graves extends RefCounted
## The dead. Every battle leaves its count where it was fought: world.s.graves = [{id, pos, n, left, h, sid, name, place}], and a total by nation in world.s.dead.
## While `left` is above nothing there are bodies in the open: fever for the nearest place, wolves for whoever walks there at night.
const FELL := 0.55         # of those a battle takes out of the line; the others are hurt, captured or gone home
const PLACE := 420         # so many dead that the ground keeps a name
const MOST := 70

static func after(w: World, b: Dictionary) -> void:
	var tally := {}
	tally[b.atk] = (b.atk0 - b.atk_men) * FELL
	tally[b.def] = tally.get(b.def, 0.0) + (b.def0 - b.def_men) * FELL
	for g in b.get("others", []): tally[g.nation] = tally.get(g.nation, 0.0) + maxf(g.men0 - g.men, 0.0) * FELL
	var n := 0.0
	var all: Dictionary = w.s.get_or_add("dead", {})
	for k in tally:
		all[k] = all.get(k, 0.0) + maxf(tally[k], 0.0)
		n += maxf(tally[k], 0.0)
	if n < 12.0: return
	var list: Array = w.s.get_or_add("graves", [])
	var spot: Vector2 = b.pos if b.sid < 0 else w.s.setts[b.sid].pos + Vector2(b.from) * (World.radius(w.s.setts[b.sid]) + 30.0)
	var g := {}
	for o in list: if o.pos.distance_to(spot) < 150.0: g = o
	if g.is_empty():
		var near := w.nearest_sett(spot)
		g = {"id": w._id(), "pos": spot, "n": 0.0, "left": 0.0, "sid": near.id if near.pos.distance_to(spot) < w.far(420.0) else -1, "near": near.name}
		list.append(g)
		if list.size() > MOST: # the smallest are ploughed over
			var least: Dictionary = list.reduce(func(x, y): return y if y.n < x.n else x)
			list.erase(least)
	g.n += n
	g.left += n
	g["h"] = w.s.hour
	if b.has("you"): Marks.fought(w, b, g, b.you)
	elif g.n >= PLACE and not g.has("place"):
		var r := RandomNumberGenerator.new()
		r.seed = hash([w.s.seed, g.id, "field"])
		g["place"] = "%s of %s" % [["The Red Acre", "Crowsmeal", "The Long Silence", "The Widows' Field", "The Thirsty Ground", "The Last Furrow"][r.randi() % 6], g.near]
		w.log_event("place", "So many lie outside %s that people have begun to call the ground %s." % [g.near, g.place], {"sid": g.sid})

static func dawn(w: World) -> void:
	for g in w.s.get("graves", []):
		if g.left <= 0.0: continue
		var age: float = (w.s.hour - g.h) / 24.0
		if g.sid >= 0:
			var t: Dictionary = w.s.setts[g.sid]
			if t.battle < 0 and w.besiegers(t.id).is_empty(): g.left -= [22.0, 48.0, 90.0][t.type] # people come out with spades
			if age > 2.0 and g.left > 40.0:
				var bad := clampf(g.left / 400.0, 0.2, 1.0)
				t.garrison = maxf(t.garrison * (1.0 - 0.03 * bad), 10.0)
				t.trade = maxf(t.trade - 0.03 * bad, 0.0)
				if t.has("siege"): t.siege.will = maxf(t.siege.will - 0.05 * bad, 0.0)
				for a in w.besiegers(t.id): a.men = maxf(a.men * (1.0 - 0.02 * bad), 60.0)
				if not g.has("fever"):
					g["fever"] = true
					w.log_event("fever", "Fever at %s. The dead outside have not been buried." % t.name, {"sid": t.id})
		elif age > 14.0: g.left -= g.n * 0.1
		if g.left <= 0.0: g.left = 0.0

static func bury(_w: World, g: Dictionary, hands: int) -> bool: # true when the last of them is under the ground
	g.left -= 45.0 + 22.0 * hands
	if g.left > 0.0: return false
	g.left = 0.0
	return true

static func total(w: World) -> int:
	var n := 0.0
	for k in w.s.get("dead", {}): n += w.s.dead[k]
	return roundi(n)
static func unburied(w: World) -> float: return w.s.get("graves", []).reduce(func(v, g): return v + g.left, 0.0)
static func settle_all(w: World, share: float) -> void: for g in w.s.get("graves", []): g.left *= 1.0 - share
