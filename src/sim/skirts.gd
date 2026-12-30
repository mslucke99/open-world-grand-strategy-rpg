class_name Skirts extends RefCounted
## The houses outside a wall: along the road at every gate, wherever there is a wall to be outside of. They want one of their own, and have been asking for sixty years.
## A siege takes them down. Those on the side where the tents are go first, for ladders. The rest are burned by the town, or held, or left to whoever is cold.
## t.skirts = {how: "burn", "hold" or "left", at: hour it began, down: {quarter: hour it went}, up: hour the last tents left, name: what the street is called now}
const BARE := 24.0 * 8.0    # so long there is nothing but chimneys
const FRAMES := 24.0 * 24.0 # and so long before anybody sleeps there again
enum {STANDS, WRECK, FRAME, AGAIN}
const NAMES := ["Five Bells", "Ladder Lane", "Nine Days Bread", "Next Time", "Cold Supper Row", "Chimneys", "The Gap", "Same Again Street", "Barrel Street", "Who Left The Cat"]
const WAYS := {"greenhold": "hold", "drakhan": "hold", "dawnsee": "left", "ulvar": "left", "ysmerin": "burn", "valmere": "burn", "skerry": "hold"}

static func has(t: Dictionary) -> bool: return t.type > 0
static func begin(w: World, t: Dictionary) -> void: # the tents go up
	if not has(t): return
	var old: Dictionary = t.get("skirts", {})
	var how: String = "left" if t.owner == w.s.player_nation else WAYS.get(w.nation(t.owner).get("kind", ""), ["burn", "left", "hold"][posmod(hash([w.s.seed, t.id, int(w.s.hour)]), 3)])
	t["skirts"] = {"how": how, "at": w.s.hour, "down": {}, "up": -1.0, "name": old.get("name", "")}
	for q in 4: # what was not up again is still down
		if old.has("down") and old.down.has(q) and look(w, {"type": t.type, "skirts": old}, q) in [WRECK, FRAME]: t.skirts.down[q] = old.down[q]
	t.skirts.down[t.siege.front] = w.s.hour
	if how == "burn": burn(w, t)
static func burn(w: World, t: Dictionary) -> void:
	for q in 4: t.skirts.down[q] = w.s.hour
static func answer(w: World, t: Dictionary, how: String) -> void: # round the model
	if not t.has("skirts"): begin(w, t)
	t.skirts.how = how
	if how == "burn": burn(w, t)
static func over(w: World, t: Dictionary) -> void: # the tents go down
	if not t.has("skirts") or t.skirts.up >= 0.0: return
	t.skirts.up = w.s.hour
	if t.skirts.name == "": t.skirts.name = NAMES[posmod(hash([w.s.seed, t.id, "street"]), NAMES.size())]

static func look(w: World, t: Dictionary, q: int) -> int: # what stands at this gate
	var s: Dictionary = t.get("skirts", {})
	if s.is_empty() or not s.down.has(q): return STANDS
	if s.up < 0.0: return WRECK
	var since: float = w.s.hour - s.up
	return WRECK if since < BARE else FRAME if since < FRAMES else AGAIN
static func held(t: Dictionary) -> bool: return t.has("siege") and t.get("skirts", {}).get("how", "") == "hold"
static func others(t: Dictionary) -> bool: return t.has("siege") and t.get("skirts", {}).get("how", "") == "left" # somebody else is sleeping there

## What whoever is with you says about it, or "" if they have said it.
static func says(w: World, t: Dictionary, q: int) -> String:
	var s: Dictionary = t.get("skirts", {})
	var how := look(w, t, q)
	var key := "%d" % how
	if s.is_empty(): key = "plain"
	elif t.has("siege") and how == STANDS: key = "held" if held(t) else "others"
	var seen: Array = t.get_or_add("skirted", [])
	if key in seen: return ""
	seen.append(key)
	if key != "plain": seen.erase("plain")
	return {
		"plain": ["That is a good strong wall. And these are the people on the wrong side of it.", "They pay the same as the ones inside. I asked. They pay a bit more, for the gate.", "They want a wall of their own out here. They have a drawing of it. It is quite an old drawing."][posmod(hash([w.s.seed, t.id, "wrong side"]), 3)],
		"0": "Still here, then. They look quite surprised about it themselves.",
		"1": "It is only chimneys now. You would not think there were so many. You never see them, when there is a house round them.",
		"2": "They are putting it all back where it was. Exactly where it was. That one has a tape measure and a very long memory.",
		"3": "It is called %s now. They have built a wall round it. It comes up to my belt, and nobody is to laugh." % s.get("name", ""),
		"held": "They have put a barrel across the road and written their address on it.",
		"others": "There is a light on in that one. There should not be."}[key]
