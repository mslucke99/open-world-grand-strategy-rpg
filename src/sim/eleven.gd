class_name Eleven extends RefCounted
## Ten people were tired enough that the land learned from them. You have been telling it things too. In the last year one small hearth gives you something back: a third for
## the hand, a third for the hearth, a third for the chair, made of the three things that you told it about most often. The words are in content/eleven.json.
## hero.told_it = {kind: times}; world.s.eleven = {hamlet, name, kinds: [3], h}
const FROM := 192.0          # days. It takes two years to get a word in
const ENOUGH := 9            # nights

static func words() -> Dictionary: return Content.file("eleven")
static func kind(k: String) -> String: return k if words().of.has(k) else "road"
static func told(h: Dictionary, k: String) -> void:
	var n: Dictionary = tally(h)
	n[kind(k)] = n.get(kind(k), 0) + 1
static func tally(h: Dictionary) -> Dictionary: # and what an older game remembers of it
	if not h.has("told_it"):
		h["told_it"] = {}
		for d in h.get("deeds", []): if d.told: h.told_it[kind(d.kind)] = h.told_it.get(kind(d.kind), 0) + 1
	return h.told_it
static func most(h: Dictionary) -> Array: # three, the commonest first. Boots and supper count, but only when there was nothing else
	var n := tally(h)
	var all := n.keys()
	var weight := func(k: String) -> float: return n[k] * (0.6 if k == "road" else 1.0)
	all.sort() # so that two of the same always come out the same way round
	all.sort_custom(func(a, b): return weight.call(a) > weight.call(b))
	return all.slice(0, 3)
static func ready(w: World, h: Dictionary) -> bool:
	if Shore.here(w) or w.s.has("eleven") or Story.now(w) < FROM: return false
	var n := tally(h)
	return n.size() >= 3 and n.values().reduce(func(a, b): return a + b, 0) >= ENOUGH
static func hearth(w: World, p: Vector2) -> Dictionary: # the smallest one within a walk
	var near: Array = w.s.get("hamlets", []).filter(func(x): return x.empty <= 0.0 and x.pos.distance_to(p) < w.far(900.0))
	near.sort_custom(func(a, b): return a.houses < b.houses or a.houses == b.houses and a.id < b.id)
	return near[0] if not near.is_empty() else {}

static func give(w: World, h: Dictionary, p: Vector2) -> bool:
	if not ready(w, h): return false
	var x := hearth(w, p)
	if x.is_empty(): return false
	w.s["eleven"] = {"hamlet": x.id, "name": x.name, "county": x.county, "kinds": most(h), "h": w.s.hour}
	x["eleven"] = true
	x.right = maxf(x.right, Hamlets.HOME + 10.0)
	w.log_event("story", String(words().news).format({"hamlet": x.name}), {"hamlet": x.id})
	return true
static func about(w: World) -> Array: return w.s.eleven.kinds.map(func(k): return words().of[k].about) if w.s.has("eleven") else []
static func lines(w: World) -> Array: # [["The hand", "you do not lose..."], ...]
	if not w.s.has("eleven"): return []
	var part := ["hand", "hearth", "chair"]
	return range(3).map(func(i): return [words().parts[i], words().of[w.s.eleven.kinds[i]][part[i]][0]])
static func text(w: World) -> String:
	var a := about(w)
	var x: Dictionary = words()
	return "[i]%s[/i]\n\n%s\n\n%s\n\n%s" % [String(x.told).format({"a": a[0], "b": a[1], "c": a[2]}), String(x.what).format({"hamlet": w.s.eleven.name}),
		"\n\n".join(lines(w).map(func(l): return "[b]%s:[/b] %s." % l)), x.end]

# ---------------------------------------------------------------- what it does
static func mods(w: World) -> Dictionary: # the hand. It is yours, wherever you are
	var home := Shore.home(w)
	return words().of[home.eleven.kinds[0]].hand[1] if home.has("eleven") else {}
static func alive(w: World) -> Dictionary: # a hearth that nobody is sitting at does nothing for anybody
	if not w.s.has("eleven"): return {}
	var x: Dictionary = w.s.hamlets[w.s.eleven.hamlet] if w.s.eleven.hamlet < w.s.get("hamlets", []).size() else {}
	return x if not x.is_empty() and x.empty <= 0.0 else {}
static func near(w: World, what: String, p: Vector2) -> bool: # the hearth: for anybody at all, whatever coat they have on
	if not w.s.has("eleven") or words().of[w.s.eleven.kinds[1]].hearth[1] != what: return false
	var x := alive(w)
	return not x.is_empty() and x.pos.distance_to(p) < w.far(1100.0)
static func chair(w: World, nat: int, what: String) -> bool: # the chair: for whichever realm the hearth is in, today
	if not w.s.has("eleven") or words().of[w.s.eleven.kinds[2]].chair[1] != what: return false
	var x := alive(w)
	return not x.is_empty() and Hamlets.holder(w, x) == nat
static func dawn(w: World) -> void:
	if not w.s.has("eleven"): return
	var x := alive(w)
	if x.is_empty(): return
	var days: float = (w.s.hour - w.s.eleven.h) / 24.0
	if words().of[w.s.eleven.kinds[1]].hearth[1] == "sleep": Sleep.stir(w, x.county, 0.02)
	if words().of[w.s.eleven.kinds[1]].hearth[1] == "roof" and x.houses < Hamlets.MOST and int(days) % 8 == 7: Hamlets.build(w, x)
	if words().of[w.s.eleven.kinds[1]].hearth[1] == "bread": x.stores = maxf(x.stores, 40.0)
	if int(days) == 6 and not w.s.eleven.has("later"):
		w.s.eleven["later"] = true
		w.log_event("story", String(words().later).format({"hamlet": x.name}), {"hamlet": x.id})
