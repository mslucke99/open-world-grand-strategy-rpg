class_name Comrades extends RefCounted
## The captains of our own hosts, once they know you. Each has a temper, a place they come from and, now and then, something they would like done.
## Trust, 0 to 100, is won by standing beside them, eating with them and doing what they asked, and it is worth something: they listen for less, they
## storm sooner on your word, and they come on your campaigns without being sent. They can also die. captain.trust, .home, .supped, .wish_after, .met.
const FRIEND := 50.0
const TEMPER := {
	"careful": {"is": "careful", "likes": "ground that somebody has looked at first",
		"supper": ["\"I count them every night. Then I count them again, in case I was hoping.\"", "\"People call it slow. I have never had to write to anyone about a wall I had measured.\"", "\"You looked before you jumped, the other day. I noticed.\"", "\"If I ever tell you to run, do not stop to be brave at me.\""]},
	"bold": {"is": "bold", "likes": "anybody who gets there before they do",
		"supper": ["\"There are two kinds of plan. The other kind is the one that works.\"", "\"I had a horse like you once.\"", "\"They tell me to wait for the ram. Have you ever waited for a ram?\"", "\"When I am old I shall be very boring about this evening.\""]},
	"kind": {"is": "soft-hearted", "likes": "whoever remembers the names",
		"supper": ["\"That one is Odo. He is fifteen, and he thinks I believe nineteen.\"", "\"I know who snores. It is a terrible thing to know, when one of them stops.\"", "\"Have mine. I am not being noble, it is turnip.\"", "\"You asked how they were before you asked how many. Nobody does it that way round.\""]},
	"proud": {"is": "proud", "likes": "being seen to be right",
		"supper": ["\"They will sing about this. I have spoken to somebody about the words.\"", "\"I do not need help. You may help.\"", "\"My mother held a bridge. I hold a bridge most weeks, and does she write?\"", "\"I told the council it would be you. They have forgotten that I told them. You might mention it.\""]}}
const WISH := {"walls": "\"We will be sent at %s sooner or later, and nobody has seen the inside of it. I would sleep if I had a drawing.\"",
	"stores": "\"There is a host at %s with more bread than sense. I am not allowed to go. You are not allowed to be stopped.\"",
	"courier": "\"There is somebody in %s who has not heard from me since the thaw. I have written it four times. This one will do.\""}

static func ours(w: World) -> Array: # hosts of ours whose captains you have come to know, best friends first
	var out: Array = w.s.armies.filter(func(a): return a.nation == w.s.player_nation and a.has("captain") and trust(a.captain) >= 1.0)
	out.sort_custom(func(a, b): return trust(a.captain) > trust(b.captain))
	return out
static func trust(c: Dictionary) -> float: return c.get("trust", 0.0)
static func friend(a: Dictionary) -> bool: return trust(a.get("captain", {})) >= FRIEND
static func temper(c: Dictionary) -> String: return TEMPER.keys()[posmod(hash([c.name, "temper"]), 4)]
static func home(w: World, c: Dictionary) -> Dictionary: # where they come from. It may be under another flag by now
	if not c.has("home"):
		var from: Array = w.s.setts.filter(func(t): return t.home == c.nation and t.type < 2)
		if from.is_empty(): from = w.s.setts
		c["home"] = from[posmod(hash([w.s.seed, c.name]), from.size())].id
	return w.s.setts[c.home]
static func how(c: Dictionary) -> String:
	var x := trust(c)
	return "does not know you" if x < 1.0 else "has seen you about" if x < 20.0 else "is glad when you come" if x < FRIEND else "would march on your word" if x < 80.0 else "would follow you home"

static func gain(c: Dictionary, n: float) -> void:
	if c.is_empty(): return
	c.met = true
	c["trust"] = clampf(trust(c) + n, 0.0, 100.0)

## A battle you fought in is over. What the captains on your side made of you.
static func beside(w: World, ids: Array, won: bool) -> Array: # who thinks better of you for it
	var out := []
	for id in ids:
		var a := w.army(id)
		if a.is_empty() or a.nation != w.s.player_nation or not a.has("captain"): continue
		gain(a.captain, (12.0 if won else 7.0) * (1.4 if temper(a.captain) == "bold" else 1.3 if won and temper(a.captain) == "proud" else 1.0))
		out.append(a.captain)
	return out

## Supper by their fire. Returns what is said, or "" if it is too soon.
static func supper(w: World, a: Dictionary) -> String:
	var c: Dictionary = a.captain
	if w.s.hour < c.get("supped", -99.0) + 36.0: return ""
	c["supped"] = w.s.hour
	var n: int = c.get("suppers", 0)
	c["suppers"] = n + 1
	gain(c, 9.0 if temper(c) == "kind" else 7.0)
	c["said"] = TEMPER[temper(c)].supper[n % 4]
	return c.said

## Something they would like done, as a contract, or {}. Careful ones think of walls and bold ones of fires, and all of them of home.
static func wish(w: World, a: Dictionary) -> Dictionary:
	var c: Dictionary = a.captain
	if trust(c) < 7.0 or w.s.hour < c.get("wish_after", 0.0): return {}
	var want: String = {"careful": "walls", "bold": "stores"}.get(temper(c), "courier")
	var o := {}
	if want != "courier":
		var seats: Array = w.s.setts.filter(func(t): return t.seat and t.owner == a.nation)
		if not seats.is_empty():
			var near: Dictionary = seats.reduce(func(x, y): return x if x.pos.distance_squared_to(a.pos) < y.pos.distance_squared_to(a.pos) else y)
			var list: Array = Seats.orders(w, near.id).filter(func(q): return q.type == want)
			if not list.is_empty(): o = list[0]
	if o.is_empty():
		want = "courier"
		var h := home(w, c)
		o = {"type": "courier", "sid": h.id, "gold": 15, "inf": 4, "text": "Carry a letter from %s to %s" % [c.name, h.name]}
	o["cap"] = c.name
	o["says"] = WISH[want] % w.s.setts[o.sid].name
	return o
static func kept(w: World, q: Dictionary) -> String: # you did it
	if not q.has("cap"): return ""
	for a in w.s.armies: if a.nation == w.s.player_nation and a.get("captain", {}).get("name", "") == q.cap:
		gain(a.captain, 20.0)
		a.captain["wish_after"] = w.s.hour + 24.0 * 6.0
		Morale.lift(a, 0.08)
		return "%s will hear that it is done. %s %s now." % [q.cap, q.cap.split(" ")[0], how(a.captain)]
	return "They ask you how it was, and you tell them the short version. You are given something to eat." if q.has("last") else "%s did not live to hear of it" % q.cap

static func price(a: Dictionary) -> float: return 1.0 - 0.6 * trust(a.get("captain", {})) / 100.0 # of what it costs to talk them into marching

## A host of ours has been broken. Those whom nobody knows are replaced without comment; one that you knew may be dead, and then you are told.
static func broken(w: World, a: Dictionary, where: String) -> void:
	var c: Dictionary = a.get("captain", {})
	if a.nation != w.s.player_nation or trust(c) < 15.0 or a.get("patrol", false): return
	if Chamber.roll(w, ["comrade", c.name, int(w.s.hour)]).randf() > 0.34: return
	var h := home(w, c)
	Captains.give(w, a, Captains.make(w, a.nation, 1))
	w.s.get_or_add("comrades_lost", []).append({"name": c.name, "h": w.s.hour, "where": where, "trust": trust(c)})
	w.log_event("comrade", "%s is dead%s. The %s has a new captain, who found your name in the papers." % [Captains.title(c), where, a.name], {"sid": h.id, "to": a.nation, "name": c.name, "trust": trust(c)})
