class_name Marks extends RefCounted
## What a country keeps of you, without telling you. world.s.marks = {fond: {sid: n}, pegs: {sid: {what, h, owner}}, habits: {"kind:sid": {n, h, stage, since, pos}}, said: []}.
## Pegs: a place that likes you well enough keeps something for you. Habits: do the same odd thing in the same place three times, and people begin to do it too.
## Names: the ground where you fought is called something, and it is never what the council wanted. Folk: who lives in a hamlet that was eaten empty.
const THRICE := 3
const APART := 20.0        # hours between two times, or it is only the once
const AWAY := 24.0 * 24.0  # a season
const FOND := 4.0
const YEAR := 24.0 * 96.0

static func book() -> Dictionary: return Content.file("marks")
static func rec(w: World) -> Dictionary:
	var m: Dictionary = w.s.get_or_add("marks", {})
	if m.is_empty(): m.merge({"fond": {}, "pegs": {}, "habits": {}, "said": []})
	return m

# ---------------------------------------------------------------- a peg by the door
static func warm(w: World, sid: int, by: float) -> bool: # they think of you. True on the day that something is put aside
	if sid < 0 or sid >= w.s.setts.size(): return false
	var m := rec(w)
	m.fond[sid] = m.fond.get(sid, 0.0) + by
	if m.pegs.has(sid) or m.fond[sid] < FOND: return false
	var left: Array = book().pegs.keys().filter(func(k): return not m.pegs.values().any(func(p): return p.what == k))
	if left.is_empty(): return false
	m.pegs[sid] = {"what": left[posmod(hash([w.s.seed, sid, "peg"]), left.size())], "h": w.s.hour, "owner": w.s.setts[sid].owner}
	return true
static func peg(w: World, sid: int) -> Dictionary: return w.s.get("marks", {}).get("pegs", {}).get(sid, {})
static func look(w: World, sid: int) -> String:
	var p := peg(w, sid)
	return "" if p.is_empty() else String(book().pegs[p.what].look).format({"season": Country.SEASONS[posmod(int((p.h / 24.0 + w.s.get("born", 0.0)) / 24.0), 4)].to_lower(), "year": 398 + int((p.h / 24.0 + w.s.get("born", 0.0)) / 96.0)})
static func kept(w: World) -> int: return w.s.get("marks", {}).get("pegs", {}).size()
static func _carry(w: World) -> void: # a town has fallen. Whoever saves anything saves that
	var m := rec(w)
	for sid in m.pegs.keys():
		var p: Dictionary = m.pegs[sid]
		var t: Dictionary = w.s.setts[sid]
		if t.owner == p.owner: continue
		p.owner = t.owner
		if t.get("mood", 0.5) > 0.45: continue # it changed its flag, and nothing else
		var to := w.nearest_sett(t.pos, func(x): return x.id != sid and x.battle < 0 and not x.has("siege") and not m.pegs.has(x.id) and x.owner != t.owner)
		if to.is_empty(): continue
		m.pegs.erase(sid)
		m.pegs[to.id] = {"what": p.what, "h": p.h, "owner": to.owner, "from": sid}
		m.fond[to.id] = maxf(m.fond.get(to.id, 0.0), FOND)
		m.fond[sid] = 1.0
		var said: Array = book().saved
		w.log_event("mark", String(said[posmod(sid + int(p.h), said.size())]).format({"town": to.name, "from": t.name, "thing": book().pegs[p.what].thing}), {"sid": to.id})

# ---------------------------------------------------------------- three times
static func again(w: World, kind: String, sid: int, pos := Vector2.INF) -> bool: # you did it here. True the third time
	if sid < 0 or not book().habits.has(kind): return false
	var q: Dictionary = rec(w).habits.get_or_add("%s:%d" % [kind, sid], {"n": 0, "h": -999.0, "stage": "", "since": 0.0, "told": true})
	if w.s.hour - q.h < APART: return false
	q.n += 1
	q.h = w.s.hour
	if pos != Vector2.INF: q["pos"] = pos
	warm(w, sid, 0.4)
	if q.n < THRICE or q.stage != "": return false
	q.stage = "habit"
	q.since = w.s.hour
	q.told = false
	return true
static func habit(w: World, kind: String, sid: int) -> Dictionary: return w.s.get("marks", {}).get("habits", {}).get("%s:%d" % [kind, sid], {})
static func custom(w: World, kind: String, sid: int) -> bool: return habit(w, kind, sid).get("stage", "") == "custom"
static func here(w: World, sid: int) -> Array: # [[kind, record]] of whatever they do here because of you
	var out := []
	for k in w.s.get("marks", {}).get("habits", {}): if k.ends_with(":%d" % sid) and w.s.marks.habits[k].stage != "": out.append([k.get_slice(":", 0), w.s.marks.habits[k]])
	return out
static func arrive(w: World, sid: int) -> String: # what you notice when you come in. Once for each
	for q in here(w, sid): if not q[1].told and w.s.hour - q[1].since > 12.0:
		q[1].told = true
		return String(book().habits[q[0]][q[1].stage]).format({"town": w.s.setts[sid].name})
	return ""
static func _customs(w: World) -> void:
	for k in w.s.marks.habits:
		var q: Dictionary = w.s.marks.habits[k]
		if q.stage == "habit" and w.s.hour - q.since > AWAY and w.s.hour - q.h > AWAY * 0.4: # they have been doing it without you
			q.stage = "custom"
			q.since = w.s.hour
			q.told = false
		if q.stage != "custom": continue
		var t: Dictionary = w.s.setts[int(k.get_slice(":", 1))]
		match k.get_slice(":", 0):
			"watch": Sleep.stir(w, t.county, -0.02)
			"wall": if t.has("siege"): t.siege.will = minf(t.siege.will + 0.015, 1.0)
			"supper": if t.refugees > 0.0: t["mood"] = minf(t.get("mood", 0.5) + 0.02, 1.0)
			"bury": for g in w.s.get("graves", []): if g.left > 0.0 and g.pos.distance_to(t.pos) < w.far(900.0): g.left = maxf(g.left - 60.0, 0.0) # whoever's they are

# ---------------------------------------------------------------- what it is called
static func fought(w: World, b: Dictionary, g: Dictionary, won: bool) -> void: # you were there. Three people have had to explain where it was
	if g.has("you") or g.get("place", "") in w.s.get("marks", {}).get("said", []): return
	var near: Dictionary = w.s.setts[b.sid] if b.sid >= 0 else w.nearest_sett(g.pos)
	var you: String = w.s.get("called", "Somebody")
	var ours: Array = book().ours if won else book().lost
	var other: int = b.def if b.atk == w.s.player_nation else b.atk
	g["you"] = {"h": w.s.hour, "ours": String(ours[posmod(g.id, ours.size())]).format({"town": near.name, "you": you.get_slice(" ", 0)}), "theirs": book().theirs[posmod(g.id * 3 + 1, book().theirs.size())], "other": other, "name": _travels(w, b, g, won)}
static func _travels(w: World, b: Dictionary, g: Dictionary, won: bool) -> String: # the one that goes best
	var hour := fmod(w.s.hour, 24.0)
	var water: bool = not w.land.river_at(g.pos, 60.0).is_empty() or w.land.raw(g.pos.x, g.pos.y) < 1.5
	var facts := {"sky": ["clear", "rain", "fog", "storm"][w.logistics.weather_at(b.get("start", w.s.hour))], "season": Country.season(w), "part": "dawn" if hour > 4.0 and hour < 9.0 else "night" if hour > 21.0 or hour < 4.0 else "day",
		"near": "water" if water else "hill" if w.land.raw(g.pos.x, g.pos.y) > 34.0 else "field", "won": won, "wall": b.sid >= 0}
	var used: Array = rec(w).said
	var all: Array = book().names.filter(func(n): return not n.text in used and Lines.fits(n.get("if", {}), facts))
	var best: Array = all.filter(func(n): return n.has("if")) # what was odd about it goes further than what was not
	if best.is_empty() or posmod(g.id, 5) == 0: best = all
	if best.is_empty(): return "The Other Field"
	var out: String = best[posmod(hash([w.s.seed, g.id, "name"]), best.size())].text
	used.append(out)
	return out
static func _named(w: World) -> void:
	for g in w.s.get("graves", []): if g.has("you") and not g.you.get("told", false) and w.s.hour - g.you.h > 24.0 * 5.0:
		g.you["told"] = true
		g["place"] = g.you.name
		w.log_event("mark", "The council has put up a board that says \"%s\". The %s call it \"%s\". Everybody who has to find it calls it %s." % [g.you.ours, w.nation(g.you.other).name, g.you.theirs, g.you.name], {"sid": g.sid, "pos": g.pos})

# ---------------------------------------------------------------- who lives there now
static func empties(w: World) -> Array: # hamlets that somebody has to decide about
	return w.s.get("hamlets", []).filter(func(h): return h.empty > 2.0 and h.empty < INF and not h.has("folk") and not h.has("village") and Hamlets.holder(w, h) == w.s.player_nation)
static func give(w: World, h: Dictionary, to: String) -> void:
	h["folk"] = to
	h["folk_h"] = w.s.hour
	h.trouble = ""
	var t := w.nearest_sett(h.pos)
	match to:
		"left":
			h.empty = 1.0
			h.houses = maxi(h.houses - 1, 2)
			Hamlets.like(w, h, 25.0)
		"ours":
			h.empty = 2.0
			h.kind = "veterans"
			h.houses += 1
			Hamlets.like(w, h, 45.0)
		"theirs":
			h.empty = 2.0
			t.refugees = maxf(t.refugees - 25.0, 0.0)
			Hamlets.like(w, h, 12.0)
			for n in Realms.living(w): if w.at_war(n.id, w.s.player_nation): Court.recall(w, n.id, w.s.player_nation, "They gave %s to people that they had burnt out themselves." % h.name, 0.06)
		"all":
			h.empty = 4.0
			h.houses += 2
			t.refugees = maxf(t.refugees - 15.0, 0.0)
			Hamlets.like(w, h, 18.0)
		"wood":
			h.empty = INF
			Sleep.stir(w, h.county, -0.35)
	w.s.version += 1
static func folk(w: World, h: Dictionary) -> String: # how that is going
	return "" if not h.has("folk") else String(book().folk[h.folk]["old" if Age.second(w) and h.get("folk_h", 0.0) <= 0.0 else "year" if w.s.hour - h.folk_h > YEAR * 0.5 else "soon"])
static func facts(w: World, h: Dictionary) -> Dictionary: return {"vets": Companies.at_home(w, Companies.key(h)) != "", "war": Realms.living(w).any(func(n): return w.at_war(n.id, w.s.player_nation)), "houses": h.houses}
static func spots(w: World) -> Array:
	return empties(w).map(func(h): return {"id": "who_lives", "scene": "who_lives", "hamlet": h.id, "pos": h.pos, "names": {"place": h.name, "face": h.face, "town": w.nearest_sett(h.pos).name}})

static func dawn(w: World) -> void:
	if not w.s.has("marks") and not w.s.get("graves", []).any(func(g): return g.has("you")): return
	rec(w)
	_carry(w)
	_customs(w)
	_named(w)

# ---------------------------------------------------------------- sixty years on
static func pass_on(n: World, old: Dictionary) -> void:
	var was: Dictionary = old.get("marks", {})
	for h in old.get("hamlets", []): if h.has("folk") and h.id < n.s.hamlets.size():
		n.s.hamlets[h.id].merge({"folk": h.folk, "folk_h": 0.0}, true)
		if h.folk == "wood": n.s.hamlets[h.id].empty = INF
		elif h.folk == "ours": n.s.hamlets[h.id].kind = "veterans"
	if was.is_empty(): return
	rec(n)["old"] = []
	for k in was.habits: if was.habits[k].stage != "": n.s.marks.old.append([k.get_slice(":", 0), int(k.get_slice(":", 1))])
	n.s.marks["old_pegs"] = was.pegs
static func echoes(w: World, sid: int) -> Array: # [{text, why, from}] for a street in the second age
	var m: Dictionary = w.s.get("marks", {})
	var out := []
	for q in m.get("old", []): if q[1] == sid: out.append({"text": String(book().habits[q[0]].old).format({"town": w.s.setts[sid].name}), "why": book().habits[q[0]].why, "from": "marks"})
	if m.get("old_pegs", {}).has(sid): out.append({"text": "Behind the counter at the inn there is %s. It is not for sale, and nobody can tell you why." % book().pegs[m.old_pegs[sid].what].thing, "why": "They were keeping it for you.", "from": "marks"})
	return out
