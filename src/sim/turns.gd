class_name Turns extends RefCounted
## Moments a battle turned on while you stood next to them, and what you did: world.s.turns = [{kind, chose, h, a, b, foe, nat, n, told}]. a, b and foe are places.
## They come back once each, later, and always through somebody who lives where it was felt.
const LATER := 24.0 * 3.0

static func note(w: World, kind: String, chose: String, more := {}) -> Dictionary:
	var q := {"kind": kind, "chose": chose, "h": w.s.hour, "a": Companies.NONE, "b": Companies.NONE, "foe": Companies.NONE, "nat": -1, "n": 0, "told": []}
	q.merge(more, true)
	var all: Array = w.s.get_or_add("turns", [])
	all.append(q)
	if all.size() > 60: all.pop_front()
	return q
static func any(w: World, kind: String) -> bool: return w.s.get("turns", []).any(func(q): return q.kind == kind)
static func count(w: World, kind: String, chose: String, nat := -1) -> int: return w.s.get("turns", []).filter(func(q): return q.kind == kind and q.chose == chose and (nat < 0 or q.nat == nat)).size()

## You have come to a place. Is there somebody here who has something to say to you about it?
static func meet(w: World, at: int) -> String:
	var back: Dictionary = Content.file("battles").back
	for q in w.s.get("turns", []):
		if w.s.hour < q.h + LATER: continue
		for end in ["", ".a", ".b"]:
			var k: String = "%s.%s%s" % [q.kind, q.chose, end]
			if not back.has(k) or k in q.told or q[back[k].by] != at or at == Companies.NONE: continue
			q.told.append(k)
			return String(back[k].say).format({"place": Companies.name_of(w, at), "a": Companies.name_of(w, q.a), "b": Companies.name_of(w, q.b), "n": Companies.count(int(q.n), true), "She": "She"})
	return ""

## How the other side has come to think of you. Garrisons open their gates sooner to somebody who takes prisoners, and later to somebody who does not.
static func mercy(w: World, nat: int) -> float:
	var sum := 0.0
	for q in w.s.get("turns", []): if q.nat == nat: sum += MERCY.get("%s.%s" % [q.kind, q.chose], 0.0)
	return clampf(sum, -1.0, 1.0)
const MERCY := {"shirt.refused": 0.25, "shirt.away": -0.35, "chase.held": 0.25, "chase.rode": -0.2, "captain.carried": 0.2, "captain.killed": -0.3, "between.walked": 0.15, "horn.blew": 0.3,
	"door.shut": -0.25, "door.taken": 0.25, "door.opened": 0.3, "door.back": 0.2, "door.broke": -0.3, "face.turned": 0.1, "store.burned": -0.15, "sluice.opened": -0.25, "sluice.warned": 0.05}

# ---------------------------------------------------------------- when you were not there
## One battle in three turns on something with nobody of yours to see it, and then it is the commander's own nature that chooses. They keep what they did: captain.deeds.
const CHANCE := 0.34
static func away(w: World, b: Dictionary, atk_won: bool) -> void:
	if b.get("raid", false) or b.has("truce") or not Content.file("battles").has("away"): return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, b.id, "turn"])
	if r.randf() > CHANCE: return
	var win: Array = (b.armies if atk_won else b.defenders).map(func(id): return w.army(id)).filter(func(a): return not a.is_empty() and a.has("captain") and not a.get("patrol", false))
	var lose: Array = (b.defenders if atk_won else b.armies).map(func(id): return w.army(id)).filter(func(a): return not a.is_empty() and a.has("captain") and not a.get("patrol", false))
	var near: Dictionary = w.nearest_sett(b.pos) if b.sid < 0 else w.s.setts[b.sid]
	var facts := {"open": b.sid < 0, "bridge": b.sid < 0 and w.land.bridges.any(func(x): return not x.get("gone", false) and x.pos.distance_to(b.pos) < w.far(260.0)), "winter": Country.season(w) == 3}
	var fit: Array = Content.file("battles").away.filter(func(q): return Lines.fits(q.get("if", {}), facts) and not (win if q.by == "win" else lose).is_empty() and (q.kind != "captain" or not lose.is_empty()))
	if fit.is_empty(): return
	var q: Dictionary = fit[r.randi() % fit.size()]
	var a: Dictionary = win[0] if q.by == "win" else lose[0]
	var others: Array = lose if q.by == "win" else win
	var foe: Dictionary = others[0] if not others.is_empty() else {} # they may only have been the people who live there
	var temper := Comrades.temper(a.captain)
	var hard: bool = temper in q.hard
	var how: Dictionary = q.yes if hard else q.no
	deed(w, a.captain, {"kind": q.kind, "hard": hard, "place": near.name, "say": how.known})
	a.men = maxf(a.men * (1.0 + how.get("us", 0.0)), 60.0)
	if not foe.is_empty(): foe.men = maxf(foe.men * (1.0 + how.get("them", 0.0)), 60.0)
	var theirs: int = b.def if a.id in b.armies else b.atk
	w.log_event("deed", String(how.say).format({"who": Captains.title(a.captain), "place": near.name, "foe": w.nation(theirs).adj, "them": Captains.title(foe.captain) if not foe.is_empty() else ""}), {"nation": a.nation, "sid": near.id})

static func deed(w: World, c: Dictionary, d: Dictionary) -> void:
	d["h"] = w.s.hour
	var list: Array = c.get_or_add("deeds", [])
	list.push_front(d)
	if list.size() > 6: list.pop_back()
static func soft(c: Dictionary) -> float: # -1 to 1: what people on the other side of a wall expect of this one
	var sum := 0.0
	for d in c.get("deeds", []): sum += -0.34 if d.hard else 0.34
	return clampf(sum, -1.0, 1.0)
static func fame(c: Dictionary) -> String: # what is said of them, in half a sentence, and only what they have done
	var list: Array = c.get("deeds", [])
	return "" if list.is_empty() else String(list[0].say).format({"place": list[0].place})

## Four ways a day can go: did you get what you came for, and what did it do to people?
static func how(won: bool, lost: float) -> String: return ("dear" if lost > 0.45 else "clean") if won else ("bad" if lost > 0.55 else "retreat")
static func day(w: World, b: Dictionary, won: bool, lost: float) -> Dictionary:
	var k := how(won, lost) if not b.has("horn") else "horn"
	var near: Dictionary = w.nearest_sett(b.pos) if b.sid < 0 else w.s.setts[b.sid]
	var q := {"h": w.s.hour, "how": k, "pos": b.pos, "sid": near.id, "place": near.name, "why": Reason.of(w, b).kind}
	if k in ["dear", "bad"]:
		var list: Array = Content.file("battles").days
		q["name"] = String(list[posmod(hash([w.s.seed, b.id]), list.size())]).format({"place": near.name})
	w.s.get_or_add("days", []).append(q)
	if w.s.days.size() > 40: w.s.days.pop_front()
	return q
