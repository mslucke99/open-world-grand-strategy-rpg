class_name Summons extends RefCounted
## A letter in the first hours, and after it one suggestion at a time, from an officer who has noticed that you get about. Nothing waits on any of it: whatever
## you have done already counts, in any order, and you can ask to be left alone.
## w.s.summons = {step, seen: {table, warden}, read: bool, off: bool}
const STEPS := ["table", "deed", "quarter", "warden", "captain", "hold"]
const ABOUT := {
	"table": {"do": "Look at the war table of %s", "why": "\"Outside the hall there is a table with the whole county on it. Come and look at it. Everybody who has ever changed anything here started by being annoyed at that table.\"", "gold": 30, "inf": 5.0},
	"deed": {"do": "Do one of the things on a war table", "why": "\"Pick one. Any of them. Then come back and see which block of wood has moved.\"", "gold": 40, "inf": 5.0},
	"quarter": {"do": "Help somebody who speaks for a quarter of %s", "why": "\"A city is four or five villages that share a wall. Each has somebody who speaks for it. When the tents go up, it matters whether they like us.\"", "gold": 30, "inf": 4.0},
	"warden": {"do": "Speak with the Warden in %s", "why": "\"The Warden gives one order at a time for three counties. It could be yours. They listen to counties, so do something for a county first.\"", "gold": 40, "inf": 5.0},
	"captain": {"do": "Sit down to supper with a captain, by %s", "why": "\"Find a host of ours that is resting and stay until dusk. They march for people they have eaten with. I should know.\"", "gold": 40, "inf": 5.0},
	"hold": {"do": "Take something on: a city's keys, a campaign, or a charter", "why": "\"I have run out of small things to tell you. Ask at a table for the keys of a city. Or ask a Warden to plan a campaign, or to bring three cities together. After that it is you who sends the letters.\"", "gold": 120, "inf": 12.0}}

static func of(w: World) -> Dictionary: return w.s.get_or_add("summons", {"step": 0, "seen": {}, "read": false, "off": false})
static func now(w: World) -> String: # what is suggested, once the letter has come
	var q := of(w)
	return STEPS[q.step] if q.read and not q.off and q.step < STEPS.size() else ""
static func seen(w: World, what: String) -> void: of(w).seen[what] = true

static func done(w: World, k: String) -> bool:
	match k:
		"table", "warden": return of(w).seen.has(k)
		"deed": return not w.s.get("ledger", []).is_empty()
		"quarter": return w.s.setts.any(func(t): return t.get("quarters", {}).values().any(func(x): return x.like > 0.0))
		"captain": return not Comrades.ours(w).is_empty()
		"hold": return not Keys.mine(w).is_empty() or not w.s.get("campaign", {}).is_empty() or w.s.provinces.any(func(p): return p.get("charter", {}).get("by", "") == "you")
	return false
## The next suggestion that has not been followed yet. Returns those that have just been: [step].
static func turn(w: World) -> Array:
	var out := []
	var q := of(w)
	while now(w) != "" and done(w, now(w)):
		out.append(now(w))
		q.step += 1
	return out

static func where(w: World, k: String, from: Vector2) -> Dictionary: # {pos, name}, or {} if it could be anywhere
	var me: int = w.s.player_nation
	var near := func(ok: Callable) -> Dictionary: return w.nearest_sett(from, func(t): return t.owner == me and t.battle < 0 and ok.call(t))
	var t := {}
	match k:
		"table", "deed", "quarter": t = near.call(func(x): return x.seat)
		"warden": t = near.call(func(x): return x.seat and Warden.is_capital(w, x))
		"captain":
			var hosts: Array = w.s.armies.filter(func(a): return a.nation == me and not a.get("patrol", false) and a.state == "idle" and a.loc >= 0)
			if hosts.is_empty(): return {}
			hosts.sort_custom(func(a, b): return a.pos.distance_squared_to(from) < b.pos.distance_squared_to(from))
			return {"pos": hosts[0].pos, "name": w.s.setts[hosts[0].loc].name}
	return {"pos": t.pos, "name": t.name} if not t.is_empty() else {}
static func text(w: World, k: String, from: Vector2) -> String:
	var at := where(w, k, from)
	return ABOUT[k].do % at.get("name", "any city") if "%s" in ABOUT[k].do else ABOUT[k].do
static func officer(w: World, from: Vector2) -> String:
	var at := w.nearest_sett(from, func(t): return t.owner == w.s.player_nation and t.seat)
	return Seats.officer(w, at) if not at.is_empty() else "somebody at a war table"
