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
	return clampf(0.25 * (count(w, "shirt", "refused", nat) + count(w, "chase", "held", nat)) - 0.35 * count(w, "shirt", "away", nat) - 0.2 * count(w, "chase", "rode", nat), -1.0, 1.0)

## Four ways a day can go: did you get what you came for, and what did it do to people?
static func how(won: bool, lost: float) -> String: return ("dear" if lost > 0.45 else "clean") if won else ("bad" if lost > 0.55 else "retreat")
static func day(w: World, b: Dictionary, won: bool, lost: float) -> Dictionary:
	var k := how(won, lost)
	var near: Dictionary = w.nearest_sett(b.pos) if b.sid < 0 else w.s.setts[b.sid]
	var q := {"h": w.s.hour, "how": k, "pos": b.pos, "sid": near.id, "place": near.name, "why": Reason.of(w, b).kind}
	if k in ["dear", "bad"]:
		var list: Array = Content.file("battles").days
		q["name"] = String(list[posmod(hash([w.s.seed, b.id]), list.size())]).format({"place": near.name})
	w.s.get_or_add("days", []).append(q)
	if w.s.days.size() > 40: w.s.days.pop_front()
	return q
