class_name Company extends RefCounted
## Those who follow you, as people with careers. A record in hero.h.retinue holds {type, name, hp} and, from here on:
## grade (0 to 4), seen (battles come through), hopes, spec, nick, home (a settlement), wish {kind, ...}, deed. "rank" is a turncoat captain's old rank.
const GRADES := ["Green", "Blooded", "Veteran", "Sworn", "Legend"]
const GRIT := [0.0, 0.06, 0.11, 0.17, 0.24]          # steadier Nerve
const MIGHT := [1.0, 1.05, 1.12, 1.2, 1.32]          # health and blows
const SPECS := {
	"sergeant": {"name": "sergeant", "desc": "everyone in the company stands firmer"},
	"bearer": {"name": "standard-bearer", "desc": "friends in sight of your standard rally sooner"},
	"sapper": {"name": "sapper", "desc": "siege works go up faster while you are in the camp, and gates come down sooner"},
	"surgeon": {"name": "surgeon", "desc": "most of the fallen are saved"},
	"scout": {"name": "scout", "desc": "you catch more of them asleep, and see hosts from further off"},
	"quartermaster": {"name": "quartermaster", "desc": "the company costs a third less to keep"},
	"duellist": {"name": "duellist", "desc": "strikes a quarter harder"},
	"wardbreaker": {"name": "ward-breaker", "desc": "wards cut your spells by less"},
	"horsemaster": {"name": "horse-master", "desc": "you travel a tenth faster"},
	"cook": {"name": "cook", "desc": "camp heals twice as well, and hosts you eat with keep their heart"}}
const BY_LOOK := {"bow": ["scout", "sapper", "cook"], "staff": ["surgeon", "wardbreaker", "quartermaster"], "spear": ["sergeant", "bearer", "sapper"], "shield": ["sergeant", "bearer", "quartermaster"],
	"knight": ["bearer", "duellist", "horsemaster"], "dagger": ["scout", "duellist", "wardbreaker"], "sword": ["duellist", "sergeant", "cook"], "great": ["duellist", "sapper", "cook"]}
const NICKS := ["the Quiet", "Two-Loaves", "Never-Late", "the Tall", "Candle", "Half-Ear", "the Patient", "Mudfoot", "Lucky", "the Widow's Child", "Old Bones", "Kettle", "the Swift", "Long-Knife", "Nobody", "Sparrow", "the Loud", "Ash-Hands", "Barefoot", "the Unburied"]
## What the company as a whole has become. Each opens something.
const TIERS := [
	{"name": "Band", "most": 8, "open": "", "need": ""},
	{"name": "Company", "most": 20, "open": "Your camp has tents and a smith: rests recover more, and a lieutenant can take a contract without you.", "need": "6 battles fought, 3 followers Blooded or better, Command 15"},
	{"name": "Banner", "most": 45, "open": "Wagons: you carry three times the grain, and commanders give you more of a hearing.", "need": "15 battles fought, 4 Veterans or better, Command 30"},
	{"name": "Free Host", "most": 100, "open": "Your name enters negotiations before you do.", "need": "30 battles fought, 3 Sworn or better, Command 50"}]
const FIELD := 24                                    # the most who stand around you at once; the rest are close behind

static func grade(m: Dictionary) -> int: return m.get("grade", 0)
static func full(m: Dictionary) -> String:
	var nick: String = m.get("nick", "")
	return m.name if nick == "" else "%s, %s" % [m.name, nick] if nick.begins_with("the ") else "%s \"%s\"" % [m.name, nick]
static func title(m: Dictionary) -> String:
	return "%s %s%s" % [GRADES[grade(m)], DB.TROOPS[m.type].name.to_lower(), ", " + SPECS[m.spec].name if m.get("spec", "") != "" else ""]
static func has(h: Hero, spec: String) -> bool: return h.h.retinue.any(func(m): return m.get("spec", "") == spec and not m.has("away"))
static func atleast(h: Hero, g: int) -> int: return h.h.retinue.filter(func(m): return not m.has("until") and grade(m) >= g).size()

static func sign_on(w: World, m: Dictionary, home := -1) -> Dictionary: # a new record, with a town they came from
	if home < 0: home = w.s.setts[w.rng.randi() % w.s.setts.size()].id
	m["home"] = home
	m["far"] = Shore.here(w)
	m.get_or_add("hp", 1.0)
	return m

# ---------------------------------------------------------------- the company
static func tier(h: Hero) -> int:
	var t := 0
	if h.h.battles >= 6 and atleast(h, 1) >= 3 and h.lvl("command") >= 15: t = 1
	if t == 1 and h.h.battles >= 15 and atleast(h, 2) >= 4 and h.lvl("command") >= 30: t = 2
	if t == 2 and h.h.battles >= 30 and atleast(h, 3) >= 3 and h.lvl("command") >= 50: t = 3
	return maxi(t, h.h.get("company", 0)) # a name once made is not unmade
static func cap(h: Hero, base: int) -> int: # what Command allows, widened by what the company has become
	return mini(roundi(base * [1.0, 1.6, 2.8, 5.0][h.h.get("company", 0)]), TIERS[h.h.get("company", 0)].most)

## Bread and pay. The first eight look after themselves.
static func upkeep(h: Hero) -> int:
	var n: int = h.h.retinue.filter(func(m): return not m.has("until")).size()
	return ceili(maxf(n - 8.0, 0.0) * 3.0 * (0.67 if has(h, "quartermaster") else 1.0) * (0.5 if h.frugal else 1.0)) # the sixth glass, round your neck

static func dawn(w: World, h: Hero) -> Array: # what the company tells you in the morning
	var said := []
	var due := upkeep(h)
	if due > 0:
		if h.h.gold >= due: h.h.gold -= due
		else:
			h.h.gold = 0
			var loose: Array = h.h.retinue.filter(func(m): return grade(m) < 3 and not m.has("until"))
			if not loose.is_empty():
				loose.sort_custom(func(a, b): return grade(a) < grade(b))
				h.h.retinue.erase(loose[0])
				said.append(["You cannot pay everyone. %s has left in the night." % full(loose[0]), Color.TOMATO])
	for m in h.h.retinue.duplicate():
		m["days"] = m.get("days", 0) + 1
		if m.has("away") and m.away.until <= w.s.hour: said.append(_back(w, h, m))
		if grade(m) == 2 and not m.has("wish") and w.rng.randf() < 0.25:
			m["wish"] = _wish(w, m)
			said.append(["%s would like a word with you about something. See your company  [N]" % full(m), Color.WHEAT])
	return said

# ---------------------------------------------------------------- careers
## After a battle you fought in. `terrible` when a third of the side fell, or you went first into a breach.
static func blooded(w: World, h: Hero, terrible: bool, hope := false) -> Array:
	var said := []
	for m in h.h.retinue:
		if m.has("until") or m.has("away"): continue
		m["seen"] = m.get("seen", 0) + 1
		if hope: m["hopes"] = m.get("hopes", 0) + 1
		if grade(m) == 0:
			m["grade"] = 1
			m["nick"] = NICKS[w.rng.randi() % NICKS.size()]
			said.append(["%s has seen a real battle and stood. They are calling them %s." % [m.name, m.nick], Color.LIGHT_BLUE])
		elif grade(m) == 1 and (m.seen >= 4 or terrible and m.seen >= 2):
			m["grade"] = 2
			said.append(["%s is a veteran now. Choose what they are best at  [N]" % full(m), Color.LIGHT_BLUE])
		elif grade(m) == 2: _swear(m, said)
	var now := tier(h)
	if now > h.h.get("company", 0):
		h.h["company"] = now
		said.append(["Your followers have become a %s, up to %d strong. %s" % [TIERS[now].name, TIERS[now].most, TIERS[now].open], Color.GOLD])
	return said

static func _swear(m: Dictionary, said: Array) -> void: # a shared deed and a kept promise
	if m.get("hopes", 0) < 1 or not m.get("wish", {}).get("done", false): return
	m["grade"] = 3
	said.append(["%s swears to follow you to the end. \"Whatever it is, I will be there.\"" % full(m), Color.GOLD])

static func legend(m: Dictionary, deed: String) -> bool: # one named act
	if grade(m) != 3 or m.has("deed"): return false
	m["grade"] = 4
	m["deed"] = deed
	return true

static func choices(m: Dictionary) -> Array: return BY_LOOK.get(DB.TROOPS[m.type].look, ["sergeant", "cook", "duellist"])

# ---------------------------------------------------------------- what they ask of you
static func _wish(w: World, m: Dictionary) -> Dictionary:
	match w.rng.randi() % 3:
		0: return {"kind": "home", "sid": m.get("home", 0), "text": "wants to see %s again, where they were born. Take them there." % Shore.sett(w, m.get("home", 0), m.get("far", false)).get("name", "home")}
		1: return {"kind": "money", "gold": 120, "text": "has family who are hungry. 120 gold would see them through."}
	return {"kind": "leave", "text": "asks for three days alone, and will not say why."}

static func grant(w: World, h: Hero, m: Dictionary) -> void: # pay, or let them go for a while
	var q: Dictionary = m.wish
	if q.kind == "money" and h.h.gold >= q.gold:
		h.h.gold -= q.gold
		q["done"] = true
	elif q.kind == "leave": m["away"] = {"until": w.s.hour + 72.0, "why": "leave"}

static func arrived(h: Hero, sid: int) -> Array: # you have come to a place
	var said := []
	for m in h.h.retinue:
		var q: Dictionary = m.get("wish", {})
		if q.get("kind", "") == "home" and q.sid == sid and m.get("far", false) == Shore.here(G.world) and not q.get("done", false):
			q["done"] = true
			said.append(["%s stands a long while at a door, then comes back to you. \"Thank you. I am ready.\"" % full(m), Color.LIGHT_GREEN])
	return said

# ---------------------------------------------------------------- away from you
## A lieutenant takes a contract of yours with a few others.
static func can_send(h: Hero, m: Dictionary) -> bool: return h.h.get("company", 0) >= 1 and grade(m) >= 2 and not m.has("away") and not m.has("until")
static func send(w: World, h: Hero, m: Dictionary, c: Dictionary, hours: float) -> void:
	var rest: Array = h.h.retinue.filter(func(o): return o != m and not o.has("away") and not o.has("until") and grade(o) < 3)
	rest.sort_custom(func(a, b): return grade(a) > grade(b))
	var party: Array = [m] + rest.slice(0, 3)
	var might := 0.0
	for o in party: might += 0.11 + 0.06 * grade(o)
	for o in party: o["away"] = {"until": w.s.hour + hours, "why": "job", "led": o == m}
	m.away["contract"] = c
	m.away["odds"] = clampf(might + 0.1 - c.get("inf", 5) * 0.01, 0.1, 0.92)
	h.h.contracts.erase(c)

static func _back(w: World, h: Hero, m: Dictionary) -> Array:
	var a: Dictionary = m.away
	m.erase("away")
	if a.why == "leave":
		m.wish["done"] = true
		return ["%s is back. Whatever it was, it is settled." % full(m), Color.LIGHT_GREEN]
	if a.why == "rank": return ["%s is back, and does not say from where. Their hands are very cold." % full(m), Color.WHEAT]
	if not a.led: return ["", Color.WHITE]
	var c: Dictionary = a.contract
	m["seen"] = m.get("seen", 0) + 1
	if w.rng.randf() < a.odds:
		var gold := roundi(c.gold * 0.7)
		h.h.gold += gold
		h.h.influence += c.inf * 0.7
		if c.has("poi"): w.s.pois[c.poi].cleared = w.s.hour
		return ["%s is back: \"%s. Done.\"  +%d gold" % [full(m), c.text, gold], Color.GOLD]
	m.hp = 0.3
	return ["%s limps back into camp. \"%s\" was more than they could manage." % [full(m), c.text], Color.ORANGE]
