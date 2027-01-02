class_name Guilds extends RefCounted
## Two guilds want the same street of every city. Whoever gets it runs the city their way for a season, and all of the ways reach the war.
## sett.guilds = {a, b: who wants it, tilt: -1 (a has it) to 1 (b has it), won: "", a kind or "both", until: hour it lasts to, out: hour until which the holder's
## tools are down, like: {kind: what they think of you}, did: {"what kind": hour}, n: how many contests there have been}
const SEASON := 40.0 * 24.0
const OUT := 14.0 * 24.0
const AGAIN := 72.0
const FRIEND := 35.0         # they will sit down with the other one if you ask
const TRUST := 50.0          # they will put their tools down for you
const ORDER := 110
const KINDS := {
	"masons": {"name": "the Masons", "one": "mason", "col": "#c08a3e", "mark": "#3c2f22", "load": "", "gift": "walls and gates mend twice as fast", "bad": "nobody mends the walls",
		"say": "\"A wall is a promise. Everybody lives behind it, and nobody has thanked it since it was built.\""},
	"bakers": {"name": "the Bakers", "one": "baker", "col": "#e2d3a4", "mark": "#8a4a22", "load": "wheat", "gift": "the city eats a seventh less when it is besieged", "bad": "the city eats a seventh more when it is besieged",
		"say": "\"Give me the street and I will put an oven in it that can feed four hundred on what is swept up now.\""},
	"smiths": {"name": "the Smiths", "one": "smith", "col": "#4b5a6b", "mark": "#d9702e", "load": "spears", "gift": "the garrison grows a third faster", "bad": "the garrison grows a third slower",
		"say": "\"They say it is the noise. It is always the noise. Nobody minded the noise when they were at the gate.\""},
	"wagoners": {"name": "the Wagoners", "one": "wagoner", "col": "#3f7a52", "mark": "#e6d9b0", "load": "oxen", "gift": "hosts that rest here fill up a quarter faster", "bad": "hosts that rest here fill up a quarter slower",
		"say": "\"You cannot turn six oxen in that street as it is. I have tried. Ask the glover.\""},
	"surgeons": {"name": "the Surgeons", "one": "surgeon", "col": "#a33a3a", "mark": "#f0e6d6", "load": "salve", "gift": "people believe more in holding out", "bad": "people believe less in holding out",
		"say": "\"People stand on a wall longer when they have seen the beds, and seen that the beds are clean.\""},
	"weavers": {"name": "the Weavers", "one": "weaver", "col": "#6a4a8c", "mark": "#e0b84a", "load": "boots", "gift": "the city is a little happier every day", "bad": "the city is a little sourer every day",
		"say": "\"Forty looms, forty wages, forty families who sing at work. You will complain about the singing.\""}}

static func has(t: Dictionary) -> bool: return t.type == 2
static func own(w: World, t: Dictionary) -> Dictionary:
	if not t.has("guilds"):
		var r := Chamber.roll(w, ["guilds", t.id])
		t["guilds"] = {"a": "", "b": "", "tilt": 0.0, "won": "", "until": 0.0, "out": -1.0, "like": {}, "did": {}, "n": 0}
		_begin(w, t, r, "")
	return t.guilds
static func _begin(w: World, t: Dictionary, r: RandomNumberGenerator, stays: String) -> void: # the street is open again. Whoever had it starts ahead
	var q: Dictionary = t.guilds
	var bag: Array = KINDS.keys().filter(func(k): return k != stays and (stays == "" or k != q.b and k != q.a))
	q.a = stays if stays != "" else bag.pop_at(r.randi() % bag.size())
	q.b = bag[r.randi() % bag.size()]
	q.tilt = -0.3 if stays != "" else r.randf_range(-0.35, 0.35)
	q.merge({"won": "", "until": 0.0, "out": -1.0, "did": {}, "from": w.s.hour}, true)
	q.n += 1

static func contested(t: Dictionary) -> bool: return t.get("guilds", {}).get("won", "x") == ""
static func holders(t: Dictionary) -> Array: # who has it now
	var q: Dictionary = t.get("guilds", {})
	return [] if q.get("won", "") == "" else [q.a, q.b] if q.won == "both" else [q.won]
static func other(q: Dictionary, k: String) -> String: return q.b if k == q.a else q.a
static func liked(t: Dictionary, k: String) -> float: return t.get("guilds", {}).get("like", {}).get(k, 0.0)
## What they are worth here: 1 when they hold the street, a half when they share it, less than nothing when their tools are down.
static func gift(w: World, t: Dictionary, k: String) -> float:
	if not t.has("guilds"): return 0.0
	var won: String = t.guilds.get("won", "")
	if won == "" or (k != t.guilds.a and k != t.guilds.b if won == "both" else k != won): return 0.0
	return (0.5 if t.guilds.won == "both" else 1.0) * (-1.0 if t.guilds.out > w.s.hour else 1.0)

static func dawn(w: World) -> void:
	for t in w.s.setts:
		if not has(t): continue
		var q := own(w, t)
		t["mood"] = clampf(t.get("mood", 0.5) + 0.002 * gift(w, t, "weavers"), 0.0, 1.0)
		var r := Chamber.roll(w, ["guild", t.id, int(w.s.hour / 24.0)])
		if q.won != "":
			if w.s.hour >= q.until: _begin(w, t, r, q.a if q.won == "both" else q.won)
			continue
		if t.battle >= 0 or t.has("siege"): continue # there are other things to argue about
		q.tilt += r.randf_range(-0.04, 0.04) + (0.03 if q.tilt >= 0.0 else -0.03)
		_settle(w, t)

static func _settle(w: World, t: Dictionary) -> bool:
	var q: Dictionary = t.guilds
	if q.won != "" or absf(q.tilt) < 1.0: return false
	win(w, t, q.b if q.tilt > 0.0 else q.a)
	return true
static func win(w: World, t: Dictionary, k: String) -> void: # k: a kind, or "both"
	var q: Dictionary = t.guilds
	q.merge({"won": k, "until": w.s.hour + SEASON, "out": -1.0, "tilt": 0.0 if k == "both" else 1.0 if k == q.b else -1.0}, true)
	var helped: bool = q.did.keys().any(func(x): return x.ends_with(q.a if k == "both" else k)) # not merely that they know you
	var said := "%s and %s share the street in %s. By halves, %s, and %s." % [_cap(KINDS[q.a].name), KINDS[q.b].name, t.name, KINDS[q.a].gift, KINDS[q.b].gift] if k == "both" else "%s have the street in %s. For forty days, %s." % [_cap(KINDS[k].name), t.name, KINDS[k].gift]
	if helped:
		var foe: bool = w.at_war(t.owner, w.s.player_nation)
		Seats.mark(w, "guild", t.id, "you got the street for %s" % ("both guilds" if k == "both" else KINDS[k].name) + (", who are the least use to them" if foe and k != "both" else ""))
	if helped or t.owner == w.s.player_nation: w.log_event("guild", said, {"sid": t.id, "to": w.s.player_nation})
static func _cap(x: String) -> String: return x.left(1).to_upper() + x.substr(1)

# ---------------------------------------------------------------- what you do about it
static func like(t: Dictionary, k: String, by: float) -> void: t.guilds.like[k] = clampf(liked(t, k) + by, -60.0, 100.0)
## Something done for one of them. True when that settled it.
static func push(w: World, t: Dictionary, k: String, what: String, by: float, fond: float) -> bool:
	var q := own(w, t)
	q.did["%s %s" % [what, k]] = w.s.hour
	like(t, k, fond)
	if q.won != "" or not k in [q.a, q.b]: return false
	like(t, other(q, k), -fond * 0.4)
	q.tilt += by if k == q.b else -by
	return _settle(w, t)
static func lately(w: World, t: Dictionary, k: String, what: String) -> bool: return own(w, t).did.get("%s %s" % [what, k], -9999.0) + AGAIN > w.s.hour

static func cost(t: Dictionary, k: String) -> int: return int(ORDER * clampf(1.0 - liked(t, k) * 0.004, 0.6, 1.3))
static func host(w: World, t: Dictionary) -> Dictionary: # who would get what you order
	var all := MarketDay.hosts(w, w.s.player_nation, t.pos)
	return all[0] if not all.is_empty() else {}
static func order_block(w: World, t: Dictionary, k: String, gold: float) -> String:
	if w.at_war(t.owner, w.s.player_nation): return "They could not send it past their own gate"
	if lately(w, t, k, "order"): return "They are still busy with the last one"
	if k == "masons":
		if Siege.fort(w, t).walls.min() > 0.97: return "There is nothing wrong with these walls"
	elif host(w, t).is_empty(): return "There is no host of ours to send it to"
	return "You have not got the gold" if gold < cost(t, k) else ""
static func order(w: World, t: Dictionary, k: String) -> String: # paid for already. What they say
	push(w, t, k, "order", 0.14, 12.0)
	if k == "masons":
		var f := Siege.fort(w, t)
		var i: int = f.walls.find(f.walls.min())
		f.walls[i] = lerpf(f.walls[i], 1.0, 0.5)
		f.gates[i] = lerpf(f.gates[i], 1.0, 0.5)
		return "By evening there is scaffolding on the worst stretch, and somebody whistling on it"
	var a := host(w, t)
	MarketDay.send(w, t, KINDS[k].load, a, true)
	return "%s, for the %s. It leaves within the hour" % [MarketDay.LOTS[KINDS[k].load].name, a.name]

## Both at one table. The odds are shown, and speech is most of it.
static func table_block(w: World, t: Dictionary) -> String:
	var q := own(w, t)
	if q.won != "": return "The street is spoken for"
	for k in [q.a, q.b]: if liked(t, k) < FRIEND: return "%s would not sit down for you yet" % _cap(KINDS[k].name)
	return "Not again so soon" if lately(w, t, "both", "table") else ""
static func odds(t: Dictionary, speech: int) -> float: return clampf(0.35 + 0.05 * speech + 0.003 * (liked(t, t.guilds.a) + liked(t, t.guilds.b)) - 0.2 * absf(t.guilds.tilt), 0.1, 0.95)
static func table(w: World, t: Dictionary, speech: int) -> bool:
	var q := own(w, t)
	var good: bool = Chamber.roll(w, ["table", t.id, int(w.s.hour)]).randf() < odds(t, speech)
	q.did["table both"] = w.s.hour
	if good:
		q.did["table " + q.a] = w.s.hour
		win(w, t, "both")
	else: for k in [q.a, q.b]: like(t, k, -12.0)
	return good

static func down_block(w: World, t: Dictionary, k: String) -> String:
	if not w.at_war(t.owner, w.s.player_nation): return "It is our own city"
	if not k in holders(t): return "They do not have the street"
	if t.guilds.out > w.s.hour: return "Their tools are down already"
	return "They do not trust you that far" if liked(t, k) < TRUST else ""
static func down(w: World, t: Dictionary, k: String) -> void: # nobody has to raise a hand. They only have to stop
	t.guilds.out = w.s.hour + OUT
	like(t, k, -25.0)
	Seats.mark(w, "sabotage", t.id, "%s put their tools down for you, and for a fortnight %s" % [KINDS[k].name, KINDS[k].bad])
	w.log_event("guild", "%s of %s have put their tools down. For a fortnight, %s." % [_cap(KINDS[k].name), t.name, KINDS[k].bad], {"sid": t.id, "to": w.s.player_nation})
