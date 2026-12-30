class_name Posts extends RefCounted
## Every gate and every tower of a walled place has a name, and somebody who keeps it. How well it holds is its stone, how many are up there, and what sort of a week they have had.
## All of it follows from the seed. Only what has been changed is kept: sett.fort.posts = {id: {heart, until, did, h, keeper, known: [nations]}}, sett.fort.scars = [{h, id, text}].
## Posts of quarter q are 2q (its gate) and 2q + 1 (the tower on the wall between that gate and the next). OUT is what stands before the ditch, KEEP the last door.
const OUT := 8
const KEEP := 9
const LASTS := 24.0 * 24.0   # how long a kindness is worth something
const SWAY := 0.32           # what a mood is worth to the wall
const TOWN := ["smiths", "weavers", "bakers", "butchers", "fishers", "tanners", "masons", "house", "temple", "away", "widows", "club", "poor", "band", "old"]
const HOME := {"smiths": "crafts", "masons": "crafts", "weavers": "crafts", "tanners": "crafts", "butchers": "merchants", "bakers": "merchants", "house": "gardens", "temple": "temple", "surgeons": "temple", "poor": "poor", "lanes": "poor", "watch": "citadel", "wagoners": "merchants"}
static var _made := {}

static func book() -> Dictionary: return Content.file("posts")
static func has(t: Dictionary) -> bool: return t.type > 0
static func rec(t: Dictionary, id: int) -> Dictionary: return t.get("fort", {}).get("posts", {}).get(id, {})
static func own(w: World, t: Dictionary, id: int) -> Dictionary: return Siege.fort(w, t).get_or_add("posts", {}).get_or_add(id, {})

## [{id, q, kind, name, k: whose, who: in words, habit, base}], always the same for the same place
static func all(w: World, t: Dictionary) -> Array:
	if not has(t): return []
	var key := hash([w.s.seed, t.id, t.type, t.get("guilds", {}).get("a", ""), t.get("guilds", {}).get("b", "")])
	if _made.has(key): return _made[key]
	if _made.size() > 400: _made.clear()
	var b := book()
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, t.id, "posts"])
	var towers := _bag(w, b.towers, t.id, 5)
	var gates := _bag(w, b.gates, t.id, 4)
	var who: Array = TOWN.duplicate()
	for i in range(who.size() - 1, 0, -1): # shuffled with its own dice
		var j := r.randi() % (i + 1)
		var x: String = who[i]
		who[i] = who[j]
		who[j] = x
	if t.type == 2:
		var g := Guilds.own(w, t)
		for k in [g.b, g.a]:
			who.erase(k)
			who.push_front(k)
	if Lanes.has(t): who.insert(3, "lanes")
	who = ["watch"] + who.slice(0, 7)
	for i in range(who.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var x: String = who[i]
		who[i] = who[j]
		who[j] = x
	var out := []
	for i in 8:
		var k: String = who[i]
		var kd: Dictionary = b.keepers[k]
		var names := {"name": Lanes.gang(w, t) if k == "lanes" else Chamber.person(w, ["house", t.id]).get_slice(" ", 1), "place": _far(w, t, r)}
		out.append({"id": i, "q": i / 2, "kind": "gate" if i % 2 == 0 else "tower", "name": gates[i / 2] if i % 2 == 0 else towers[i / 2], "k": k, "who": String(kd.who).format(names), "place": names.place if k == "away" else "",
			"habit": kd.habit[r.randi() % kd.habit.size()], "base": -0.26 if r.randf() < 0.16 else r.randf_range(-0.07, 0.15)})
	_made[key] = out
	return out

static func _bag(w: World, from: Array, sid: int, n: int) -> Array: # places near each other in the list do not share their names
	var a: Array = from.duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "names", sid / 8])
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var x: String = a[i]
		a[i] = a[j]
		a[j] = x
	var out := []
	for i in n: out.append(a[(sid % 8 * n + i) % a.size()])
	return out
static func _far(w: World, t: Dictionary, r: RandomNumberGenerator) -> String: # somewhere of another realm
	var l: Array = w.s.setts.filter(func(x): return x.home != t.home and x.type > 0)
	return l[r.randi() % l.size()].name if not l.is_empty() else "over the hill"

static func one(w: World, t: Dictionary, id: int) -> Dictionary:
	var l := all(w, t)
	return l[id] if id >= 0 and id < l.size() else {}
static func gate(w: World, t: Dictionary, q: int) -> Dictionary: return one(w, t, q * 2)
static func tower(w: World, t: Dictionary, q: int) -> Dictionary: return one(w, t, q * 2 + 1)
static func cap(x: String) -> String: return x.left(1).to_upper() + x.substr(1)

# ---------------------------------------------------------------- how it holds
static func stone(w: World, t: Dictionary, p: Dictionary) -> float:
	var f := Siege.fort(w, t)
	return lerpf(0.4, 1.2, f.gates[p.q] if p.kind == "gate" else f.walls[p.q])
static func hands(w: World, t: Dictionary, p: Dictionary) -> float:
	var n: float = clampf(t.garrison / (World.CAP[t.type] * 0.5), 0.4, 1.2)
	if t.has("guilds") and p.k in Guilds.holders(t) and t.guilds.out > w.s.hour: n = 0.4
	return n
## Between 0.4 and 1.2. 1 is an ordinary day. foe: who is outside, or would be.
static func mood(w: World, t: Dictionary, p: Dictionary, foe := -1) -> float:
	var m: float = 1.0 + p.base
	for x in reasons(w, t, p, foe): m += x[1]
	return clampf(m, 0.4, 1.2)

## Everything that weighs on them: [[what, how much]]
static func reasons(w: World, t: Dictionary, p: Dictionary, foe := -1) -> Array:
	var out := []
	var q := rec(t, p.id)
	if q.get("until", -1.0) > w.s.hour: out.append(["you" if q.heart > 0.0 else "sold", q.heart])
	var glad: float = (t.get("mood", 0.5) - 0.5) * (0.7 if p.k == "poor" else 0.35)
	if absf(glad) > 0.02: out.append(["glad" if glad > 0.0 else "sad", glad])
	if t.home != t.owner and p.k != "watch": out.append(["new_flag", -0.22 if p.k != "away" else -0.05])
	if t.has("guilds"):
		if Guilds.liked(t, p.k) != 0.0: out.append(["you", clampf(Guilds.liked(t, p.k) * 0.003, -0.15, 0.2)])
		if p.k in Guilds.holders(t) and t.guilds.out > w.s.hour: out.append(["out", -0.3])
	if p.k in HOME:
		var fond: float = Quarters.rec(t, HOME[p.k]).like
		if absf(fond) > 4.0: out.append(["you", clampf(fond * 0.002, -0.1, 0.15)])
	if p.k == "lanes":
		if Lanes.rec(t).get("mine", false): out.append(["you", 0.25])
		elif Lanes.open_door(w, t): out.append(["sold", -0.35])
	if p.k == "house" and t.get("fort", {}).get("sold", false): out.append(["sold", -0.4])
	if p.k == "away" and foe >= 0 and w.s.setts.any(func(x): return x.name == p.place and x.home == foe): out.append(["cousins", -0.3])
	if p.k == "watch" and hands(w, t, p) < 0.7: out.append(["few", -0.1])
	return out

static func hold(w: World, t: Dictionary, p: Dictionary, foe := -1) -> float: return stone(w, t, p) * hands(w, t, p) * mood(w, t, p, foe)
static func why(w: World, t: Dictionary, p: Dictionary, foe := -1) -> String: # the thing that weighs most, in their words
	var l := reasons(w, t, p, foe)
	l.sort_custom(func(a, b): return absf(a[1]) > absf(b[1]))
	var b := book()
	if l.is_empty() or absf(l[0][1]) < 0.06: return b.keepers[p.k]["good" if p.base >= 0.0 else "bad"]
	if l[0][0] == "you":
		var did: String = rec(t, p.id).get("did", "")
		if did == "" or l[0][1] < 0.0: return b.keepers[p.k]["good" if l[0][1] > 0.0 else "bad"]
		return String(b.why.you).format({"did": did})
	return b.why[l[0][0]]
static func word(m: float) -> String: return "will hold for an hour after it is over" if m > 1.12 else "in good heart" if m > 1.02 else "as usual" if m > 0.9 else "grumbling" if m > 0.76 else "angry" if m > 0.6 else "past caring"

## What the people on this stretch of the wall make it worth, against an ordinary day: between 0.86 and 1.1. It never decides anything by itself.
static func temper(w: World, t: Dictionary, q: int, foe := -1) -> float:
	if not has(t): return 1.0
	return clampf(1.0 + SWAY * ((mood(w, t, gate(w, t, q), foe) + mood(w, t, tower(w, t, q), foe)) * 0.5 - 1.0), 0.86, 1.1)

# ---------------------------------------------------------------- what is done to them
static func lift(w: World, t: Dictionary, id: int, by: float, did := "") -> void:
	var q := own(w, t, id)
	var had: float = q.get("heart", 0.0) if q.get("until", -1.0) > w.s.hour else 0.0
	q["heart"] = clampf(had + by, -0.5, 0.35)
	q["until"] = w.s.hour + LASTS
	if did != "": q["did"] = did
static func scar(w: World, t: Dictionary, id: int, text: String) -> void: # what they will show you, next time
	var l: Array = Siege.fort(w, t).get_or_add("scars", [])
	l.push_front({"h": w.s.hour, "id": id, "text": text})
	if l.size() > 8: l.pop_back()
static func scar_of(t: Dictionary, id: int) -> String:
	for x in t.get("fort", {}).get("scars", []): if x.id == id: return x.text
	return ""
static func want(w: World, t: Dictionary, p: Dictionary) -> Dictionary: # another one every nine days
	if rec(t, p.id).get("helped", -999.0) > w.s.hour - 24.0 * 9.0: return {}
	var l: Array = book().wants
	return l[posmod(hash([w.s.seed, t.id, p.id, int(w.s.hour / 216.0)]), l.size())]
static func learn(w: World, t: Dictionary, id: int, nat: int) -> void: # how they feel about it is something that can be found out
	var l: Array = own(w, t, id).get_or_add("known", [])
	if not nat in l: l.append(nat)
static func knows(w: World, t: Dictionary, id: int, nat: int) -> bool: return nat == t.owner or not w.at_war(nat, t.owner) or nat in rec(t, id).get("known", [])

## For the page of a town: one line for each quarter.
static func lines(w: World, t: Dictionary, nat: int) -> Array:
	var out := []
	for q in 4 if has(t) else 0:
		var bits := []
		for p in [gate(w, t, q), tower(w, t, q)]:
			bits.append("%s, kept by %s%s" % [cap(p.name), p.who, " (%s)" % word(mood(w, t, p)) if knows(w, t, p.id, nat) else ""])
		out.append(". ".join(bits) + ".")
	return out
