class_name Great extends RefCounted
## Every city has one great defence of its own, from the tradition of its hearth. It can be woken twice in a siege, it can be answered, and it costs the city something.
## siege.great = {left, until, answered, ready: nations who have something in hand for it}
const TIMES := 2
const HOURS := 14.0
const LINES := ["blade", "great", "archery", "bulwark", "fire", "frost", "storm", "faith", "shadow", "command"]

static func has(t: Dictionary) -> bool: return t.type == 2 and t.get("theme", "") in LINES
static func about(t: Dictionary) -> Dictionary: return Content.file("great")[t.theme]
static func rec(t: Dictionary) -> Dictionary: return t.siege.get_or_add("great", {"left": TIMES, "until": -1.0, "answered": false, "ready": []})
static func awake(w: World, t: Dictionary) -> bool: return t.get("siege", {}).get("great", {}).get("until", -1.0) > w.s.hour
static func can(t: Dictionary) -> bool: return has(t) and t.has("siege") and rec(t).left > 0
static func answered(t: Dictionary) -> bool: return t.get("siege", {}).get("great", {}).get("answered", false)

## How likely the one outside is to have thought of something.
static func odds(t: Dictionary, lead: Dictionary) -> float:
	if lead.get("nation", -1) in rec(t).ready: return 1.0
	var c: Dictionary = lead.get("captain", {})
	return clampf(0.34 + 0.05 * c.get("rank", 0) + (0.25 if c.get("theme", "") == t.theme else 0.0), 0.34, 0.85)

static func wake(w: World, t: Dictionary) -> bool: # true when it is not simply shrugged off
	var g: Dictionary = t.siege
	var q := rec(t)
	if q.left <= 0 or not has(t): return false
	var list := Siege.crew(w, t)
	var lead := Siege.leader(list)
	q.left -= 1
	q.until = w.s.hour + HOURS
	q.answered = w.rng.randf() < odds(t, lead)
	var k := 0.35 if q.answered else 1.0 # how much of it is felt
	Siege.note(w, t, String(about(t).wake).format({"town": t.name}))
	if q.answered and not lead.is_empty(): Siege.note(w, t, "%s had thought of that. \"%s\"" % [lead.get("commander", "Somebody outside"), about(t).answer])
	var hurt := func(share: float) -> void: for a in list: a.men = maxf(a.men * (1.0 - share * k), 60.0)
	var wait := func(hours: float) -> void: for a in list: a.until = maxf(a.until, w.s.hour + hours * k)
	match t.theme:
		"blade":
			hurt.call(0.03)
			t.garrison = maxf(t.garrison * 0.98, 10.0)
		"great":
			for x in ["tower", "ram", "ladders"]: if g.works.get(x, 0.0) > 0.0 and k == 1.0: g.works[x] = 0.0
			g.will = maxf(g.will - 0.02, 0.0)
		"archery":
			for x in ["mine", "engines"]: if g.works.get(x, 0.0) < 1.0: g.works[x] = g.works.get(x, 0.0) * (1.0 - k)
			g["scouted"] = false
			hurt.call(0.02)
			g.will = maxf(g.will - 0.02, 0.0)
		"bulwark":
			t.fort.walls[g.front] = minf(t.fort.walls[g.front] + 0.4 * k, 1.0)
			if g.works.get("mine", 0.0) < 1.0: g.works["mine"] = 0.0
			t["mood"] = maxf(t.get("mood", 0.5) - 0.05, 0.0)
		"fire":
			wait.call(36.0)
			t.food = maxf(t.food - Logistics.STORAGE[t.type] * 0.05, 0.0)
		"frost":
			if k == 1.0: g.works["ladders"] = 0.0
			wait.call(24.0)
			g.will = maxf(g.will - 0.03, 0.0) # they are drinking snow
		"storm":
			hurt.call(0.06)
			t.fort.walls[g.front] = maxf(t.fort.walls[g.front] - 0.06, 0.0)
		"faith":
			wait.call(30.0)
			g.will = minf(g.will + 0.06, 1.0)
			if not lead.is_empty() and not lead.nation in t.fort.known and w.rng.randf() < 0.3: t.fort.known.append(lead.nation) # it was open for everybody
		"shadow":
			hurt.call(0.03)
			t["mood"] = maxf(t.get("mood", 0.5) - 0.04, 0.0)
		"command":
			g.will = minf(g.will + 0.10, 1.0) if g.will > 0.4 else maxf(g.will - 0.05, 0.0)
	return not q.answered

## The garrison thinks of it when a storm looks likely. A few times a day.
static func think(w: World, t: Dictionary) -> void:
	if not can(t) or awake(w, t): return
	var chance := Siege.odds(w, t)
	if chance > 0.3 and w.rng.randf() < 0.22 + chance * 0.5: wake(w, t)

## What it makes the place worth while a storm is going on.
static func worth(w: World, t: Dictionary) -> float: return 1.0 if not awake(w, t) else 1.03 if answered(t) else 1.12
