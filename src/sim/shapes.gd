class_name Shapes extends RefCounted
## Stories that the war writes. The country makes situations faster than anybody could make them up, so what is written down is only the shape of one, and here is what to look for.
## When it is there, the question goes to the nearest place that is quiet enough to ask it in. They are kept with the others, in content/between/shape_*.json and world.s.between.
const ALL := ["late", "wrong", "keys", "kind", "debt", "chair", "bread", "brothers", "road", "nails", "witness", "stayed"]
const AT_ONCE := 2
const REST := 5.0        # days between one and the next
const AGAIN := 60.0      # days before the same shape is seen twice

static func dawn(w: World) -> void:
	if Shore.here(w) or w.s.hour < 24.0 * 4.0: return
	var all: Dictionary = Between.settle(w)
	if ALL.filter(func(k): return all.get("shape_" + k, {}).get("state", "done") != "done").size() >= AT_ONCE: return
	if w.s.hour < w.s.get("shape_next", 0.0): return
	var day := int(w.s.hour / 24.0)
	for i in ALL.size(): # whichever has waited longest is looked for first
		var k: String = ALL[(i * 5 + day) % ALL.size()]
		var id := "shape_" + k
		if all.has(id) and w.s.hour < all[id].h + AGAIN * 24.0: continue
		var got := seen(w, k)
		if got.is_empty(): continue
		cast(w, k, got)
		w.s["shape_next"] = w.s.hour + REST * 24.0
		return
static func cast(w: World, k: String, got: Dictionary) -> void:
	var r := {"sid": got.sid, "state": "quiet", "step": 0, "next": 0.0, "h": w.s.hour, "notes": [], "called": got.called}
	if got.has("other"): r["other"] = got.other
	if got.has("pos"): r["pos"] = got.pos
	w.s.between["shape_" + k] = r

static func _quiet(w: World, p: Vector2, not_: Array = [], types: Array = [0, 1, 2]) -> Dictionary: # the nearest place with time to talk, where nothing else is going on
	return w.nearest_sett(p, func(t): return t.type in types and not t.id in not_ and Between.calm(t) and not w.s.between.values().any(func(r): return r.sid == t.id and r.state == "asked"))
static func _hosts(w: World) -> Array: return w.s.armies.filter(func(a): return not a.get("patrol", false) and a.has("captain") and a.men > 80.0)
static func _pick(w: World, some: Array, k: String) -> Dictionary: return {} if some.is_empty() else some[absi(hash([w.s.seed, k, int(w.s.hour / 24.0)])) % some.size()]

static func seen(w: World, k: String) -> Dictionary: # {sid, called, other, pos}, or nothing of that kind just now
	match k:
		"late": # a place that has just fallen, and somebody in the next one with a letter for it
			var t := _pick(w, w.s.setts.filter(func(t): return t.has("taken") and w.s.hour - t.taken < 24.0 * 6.0 and t.owner != t.home), k)
			if t.is_empty(): return {}
			var q := _quiet(w, t.pos, [t.id])
			return {"sid": q.id, "other": t.id, "called": {"town": t.name, "taker": w.nation(t.owner).adj, "lost": w.nation(t.home).adj}} if not q.is_empty() else {}
		"wrong": # a commander whose nature does not suit what they have been told to do
			var a := _pick(w, _hosts(w).filter(func(a): return a.order in ["attack", "defend"] and Comrades.temper(a.captain) != "" and (a.order == "attack") == (absi(hash(a.captain.name)) % 2 == 0) and a.captain.wins == 0), k)
			if a.is_empty(): return {}
			var q := _quiet(w, a.pos)
			return {"sid": q.id, "called": {"captain": a.captain.name, "host": a.name, "realm": w.nation(a.nation).adj}} if not q.is_empty() else {}
		"keys": # two who keep one lock between them, and whose people have fallen out
			for id in w.s.get("splits", {}):
				if not Powers.arguing(w, id): continue
				var q := _quiet(w, w.s.setts[w.s.splits[id].sid].pos, [], [1, 2])
				if not q.is_empty(): return {"sid": q.id, "called": {"order": String(Brotherhoods.LIST[id].name).replace("The ", "the ")}}
			return {}
		"kind": # a garrison that has been decent, and its enemies coming to rescue everybody from it
			for a in _hosts(w):
				if a.target < 0 or a.order != "attack": continue
				var t: Dictionary = w.s.setts[a.target]
				if t.home == a.nation and t.owner != t.home and Between.calm(t) and w.s.hour - t.get("taken", 0.0) > 24.0 * 5.0:
					return {"sid": t.id, "called": {"holder_adj": w.nation(t.owner).adj, "ours": w.nation(t.home).adj, "days": Story.spell(maxi(int((w.s.hour - t.get("taken", 0.0)) / 24.0), 5))}}
			return {}
		"debt": # a commander who once let somebody go
			var a := _pick(w, _hosts(w).filter(func(a): return a.captain.get("deeds", []).any(func(d): return not d.get("hard", true))), k)
			if a.is_empty(): return {}
			var d: Dictionary = a.captain.deeds.filter(func(d): return not d.get("hard", true)).back()
			var q := _quiet(w, a.pos)
			return {"sid": q.id, "called": {"captain": a.captain.name, "where": d.place, "host": a.name, "realm": w.nation(a.nation).adj}} if not q.is_empty() else {}
		"chair": # somewhere that has changed hands, and nobody has thought about the paperwork
			var t := _pick(w, w.s.setts.filter(func(t): return t.has("taken") and w.s.hour - t.taken > 24.0 * 4.0 and w.s.hour - t.taken < 24.0 * 24.0 and t.type > 0 and Between.calm(t)), k)
			return {"sid": t.id, "called": {"holder_adj": w.nation(t.owner).adj}} if not t.is_empty() else {}
		"bread": # stores that do not add up
			var t := _pick(w, w.s.setts.filter(func(t): return t.type > 0 and Between.calm(t) and t.food < Logistics.STORAGE[t.type] * 0.4), k)
			return {"sid": t.id, "called": {"left": str(maxi(int(t.food * 0.6), 11))}} if not t.is_empty() else {}
		"brothers": # two hosts that will meet, and are near enough to see each other's fires
			var some := _hosts(w)
			for a in some:
				for b in some:
					if a.id >= b.id or not w.at_war(a.nation, b.nation) or a.pos.distance_to(b.pos) > w.far(620.0): continue
					var q := _quiet(w, (a.pos + b.pos) * 0.5)
					if not q.is_empty() and q.pos.distance_to(a.pos) < w.far(900.0): return {"sid": q.id, "called": {"host": a.name, "host2": b.name, "realm": w.nation(a.nation).adj, "realm2": w.nation(b.nation).adj}}
			return {}
		"road": # people whose village is behind the enemy's lines
			var a := _pick(w, _hosts(w).filter(func(a): return Country.season(w) in [1, 2] and w.at_war(Comrades.home(w, a.captain).owner, a.nation)), k) # when there is something to cut
			if a.is_empty(): return {}
			var q := _quiet(w, a.pos)
			return {"sid": q.id, "called": {"village": Comrades.home(w, a.captain).name, "host": a.name, "realm": w.nation(a.nation).adj, "captain": a.captain.name}} if not q.is_empty() else {}
		"nails": # three hosts in one county, and one blacksmith
			for c in w.s.counties:
				var n := _hosts(w).filter(func(a): return w.nearest_sett(a.pos).county == c.id).size()
				if n < 3: continue
				var q := _quiet(w, w.s.setts[c.seat].pos)
				if not q.is_empty(): return {"sid": q.id, "called": {"hosts": Story.spell(n)}}
			return {}
		"witness": # something that you did, and that two people saw
			var some: Array = w.s.get("turns", []).filter(func(q): return w.s.hour - q.h < 24.0 * 14.0 and q.a >= 0 and q.a < w.s.setts.size())
			if some.is_empty(): return {}
			var q := _quiet(w, w.s.setts[some[-1].a].pos)
			return {"sid": q.id, "called": {"there": w.s.setts[some[-1].a].name}} if not q.is_empty() else {}
		"stayed": # a place that everybody has left
			var h := _pick(w, w.s.hamlets.filter(func(h): return h.empty > 0.0 and not h.has("village")), k)
			if h.is_empty(): return {}
			var q := _quiet(w, h.pos)
			return {"sid": q.id, "pos": h.pos, "called": {"hamlet": h.name}} if not q.is_empty() else {}
	return {}
