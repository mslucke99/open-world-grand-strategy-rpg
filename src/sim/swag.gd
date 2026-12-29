class_name Swag extends RefCounted
## Things that belong to somebody else. hero.swag = [{name, worth, sid, nation, h, job}]. A fence buys them; so does a merchant far enough away not to have heard.
## A fence also has work: one named thing from one named house. It is a contract of type "lift": {sid, i, item, h}.
const MOST := 8
const LIFTS := ["chest", "strongbox", "stock", "tools", "vault"]
const COLD := 24.0 * 12.0    # hours until nobody is looking for it any more
const THINGS := {
	"home": ["six silver spoons", "a christening cup", "a mantel clock that is always early", "a fur collar", "a string of river pearls", "a painted box with a lock of hair in it", "a pair of candlesticks", "a good winter cloak"],
	"shop": ["a bolt of blue cloth", "a case of wax", "a pound of pepper", "a mirror in a gilt frame", "a dozen kid gloves", "a cheese with a stamp on it"],
	"tools": ["a set of files", "a master's plane", "a jeweller's scales", "a roll of chisels"],
	"fine": ["a gold chain of office", "a ring with a seal cut in it", "a bag of cut garnets", "a reliquary with nothing in it", "a book with a jewelled spine", "a map of somebody's coast"]}
const PRICE := {"home": 22.0, "shop": 20.0, "tools": 24.0, "fine": 58.0}
const JOBS := {
	"home": ["the letters tied with a green ribbon", "a deed to eleven acres", "the portrait of somebody's first wife"], "tall": ["a will, the second one", "the key to a house in another town"],
	"shop": ["the recipe the baker will not sell", "a sample of somebody's new dye"], "exchange": ["a promise to pay, signed by the wrong person"], "hall": ["the minutes of a meeting that did not take place"],
	"barracks": ["the muster book"], "warehouse": ["a crate with no name on it"], "temple": ["the lamp-keeper's own accounts"]}

static func list(hero: Dictionary) -> Array: return hero.get_or_add("swag", [])
static func full(hero: Dictionary) -> bool: return hero.get("swag", []).size() >= MOST
static func find(_w: World, t: Dictionary, kind: String, r: RandomNumberGenerator, rich: float) -> Dictionary:
	return {"name": THINGS[kind][r.randi() % THINGS[kind].size()], "worth": roundf(PRICE[kind] * (0.7 + 0.35 * rich) * r.randf_range(0.8, 1.25)), "sid": t.id, "nation": t.owner, "h": 0.0}
static func take(w: World, hero: Dictionary, g: Dictionary) -> bool:
	if full(hero): return false
	g["h"] = w.s.hour
	list(hero).append(g)
	return true

static func hot(w: World, g: Dictionary) -> bool: return w.s.hour < g.h + COLD
## What a fence in this town gives. `like`: what the one who runs the lanes thinks of you, -100 to 100.
static func offer(w: World, t: Dictionary, g: Dictionary, larceny: int, like := 0.0) -> int:
	var share := 0.42 + 0.02 * larceny + 0.0012 * like
	if g.sid == t.id and hot(w, g): share *= 0.62 # it would be recognised on the way home
	elif g.nation != t.owner: share *= 1.25 # nobody here has ever seen it
	return maxi(int(g.worth * clampf(share, 0.15, 0.9)), 1)
## An honest merchant: "" when they will take it, or what they say.
static func honest(w: World, t: Dictionary, g: Dictionary) -> String:
	if g.has("job"): return "\"That is not something I could sell.\""
	return "\"I know whose that is.\"" if g.nation == t.owner and hot(w, g) else ""

## Is there somebody here who buys such things? Whoever runs the lanes, or a house of the Quiet Hands.
static func fence(w: World, t: Dictionary) -> bool: return Lanes.has(t) and Lanes.grip(t) > 0 or "quiet" in Brotherhoods.here(w, t.id)

# ---------------------------------------------------------------- work
## What they would like to have, this week: {} or a contract ready to be taken.
static func job(w: World, t: Dictionary, plan: TownPlan, homes: Dictionary) -> Dictionary:
	var week := int(w.s.hour / 96.0)
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, t.id, week, "lift"])
	var list_ := []
	for i in plan.plots.size(): if JOBS.has(Houses.kind_of(plan.plots[i])): list_.append(i)
	if t.type > 0: list_.append_array([Houses.FAR, Houses.FAR]) # the hall, more often than chance would have it
	if list_.is_empty(): return {}
	var i: int = list_[r.randi() % list_.size()]
	var h := Houses.of(w, t, plan, i, homes)
	if h.trouble != "": return {}
	if t.get("lifted", -1) == week: return {}
	var item: String = JOBS[h.kind][r.randi() % JOBS[h.kind].size()]
	var foe: bool = w.at_war(t.owner, w.s.player_nation)
	return {"type": "lift", "sid": t.id, "i": i, "item": item, "week": week, "grade": h.grade, "gold": 45 + 32 * h.grade, "inf": 6 + 3 * h.grade if foe else 0, "text": "Lift %s from %s in %s" % [item, Houses.title(w, t, h), t.name]}
static func holds(hero: Dictionary, c: Dictionary) -> bool: return hero.get("swag", []).any(func(g): return g.get("job", "") == c.text)
static func deliver(hero: Dictionary, c: Dictionary) -> void: hero.swag = hero.get("swag", []).filter(func(g): return g.get("job", "") != c.text)
