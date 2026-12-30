class_name Shore extends RefCounted
## The sea, and what is on the other side of it. Kethra is a World like any other, with three powers and a war of its own. It hangs on the home world as
## `far_world` (saved in world.s.far) and both keep the same clock. When you cross, the two change places: the shore you stand on is always the world.
const POWERS := [
	{"name": "Upper Houses", "adj": "High Stair", "riders": "Sluicewards", "color": Color(0.55, 0.35, 0.7)},
	{"name": "Fleet of Gardens", "adj": "Garden", "riders": "Oars", "color": Color(0.2, 0.62, 0.55)},
	{"name": "Courts of Soundings", "adj": "Sounding", "riders": "Poles", "color": Color(0.86, 0.55, 0.3)}]
const PRE := ["Ama", "Bethe", "Chel", "Dhu", "Ishi", "Kesh", "Lau", "Mehe", "Nahr", "Oru", "Pheo", "Quas", "Rhe", "Sahl", "Teth", "Umbe", "Vash", "Yll", "Zeph", "Ankh"]
const SUF := ["ara", "ine", "uth", "ossa", "eph", "aline", "omar", "ith", "une", "assar", "ebris", "olay"]
const FIRST := ["Adu", "Belit", "Chiron", "Dalia", "Eshe", "Faruz", "Ghada", "Hamo", "Ineni", "Jahi", "Kepi", "Lamis", "Mehet", "Nefru", "Oba", "Pashe", "Qeb", "Reni", "Sabah", "Tiye"]
const LAST := ["of the Low Stair", "Sixth-Water", "Glassmother", "of the Long Oar", "Nine Fathoms", "Saltkeeper", "of the Dry Lock", "Windborrower", "Graft", "Returned"]
## Six arts nobody at home has a word for. Learnt from a crew, and a town can be taught them too.
const ARTS := {
	"sounding": {"name": "Sounding", "you": "You hear depth through a pole or a blade. Ships you sail in do not strike.", "town": "The ferries run at night", "mods": {"move": 0.03}},
	"glass": {"name": "Glass", "you": "You can keep the last light a lens saw. Hosts camped near you cannot hide.", "town": "A lens on the wall sees every host that comes near", "mods": {"crit": 0.03}},
	"salt": {"name": "Salt", "you": "A wound can be kept in its present state.", "town": "The stores last half as long again", "mods": {"hp": 20}},
	"wind": {"name": "Wind", "you": "You can borrow a gust from a sail.", "town": "No ship lies becalmed here", "mods": {"dmg_archery": 0.05, "dmg_storm": 0.05}},
	"grafting": {"name": "Grafting", "you": "Living wood joins across a break.", "town": "The gates have put out leaves. They mend themselves", "mods": {"armor": 6, "block": 0.03}},
	"return": {"name": "Return", "you": "Somebody has kept the other half of a promise. What you lose finds its way back to you.", "town": "People who went missing keep turning up", "mods": {"influence": 0.05}}}
## What a workshop makes, by the tradition of the place, and who across the water would want it.
const GOODS := {"blade": ["sword-steel", "a knifemaker"], "great": ["axe-heads", "a terrace-cutter"], "archery": ["yew staves", "a lens-hoister"], "bulwark": ["oak doors", "a lockkeeper"], "fire": ["black iron", "a kiln-keeper"],
	"frost": ["ice in straw", "a physician"], "storm": ["copper wire", "a kite-maker"], "faith": ["wax candles", "a keeper of graves"], "shadow": ["blue dye", "a dyer"], "command": ["drums", "a rower-captain"]}
const BACK := ["burning glass", "salt that keeps", "dried figs", "a rope that floats", "grafted vines"]
const DAYS := 6.0          # to cross, with a fair wind
const FLOWN := 160.0       # map distance a ship makes in an hour: three times what a cart does

static func here(w: World) -> bool: return w.s.has("shore") # is this the far side?
static func home(w: World) -> Dictionary: return w.s.get("far", w.s) if here(w) else w.s # the state of the home world, wherever you stand. While you are at home, the far one does not know where that is

## What you carry with you may belong to either shore. Records of a place keep `far`, the shore it is on, because the numbers mean other towns over there.
static func side(w: World, far: bool) -> Dictionary: return w.s if far == here(w) else w.s.get("far", {})
static func sett(w: World, sid: int, far: bool) -> Dictionary:
	var s := side(w, far)
	return s.setts[sid] if not s.is_empty() and sid >= 0 and sid < s.setts.size() else {}
const BOUND := ["contracts", "old_pledge", "taken_by", "harvested", "last_camp_practice"] # what stays on the shore it was made on
static func leave(w: World, h: Dictionary) -> void:
	w.s["left_here"] = {}
	for k in BOUND: if h.has(k):
		w.s.left_here[k] = h[k]
		h.erase(k)
static func pick_up(w: World, h: Dictionary) -> void:
	h.merge(w.s.get("left_here", {}), true)
	w.s.erase("left_here")
	h.get_or_add("contracts", [])
	h.get_or_add("harvested", {})
	h.get_or_add("last_camp_practice", -6.0)

# ---------------------------------------------------------------- harbours and passages
static func harbours(w: World) -> Array: # [{sid, d, pos}] places with deep water at the door, and where the boats lie
	if w.s.has("harbours"): return w.s.harbours
	var out: Array = Fate.coast(w).duplicate()
	w.s["harbours"] = out.slice(0, 6 if w.s.size != 2 else 10)
	return w.s.harbours
static func harbour(w: World, sid: int) -> Dictionary:
	for q in harbours(w): if q.sid == sid: return q
	return {}
static func hours(w: World, a: Vector2, b: Vector2) -> float: return maxf(a.distance_to(b) / (FLOWN * w.pace()), 3.0) + 2.0
static func risk(w: World, h: Dictionary, crossing: bool) -> float: # of coming ashore somewhere else, wet
	var r := 0.03 + (0.12 if Country.season(w) == 3 else 0.05 if Country.season(w) == 2 else 0.0) + (0.05 if crossing else 0.0)
	if "sounding" in h.get("arts", []): return 0.0
	return r * (1.0 - 0.09 * Crafts.rank(h, "seamanship"))

## The fog turns ordinary ships around. Something has to open the way: a destiny, a chart, or somebody who can steer by the sound of it.
static func way(w: World, h: Dictionary) -> String:
	if here(w): return "The same way back"
	if w.s.has("fog_open"): return w.s.fog_open
	if w.s.has("far_trade"): return "The reavers' own chart"
	for id in ["farsails", "reavers"]:
		var f := Fate.by_id(w, id)
		if not f.is_empty() and Fate.found(f).size() >= 8: return "A chart, put together from odd things"
	if Crafts.rank(h, "seamanship") >= 4: return "You can hear where the fog is thin"
	return ""

## Kethra is made the first time somebody finds the way. It has been at war since before you were born.
static func open(w: World, how: String) -> void:
	if w.far_world != null: return
	w.s["fog_open"] = how
	var before := minf(24.0 * 6.0, floorf(w.s.hour)) # nobody's clock begins before nought
	World.begin_at = floorf(w.s.hour) - before
	var f := World.create(hash([w.s.seed, "kethra"]) & 0x7fffffff, 0, w.s.diff, false, 3, 1, "kethra")
	World.begin_at = 8.0
	f.advance(before)
	f.s["epilogue"] = true
	f.s["born"] = w.s.get("born", 0.0)
	Soundings.lay(f)
	w.far_world = f
	w.s["far"] = f.s

## The two shores change places. Returns the world you now stand in.
static func cross(w: World) -> World:
	var f := w.far_world
	w.far_world = null
	w.s.erase("far")
	f.far_world = w
	f.s["far"] = w.s
	return f

# ---------------------------------------------------------------- one crate
## {id, goods, n, mark, maker, from, port, landing, to, buyer, stage, h, due, log}. It keeps its number, its mark and its story until somebody opens it.
static func ship(w: World, t: Dictionary, h: Dictionary) -> Dictionary:
	if w.far_world == null: open(w, way(w, h))
	var near: Array = harbours(w).filter(func(q): return not w.at_war(w.s.setts[q.sid].owner, t.owner))
	near.sort_custom(func(a, b): return w.s.setts[a.sid].pos.distance_to(t.pos) < w.s.setts[b.sid].pos.distance_to(t.pos))
	var f := w.far_world
	var land: Dictionary = harbours(f)[w.rng.randi() % harbours(f).size()]
	var makers: Array = Folk.town(w, t.id).people.filter(func(p): return p.trade == "smith" and p.state == "here")
	if makers.is_empty(): makers = Folk.town(w, t.id).people.filter(func(p): return p.age > 15 and p.state == "here")
	var buyers: Array = f.s.setts.filter(func(x): return x.type > 0 and x.id != land.sid)
	buyers.sort_custom(func(a, b): return a.pos.distance_to(f.s.setts[land.sid].pos) < b.pos.distance_to(f.s.setts[land.sid].pos))
	var to: Dictionary = buyers[w.rng.randi() % mini(4, buyers.size())]
	var folk: Array = Folk.town(f, to.id).people.filter(func(p): return p.age > 15 and p.state == "here")
	var buyer: Dictionary = folk[w.rng.randi() % folk.size()]
	var c := {"id": w._id(), "goods": GOODS[t.theme][0], "wanted": GOODS[t.theme][1], "n": 12, "maker": makers[0].id if not makers.is_empty() else -1, "mark": "%s, %s" % [makers[0].name if not makers.is_empty() else "somebody", t.name],
		"from": t.id, "port": near[0].sid if not near.is_empty() else -1, "landing": land.sid, "to": to.id, "buyer": buyer.id, "stage": "road", "h": w.s.hour, "due": 0.0, "log": []}
	if c.port < 0: return {}
	c.due = w.s.hour + 10.0 + _road(w, t.id, c.port)
	_note(c, w.s.hour, "Twelve crates of %s left the workshop of %s. Mark: a thumb pressed into the wax." % [c.goods, c.mark])
	home(w).get_or_add("crates", []).append(c)
	return c
static func _road(w: World, a: int, b: int) -> float: return World.march_hours(w.s.setts[a].pos.distance_to(w.s.setts[b].pos) * 1.25, World.SPEED * w.pace(), w.s.hour)
static func _note(c: Dictionary, h: float, text: String) -> void: c.log.append({"h": h, "text": text})

static func where(w: World, c: Dictionary) -> String: # as far as anybody can tell you
	return {"road": "on the road to the harbour", "quay": "on the quay, waiting for a ship", "sea": "at sea", "landed": "on the far quay", "stair": "going up the stairs to its buyer", "sold": "sold", "home": "paid for", "lost": "lost"}[c.stage]

static func tick(w: World) -> void: # once an hour, from the shore you stand on. Each step happens in the world it happens in
	var hs := home(w)
	if not hs.has("crates") or hs.crates.is_empty(): return
	var a: World = w.far_world if here(w) else w
	var b: World = w if here(w) else w.far_world
	for c in hs.crates: if w.s.hour >= c.due and not c.stage in ["home", "lost"]:
		var port: Dictionary = a.s.setts[c.port]
		var land: Dictionary = b.s.setts[c.landing]
		var to: Dictionary = b.s.setts[c.to]
		var from: Dictionary = a.s.setts[c.from]
		match c.stage:
			"road":
				if port.has("siege") or port.battle >= 0: # nobody opens a harbour gate for a cart in a siege
					if c.log.size() < 4: _note(c, w.s.hour, "The carts are waiting outside %s, which has other things on its mind." % port.name)
					c.due = w.s.hour + 24.0
				elif a.rng.randf() < 0.05 + (0.1 if Country.season(a) == 3 else 0.0):
					c.n -= 4
					c.stage = "quay"
					c.due = w.s.hour + 20.0
					_note(c, w.s.hour, "Four crates went into a ditch on the way to %s. The rest are on the quay." % port.name)
				else:
					c.stage = "quay"
					c.due = w.s.hour + 14.0
					_note(c, w.s.hour, "Weighed and chalked on the quay at %s. The harbour keeps one coin in twenty." % port.name)
					port.trade = minf(port.trade + 0.1, 1.0)
			"quay":
				c.stage = "sea"
				c.due = w.s.hour + DAYS * 24.0 * (1.35 if Country.season(a) == 3 else 1.0) * (0.75 if port.get("art", "") == "wind" else 1.0)
				_note(c, w.s.hour, "Under sail from %s, stowed between somebody's goats and somebody's wedding chest." % port.name)
			"sea":
				if a.rng.randf() < (0.16 if Country.season(a) == 3 else 0.05):
					c.stage = "lost"
					_note(c, w.s.hour, "The ship is overdue. A crate with a thumbprint in the wax came ashore near %s." % port.name)
					a.log_event("crate", "The ship out of %s is lost, and twelve crates of %s with it." % [port.name, c.goods], {"crate": c.id, "sid": port.id})
				else:
					c.stage = "landed"
					c.due = w.s.hour + 16.0
					_note(c, w.s.hour, "Landed at %s. A clerk of soundings wrote the shoreline down first, and the crates second." % land.name)
					land.trade = minf(land.trade + 0.15, 1.0)
			"landed":
				c.stage = "stair"
				c.due = w.s.hour + _road(b, c.landing, c.to)
				_note(c, w.s.hour, "Going up the water stairs from %s to %s, by mule." % [land.name, to.name])
			"stair":
				c.stage = "sold"
				c.due = w.s.hour + (DAYS + 2.0) * 24.0
				var buyer := Folk.person(b, c.buyer)
				to["mood"] = minf(to.get("mood", 0.5) + 0.06, 1.0)
				to["imports"] = {"goods": c.goods, "from": from.name, "crate": c.id, "h": w.s.hour}
				Folk.note(b, Folk.house(b, buyer), "Bought %d crates of %s from over the water." % [c.n, c.goods])
				Folk.remember(b, buyer, "The %s came from a place called %s. There is a thumb in the wax. I keep the lid." % [c.goods, from.name], 10.0)
				_note(c, w.s.hour, "Sold in %s to %s, %s, who kept the lid with the thumbprint in it." % [to.name, buyer.name, c.wanted])
			"sold":
				c.stage = "home"
				c["paid"] = roundi(c.n * 21.0 * (1.0 + 0.4 * a.rng.randf()))
				c["back"] = BACK[a.rng.randi() % BACK.size()]
				var maker := Folk.person(a, c.maker)
				if not maker.is_empty():
					Folk.house(a, maker).purse += 40.0
					Folk.note(a, Folk.house(a, maker), "Paid for work that crossed the sea. It came with %s and a letter nobody can read." % c.back)
				from.trade = minf(from.trade + 0.3, 1.0)
				from["mood"] = minf(from.get("mood", 0.5) + 0.05, 1.0)
				if "salt" in c.back: from.food += 60.0
				_note(c, w.s.hour, "The money came home to %s, and %s with it. %d gold is yours." % [from.name, c.back, c.paid])
				a.log_event("crate", "A letter from over the water: %s bought your %s. %d gold, and %s." % [Folk.person(b, c.buyer).name, c.goods, c.paid, c.back], {"crate": c.id, "sid": from.id, "paid": c.paid})
				if a != w: w.s["owed"] = w.s.get("owed", 0) + c.paid # it finds you when you are home
	if hs.crates.size() > 12: hs.crates = hs.crates.slice(-12)

# ---------------------------------------------------------------- arts that travel
static func crew(w: World, sid: int) -> Dictionary: # a crew ashore in this harbour, and the art they carry
	if not here(w) or harbour(w, sid).is_empty(): return {}
	var i: int = harbours(w).find(harbour(w, sid))
	var art: String = ARTS.keys()[i % ARTS.size()]
	var r := Fate.rng(w, ["crew", sid])
	return {"art": art, "ship": ["The Patient Heron", "Nine Fathoms", "The Second Opinion", "Late Rain", "The Widow's Compass", "Mostly Rope"][i % 6], "captain": "%s %s" % [FIRST[r.randi() % FIRST.size()], LAST[r.randi() % LAST.size()]],
		"doubter": "%s %s" % [FIRST[r.randi() % FIRST.size()], LAST[r.randi() % LAST.size()]]}
static func mods(h: Dictionary) -> Dictionary:
	var m := {}
	for k in h.get("arts", []): DB.add_mods(m, ARTS[k].mods)
	return m
static func dawn(w: World) -> void: # what a town does with an art somebody brought it
	for t in w.s.setts: if t.has("art"):
		match t.art:
			"salt": t.food = minf(t.food + Logistics.STORAGE[t.type] * 0.012, Logistics.STORAGE[t.type])
			"grafting": if t.has("fort") and not t.has("siege"): for i in t.fort.gates.size(): t.fort.gates[i] = minf(t.fort.gates[i] + 0.08, 1.0)
			"sounding", "wind": t.trade = minf(t.trade + 0.02, 1.0)
			"glass": for a in w.s.armies: if a.nation != t.owner and a.pos.distance_to(t.pos) < w.far(900.0): a.known = true
			"return": if w.s.get("folk", {}).has(t.id): for p in w.s.folk[t.id].people: if p.state in ["missing", "taken"] and not p.has("found_dead") and w.rng.randf() < 0.15: Folk.home(w, p, "by a road nobody had thought of")
