class_name Story extends RefCounted
## The big days of the three years: where they are, when they are, and what is left behind. They are written in content/story.json and content/scenes, and nothing here knows
## what any of them is about. A day that nobody came to happens without you. world.s.tale.occ = {id: {state: open | done | missed, pos, sid, h}}.
## The story never sets a number in the war. It may ask a council for something, as anybody may, and it may ask for an evening's quiet.

static func all() -> Array: return Content.file("story").days
static func entry(id: String) -> Dictionary:
	for q in all(): if q.id == id: return q
	return {}
static func now(w: World) -> float: return w.s.hour / 24.0 + w.s.get("born", 0.0) # days since the first spring
static func at(w: World, id: String) -> Dictionary: return Tale.rec(w).get_or_add("occ", {}).get(id, {})
static func dates(w: World) -> Array: # what is on now that you know of, and where: [{q, rec, text, left}]
	return open(w).filter(func(q): return q.has("call")).map(func(q): return {"q": q, "rec": at(w, q.id), "text": String(q.call).format(names(w, at(w, q.id).pos)), "left": window(w, q)[1] - now(w)})
static func open(w: World) -> Array: return all().filter(func(q): return at(w, q.id).get("state", "") == "open")
static func late(w: World) -> int: return Tale.rec(w).get("late", 0) * 96 # for whoever would rather have no clock: the third year comes round again

static func window(w: World, q: Dictionary) -> Array: # [from, to] in days. "from": [year, day of the year, hour], or whatever comes after something
	var from := -1.0
	if q.has("from"): from = q.from[0] * 96.0 + q.from[1] + q.from[2] / 24.0
	if q.has("eight"): # one of the eight days, whenever they are
		from = EightDays.when(w, q.eight[0], q.eight[1])
		return [from, from + q.get("days", 1.0)]
	if q.has("after"): # days after something was done
		var s := Tale.since(w, q.after[0])
		if s < 0.0: return [INF, INF]
		from = maxf(from, now(w) - s / 24.0 + q.after[1])
	if q.get("year", 9) >= 2 and q.has("from"): from += late(w)
	if q.has("from"): from += Tale.rec(w).get("again", {}).get(q.id, 0) * 96.0
	return [from, from + q.get("days", 1.0) if q.has("from") or not patient(w) else INF]
static func patient(w: World) -> bool: return Tale.rec(w).get("unhurried", false) # the war goes on, and the days that you miss come round again
static func ready(w: World, q: Dictionary) -> bool:
	if q.has("waits") and patient(w) and not known(w, q.waits): return false
	for k in q.get("needs", []): if not known(w, k): return false
	for k in q.get("unless", []): if known(w, k): return false
	if q.has("hours"):
		var h := fmod(w.s.hour, 24.0)
		if q.hours[0] < q.hours[1] and (h < q.hours[0] or h > q.hours[1]) or q.hours[0] > q.hours[1] and h < q.hours[0] and h > q.hours[1]: return false
	return true
static func known(w: World, k: String) -> bool: # "a|b" is either of them
	if k in ["told_nobody", "told_everyone", "told_crowns", "told_mine", "told_sold"]: return Tale.rec(w).get("told", "") == k.trim_prefix("told_")
	if k.begins_with("signed_"): return Book.count(w) >= int(k)
	if k.ends_with("_here"): return People.here(w, k.trim_suffix("_here"))
	if k.ends_with("_known"): return People.rec(w, k.trim_suffix("_known")).get("met", 0) > 0
	if k in ["four_ring", "four_many", "four_wall_ok", "four_camp_ok"]: return FourBanners.may(w, k)
	if k in ["wall_ok", "camp_ok"] or (k.begins_with("eight_") or k.begins_with("light_")) and not Tale.did(w, k): return EightDays.may(w, k)
	for x in k.split("|"): if Tale.did(w, x) or Tale.rec(w).get(x, false) is bool and Tale.rec(w).get(x, false) or People.happened(w, x): return true
	return false

static func tick(w: World) -> Array: # what has just begun
	if not Tale.on(w): return []
	var began := []
	var t := now(w)
	for q in all():
		var rec := at(w, q.id)
		if rec.get("state", "") in ["done", "missed"]: continue
		var win := window(w, q)
		if rec.is_empty():
			if t < win[0] or t >= win[1] or not ready(w, q): 
				if t >= win[1] and win[1] < INF and not q.has("after"): _pass(w, q)
				continue
			var p := place(w, q.get("at", "near"))
			if p.is_empty(): continue
			Tale.rec(w).occ[q.id] = {"state": "open", "pos": p.pos, "sid": p.sid, "h": w.s.hour}
			began.append(q)
			for x in q.get("ask", []): _petition(w, x, p.sid)
		elif t >= win[1] and not rec.get("on", false): _pass(w, q)
	return began
static func again(w: World) -> void: # not yet. The whole of the third year comes round once more, and she stands another
	var rec := Tale.rec(w)
	rec["late"] = rec.get("late", 0) + 1
	for q in all(): if q.get("year", 0) >= 2 and (at(w, q.id).get("state", "") == "missed" or q.id in ["last_call", "knock", "last_night"]):
		rec.occ.erase(q.id)
		rec.done.erase(q.id)
	for k in ["last", "ended"]: rec.erase(k)
	for k in ["ended", "ended_notyet", "last_begun"]: rec.done.erase(k)
	Roster.more(w)
static func _pass(w: World, q: Dictionary) -> void: # it went on without you
	if patient(w) and q.has("from") and q.id != "knock":
		var n: Dictionary = Tale.rec(w).get_or_add("again", {})
		n[q.id] = n.get(q.id, 0) + 1
		Tale.rec(w).occ.erase(q.id)
		if q.id == "last_night": Roster.more(w)
		return
	var rec: Dictionary = Tale.rec(w).occ.get_or_add(q.id, {"pos": Vector2.INF, "sid": -1})
	rec["state"] = "missed"
	rec["h"] = w.s.hour
	if q.has("missed") and q.get("needs", []).all(func(k): return known(w, k)) and not q.get("unless", []).any(func(k): return known(w, k)):
		apply(w, q.missed, w.s.setts[rec.sid].pos if rec.sid >= 0 else w.s.get("fire", Vector2.ZERO))
static func finish(w: World, id: String) -> void:
	at(w, id)["state"] = "done"
	at(w, id)["h"] = w.s.hour
	Tale.mark(w, id)

## Where in a world like this one such a thing would happen.
static func place(w: World, what: String) -> Dictionary: # {pos, sid}, or {} if there is nowhere just now
	if what.begins_with("eight_"): return EightDays.spot(w, what)
	if what.begins_with("four_"): return FourBanners.spot(w, what)
	var here: Vector2 = w.s.get("fire", w.s.setts[0].pos)
	var calm := func(t: Dictionary) -> bool: return t.battle < 0 and not t.has("siege")
	match what:
		"you": return {"pos": here, "sid": -1}
		"ride": return {"pos": Ride.where(w), "sid": -1} if Ride.on(w) != "" else {}
		"near": return _town(w.nearest_sett(here, calm))
		"village": return _town(w.nearest_sett(here, func(t): return t.type == 0 and calm.call(t)))
		"ours": return _town(w.nearest_sett(here, func(t): return t.owner == w.s.player_nation and calm.call(t)))
		"city": return _town(w.nearest_sett(here, func(t): return t.type == 2 and calm.call(t) and not w.at_war(t.owner, w.s.player_nation)))
		"temple": # wherever the people in white have their biggest doors
			var see := Crowns.by_kind(w, "dawnsee")
			var t := w.nearest_sett(here, func(x): return x.type == 2 and not see.is_empty() and x.owner == see.id and calm.call(x))
			return _town(t) if not t.is_empty() else place(w, "city")
		"court": return _town(court(w))
		"good": return _town(good(w))
		"cabinet": return _town(cabinet(w))
		"wall": return _town(w.s.setts[People.stage(w).wall]) if People.stage(w).has("wall") else _town(w.nearest_sett(here, func(t): return t.type > 0))
		"harbour": # where the boats lie
			var ports: Array = Shore.harbours(w).filter(func(q): return calm.call(w.s.setts[q.sid]) and not w.at_war(w.s.setts[q.sid].owner, w.s.player_nation))
			if ports.is_empty(): ports = Shore.harbours(w).filter(func(q): return calm.call(w.s.setts[q.sid])) # a boat like that is not at war with anybody
			if ports.is_empty(): return {}
			ports.sort_custom(func(a, b): return a.pos.distance_to(here) < b.pos.distance_to(here))
			return {"pos": ports[0].pos - w.s.setts[ports[0].sid].pos.direction_to(ports[0].pos) * 16.0, "sid": ports[0].sid}
		"fair": return _town(w.s.setts[People.stage(w).fair]) if People.stage(w).has("fair") else _town(w.s.setts[0])
		"ford": return ford(w)
		"last": # and there again at the end
			var o := ford(w)
			var fd: Dictionary = w.s.get("ford", {})
			if fd.has("dir"): o.pos = fd.mid + fd.dir * (fd.half + 17.0)
			return o
		"road": # not far outside the nearest gate
			var t := w.nearest_sett(here, calm)
			if t.is_empty(): return {}
			var out_: Vector2 = here - t.pos
			return {"pos": t.pos + (out_.normalized() if out_.length() > 1.0 else Vector2.RIGHT) * (World.radius(t) + 55.0), "sid": t.id}
		"bones", "tree", "arch", "stones":
			var m := Tale.marvel(w, what, here)
			return {"pos": m.pos, "sid": -1} if not m.is_empty() else {}
		"graves":
			var g: Array = w.s.get("graves", []).filter(func(x): return x.pos.distance_to(here) < w.far(2600.0))
			if g.is_empty(): return {}
			return {"pos": g.reduce(func(a, b): return b if b.pos.distance_to(here) < a.pos.distance_to(here) else a).pos, "sid": -1}
	return {}
static func _town(t: Dictionary) -> Dictionary: return {"pos": t.pos, "sid": t.id} if not t.is_empty() else {}
static func court(w: World) -> Dictionary: # where the Assize sits: no realm's capital, near the middle of everything, and it stays there
	var q := Tale.rec(w)
	if not q.has("court"):
		var best := {}
		for t in w.s.setts: if t.type == 2 and (best.is_empty() or t.pos.length() < best.pos.length()): best = t
		if best.is_empty(): best = w.nearest_sett(Vector2.ZERO)
		q["court"] = best.id
	return w.s.setts[q.court]
static func good(w: World) -> Dictionary: # the best-run city in the country, and the one who runs it
	var q := Tale.rec(w)
	if not q.has("good"):
		var some: Array = w.s.setts.filter(func(t): return t.type == 2 and t.id != court(w).id)
		if some.is_empty(): some = w.s.setts.filter(func(t): return t.id != court(w).id)
		q["good"] = some.reduce(func(a, b): return b if b.get("mood", 0.5) + b.food / 4000.0 > a.get("mood", 0.5) + a.food / 4000.0 else a).id
	return w.s.setts[q.good]
static func cabinet(w: World) -> Dictionary: # a city where there is always a party
	var q := Tale.rec(w)
	if not q.has("cabinet"):
		var not_ := [court(w).id, good(w).id]
		var here: Vector2 = w.s.get("fire", Vector2.ZERO)
		var masks := Crowns.by_kind(w, "maravel")
		var t := w.nearest_sett(here, func(x): return x.type == 2 and not x.id in not_ and (masks.is_empty() or x.owner == masks.id))
		if t.is_empty(): t = w.nearest_sett(here, func(x): return x.type == 2 and not x.id in not_)
		if t.is_empty(): t = w.nearest_sett(here, func(x): return x.type > 0 and not x.id in not_)
		q["cabinet"] = t.id if not t.is_empty() else court(w).id
	return w.s.setts[q.cabinet]
static func ford(w: World) -> Dictionary: # where you were first asked, or where you would have been
	var q := Tale.rec(w)
	if not q.has("ford"):
		q["ford"] = w.s.ford.mid if w.s.has("ford") and w.s.ford.has("mid") else Vector2.INF
		if q.ford == Vector2.INF:
			var c := People.crossing(w, w.s.setts[People.stage(w).get("fair", 0)])
			q.ford = w.land.bridges[c.i].pos if c.has("i") else w.s.setts[People.stage(w).get("fair", 0)].pos + Vector2(World.radius(w.s.setts[People.stage(w).get("fair", 0)]) + 90.0, 0)
	return {"pos": q.ford, "sid": w.nearest_sett(q.ford).id}

# ---------------------------------------------------------------- what comes of it
static func names(w: World, pos := Vector2.INF) -> Dictionary: # what a scene may call things
	var d := Tale.words(w)
	var held: Array = Tale.crew(d.held)
	var kept: Array = Tale.crew(d.kept)
	var went: Array = Tale.crew(d.went)
	var near: Dictionary = w.nearest_sett(pos if pos != Vector2.INF else w.s.get("fire", Vector2.ZERO))
	var out := {"people": d.people, "word": d.people.trim_prefix("the "), "sound": d.say, "wall_words": d.wall, "gate": d.gate, "feast": d.feast, "held": held[0], "held_trade": held[1], "held_was": d.held_was, "kept": kept[0], "kept_trade": kept[1], "went": went[0], "went_trade": went[1],
		"he": held[2], "He": held[2].capitalize(), "him": "him" if held[2] == "he" else "her", "his": "his" if held[2] == "he" else "her", "went_he": went[2], "went_him": "him" if went[2] == "he" else "her", "place": near.name, "court": court(w).name, "good": good(w).name, "cabinet": cabinet(w).name, "ford": w.s.setts[ford(w).sid].name,
		"left": str(Roster.left(w)), "left_words": spell(Roster.left(w)), "left_after": spell(Roster.left(w) - Roster.EACH), "nights_after": spell(Roster.nights(w) - 1).left(1).to_upper() + spell(Roster.nights(w) - 1).substr(1), "nights": str(Roster.nights(w)), "nights_words": spell(Roster.nights(w)), "book": str(Book.count(w)), "empty": str(96 - Book.count(w)),
		"clerk": "Linnet" if People.here(w, "linnet") else "The under-clerk", "date": Almanac.said(w), "year": str(Almanac.FIRST + Almanac.year(w)), "realm": w.nation(w.s.player_nation).name if w.s.player_nation >= 0 else "nobody", "dead": str(Graves.total(w)), "rule": d.rule, "grandmother": d.grandmother, "sum": d.sum}
	for i in 4:
		out["confess%d" % (i + 1)] = d.confess[i]
		out["ask%d" % (i + 1)] = d.creed[i][0]
		out["creed%d" % (i + 1)] = d.creed[i][1]
	for i in 6: out["rule%d" % (i + 1)] = d.rules[i]
	for k in d.get("night", {}): out["h_" + k] = d.night[k] # how the one who was held is let go
	out["bones"] = Tale.marvel(w, "bones").get("name", "the hill")
	out["People"] = String(d.people).left(1).to_upper() + String(d.people).substr(1)
	out["grandmother_says"] = d.grandmother
	out["signed_words"] = spell(Book.count(w))
	out.merge(EightDays.names(w), true)
	out.merge(FourBanners.names(w), true)
	return out
static func spell(n: int) -> String: # a hundred and eight
	n = maxi(n, 0)
	if n < 100: return "none" if n == 0 else Companies.count(n, true).to_lower()
	return ("a hundred" if n < 200 else Companies.count(n / 100, true).to_lower() + " hundred") + ("" if n % 100 == 0 else " and " + Companies.count(n % 100, true).to_lower())
static func dead(w: World, pos: Vector2, most := 5) -> Array: # the names of some of them, from round about
	var out := []
	var near: Array = w.s.setts.duplicate()
	near.sort_custom(func(a, b): return a.pos.distance_squared_to(pos) < b.pos.distance_squared_to(pos))
	for t in near:
		for p in Companies.fallen(w, t.id, 2): if out.size() < most: out.append("%s, of %s" % [p.name, t.name])
		if out.size() >= most: break
	return out
static func facts(w: World) -> Dictionary:
	var out := {}
	for k in Tale.rec(w).get("done", {}): out[k] = true
	for k in Tale.rec(w): if Tale.rec(w)[k] is bool or Tale.rec(w)[k] is String or Tale.rec(w)[k] is int: out[k] = Tale.rec(w)[k]
	for id in People.settle(w): out[id + "_here"] = People.here(w, id)
	out["signed"] = Book.count(w)
	if not out.has("rules"): out["rules"] = 0
	if not out.has("rank"): out["rank"] = 0
	out["short"] = Roster.short(w)
	out["deck"] = Tale.rec(w).get("deck", "")
	out.merge(EightDays.facts(w))
	out.merge(FourBanners.facts(w))
	return out

static func apply(w: World, x: Dictionary, pos: Vector2, h := {}) -> Dictionary: # what only the player's side can do comes back: {gold, inf, say, ..}
	for k in x.get("mark", []): Tale.mark(w, k)
	for k in x.get("set", {}): Tale.rec(w)[k] = x.set[k]
	for q in x.get("people", []): People.remember(w, q[0], q[1], q[2])
	var near := w.nearest_sett(pos)
	if x.has("mood"): for t in w.s.setts: t["mood"] = clampf(t.get("mood", 0.5) + x.mood, 0.0, 1.0)
	if x.has("mood_mine"): for t in w.s.setts: if t.owner == w.s.player_nation: t["mood"] = clampf(t.get("mood", 0.5) + x.mood_mine, 0.0, 1.0)
	if x.has("mood_here"): near["mood"] = clampf(near.get("mood", 0.5) + x.mood_here, 0.0, 1.0)
	if x.has("food"): for t in w.s.setts: t.food *= x.food
	if x.has("sleep"): for c in w.s.counties.size(): Sleep.stir(w, c, x.sleep)
	if x.has("sleep_here"): Sleep.stir(w, near.county, x.sleep_here)
	if x.has("quiet"): quiet(w, x.quiet, pos if x.get("quiet_far", 0.0) > 0.0 else Vector2.INF, x.get("quiet_far", 0.0))
	if x.has("graves"): Graves.settle_all(w, x.graves)
	if x.has("overwater"): EightDays.overwater(w, x.overwater)
	if x.has("fleet"): Fate.fleet(w, near, int(x.fleet))
	if x.has("door"): EightDays.door(w, x.door, x.get("by", "you"))
	if x.has("four"): FourBanners.did(w, x.four)
	for k in ["told", "with", "light"]: if x.has("eight_" + k): EightDays.rec(w)[k] = x["eight_" + k]
	for k in ["eight_true", "eight_kind"]: if x.has(k): Tale.rec(w)[k] = Tale.rec(w).get(k, 0) + 1
	if x.has("host"): Tale.rec(w)["rank"] = maxi(Tale.rec(w).get("rank", 0) + int(x.host), 0)
	for q in x.get("sign", []):
		var line: Dictionary = q.duplicate()
		line["who"] = String(q.get("who", "")).format(names(w, pos))
		Book.sign(w, line)
	for q in x.get("ask", []): _petition(w, q, near.id)
	if x.has("news"): News.add(w, "story", String(x.news).format(names(w, pos)), pos, {"sid": near.id})
	if x.has("log"): w.log_event("story", String(x.log).format(names(w, pos)), {"sid": near.id})
	if not h.is_empty():
		for k in ["honour", "dread"]: if x.has(k): h[k] = h.get(k, 0.0) + x[k]
		if x.has("eight"): for k in x.eight: Eight.hear(w, h, k, near.name)
	return x
static func _petition(w: World, x: Dictionary, sid: int) -> void: # anybody may ask a council for something. It will still make up its own mind
	if sid < 0: return
	var t: Dictionary = w.s.setts[sid]
	for n in w.s.nations: if (w.at_war(n.id, t.owner) if x.kind == "attack" else n.id == t.owner): w.petition(n.id, x.kind, sid, x.get("sway", 10.0))

# ---------------------------------------------------------------- a quiet evening
static func quiet(w: World, days_: float, pos := Vector2.INF, far := 0.0) -> void: Tale.rec(w)["quiet"] = {"until": w.s.hour + days_ * 24.0, "pos": pos, "far": far}
static func hushed(w: World, p: Vector2) -> bool: # nobody begins anything here tonight
	var q: Dictionary = Tale.rec(w).get("quiet", {})
	return not q.is_empty() and w.s.hour < q.until and (q.pos == Vector2.INF or q.pos.distance_to(p) < q.far) or Ride.near(w, p) or FourBanners.still(w, p) or OldTales.still(w, p) or not w.s.get("stairs", {}).is_empty() and w.s.stairs.pos.distance_to(p) < 420.0
