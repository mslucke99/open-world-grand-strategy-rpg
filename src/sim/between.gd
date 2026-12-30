class_name Between extends RefCounted
## What the country is doing when the war is not looking: a question for each county, a door in each capital, and one day for each realm. They are written in content/between, a file
## to a story, and nothing here knows what any of them is about. {q, where, sign, rumour, who, steps, ends, days, alone}. A step is a scene of the usual kind, shortly written.
## world.s.between = {id: {sid, other, state: quiet | asked | done, step, next, h, notes: [[h, text]], end}}. A thing that nobody came to goes on without you.
const HANDS := ["sit", "seat", "sleep", "mend", "write", "count", "test", "hide", "lean", "both", "feed", "tuck", "wring", "rub", "hips", "hold", "pull", "up", "wave", "hammer", "lie"]
const HATS := ["kettle", "hood", "straw", "old", "fur"]
const CUTS := ["short", "beard", "bald", "long", "braid", "scarf", "cap"]

static var _all: Array = []
static func all() -> Array: # as written, with their names on
	if _all.is_empty():
		for x in Content.all("between"):
			var q: Dictionary = Content.file(x).duplicate()
			q["id"] = x.get_file()
			_all.append(q)
		var few: Dictionary = Content.file("small")
		for k in few: # a few minutes each, and nobody asks you to do anything
			var q: Dictionary = few[k].duplicate()
			var x := {"at": q.get("at", "square"), "beats": q.beats, "set": q.get("set", {}), "does": q.get("does", {})}
			for a in ["hours", "on", "near"]: if q.has(a): x[a] = q[a]
			_all.append({"id": "small_" + k, "small": true, "where": q.where, "who": {} if q.who.has("*") else q.who, "steps": [x], "ends": {}})
	return _all
static func _small(id: String) -> bool: return id.begins_with("small_")
static func entry(id: String) -> Dictionary:
	for q in all(): if q.id == id: return q
	return {}
static func on(w: World) -> bool: return Tale.on(w)
static func rec(w: World, id: String) -> Dictionary: return settle(w).get(id, {})

# ---------------------------------------------------------------- where each of them is
static func settle(w: World) -> Dictionary:
	var out: Dictionary = w.s.get_or_add("between", {})
	if Shore.here(w): return out
	var used := {}
	var counties := {}
	for id in out:
		used[out[id].sid] = true
		if not _small(id): counties[w.s.setts[out[id].sid].county] = true
	for q in all():
		if q.has("shape") or out.has(q.id) or w.s.get("between_none", {}).has(q.id): continue # the war finds its own places
		var some := _fit(w, q.where, used)
		if some.is_empty(): # there is no such place in this country
			w.s.get_or_add("between_none", {})[q.id] = true
			continue
		if q.has("small"):
			var t: Dictionary = some[absi(hash([w.s.seed, q.id])) % some.size()]
			used[t.id] = true
			out[q.id] = {"sid": t.id, "state": "quiet", "step": 0, "next": 0.0, "h": w.s.hour, "notes": []}
			continue
		if not q.where.get("capital", false):
			var fresh := some.filter(func(t): return not counties.has(t.county))
			if not fresh.is_empty(): some = fresh
		var t: Dictionary = some[absi(hash([w.s.seed, q.id])) % some.size()]
		used[t.id] = true
		if not q.where.get("capital", false): counties[t.county] = true
		var r := {"sid": t.id, "state": "quiet", "step": 0, "next": 0.0, "h": w.s.hour, "notes": []}
		if q.where.has("other"): r["other"] = _other(w, t, q.where.other)
		out[q.id] = r
	return out
static func _fit(w: World, x: Dictionary, used: Dictionary) -> Array:
	var realm := Crowns.by_kind(w, x.get("kind", ""))
	if x.get("capital", false): return [w.s.setts[realm.capital]] if not realm.is_empty() else []
	var types: Array = x.get("type", [0, 1, 2]).map(func(n): return int(n))
	var some: Array = w.s.setts.filter(func(t): return not used.has(t.id) and t.type in types and not _is_capital(w, t.id))
	if x.has("kind"):
		var own := some.filter(func(t): return not realm.is_empty() and t.home == realm.id)
		var suits := own.filter(func(t): return _ground(w, t, x.get("ground", "")))
		if not suits.is_empty(): return suits
		if not own.is_empty() and x.get("loose", false): return own
		if not x.has("or"): return []
	var ground: String = x["or"] if x.has("kind") else x.get("ground", "")
	if ground == "high": # as high as anybody lives here
		some.sort_custom(func(a, b): return w.land.raw(a.pos.x, a.pos.y) > w.land.raw(b.pos.x, b.pos.y))
		return some.slice(0, 8)
	var near := some.filter(func(t): return _ground(w, t, ground))
	return near if not near.is_empty() or not x.get("loose", false) else some
static func _is_capital(w: World, sid: int) -> bool: return w.s.nations.any(func(n): return n.capital == sid)
static func _ground(w: World, t: Dictionary, what: String) -> bool:
	match what:
		"coast": return Crowns.coastal(w, t.id)
		"high": return w.land.raw(t.pos.x, t.pos.y) > 30.0
		"wood": return w.land.rough_biome(t.pos.x, t.pos.y) == Land.Biome.WOODLAND # a war can be thought through with no ground
		"low": return w.land.raw(t.pos.x, t.pos.y) < 24.0
		"river": return not People.crossing(w, t).is_empty() or not w.land.river_at(t.pos, 160.0).is_empty()
		"border": return w.links[t.id].any(func(n): return w.s.setts[n].home != t.home)
	return true
static func _other(w: World, t: Dictionary, x: Variant) -> int: # the second place that it is about
	var want: String = x if x is String else x.get("is", "near")
	var ok := func(o: Dictionary) -> bool:
		if o.id == t.id: return false
		match want:
			"village": return o.type == 0
			"town": return o.type > 0
			"foreign": return o.home != t.home and o.type > 0
			"foreign_village": return o.home != t.home and o.type == 0
			"home": return o.home == t.home and o.type == 2
		return true
	var got := w.nearest_sett(t.pos, ok)
	return got.get("id", t.id)

# ---------------------------------------------------------------- what somebody notices
static func open(w: World) -> Array: return settle(w).keys().filter(func(id): return w.s.between[id].state == "asked") if on(w) else []
static func closed(w: World) -> Array: return settle(w).keys().filter(func(id): return w.s.between[id].state == "done" and w.s.between[id].get("you", false)) if on(w) else []
static func calm(t: Dictionary) -> bool: return t.battle < 0 and not t.has("siege")
static func arrive(w: World, sid: int) -> String: # you walk in, and there is something odd about it. Said once
	if not on(w): return ""
	for id in settle(w):
		var r: Dictionary = w.s.between[id]
		if _small(id) or r.sid != sid or r.state != "quiet" or not calm(w.s.setts[sid]) or not _due(w, entry(id)): continue
		return ask(w, id)
	return ""
static func _due(w: World, q: Dictionary) -> bool: return not q.has("from") # a realm's day keeps its own time
static func ask(w: World, id: String) -> String: # from now on you are wondering about it
	var r := rec(w, id)
	var q := entry(id)
	r["state"] = "asked"
	r["h"] = w.s.hour
	r["step"] = 0
	r["next"] = 0.0
	r["notes"] = []
	var text := String(q.sign).format(names(w, id))
	note(w, id, text)
	return text
static func note(w: World, id: String, text: String) -> void: rec(w, id).notes.append([w.s.hour, text.format(names(w, id))])
static func rumours(w: World, sid: int) -> Array: # what a tavern has heard about: the nearest two that you have not
	if not on(w): return []
	var here: Vector2 = w.s.setts[sid].pos
	var some := settle(w).keys().filter(func(id): return w.s.between[id].state == "quiet" and w.s.between[id].sid != sid and entry(id).has("rumour") and calm(w.s.setts[w.s.between[id].sid]))
	some.sort_custom(func(a, b): return w.s.setts[w.s.between[a].sid].pos.distance_to(here) < w.s.setts[w.s.between[b].sid].pos.distance_to(here))
	return some.slice(0, 2).map(func(id): return {"text": "\"%s\"" % String(entry(id).rumour).format(names(w, id)), "sid": w.s.between[id].sid})
static func names(w: World, id: String) -> Dictionary:
	var r := rec(w, id)
	var t: Dictionary = w.s.setts[r.sid]
	var o: Dictionary = w.s.setts[r.get("other", r.sid)]
	var foes: Array = w.s.nations.filter(func(n): return n.id != t.owner and w.at_war(n.id, t.owner) and not n.has("fallen"))
	var out := {"place": t.name, "other": o.name, "county": w.s.counties[t.county].name, "holder": w.nation(t.owner).name, "adj": w.nation(t.owner).adj, "home": w.nation(t.home).name, "home_adj": w.nation(t.home).adj, "leader": Crowns.leader(w, t.home), "other_adj": w.nation(o.home).adj, "other_realm": w.nation(o.home).name,
		"foe": foes[0].name if not foes.is_empty() else "whoever is next", "foe_adj": foes[0].adj if not foes.is_empty() else "enemy", "keeper": t.keeper, "reeve": t.reeve, "year": str(Almanac.FIRST + Almanac.year(w))}
	if _small(id) and not w.links[t.id].is_empty(): out["other"] = w.s.setts[w.links[t.id][0]].name
	out.merge(r.get("called", {}), true)
	return out

# ---------------------------------------------------------------- the scene that is waiting, as Occasion likes them
static func step(w: World, id: String) -> Dictionary: return entry(id).steps[mini(rec(w, id).step, entry(id).steps.size() - 1)]
static func spot(w: World, id: String) -> Vector2:
	var x := step(w, id)
	var r := rec(w, id)
	if r.has("pos"): return r.pos
	var t: Dictionary = w.s.setts[r.get("other", r.sid) if x.get("in", "") == "other" else r.sid]
	var out := Vector2.from_angle(absi(hash([w.s.seed, id, int(x.get("spot", r.step))])) % 628 / 100.0) # "spot": where an earlier step was
	var rad := World.radius(t)
	match x.get("at", "square"):
		"square": return t.pos + out * minf(rad * 0.30, 15.0)
		"lane": return t.pos + out * rad * 0.55
		"edge": return t.pos + out * rad * 0.82
		"out": return t.pos + out * (rad + 36.0)
		"far": return t.pos + out * (rad + 130.0)
		"road": # beside the way out, towards the nearest neighbour
			var o: Dictionary = w.s.setts[w.links[t.id][0]] if not w.links[t.id].is_empty() else t
			return t.pos + (o.pos - t.pos).normalized() * (rad + 48.0)
		"water": # the nearest edge of any
			for k in 60:
				for a in 16:
					var p: Vector2 = t.pos + Vector2.from_angle(a * TAU / 16.0) * (rad * 0.6 + k * 9.0)
					if w.land.raw(p.x, p.y) < 0.6 or not w.land.river_at(p, 0.0).is_empty(): return p + (t.pos - p).normalized() * 13.0
	return t.pos
static func ready(w: World, id: String) -> bool:
	var r := rec(w, id)
	if r.get("state", "") != ("quiet" if _small(id) else "asked") or w.s.hour < r.next: return false
	var x := step(w, id)
	if not calm(w.s.setts[r.get("other", r.sid) if x.get("in", "") == "other" else r.sid]): return false
	if x.has("hours"):
		var h := fmod(w.s.hour, 24.0)
		if x.hours[0] < x.hours[1] and (h < x.hours[0] or h > x.hours[1]) or x.hours[0] > x.hours[1] and h < x.hours[0] and h > x.hours[1]: return false
	return true
static func near(w: World, me: Vector2) -> Array: # [{id, btw, script, at}] for whatever is waiting within sight
	var out := []
	if not on(w): return out
	for id in settle(w):
		if not ready(w, id): continue
		var p := spot(w, id)
		if p.distance_to(me) > 240.0: continue
		out.append({"id": "btw_" + id, "btw": id, "scene": "btw_" + id, "at": "btw", "pos": p, "sid": rec(w, id).sid, "script": script(id, rec(w, id).step)})
	out.sort_custom(func(a, b): # a realm has only the one day, and whatever else the square is used for can wait
		var x := [0 if entry(a.btw).has("from") else 2 if _small(a.btw) else 1, a.pos.distance_to(me)]
		var y := [0 if entry(b.btw).has("from") else 2 if _small(b.btw) else 1, b.pos.distance_to(me)]
		return x < y if x[0] == y[0] else x[0] < y[0])
	return out
static var _scripts := {}
static func script(id: String, n: int) -> Dictionary: # short writing, made long
	var key := "%s.%d" % [id, n]
	if _scripts.has(key): return _scripts[key]
	var q := entry(id)
	var x: Dictionary = q.steps[mini(n, q.steps.size() - 1)]
	var d: Dictionary = {"start": "in", "stays": true, "reach": 10.0}
	d.merge(x.duplicate(true), true)
	for k in ["at", "in", "hours", "on", "note", "spot"]: d.erase(k)
	var set_: Dictionary = d.get_or_add("set", {})
	set_.get_or_add("r", 4.0)
	var cast: Dictionary = set_.get_or_add("cast", {})
	var who := {}
	var here: Array = x.get("on", q.who.keys())
	for k in q.who: who[k] = {"name": q.who[k][0], "ink": q.who[k][2] if q.who[k].size() > 2 else ["#e8d5a8", "#c9d6c0", "#d8b9a0", "#bcc8d8", "#e0c4d0"][absi(hash([id, k])) % 5]}
	for i in here.size():
		var name_: String = here[i].get_slice("@", 0)
		var y := looks(q.who[name_][1])
		var a: float = lerpf(-0.95, 0.95, (i + 0.5) / here.size())
		y["at"] = [sin(-a) * 1.7 + 0.8, -cos(a) * 1.5] if here.size() > 1 else [0.7, -0.4] # a little to the right, where you are not in the way
		if "@" in here[i]: y["at"] = Array(here[i].get_slice("@", 1).split(",")).map(func(v): return float(v))
		y["face"] = [0.0, 1.4]
		if not cast.has(name_): cast[name_] = y
	d["who"] = who
	_scripts[key] = d
	return d
static func looks(s: String) -> Dictionary: # "f 61 scarf #6d5a52 hips" is somebody
	var out := {"look": {"as": "m", "age": 40, "cut": "short", "coat": "#6d6152", "trim": "#54483a"}}
	for k in s.split(" "):
		if k in ["f", "m"]: out.look["as"] = k
		elif k.is_valid_int(): out.look["age"] = int(k)
		elif k.begins_with("#"): out.look["trim" if out.has("_") else "coat"] = k
		elif k in CUTS: out.look["cut"] = k
		elif k in HATS: out.look["hat"] = k
		elif k in HANDS: out["hands"] = k
		elif k.begins_with("x"): out.look["size"] = float(k.substr(1))
		elif k in ["later", "mounted"]: out[k] = true
		elif k.begins_with("^"): out["up"] = float(k.substr(1)) # standing on something, or up it
		else: out.look["dress"] = k
		if k.begins_with("#"): out["_"] = true
	out.erase("_")
	return out

# ---------------------------------------------------------------- and what comes of it
static func passed(w: World, id: String) -> void: # you have seen that one. There is only one of each
	if not _small(id): return
	var r := rec(w, id)
	r["state"] = "done"
	r["h"] = w.s.hour
	r["moved"] = true
	Tale.mark(w, id)
static func on_to(w: World, id: String, what: Variant = true) -> void: # the next scene of it, or the one with that number
	var r := rec(w, id)
	r["step"] = int(what) if what is float or what is int else r.step + 1
	var x := step(w, id)
	r["next"] = w.s.hour + x.get("after", 0.0)
	r["moved"] = true
	if x.has("note"): note(w, id, x.note)
static func finish(w: World, id: String, end: String, you := true) -> Dictionary: # {say: [..], gold, honour, dread}
	var q := entry(id)
	var r := rec(w, id)
	var e: Dictionary = q.ends[end]
	var called := names(w, id)
	r["state"] = "done"
	r["end"] = end
	r["you"] = you
	r["h"] = w.s.hour
	r["moved"] = true
	r["times"] = r.get("times", 0) + 1
	var said := []
	if e.has("say") and you: said.append(String(e.say).format(called))
	for x in e.get("war", []):
		var t: Dictionary = w.s.setts[r.get("other", r.sid) if x.get("in", "") == "other" else r.sid]
		var nat: int = {"home": t.home, "you": w.s.player_nation, "holder": t.owner}.get(x.get("for", "holder"), t.owner)
		if x.get("for", "") == "foe":
			var foes: Array = w.s.nations.filter(func(n): return n.id != t.owner and w.at_war(n.id, t.owner) and not n.has("fallen"))
			if foes.is_empty(): continue
			nat = foes[0].id
		if w.nation(nat).is_empty() if nat >= 0 else false: continue
		var got := Powers.turn(w, x.turn, nat, t.id, nat >= 0 and nat == w.s.player_nation)
		if got != "" and you and not x.get("hush", false): said.append(got)
	if e.has("mood_here"): w.s.setts[r.sid]["mood"] = clampf(w.s.setts[r.sid].get("mood", 0.5) + e.mood_here, 0.0, 1.0)
	if e.has("sleep_here"): Sleep.stir(w, w.s.setts[r.sid].county, e.sleep_here)
	if e.has("news"): News.add(w, "between", String(e.news).format(called), w.s.setts[r.sid].pos, {"sid": r.sid})
	if e.has("later"): r["later"] = [w.s.hour + e.later[0] * 24.0, String(e.later[1]).format(called)]
	for k in e.get("mark", []): Tale.mark(w, k)
	if e.has("realm"): # it is a better country now, or a worse one
		var n := Crowns.by_kind(w, q.where.kind)
		if not n.is_empty(): n["day"] = 1 if e.realm == "better" else -1
	if you: Tale.mark(w, "btw_" + id)
	return {"say": said, "gold": e.get("gold", 0) if you else 0, "honour": e.get("honour", 0.0) if you else 0.0, "dread": e.get("dread", 0.0) if you else 0.0}
static func thought(w: World, id: String) -> String: # what you wrote when you crossed it out. The journal does not correct you
	return String(entry(id).ends[rec(w, id).end].get("thought", "")).format(names(w, id))

static func dawn(w: World) -> void: # it would go on without you
	if not on(w): return
	Shapes.dawn(w)
	for id in settle(w):
		if _small(id): continue
		var r: Dictionary = w.s.between[id]
		var q := entry(id)
		if q.is_empty(): continue
		if r.has("later") and w.s.hour >= r.later[0]:
			News.add(w, "between", r.later[1], w.s.setts[r.sid].pos, {"sid": r.sid})
			r.erase("later")
		if q.has("from"):
			_realm_day(w, id, q, r)
			continue
		if (r.state == "asked" or r.state == "quiet" and q.has("shape")) and w.s.hour > r.h + q.get("days", 40) * 24.0 and (q.has("shape") or not Story.patient(w)):
			finish(w, id, q.alone, false)
		if r.state == "done" and q.has("again") and w.s.hour > r.h + q.again * 24.0: # a door is there again next season
			r["state"] = "quiet"
			r["h"] = w.s.hour
		elif r.state == "quiet" and q.has("again") and w.s.hour > r.h + q.again * 24.0: # and if you do not open it, somebody else does
			finish(w, id, q.alone, false)
static func _realm_day(w: World, id: String, q: Dictionary, r: Dictionary) -> void: # one day in three years on which a country could become a better one, or a worse
	if r.state == "done": return
	var from: float = q.from[0] * 96.0 + q.from[1]
	var t := Story.now(w)
	if r.state == "quiet" and t >= from:
		if Crowns.by_kind(w, q.where.kind).is_empty(): return
		r.sid = Crowns.by_kind(w, q.where.kind).capital if q.where.get("capital", false) else r.sid
		News.add(w, "between", ask(w, id), w.s.setts[r.sid].pos, {"sid": r.sid})
	elif r.state == "asked" and t > from + q.days and not r.get("on", false): finish(w, id, q.alone, false)
static func left(w: World, id: String) -> float: # days, before it goes on without you
	var q := entry(id)
	if q.has("from"): return q.from[0] * 96.0 + q.from[1] + q.days - Story.now(w)
	return q.get("days", 40) - (w.s.hour - rec(w, id).h) / 24.0

static func faults() -> Array: # for the test
	var out := []
	for q in all():
		if q.has("small"):
			out.append_array(Telling.faults(q.id, script(q.id, 0)))
			continue
		for k in ["q", "shape" if q.id.begins_with("shape_") else "where", "sign", "who", "steps", "ends", "alone"]: if not q.has(k): out.append("%s has no %s" % [q.id, k])
		if not q.ends.has(q.get("alone", "")): out.append("%s: it cannot end like %s by itself" % [q.id, q.get("alone", "")])
		var ended := {q.get("alone", ""): true}
		for i in q.steps.size():
			var d := script(q.id, i)
			out.append_array(Telling.faults("%s.%d" % [q.id, i], d))
			var did := {}
			for k in d.get("does", {}):
				if d.does[k].has("end"): ended[d.does[k].end] = true
				if d.does[k].has("end") and not q.ends.has(d.does[k].end): out.append("%s: there is no end %s" % [q.id, d.does[k].end])
			for b in d.beats: for s in d.beats[b]:
				if s is Dictionary and s.has("act"): did[s.act] = true
				if s is Dictionary: for o in s.get("choose", []): if o.has("do"): did[o["do"]] = true
			for k in d.get("does", {}): if not did.has(k): out.append("%s.%d: nobody ever does %s" % [q.id, i, k])
			for k in did: if not d.get("does", {}).has(k) and not k.begins_with("show_") and not k in ["part", "light_up"]: out.append("%s.%d: nothing says what %s does" % [q.id, i, k])
			if i < q.steps.size() - 1 and not d.get("does", {}).values().any(func(x): return x.has("next") or x.has("end")): out.append("%s.%d leads nowhere" % [q.id, i])
		for e in q.ends:
			if not ended.has(e): out.append("%s: it never ends like %s" % [q.id, e])
			if not q.ends[e].has("thought"): out.append("%s/%s: what would you write?" % [q.id, e])
			if not q.ends[e].has("war"): out.append("%s/%s: the war never hears of it" % [q.id, e])
	return out
static func thought_ok(w: World, id: String) -> bool: # nothing left in brackets, in any of it
	var called := names(w, id)
	var q := entry(id)
	for e in q.ends: for k in ["thought", "say", "news"]: if "{" in String(q.ends[e].get(k, "")).format(called): return false
	return not "{" in String(q.q).format(called) and not "{" in String(q.get("rumour", "")).format(called)
