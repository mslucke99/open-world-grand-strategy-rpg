class_name Companies extends RefCounted
## A host is made of villages. a.companies = [{at, n, was, fell, h, where, came}]: who it is made of, each raised in a real place, and together always exactly a.men.
## Strength is still that one number wherever strength is read, so nothing here can move a war by itself. This says whose it was.
## `at` is a place: 0 and up a settlement, -2 and down a hamlet, NONE for people of no place. world.s.homes[at] = {out, dead}: who is away, and who will not be back.
## Everybody on a company's roll can be looked up, though nobody has written them down: name, age and trade follow from the seed, the place and a number.
const NONE := -1
const HANDS := [150.0, 250.0, 400.0]                 # how many a place can send before there is nobody left to ask
const PER_HOUSE := 10.0                              # and a hamlet, for every house
const MOST := 14
const FEW := 5.0                                     # so few that they march with somebody else from now on
const TOLL := 12                                     # so many of one place in one day that you hear of it

static func key(h: Dictionary) -> int: return -2 - h.id # a hamlet's
static func place(w: World, at: int) -> Dictionary:
	if at >= 0: return w.s.setts[at]
	return w.s.hamlets[-2 - at] if at <= -2 and -2 - at < w.s.get("hamlets", []).size() else {}
static func name_of(w: World, at: int) -> String: return place(w, at).get("name", "nowhere")
static func home(w: World, at: int) -> Dictionary:
	var all: Dictionary = w.s.get_or_add("homes", {})
	if not all.has(at): all[at] = {"out": 0.0, "dead": 0.0, "spent": 0.0}
	return all[at]
static func holder(w: World, at: int) -> int:
	if at == NONE: return -1
	return w.s.setts[at].owner if at >= 0 else Hamlets.holder(w, place(w, at))
static func kind(w: World, at: int) -> String: return "small" if at < 0 else ["village", "town", "city"][w.s.setts[at].type]
static func hands(w: World, at: int) -> float: # all it ever had to give
	if at == NONE: return 1.0e6
	return HANDS[w.s.setts[at].type] if at >= 0 else place(w, at).houses * PER_HOUSE
static func left(w: World, at: int) -> float: # and what is left of that
	if at == NONE: return 1.0e6
	var q := home(w, at)
	return hands(w, at) - q.out - q.spent
static func short(w: World, at: int) -> float: return clampf(home(w, at).dead / maxf(hands(w, at), 1.0), 0.0, 1.0) if w.s.get("homes", {}).has(at) else 0.0 # how many chairs are empty for good

# ---------------------------------------------------------------- raising
static func begin(w: World) -> void: # every host there is, older worlds included
	for a in w.s.armies: if not a.has("companies"): raise(w, a)

static func raise(w: World, a: Dictionary) -> void:
	a["companies"] = []
	if a.get("patrol", false): return
	_join(w, a, a.men, true)

static func _near(w: World, a: Dictionary) -> Array: # places that would send somebody to this host, nearest first
	var from: Vector2 = w.s.setts[a.loc].pos if a.get("loc", -1) >= 0 else a.pos
	var out := []
	for t in w.s.setts: if t.owner == a.nation: out.append([t.pos.distance_squared_to(from), t.id])
	for h in w.s.get("hamlets", []): if h.empty <= 0.0 and Hamlets.holder(w, h) == a.nation: out.append([h.pos.distance_squared_to(from) * 1.3, key(h)])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out.map(func(x): return x[1])

static func _join(w: World, a: Dictionary, n: float, opening := false) -> void:
	var list: Array = a.companies
	var each := clampf(n / 11.0, 1.0, 60.0)
	if not opening: # a few at a time, to those who have lost the most and still have somebody to send
		var day := int(w.s.hour / 24.0)
		if a.get("depot", [-1])[0] != day:
			var best := {}
			for c in list: if c.at != NONE and holder(w, c.at) == a.nation and left(w, c.at) > 6.0 and (best.is_empty() or c.n - c.was < best.n - best.was): best = c
			a["depot"] = [day, best.at if not best.is_empty() and best.n < best.was * 1.15 else -9]
		var to: int = a.depot[1]
		for c in list: if c.at == to and left(w, to) > n:
			_add(w, a, to, n)
			return
	for at in _near(w, a):
		if n <= 0.01: return
		var can := left(w, at)
		if can < 14.0 or list.any(func(c): return c.at == at) or list.size() >= MOST - 1: continue
		var r := hash([w.s.seed, a.id, at]) % 100 / 100.0
		var some := minf(minf(n, can * 0.7), maxf(each * (0.62 + 0.8 * r), 14.0))
		if n - some < 8.0: some = minf(n, can)
		_add(w, a, at, some)
		if not opening: a["depot"] = [int(w.s.hour / 24.0), at]
		n -= some
	for c in list: # nobody new: whoever still has somebody at home sends for them
		if n <= 0.01: return
		var some := clampf(left(w, c.at) - 4.0, 0.0, n)
		if c.at == NONE or some <= 0.0: continue
		_add(w, a, c.at, some)
		n -= some
	if n > 0.01: _add(w, a, NONE, n)

static func _add(w: World, a: Dictionary, at: int, n: float) -> void:
	if at != NONE: home(w, at).out += n
	for c in a.companies: if c.at == at:
		c.n += n
		c.was = maxf(c.was, c.n)
		return
	a.companies.append({"at": at, "n": n, "was": n, "fell": 0.0, "h": -999.0, "where": "", "came": w.s.hour})

# ---------------------------------------------------------------- keeping count
## Whatever happened to a.men, the companies come to the same. `dead` is how many of those who are missing will never be back; the others have gone home, or stayed behind to hold a wall.
static func settle(w: World, a: Dictionary, dead := 0.0, weight := {}, where := "") -> void:
	if not a.has("companies"): return raise(w, a)
	if a.get("patrol", false): return
	var have := 0.0
	for c in a.companies: have += c.n
	var by: float = a.men - have
	if absf(by) < 0.02: return
	if by > 0.0: return _join(w, a, by)
	_part(w, a, minf(-by, have), dead, weight, where)

static func _part(w: World, a: Dictionary, n: float, dead: float, weight: Dictionary, where: String) -> void:
	var list: Array = a.companies
	var share := clampf(dead / maxf(n, 0.01), 0.0, 1.0)
	var heavy := []
	for i in list.size(): # it never falls evenly. Somebody was in the wrong place
		var luck := hash([w.s.seed, a.id, int(w.s.hour), i]) % 1000 / 1000.0
		heavy.append((0.25 + 2.2 * luck * luck + float(weight.get(list[i].at, 0.0)) * 3.0) if share > 0.0 else 1.0)
	var rest := n
	for turn in 6:
		var sum := 0.0
		for i in list.size(): sum += list[i].n * heavy[i]
		if rest <= 0.01 or sum <= 0.01: break
		var take := rest
		for i in list.size():
			var x := minf(take * list[i].n * heavy[i] / sum, list[i].n)
			list[i].n -= x
			rest -= x
			_lost(w, list[i], x, share, where)
	for c in list.duplicate(): # too few to stand by themselves
		if c.n >= FEW or list.size() < 2: continue
		list.erase(c)
		if c.n <= 0.01: continue
		var to: Dictionary = list.reduce(func(x, y): return x if x.n < y.n else y)
		to.n += c.n
		if c.at != NONE: home(w, c.at).out -= c.n
		if to.at != NONE: home(w, to.at).out += c.n
		if to.get("with", []).size() < 3 and c.at != NONE: to.get_or_add("with", []).append(c.at)
	var sum_ := 0.0
	for c in list: sum_ += c.n
	if list.is_empty(): _join(w, a, a.men)
	elif sum_ > 0.0 and absf(sum_ - a.men) > 0.02: list[0].n = maxf(list[0].n + a.men - sum_, 0.0)

static func _lost(w: World, c: Dictionary, n: float, share: float, where: String) -> void:
	if c.at != NONE:
		var q := home(w, c.at)
		q.out = maxf(q.out - n, 0.0)
		q.dead += n * share
		q.spent += n * share
	if share <= 0.0: return
	if c.h != w.s.hour: c.fell = 0.0
	c.h = w.s.hour
	c.fell += n * share
	c.where = where

## The battle is over, and somebody goes along the rows. `b.hits`, when you were there, says which companies stood where it was worst.
static func after(w: World, b: Dictionary, a: Dictionary, had: float) -> void:
	if a.get("patrol", false): return
	if not a.has("companies"): raise(w, a)
	var t: Dictionary = w.nearest_sett(b.pos) if b.sid < 0 else w.s.setts[b.sid]
	var hits: Dictionary = b.get("hits", {}).get(a.id, {})
	var most: float = hits.values().max() if not hits.is_empty() else 0.0
	var weight := {}
	for at in hits: weight[at] = hits[at] / maxf(most, 1.0)
	settle(w, a, maxf(had - a.men, 0.0) * Graves.FELL, weight, "%s %s" % ["near" if b.sid < 0 else "at", t.name])
	for c in a.companies:
		if c.h != w.s.hour or c.at == NONE: continue
		var n := roundi(c.fell)
		if c.at >= 0: w.s.setts[c.at]["mood"] = maxf(w.s.setts[c.at].get("mood", 0.5) - 0.16 * c.fell / HANDS[w.s.setts[c.at].type], 0.0)
		if n < TOLL or not _yours(w, c.at): continue
		var say: Array = Content.file("companies").bell
		w.log_event("toll", String(say[posmod(hash([c.at, int(w.s.hour)]), say.size())]).format({"place": name_of(w, c.at), "dead": count(n, true), "where": c.where}), {"sid": c.at if c.at >= 0 else -1, "pos": place(w, c.at).pos, "n": n})
static func _yours(w: World, at: int) -> bool: # a place you would hear about
	if at < -1: return place(w, at).right >= 25.0
	return w.s.setts[at].get("visited", false) and holder(w, at) == w.s.player_nation

static func tick(w: World) -> void: for a in w.s.armies: if a.state != "fight": settle(w, a)
static func dawn(w: World) -> void: for at in w.s.get("homes", {}): w.s.homes[at].spent *= 0.975 # some have younger sisters. The dead stay dead, and stay counted

# ---------------------------------------------------------------- how they are, and what is said of them
static func mood(w: World, a: Dictionary, c: Dictionary) -> String:
	if c.at == NONE: return "fine"
	if holder(w, c.at) != a.nation: return "taken"
	if c.fell > c.was * 0.2 and c.h > w.s.hour - 24.0 * 12.0: return "bereaved"
	var d: float = place(w, c.at).pos.distance_to(a.pos)
	if d < w.far(700.0): return "behind"
	if c.came > w.s.hour - 24.0 * 6.0 and w.s.hour > 24.0 * 7.0: return "new"
	return "far" if d > w.far(2600.0) else "fine"
const STAND := {"behind": 0.14, "taken": 0.06, "bereaved": -0.09, "new": -0.03, "far": -0.05, "fine": 0.0} # what it is worth to their nerve
static func stand(w: World, a: Dictionary, c: Dictionary) -> float: return STAND[mood(w, a, c)]

static func trait_of(w: World, c: Dictionary) -> String:
	if c.at == NONE: return ""
	var f := {"kind": kind(w, c.at), "theme": w.s.counties[place(w, c.at).county].theme}
	var list: Array = Content.file("companies")["with"].filter(func(x): return Lines.fits(x.get("if", {}), f))
	return list[posmod(hash([w.s.seed, c.at, "with"]), list.size())].say
static func line(w: World, a: Dictionary, c: Dictionary) -> String: # "Eldham, 52, with their own drum"
	if c.at == NONE:
		var s: Array = Content.file("companies").strangers
		return "%d %s" % [roundi(c.n), s[posmod(hash([a.id, a.name]), s.size())]]
	return "%s, %d, %s%s" % [name_of(w, c.at), roundi(c.n), trait_of(w, c), "" if not c.has("with") else ", and what is left of %s" % ", ".join(c["with"].map(func(x): return name_of(w, x)))]
static func feel(w: World, a: Dictionary, c: Dictionary) -> String:
	var list: Array = Content.file("companies").mood[mood(w, a, c)]
	return String(list[posmod(hash([a.id, c.at, int(w.s.hour / 48.0)]), list.size())]).format({"dead": count(roundi(c.fell)), "where": c.where.trim_prefix("at ").trim_prefix("near ")})
static func biggest(a: Dictionary, n: int) -> Array:
	var list: Array = a.get("companies", []).duplicate()
	list.sort_custom(func(x, y): return x.n > y.n)
	return list.slice(0, n)
static func of(a: Dictionary, at: int) -> Dictionary:
	for c in a.get("companies", []): if c.at == at: return c
	return {}

static func at_home(w: World, at: int) -> String: # what a stranger is told about it, on a doorstep
	var q := home(w, at)
	var say: Dictionary = Content.file("companies").home
	if q.out < 1.0 and q.dead < 1.0: return say.none
	var with_ := []
	for a in w.s.armies:
		var c := of(a, at)
		if not c.is_empty() and c.n >= 1.0: with_.append("%d in the %s%s" % [roundi(c.n), a.name, "" if a.nation == holder(w, at) else ", on the other side"])
	var out := []
	if not with_.is_empty(): out.append(String(say.out).format({"out": count(roundi(q.out), true), "where": " and ".join(with_)}))
	if q.dead >= 1.0: out.append(String(say.dead).format({"dead": count(roundi(q.dead), true)}))
	if short(w, at) > 0.22: out.append(say.short[posmod(hash([at, "short"]), say.short.size())])
	return " ".join(out)

const _ONES := ["nobody", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
const _TENS := ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
static func count(n: int, first := false) -> String: # numbers of people are written out
	var s: String = str(n) if n > 99 or n < 0 else _ONES[n] if n < 20 else _TENS[n / 10] + ("-" + _ONES[n % 10] if n % 10 > 0 else "")
	return s if not first else s.substr(0, 1).to_upper() + s.substr(1)

# ---------------------------------------------------------------- the roll
## Whoever is number i on the roll of a place. The dead are always the first ones on it, so that a stone can be read from the top; the living are looked up from the other end.
static func person(w: World, at: int, i: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "roll", at, i])
	var names: Dictionary = Content.file("names")
	var far := Shore.here(w)
	var first: Array = Shore.FIRST if far else names.first
	var last: Array = Shore.LAST if far else names.last
	var jobs: Array = names.trades[kind(w, at) if at != NONE else "small"]
	return {"name": "%s %s" % [first[r.randi() % first.size()], last[r.randi() % last.size()]], "age": 16 + int(pow(r.randf(), 1.8) * 34.0), "trade": jobs[r.randi() % jobs.size()], "from": name_of(w, at) if at != NONE else "nobody knows where", "at": at, "i": i}
static func living(w: World, at: int, k: int) -> Dictionary: return person(w, at, 100000 + k)
static func fallen(w: World, at: int, most := 12) -> Array: # the latest of them first
	var n := int(home(w, at).dead)
	return range(n - 1, maxi(n - 1 - most, -1), -1).map(func(i): return person(w, at, i))
static func says(p: Dictionary) -> String: return "%s, %s, %s, %s" % [p.name, count(p.age), p.trade, p.from]
