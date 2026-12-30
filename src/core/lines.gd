class_name Lines extends RefCounted
## What somebody says. Every line has a list of things that must be true: {"id", "say", "if": {fact: value}}. Of those that fit, the one that asked for the most is said,
## and nothing is said twice in a season. A value may be a word, a number, true or false, a list (any of these will do), or [">", 3] and ["<", 3].
## What has been said is kept in world.s.said = {id: hour}. A line can ask about another one: {"said": "that_id"}.
const REST := 24.0 * 24.0 # a season, in hours

static func fits(rule: Dictionary, facts: Dictionary) -> bool:
	for k in rule:
		var want: Variant = rule[k]
		var is_: Variant = facts.get(k)
		if want is Array:
			if want.size() == 2 and want[0] is String and want[0] in [">", "<"]:
				if is_ == null or (float(is_) <= float(want[1]) if want[0] == ">" else float(is_) >= float(want[1])): return false
			elif not want.any(func(x): return same(x, is_)): return false
		elif not same(want, is_): return false
	return true

static func same(a: Variant, b: Variant) -> bool: # JSON has only one sort of number, and an absent fact is the same as false
	if b == null: return a is bool and a == false
	if (a is float or a is int) and (b is float or b is int): return is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b

static func fresh(w: World, id: String, now: float) -> bool: return now >= w.s.get("said", {}).get(id, -INF) + REST

static func choose(w: World, list: Array, facts: Dictionary, r: RandomNumberGenerator = null) -> Dictionary: # {} when nobody has anything to say
	var best := []
	var most := -1
	for l in list:
		var rule: Dictionary = l.get("if", {})
		if rule.size() < most or not fresh(w, l.id, w.s.hour): continue
		if rule.has("said") and not w.s.get("said", {}).has(rule.said): continue
		var rest := rule.duplicate()
		rest.erase("said")
		if not fits(rest, facts): continue
		if rule.size() > most:
			most = rule.size()
			best = []
		best.append(l)
	if best.is_empty(): return {}
	return best[(r if r else w.rng).randi() % best.size()]

static func note(w: World, id: String) -> void: w.s.get_or_add("said", {})[id] = w.s.hour

## The line itself, filled in and remembered. "" when there is none, so whoever calls can say something plain.
static func say(w: World, set_: String, facts: Dictionary, names := {}, r: RandomNumberGenerator = null) -> String:
	var l := choose(w, Content.file("lines/" + set_), facts, r)
	if l.is_empty(): return ""
	note(w, l.id)
	return String(l.say).format(names)
