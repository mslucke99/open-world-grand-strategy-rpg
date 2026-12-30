class_name OldTales extends RefCounted
## Eleven more of the old stories: the Lie-In, the Tenant, the Prophet, the Regent, the Ledger, the Hunt, the Empty Hands, the Bought Death, the Quarrel of
## Victors, the Grudge Court and the Reply. (The Whole Crown and the Nation of One are in every world: she runs the good town, and it writes to you first.)
## Fate deals them, spaces them and ends them like the other nine. What each of them does to the war is here, and all their words are in content/destinies.json.
## Every one has a place where you can walk up to it: spots(), and a scene of the same name, content/scenes/old_ID.json.
const IDS := ["quiet", "tenant", "prophet", "regent", "ledger", "hunt", "hands", "bought", "victors", "grudge", "reply"]
const WAITING := {"mother": "Your mother", "teacher": "Your teacher", "left": "Somebody you left", "owed": "The man you owe money to", "nobody": "Somebody with a bone tag"}
const NOT_YOURS := ["spring", "wenna", "sea", "harvest", "retired", "stopped", "undecided", "forgotten", "let", "fought", "absent", "unanswered"] # it ended, and nobody did it
const WALK := 210.0       # how far a hill goes in a day
const FLAT := 7           # towns, and then it finds the sea
const NIGHTS := 3
const ASKED := 3          # inns
const SHARE := 25         # gold, every eighth day

static func has(id: String) -> bool: return id in IDS
static func words(id: String) -> Dictionary: return Content.file("destinies")[id]
static func on(w: World, id: String) -> Dictionary: # it is going on now, or {}
	var f := Fate.by_id(w, id)
	return f if not f.is_empty() and Fate.active(f) else {}
static func line(w: World, f: Dictionary, k: String, more := {}) -> String: return String(words(f.id).lines[k]).format(names(w, f).merged(more, true)).replace("*", "")
static func tell(w: World, f: Dictionary, k: String, more := {}, data := {}) -> void: w.log_event("fate", line(w, f, k, more), {"fate": f.id}.merged(data))
static func end(w: World, f: Dictionary, how: String) -> void: # and everything that it was holding is put back
	if f.stage == "resolved": return
	var tale := String(words(f.id).ends[how]).format(names(w, f)).replace("*", "")
	_let_go(w, f, how)
	Fate.settle(w, f, how, tale)
	w.s.version += 1

static func names(w: World, f: Dictionary) -> Dictionary:
	var t: Dictionary = w.s.setts[f.at] if f.has("at") else w.nearest_sett(w.s.get("fire", Vector2.ZERO))
	var out := {"town": t.name, "place": t.name, "county": w.s.counties[t.county].name, "days": Story.spell(maxi(ceili((f.get("due", w.s.hour) - w.s.hour) / 24.0), 1)), "name": w.s.get("called", "you"), "good": Story.good(w).get("name", t.name)}
	if f.get("rival", -1) >= 0: out["rival"] = Rivals.by_id(w, f.rival).name
	if f.has("nid"): out["realm"] = w.nation(f.nid).name
	if f.has("a"):
		out["one"] = f.names[0]
		out["two"] = f.names[1]
		out["realm_one"] = w.nation(f.a).name
		out["realm_two"] = w.nation(f.b).name
	if f.id == "regent": out["lord"] = "Casimir" if w.nation(f.get("nid", 0)).get("kind", "") == "ysmerin" else "the real one"
	if f.id == "grudge":
		var list: Array = f.get("list", [])
		for i in 3: out["g%d" % (i + 1)] = list[i] if i < list.size() else "somebody whose name you never asked"
		out["many"] = Story.spell(list.size())
	if f.id == "hunt":
		for i in 3: out["guest%d" % (i + 1)] = f.guests[i].name if i < f.get("guests", []).size() else ["A great beauty", "A famous wrestler", "The author of a well-known hymn"][i]
	if f.id == "bought": out["waiter"] = WAITING.get(f.get("who_waits", "nobody"), "Somebody")
	if f.id == "bought": for i in 3: out["dead%d" % (i + 1)] = f.gone[i].name if i < f.get("gone", []).size() else "somebody"
	return out
static func facts(w: World, f: Dictionary) -> Dictionary: # what a scene may ask
	var out := {"threads": Fate.found(f).size(), "town_owner_yours": f.has("at") and w.s.setts[f.at].owner == w.s.player_nation}
	for k in ["coach", "noise", "told", "nights", "acts"]: out[k] = int(f.get(k, 0))
	for k in ["sure", "laughed", "caught", "chained", "asked_town"]: out[k] = f.get(k, false)
	for k in ["voices", "list", "guests", "with"]: out["n_" + k] = f.get(k, []).size()
	out["waits"] = f.get("who_waits", "nobody")
	out["isaude"] = not Tale.rec(w).is_empty() and not FourBanners.rec(w).get("end", "") in ["fell"]
	out["berta"] = People.here(w, "berta") if Tale.on(w) else false
	out["crowned"] = f.has("nid") and w.nation(f.nid).get("kind", "") == "ysmerin"
	out["night"] = not World.daylight(w.s.hour)
	return out

# ---------------------------------------------------------------- what brings it
static func wakes(w: World, f: Dictionary, day: float) -> bool:
	match f.id:
		"quiet": return day > 24.0 and w.s.battles.is_empty() and Realms.living(w).filter(func(n): return Realms.living(w).any(func(o): return w.at_war(n.id, o.id))).size() * 2 <= Realms.living(w).size()
		"tenant": return day > 20.0 and w.s.setts.any(func(t): return t.type == 2 and t.owner != t.home)
		"prophet": return day > 16.0 and Realms.living(w).filter(func(n): return _mood(w, n.id) < 0.42).size() >= 3
		"regent": return day > 18.0 and (Tale.did(w, "rope") or Between.rec(w, "day_crown").get("end", "") == "cleared")
		"ledger": return day > 18.0 and w.s.setts.filter(func(t): return t.type > 0 and t.garrison < w.full(t) * 0.2).size() >= 4
		"hunt": return day > 22.0 and not famous(w).is_empty() and famous(w)[0].score >= 55.0
		"hands", "bought": return Fate.found(f).size() > Fate.ENOUGH or f.id == "bought" and f.get("gone", []).size() >= 3 and f.stage == "named"
	return false
static func _mood(w: World, nat: int) -> float:
	var own: Array = w.s.setts.filter(func(t): return t.owner == nat)
	return 0.5 if own.is_empty() else own.reduce(func(s, t): return s + t.get("mood", 0.5), 0.0) / own.size()
static func _calm(t: Dictionary) -> bool: return t.battle < 0 and not t.has("siege")
static func _some(w: World, list: Array) -> Variant: return list[w.rng.randi() % list.size()]
static func _least(list: Array, by: Callable) -> Dictionary: return list.reduce(func(a, b): return b if by.call(b) < by.call(a) else a)

static func rise(w: World, f: Dictionary) -> void:
	f["next"] = w.s.hour + 24.0 * 5.0
	match f.id:
		"quiet":
			f.merge({"pale": [], "loud": {}, "noise": 0}, true)
			var c: int = 0
			for i in w.s.counties.size(): if Sleep.of(w, i) > Sleep.of(w, c): c = i
			_pale(w, f, c)
			tell(w, f, "rise", {}, {"sid": f.at})
		"tenant":
			var lost: Array = w.s.setts.filter(func(t): return t.type == 2 and t.owner != t.home)
			var from: Dictionary = _some(w, lost if not lost.is_empty() else w.s.setts.filter(func(t): return t.type > 0))
			f.merge({"at": from.id, "flat": [], "out": [], "chains": 0, "pos": _hill(w, from)}, true)
			tell(w, f, "rise", {}, {"sid": f.at})
			_walk_on(w, f)
		"prophet":
			var t := _least(w.s.setts.filter(func(x): return x.type == 0 and _calm(x)), func(x): return x.get("mood", 0.5) + x.id * 0.0001)
			f.merge({"at": t.id, "home": t.id, "with": []}, true)
			tell(w, f, "rise", {}, {"sid": t.id})
			_plough(w, f, t, false)
		"regent":
			var n := Crowns.by_kind(w, "ysmerin")
			if n.is_empty() or n.has("fallen") or n.id == w.s.player_nation: n = _some(w, Realms.living(w).filter(func(x): return x.id != w.s.player_nation and not x.has("small")))
			f.merge({"nid": n.id, "at": n.capital, "coach": 0}, true)
			tell(w, f, "rise", {}, {"sid": n.capital})
		"ledger":
			var t := _least(w.s.setts.filter(func(x): return x.type > 0 and _calm(x)), func(x): return -x.trade)
			f.merge({"at": t.id, "took": [], "was": {}}, true)
			tell(w, f, "rise", {}, {"sid": t.id})
		"hunt":
			f.merge({"guests": [], "told": 0, "inns": [], "nights": NIGHTS}, true)
			f["bay"] = _bay(w)
			_ride(w, f, "rise")
			f.next = _dark(w)
		"hands":
			var see := Crowns.by_kind(w, "ysmerin")
			f.merge({"at": see.capital if not see.is_empty() and not see.has("fallen") else Story.court(w).id}, true)
			tell(w, f, "rise", {}, {"sid": f.at})
		"bought":
			while f.get_or_add("gone", []).size() < 3: _instead(w, f, _some(w, w.s.setts).id)
			f["at"] = f.gone.back().sid
			tell(w, f, "rise", {}, {"sid": f.at})
		"victors": _two(w, f)
		"grudge":
			var c := Shore.harbours(w)
			var here: Vector2 = w.s.get("fire", w.s.setts[0].pos)
			var t: Dictionary = w.s.setts[c[0].sid] if not c.is_empty() else w.nearest_sett(here)
			for q in c: if w.s.setts[q.sid].pos.distance_to(here) < t.pos.distance_to(here): t = w.s.setts[q.sid]
			f.merge({"at": t.id, "until": w.s.hour + 24.0 * 26.0}, true)
			tell(w, f, "rise", {}, {"sid": t.id})
		"reply":
			var c := Shore.harbours(w).filter(func(q): return _calm(w.s.setts[q.sid]))
			var t: Dictionary = w.s.setts[_some(w, c).sid] if not c.is_empty() else w.s.setts[0]
			f.merge({"at": t.id, "voices": [], "asked": [], "until": w.s.hour + 24.0 * 34.0}, true)
			tell(w, f, "rise", {}, {"sid": t.id})

# ---------------------------------------------------------------- what it does, every dawn
static func act(w: World, f: Dictionary, days: float) -> void:
	var due: bool = w.s.hour >= f.next
	match f.id:
		"quiet":
			for t in w.s.setts: if t.county in f.pale: # they are very well, thank you
				t["mood"] = lerpf(t.get("mood", 0.5), 0.5, 0.3)
				t.garrison = maxf(t.garrison * 0.985, 8.0)
				t.trade *= 0.6
			for c in f.pale: Sleep.stir(w, c, 1.0)
			if days > 84.0: return end(w, f, "spring")
			if not due: return
			f.next = w.s.hour + 24.0 * 5.0
			var next := {}
			for t in w.s.setts: if t.county in f.pale: for n in w.links[t.id]:
				var c: int = w.s.setts[n].county
				if not c in f.pale and f.loud.get(c, 0.0) < w.s.hour: next[c] = true
			if f.pale.is_empty(): next = {_some(w, range(w.s.counties.size())): true}
			if next.is_empty() or f.pale.size() > w.s.counties.size() / 2: return
			_pale(w, f, _some(w, next.keys()))
			f.acts += 1
			tell(w, f, "more", {}, {"sid": f.at})
			if f.pale.size() >= 4: _crisis(w, f)
		"tenant": if w.s.hour >= f.due: _comes(w, f)
		"prophet":
			if days > 76.0: return end(w, f, "harvest")
			if not due: return
			f.next = w.s.hour + 24.0 * 5.0
			f.acts += 1
			if f.stage == "crisis" and f.acts % 2 == 0 and f.with.size() > 3: # somebody has sent soldiers
				var t: Dictionary = w.s.setts[_some(w, f.with.filter(func(s): return s != f.home))]
				f.with.erase(t.id)
				t.erase("plough")
				t["mood"] = 0.15
				Folk.stormed(w, t, true)
				f.at = t.id
				tell(w, f, "broken", {}, {"sid": t.id})
				return
			var near: Array = w.s.setts.filter(func(t): return t.type == 0 and not t.id in f.with and _calm(t))
			if near.is_empty() or f.with.size() >= 11: return
			var from: Vector2 = w.s.setts[f.home].pos
			_plough(w, f, _least(near, func(t): return t.get("mood", 0.5) + t.pos.distance_to(from) / w.far(2600.0)), f.acts == 2)
			if f.with.size() >= 6: _crisis(w, f)
		"regent":
			if w.nation(f.nid).has("fallen") or days > 88.0: return end(w, f, "retired")
			f.at = w.nation(f.nid).get("capital", f.at)
			if due:
				f.next = w.s.hour + 24.0 * 6.0
				_reigns(w, f)
		"ledger":
			if days > 84.0: return end(w, f, "kept")
			if due and f.took.size() < 8:
				f.next = w.s.hour + 24.0 * 6.0
				_flag(w, f)
		"hunt":
			if days > 92.0: return end(w, f, "stopped")
			if due and not f.get("caught", false):
				var tonight: float = f.next
				f.next = _dark(w)
				if not f.get("yours", false): _ride(w, f, "taken")
				elif f.get("ridden", -1.0) != tonight: _abed(w, f)
		"hands":
			if days > 80.0: return end(w, f, "forgotten")
			if not due or f.acts >= 5: return
			f.next = w.s.hour + 24.0 * 5.0
			var t := w.nearest_sett(w.s.get("fire", Vector2.ZERO))
			match int(f.acts):
				0: t["mood"] = minf(t.get("mood", 0.5) + 0.08, 1.0)
				1: w.s["warrant"] = w.s.get("warrant", 70.0) - 6.0
				2: for a in w.s.armies: if a.nation == w.s.player_nation: a["heart"] = 1.0
				3: t = w.s.setts[f.at]
			if f.acts < 4: tell(w, f, "a%d" % f.acts, {"town": t.name}, {"sid": t.id})
			else: _crisis(w, f)
			f.acts += 1
		"bought":
			if days > 90.0: return end(w, f, "let")
			if days > 18.0: _crisis(w, f)
		"victors":
			if f.has("war"):
				if days > 52.0 or w.nation(f.a).has("fallen") or w.nation(f.b).has("fallen"): return end(w, f, "fought")
			elif days > 20.0: _war(w, f)
			elif days > 9.0: _crisis(w, f)
		"grudge":
			if w.s.hour > f.until: return end(w, f, "absent")
			if days > 9.0: _crisis(w, f)
		"reply":
			if w.s.hour > f.until: return end(w, f, "unanswered")
			if days > 12.0: _crisis(w, f)
static func _crisis(w: World, f: Dictionary) -> void:
	if f.stage != "rising": return
	Fate._stage(w, f, "crisis")
	tell(w, f, "crisis", {}, {"sid": f.at} if f.has("at") else {})

# the Lie-In
static func _pale(w: World, f: Dictionary, c: int) -> void:
	f.pale.append(c)
	f["at"] = w.s.counties[c].seat
	Sleep.stir(w, c, 1.0)
static func pale(w: World, p: Vector2) -> bool: # you can see the hills through them
	var f := on(w, "quiet")
	return not f.is_empty() and w.nearest_sett(p).county in f.pale
static func wake(w: World, f: Dictionary, c: int, noise := 1) -> void: # somebody has shouted
	f.noise += noise
	if not c in f.pale: return
	f.pale.erase(c)
	f.loud[c] = w.s.hour + 24.0 * 30.0
	Sleep.stir(w, c, -0.3)
	for t in w.s.setts: if t.county == c: t["mood"] = minf(t.get("mood", 0.5) + 0.12, 1.0)
	f.at = w.s.counties[c].seat
	tell(w, f, "woke", {}, {"sid": f.at})
	if not f.pale.is_empty(): f.at = w.s.counties[f.pale.back()].seat

# the Tenant
static func _hill(w: World, t: Dictionary) -> Vector2: # where there was a hill this morning
	var best: Vector2 = t.pos + Vector2(w.far(500.0), 0)
	var top := -INF
	for i in 16:
		var p: Vector2 = t.pos + Vector2.from_angle(TAU * i / 16.0) * w.far(520.0)
		if absf(p.x) > w.land.hx - 120.0 or absf(p.y) > w.land.hz - 120.0: continue
		var y: float = w.land.raw(p.x, p.y)
		if y > top:
			top = y
			best = p
	return best
static func where(w: World, f: Dictionary) -> Vector2: # it is never in a hurry
	return f.pos.lerp(w.s.setts[f.at].pos, clampf((w.s.hour - f.left) / maxf(f.due - f.left, 1.0), 0.0, 1.0)) if f.has("due") else f.pos
static func _walk_on(w: World, f: Dictionary) -> void:
	var list: Array = w.s.setts.filter(func(t): return not t.id in f.flat)
	var warm := {} # it goes to wherever there is somebody up
	for q in Relics.all(w): if q.kind == "band" and q.at.k in ["sitter", "rival"]: warm[w.nearest_sett(w.s.hamlets[q.at.id].pos if q.at.k == "sitter" else Rivals.by_id(w, q.at.id).pos).id] = true
	var t := _least(list, func(x): return f.pos.distance_to(x.pos) * (0.7 if warm.has(x.id) else 1.0))
	f.at = t.id
	f["left"] = w.s.hour
	f["due"] = (floorf(w.s.hour / 24.0) + clampf(roundf(f.pos.distance_to(t.pos) / w.far(WALK)), 3.0, 7.0)) * 24.0 + 28.0 # four in the morning
	tell(w, f, "goes", {}, {"sid": t.id})
static func _comes(w: World, f: Dictionary) -> void:
	var t: Dictionary = w.s.setts[f.at]
	var p := on(w, "prophet")
	if not p.is_empty() and t.id in p.with: return end(w, f, "wenna")
	var empty: bool = t.id in f.out
	t.garrison = maxf(t.garrison * (0.9 if empty else 0.35), 6.0)
	t.food *= 0.7 if empty else 0.45
	t["mood"] = maxf(t.get("mood", 0.5) - (0.08 if empty else 0.35), 0.0)
	t["silent"] = w.s.hour + 24.0 * 16.0
	if t.type > 0:
		var fort := Siege.fort(w, t)
		for i in fort.walls.size(): fort.walls[i] = minf(fort.walls[i], 0.4 if empty else 0.0)
	if not empty:
		Folk.stormed(w, t, false)
		w.nearest_sett(t.pos, func(x): return x.id != t.id).refugees += 18.0
	f.flat.append(t.id)
	f.acts += 1
	f.pos = t.pos
	f.erase("due")
	w.s.version += 1
	tell(w, f, "spared" if empty else "flat", {}, {"sid": t.id})
	if f.flat.size() >= FLAT or f.flat.size() >= w.s.setts.size() / 3: return end(w, f, "sea")
	if f.flat.size() >= 3: _crisis(w, f)
	_walk_on(w, f)

# the Prophet
static func _plough(w: World, f: Dictionary, t: Dictionary, hang := false) -> void:
	f.with.append(t.id)
	t["plough"] = true
	t["mood"] = maxf(t.get("mood", 0.5), 0.78)
	t.garrison = maxf(t.garrison * 0.6, 6.0)
	t.food *= 1.15
	if t.id == f.home: return
	f.at = t.id
	tell(w, f, "joined", {}, {"sid": t.id})
	if not hang: return
	var folk: Array = Folk.town(w, t.id).people.filter(func(p): return p.state == "here" and p.age > 40 and not p.has("clue"))
	if folk.is_empty(): return
	var millers: Array = folk.filter(func(p): return p.trade == "miller")
	var p: Dictionary = _some(w, millers if not millers.is_empty() else folk)
	Folk.dead(w, p, "on a rope, in the mill, and everybody was very sorry about it")
	f["hanged"] = p.name
	tell(w, f, "hanged", {"hanged": p.name}, {"sid": t.id})

# the Regent
static func _reigns(w: World, f: Dictionary) -> void:
	var own: Array = w.s.setts.filter(func(t): return t.owner == f.nid)
	var foes: Array = Realms.living(w).filter(func(n): return w.at_war(n.id, f.nid))
	var what := int(f.acts) % 4
	if what == 1:
		var at_it: Array = w.s.armies.filter(func(a): return a.nation == f.nid and a.state == "siege")
		if at_it.is_empty(): what = 3
		else: w._order(at_it[0], "defend", w.nation(f.nid).capital)
	if what == 3:
		if foes.is_empty(): what = 2
		else:
			var o: Dictionary = _some(w, foes)
			Realms.sign_truce(w, f.nid, o.id, 32.0, "over a game of cards")
			tell(w, f, "a3", {"other": o.name}, {"sid": f.at})
	for t in own: t["mood"] = minf(t.get("mood", 0.5) + (0.1 if what in [0, 2] else 0.04), 1.0)
	if what != 3: tell(w, f, "a%d" % what, {}, {"sid": f.at})
	f.acts += 1
	if f.acts >= 4: _crisis(w, f)

# the Ledger
static func _flag(w: World, f: Dictionary) -> void:
	var seats: Array = w.s.nations.map(func(n): return n.get("capital", -1))
	var next: Array = w.s.setts.filter(func(t): return t.type < 2 and _calm(t) and not t.id in f.took and not t.id in seats)
	if next.is_empty(): return
	var from: Vector2 = w.s.setts[f.took.back() if not f.took.is_empty() else f.at].pos
	var t := _least(next, func(x): return x.pos.distance_to(from) / w.far(1500.0) + x.garrison / w.full(x) + (0.5 if x.type == 0 else 0.0))
	f.was[t.id] = t.owner
	f.took.append(t.id)
	if not f.has("nid"):
		f["nid"] = Realms.found(w, "Long Loan", "Loan", Color(0.6, 0.55, 0.36), [t.id], "the Board")
		for a in w.s.armies: if a.nation == f.nid: a.men = 60.0 # bailiffs, and one of them has an umbrella
	else: w.set_owner(t.id, f.nid)
	for n in Realms.living(w): if n.id != f.nid: w.s.truces[Realms.pair(n.id, f.nid)] = INF # it has never fought anybody
	f.acts += 1
	f.at = t.id
	tell(w, f, "flag", {}, {"sid": t.id})
	if f.took.size() >= 4: _crisis(w, f)
static func _give_back(w: World, f: Dictionary) -> void:
	for sid in f.took:
		var to: int = f.was[sid]
		if w.nation(to).has("fallen"): to = w.nearest_sett(w.s.setts[sid].pos, func(t): return t.owner != f.nid).get("owner", to)
		if w.s.setts[sid].owner == f.nid: w.set_owner(sid, to)
		w.s.setts[sid].food /= 0.62

# the Hunt
static func famous(w: World) -> Array: # [{kind, id, name, score}], the best known first
	var out := []
	for a in w.s.armies: if not a.get("patrol", false) and a.has("captain") and a.state != "fight": out.append({"kind": "captain", "id": a.id, "name": a.captain.name, "score": a.captain.wins * 7.0 + a.captain.rank * 9.0 + 6.0})
	for q in w.s.rivals: if q.state == "free": out.append({"kind": "rival", "id": q.id, "name": q.name, "score": q.wins * 5.0 + q.get("renown", 0) * 15.0 + q.level * 2.0})
	if w.s.has("fame"): out.append({"kind": "you", "id": -1, "name": w.s.get("called", "You"), "score": w.s.fame})
	out.sort_custom(func(a, b): return a.score > b.score)
	return out
static func _dark(w: World) -> float: return (floorf(w.s.hour / 24.0) + 8.0) * 24.0 + 5.0 # the dawn after the next night without a moon
static func dark_night(w: World, f: Dictionary) -> bool: # tonight
	return w.s.hour > f.next - 9.0 and w.s.hour < f.next - 0.5
static func _bay(w: World) -> Vector2: # a stretch of coast that nobody has ever put a name to
	var from: Array = Fate.coast(w)
	if from.is_empty(): return w.s.pois[0].pos
	var best: Vector2 = from.back().pos
	var top := -INF
	for c in from: for i in 24:
		var p: Vector2 = c.pos + Vector2.from_angle(TAU * i / 24.0) * w.far([260.0, 420.0, 620.0][i % 3])
		if absf(p.x) > w.land.hx - 150.0 or absf(p.y) > w.land.hz - 150.0: continue
		var y: float = w.land.raw(p.x, p.y)
		if y < 1.2 or y > 7.0: continue
		var wet := range(8).filter(func(k): return w.land.raw(p.x + cos(k * TAU / 8.0) * 55.0, p.y + sin(k * TAU / 8.0) * 55.0) < -0.5).size()
		if wet == 0 or wet > 5: continue
		var t := w.nearest_sett(p)
		var v: float = minf(t.pos.distance_to(p) - World.radius(t), 500.0) - y * 8.0
		if v > top:
			top = v
			best = p
	return best
static func _abed(w: World, f: Dictionary) -> void: # it was the eighth night, and you slept through it
	var here: Vector2 = w.s.get("fire", w.s.setts[0].pos)
	if not w.land.river_at(here, 45.0).is_empty() or not w.s.get("band_on", true) and w.rng.randf() < 0.5:
		f.nights -= 1
		w.log_event("fate", "They rode in the night, and went by. There are hoofmarks all round where you were sleeping.", {"fate": f.id})
		if f.nights <= 0: end(w, f, "outrun")
		return
	f["caught"] = true
	tell(w, f, "taken", {"taken": w.s.get("called", "Somebody")})
static func _ride(w: World, f: Dictionary, k: String) -> void:
	var list := famous(w).filter(func(x): return x.kind != "rival" or x.id != f.rival)
	if list.is_empty(): return
	var top: Dictionary = list[0]
	if top.kind == "you" and k == "rise": top = list[1] if list.size() > 1 else top
	if top.kind == "you":
		if not Fate.active(Fate.by_id(w, "double")) if not Fate.by_id(w, "double").is_empty() else true:
			if not f.get("yours", false): tell(w, f, "you")
			f["yours"] = true
			return _crisis(w, f)
		return end(w, f, "undecided")
	if top.kind == "captain":
		var a: Dictionary = w.s.armies.filter(func(x): return x.id == top.id)[0]
		f.guests.append({"name": top.name, "what": "captain", "nation": a.nation})
		f["at"] = w.nearest_sett(a.pos).id
		Captains.give(w, a, Captains.make(w, a.nation, 1))
	else:
		var q := Rivals.by_id(w, top.id)
		q.state = "gone"
		q.until = INF
		f.guests.append({"name": q.name, "what": "rival", "id": q.id})
		f["at"] = q.at
	f.acts += 1
	tell(w, f, k, {"taken": top.name}, {"sid": f.at})
	if f.guests.size() >= 3: _crisis(w, f)

# the Bought Death
static func _instead(w: World, f: Dictionary, sid: int) -> String: # somebody that there was nothing the matter with
	var folk: Array = Folk.town(w, sid).people.filter(func(p): return p.state == "here" and p.age >= 55 and not p.has("clue"))
	if folk.is_empty(): folk = Folk.town(w, sid).people.filter(func(p): return p.state == "here" and p.age >= 30 and not p.has("clue"))
	if folk.is_empty(): folk = [{"name": "an old man", "none": true}]
	var p: Dictionary = _some(w, folk)
	if not p.has("none"): Folk.dead(w, p, "in the night, with nothing the matter")
	f.get_or_add("gone", []).append({"name": p.name, "sid": sid})
	return p.name
## You have fallen, and have woken up. {hours, hp, say}: what it cost, and who paid.
static func fell(w: World, sid: int) -> Dictionary:
	if Shore.here(w): return {}
	var how: String = w.s.get("bargain", "") # what you agreed, in the end, at home
	if how == "stop": return {"hours": 14.0, "hp": 0.35, "say": "It was a near thing. Nobody asked for it to be any nearer."}
	var f := Fate.by_id(w, "bought")
	if f.is_empty() or f.stage == "resolved" and how != "keep": return {}
	var who := _instead(w, f, sid)
	if how == "keep": return {"say": "%s died in the night, at %s. There was nothing the matter with them." % [who, w.s.setts[sid].name]}
	if not Fate.at_least(f, "named"): return {}
	if Fate.active(f): f.at = sid
	return {"say": line(w, f, "again", {"dead": who, "town": w.s.setts[sid].name})}

# the Quarrel of Victors
static func _two(w: World, f: Dictionary) -> void:
	var live := Realms.living(w)
	var a: int = w.s.player_nation if w.s.player_nation >= 0 and not w.nation(w.s.player_nation).has("fallen") else live[0].id
	var best := {}
	for t in w.s.setts: if t.owner == a: for n in w.links[t.id]:
		var o: Dictionary = w.s.setts[n]
		if o.owner == a: continue
		var v: float = Court.tie(w, a, o.owner).trust + o.type * 0.12 + (0.2 if o.type == 1 else 0.0)
		if best.is_empty() or v > best.v: best = {"sid": n, "b": o.owner, "v": v}
	if best.is_empty(): # there is only one flag left, and two people who carried it
		var t := _least(w.s.setts.filter(func(x): return x.type == 1), func(x): return x.garrison)
		best = {"sid": t.id, "b": a}
	f.merge({"a": a, "b": best.b, "at": best.sid, "names": []}, true)
	var mine: Array = w.s.armies.filter(func(x): return x.nation == a and not x.get("patrol", false))
	var theirs: Array = w.s.armies.filter(func(x): return x.nation == best.b and not x.get("patrol", false) and not x in mine.slice(0, 1))
	for list in [mine, theirs]:
		list.sort_custom(func(x, y): return x.captain.wins + x.captain.rank > y.captain.wins + y.captain.rank)
		f.names.append(list[0].captain.name if not list.is_empty() else "Captain %s" % World._LAST[(f.names.size() * 7 + int(w.s.seed)) % 20])
	if f.names[0] == f.names[1]: f.names[1] = "Captain %s" % World._LAST[int(w.s.seed) % 20]
	tell(w, f, "rise", {}, {"sid": f.at})
static func _war(w: World, f: Dictionary) -> void:
	f["war"] = w.s.hour
	if f.a == f.b:
		var land := [f.at]
		for n in w.links[f.at]: if land.size() < 4 and n != w.nation(f.a).get("capital", -1): land.append(n)
		f.b = Realms.found(w, "%s's Half" % String(f.names[1]).split(" ")[-1], "Other", Color(0.62, 0.4, 0.3), land, f.names[1])
	w.s.truces.erase(Realms.pair(f.a, f.b))
	w.s["epilogue"] = true
	tell(w, f, "war", {}, {"sid": f.at})

# the Grudge Court
static func grievances(w: World, h: Dictionary) -> Array: # whoever has something to say about you
	var out := []
	for k in w.s.get("folk", {}): for p in w.s.folk[k].people: if p.regard <= -12.0 and p.state != "dead" and out.size() < 7: out.append(p.name)
	for q in w.s.rivals: if q.regard <= -10.0 and q.state != "dead" and out.size() < 9: out.append(q.name)
	for c in w.s.get("cases", []): if c.get("look", -1) == 0 and c.get("state", "") != "closed" and out.size() < 10: out.append("the baker at %s" % w.s.setts[c.sid].name)
	for i in mini(int(h.get("dread", 0.0) / 12.0), 3): out.append(["A soldier you let go", "A widow with a string", "The man at the toll-house"][i])
	return out

# ---------------------------------------------------------------- what the player's side knows and this does not
static func note(w: World, h: Dictionary) -> void: # every dawn
	w.s["called"] = h.name
	w.s["band_on"] = not Relics.worn(w).is_empty()
	w.s["fame"] = h.get("renown", 0.0) + h.level * 3.0 + h.get("deeds", []).size() * 1.5
	var b := Fate.by_id(w, "bought")
	if not b.is_empty() and b.stage != "resolved":
		b["who_waits"] = h.get("waits", {}).get("who", "nobody")
		b["home"] = h.get("waits", {}).get("sid", -1)
	var g := Fate.by_id(w, "grudge")
	if not g.is_empty() and Fate.active(g): g["list"] = grievances(w, h)
	if w.s.get("shares", -1.0) >= 0.0 and w.s.hour >= w.s.shares:
		w.s.shares = w.s.hour + 192.0
		h.gold += SHARE

# ---------------------------------------------------------------- where you can walk up to it
static func near(w: World, me: Vector2) -> Array: # the nearest of them, as Occasion wants it
	var best := {}
	for s in spots(w): if s.pos.distance_to(me) < (240.0 if best.is_empty() else best.pos.distance_to(me) - 0.5): best = s
	return [] if best.is_empty() else [{"id": best.scene, "scene": best.scene, "fate": best.fate, "at": "old", "pos": best.pos, "sid": -1}]
static func still(w: World, p: Vector2) -> bool: # nobody begins anything near one of these
	if not w.s.has("fates") or Shore.here(w): return false
	for f in w.s.fates: if f.id in ["tenant", "hunt", "victors", "bought", "grudge"] and Fate.active(f):
		var s := spot(w, f)
		if not s.is_empty() and s.pos.distance_to(p) < 170.0: return true
	return false
static func spots(w: World) -> Array: # [{fate, scene, pos, text}]
	if Shore.here(w): return []
	var out := []
	for f in Fate.all(w): if has(f.id) and Fate.active(f):
		var s := spot(w, f)
		if f.id == "hands" and Fate.found(f).size() >= 5 and not f.get("sure", false):
			var see := Story.court(w)
			if _calm(see) and World.daylight(w.s.hour): out.append({"fate": f.id, "scene": "old_roll", "pos": see.pos, "text": "Look yourself up in the old roll, at %s" % see.name})
		if not s.is_empty(): out.append({"fate": f.id, "scene": "old_" + f.id}.merged(s))
	return out
static func _beside(w: World, f: Dictionary, t: Dictionary, gap: float, low: bool) -> Vector2: # a level field outside a town, or the water's edge
	if f.get("beside", {}).get("sid", -1) == t.id: return f.beside.pos
	var best: Vector2 = t.pos + Vector2(World.radius(t) + gap, 0).rotated(t.id)
	var top := INF
	for k in 48:
		var p: Vector2 = t.pos + Vector2(World.radius(t) + gap + (k % 3) * 22.0, 0).rotated(t.id + k * TAU / 48.0)
		if absf(p.x) > w.land.hx - 90.0 or absf(p.y) > w.land.hz - 90.0: continue
		var y: float = w.land.raw(p.x, p.y)
		if y < 1.4 or not w.land.river_at(p, 10.0).is_empty(): continue
		var bad := y * (0.5 if low else 0.02)
		for o in [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9)]: bad += absf(w.land.raw(p.x + o.x, p.y + o.y) - y)
		if bad < top:
			top = bad
			best = p
	f["beside"] = {"sid": t.id, "pos": best}
	return best
static func spot(w: World, f: Dictionary) -> Dictionary: # {pos, text, script}
	var h: float = fmod(w.s.hour, 24.0)
	var t: Dictionary = w.s.setts[f.at] if f.has("at") else {}
	match f.id:
		"quiet": return {"pos": t.pos, "text": "Go and see what is the matter with %s" % t.name} if t.county in f.pale and _calm(t) else {}
		"tenant":
			if not t.id in f.out: return {}
			return {"pos": t.pos, "text": "Be in %s tonight, by yourself, and leave the door open" % t.name} if w.s.hour > f.due - 11.0 and w.s.hour < f.due and (h > 18.0 or h < 5.0) else {}
		"prophet": return {"pos": w.s.setts[f.home].pos, "text": "Talk to Wenna Stile at %s" % w.s.setts[f.home].name} if h > 6.0 and h < 22.0 else {}
		"regent": return {"pos": t.pos, "text": "Go and look at the crown, in the square at %s" % t.name} if h > 7.0 and h < 19.0 and _calm(t) else {}
		"ledger": return {"pos": t.pos, "text": "See what the queue is for, in %s" % t.name} if not f.took.is_empty() and h > 7.0 and h < 20.0 and _calm(t) else {}
		"hunt": return {"pos": f.bay, "text": "There is a village with a small harbour"} if f.get("caught", false) else {}
		"hands": return {"pos": t.pos, "text": "They would like to see you at %s" % t.name} if h > 7.0 and h < 21.0 and _calm(t) else {}
		"bought":
			var home: int = f.get("home", -1)
			if home >= 0 and f.get("who_waits", "nobody") != "nobody": return {"pos": w.s.setts[home].pos, "text": "Go home to %s, after dark" % w.s.setts[home].name} if h > 18.0 or h < 5.0 else {}
			var g: Array = w.s.pois.filter(func(q): return q.kind == "barrow")
			return {"pos": g[posmod(int(w.s.seed), g.size())].pos + Vector2(0, 52), "text": "There is somebody by the barrow with a number on their wrist"} if not g.is_empty() and (h > 18.0 or h < 5.0) else {}
		"victors": return {"pos": _beside(w, f, t, 55.0, false), "text": "There is a table in a field outside %s" % t.name} if not f.has("war") and h > 7.0 and h < 21.0 else {}
		"grudge": return {"pos": _beside(w, f, t, 40.0, true), "text": "They are sitting, outside %s" % t.name} if h > 8.0 and h < 19.0 else {}
		"reply": return {"pos": t.pos, "text": "The envoy is waiting at %s" % t.name} if h > 6.0 and h < 22.0 and _calm(t) else {}
	return {}

# ---------------------------------------------------------------- and what you did there
static func did(w: World, f: Dictionary, what: String, h := {}, sid := -1) -> Dictionary: # {gold, inf, honour, dread, renown, rest, hours, say}. sid: the town that it was done in, if that is somewhere else
	if f.stage == "resolved" or not Fate.active(f): return {}
	if h.is_empty(): h = {"gold": 0, "influence": 0.0, "honour": 0.0, "dread": 0.0}
	var t: Dictionary = w.s.setts[sid] if sid >= 0 else w.s.setts[f.at] if f.has("at") else {}
	match f.id + ":" + what:
		"quiet:woke": wake(w, f, t.county, 2)
		"quiet:bells":
			wake(w, f, t.county)
			return {"hours": 2.0, "say": "By the third one there were eleven people in the street in their nightshirts. All of them had something to say."}
		"quiet:wedding":
			wake(w, f, t.county)
			return {"hours": 6.0, "gold": -60, "say": "Somebody's uncle sang. Somebody's other uncle asked him to stop."}
		"quiet:argue":
			wake(w, f, t.county)
			t["mood"] = maxf(t.get("mood", 0.5) - 0.15, 0.0)
			return {"hours": 1.0, "honour": -1.0, "say": "It was only a hand's breadth. It has been a hand's breadth since their grandmothers were alive."}
		"quiet:party":
			h.gold = h.gold - 200
			for c in f.pale.duplicate(): wake(w, f, c)
			for x in w.s.setts: x["mood"] = minf(x.get("mood", 0.5) + 0.1, 1.0)
			f.at = t.id
			end(w, f, "woken")
			return {"hours": 10.0}
		"quiet:war":
			for c in f.pale: f.at = w.s.counties[c].seat
			for k in w.s.truces.keys(): if w.s.truces[k] != INF and not w.s.has("peace"): w.s.truces.erase(k)
			end(w, f, "war")
			return {"honour": -12.0}
		"tenant:out":
			if not t.id in f.out: f.out.append(t.id)
			t["empty"] = f.due + 8.0
			return {"hours": 8.0, "say": "They have all gone, over the hill, with the good chairs on their backs. An old man has gone back for the cat. It is very quiet. You could sit up for it. Somebody ought to."}
		"tenant:chain":
			f.chains += 1
			f.get_or_add("links", []).append(t.id)
			f["chained"] = f.chains >= 3
			return {"hours": 5.0, "gold": -120, "say": "It is all the chain that there was, and somebody's gate."}
		"tenant:fetched":
			end(w, f, "fetched")
			return {"hours": 9.0, "honour": 6.0}
		"tenant:down":
			var near: Array = w.s.armies.duplicate()
			var at_ := where(w, f)
			near.sort_custom(func(a, b): return a.pos.distance_to(at_) < b.pos.distance_to(at_))
			for a in near.slice(0, 2): a.men *= 0.6
			end(w, f, "down")
		"tenant:asleep":
			Sleep.stir(w, t.county, 0.4)
			end(w, f, "asleep")
			return {"honour": 10.0}
		"tenant:ran": _comes(w, f)
		"prophet:told":
			var at_: int = f.home
			if Tale.on(w):
				Book.sign(w, {"who": "Wenna Stile", "note": "I can do Reachdays.", "sid": at_})
				for i in 11: Book.sign(w, {"who": Hamlets.title(w.s.hamlets[posmod(i * 7 + int(w.s.seed), w.s.hamlets.size())]) if not w.s.hamlets.is_empty() else "A hamlet", "note": "She said that you would want somebody.", "sid": at_})
				Book.sign(w, {"who": "The miller's son", "note": "Not the same night as any of them.", "sid": at_})
			for s in f.with: w.s.setts[s]["mood"] = 1.0
			f.at = at_
			end(w, f, "told")
			return {"honour": 8.0}
		"prophet:laws":
			f.at = f.home
			for s in f.with: w.s.setts[s]["mood"] = 0.9
			end(w, f, "laws")
			return {"honour": 5.0, "hours": 9.0}
		"prophet:crushed":
			f.at = f.home
			for s in f.with:
				w.s.setts[s]["mood"] = 0.1
				w.s.setts[s].food *= 0.7
			for s in f.with.slice(0, 3): Folk.stormed(w, w.s.setts[s], true)
			end(w, f, "crushed")
			return {"honour": -20.0, "dread": 14.0}
		"regent:coach":
			f.coach += 1
			for x in w.s.setts: if x.owner == f.nid: x["mood"] = minf(x.get("mood", 0.5) + 0.05, 1.0)
			return {"hours": 3.0}
		"regent:laugh":
			f["laughed"] = true
			var g := Story.good(w)
			if not g.is_empty(): g["mood"] = 1.0
			if Tale.on(w): Tale.mark(w, "isaude_laughed")
		"regent:still":
			var live := Realms.living(w)
			for a in live: for b in live: if a.id < b.id and w.at_war(a.id, b.id) and (a.id == f.nid or b.id == f.nid or w.rng.randf() < 0.5): Realms.sign_truce(w, a.id, b.id, 26.0, "because he looked at us")
			end(w, f, "still")
			return {"honour": 6.0}
		"regent:exposed":
			for x in w.s.setts: if x.owner == f.nid: x["mood"] = maxf(x.get("mood", 0.5) - 0.3, 0.0)
			Court.of(w, f.nid).weary = minf(Court.of(w, f.nid).weary + 0.25, 1.0)
			end(w, f, "exposed")
			return {"inf": 15.0, "honour": -4.0}
		"regent:home":
			for x in w.s.setts: if x.owner == f.nid: x["mood"] = minf(x.get("mood", 0.5) + 0.1, 1.0)
			end(w, f, "home")
			return {"honour": 6.0}
		"ledger:trusted":
			_give_back(w, f)
			for x in w.s.setts: x.trade = minf(x.trade + 0.15, 1.0)
			end(w, f, "trusted")
			return {"honour": 6.0}
		"ledger:run":
			tell(w, f, "run")
			_give_back(w, f)
			for x in w.s.setts:
				x.trade = 0.0
				x["mood"] = maxf(x.get("mood", 0.5) - 0.12, 0.0)
			end(w, f, "run")
			return {"gold": -int(h.gold * 0.4)}
		"ledger:shares":
			if h.gold < 150: return {"say": "It comes to a hundred and fifty. You have not got a hundred and fifty."}
			w.s["shares"] = w.s.hour + 192.0
			end(w, f, "shares")
			return {"gold": -150, "honour": -8.0}
		"ledger:audited":
			_give_back(w, f)
			end(w, f, "audited")
		"ledger:buy":
			if not t.id in f.took: return {}
			var to: int = f.was[t.id]
			if w.nation(to).has("fallen"): to = w.nearest_sett(t.pos, func(x): return x.owner != f.nid).get("owner", to)
			f.took.erase(t.id)
			w.set_owner(t.id, to)
			t["mood"] = minf(t.get("mood", 0.5) + 0.2, 1.0)
			return {"gold": -(90 + 60 * int(t.type)), "honour": 3.0, "say": "The clerk gives you a receipt. The garrison changes its flag back, and then stands about, not sure who to thank."}
		"ledger:read":
			f["read"] = true
			for c in f.clues: if not c.found and Fate.found(f).size() < 8: Fate.find(w, f, c)
			return {"hours": 4.0, "say": "She has kept every page. The ninth one has been folded so often that it has come in half."}
		"hunt:alone":
			end(w, f, "hidden")
			return {"honour": 4.0}
		"hunt:stay": return {"hours": 72.0, "rest": true}
		"hunt:berta":
			f.told += 1
			f.inns.append(t.id)
			if f.told >= ASKED:
				if Tale.on(w) and People.here(w, "berta"): People.remember(w, "berta", "You told everybody that it was her. She had to go out in the middle of the night. She says that the horses wanted feeding", 6.0)
				end(w, f, "berta")
				w.s["fame"] = 0.0
			return {"hours": 2.0, "say": ["By the third time through, it was a very good story.", "The innkeeper has begun to tell it to you."][mini(f.told - 1, 1)]}
		"hunt:night":
			f.nights -= 1
			if f.nights <= 0: end(w, f, "outrun")
			else: return {"say": ["That was the second night. You have some of your breath back.", "That was one night. They took off their hats to you. *Until the next one.*"][clampi(f.nights - 1, 0, 1)]}
		"hunt:caught": f["caught"] = true
		"hunt:harbour": end(w, f, "harbour")
		"hands:renounced":
			for x in w.s.setts: x["mood"] = minf(x.get("mood", 0.5) + 0.04, 1.0)
			end(w, f, "renounced")
			return {"honour": 14.0}
		"hands:rule":
			w.s["warrant"] = w.s.get("warrant", 70.0) - 40.0
			var cap: Dictionary = w.s.setts[w.nation(w.s.player_nation).get("capital", f.at)] if w.s.player_nation >= 0 else t
			if w.s.player_nation >= 0:
				w._raise(w.s.player_nation, "Imperial Guard", cap, 600.0, 24.0)["supply"] = 90.0
				for n in Realms.living(w): if n.id != w.s.player_nation: Court.recall(w, w.s.player_nation, n.id, "you held out your hand for a crown", -0.18)
			end(w, f, "rule")
			return {"honour": -18.0, "dread": 16.0, "inf": 40.0}
		"hands:rewritten":
			w.s["warrant"] = 95.0
			for n in Realms.living(w): if w.s.player_nation >= 0 and n.id != w.s.player_nation: Court.recall(w, w.s.player_nation, n.id, "you were offered all of it, and had a word put in instead", 0.12)
			end(w, f, "rewritten")
			return {"honour": 16.0}
		"bought:stop", "bought:all", "bought:keep":
			w.s["bargain"] = what
			if what == "all": for c in w.s.counties.size(): Sleep.stir(w, c, 0.1)
			end(w, f, what)
			return {"honour": {"stop": 8.0, "all": 12.0, "keep": -14.0}[what], "hours": 8.0}
		"victors:one", "victors:two":
			var to: int = f.a if what == "one" else f.b
			var other: int = f.b if what == "one" else f.a
			if t.owner != to: w.set_owner(t.id, to)
			if to != other:
				w.s.truces[Realms.pair(to, other)] = INF
				Court.recall(w, to, other, "%s was given away, over a dinner" % t.name, -0.25)
			end(w, f, what)
		"victors:split":
			t.trade = 0.0
			t["mood"] = 0.25
			if f.a != f.b: w.s.truces[Realms.pair(f.a, f.b)] = INF
			end(w, f, "split")
		"victors:asked":
			var home: int = t.home if not w.nation(t.home).has("fallen") else t.owner
			if t.owner != home: w.set_owner(t.id, home)
			t["mood"] = 1.0
			if f.a != f.b:
				w.s.truces[Realms.pair(f.a, f.b)] = INF
				Court.recall(w, f.a, f.b, "you both went to supper", 0.15)
			end(w, f, "asked")
			return {"honour": 10.0}
		"victors:town":
			f["asked_town"] = true
			return {"hours": 0.5} if sid < 0 else {"hours": 4.0, "say": "They would like to be left alone. They would like *you* to go and say so."}
		"victors:salt":
			w.s.truces[Realms.pair(f.a, f.b)] = INF
			end(w, f, "salt")
			return {"hours": 12.0, "honour": 6.0}
		"grudge:paid":
			var cost: int = mini(30 * f.get("list", []).size(), int(h.gold))
			_forgive(w, 8.0)
			end(w, f, "paid")
			return {"gold": -cost, "honour": 4.0}
		"grudge:sorry":
			_forgive(w, 100.0)
			end(w, f, "sorry")
			return {"honour": 10.0, "hours": 5.0}
		"grudge:dismissed":
			w.s["warrant"] = minf(w.s.get("warrant", 70.0) + 8.0, 100.0)
			end(w, f, "dismissed")
			return {"honour": -8.0}
		"grudge:empty":
			end(w, f, "empty")
			return {"honour": 6.0}
		"reply:turns", "reply:me", "reply:crown", "reply:berta":
			w.s["fog_open"] = "The envoy's own chart"
			match what:
				"turns": for x in w.s.setts: x["mood"] = minf(x.get("mood", 0.5) + 0.1, 1.0)
				"me": w.s["warrant"] = 100.0
				"crown": w.s["far_trade"] = f.at
				"berta": if Tale.on(w): People.remember(w, "berta", "You told them to ask her. She had to be helped up afterwards. She has the recipe", 8.0)
			var who: Dictionary = {}
			for n in Realms.living(w): if who.is_empty() or w.s.setts.filter(func(x): return x.owner == n.id).size() > w.s.setts.filter(func(x): return x.owner == who.id).size(): who = n

			_ends_with(w, f, what, {"crown": "the crown of %s" % who.get("name", "somewhere")})
			return {"honour": 8.0 if what in ["turns", "berta"] else 0.0, "inf": 30.0 if what == "me" else 0.0}
		"reply:voice":
			var who_: String = w.nation(t.owner).name if w.nation(t.owner).get("capital", -1) == t.id else t.name
			if not who_ in f.voices: f.voices.append(who_)
			f.asked.append(t.id)
			tell(w, f, "voice", {"voice": who_}, {"sid": t.id})
			return {"hours": 2.0, "say": line(w, f, "voice", {"voice": who_})}
		"hands:sure": f["sure"] = true
		_: push_error("Nobody does that: %s %s" % [f.id, what])
	return {}
static func _ends_with(w: World, f: Dictionary, how: String, more: Dictionary) -> void:
	Fate.settle(w, f, how, String(words(f.id).ends[how]).format(names(w, f).merged(more, true)).replace("*", ""))
	w.s.version += 1
static func _forgive(w: World, by: float) -> void:
	for k in w.s.get("folk", {}): for p in w.s.folk[k].people: if p.regard < 0.0: p.regard = minf(p.regard + by * 2.0, 0.0)
	for q in w.s.rivals: if q.regard < 0.0: q.regard = minf(q.regard + by, 0.0)
static func _let_go(w: World, f: Dictionary, how: String) -> void: # whatever it had hold of
	match f.id:
		"tenant": for t in w.s.setts: if t.id in f.get("flat", []): t.erase("silent")
		"prophet": for t in w.s.setts: t.erase("plough")
		"hunt":
			for g in f.get("guests", []) if how != "hidden" else []: if g.what == "rival":
				var q := Rivals.by_id(w, g.id)
				q.state = "free"
				q.until = w.s.hour
			f["caught"] = false
			if how in ["harbour", "stopped"] and f.guests.any(func(g): return g.what == "captain"): # and they would like their hosts back
				for g in f.guests: if g.what == "captain":
					var hosts: Array = w.s.armies.filter(func(a): return a.nation == g.nation and a.has("captain") and a.captain.rank <= 1 and a.state != "fight")
					if not hosts.is_empty(): Captains.give(w, hosts[0], Captains.make(w, g.nation, 3).merged({"name": g.name}, true))

# ---------------------------------------------------------------- somebody else got there first
static func rival(w: World, f: Dictionary, q: Dictionary) -> bool: # false: they are not going to be able to do that
	if f.id == "hunt" and f.get("yours", false): return false # it is you that they are coming for
	match f.id:
		"quiet": for c in f.pale.duplicate(): wake(w, f, c)
		"ledger": _give_back(w, f)
		"bought": w.s["bargain"] = "stop"
		"victors": if f.has("war"): w.s.truces[Realms.pair(f.a, f.b)] = INF
		"tenant": for a in w.s.armies.slice(0, 2): a.men *= 0.75
		"reply": w.s["fog_open"] = "%s's chart" % q.name
		"grudge": _forgive(w, 6.0)
	end(w, f, "rival")
	return true

# ---------------------------------------------------------------- what is next, in a line
static func goal(w: World, f: Dictionary, ask: Dictionary) -> Dictionary: # {text, pos}, or {} to go on asking people
	var n := Fate.found(f).size()
	var s := spot(w, f)
	var t: Dictionary = w.s.setts[f.at] if f.has("at") else {}
	match f.id:
		"quiet":
			if f.noise >= 4: return {"text": "Hold the loudest party in the history of the world, in any city  [J]"}
			if f.pale.is_empty(): return {"text": "It is awake, for now. Make some more noise  [J]"}
			return {"text": "Make some noise in %s. %d countie%s gone pale" % [t.name, f.pale.size(), "s have" if f.pale.size() > 1 else " has"], "pos": t.pos} if s.is_empty() else s
		"tenant":
			if not s.is_empty(): return s
			var days := maxi(ceili((f.due - w.s.hour) / 24.0), 0)
			return {"text": "%s %s, in %d day%s" % ["Get everybody out of" if not t.id in f.out else "Be there when it comes to", t.name, days, "" if days == 1 else "s"], "pos": t.pos}
		"prophet", "regent", "ledger", "victors", "grudge", "reply":
			var late: String = "" if not f.has("until") else ". %d days left" % maxi(ceili((f.until - w.s.hour) / 24.0), 0)
			if f.id == "ledger" and f.took.is_empty(): return ask if not ask.is_empty() else {"text": "The clerk is on the way to %s" % t.name, "pos": t.pos}
			if f.id == "victors" and f.has("war"): return {"text": "It is too late for tables. %s and %s are at war over %s" % [f.names[0], f.names[1], t.name], "pos": t.pos}
			if n < 7 and not ask.is_empty() and Fate.STAGES.find(f.stage) < 4: return {"text": ask.text + late, "pos": ask.pos}
			if not s.is_empty(): return {"text": s.text + late, "pos": s.pos}
			var at_: Dictionary = w.s.setts[f.home] if f.id == "prophet" else t
			return {"text": "Go to %s, by daylight%s" % [at_.name, late], "pos": at_.pos}
		"hunt":
			if not s.is_empty(): return s
			if f.get("yours", false): return {"text": "They ride tonight. Find a river" if dark_night(w, f) else "They ride in %d days, and %d nights are owed. Or tell people that it was somebody else  [J]" % [maxi(ceili((f.next - w.s.hour) / 24.0), 0), f.nights]}
			var top := famous(w)
			return {"text": "Next on the list: %s" % top[0].name if not top.is_empty() and n >= 5 else ask.get("text", "Nobody knows who is next")}.merged({"pos": ask.pos} if n < 5 and not ask.is_empty() else {})
		"hands":
			if n >= 5 and not f.get("sure", false): return {"text": "Look yourself up in the old roll, at %s, by daylight" % Story.court(w).name, "pos": Story.court(w).pos}
			return s if not s.is_empty() else {"text": "Go to %s and give them an answer" % t.name, "pos": t.pos}
		"bought":
			if n < 6 and not ask.is_empty(): return ask
			if not s.is_empty(): return s
			var home: int = f.get("home", -1)
			return {"text": "Go home to %s, after dark" % w.s.setts[home].name, "pos": w.s.setts[home].pos} if home >= 0 else {"text": "Go to the barrow, after dark"}
	return {}

# ---------------------------------------------------------------- each time you put it off
static func touch(w: World, h: Dictionary, f: Dictionary, i: int, t: Dictionary) -> void:
	match f.id + str(i):
		"quiet0", "quiet2": for m in h.retinue: m["heart"] = lerpf(m.get("heart", 0.6), 0.5, 0.4)
		"quiet1", "ledger0", "ledger1", "ledger2", "grudge1": h.gold -= mini(int(h.gold * 0.12), 60)
		"tenant0", "tenant1", "hunt1": Sleep.stir(w, t.county, -0.1)
		"tenant2", "prophet0", "hands1": t.food *= 0.85
		"prophet2", "hands0", "reply0": h.influence = maxf(h.influence - 8.0, 0.0)
		"prophet1", "hunt2", "hands2", "victors2", "bought2", "grudge2": for m in h.retinue: m["heart"] = maxf(m.get("heart", 0.6) - 0.1, 0.0)
		"bought0": t["mood"] = maxf(t.get("mood", 0.5) - 0.06, 0.0)
		_: w.s["warrant"] = w.s.get("warrant", 70.0) - 5.0
