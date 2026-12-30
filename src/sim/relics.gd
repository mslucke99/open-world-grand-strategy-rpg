class_name Relics extends RefCounted
## What the land kept of ten people who once sat up with it: ten bands (their pulse), eight glasses (their hours) and ten books (their words). See docs/third-draft/25.
## world.s.relics = [{kind: band|glass|book, id, at, nights, chapters, known, lead}]. `at` says who or what has it:
##   {k: "poi", id} {k: "sitter", id, who} {k: "rival", id} {k: "host", id} {k: "shelf", id} {k: "person", id} {k: "market", id} {k: "fate", id} {k: "far"}
##   {k: "hero", on: "left"|"right"|"neck"|""} {k: "mate", name} {k: "loose", h} {k: "stopped", county}
## A host's glass is also written on the host (army.glass, 1 to 8), since hosts ask for it all the time.
const RING := ["hallow", "wick", "burn", "dale", "fell", "reach", "crest", "mere", "holt", "haven"] # who sat next to whom, all the way round
const ATTR := {"fell": "might", "wick": "agility", "mere": "intellect", "holt": "vigor", "haven": "presence"}
const GIFT := 4
const ASLEEP := {
	"dale": {"hp_regen": 1.2, "heal": 0.12}, "burn": {"sp": 25.0, "sp_regen": 2.0}, "reach": {"crit": 0.05, "crit_dmg": 0.15},
	"crest": {"cdr": 0.08, "aspd": 0.05}, "hallow": {"retinue": 1.0, "retinue_dmg": 0.10}}
const AWAKE := {"fell": "f_execute", "wick": "f_kill_stealth", "mere": "f_frost_armor", "holt": "f_thorns", "haven": "", "dale": "", "burn": "", "reach": "f_pierce", "crest": "f_echo", "hallow": "f_rage"}
const MORE := {"haven": {"price": 0.06, "influence": 0.12}}
const PAIRS := {
	"hallow+wick": {"f_last_stand": 1.0, "hp_pct": 0.08}, "wick+burn": {"lifesteal": 0.05, "stealth": 0.15}, "burn+dale": {"hp_regen": 2.0, "heal": 0.2, "f_burn_explode": 1.0},
	"dale+fell": {"crit_dmg": 0.3, "f_execute": 1.0}, "fell+reach": {"f_first_strike": 1.0, "dmg_all": 0.08}, "reach+crest": {"f_double": 1.0, "aspd": 0.08},
	"crest+mere": {"f_superconduct": 1.0, "cdr": 0.08}, "mere+holt": {"f_frost_armor": 1.0, "armor": 20.0}, "holt+haven": {"f_block_nova": 1.0, "block": 0.15},
	"haven+hallow": {"influence": 0.25, "retinue": 1.0, "f_rage": 1.0}}
const WATCHES := {"hand": ["fell", "holt", "reach"], "hearth": ["burn", "dale", "haven"], "chair": ["mere", "crest", "wick"]}
const WATCH_MODS := {"hand": {"retinue_dmg": 0.2, "dmg_all": 0.08}, "hearth": {"retinue_hp": 0.2, "hp_regen": 1.5}, "chair": {"cost": 0.15, "crit": 0.1, "stealth": 0.2}}
const STIRS := 3
const WAKES := 8
const OWN := [{}, {"dmg_all": 0.05, "f_first_strike": 1.0}, {"move": 0.06}, {"hp_regen": 0.8, "retinue_hp": 0.08}, {}, {"dmg_all": 0.08}, {}, {"armor": 14.0, "block": 0.05}, {"cdr": 0.06}] # a glass round your own neck
const FATED := {"farsails": "glass", "magister": "book:mere", "oldhost": "glass", "reavers": "book:burn", "fever": "band:dale", "double": "band", "oath": "band", "soldiers": "glass", "statute": "book:hallow",
	"quiet": "glass", "tenant": "band", "prophet": "band", "regent": "glass", "ledger": "band", "hunt": "band", "hands": "band", "bought": "book", "victors": "glass", "reply": "book"}
const DRAIN := 0.02           # what one night of a running glass takes out of the sleep of the county it is in
const LOOSE := 4.0            # days until something that was dropped has found a new place to be
const CHAPTER_XP := 45.0
const FIRST := 9

static func words() -> Dictionary: return Content.file("relics")
static func all(w: World) -> Array: return Shore.home(w).get("relics", [])
static func rec(w: World, kind: String, id: Variant) -> Dictionary:
	for q in all(w): if q.kind == kind and q.id == id: return q
	return {}
static func at(w: World, k: String, id := -1) -> Array: return all(w).filter(func(q): return q.at.k == k and (id < 0 or q.at.get("id", -1) == id))
static func name_of(q: Dictionary) -> String:
	match q.kind:
		"band": return words().bands[q.id].name
		"glass": return "the %s glass" % ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth"][q.id - 1]
	return "\"%s\"" % words().books[q.id].title
static func cap(s: String) -> String: return s.left(1).to_upper() + s.substr(1)
static func plain(q: Dictionary) -> String: # what somebody sees who has not been told
	return {"band": "a plain warm band, the colour of a kettle", "glass": "a bead of thick green glass with sand in it", "book": "a dull-looking book in a plain cover"}[q.kind]

# ---------------------------------------------------------------- at the making of the world
static func begin(w: World) -> void:
	if w.s.has("relics") or Shore.here(w): return
	w.s["relics"] = []
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "what it kept"])
	var deal := func(a: Array) -> Array:
		var out := a.duplicate()
		for i in range(out.size() - 1, 0, -1):
			var j := r.randi() % (i + 1)
			var x: Variant = out[i]
			out[i] = out[j]
			out[j] = x
		return out
	var ground: Array = deal.call(w.s.pois.filter(func(q): return q.kind in ["barrow", "ruin", "cave"] and q.cleared < 0.0).map(func(q): return q.id))
	var sitters: Array = deal.call(w.s.get("hamlets", []).map(func(h): return h.id))
	var free: Array = deal.call(w.s.get("rivals", []).filter(func(q): return q.state != "dead").map(func(q): return q.id))
	var markets: Array = deal.call(w.s.setts.filter(func(t): return MarketDay.has(w, t)).map(func(t): return t.id))
	var towns: Array = deal.call(w.s.setts.filter(func(t): return t.type > 0).map(func(t): return t.id))
	var give := func(kind: String, id: Variant, where_: Dictionary) -> void: w.s.relics.append({"kind": kind, "id": id, "at": where_, "nights": 0, "chapters": 0, "known": false, "lead": {}})
	var buried := func() -> Dictionary: return {"k": "loose", "h": 0.0} if ground.is_empty() else {"k": "poi", "id": ground.pop_back()}
	var sitting := func() -> Dictionary: return buried.call() if sitters.is_empty() else {"k": "sitter", "id": sitters.pop_back(), "who": "Old " + World._FIRST[r.randi() % World._FIRST.size()]}
	var bands: Array = deal.call(RING)
	var books: Array = deal.call(RING)
	var crowns: Array = w.s.nations.filter(func(n): return not n.has("fallen"))
	var has := {}
	for t in w.s.setts: has[t.owner] = has.get(t.owner, 0) + World.weight(t)
	crowns.sort_custom(func(a, b): return a.id < b.id if has.get(a.id, 0) == has.get(b.id, 0) else has.get(a.id, 0) > has.get(b.id, 0)) # the great ones first, when there is not enough to go round
	var glasses: Array = deal.call(range(1, 9)).slice(0, 8 if w.s.size != 1 else maxi(3, crowns.size()))
	for f in w.s.get("fates", []): # some of it is what a destiny is after
		var what: PackedStringArray = String(FATED.get(f.id, "")).split(":")
		if what[0] == "": continue
		var from: Array = {"band": bands, "glass": glasses, "book": books}[what[0]]
		var id: Variant = what[1] if what.size() > 1 else from.filter(func(x): return x is int or x != "hallow").back()
		if id == null or not id in from or what[0] == "glass" and glasses.size() <= crowns.size(): continue
		from.erase(id)
		give.call(what[0], id, {"k": "fate", "id": f.id})
	# bands: hers is over the sea, two are on Freehands, two on people who never go to bed, and the rest are where the old people left them
	for i in bands.size():
		var id: String = bands[i]
		if id == "hallow" and w.s.size != 1: give.call("band", id, {"k": "far"})
		elif i % 5 in [0, 3] and not free.is_empty() and w.s.relics.filter(func(q): return q.at.k == "rival").size() < 2: give.call("band", id, {"k": "rival", "id": free.pop_back()})
		elif i % 5 in [1, 4] and w.s.relics.filter(func(q): return q.at.k == "sitter").size() < 2: give.call("band", id, sitting.call())
		else: give.call("band", id, buried.call())
	# glasses: every crown has one, on its best host, and thinks that it is a medal
	for n in crowns if crowns.size() < 6 else crowns.filter(func(n): return not best_host(w, n.id).is_empty()).slice(0, glasses.size() - 3): # three of the eight are lost, however many people want one
		if glasses.is_empty(): break
		var a := best_host(w, n.id)
		if not a.is_empty(): _hang(w, {"kind": "glass", "id": glasses.pop_back(), "at": {}, "nights": 0, "chapters": 0, "known": false, "lead": {}}, a, true)
	for i in glasses.size(): give.call("glass", glasses[i], {"k": "market", "id": markets.pop_back()} if i == 0 and not markets.is_empty() else buried.call())
	# books: every realm has one in its greatest library, or the six great ones have, where there are more than that
	for n in crowns.slice(0, 6):
		var seat := greatest(w, n.id)
		if not seat.is_empty() and not books.is_empty(): give.call("book", books.pop_back(), {"k": "shelf", "id": seat.id})
	for i in books.size():
		var where_: Dictionary = buried.call() if i > 2 else sitting.call()
		if i == 0 and not markets.is_empty(): where_ = {"k": "market", "id": markets.pop_back()}
		elif i == 1 and not towns.is_empty():
			var sid: int = towns.pop_back()
			var keeper := _keeper(w, sid)
			if keeper >= 0: where_ = {"k": "person", "id": keeper}
		give.call("book", books[i], where_)
	w.s.version += 1

static func _keeper(w: World, sid: int) -> int: # somebody with a good chair and a good lamp
	var folk: Dictionary = Folk.town(w, sid)
	var list: Array = folk.people.filter(func(p): return p.age > 30 and p.state == "here")
	if list.is_empty(): return -1
	return list.reduce(func(a, b): return b if folk.homes[b.hh].purse > folk.homes[a.hh].purse else a).id

static func best_host(w: World, nat: int) -> Dictionary:
	var list: Array = w.s.armies.filter(func(a): return a.nation == nat and not a.get("patrol", false) and a.get("glass", 0) == 0)
	if list.is_empty(): return {}
	return list.reduce(func(a, b): return b if b.captain.rank > a.captain.rank or b.captain.rank == a.captain.rank and b.men > a.men + 1.0 else a)
static func greatest(w: World, nat: int) -> Dictionary: # a realm's greatest city: its capital, while it holds it
	var cap_: Dictionary = w.s.setts[w.nation(nat).capital]
	if cap_.owner == nat: return cap_
	var own: Array = w.s.setts.filter(func(t): return t.owner == nat)
	return {} if own.is_empty() else own.reduce(func(a, b): return b if b.type > a.type else a)

# ---------------------------------------------------------------- where it is
static func where(w: World, q: Dictionary) -> Vector2:
	var s: Dictionary = Shore.home(w)
	match q.at.k:
		"poi": return s.pois[q.at.id].pos
		"sitter": return s.hamlets[q.at.id].pos
		"rival": return s.rivals[q.at.id].pos
		"host": for a in s.armies: if a.id == q.at.id: return a.pos
		"shelf", "market": return s.setts[q.at.id].pos
		"person": return s.setts[int(q.at.id) / 1000].pos
	return Vector2.INF

static func holder(w: World, q: Dictionary) -> String: # for the journal, once you know
	var s: Dictionary = Shore.home(w)
	match q.at.k:
		"hero": return "you have it"
		"mate": return "%s is wearing it" % q.at.name
		"poi": return "it is somewhere in %s" % s.pois[q.at.id].name
		"sitter": return "%s has it, in %s" % [q.at.who, s.hamlets[q.at.id].name]
		"rival": return "%s has it, and thinks that it is luck" % s.rivals[q.at.id].name
		"host": for a in s.armies: if a.id == q.at.id: return "the %s of the %s has it. They are always early" % [a.name, s.nations[a.nation].adj]
		"shelf": return "it is on a shelf in %s" % s.setts[q.at.id].name
		"person": return "%s has it, in %s, and cannot finish it" % [Folk.person(w, q.at.id).name if not Shore.here(w) else "somebody", s.setts[int(q.at.id) / 1000].name]
		"market": return "it will come up on market day in %s, wrongly described" % s.setts[q.at.id].name
		"stopped": return "you laid it on its side. Nothing is owing"
		"far": return "it went home with its owner, over the sea"
	return "nobody knows where it is"

# ---------------------------------------------------------------- yours
static func mine(w: World, kind := "") -> Array: return all(w).filter(func(q): return q.at.k == "hero" and (kind == "" or q.kind == kind))
static func worn(w: World) -> Array: return all(w).filter(func(q): return q.at.k == "hero" and q.kind == "band" and q.at.on != "")
static func on(w: World, wrist: String) -> Dictionary:
	for q in all(w): if q.at.k == "hero" and q.at.on == wrist: return q
	return {}

static func take(w: World, q: Dictionary) -> void: # it is yours now, and if there is a wrist free it is on it
	_unhang(w, q)
	var spot := ""
	if q.kind == "band": spot = "left" if on(w, "left").is_empty() else "right" if on(w, "right").is_empty() else ""
	q.at = {"k": "hero", "on": spot}
	q.known = true
	q.lead = {}
	if q.has("knew") and q.nights < STIRS: q.nights = STIRS # you woke it, in another age
	Shore.home(w).version += 1

static func wear(w: World, q: Dictionary, spot: String) -> void: # "left", "right", "neck" or "" for the pack
	if spot != "":
		var old := on(w, spot)
		if not old.is_empty(): old.at.on = ""
	q.at = {"k": "hero", "on": spot}

static func lend(w: World, q: Dictionary, m: Dictionary) -> void: # to one of your company
	for o in all(w): if o.at.k == "mate" and o.at.name == m.name: o.at = {"k": "hero", "on": ""}
	q.at = {"k": "mate", "name": m.name}

static func company(w: World, h: Dictionary) -> Array: # every band that is with you and awake enough to count: yours, and those of people on their feet
	var here := {}
	for m in h.retinue: if not m.has("away"): here[m.name] = true
	return all(w).filter(func(q): return q.kind == "band" and (q.at.k == "hero" and q.at.on != "" or q.at.k == "mate" and here.has(q.at.name)))

## Bands whose wearer has left, or died. They come back to you if somebody could go and look, and otherwise they are lying where it happened.
static func gather(w: World, h: Dictionary, lost := false) -> Array:
	var names := {}
	for m in h.retinue: names[m.name] = true
	var out := []
	for q in all(w): if q.at.k == "mate" and not names.has(q.at.name):
		out.append([q, q.at.name])
		q.at = {"k": "loose", "h": w.s.hour} if lost else {"k": "hero", "on": ""}
	return out

static func state(q: Dictionary) -> String: return "awake" if q.nights >= WAKES else "stirring" if q.nights >= STIRS else "asleep"
static func strength(q: Dictionary) -> float: return 2.0 if q.nights >= WAKES else 1.5 if q.nights >= STIRS else 1.0
static func pair(a: String, b: String) -> String: # the name of the pair if they sat next to each other
	for k in [a + "+" + b, b + "+" + a]: if PAIRS.has(k): return k
	return ""
static func pair_worn(w: World) -> String:
	var two := worn(w)
	return pair(two[0].id, two[1].id) if two.size() == 2 else ""
static func watches(ids: Array) -> Array: # which watches are all there. The captain stands in for one who is missing
	var out := []
	for k in WATCHES:
		var gone: int = WATCHES[k].filter(func(x): return not x in ids).size()
		if gone == 0 or gone == 1 and "hallow" in ids: out.append(k)
	return out
static func table(w: World, h: Dictionary) -> bool: return company(w, h).size() == RING.size() # all ten at one table

static func text(q: Dictionary) -> String: # what a band is doing for whoever wears it
	var out := {}
	_band(q, out, 1.0)
	var said := DB.mods_text(out.mods) if not out.mods.is_empty() else ""
	for a in out.attrs: said = "+%d %s" % [out.attrs[a], a.capitalize()] + (", " + said if said != "" else "")
	return said
static func _band(q: Dictionary, out: Dictionary, share: float) -> void:
	out.get_or_add("mods", {})
	out.get_or_add("attrs", {})
	var k := strength(q) * share
	if ATTR.has(q.id): out.attrs[ATTR[q.id]] = out.attrs.get(ATTR[q.id], 0) + roundi(GIFT * k)
	else: DB.add_mods(out.mods, ASLEEP[q.id], k)
	if q.nights >= WAKES and share >= 1.0:
		if AWAKE[q.id] != "": out.mods[AWAKE[q.id]] = 1.0
		if MORE.has(q.id): DB.add_mods(out.mods, MORE[q.id])

## Everything that you get from what you wear, what your people wear and what you have read today: {mods, attrs}.
static func gifts(w: World, h: Dictionary) -> Dictionary:
	var out := {"mods": {}, "attrs": {}}
	if all(w).is_empty(): return out
	var with := company(w, h)
	for q in with: _band(q, out, 1.0 if q.at.k == "hero" else 0.5)
	var two := pair_worn(w)
	if two != "": DB.add_mods(out.mods, PAIRS[two])
	for k in watches(with.map(func(q): return q.id)): if k != "chair" or not World.daylight(w.s.hour): DB.add_mods(out.mods, WATCH_MODS[k])
	if with.size() == RING.size(): DB.add_mods(out.mods, {"dmg_all": 0.15})
	var neck := on(w, "neck")
	if not neck.is_empty(): DB.add_mods(out.mods, OWN[neck.id])
	var r: Dictionary = h.get("reading", {})
	if not r.is_empty() and w.s.hour < r.until: DB.add_mods(out.mods, page(r.id))
	return out

static func page(id: String) -> Dictionary: # what a chapter does until the next day
	var out := {}
	if id == "hallow": return {"retinue_dmg": 0.15, "influence": 0.10}
	out["dmg_" + words().books[id].skill] = 0.12
	DB.add_mods(out, {"dale": {"heal": 0.10}, "fell": {"sp": 15.0}, "reach": {"crit": 0.04}, "holt": {"armor": 10.0}, "burn": {"sp_regen": 1.5}, "mere": {"mp": 20.0}, "crest": {"cdr": 0.05}, "haven": {"influence": 0.08}, "wick": {"stealth": 0.10}}.get(id, {}))
	return out

# ---------------------------------------------------------------- by the fire
## You took the first watch and told it something. Everything on your wrists heard. Returns the ones that changed.
static func heard(w: World) -> Array:
	var out := []
	for q in worn(w):
		var was := state(q)
		q.nights += 1
		if state(q) != was: out.append(q)
	return out

static func dream(w: World, near: Vector2, r: RandomNumberGenerator) -> Dictionary: # the land tells you where one of them is. {} when it has nothing to add
	if Shore.here(w): return {}
	var list: Array = all(w).filter(func(q): return q.lead.is_empty() and not q.known and q.at.k in ["poi", "sitter", "rival", "host", "shelf", "person", "market"] and not (q.at.k == "host" and w.army(q.at.id).get("nation", -1) == w.s.player_nation))
	if list.is_empty(): return {}
	list.sort_custom(func(a, b): return where(w, a).distance_squared_to(near) < where(w, b).distance_squared_to(near))
	var q: Dictionary = list[mini(r.randi() % 4, list.size() - 1)]
	var spot := where(w, q)
	var wide := w.far(420.0)
	var kind: String = w.s.pois[q.at.id].kind if q.at.k == "poi" else q.at.k
	var said: Array = words().leads[kind]
	q.lead = {"pos": spot + Vector2.from_angle(r.randf() * TAU) * wide * r.randf_range(0.15, 0.7), "r": wide, "text": said[r.randi() % said.size()], "h": w.s.hour, "near": w.nearest_sett(spot).name}
	return q

# ---------------------------------------------------------------- books
static func shelf(w: World, nat: int) -> Dictionary: # which books the clerks of this realm are copying from: {id: true}
	if w._shelf_at != w.s.version:
		w._shelf_at = w.s.version
		w._shelves = {}
		if not Shore.here(w):
			for q in w.s.get("relics", []): if q.at.k == "shelf": w._shelves.get_or_add(w.s.setts[q.at.id].owner, {})[q.id] = true
	return w._shelves.get(nat, {})
static func library(w: World, t: Dictionary) -> bool: return t.type == 2 or Warden.is_capital(w, t)
static func give_book(w: World, q: Dictionary, sid: int) -> void:
	q.at = {"k": "shelf", "id": sid}
	w.s.version += 1

static func read_block(w: World, h: Dictionary) -> String: return "You have read enough for one day" if w.s.hour < h.get("read", -99.0) + 20.0 else ""
static func read(w: World, h: Dictionary, q: Dictionary) -> Dictionary: # {text, xp, late}
	var b: Dictionary = words().books[q.id]
	var hour := fmod(w.s.hour, 24.0)
	var late := hour < 4.0
	var n: int = q.chapters
	q.chapters += 1
	h["read"] = w.s.hour
	h["reading"] = {"id": q.id, "until": w.s.hour + 24.0}
	if late: Sleep.stir(w, Sleep.county_at(w, w.s.get("fire", Vector2.ZERO)), -0.08)
	return {"text": b.chapters[n] if n < b.chapters.size() else words().more[n % words().more.size()], "xp": (CHAPTER_XP if n < FIRST else 8.0) * (1.5 if late else 1.0), "late": late, "skill": b.skill}

static func sacked(w: World, sid: int) -> Array: # somebody carries it off, or it was never on that shelf
	var out := at(w, "shelf", sid)
	for q in out: q.at = {"k": "loose", "h": w.s.hour}
	if not out.is_empty(): w.s.version += 1
	return out

# ---------------------------------------------------------------- glasses, and what an army does with one
static func _hang(w: World, q: Dictionary, a: Dictionary, fresh := false) -> void:
	if fresh: w.s.relics.append(q)
	_unhang(w, q)
	q.at = {"k": "host", "id": a.id}
	a["glass"] = q.id
static func _unhang(w: World, q: Dictionary) -> void:
	if q.kind == "glass" and q.at.get("k", "") == "host":
		for a in Shore.home(w).armies: if a.id == q.at.id: a.erase("glass")
static func hang(w: World, q: Dictionary, a: Dictionary) -> Dictionary: # on a captain of yours. What they were wearing comes back to you
	var old := of_host(w, a)
	if not old.is_empty(): take(w, old)
	_hang(w, q, a)
	q.known = true
	q.lead = {}
	return old
static func of_host(w: World, a: Dictionary) -> Dictionary: return rec(w, "glass", a.glass) if a.has("glass") else {}
static func stop(w: World, q: Dictionary, county: int) -> void: # "Nothing is owing."
	_unhang(w, q)
	q.at = {"k": "stopped", "county": county, "h": w.s.hour}
	q.lead = {}
	Sleep.stir(w, county, 0.35)
static func stopped(w: World) -> int: return all(w).filter(func(q): return q.at.k == "stopped").size()
static func running(w: World) -> Array: return all(w).filter(func(q): return q.kind == "glass" and (q.at.k == "host" or q.at.k == "hero" and q.at.on == "neck"))

static func pace(w: World, a: Dictionary) -> float: return (1.25 if a.get("glass", 0) == 2 else 1.0) * (1.06 if shelf(w, a.nation).has("reach") else 1.0) * (1.05 if Eleven.chair(w, a.nation, "pace") else 1.0)
static func eats(w: World, a: Dictionary) -> float: return (0.5 if a.get("glass", 0) == 6 else 1.0) * (0.88 if shelf(w, a.nation).has("burn") else 1.0) * (0.9 if Eleven.chair(w, a.nation, "bread") else 1.0) * (0.5 if Eleven.near(w, "bread", a.pos) else 1.0)
static func dry(w: World, a: Dictionary) -> bool: return shelf(w, a.nation).has("mere") # weather is only water
static func rest(w: World, a: Dictionary) -> float: return (0.85 if shelf(w, a.nation).has("crest") else 1.0) * (0.9 if Eleven.chair(w, a.nation, "rest") else 1.0) * (0.7 if Eleven.near(w, "rest", a.pos) else 1.0)
static func levy(w: World, nat: int) -> float: return (1.06 if shelf(w, nat).has("hallow") else 1.0) * (1.05 if Eleven.chair(w, nat, "levy") else 1.0)
static func returns(w: World, a: Dictionary) -> float: return (0.33 if a.get("glass", 0) == 4 else 0.0) + (0.1 if shelf(w, a.nation).has("dale") else 0.0) + (0.12 if Eleven.chair(w, a.nation, "home") else 0.0) # of the lost, who walk in before dawn
static func siege(w: World, list: Array) -> Dictionary: # {works, will}: how much sooner a town gives way to these
	var out := {"works": 1.0, "will": 1.0}
	for a in list:
		if a.get("glass", 0) == 8: out.will = 1.3
		elif Eleven.chair(w, a.nation, "will"): out.will = maxf(out.will, 1.15)
		if Eleven.chair(w, a.nation, "works"): out.works = maxf(out.works, 1.12)
		if a.get("glass", 0) == 8 or shelf(w, a.nation).has("fell"): out.works = maxf(out.works, 1.12 if a.get("glass", 0) != 8 else 1.25)
	return out

static func force(w: World, b: Dictionary, attack: bool) -> float: # what one side of a battle is worth beside what it would be
	var ids: Array = b.armies if attack else b.defenders
	var gain := 0.0
	var men := 0.0
	for id in ids:
		var a := w.army(id)
		if a.is_empty(): continue
		var k := 1.0
		match int(a.get("glass", 0)):
			1: if attack: k *= 1.12
			5: k *= 1.10
			7: if not attack: k *= 1.20
		if not attack and b.sid >= 0 and Eleven.chair(w, a.nation, "wall"): k *= 1.06
		var books := shelf(w, a.nation)
		if not books.is_empty():
			if books.has("wick") and b.sid < 0: k *= 1.06
			if books.has("holt") and b.sid >= 0 and not attack and w.s.setts[b.sid].type > 0: k *= 1.08
		gain += a.men * (k - 1.0)
		men += a.men
	return 1.0 + gain / maxf(maxf(men, b.atk0 if attack else b.def0), 1.0)

## A beaten host loses its glass to whoever beat it. `you`: which side you were on, 0 or 1, or -1 when you were not there.
static func after_battle(w: World, b: Dictionary, atk_won: bool) -> void:
	if b.has("truce") or Shore.here(w): return
	var won: Array = b.armies if atk_won else b.defenders
	for id in (b.defenders if atk_won else b.armies):
		var a := w.army(id)
		if not a.has("glass"): continue
		var q := of_host(w, a)
		if q.is_empty(): continue
		var from: String = a.captain.name
		if b.get("you", -1) == (0 if atk_won else 1):
			take(w, q)
			w.log_event("glass", "%s was wearing %s. It is still running." % [from, plain(q)], {"yours": true})
			continue
		var next: Array = won.map(func(x): return w.army(x)).filter(func(x): return not x.is_empty() and not x.has("glass") and not x.get("patrol", false))
		if next.is_empty():
			_unhang(w, q)
			q.at = {"k": "loose", "h": w.s.hour}
		else:
			next.sort_custom(func(x, y): return x.men > y.men)
			_hang(w, q, next[0])
			if q.known or a.nation == w.s.player_nation: w.log_event("glass", "The %s took something from round the neck of %s. They have been early for everything since." % [next[0].name, from], {"nation": next[0].nation})
		if a.nation == w.s.player_nation: q.known = true

static func dawn(w: World) -> void:
	if Shore.here(w) or not w.s.has("relics"): return
	for q in w.s.relics:
		match q.at.k:
			"host":
				var a := w.army(q.at.id)
				if a.is_empty(): q.at = {"k": "loose", "h": w.s.hour}
				else:
					Sleep.stir(w, Sleep.county_at(w, a.pos), -DRAIN) # an hour has to come from somewhere
					if q.id == 3:
						Morale.lift(a, 0.04)
						a.heart = maxf(Morale.heart(a), 0.5)
					if not q.known and a.nation != w.s.player_nation and a.known and w.rng.randf() < 0.12:
						q.known = true
						w.log_event("glass", "The scouts have noticed that the %s of the %s is always early. Nobody can say how." % [a.name, w.nation(a.nation).adj], {"nation": a.nation})
			"hero": if q.at.on == "neck": Sleep.stir(w, Sleep.county_at(w, w.s.get("fire", Vector2.ZERO)), -DRAIN)
			"rival": if w.s.rivals[q.at.id].state == "dead": q.at = {"k": "loose", "h": w.s.hour}
			"poi": if w.s.pois[q.at.id].cleared >= 0.0: q.at = {"k": "loose", "h": w.s.hour} # somebody got there first
			"person": if Folk.person(w, q.at.id).state in ["dead", "gone"]: q.at = {"k": "loose", "h": w.s.hour}
			"loose": if w.s.hour - q.at.h > LOOSE * 24.0: _settle(w, q)
	for a in w.s.armies: if shelf(w, a.nation).has("haven"): Morale.lift(a, 0.004)
	var spent := running(w).size()
	w.s["spent"] = w.s.get("spent", 0) + spent
	if spent > 0: # the old rank stands a night for every one that is used
		var f := Fate.by_id(w, "oldhost")
		if not f.is_empty() and f.stage in ["buried", "omens"] and f.has("omens"): f.omens -= 0.6 * spent
	for a in w.s.armies: if a.nation == w.s.player_nation and a.has("glass"): of_host(w, a).known = true

static func _settle(w: World, q: Dictionary) -> void: # what was dropped finds somewhere to be
	var pois: Array = w.s.pois.filter(func(p): return p.kind in ["barrow", "ruin", "cave"] and p.cleared < 0.0 and at(w, "poi", p.id).is_empty())
	var markets: Array = w.s.setts.filter(func(t): return MarketDay.has(w, t) and at(w, "market", t.id).is_empty())
	var free: Array = w.s.rivals.filter(func(x): return x.state != "dead" and at(w, "rival", x.id).is_empty())
	var pick := func(a: Array) -> Dictionary: return a[w.rng.randi() % a.size()]
	if q.kind == "band" and not free.is_empty() and (w.rng.randf() < 0.3 or pois.is_empty()): q.at = {"k": "rival", "id": pick.call(free).id}
	elif q.kind != "band" and not markets.is_empty() and (w.rng.randf() < 0.5 or pois.is_empty()): q.at = {"k": "market", "id": pick.call(markets).id}
	elif not pois.is_empty(): q.at = {"k": "poi", "id": pick.call(pois).id}
	else:
		q.at.h = w.s.hour
		return
	q.known = false
	q.lead = {}

static func fated(w: World, f: Dictionary, yours: bool) -> Array: # a destiny is over, and what it was after belongs to somebody
	var out: Array = all(w).filter(func(q): return q.at.k == "fate" and q.at.id is String and q.at.id == f.id)
	for q in out:
		q["fate"] = f.id
		if yours: take(w, q)
		elif f.get("settled_by", -1) >= 0: q.at = {"k": "rival", "id": f.settled_by}
		else: q.at = {"k": "loose", "h": w.s.hour}
	return out

static func pass_on(w: World, was: Array) -> void: # an age later. A band that you woke still knows you, whoever is wearing it
	for q in was: if q.kind == "band" and q.nights >= STIRS:
		var now := rec(w, "band", q.id)
		if not now.is_empty(): now["knew"] = q.nights
