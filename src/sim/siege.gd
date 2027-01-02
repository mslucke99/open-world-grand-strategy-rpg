class_name Siege extends RefCounted
## How a place is taken: a ring around it, works against it, something that gives, and then an assault or terms.
## Plain data on each settlement. `fort` is the state of its walls, gates and ward-lanterns by quarter, and outlives the siege.
## `siege` is there while somebody is camped outside: {since, front, ring, will, works, job, lit, terms, log}.

# Attackers needed for each defender to make an assault an even chance: with nothing prepared, and with everything ready.
const BARE := [1.5, 3.0, 5.0]
const READY := [1.0, 1.3, 1.7]
const LUCK := 0.4            # spread of fortune in an assault, on each side; with BARE it gives 30, 10 and 2 in a hundred at equal numbers

const WORKS := {             # share: how much of the usual siege one of them takes a full crew
	"ladders": {"name": "ladders", "share": 0.16, "walls": 0},
	"ram": {"name": "a covered ram", "share": 0.26, "walls": 1},
	"engines": {"name": "stone throwers", "share": 0.34, "walls": 1},
	"tower": {"name": "a siege tower", "share": 0.44, "walls": 2},
	"mine": {"name": "a mine", "share": 0.62, "walls": 1},
	"lanterns": {"name": "raids on the ward-lanterns", "share": 0.12, "walls": 1}}
# What each kind of commander tries first, and the chance of success at which they will storm.
const MANNER := {"blade": ["ladders", "ram"], "great": ["ram", "ladders"], "archery": ["ladders", "tower"], "bulwark": ["mine", "tower"], "fire": ["engines", "ram"],
	"frost": ["tower", "ram"], "storm": ["engines", "ladders"], "faith": ["tower", "ladders"], "shadow": ["lanterns", "ladders", "mine"], "command": ["engines", "tower", "ram"]}
const NERVE := {"great": 0.36, "blade": 0.42, "fire": 0.42, "storm": 0.42, "bulwark": 0.6, "faith": 0.55, "shadow": 0.55}
const FLAWS := {
	"postern": {"text": "an old postern behind the tannery, bricked up in a hurry", "use": "A way in for a few at a time."},
	"shaft": {"text": "a forgotten mine that runs under the wall", "use": "A tunnel there takes half as long."},
	"hinge": {"text": "a gate hung on rotten posts", "use": "It gives way to a ram in half the time."},
	"well": {"text": "a single good well for the whole place", "use": "Once ringed, its people lose heart quickly."},
	"grain": {"text": "a granary that floods", "use": "Its stores run out sooner than anyone inside admits."},
	"pride": {"text": "a garrison too proud to sit still", "use": "It sallies out against bad odds."}}

static func quarter_dir(t: Dictionary, q: int) -> Vector2: return Vector2.from_angle(q * PI / 2 + t.id) # where gate q stands; quarter q runs from it to the next
static func facing(t: Dictionary, dir: Vector2) -> int:
	var best := 0
	for q in 4: if quarter_dir(t, q).dot(dir) > quarter_dir(t, best).dot(dir): best = q
	return best

static func fort(w: World, t: Dictionary) -> Dictionary:
	if t.has("fort"): return t.fort
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, t.id, "fort"])
	var kinds := FLAWS.keys() if t.type > 0 else ["well", "grain", "pride"]
	t["fort"] = {"flaw": kinds[r.randi() % kinds.size()], "known": [t.home],
		"gates": [1.0, 1.0, 1.0, 1.0] if t.type > 0 else [], "walls": [1.0, 1.0, 1.0, 1.0] if t.type > 0 else [], "lanterns": [1.0, 1.0, 1.0, 1.0] if t.type > 0 else []}
	return t.fort

static func open(w: World, t: Dictionary, dir := Vector2.ZERO) -> Dictionary: # the siege of this place, begun if it was not
	if t.has("siege"): return t.siege
	var f := fort(w, t)
	var will: float = 0.62 + 0.1 * t.type + (0.12 if t.home == t.owner else -0.1) + (0.1 if w.nation(t.owner).capital == t.id else 0.0)
	will += (t.get("mood", 0.5) - 0.5) * 0.24 # a town that is looked after has people on the wall who would not have stood there otherwise
	for a in w.defenders(t.id, t.owner): will += 0.03 * a.get("captain", {}).get("rank", 0)
	if Seats.has(w, t, "lodge"): will += 0.08
	will += 0.06 * Guilds.gift(w, t, "surgeons")
	if Warden.has(w, t, "walls"): will += 0.06
	if Warden.shaken(w, t): will -= 0.12
	if w.at_war(t.owner, w.s.player_nation): will -= 0.1 * Turns.mercy(w, t.owner) # they have heard what happens to people who put their hands up
	for a in w.s.armies: if a.has("captain") and a.captain.has("deeds") and a.target == t.id and a.state in ["siege", "fight", "march"] and w.at_war(a.nation, t.owner): # who it is that has come counts too
		will -= 0.07 * Turns.soft(a.captain)
		break
	will -= Lanes.will(t) + (0.08 if Lanes.open_door(w, t) else 0.0)
	for use in Seats.with_us(t): will -= 0.14 if use in ["temple", "chapel"] else 0.05 # some of those inside have already made up their minds
	t["siege"] = {"since": w.s.hour, "front": facing(t, dir if dir != Vector2.ZERO else World.camp_offset(t)), "ring": 0.0, "will": minf(will, 1.0),
		"works": {}, "job": "", "next": w.s.hour + 6.0, "terms": {}, "log": []}
	if not f.has("oil"): f["oil"] = 1.0
	Charter.called(w, t)
	Keys.besieged(w, t)
	Skirts.begin(w, t)
	return t.siege

static func note(w: World, t: Dictionary, text: String, kind := "siege_news", data := {}) -> void: # told to whoever is near, remembered by the siege
	if t.has("siege"):
		t.siege.log.push_front({"h": w.s.hour, "text": text})
		if t.siege.log.size() > 12: t.siege.log.pop_back()
	data["sid"] = t.id
	w.log_event(kind, text, data)

static func done(t: Dictionary, work: String) -> float: return t.get("siege", {}).get("works", {}).get(work, 0.0)

## Everything that makes storming easier, from 0 (nothing) to 1 (ladders up, wall down, lanterns dark, defenders starving).
static func parts(w: World, t: Dictionary, nat: int) -> Dictionary:
	var f := fort(w, t)
	var g: Dictionary = t.get("siege", {})
	var q: int = g.get("front", 0)
	var out := {}
	var known: bool = nat in f.known
	out["hunger"] = clampf(1.0 - t.food / (Logistics.STORAGE[t.type] * 0.5), 0.0, 1.0) * (0.15 if t.type > 0 else 0.25)
	out["fear"] = clampf(1.0 - g.get("will", 0.8) / 0.8, 0.0, 1.0) * (0.12 if t.type > 0 else 0.2)
	if t.type == 0:
		out["ladders"] = 0.45 * done(t, "ladders")
		out["ring"] = 0.25 * g.get("ring", 0.0)
	else:
		out["breach"] = 0.46 * (1.0 - f.walls[q])
		out["gate"] = 0.30 * maxf(1.0 - f.gates[q], 0.55 * done(t, "ram") * (1.4 if f.flaw == "hinge" and known else 1.0))
		out["climb"] = 0.24 * maxf(0.5 * done(t, "ladders"), done(t, "tower"))
		out["wards"] = 0.13 * (1.0 - f.lanterns[q])
		if f.flaw == "postern" and known: out["postern"] = 0.2
	if g.get("scouted", false) or nat in f.get("drawn", []): out["scouted"] = 0.1
	return out

static func readiness(w: World, t: Dictionary, nat: int) -> float:
	var sum := 0.0
	var p := parts(w, t, nat)
	for k in p: sum += p[k]
	return clampf(sum, 0.0, 1.0)

## How many attackers one defender is worth right now.
static func wall(w: World, t: Dictionary, nat: int) -> float: return Crowns.wall(w, t.owner) * worth(t.type, readiness(w, t, nat)) * (1.0 + 0.4 * t.get("siege", {}).get("stood", 0.0)) * Posts.temper(w, t, t.get("siege", {}).get("front", 0), nat) # and those who have somebody beside them are worth more: see Ring. So are those who like where they stand: see Posts
static func worth(type: int, ready: float) -> float: return BARE[type] * pow(READY[type] / BARE[type], ready)

static func chance(force: float, stand: float) -> float: # of an assault, before anyone knows how the day goes
	var x := log(maxf(force, 0.01) / maxf(stand, 0.01)) / (LUCK * 2.0)
	return clampf(0.5 * (1.0 + signf(x) * sqrt(1.0 - exp(-2.0 * x * x / PI))), 0.0, 1.0)

static func crew(w: World, t: Dictionary) -> Array: # those camped outside, without hosts at war with the strongest of them
	var all := w.besiegers(t.id)
	if all.is_empty(): return all
	var lead: Dictionary = all.reduce(func(a, b): return b if b.men > a.men else a)
	return all.filter(func(a): return not w.at_war(a.nation, lead.nation))
static func leader(list: Array) -> Dictionary: return list.reduce(func(a, b): return b if b.men > a.men else a) if not list.is_empty() else {}

static func odds(w: World, t: Dictionary) -> float:
	var list := crew(w, t)
	if list.is_empty(): return 0.0
	var force := 0.0
	for a in list: force += a.men * Logistics.army_strength(a) * Crowns.way(w, a.nation, "siege")
	return chance(force, w.muster_of(t.id) * wall(w, t, leader(list).nation))

## Friends of the garrison on their way, near enough to give it hope.
static func relief(w: World, t: Dictionary) -> bool:
	return w.s.armies.any(func(a): return a.nation == t.owner and a.target == t.id and a.order == "defend" and a.state in ["muster", "march"])

# ---------------------------------------------------------------- hour by hour
static func tick(w: World) -> void:
	for t in w.s.setts:
		if t.has("siege"):
			var list := crew(w, t)
			if list.is_empty():
				if t.battle < 0 and not w.s.armies.any(func(a): return a.target == t.id and a.state == "fight" and a.get("resume", [""])[0] == "siege"): lift(w, t) # they may only be busy with the relief
			elif t.battle < 0 and w.at_war(leader(list).nation, t.owner): _hour(w, t, list)
		elif t.has("fort"): _mend(w, t, 1.0)

static func lift(w: World, t: Dictionary) -> void:
	t.erase("siege")
	Skirts.over(w, t)

static func _whole(a: Array) -> bool:
	for v in a: if v != 1.0: return false
	return true

static func _mend(w: World, t: Dictionary, speed: float) -> void: # towns patch themselves up over a season; money makes it quicker
	var f: Dictionary = t.fort
	if _whole(f.walls) and _whole(f.gates) and _whole(f.lanterns): return # nothing to mend, which is nearly always
	var rate: float = speed * (0.0009 + 0.0009 * t.trade) * (6.0 if f.get("funded", 0.0) > w.s.hour else 1.0) * (3.0 if Seats.has(w, t, "lodge") else 1.0) * (2.0 if Warden.has(w, t, "walls") else 1.0) * (1.0 + Guilds.gift(w, t, "masons"))
	for i in f.walls.size():
		f.walls[i] = minf(f.walls[i] + rate, 1.0)
		f.gates[i] = minf(f.gates[i] + rate * 3.0, 1.0)
		if f.lanterns[i] < 1.0 and t.food > 15.0: f.lanterns[i] = minf(f.lanterns[i] + 0.04, 1.0)

static func _hour(w: World, t: Dictionary, list: Array) -> void:
	var g: Dictionary = t.siege
	var f := fort(w, t)
	var lead := leader(list)
	var known: bool = lead.nation in f.known
	var span: float = w.siege_hours(t.type)
	var men := 0.0
	for a in list: men += a.men
	var kept := Relics.siege(w, list)
	var hands: float = clampf(men / [150.0, 330.0, 560.0][t.type], 0.2, 1.3) * kept.works * Crowns.works(w) * Crowns.way(w, lead.nation, "siege")
	g.ring = move_toward(g.ring, clampf(men / [150.0, 420.0, 820.0][t.type], 0.0, 1.0), 1.0 / (0.25 * span))
	# Works
	if g.job == "" or g.works.get(g.job, 0.0) >= 1.0: g.job = _next_work(w, t, lead)
	if g.job != "":
		var quick := 2.0 if known and (g.job == "mine" and f.flaw == "shaft" or g.job == "ram" and f.flaw == "hinge") else 1.0
		var before: float = g.works.get(g.job, 0.0)
		g.works[g.job] = minf(before + quick * hands / (WORKS[g.job].share * span), 1.0)
		if g.works[g.job] >= 1.0: _finished(w, t, g.job, lead)
	if g.works.get("engines", 0.0) >= 1.0:
		var was: float = f.walls[g.front]
		f.walls[g.front] = maxf(was - hands / (0.62 * span), 0.0)
		if was > 0.35 and f.walls[g.front] <= 0.35:
			var hit := Posts.tower(w, t, g.front)
			note(w, t, "The stone throwers have opened a breach in the wall of %s, right beside %s." % [t.name, hit.name])
			Posts.scar(w, t, hit.id, "The stone in this piece is a different colour. That is where they came through.")
	# Those inside
	var hungry := clampf(1.0 - t.food / (Logistics.STORAGE[t.type] * 0.3), 0.0, 1.0)
	var fall := 0.22 + 0.75 * hungry + (0.22 if g.works.get("engines", 0.0) >= 1.0 else 0.0) + 0.12 * float(g.ring >= 0.99) + (0.3 if f.walls.size() > 0 and f.walls[g.front] <= 0.35 else 0.0)
	if f.flaw == "well" and g.ring >= 0.99: fall += 0.4
	if f.flaw == "grain": t.food = maxf(t.food - 0.3 / w.thrift(), 0.0)
	fall *= kept.will
	if relief(w, t): fall -= 0.6
	g.will = clampf(g.will - fall / span, 0.0, 1.0)
	_mend(w, t, 0.0 if f.walls.is_empty() else 1.0)
	if w.s.hour >= g.next:
		g.next = w.s.hour + 6.0
		_inside(w, t, list, men)
		if t.has("siege"): Great.think(w, t)
		if t.has("siege"): _bargain(w, t, list)
	Ring.hour(w, t)

static func _next_work(w: World, t: Dictionary, lead: Dictionary) -> String:
	var g: Dictionary = t.siege
	var c: Dictionary = lead.get("captain", {})
	var plan: Array = MANNER.get(c.get("theme", "command"), MANNER.command) + ["ladders", "ram", "engines"]
	if g.has("asked"): plan = [g.asked] + plan
	if t.fort.flaw == "shaft" and lead.nation in t.fort.known: plan = ["mine"] + plan
	for k in plan:
		if WORKS[k].walls > t.type or g.works.get(k, 0.0) >= 1.0: continue
		if k == "lanterns" and t.fort.lanterns[g.front] <= 0.05: continue
		return k
	return ""

static func _finished(w: World, t: Dictionary, work: String, lead: Dictionary) -> void:
	var g: Dictionary = t.siege
	match work:
		"mine":
			t.fort.walls[g.front] = 0.0
			var by := Posts.tower(w, t, g.front)
			note(w, t, "The mine is fired. The wall of %s sinks into the ground, and %s leans over to look." % [t.name, by.name])
			Posts.scar(w, t, by.id, "It leans. It has leaned since they dug under it, and everybody has stopped noticing.")
		"lanterns":
			g.works.erase("lanterns") # there is always another night
			if w.rng.randf() < 0.55:
				quench(w, t, g.front, 0.5)
				note(w, t, "Raiders put out a ward-lantern on the walls of %s." % t.name)
			else: lead.men = maxf(lead.men - w.rng.randf_range(4.0, 14.0), 60.0)
			if g.get("tries", 0) >= 3: g.works["lanterns"] = 1.0
			g["tries"] = g.get("tries", 0) + 1
		"engines": note(w, t, "The %s begin to throw stones at %s." % [w.nation(lead.nation).adj, t.name])
		_: note(w, t, "The besiegers of %s have finished %s." % [t.name, WORKS[work].name])

static func quench(w: World, t: Dictionary, q: int, much: float) -> void:
	var f := fort(w, t)
	if not f.lanterns.is_empty(): f.lanterns[q] = maxf(f.lanterns[q] - much, 0.0)

## What the garrison does about it, a few times a day.
static func _inside(w: World, t: Dictionary, list: Array, men: float) -> void:
	var g: Dictionary = t.siege
	var f: Dictionary = t.fort
	var able: float = w.muster_of(t.id)
	var roll := w.rng.randf()
	var proud: bool = f.flaw == "pride"
	if g.works.get("mine", 0.0) > 0.35 and g.works.mine < 1.0 and roll < 0.24:
		g.works.mine = 0.0
		note(w, t, "The defenders of %s hear digging, and break into the tunnel." % t.name)
	elif able > men * (0.22 if proud else 0.4) and roll < (0.34 if proud else 0.16) and g.will > 0.35:
		var target := ""
		for k in ["engines", "tower", "ram"]: if g.works.get(k, 0.0) > 0.25 and target == "": target = k
		var lead := leader(list)
		var hit := clampf(0.25 + 0.35 * able / men, 0.2, 0.7)
		t.garrison = maxf(t.garrison * (0.97 if not proud else 0.95), 10.0)
		if w.rng.randf() < hit:
			lead.men = maxf(lead.men * 0.97, 60.0)
			if target != "": g.works[target] = 0.0
			g.will = minf(g.will + 0.06, 1.0)
			if g.get("held", false):
				g.erase("held")
				note(w, t, "The people of %s have their ditch back. Somebody has gone out to see what is left of the cabbages." % t.name)
			note(w, t, "The garrison of %s sallies out%s." % [t.name, " and burns %s" % WORKS[target].name if target != "" else " and is home before anyone can stop it"])
		else:
			t.garrison = maxf(t.garrison * 0.95, 10.0)
			note(w, t, "A sortie from %s is thrown back." % t.name)
	elif f.walls.size() > 0 and roll > 0.45:
		var night := 0.035 * clampf(able / 260.0, 0.3, 1.2)
		f.walls[g.front] = minf(f.walls[g.front] + night, 1.0)
		f.gates[g.front] = minf(f.gates[g.front] + night * 2.0, 1.0)
	if f.walls.size() > 0 and g.will < 0.4 and leader(list).get("captain", {}).get("theme", "") in ["shadow", "command"] and w.rng.randf() < 0.05 and f.gates[g.front] > 0.0:
		var p := Posts.gate(w, t, g.front)
		if w.rng.randf() < Posts.mood(w, t, p, leader(list).nation) - 0.45: note(w, t, "%s sent a purse up to %s at %s, one night, on a string. It came down again, heavier. There was a brick in it." % [leader(list).get("commander", "Somebody outside"), p.who, p.name])
		else:
			f.gates[g.front] = 0.0
			note(w, t, "Somebody at %s has been bought. In the morning %s stands unbarred, and nobody at %s will say who was on." % [p.name, p.name, t.name])
			Posts.scar(w, t, p.id, "It was left open, in the siege. They know who. They will not tell you, and they do not talk to them.")

# ---------------------------------------------------------------- terms
## When hope runs out the place asks for terms. A village opens at once; walls buy time: "if no relief comes by then, we open."
static func _bargain(w: World, t: Dictionary, list: Array) -> void:
	var g: Dictionary = t.siege
	if not g.terms.is_empty():
		if relief(w, t) and g.will > 0.5: g.terms = {}
		elif w.s.hour >= g.terms.until: yield_place(w, t, list)
		return
	if g.ring < 0.55 or g.will > 0.36 or relief(w, t) or LastLoaf.held(w, t): return
	var hope := 1.0 - odds(w, t)
	if w.rng.randf() < clampf((0.42 - g.will) * 2.2 - hope * 0.3, 0.04, 0.9): offer(w, t)

static func offer(w: World, t: Dictionary) -> void:
	var wait: float = [0.0, 24.0, 36.0][t.type] * (1.5 if w.wide() else 1.0)
	t.siege.terms = {"until": w.s.hour + wait, "asked": w.s.hour}
	if wait > 0.0:
		for a in crew(w, t): a.until = maxf(a.until, t.siege.terms.until + 1.0) # nobody storms a place that is about to open
		note(w, t, "%s asks for terms. If no relief comes within %d hours, it will open its gates." % [t.name, wait], "terms")

static func yield_place(w: World, t: Dictionary, list: Array) -> void: # the garrison marches out with its arms, and nobody burns anything
	var lead := leader(list)
	var from: int = t.owner
	var food: float = t.food
	var trade: float = t.trade
	var men: float = t.garrison
	var near := w.nearest_sett(t.pos, func(x): return x.owner == from and x.id != t.id and x.battle < 0)
	if not near.is_empty(): near.garrison += men * 0.8
	var guests := w.defenders(t.id, from)
	w.set_owner(t.id, lead.nation)
	t.food = food
	t.trade = trade * 0.6
	t.garrison = 15.0
	for a in guests: w._retreat(a)
	for a in list:
		if a.nation != lead.nation:
			w._idle(a, 12.0)
			w._retreat(a)
			continue
		var stay := minf(a.men * 0.3, w.full(t) * 0.6 / list.size())
		a.men -= stay
		t.garrison += stay
		a.loc = t.id
		Captains.won(w, a, t, true)
		w._idle(a, 40.0 + t.type * 14.0)
	lift(w, t)
	News.fell(w, t, from, w.s.get("fire", t.pos))
	w.log_event("capture", "%s opens its gates to the %s on terms. The garrison marches out." % [t.name, w.nation(lead.nation).name], {"sid": t.id, "from": from, "to": lead.nation, "terms": true})
