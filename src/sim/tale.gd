class_name Tale extends RefCounted
## The story that runs under the war. Every world tells it a little differently: who was held, who kept quiet, who went for help, and what the people who were here
## first called themselves. The five ways it can go are in content/tellings.json, and each is all of a piece. world.s.tale = {deck, book: [..], done: {what: hour}, ..}.
const LAST := 275           # the night of this day, counted from nought, is the last: winter 12, in the third year
const PLACES := 96

static func begin(w: World) -> void:
	if w.s.has("tale") or Shore.here(w): return
	var all: Array = Content.file("tellings").decks
	var new_: bool = not w.s.has("news") and w.s.hour <= World.begin_at + 1.0
	w.s["tale"] = {"deck": all[posmod(hash([w.s.seed, "telling"]), all.size())].id, "book": [], "done": {}, "living": 0}
	if Prefs.unhurried: w.s.tale["unhurried"] = true
	var q := words(w)
	for p in w.s.pois: if p.kind == "marvel" and p.get("form", "") == "arch" and not p.found:
		p.name = q.gate + " of " + p.name.get_slice(" of ", p.name.get_slice_count(" of ") - 1)
		p.why = q.gate_why
	if new_: Roster.begin(w)

static func rec(w: World) -> Dictionary: return w.s.get("tale", {})
static func on(w: World) -> bool: return w.s.has("tale") and not Shore.here(w)
static func words(w: World) -> Dictionary: # the telling this world has been dealt
	var id: String = rec(w).get("deck", "nobadi")
	for d in Content.file("tellings").decks: if d.id == id: return d
	return Content.file("tellings").decks[0]
static func crew(k: String) -> Array: return Content.file("tellings").crew[k] # [name, trade, he or she]
static func held(w: World) -> String: return crew(words(w).held)[0]

static func did(w: World, what: String) -> bool: return rec(w).get("done", {}).has(what)
static func mark(w: World, what: String) -> bool: # true the first time
	if not on(w) or did(w, what): return false
	rec(w).done[what] = w.s.hour
	return true
static func since(w: World, what: String) -> float: return w.s.hour - rec(w).done[what] if did(w, what) else -1.0

static func marvel(w: World, form: String, near := Vector2.INF) -> Dictionary: # the nearest of its kind to somewhere, or {}
	var some: Array = w.s.pois.filter(func(p): return p.kind == "marvel" and p.get("form", "") == form)
	if some.is_empty(): some = w.s.pois.filter(func(p): return p.kind == "marvel")
	if some.is_empty(): return {}
	var o: Vector2 = near if near != Vector2.INF else w.s.setts[0].pos
	return some.reduce(func(a, b): return b if b.pos.distance_to(o) < a.pos.distance_to(o) else a)

static func dawn(w: World) -> void:
	if not on(w): return
	Roster.dawn(w)
	_odd(w)
static func _odd(w: World) -> void: # there is something the matter with one of the ten arts, and it shows
	if posmod(hash([w.s.seed, Almanac.days(w), "odd"]), 9) != 0: return
	var some: Array = w.s.setts.filter(func(t): return t.name.to_lower().ends_with(words(w).held) or t.theme == words(w).art)
	if some.is_empty(): some = w.s.setts
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, Almanac.days(w)])
	var t: Dictionary = some[r.randi() % some.size()]
	News.add(w, "omen", String(words(w).odd[r.randi() % words(w).odd.size()]).format({"place": t.name}), t.pos, {"sid": t.id})
