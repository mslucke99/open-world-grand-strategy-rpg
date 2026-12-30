class_name Sleep extends RefCounted
## How deeply the land lies asleep, one number for each county: world.s.sleep, 0 waking to 1 deep. Nobody is ever shown it.
## Fighting, sacked towns, people left unburied and hours that somebody has borrowed disturb it. Burying people, a quiet season and company by a fire settle it.
const USUAL := 0.78
const WORDS := ["waking", "restless", "light", "deep"]
const EDGES := [0.22, 0.45, 0.68]
const THIN := [0.7, 0.85, 0.95, 1.0]                  # what the land's gifts are worth in each
const SIGNS := {
	"waking": ["There are no birds in {county}. Nobody can say when they went.", "In {county} the wind blows and the grass does not move.", "A hillside has come down in {county}. It came down slowly, people say, as if it were turning over."],
	"restless": ["The wells in {county} taste of iron this week.", "Four cups walked off a table in {county}. The table was level.", "People in {county} are all having the same dream, and are too polite to mention it."],
	"light": ["The milk has turned in {county}, all of it, on the same morning.", "Nobody in {county} slept, and nobody can say why."],
	"deep": ["The dogs of {county} are lying asleep in the road.", "It was so still in {county} this morning that you could hear bread."]}

static func begin(w: World) -> void:
	if w.s.has("sleep"): return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "sleep"])
	w.s["sleep"] = w.s.counties.map(func(_c): return USUAL + r.randf_range(-0.06, 0.06))

static func of(w: World, county: int) -> float: return w.s.sleep[county] if w.s.has("sleep") and county >= 0 and county < w.s.sleep.size() else USUAL
static func band(v: float) -> int:
	for i in EDGES.size(): if v < EDGES[i]: return i
	return 3
static func word(w: World, county: int) -> String: return WORDS[band(of(w, county))]
static func gift(w: World, county: int) -> float: return THIN[band(of(w, county))]
static func county_at(w: World, p: Vector2) -> int: return w.nearest_sett(p).county

static func stir(w: World, county: int, by: float) -> void: # above nought settles it, below disturbs it
	if not w.s.has("sleep") or county < 0 or county >= w.s.sleep.size(): return
	var was := band(w.s.sleep[county])
	w.s.sleep[county] = clampf(w.s.sleep[county] + by, 0.0, 1.0)
	if band(w.s.sleep[county]) != was: w.s.version += 1 # what the land gives depends on it

static func dawn(w: World) -> void:
	if not w.s.has("sleep"): return
	var was: Array = w.s.sleep.map(func(v): return band(v))
	var by := []
	for v in w.s.sleep: by.append((USUAL - v) * 0.05) # left alone it goes back to sleep, slowly
	for b in w.s.battles: # shouting next to somebody's bed
		var c := county_at(w, b.pos if b.sid < 0 else w.s.setts[b.sid].pos)
		by[c] -= 0.03
	for t in w.s.setts: if t.has("siege"): by[t.county] -= 0.006
	for g in w.s.get("graves", []): if g.left > 0.0: by[county_at(w, g.pos)] -= clampf(g.left / 9000.0, 0.0, 0.02)
	for c in by.size(): stir(w, c, by[c])
	for c in w.s.sleep.size():
		var now := band(w.s.sleep[c])
		if now == was[c]: continue
		var list: Array = SIGNS[WORDS[now]]
		var seat: Dictionary = w.s.setts[w.s.counties[c].seat]
		News.add(w, "land", String(list[posmod(hash([w.s.seed, c, int(w.s.hour)]), list.size())]).format({"county": w.s.counties[c].name}), seat.pos, {"sid": seat.id})
