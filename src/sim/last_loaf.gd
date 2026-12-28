class_name LastLoaf extends RefCounted
## The last week of a starving town of ours. When the stores run low a queue forms in front of the hall. When they run lower the numbers stop adding up, and
## somebody has flour under a floor. At the end the quarters meet in the square after dark and vote on whether to open the gates, and each votes as it thinks of you.
## Nobody there to answer means that none of it happens, and the siege goes on as sieges do.
## siege.loaf = {done: {what: how}, at: hour of the last, thin: rations are cut, held: hour until which nobody asks for terms}
const LOW := {"queue": 0.34, "count": 0.24, "vote": 0.13}
const GAP := 14.0
const THIN := 0.72           # of what they would eat
const HOARD := 0.16          # of a full store
const HOLD := 72.0           # hours a vote to hold is worth
const DOORS := [ # what is under the floors that have no flour under them
	"Something is breathing down there. It is a cow. She has been in the cellar since the tents went up, and four families have been taking turns to be quiet about it. There is a cup by the door, and a list.",
	"Books. Hundreds of them, stacked to the beams, and a man on the bottom step who says he knows how it looks. He has been burning the furniture to keep from burning these."]

static func rec(t: Dictionary) -> Dictionary: return t.get("siege", {}).get("loaf", {})
static func own(t: Dictionary) -> Dictionary: return t.siege.get_or_add("loaf", {"done": {}, "at": -999.0, "thin": false, "held": -1.0})
static func share(t: Dictionary) -> float: return t.food / Logistics.STORAGE[t.type]
static func now(w: World, t: Dictionary) -> String: # what is happening in front of the hall, or ""
	if not Ring.open(w, t): return ""
	var q := rec(t)
	var h := fmod(w.s.hour, 24.0)
	if q.get("at", -999.0) + GAP > w.s.hour: return ""
	for k in ["vote", "count", "queue"]:
		if q.get("done", {}).has(k) or share(t) > LOW[k] and not (k == "vote" and t.siege.will < 0.2): continue
		if k == "vote" and (h < 18.0 or h > 23.0) or k != "vote" and (h < 7.0 or h > 19.0): continue
		return k
	return ""
static func _done(w: World, t: Dictionary, k: String, how: String) -> void:
	var q := own(t)
	q.done[k] = how
	q.at = w.s.hour
	Ring.stand(t, 0.1)
static func eats(t: Dictionary) -> float: return THIN if rec(t).get("thin", false) else 1.0
static func held(w: World, t: Dictionary) -> bool: return rec(t).get("held", -1.0) > w.s.hour
static func _will(t: Dictionary, by: float) -> void: t.siege.will = clampf(t.siege.will + by, 0.0, 1.0)
static func _mood(t: Dictionary, by: float) -> void: t["mood"] = clampf(t.get("mood", 0.5) + by, 0.0, 1.0)

# ---------------------------------------------------------------- the queue
static func calm(speech: int) -> float: return clampf(0.45 + 0.06 * speech, 0.0, 0.95)
static func queue(w: World, t: Dictionary, how: String, speech := 0) -> String:
	var well: bool = how != "speak" or Chamber.roll(w, ["queue", t.id, int(t.siege.since)]).randf() < calm(speech)
	_done(w, t, "queue", how)
	match how:
		"give":
			_will(t, 0.06)
			Quarters.like(w, t.id, "poor", 14.0)
			return "It is twenty measures between three hundred people. It is a spoonful each. They take it like something else."
		"speak":
			_will(t, 0.05 if well else -0.04)
			if not well: t.food = maxf(t.food - 0.05 * Logistics.STORAGE[t.type], 0.0)
			return "You tell them how many days there are, and what happens on each of them. Somebody at the back says \"All right, then,\" and it turns out that was the one everybody was listening to." if well else "You get as far as the word 'days'. Then the door goes, and for a while it is just people and flour."
		"thin":
			own(t).thin = true
			_will(t, -0.03)
			_mood(t, -0.04)
			return "You open the doors and let them look at the floor of it. Nobody shouts after that. From today there is a line on every ladle, well below the old one."
	_will(t, 0.03)
	_mood(t, -0.1)
	for use in t.get("quarters", {}): Quarters.like(w, t.id, use, -5.0)
	return "They go home. It takes nine soldiers with their shields up, and one of the nine has a mother in the queue."

# ---------------------------------------------------------------- the count
## Where the flour is: under the quarter that thinks best of you, if any of them does. It would be easier if it were anybody else.
static func hoard(w: World, t: Dictionary, uses: Array) -> String:
	var best: String = uses[Chamber.roll(w, ["hoard", t.id, int(t.siege.since)]).randi() % uses.size()]
	for use in uses: if Quarters.rec(t, use).like > maxf(Quarters.rec(t, best).like, 12.0): best = use
	return best
static func count(w: World, t: Dictionary, use: String, how: String) -> String:
	_done(w, t, "count", how)
	if how != "leave": t.food = minf(t.food + HOARD * Logistics.STORAGE[t.type], Logistics.STORAGE[t.type])
	match how:
		"open":
			Quarters.like(w, t.id, use, -18.0)
			for x in t.get("quarters", {}): if x != use: Quarters.like(w, t.id, x, 5.0)
			_will(t, 0.06)
			return "It comes up a sack at a time, past everybody. The one it belonged to carries the last one. Nobody helps, and nobody says anything, and it is a long street."
		"quiet":
			Quarters.like(w, t.id, use, 8.0)
			return "It goes into the store after dark, and the numbers add up in the morning. The quartermaster looks at them for some time. Then at you."
	Quarters.like(w, t.id, use, 14.0)
	_will(t, -0.03)
	return "You put the boards back. There were eleven children in the next room, being very quiet. The quartermaster asks what you found, and you say a cow."

# ---------------------------------------------------------------- the vote
static func lean(w: World, t: Dictionary, use: String, word := "") -> float: # over nought, they would hold
	if use == "citadel": return 1.0
	var v: float = -0.42 + 0.7 * t.siege.will + 0.6 * (t.get("mood", 0.5) - 0.5) + 0.35 * t.siege.get("stood", 0.0)
	if Siege.relief(w, t): v += 0.3
	if Lanes.grip(t) >= 2 and use == "poor": v -= 0.1
	var like: float = Quarters.rec(t, use).like
	return v + (0.006 * maxf(like, 0.0) + 0.06) * {"hold": 1.0, "open": -1.0}.get(word, 0.0) # what you say counts for as much as they think of you
static func vote(w: World, t: Dictionary, uses: Array, word: String) -> Dictionary: # {hold: [use], open: [use], stands: bool}
	var out := {"hold": [], "open": [], "stands": false}
	for use in uses: (out.hold if lean(w, t, use, word) > 0.0 else out.open).append(use)
	out.stands = out.hold.size() >= out.open.size()
	_done(w, t, "vote", "hold" if out.stands else "open")
	if out.stands:
		t.siege.will = maxf(t.siege.will + 0.15, 0.4)
		own(t).held = w.s.hour + HOLD
	else: Siege.offer(w, t)
	return out
