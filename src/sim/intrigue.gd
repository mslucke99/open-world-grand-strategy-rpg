class_name Intrigue extends RefCounted
## What the other side is doing in your cities. Somebody inside one of them has been bought, and every few days another thing goes wrong.
## sett.mole = {nation, since, step, seed, heard: [traits you have been told], asked: [quarters], out}. Four people could have done it, and what each
## of them looks like settles which: three things about a person, any two of which leave more than one of them.
const EVERY := 16.0                                   # days between one and the next, more or less
const STEPS := [3.0, 6.0, 10.0]                       # days until each thing they were paid for
const TRAITS := {
	"hands": [["ink on the fingers", "There was ink on the letter where they had held it. Ink, like a clerk, or like somebody who writes a great deal at home."], ["tar on the hands", "They left a hand on my door. Tar. It has not come off."], ["clean hands, scrubbed raw", "What I noticed was the hands. Nobody who works for a living has hands that clean."]],
	"boots": [["mud to the knee", "The mud on the stairs was red. That is from outside the walls. Nobody has any business out there after the bell."], ["boots with new soles", "You could hear them coming. New soles. Who has the money for new soles this year?"]],
	"purse": [["a purse that is too full", "They paid in silver, and did not wait for the change. I have thought about that a good deal."], ["not a coin to their name", "They asked me for the price of a loaf. The same night somebody left a year's rent at the inn, for a stranger."]]}
const WORDS := ["\"I was at home. Ask anybody. Ask them twice.\"", "\"You are the third person to look at my hands today.\"", "\"People like me do not sell towns. Nobody offers us enough.\"", "\"If I knew who it was, I would be charging you for it.\""]

static func mole(t: Dictionary) -> Dictionary: return t.get("mole", {})
static func active(w: World) -> Dictionary: # the town where it is happening
	for t in w.s.setts: if t.has("mole"): return t
	return {}

## The four of them: [{name, pid, trade, hands, boots, purse, guilty}]. The same four whoever asks, for as long as it lasts.
static func suspects(w: World, t: Dictionary) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = mole(t).seed
	var truth := [r.randi() % 3, r.randi() % 2, r.randi() % 2]
	# each of the others differs from the guilty one in one thing, so that every clue sends somebody home and none of them is enough
	var looks := [truth, [(truth[0] + 1 + r.randi() % 2) % 3, truth[1], truth[2]], [truth[0], 1 - truth[1], truth[2]], [truth[0], truth[1], 1 - truth[2]]]
	var people: Array = Folk.town(w, t.id).people.filter(func(p): return p.age > 18 and p.state == "here")
	var out := []
	var order := [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var j := r.randi() % (i + 1)
		var x: int = order[i]
		order[i] = order[j]
		order[j] = x
	for i in 4:
		var p: Dictionary = people[(r.randi() % maxi(people.size() / 4, 1) + i * (people.size() / 4)) % people.size()] if people.size() >= 4 else {"name": "%s %s" % [World._FIRST[r.randi() % World._FIRST.size()], World._LAST[r.randi() % World._LAST.size()]], "id": -1, "trade": "carter"}
		var look: Array = looks[order[i]]
		out.append({"name": p.name, "pid": p.id, "trade": p.trade if p.trade not in ["", "spouse", "child"] else "householder", "hands": look[0], "boots": look[1], "purse": look[2], "guilty": order[i] == 0, "says": WORDS[i]})
	return out
static func guilty(w: World, t: Dictionary) -> Dictionary: return suspects(w, t).filter(func(p): return p.guilty)[0]
static func fits(t: Dictionary, p: Dictionary, truth: Dictionary) -> bool: # does this one match everything you have been told?
	return mole(t).heard.all(func(k): return p[k] == truth[k])

## Ask in a quarter. Each knows one thing, and it takes three quarters to know all three. Returns the trait, or "" when they have nothing new.
static func ask(t: Dictionary, use: String) -> String:
	var q := mole(t)
	if use in q.asked: return ""
	q.asked.append(use)
	for k in TRAITS: if not k in q.heard:
		q.heard.append(k)
		return k
	return ""

static func plant(w: World, t: Dictionary, nat: int) -> void:
	t["mole"] = {"nation": nat, "since": w.s.hour, "step": 0, "seed": posmod(hash([w.s.seed, t.id, int(w.s.hour)]), 1 << 30), "heard": [], "asked": []}
	w.log_event("mole", "The night watch of %s swears that somebody has been signalling from the wall. Somebody inside has been bought." % t.name, {"sid": t.id, "to": t.owner})

static func dawn(w: World) -> void:
	var me: int = w.s.player_nation
	var t := active(w)
	if t.is_empty():
		var r := Chamber.roll(w, ["mole", int(w.s.hour / 24.0)])
		if w.s.hour < w.s.get("mole_rest", 24.0 * 5.0) or r.randf() > 1.0 / EVERY: return
		var foes: Array = w.s.setts.filter(func(x): return x.type > 0 and w.at_war(x.owner, me))
		if foes.is_empty(): return
		var ours: Array = w.s.setts.filter(func(x): return x.type > 0 and x.owner == me and x.battle < 0 and not x.has("siege") and not Warden.has(w, x, "bell") and not Charter.has(w, x.province, me, "watch"))
		if ours.is_empty(): return
		var near := func(x: Dictionary) -> Dictionary: return foes.reduce(func(a, b): return a if a.pos.distance_squared_to(x.pos) < b.pos.distance_squared_to(x.pos) else b)
		ours.sort_custom(func(a, b): return near.call(a).pos.distance_squared_to(a.pos) < near.call(b).pos.distance_squared_to(b.pos))
		var pick: Dictionary = ours[r.randi() % mini(ours.size(), 4)]
		plant(w, pick, near.call(pick).owner)
		return
	var q := mole(t)
	if t.owner != me or not w.at_war(q.nation, me): return end(w, t)
	if Warden.has(w, t, "bell") or Charter.has(w, t.province, me, "watch"): return # nobody can get a letter out
	if q.step >= STEPS.size() or w.s.hour < q.since + STEPS[q.step] * 24.0: return
	q.step += 1
	match int(q.step):
		1:
			var n: float = t.garrison * 0.10
			t.garrison -= n
			w.log_event("mole", "%d of the garrison of %s have deserted. They all had the same coins on them." % [n, t.name], {"sid": t.id, "to": me})
		2:
			t.food *= 0.75
			w.log_event("mole", "A quarter of the grain in %s was sand. Somebody has been at the stores." % t.name, {"sid": t.id, "to": me})
		3:
			var f := Siege.fort(w, t)
			if not q.nation in f.known: f.known.append(q.nation)
			if not q.nation in f.get_or_add("drawn", []): f.drawn.append(q.nation)
			if t.has("siege"): f.gates[t.siege.front] = minf(f.gates[t.siege.front], 0.3)
			w.log_event("mole", "Drawings of the walls of %s have been sold to the %s, and whoever sold them has gone." % [t.name, w.nation(q.nation).name], {"sid": t.id, "to": me})
			end(w, t)

static func end(w: World, t: Dictionary) -> void:
	t.erase("mole")
	w.s["mole_rest"] = w.s.hour + 24.0 * 9.0

## You have pointed at somebody. True if it was the right one.
static func accuse(w: World, t: Dictionary, p: Dictionary) -> bool:
	if p.guilty: return true
	t["mood"] = maxf(t.get("mood", 0.5) - 0.08, 0.0)
	mole(t).since -= 48.0 # the real one takes fright, and works faster
	return false

## What becomes of the one who did it. Returns what to say.
static func settle(w: World, t: Dictionary, how: String) -> String:
	var q := mole(t)
	var nat: int = q.nation
	var who: String = guilty(w, t).name
	var n := w.nation(nat)
	end(w, t)
	match how:
		"turn": # they go on writing letters. You choose what is in them
			var a := {}
			for x in w.s.armies: if x.nation == nat and not x.get("patrol", false) and x.state != "fight" and (a.is_empty() or x.pos.distance_to(t.pos) < a.pos.distance_to(t.pos)): a = x
			Seats.mark(w, "guard", t.id, "you wrote the letters its traitor sent")
			if a.is_empty(): return "%s writes what you say. Nobody answers." % who
			a.known = true
			a.supply = maxf(a.supply - 35.0, 5.0)
			Morale.lift(a, -0.15)
			return "%s writes that the bridges are down and the wagons should go by the marsh. The %s will be hungry for a week, and you know where they are." % [who, a.name]
		"assize":
			w.s["warrant"] = minf(w.s.get("warrant", 70.0) + 5.0, 100.0)
			t["mood"] = minf(t.get("mood", 0.5) + 0.06, 1.0)
			Seats.mark(w, "guard", t.id, "you found its traitor")
			return "%s goes to the Assize in a closed cart. It is all written down, and your name is spelled correctly." % who
		"home":
			Court.recall(w, nat, w.s.player_nation, "a Freehand sent %s home alive" % who, 0.08)
			Seats.mark(w, "guard", t.id, "you found its traitor")
			return "You walk %s to the border with a letter for the %s. It says: we know. Theirs says, a week later: thank you." % [who, n.name]
	return ""
