class_name Book extends RefCounted
## The Book of Nights. A year has ninety-six of them, and each is a line: which place will sit up, and who promised. A night can only be given. world.s.tale.book =
## [{d: day of the year, sid or -1, who, note, h}].
const LINES := 96

static func lines(w: World) -> Array: return Tale.rec(w).get("book", [])
static func count(w: World) -> int: return mini(lines(w).size(), LINES)
static func open(w: World) -> bool: return Tale.did(w, "book") # it is not ruled until the third year, or until somebody has thought of it
static func has(w: World, sid: int) -> bool: return lines(w).any(func(q): return q.sid == sid)
static func has_who(w: World, who: String) -> bool: return lines(w).any(func(q): return q.who == who)
static func when(d: int) -> String: return "%s %d" % [Country.SEASONS[posmod(d, 96) / 24].capitalize(), posmod(d, 24) + 1]
static func on(w: World, d: int) -> Dictionary:
	for q in lines(w): if q.d == d: return q
	return {}
static func empty(w: World) -> Array:
	var taken := {}
	for q in lines(w): taken[q.d] = true
	return range(LINES).filter(func(d): return not taken.has(d))

static func sign(w: World, x: Dictionary) -> int: # {n, who, note, sid, d}. How many lines were still empty
	var left := empty(w)
	var n: int = mini(x.get("n", 1), left.size())
	for i in n:
		var want: int = x.get("d", -1)
		var d: int = want if i == 0 and want in left else left[posmod(hash([w.s.seed, lines(w).size(), x.get("who", "")]), left.size())]
		left.erase(d)
		lines(w).append({"d": d, "sid": x.get("sid", -1), "who": x.get("who", "Somebody"), "note": x.get("note", ""), "h": w.s.hour})
	return n

## Why a place would, or would not. {will, why}. Nobody can be told to.
static func ask(w: World, h: Dictionary, sid: int) -> Dictionary:
	var t: Dictionary = w.s.setts[sid]
	if has(w, sid): return {"will": false, "why": "They have a night already. They would like to know if they can swap it."}
	if t.battle >= 0 or t.has("siege"): return {"will": false, "why": "They are a little busy. Somebody is trying to get in."}
	if t.owner != t.get("home", t.owner): return {"will": false, "why": "There is somebody else's flag on the hall. A place that is held cannot promise anything. The land can tell."}
	if count(w) >= LINES: return {"will": false, "why": "Every line is full. You check it twice."}
	var v := reasons(w, h, sid)
	var sum: float = v.reduce(func(a, q): return a + q[1], 0.0)
	return {"will": sum >= 1.0, "why": "", "sum": sum, "reasons": v}
static func reasons(w: World, h: Dictionary, sid: int) -> Array: # [[what they say, how much it counts]]
	var t: Dictionary = w.s.setts[sid]
	var out := []
	var here: Array = h.get("deeds", []).filter(func(d): return d.place == t.name)
	var good := here.filter(func(d): return not d.kind in ["burgle", "pocket", "beaten"]).size()
	if good > 0: out.append(["You have been here before. Somebody remembers it." if good < 3 else "You have been here a great deal. They have kept you a peg.", 0.45 * minf(good, 4.0)])
	if t.get("last_deed", "") == "burned the lower town": out.append(["They remember what you did here.", -6.0])
	for p in People.at_home(w, sid): if People.stand(w, p) == "for": out.append(["%s has already asked them." % People.file(p).get("short", People.file(p).name), 1.0])
	if h.get("waits", {}).get("sid", -1) == sid: out.append(["You are from here.", 2.0])
	if t.get("mood", 0.5) > 0.62: out.append(["They are not frightened, and they have eaten.", 0.4])
	elif t.get("mood", 0.5) < 0.3: out.append(["They are frightened of everything just now, and this is one more thing.", -0.5])
	match Tale.rec(w).get("told", ""):
		"everyone": out.append(["They have read about it. Some of them have packed.", 0.6])
		"crowns": out.append(["They have been told that it is being dealt with.", -0.3])
		"mine": out.append(["They have been told not to talk about it." if t.owner == w.s.player_nation else "They have heard who kept it quiet.", 0.5 if t.owner == w.s.player_nation else -0.9])
		"sold": out.append(["They would like to know what it pays.", -0.4])
		"nobody": out.append(["It is you who is asking. Nobody has asked them anything for years.", 0.35])
	if t.type == 0: out.append(["It is a small place. Everybody was in the room when you asked.", 0.35])
	if Tale.did(w, "long_table"): out.append(["They sat up on that one night, and it was not so bad.", 0.35])
	if h.get("honour", 0.0) > 25.0: out.append(["They have heard that you do what you say.", 0.35])
	if h.get("dread", 0.0) > 30.0: out.append(["They have heard other things.", -0.6])
	return out
const NOTES := ["Asked what time it starts.", "There was a show of hands. One of them was the baker's, and he was stretching.", "Will bring a stool.", "Wanted to know if there would be soup.", "Would rather have had the summer.", "Said yes before I had finished.", "Said that his mother used to do it, and that he had thought it was only her.",
	"Asked whether you are allowed to knit.", "Two votes against. They are doing the first hour.", "Will do it in turns, by the clock, with a list. There is already a list.", "Nobody said anything for some time. Then somebody went to look for a candle.", "Is worried about what to say to it.", "Made me read it out twice.", "Says that it is only one night, for goodness' sake.",
	"Has asked for the night after the pig is killed.", "Said he would never speak to me again. Then asked what time it starts."]
static func note(w: World, _sid: int) -> String: return NOTES[posmod(lines(w).size() * 7 + int(w.s.seed), NOTES.size())] # all of them, before any comes round again
