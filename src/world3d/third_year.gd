class_name ThirdYear extends RefCounted
## The third year, out in the country. You go to a place and ask it for a night. Nobody can be told to, and whoever says yes will tell you something else as well: one of the
## six rules that somebody ought to have been told four hundred years ago.
const REACH := 5.0
const RULES := 6
var f: Node3D
var _day := -1
func _init(field: Node3D) -> void: f = field

func spots() -> Array:
	var w: World = f.world
	if not Tale.on(w) or not Book.open(w) or f.live or f.dungeon or f.talk.on() or f.player.mounted or Tale.rec(w).has("ended"): return []
	for sid in f.towns:
		var o: Vector3 = f.towns[sid]._org
		if o.distance_to(f.player.position) > REACH or Book.has(w, sid): continue
		if f.occasion.on() and f.occasion.here.distance_to(f.flat(o)) < 16.0: continue
		return [{"pos": o, "r": REACH, "label": "Ask %s for a night" % w.s.setts[sid].name, "do": ask.bind(w.s.setts[sid])}]
	return []

func ask(t: Dictionary) -> void:
	var q := Book.ask(f.world, G.hero.h, t.id)
	_ask(t.name, q, {"sid": t.id, "who": t.name, "note": Book.note(f.world, t.id)}, t)
func ask_hamlet(h: Dictionary) -> void: # a small place, where they all know what you have done
	var w: World = f.world
	var q := {"will": false, "why": "", "sum": 0.0, "reasons": []}
	if Book.has_who(w, h.name): q.why = "They have a night already. They have been practising."
	elif h.empty > 0.0: q.why = "There is nobody here to ask."
	else:
		if h.right >= Hamlets.HOME: q.reasons.append(["You have a chair here. It is yours. It has a cushion.", 1.3])
		elif h.right >= 15.0: q.reasons.append(["You are the one who stops to talk.", 0.7])
		else: q.reasons.append(["They do not know you.", 0.0])
		q.reasons.append(["It is a small place. Everybody was in the room when you asked.", 0.35])
		if h.trouble != "": q.reasons.append(["They have something else on their minds just now.", -0.5])
		q.sum = q.reasons.reduce(func(a, x): return a + x[1], 0.0)
		q.will = q.sum >= 1.0
	G.ui.close()
	_ask(h.name, q, {"who": h.name, "note": Book.note(w, 5000 + h.id)}, {})

func _ask(name_: String, q: Dictionary, line: Dictionary, t: Dictionary) -> void:
	var w: World = f.world
	var rec := Tale.rec(w)
	var why: Array = q.get("reasons", []).duplicate()
	why.sort_custom(func(a, b): return absf(a[1]) > absf(b[1]))
	var n: int = rec.get("rules", 0)
	var names := Story.names(w, f.flat(f.player.position))
	names.merge({"where": name_, "why": q.why, "because1": why[0][0] if not why.is_empty() else "", "because2": why[1][0] if why.size() > 1 else "", "because3": why[2][0] if why.size() > 2 else "", "note": line.note,
		"rule_now": names["rule%d" % mini(n + 1, RULES)], "when": ""}, true)
	var sum: float = q.get("sum", 0.0)
	var facts := Story.facts(w)
	facts.merge({"blocked": q.why != "", "two": why.size() > 1, "three": why.size() > 2, "free_yes": sum + 0.3 >= 1.0, "need_yes": sum >= 1.0, "mine": not t.is_empty() and t.owner == w.s.player_nation, "more_rules": n < RULES, "first": Book.count(w) == 0}, true)
	var who := {"one": _nearest()}
	var acts := {
		"sign": func():
			Book.sign(w, line)
			f.talk.names["when"] = Book.when(Book.lines(w)[-1].d)
			G.ui.map_dirty = true
			G.save_soon(),
		"ordered": func():
			if not t.is_empty(): t["mood"] = maxf(t.get("mood", 0.5) - 0.08, 0.0)
			G.hero.h["dread"] = G.hero.h.get("dread", 0.0) + 2.0,
		"rule": func(): rec["rules"] = mini(rec.get("rules", 0) + 1, RULES)}
	f.talk.begin("ask_night", Content.file("scenes/ask_night"), who, f.player.position, acts, func(_how: String): pass, {"names": names, "facts": facts})
func _nearest() -> Actor: # whoever happens to be standing there speaks for the place
	var best: Actor = null
	for a in f.actors:
		if a.side != -1 or not a.calm or a.dead or a.position.distance_to(f.player.position) > 14.0: continue
		if best == null or a.position.distance_squared_to(f.player.position) < best.position.distance_squared_to(f.player.position): best = a
	return best

func low_fire() -> bool: # when everybody has been asked what they wanted, and it is late, and nobody else is awake
	var w: World = f.world
	var h := fmod(w.s.hour, 24.0)
	if not Tale.on(w) or h > 5.0 and h < 21.0 or Tale.did(w, "debt_land") or not ["debt_held", "debt_kept", "debt_host"].all(func(k): return Tale.did(w, k)) or Tale.rec(w).has("ended"): return false
	var o: Occasion = f.occasion
	if o.on() or not f.talk.quiet(): return false
	o.build({"id": "ask_land", "scene": "ask_land", "at": "you", "once": true}, f.flat(f.player.position) + Vector2(-sin(f.player.yaw), -cos(f.player.yaw)) * 1.6)
	o.begin()
	return true

func tick() -> void: # now and then somebody sends to say that they will, without having been asked twice
	var w: World = f.world
	var day := Almanac.days(w)
	if day == _day: return
	_day = day
	if not Tale.on(w) or not Book.open(w) or Tale.rec(w).has("ended") or w.s.get("book_day", -1) == day: return
	w.s["book_day"] = day
	if day % 2: return
	var some: Array = w.s.setts.filter(func(t): return not Book.has(w, t.id) and Book.ask(w, G.hero.h, t.id).get("sum", 0.0) >= 1.7)
	if some.is_empty(): return
	var t: Dictionary = some[posmod(hash([w.s.seed, day]), some.size())]
	Book.sign(w, {"sid": t.id, "who": t.name, "note": "They sent somebody with a note. " + Book.note(w, t.id)})
	G.say("Somebody has walked in from %s with a note. They will do a night. You had not asked them." % t.name, Color.WHEAT)
