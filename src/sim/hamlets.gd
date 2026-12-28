class_name Hamlets extends RefCounted
## Small places without walls. {id, name, kind, pos, county, houses, stores, right, trouble, solved, secret, told, face, met, empty}
## `right` is what they think of you, 0 to 100; at 70 you have hearthright. They change hands with the county round them.
const KINDS := {
	"drovers": {"name": "Drovers' rest", "trade": "cattle and trails", "offer": "Learn the trails of this county", "mods": {"move": 0.03}},
	"charcoal": {"name": "Charcoal burners", "trade": "fuel for forges", "offer": "Take coal and iron to the nearest siege of ours", "mods": {"dmg_fire": 0.04}},
	"ferry": {"name": "Ferry landing", "trade": "crossings", "offer": "Hear who has crossed lately", "mods": {"sp_regen": 1.0}},
	"herbs": {"name": "Herb gardens", "trade": "honey and herbs", "offer": "Take four bundles of herbs", "mods": {"hp_regen": 0.6}},
	"quarry": {"name": "Quarry camp", "trade": "dressed stone", "offer": "Send masons to our nearest broken wall or bridge", "mods": {"armor": 6}},
	"veterans": {"name": "Veterans' farmstead", "trade": "barley, and stories", "offer": "Let the old soldiers drill your greenest follower", "mods": {"retinue_hp": 0.05}},
	"hermit": {"name": "Hermitage", "trade": "silence", "offer": "Sit with the hermit for a day", "mods": {"mp_regen": 0.8}},
	"weavers": {"name": "Weavers of banners", "trade": "cloth", "offer": "Have a banner mended for the host nearest you", "mods": {"influence": 0.04}},
	"smugglers": {"name": "Quiet cove", "trade": "fish, they say", "offer": "Sell without questions", "mods": {"dmg_shadow": 0.04}},
	"mourners": {"name": "Mourners' village", "trade": "candles", "offer": "Hear what really happened on the nearest battlefield", "mods": {"dmg_faith": 0.04}},
	"camp": {"name": "Travellers' camp", "trade": "letters between enemies", "offer": "Read the letters they carry", "mods": {"price": 0.02}},
	"plain": {"name": "", "trade": "nothing much", "offer": "Stay to supper", "mods": {"sp": 5}}}
const TROUBLES := {
	"wolves": {"text": "Wolves come down every night. We have stopped counting sheep and started counting children.", "do": "Wait for them tonight"},
	"hunger": {"text": "The barn is empty and it is a long way to the harvest.", "do": "Give 20 grain"},
	"debt": {"text": "The reeve wants 80 gold by the week's end or he takes the plough.", "do": "Pay 80 gold"},
	"fever": {"text": "Four are sick in one house. We have run out of anything that helps.", "do": "Give 2 herbs"},
	"tithe": {"text": "The quartermaster has us down for a second levy. He has miscounted, or he has not.", "do": "Speak for them: 8 influence"}}
## Left in peace with a full barn, a hamlet builds. `base` is how many houses it began with, `thrive` the good days since the last roof.
const GOOD := 16.0           # quiet days for one more house
const ALONE := 8             # as far as it gets by itself. Beyond that somebody has to come
const MOST := 12
const FENCED := 9            # from here on it keeps a fence and a watch, sends bread to its county seat, and people for its walls
const ROOM := 6.0            # people to a house
const HOME := 70.0                                   # hearthright

static func settle(w: World) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "hamlets"])
	w.s["hamlets"] = []
	var kinds := KINDS.keys()
	for c in w.s.counties:
		var n := r.randi_range(2, 3)
		for attempt in 260:
			if n == 0: break
			var a := r.randf() * TAU
			var p: Vector2 = c.pos + Vector2.from_angle(a) * r.randf_range(140.0, 900.0) * w.land.scale
			var hgt := w.land.raw(p.x, p.y)
			if hgt < 2.4 or hgt > 34.0 or absf(p.x) > w.land.hx * 0.88 or absf(p.y) > w.land.hz * 0.86 or not w.land.river_at(p, 40.0).is_empty(): continue
			if w.s.setts.any(func(t): return t.pos.distance_to(p) < World.radius(t) + 150.0) or w.s.pois.any(func(q): return q.pos.distance_to(p) < 95.0) or w.s.hamlets.any(func(h): return h.pos.distance_to(p) < 260.0): continue
			if w.s.edges.any(func(e): return Geometry2D.get_closest_point_to_segment(p, w.s.setts[e[0]].pos, w.s.setts[e[1]].pos).distance_to(p) < 45.0 + w.s.setts[e[0]].pos.distance_to(w.s.setts[e[1]].pos) * 0.075): continue
			n -= 1
			var fit: Array = kinds.filter(func(k): return _suits(w, k, p, hgt))
			var kind: String = fit[r.randi() % fit.size()]
			var id: int = w.s.hamlets.size()
			w.s.hamlets.append({"id": id, "name": _name(r), "kind": kind, "pos": p, "county": c.id, "houses": r.randi_range(2, 6), "stores": 60.0, "right": 0.0, "trouble": "" if r.randf() < 0.15 else TROUBLES.keys()[r.randi() % 5],
				"secret": ["path", "flaw", "cache", "path"][r.randi() % 4], "told": false, "face": World._FIRST[r.randi() % World._FIRST.size()], "met": false, "empty": 0.0, "used": -99.0})
	for c in w.s.counties: # every tradition's fire has somebody tending it; every county has one ordinary place if it can
		var mine: Array = w.s.hamlets.filter(func(h): return h.county == c.id)
		if mine.size() >= 3 and not mine.any(func(h): return h.kind == "plain"): mine.back().kind = "plain"

static func _name(r: RandomNumberGenerator) -> String:
	return ["Nether ", "Little ", "Old ", "High ", "Far ", "", "", ""][r.randi() % 8] + ["Thistle", "Goose", "Candle", "Badger", "Barley", "Rook", "Sallow", "Pease", "Hazel", "Otter", "Tansy", "Wether"][r.randi() % 12] + ["cote", "croft", "ley", "garth", "beck", "stow", "combe", "thorpe", " End", " Hollow"][r.randi() % 10]

static func _suits(w: World, k: String, p: Vector2, hgt: float) -> bool:
	var b := w.land.rough_biome(p.x, p.y)
	match k:
		"charcoal": return b == Land.Biome.WOODLAND
		"quarry", "hermit": return hgt > 14.0
		"smugglers", "ferry": return hgt < 9.0
		"herbs": return b in [Land.Biome.MEADOW, Land.Biome.MARSH, Land.Biome.WOODLAND]
	return true

static func title(h: Dictionary) -> String: return h.name if KINDS[h.kind].name == "" else "%s, %s" % [h.name, KINDS[h.kind].name.to_lower()]
static func holder(w: World, h: Dictionary) -> int: return w.s.setts[w.s.counties[h.county].seat].owner
static func home(h: Dictionary) -> bool: return h.right >= HOME and (h.empty <= 0.0 or h.has("village")) # a village does not forget either

static func like(w: World, h: Dictionary, by: float) -> bool: # true the day they call it yours
	var was := home(h)
	h.right = clampf(h.right + by, -50.0, 100.0)
	if home(h) and not was:
		w.log_event("hearthright", "%s counts you as its own." % h.name, {"hamlet": h.id})
		return true
	return false

static func mods(w: World) -> Dictionary: # what your hearths give you, whoever rules
	var m := {}
	for h in w.s.get("hamlets", []): if home(h): DB.add_mods(m, KINDS[h.kind].mods)
	return m

static func fenced(h: Dictionary) -> bool: return h.houses >= FENCED
static func build(w: World, h: Dictionary) -> void: # one more roof
	h.get_or_add("base", h.houses)
	h.houses += 1
	h["thrive"] = 0.0
	w.log_event("hamlet_grown", "%s has put up a fence, and somebody walks round it at night. There are nine houses inside." % h.name if h.houses == FENCED else "There is a new roof in %s. That makes %d." % [h.name, h.houses], {"hamlet": h.id, "pos": h.pos, "fence": h.houses == FENCED})
## Where people from the country are sleeping in the street, near enough to walk here. {} if nobody is.
static func roofless(w: World, h: Dictionary) -> Dictionary:
	return w.nearest_sett(h.pos, func(t): return t.refugees >= ROOM and t.owner == holder(w, h) and t.battle < 0 and not t.has("siege") and t.pos.distance_to(h.pos) < w.far(1300.0))
static func bring(w: World, h: Dictionary, t: Dictionary) -> void:
	t.refugees = maxf(t.refugees - ROOM, 0.0)
	t["mood"] = minf(t.get("mood", 0.5) + 0.02, 1.0)
	h.stores = maxf(h.stores - 15.0, 0.0)
	h["came"] = w.s.hour
	build(w, h)
static func _thrive(w: World, h: Dictionary) -> void:
	if fenced(h):
		var seat: Dictionary = w.s.setts[w.s.counties[h.county].seat]
		if seat.battle < 0 and not seat.has("siege"):
			seat.food = minf(seat.food + 1.2, Logistics.STORAGE[seat.type])
			if seat.garrison < World.CAP[seat.type]: seat.garrison = minf(seat.garrison + 0.7, World.CAP[seat.type])
	var well: bool = h.stores > 60.0 and h.trouble == "" and w.s.hour > h.get("robbed", {}).get("h", -999.0) + 240.0
	h["thrive"] = maxf(h.get("thrive", 0.0) + (1.0 if well else -0.5), 0.0)
	if h.thrive >= GOOD and h.houses < ALONE: build(w, h)

static func dawn(w: World) -> void:
	for h in w.s.hamlets:
		if h.empty > 0.0:
			h.empty -= 1.0
			if h.empty <= 0.0:
				h.stores = 15.0
				w.log_event("hamlet_back", "Smoke again from the chimneys of %s. They have come home." % h.name, {"hamlet": h.id})
			continue
		h.stores = minf(h.stores + 2.4 * Country.HARVEST[Country.season(w)], 100.0)
		for a in w.s.armies:
			if a.state == "fight" or a.pos.distance_squared_to(h.pos) > w.far(330.0) ** 2: continue
			var kind_: bool = a.nation == holder(w, h) and a.supply > 55.0
			var took := minf(a.men * (0.012 if kind_ else 0.05) * (0.4 if fenced(h) else 1.0), h.stores)
			h.stores -= took
			a.supply = minf(a.supply + took * 0.45, 100.0)
			if took > 6.0: h["robbed"] = {"by": a.nation, "h": w.s.hour}
		if h.stores < 3.0 and h.get("robbed", {}).get("h", -99.0) > w.s.hour - 30.0: _flee(w, h)
		_thrive(w, h)
		if h.trouble == "" and w.rng.randf() < 0.012: h.trouble = ["wolves", "wolves", "hunger", "debt", "fever", "tithe"][w.rng.randi() % 6] if Country.season(w) == 3 else TROUBLES.keys()[w.rng.randi() % 5]

static func _flee(w: World, h: Dictionary) -> void:
	h.empty = 18.0 + 4.0 * mini(h.houses, 6)
	var by: int = h.robbed.by
	var t := w.nearest_sett(h.pos, func(x): return x.battle < 0 and not x.has("siege") and x.owner != by)
	if t.is_empty(): t = w.nearest_sett(h.pos)
	t.refugees += h.houses * ROOM
	h["thrive"] = 0.0
	if h.houses > h.get("base", h.houses): h.houses = maxi(h.houses - 2, h.base) # not everybody comes home
	w.log_event("refugees", "The %s have eaten %s empty. Its people are on the road to %s." % [w.nation(by).name, h.name, t.name], {"hamlet": h.id, "sid": t.id, "by": by, "pos": h.pos})

## What an old hand tells a friend. Knowing it is worth something in the war.
static func tell(w: World, h: Dictionary) -> String:
	h.told = true
	var t := w.nearest_sett(h.pos, func(x): return x.type > 0)
	match h.secret:
		"flaw":
			var f := Siege.fort(w, t)
			if not w.s.player_nation in f.known: f.known.append(w.s.player_nation)
			return "\"You did not hear it from me. %s has %s.\"" % [t.name, Siege.FLAWS[f.flaw].text]
		"path":
			t["hidden"] = {"by": w.s.player_nation, "uses": 3}
			return "\"There is a way to %s the soldiers do not know. Wagons can manage it at night, three times or so before somebody notices.\"" % t.name
	return "\"My grandmother buried it the last time the soldiers came. She never said which side.\""
