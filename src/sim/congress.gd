class_name Congress extends RefCounted
## How the war ends. When enough realms are weary, beaten or satisfied they meet, and the map and what you have done decide which peaces are possible.
## world.s.congress = {h, sid} while it sits; world.s.peace = {kind, leader, clauses, h} once it is over. After that nobody is at war.
const CALLED := 0.62         # how weary the realms must be, on average, before the riders go out
const ALONE := 5.0           # days they wait for you before settling it themselves
const PEACES := {
	"hegemony": {"name": "Hegemony", "text": "One realm stands over the rest, and they sign because they must."},
	"balance": {"name": "Restored balance", "text": "Nobody can win. For once, everybody says so aloud."},
	"league": {"name": "League", "text": "The others bind themselves together against the strongest. It is new, and nobody is sure who pays."},
	"partition": {"name": "Partition", "text": "The weakest realm is struck off the map and divided by the people at this table."},
	"union": {"name": "Union", "text": "Two crowns become one house. There will be two of everything for years."},
	"crown": {"name": "Your crown", "text": "You broke the Statute, and you are still here. They will have to write your name on the paper."}}
const CLAUSES := {
	"fort": {"text": "The frontier towns keep no more than half a garrison", "for": "the weakest"},
	"passage": {"text": "Every road is open to every carter", "for": "the merchants"},
	"grain": {"text": "The strongest realm feeds the hungriest towns this winter", "for": "the hungry"},
	"return": {"text": "People driven from home may go back to it", "for": "the exiles"},
	"hands": {"text": "The Statute stands, and no Whole shall ever wear a crown", "for": "the Assize"}}

static func crowned(w: World) -> Array: return Realms.living(w).filter(func(n): return not n.has("small") or n.has("own"))
static func leader(w: World) -> Dictionary: return crowned(w).reduce(func(a, b): return a if w.share(a.id) > w.share(b.id) else b)
static func weary(w: World) -> float:
	var list := crowned(w)
	return list.reduce(func(a, n): return a + Court.of(w, n.id).weary, 0.0) / maxf(list.size(), 1.0)

static func ready(w: World) -> bool: return not w.s.has("peace") and w.s.winner < 0 and crowned(w).size() >= 2 and (weary(w) >= CALLED or w.share(leader(w).id) >= 0.6)

## Which peaces the map allows today: [{kind, odds, why}]
static func possible(w: World, h: Dictionary) -> Array:
	var out := []
	var list := crowned(w)
	var top := leader(w)
	var most := w.share(top.id)
	var even := 1.0 / Realms.crowns(w)
	var trust := 0.0
	var n := 0
	var best := {"t": 0.0}
	for i in list.size(): for j in range(i + 1, list.size()):
		var t: float = Court.tie(w, list[i].id, list[j].id).trust
		trust += t
		n += 1
		if t > best.t: best = {"t": t, "a": list[i], "b": list[j]}
	trust /= maxf(n, 1.0)
	var word: float = clampf(h.get("honour", 0.0) * 0.004 + (w.s.get("warrant", 70.0) - 60.0) * 0.004, -0.25, 0.3)
	var tired := weary(w) * 0.4
	if most >= 0.5: out.append({"kind": "hegemony", "odds": 0.1 + (most - 0.5) * 2.5 + tired, "why": "The %s hold %d%% of the land." % [top.name, most * 100]})
	if most < even * 1.4: out.append({"kind": "balance", "odds": 0.2 + tired + (trust - 0.4) * 1.2 + word, "why": "Nobody holds much more than anybody else."})
	if list.size() >= 3 and most >= even * 1.15: out.append({"kind": "league", "odds": 0.15 + tired + (most - even) * 1.2 + word, "why": "The others fear the %s more than each other." % top.name})
	if list.size() >= 3: for x in list: if w.share(x.id) < even * 0.55 and x.id != w.s.player_nation: out.append({"kind": "partition", "odds": 0.35 + tired * 0.6, "why": "The %s can no longer stop it." % x.name, "who": x.id})
	if best.t >= 0.6 and list.size() >= 2: out.append({"kind": "union", "odds": 0.1 + best.t * 0.5 + word, "why": "The %s and the %s have learned to keep their promises." % [best.a.name, best.b.name], "a": best.a.id, "b": best.b.id})
	if w.nation(w.s.player_nation).has("own") and w.share(w.s.player_nation) >= 0.06: out.append({"kind": "crown", "odds": 0.15 + w.share(w.s.player_nation) * 2.0 + tired * 0.6 + h.get("dread", 0.0) * 0.003, "why": "You hold %d%% of the land, and they have not been able to stop you." % (w.share(w.s.player_nation) * 100)}) # one town is a nuisance, not a crown
	for o in out: o.odds = clampf(o.odds, 0.05, 0.95)
	return out

static func settle(w: World, o: Dictionary, clauses: Array) -> void:
	w.s.erase("congress")
	var top := leader(w)
	match o.kind:
		"partition": Realms._fall(w, w.nation(o.who))
		"union":
			var keep: int = o.a if w.share(o.a) >= w.share(o.b) else o.b
			var join: int = o.b if keep == o.a else o.a
			for t in w.s.setts: if t.owner == join: w.set_owner(t.id, keep)
			for a in w.s.armies: if a.nation == join: a.nation = keep
			for c in w.s.caravans: if c.nation == join: c.nation = keep
			for p in w.s.posts: if p.owner == join: p.owner = keep
			w.nation(join)["fallen"] = w.s.hour
			if w.s.player_nation == join: w.s.player_nation = keep
		"crown": top = w.nation(w.s.player_nation)
	for a in Realms.living(w): for b in Realms.living(w): if a.id < b.id: # the guns fall silent everywhere at once
		Realms.sign_truce(w, a.id, b.id, 3650.0, "")
		w.s.truces[Realms.pair(a.id, b.id)] = INF
	for k in clauses:
		match k:
			"fort": for t in w.s.setts: if t.type > 0 and w.links[t.id].any(func(x): return w.s.setts[x].owner != t.owner): t.garrison *= 0.5
			"passage": for t in w.s.setts: t.trade = minf(t.trade + 0.4, 1.0)
			"grain": for t in w.s.setts: t.food = maxf(t.food, Logistics.STORAGE[t.type] * 0.5)
			"return":
				for t in w.s.setts: t.refugees = 0.0
				for h in w.s.hamlets: if h.empty > 0.0 and not h.has("village"): h.empty = 1.0
				for sid in w.s.get("folk", {}): for p in w.s.folk[sid].people: if p.state in ["taken", "jailed", "hurt"]: Folk.home(w, p, "with the peace")
			"hands": w.s["warrant"] = 100.0
	w.s["peace"] = {"kind": o.kind, "leader": top.id, "clauses": clauses, "h": w.s.hour, "map": w.s.setts.map(func(t): return t.owner)}
	w.s.winner = top.id
	w.log_event("end", "Peace. %s: %s" % [PEACES[o.kind].name, PEACES[o.kind].text], {"peace": o.kind})

static func dawn(w: World) -> void:
	if w.s.has("congress"):
		if w.s.hour < w.s.congress.h + ALONE * 24.0: return
		var list := possible(w, {}) # they settle it without you
		list.sort_custom(func(a, b): return a.odds > b.odds)
		if list.is_empty(): w.s.erase("congress")
		else: settle(w, list[0], ["passage"])
	elif ready(w) and w.s.hour > w.s.get("walked_out", -999.0) + 24.0 * 12.0:
		var seat: Array = w.s.setts.filter(func(t): return t.type == 2 and t.battle < 0 and not t.has("siege"))
		if seat.is_empty(): return
		var at: Dictionary = seat[w.rng.randi() % seat.size()]
		w.s["congress"] = {"h": w.s.hour, "sid": at.id}
		w.log_event("congress", "Every realm still standing has sent for its best chairs. A peace congress will sit in %s for %d days." % [at.name, int(ALONE)], {"sid": at.id})
