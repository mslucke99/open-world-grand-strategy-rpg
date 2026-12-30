class_name Callers extends RefCounted
## A destiny does not wait to be found. Somebody comes and asks you about it, up to four times: at the first odd thing, when it has a name, when it moves, and near
## the end. You can take it up, leave it to the other Freehand who is looking into it, or put it off. You can put each of them off three times, and every time it
## costs somebody something. After that it stops asking. The words are in content/destinies.json, the stories in Fate, and whoever walks up to you in Caller.
## On a destiny: stance ("", "mine", "theirs"), asked: [beats], put_off, again (hour), on (hour you took it up).
const PATIENCE := 3
const AGAIN := 40.0           # hours until somebody else comes with the same thing
const APART := 30.0           # hours between two callers, unless it cannot wait
const LATE := 13.0            # days after it has moved until the last of them comes
const HURRY := 5.0            # days that every refusal brings it nearer
const IDLE := 6.0             # days that something which has begun to move will let you do nothing

static func words() -> Dictionary: return Content.file("destinies")
static func of(f: Dictionary) -> Dictionary: return words().get(f.id, {})
static func mine(f: Dictionary) -> bool: return f.get("stance", "") == "mine" and f.stage != "resolved"
static func all(w: World) -> Array: return Fate.all(w).filter(func(f): return words().has(f.id))
static func taken(w: World) -> Array: return all(w).filter(mine)
static func title(f: Dictionary) -> String: return Fate.ALL[f.id].name if Fate.at_least(f, "named") else "Something without a name"

static func rival(w: World, f: Dictionary) -> Dictionary: # whoever else is looking into it, if they are alive to
	if f.rival < 0 or f.id == "oath": return {}
	var q := Rivals.by_id(w, f.rival)
	return {} if q.is_empty() or q.state == "dead" else q

# ---------------------------------------------------------------- who is due
static func beat(w: World, f: Dictionary) -> String: # the scene it has ready, or ""
	var asked: Array = f.get("asked", [])
	if f.stage == "resolved": return "" if "end" in asked or asked.is_empty() and f.get("stance", "") == "" else "end"
	if f.id == "oath" and not f.has("who"): return ""
	var now := ""
	match f.stage:
		"omens": now = "first"
		"named": now = "named"
		"rising", "crisis": now = "late" if "rising" in asked and w.s.hour > f.rose + LATE * 24.0 else "rising"
	return "" if now in asked or f.get("stance", "") == "theirs" and now != "rising" or w.s.hour < f.get("again", -1.0) else now

static func due(w: World, h: Dictionary) -> Dictionary: # {f, beat}: the one who has been looking for you
	if Shore.here(w): return {}
	var best := {}
	for f in all(w):
		var b := beat(w, f)
		if b == "" or w.s.hour < h.get("called", -999.0) + (4.0 if b in ["end", "rising", "late"] else APART): continue
		var rank: int = ["first", "named", "end", "late", "rising"].find(b)
		if best.is_empty() or rank > best.rank: best = {"f": f, "beat": b, "rank": rank}
	return best

# ---------------------------------------------------------------- what they say
static func names(w: World, h: Dictionary, f: Dictionary) -> Dictionary:
	var at: Vector2 = w.s.get("fire", Vector2.ZERO)
	var near := w.nearest_sett(at)
	var q := rival(w, f)
	var some: Array = h.retinue.filter(func(m): return not m.has("away") and not m.has("until"))
	if OldTales.has(f.id): return _named(OldTales.names(w, f), w, h, f, near, q, some)
	var place: String = w.s.setts[f.landing].name if f.has("landing") else w.s.setts[f.mill].name if f.has("mill") else w.s.setts[f.at].name if f.has("at") else near.name
	return {"town": near.name, "place": place, "rival": q.name if not q.is_empty() else "Somebody else", "who": f.get("who", "Somebody").split(" ")[0], "name": h.name, "mate": some[0].name.split(" ")[0] if not some.is_empty() else "Somebody at the inn", "deed": "it"}
static func _named(n: Dictionary, w: World, h: Dictionary, f: Dictionary, near: Dictionary, q: Dictionary, some: Array) -> Dictionary:
	if not n.has("one"): n.merge({"one": "One of them", "two": "The other"})
	if not f.has("nid"): n["realm"] = w.nation(near.owner).name
	return n.merged({"town": near.name, "rival": q.name if not q.is_empty() else "Somebody else", "who": "Somebody", "name": h.name, "mate": some[0].name.split(" ")[0] if not some.is_empty() else "Somebody at the inn"}, true)
static func fill(s: String, n: Dictionary) -> String: # *so* is a voice, and {so} is a name
	var out := s.format(n)
	var parts := out.split("*")
	if parts.size() < 3: return out
	out = ""
	for i in parts.size(): out += parts[i] + ("" if i == parts.size() - 1 else "[i]" if i % 2 == 0 else "[/i]")
	return out

static func answers(w: World, f: Dictionary, b: String) -> Array: # [{do, text, note}] in order
	var x: Dictionary = of(f)[b]
	var q := rival(w, f)
	var n := {"rival": q.name if not q.is_empty() else "somebody"}
	var out := [{"do": "take", "text": x.take, "note": "" if mine(f) else "It is yours, then. It will be on your map, and it will not be easy to put down."}]
	if f.id == "oath" and b in ["rising", "late"] or b == "late": out.append({"do": "leave", "text": x.get("leave", "<Ask {rival}.>".replace("<", "\"").replace(">", "\"").format(n) if not q.is_empty() else "\"I can't.\""), "note": "It will end without you, and what it was after goes to somebody else."})
	elif not q.is_empty(): out.append({"do": "leave", "text": "\"Tell %s. They are looking into it.\"" % q.name if not mine(f) else "\"%s can have this one.\"" % q.name, "note": "They would do it their way. What it is after would be theirs."})
	if b != "late" and f.get("put_off", 0) < PATIENCE: out.append({"do": "later", "text": x.later, "note": ["Not now.", "You have said that once already.", "You have said that twice. It will not ask again."][mini(f.get("put_off", 0), 2)]})
	return out

# ---------------------------------------------------------------- what you answered
static func take_up(w: World, f: Dictionary) -> void:
	f["stance"] = "mine"
	if not f.has("on"): f["on"] = w.s.hour

static func answer(w: World, h: Dictionary, f: Dictionary, b: String, what: String) -> Dictionary: # {said, cost, clues}
	var x: Dictionary = of(f)[b]
	var n := names(w, h, f)
	h["called"] = w.s.hour
	var out := {"said": "", "cost": "", "clues": []}
	match what:
		"take":
			_asked(f, b)
			take_up(w, f)
			out.said = x.took
			for i in {"first": 1, "named": 1, "rising": 2, "late": 3}[b]:
				var c := _next(w, f)
				if c.is_empty(): break
				Fate.find(w, f, c)
				out.clues.append(c.text)
			lead(w, f)
		"leave":
			_asked(f, b)
			hand_over(w, f)
			var q := rival(w, f)
			out.said = "They thank you, and go to look for %s." % q.name if not q.is_empty() else "They look at you for a while, to see if you meant it."
			if b == "late" and q.is_empty(): out.said = _let_go(w, h, f)
		"later":
			f["put_off"] = f.get("put_off", 0) + 1
			f["again"] = w.s.hour + AGAIN
			f["hurry"] = f.get("hurry", 0.0) + HURRY
			out.said = x.wait
			out.cost = touch(w, h, f, f.put_off - 1)
			if f.put_off >= PATIENCE: # it has stopped asking
				_asked(f, b)
				f["forced"] = true
				take_up(w, f)
				out.cost += "\n\nNobody else is going to come and ask you about this. The next time, it will be the thing itself."
	out.said = fill(out.said, n)
	out.cost = fill(out.cost, n)
	return out
static func hand_over(w: World, f: Dictionary) -> void: # it is theirs, and so is everything that you know about it
	f["stance"] = "theirs"
	f["again"] = w.s.hour + AGAIN
	var q := rival(w, f)
	if q.is_empty(): return
	q.regard = minf(q.regard + 6.0, 100.0)
	for c in f.clues: if c.found: c.by = true

## Every dawn. Something that has begun to move does not stand still because you do: every six days without a new thread it touches something of yours. Returns what to say.
static func press(w: World, h: Dictionary) -> Array:
	if Shore.here(w): return []
	OldTales.note(w, h)
	var out := []
	for f in all(w):
		if not Fate.active(f) or f.get("stance", "") == "theirs" or not f.has("asked"): continue
		var last: float = maxf(f.get("nudged", 0.0), f.rose)
		for c in Fate.found(f): last = maxf(last, c.get("h", 0.0))
		if w.s.hour < last + IDLE * 24.0: continue
		f["nudged"] = w.s.hour
		out.append("%s  %s" % [title(f) + ".", touch(w, h, f, posmod(f.get("nudges", 0), 3))])
		f["nudges"] = f.get("nudges", 0) + 1
	return out
static func _asked(f: Dictionary, b: String) -> void:
	var list: Array = f.get_or_add("asked", [])
	if not b in list: list.append(b)

static func _let_go(w: World, h: Dictionary, f: Dictionary) -> String: # nobody else is there to do it
	if f.id == "oath":
		var m: Array = h.retinue.filter(func(r): return r.name == f.who)
		for r in m: h.retinue.erase(r)
		Fate.settle(w, f, "gone", "%s went down to the road before it was light, and somebody was waiting there with a second horse." % f.who)
		return "{who} looks at the blanket, and then folds it, and puts it down on the end of your bed. <Look after the grey,> they say. <She bites.>".replace("<", "\"").replace(">", "\"")
	return "They nod. They go back the way they came. It is a long way, and you can see them for most of it."

## Each time you put one off, it touches something of yours. Never your life and never for good, but never nothing either.
static func touch(w: World, h: Dictionary, f: Dictionary, i: int) -> String:
	var t := w.nearest_sett(w.s.get("fire", Vector2.ZERO))
	var some: Array = h.retinue.filter(func(m): return not m.has("away") and not m.has("until") and m.name != f.get("who", ""))
	var line: String = of(f).touch[clampi(i, 0, 2)]
	var n := names(w, h, f)
	n.mate = some.back().name.split(" ")[0] if not some.is_empty() else "Somebody at the inn"
	var gold := func(share: float, most: int) -> void: h.gold -= mini(int(h.gold * share), most)
	var mood := func(by: float) -> void: t["mood"] = clampf(t.get("mood", 0.5) - by, 0.0, 1.0)
	if OldTales.has(f.id):
		OldTales.touch(w, h, f, clampi(i, 0, 2), t)
		w.s.version += 1
		return fill(line, n)
	match f.id + str(clampi(i, 0, 2)):
		"fever0": if not some.is_empty(): some.back().hp = minf(some.back().hp, 0.3)
		"fever1", "farsails0", "reavers1":
			t.food *= 0.8
			mood.call(0.1)
		"fever2": h["herbs"] = maxi(h.get("herbs", 0) - 2, 0)
		"reavers0": gold.call(0.05, 40)
		"double0": gold.call(0.25, 150)
		"double1", "magister1": h.influence = maxf(h.influence - 12.0, 0.0)
		"double2", "oath0", "oath1", "oath2": for m in h.retinue: m["heart"] = maxf(m.get("heart", 0.6) - 0.12, 0.0)
		"farsails1", "farsails2", "oldhost2", "reavers2": Sleep.stir(w, t.county, -0.10)
		"magister0": # it was going to be something that you told the fire
			var gone := Deeds.untold(h)
			n.deed = Deeds.text(gone[0]) if not gone.is_empty() else "last winter"
			if not gone.is_empty(): h.deeds.erase(gone[0])
		"magister2": mood.call(0.08)
		"oldhost0": if not some.is_empty(): some.back()["away"] = {"until": w.s.hour + 24.0 * 5.0, "why": "rank", "led": false}
		"oldhost1": t.garrison *= 0.85
		"soldiers0": gold.call(0.2, 120)
		"soldiers1", "soldiers2": mood.call(0.05)
		_: w.s["warrant"] = w.s.get("warrant", 70.0) - 8.0
	w.s.version += 1
	return fill(line, n)

# ---------------------------------------------------------------- where to go next
static func _next(w: World, f: Dictionary) -> Dictionary: # the nearest thing that you have not heard
	var at: Vector2 = w.s.get("fire", Vector2.ZERO)
	var best := {}
	for c in f.clues: if not c.found and _there(w, c):
		if best.is_empty() or c.pos.distance_squared_to(at) < best.pos.distance_squared_to(at): best = c
	return best
static func _there(w: World, c: Dictionary) -> bool: return not c.has("pid") or Folk.person(w, c.pid).get("state", "gone") == "here"

static func lead(w: World, f: Dictionary) -> Dictionary: # while it is yours, there is always one more person who has seen something, and you know who
	for c in f.clues: if c.get("next", false) and not c.found and _there(w, c): return c
	for c in f.clues: c.erase("next")
	var c := _next(w, f)
	if not c.is_empty():
		c["next"] = true
		c["lead"] = true
	return c
static func whom(w: World, c: Dictionary) -> String:
	if c.has("pid"):
		var p := Folk.person(w, c.pid)
		return "%s in %s" % [Folk.title(p), w.s.setts[p.sid].name]
	if c.has("hamlet"): return "somebody at %s" % Hamlets.title(w.s.hamlets[c.hamlet])
	return w.s.pois[c.poi].name

static func goal(w: World, f: Dictionary) -> Dictionary: # {text, pos}: the next thing, in one line. Everything on the screen that is about a destiny asks this
	var n := Fate.found(f).size()
	var c := lead(w, f)
	var ask: Dictionary = {} if c.is_empty() else {"text": "Ask %s" % whom(w, c) if not c.has("poi") else "Look in %s" % whom(w, c), "pos": c.pos}
	if not Fate.active(f): return ask if not ask.is_empty() else {"text": "Wait. It has not moved yet"}
	if OldTales.has(f.id):
		var old := OldTales.goal(w, f, ask)
		return old if not old.is_empty() else ask if not ask.is_empty() else {"text": "You know all that anybody knows  [J]"}
	match f.id:
		"fever":
			var ill: int = w.s.setts.filter(func(t): return t.get("sick", 0.0) > 0.0).size()
			if f.has("sealed"): return {"text": "The mill is shut. %d places still have it" % ill}
			if n >= 7: return {"text": "Shut the mill at %s. %d places have it" % [w.s.setts[f.mill].name, ill], "pos": w.s.setts[f.mill].pos}
		"oldhost":
			var pos: Vector2 = w.s.pois[f.poi].pos
			return {"text": "The Standing Rank, near %s: %d of them" % [w.nearest_sett(pos).name, f.rank], "pos": pos} if n >= 9 or ask.is_empty() else {"text": "%s. %d are standing" % [ask.text, f.rank], "pos": ask.pos}
		"farsails":
			var t: Dictionary = w.s.setts[f.landing]
			if f.has("nation"): return {"text": "They have landed at %s" % t.name, "pos": t.pos}
			return {"text": "%s in %d days: %d of ours would stand there" % [t.name, maxi(ceili((f.until - w.s.hour) / 24.0), 0), Fate.stand_at(w, t)], "pos": t.pos}
		"reavers":
			if f.has("raid"): return {"text": "Boats at %s, gone in %d hours" % [w.s.setts[f.raid.sid].name, maxi(ceili(f.raid.until - w.s.hour), 0)], "pos": w.s.pois[f.raid.poi].pos}
			return {"text": "%d ships are left%s" % [f.ships, "" if ask.is_empty() or n >= 8 else ". " + ask.text]}.merged({"pos": ask.pos} if not ask.is_empty() and n < 8 else {})
		"magister":
			if f.get("known", false):
				var p := Folk.person(w, f.suspects[f.culprit].pid)
				for s in f.get("steps", []): if f.has("told_weak") and not s.done: return {"text": "%s, in %s" % [s.text, w.s.setts[s.sid].name], "pos": w.s.setts[s.sid].pos}
				return {"text": "Face %s in %s" % [p.name, w.s.setts[p.sid].name], "pos": w.s.setts[p.sid].pos}
			var left := Fate.left(f)
			for s in left: if not s.seen and Fate.facts(f).size() >= 2:
				var p := Folk.person(w, s.pid)
				if p.state == "here": return {"text": "One of %d people. Spend an evening with %s in %s" % [left.size(), p.name, w.s.setts[p.sid].name], "pos": w.s.setts[p.sid].pos}
		"double":
			var next := Fate.next_stop(w, f)
			if next >= 0 and n >= 4: return {"text": "They will be in %s next. So could you" % w.s.setts[next].name, "pos": w.s.setts[next].pos}
		"oath": return {"text": "Talk to %s  [J]" % f.get("who", "your company").split(" ")[0]}
		"soldiers": return {"text": "%d are still on the hill%s  [J]" % [f.men, ", and it is a country now" if f.has("nation") else ", and they have given you until day %d" % (int(f.rose / 24.0) + 13)]}
		"statute": return {"text": ask.text + ". You need nine threads to have it struck out", "pos": ask.pos} if n < 9 and not ask.is_empty() else {"text": "Ask the Justiciar to strike it out  [J]"}
	return ask if not ask.is_empty() else {"text": "You know all that anybody knows  [J]"}

static var _marks := []
static var _marked := -100000
static var _of: World
static func marks(w: World) -> Array: # the same, worked out once a second, for what is drawn all the time
	if _of != w or Time.get_ticks_msec() > _marked + 900:
		_marks = shown(w)
		_marked = Time.get_ticks_msec()
		_of = w
	return _marks
static func shown(w: World) -> Array: # [{f, title, text, pos?, mine}] what belongs on the screen: yours, and anything that has begun to move
	if Shore.here(w): return []
	var out := []
	for f in all(w):
		if mine(f) and not f.get("asked", []).is_empty() or f.get("forced", false) and f.stage != "resolved": out.append({"f": f, "title": title(f), "mine": true}.merged(goal(w, f)))
		elif Fate.active(f): out.append({"f": f, "title": title(f), "mine": false, "text": "%s is looking into it" % rival(w, f).name if f.get("stance", "") == "theirs" and not rival(w, f).is_empty() else "Nobody has taken it up"})
	return out
