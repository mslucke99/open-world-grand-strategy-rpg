class_name LooseEnds extends RefCounted
## What is left over from acts two and three, and has to go somewhere: destinies that run into each other, the two quick ways to relieve an army, what the shadows do when
## the one who held them has been let go, and a government with nowhere to live. The words are in content/loose.json.
## world.s.met = [pairs], world.s.horn = {nation, host, h}, world.s.lent = the hour that shadows were let go, world.s.exile = {nation, sid, h, reports, last}
const RENT := 50
const TRUST := 3
const HORN := "Horn of the Old Host"

static func book() -> Dictionary: return Content.file("loose")

static func dawn(w: World) -> void:
	if Shore.here(w): return
	for q in book().pairs: _meet(w, q)
	_horn(w)
	if Tale.did(w, "debt_held") and not w.s.has("lent"):
		w.s["lent"] = w.s.hour
		w.log_event("story", book().lent, {})
	if w.s.has("lent") and not w.s.get("lent_back", false) and w.s.hour > w.s.lent + 24.0:
		w.s["lent_back"] = true
		w.log_event("story", book().lent_back, {})
	if Tale.did(w, "far_stood") and Tale.mark(w, "ground_said"):
		var some: Array = w.s.armies.filter(func(a): return a.nation == w.s.player_nation)
		w.log_event("story", String(book().ground).format({"town": w.nearest_sett(some[0].pos if not some.is_empty() else w.s.get("fire", Vector2.ZERO)).name}), {})
	if w.s.has("exile"): _exiles(w)

# ---------------------------------------------------------------- shadows
static func asleep(w: World) -> bool: return w.s.has("lent") and w.s.hour < w.s.lent + 24.0
static func lent(w: World) -> bool: return w.s.has("lent") and w.s.hour >= w.s.lent + 24.0 # it is not taken any more, and it costs less

# ---------------------------------------------------------------- two of them at once
static func _live(w: World, id: String) -> Dictionary:
	var f := Fate.by_id(w, id)
	return f if not f.is_empty() and f.stage in ["omens", "named", "rising", "crisis"] else {}
static func _meet(w: World, q: Dictionary) -> void:
	var key: String = "%s+%s" % [q.a, q.b]
	if key in w.s.get("met", []): return
	var a := _live(w, q.a)
	var good := {}
	if q.b == "sovereign":
		if a.is_empty() or not Fate.active(a) or not People.here(w, "isaude") or not Tale.did(w, "met_isaude"): return
		good = Story.place(w, "good")
		if good.get("sid", -1) < 0: return
	var b := _live(w, q.b) if good.is_empty() else {}
	if good.is_empty() and (a.is_empty() or b.is_empty() or not Fate.active(a) and not Fate.active(b)): return
	w.s.get_or_add("met", []).append(key)
	var n := {"town": w.nearest_sett(w.s.get("fire", Vector2.ZERO)).name, "realm": ""}
	match key:
		"hunt+double":
			if a.has("next"): a.next += 24.0 * 8.0
			if b.has("next"): b.next += 24.0 * 8.0
		"magister+quiet":
			if a.has("next"): a.next += 24.0 * 6.0
			if Fate.active(b) and not b.get("pale", []).is_empty():
				n.town = w.s.setts[w.s.counties[b.pale[0]].seat].name
				OldTales.wake(w, b, b.pale[0])
			for c in a.clues: if not c.found:
				Fate.find(w, a, c)
				break
		"fever+soldiers": for t in w.s.setts: if t.has("sick"): t.sick *= 0.6
		"regent+sovereign":
			n.realm = Crowns.plain(w, a.nid) if Crowns.on(w) else w.nation(a.nid).name.trim_prefix("The ")
			var o: int = w.s.setts[good.sid].owner
			if o != a.nid: Realms.sign_truce(w, o, a.nid, 24.0, "after a private audience")
	w.log_event("fate", String(q.say).format(n), {"fate": a.id})

# ---------------------------------------------------------------- quick ways to relieve an army
static func holds(w: World, relic: String) -> bool: # is it in our hands? Each of them belongs to a province, and somebody has to hold all of it
	var me: int = w.s.player_nation
	return me >= 0 and w.s.provinces.any(func(p): return DB.PROVINCES[p.arch].relic == relic and w.province_control(p.id, me) == p.counties.size())
static func blow(w: World, f: Dictionary) -> void: # an order is not a relief. Now somebody has to keep the horn
	var me: int = w.s.player_nation
	var at: Vector2 = w.s.pois[f.poi].pos
	var t := w.nearest_sett(at, func(x): return x.owner == me)
	var a := w._raise(me, "Old Host", t, clampf(f.rank * 0.5, 600.0, 3000.0), 90.0)
	a["heart"] = 1.0
	w.s["horn"] = {"nation": me, "host": a.id, "h": w.s.hour}
	Graves.settle_all(w, 0.3)
	Fate.settle(w, f, "horn", book().horn.yours)
	w.log_event("fate", String(book().horn.news).format({"town": t.name}), {"fate": f.id, "sid": t.id})
static func forge(w: World, f: Dictionary) -> void:
	Graves.settle_all(w, 0.5)
	Fate.settle(w, f, "forged", book().forged)
static func _horn(w: World) -> void:
	if not w.s.has("horn"): return
	var a := w.army(w.s.horn.host)
	if a.is_empty() or not holds(w, HORN): # it obeys whoever is holding it
		if not a.is_empty():
			if a.state in ["battle", "siege"] or w.s.battles.any(func(b): return a.id in b.armies or a.id in b.get("defenders", [])): return # not in the middle of one
			w.s.armies = w.s.armies.filter(func(x): return x.id != a.id)
			w.log_event("fate", book().horn.lost, {})
		w.s.erase("horn")
		return
	a["supply"] = 90.0 # they do not eat
	a["heart"] = 1.0
	var c := Sleep.county_at(w, a.pos)
	Sleep.stir(w, c, -0.04)
	if not w.s.horn.has("said") and w.s.hour > w.s.horn.h + 24.0 * 6.0:
		w.s.horn["said"] = true
		w.log_event("fate", String(book().horn.cost).format({"county": w.s.counties[c].name, "town": w.nearest_sett(a.pos).name}), {})
static func host_was(w: World) -> String: # how the old host was seen to, if it was
	var f := Fate.by_id(w, "oldhost")
	return f.get("ending", "") if not f.is_empty() and f.stage == "resolved" else ""

# ---------------------------------------------------------------- the back room
static func exile(w: World, nat: int) -> void: # you are the sword of a government in a tavern
	if w.s.winner >= 0: return
	var t := w.nearest_sett(w.s.get("fire", w.s.setts[w.nation(nat).capital].pos), func(x): return x.type >= 1 and x.battle < 0)
	if t.is_empty(): return
	w.s["exile"] = {"nation": nat, "sid": t.id, "h": w.s.hour, "reports": 0, "last": -99.0}
	w.log_event("story", say(w, "begin"), {"sid": t.id})
static func say(w: World, k: String, more := {}) -> String:
	var q: Dictionary = w.s.exile
	var n := w.nation(q.nation)
	return String(book().exile[k]).format({"realm": n.name.trim_prefix("The "), "marshal": n.marshal, "town": w.s.setts[q.sid].name}.merged(more, true))
static func _exiles(w: World) -> void: # they follow whoever will have them
	var q: Dictionary = w.s.exile
	if not w.nation(q.nation).has("fallen"): w.s.erase("exile")
	elif w.s.setts[q.sid].battle >= 0 or w.s.setts[q.sid].has("siege"): q.sid = w.nearest_sett(w.s.setts[q.sid].pos, func(x): return x.type >= 1 and x.battle < 0 and not x.has("siege")).id
static func would(w: World) -> Dictionary: # somewhere that was theirs, and is sorry that it is not
	var some: Array = w.s.setts.filter(func(t): return t.home == w.s.exile.nation and t.owner != t.home and t.battle < 0 and not t.has("siege") and t.get("mood", 0.5) < 0.6 and t.type <= 1)
	some.sort_custom(func(a, b): return a.garrison * a.get("mood", 0.5) < b.garrison * b.get("mood", 0.5))
	return some[0] if not some.is_empty() else {}
static func report(w: World, h: Dictionary) -> int:
	var q: Dictionary = w.s.exile
	if w.s.hour < q.last + 48.0: return 0
	q.last = w.s.hour
	q.reports += 1
	h.influence += 4.0
	return 12
static func back(w: World) -> bool: # a flag, a market place and five people sitting on their own boxes
	var t := would(w)
	if t.is_empty(): return false
	var q: Dictionary = w.s.exile
	var n: Dictionary = w.nation(q.nation)
	var said := say(w, "back", {"place": t.name})
	var from: int = t.owner
	n.erase("fallen")
	n.capital = t.id
	n["think"] = w.s.hour + 48.0
	if n.has("kind") and w.s.has("lost"): w.s.lost.erase(n.kind)
	for x in Realms.living(w): if not x.id in [n.id, from]: w.s.truces[Realms.pair(n.id, x.id)] = w.s.hour + 24.0 * 40.0
	var land := [t]
	for sid in w.links[t.id]:
		var x: Dictionary = w.s.setts[sid]
		if land.size() < 3 and x.home == n.id and x.owner == from and x.type <= 1 and x.battle < 0 and x.get("mood", 0.5) < 0.6: land.append(x)
	for x in land:
		w.set_owner(x.id, n.id)
		x.garrison = maxf(x.garrison, World.CAP[x.type] * 0.5)
		x["mood"] = 0.85
	var a := w._raise(n.id, "%s Host" % n.adj, t, 420.0, 60.0)
	a["heart"] = 1.0
	a["supply"] = 90.0
	w.s.player_nation = n.id
	w.s.version += 1
	w.s.erase("exile")
	w.log_event("story", said, {"sid": t.id})
	return true

# ---------------------------------------------------------------- people who came to you about the same thing
static func table(w: World, sid: int) -> String: # they have found each other, at one inn
	for f in Callers.all(w):
		if f.has("table") and f.table != sid or not book().tables.has(f.id): continue
		var asked: Array = f.get("asked", [])
		if not ("first" in asked and "named" in asked) or f.has("table") and w.s.hour > f.table_h + 20.0: continue
		if not f.has("table"):
			f["table"] = sid
			f["table_h"] = w.s.hour
		return book().tables[f.id]
	return ""
