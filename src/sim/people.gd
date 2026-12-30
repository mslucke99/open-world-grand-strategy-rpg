class_name People extends RefCounted
## People made by hand. Each is one file in content/people: who they are, how they look, who is waiting for them, and what sort of place they need. A world is
## searched for that place once. If it has no such place they are not in that world, and it says why. What a world knows of them is in world.s.cast =
## {id: {sid, state, met, mem: [{h, what, by, saw}], did: {}}} or {id: {none: why}}. The two towns most of them belong to are in world.s.stage.
const KEEPS := 5             # how many things about you a person remembers
const FAR := 1500.0          # as far as the two towns may lie from each other, in a world of the usual size

# ---------------------------------------------------------------- files
static var _ids := []
static func ids() -> Array: # and whoever speaks for one of the powers
	if _ids.is_empty(): _ids = Content.all("people").map(func(x): return x.get_file()) + Powers.faces()
	return _ids
static func file(id: String) -> Dictionary: return Content.file("people/" + id) if own(id) else Powers.face_file(id)
static func own(id: String) -> bool: return FileAccess.file_exists("res://content/people/%s.json" % id)
static func made(id: String) -> bool: return id in ids()

# ---------------------------------------------------------------- two towns and a river
## A market town by a crossing, and a walled town of another realm within a morning's ride whose gate looks at water: {fair, wall, gate, bridge, ford} or {none: why}.
static func stage(w: World) -> Dictionary:
	if w.s.has("stage"): return w.s.stage
	w.s["stage"] = _look(w)
	return w.s.stage

static func _look(w: World) -> Dictionary:
	if Shore.here(w) or Age.second(w): return {"none": "nobody of theirs lives in this country"}
	if w.land.bridges.is_empty(): return {"none": "there is no bridge in this country"}
	var best := {}
	var top := -INF
	var close := false
	for t in w.s.setts:
		if t.type == 0: continue
		var wet := crossing(w, t)
		if wet.is_empty(): continue
		close = true
		for u in w.s.setts:
			if u.type == 0 or t.home == u.home or t.id == u.id: continue
			var far: float = t.pos.distance_to(u.pos) / w.far(1.0)
			if far > FAR: continue
			var there := crossing(w, u)
			var score: float = -far - wet.d * 0.5 - (there.d * 0.4 if not there.is_empty() else 1100.0) - (350.0 if t.type == 2 else 0.0) - (150.0 if u.type == 2 else 0.0)
			if score > top:
				top = score
				best = {"fair": t.id, "wall": u.id, "bridge": wet.i, "gate": gate_to(u, w.land.bridges[there.i].pos if not there.is_empty() else t.pos), "water": not there.is_empty()}
	if best.is_empty(): return {"none": "no two towns of different realms lie close enough together" if close else "no town has a bridge on its road"}
	best["village"] = _village(w, best)
	return best

static func crossing(w: World, t: Dictionary) -> Dictionary: # the nearest bridge on a road out of this town
	var out := {}
	for i in w.land.bridges.size():
		var b: Dictionary = w.land.bridges[i]
		if not t.id in [b.edge.x, b.edge.y]: continue
		var d: float = b.pos.distance_to(t.pos)
		if d < 900.0 and (out.is_empty() or d < out.d): out = {"i": i, "d": d}
	return out

static func gate_to(t: Dictionary, p: Vector2) -> int: # which of a town's four gates looks that way
	var a: float = (p - t.pos).angle() - t.id
	return posmod(roundi(a / (PI / 2.0)), 4)
static func gate_at(t: Dictionary, g: int) -> Vector2: return t.pos + Vector2.from_angle(t.id + g * PI / 2.0) * World.radius(t)

static func _village(w: World, s: Dictionary) -> int: # the village of the wall's realm that is nearest the fair: from there you hear its bell
	var u: Dictionary = w.s.setts[s.wall]
	var at: Vector2 = w.s.setts[s.fair].pos
	return w.nearest_sett(at, func(x): return x.home == u.home and x.id != u.id).get("id", u.id)

## Where somebody lives. `home` in their file is the part of the story their town plays, or another person whose town it is.
static func _home(w: World, id: String, seen := []) -> int:
	var h: Dictionary = file(id).home
	if h.has("is"): return stage(w).get(h.is, -1)
	if h.has("power"): return Powers.seat(w, h.power)
	if h.has("with") and not h.with in seen: return _home(w, h.with, seen + [id])
	return -1

# ---------------------------------------------------------------- who is in this world
static func settle(w: World) -> Dictionary:
	if w.s.get("cast", {}).size() >= ids().size(): return w.s.cast
	var all: Dictionary = w.s.get_or_add("cast", {})
	for id in ids(): # an older world has not heard of everybody
		if all.has(id): continue
		var sid := _home(w, id)
		if sid < 0: all[id] = {"none": stage(w).get("none", "there is nowhere for them to live")}
		else: all[id] = {"sid": sid, "state": "here", "met": 0, "mem": [], "did": {}}
	return all
static func rec(w: World, id: String) -> Dictionary: return settle(w).get(id, {"none": "nobody has written them"})
static func here(w: World, id: String) -> bool: return not rec(w, id).has("none") and not rec(w, id).state in ["dead", "gone"]
static func at_home(w: World, sid: int) -> Array: # who of them is to be found in this place today
	var out := []
	for id in settle(w): if here(w, id) and rec(w, id).state == "here" and rec(w, id).sid == sid: out.append(id)
	return out

static func where(w: World, id: String) -> String: # what part of town they are in at this hour, or "" when they are behind a door
	var h := fmod(w.s.hour, 24.0)
	if w.s.fair.has("story") and w.s.fair.stage == "fair" and file(id).has("fair"): return "fair"
	for q in file(id).get("day", []): if (h >= q.from and h < q.to) if q.from < q.to else (h >= q.from or h < q.to): return q.at
	return ""

# ---------------------------------------------------------------- what they think of you
## Five things, each of which they saw or were told. A sixth pushes out the one that matters least to them.
static func remember(w: World, id: String, what: String, by: float, saw := true) -> void:
	var q := rec(w, id)
	if q.has("none"): return
	q.mem = q.mem.filter(func(m): return m.what != what)
	q.mem.push_front({"h": w.s.hour, "what": what, "by": by, "saw": saw})
	if q.mem.size() <= KEEPS: return
	var least: Dictionary = q.mem[1]
	for m in q.mem.slice(1): if absf(m.by) <= absf(least.by): least = m
	q.mem.erase(least)
static func recalls(w: World, id: String, what: String) -> bool: return rec(w, id).get("mem", []).any(func(m): return m.what == what)
static func stand(w: World, id: String) -> String: # there is no number, anywhere a player could find it
	var n := 0.0
	for m in rec(w, id).get("mem", []): n += m.by * (1.0 if m.saw else 0.6)
	return "for" if n >= 2.0 else "against" if n <= -2.0 else "unsure"

# ---------------------------------------------------------------- what is true, for whoever is choosing a line
static func facts(w: World, id: String, h := {}) -> Dictionary:
	var q := rec(w, id)
	var t: Dictionary = w.s.setts[q.sid] if q.has("sid") else {}
	var hour := fmod(w.s.hour, 24.0)
	var out := {"who": id, "met": q.get("met", 0), "stand": stand(w, id), "state": q.get("state", "none"), "at": where(w, id), "night": hour >= 21.0 or hour < 5.0, "small_hours": hour >= 1.0 and hour < 5.0,
		"morning": hour >= 5.0 and hour < 10.0, "wet": w.logistics.weather() in [1, 3], "fog": w.logistics.weather() == 2, "day": int(w.s.hour / 24.0), "season": ["spring", "summer", "autumn", "winter"][Country.season(w)],
		"peace": Fair.on(w) or w.s.has("peace")}
	if not t.is_empty(): out.merge({"siege": t.has("siege"), "fallen": t.owner != t.home, "ours": t.owner == w.s.player_nation, "foe": w.at_war(t.owner, w.s.player_nation), "hungry": t.food < Logistics.STORAGE[t.type] * 0.25})
	out.merge(Powers.facts(w, id))
	for m in q.get("mem", []): out[m.what] = true
	for k in q.get("did", {}): out[k] = true
	for k in story(w): out[k] = true
	if h.has("level"): out["level"] = h.level
	return out

static func names(w: World, id := "", h := {}) -> Dictionary:
	var s := stage(w)
	var out := {"you": h.get("name", "Wayfarer")}
	out.merge(_power(w, id))
	if s.has("none"): return out
	var a: Dictionary = w.s.setts[s.fair]
	var b: Dictionary = w.s.setts[s.wall]
	out.merge({"fair": a.name, "wall": b.name, "village": w.s.setts[s.village].name, "foe": w.nation(a.home).adj, "own": w.nation(b.home).adj, "foe_realm": w.nation(a.home).name, "own_realm": w.nation(b.home).name})
	if w.s.has("ford"): out["ford_home"] = w.s.setts[w.s.ford.home].name
	if id != "" and rec(w, id).has("sid"): out.merge({"home": w.s.setts[rec(w, id).sid].name, "name": file(id).name})
	return out
static func _power(w: World, id: String) -> Dictionary: # somebody who speaks for one of the powers may name the places it deals with
	var q := Powers.of_face(id)
	return Powers.names(w, q.id) if not q.is_empty() else {}

# ---------------------------------------------------------------- what has happened in the story, by name: {what: hour}
static func story(w: World) -> Dictionary: return w.s.get_or_add("story", {})
static func happened(w: World, what: String) -> bool: return story(w).has(what)
static func mark(w: World, what: String) -> void: story(w).get_or_add(what, w.s.hour)

# ---------------------------------------------------------------- and the war does not know that they are in a story
const SPARED := 90.0         # nobody made by hand is lost in the first three quarters of a year. You have only just met
## A place has been taken by storm. Whoever stood on its wall may have been killed there: "risk" in their file is how likely. Nobody has one who is under sixteen.
static func stormed(w: World, sid: int) -> void:
	if not Tale.on(w) or Story.now(w) < SPARED: return
	for id in settle(w):
		var x := file(id)
		if not x.has("risk") or x.age < 16 or not here(w, id) or rec(w, id).sid != sid: continue
		if absi(hash([w.s.seed, id, roundi(w.s.hour)])) % 1000 < x.risk * 1000.0: lose(w, id)
static func lose(w: World, id: String) -> void:
	var q := rec(w, id)
	if q.has("none") or q.state == "dead": return
	q.state = "dead"
	mark(w, id + "_dead")
	if Tale.on(w): Tale.mark(w, id + "_dead")
	News.add(w, "folk", String(file(id).get("lost", "{name} of {home} was killed when the wall was taken.")).format(names(w, id)), w.s.setts[q.sid].pos, {"sid": q.sid, "cast": id})

# ---------------------------------------------------------------- they have a life, whether you look or not
static func dawn(w: World) -> void:
	for id in settle(w):
		var q := rec(w, id)
		if q.has("none") or q.state == "dead": continue
		for y in file(id).get("years", []):
			if q.did.has(y.id) or not Lines.fits(y.get("if", {}), facts(w, id)): continue
			q.did[y.id] = w.s.hour
			if y.has("state"): q.state = y.state
			if y.has("news"): News.add(w, "folk", String(y.news).format(names(w, id)), w.s.setts[q.sid].pos, {"sid": q.sid, "cast": id})
			break # one thing a day is enough for anybody
