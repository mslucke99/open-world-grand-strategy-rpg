class_name Locks extends RefCounted
## A lock is a row of pins. Each is cut in two at some height; lift it until the cut meets the line and let go. Only one binds at a time, and you find it by feel.
## This is the lock itself, with no screen and no hero in it: LockPick draws it and turns keys into lift(), move() and let_go().
## Lock: {grade, need: [how far each pin must be lifted], trap: [a cut that is not one, or -1], order: [which binds when], done: [bool], at: [height now],
## pin: under the pick, turn: how many are set, strain, width, hand, sees, wind, left}
const GRADES := [
	{"name": "a latch", "pins": 2, "width": 0.105, "speed": 0.55, "traps": 0, "wind": 0.0, "falls": false},
	{"name": "a warded lock", "pins": 3, "width": 0.078, "speed": 0.62, "traps": 0, "wind": 0.0, "falls": false},
	{"name": "a lever lock", "pins": 4, "width": 0.058, "speed": 0.70, "traps": 0, "wind": 0.0, "falls": true},
	{"name": "a guild lock", "pins": 5, "width": 0.046, "speed": 0.76, "traps": 2, "wind": 0.0, "falls": true},
	{"name": "clockwork", "pins": 6, "width": 0.038, "speed": 0.82, "traps": 3, "wind": 9.0, "falls": true}]
const TOP := 4
const PICKS := 3             # what anybody carries to begin with
const MOST := 12
const PICK_PRICE := 6
const SEES := 3              # rank in larceny from which the binding pin shows

## skill: {larceny, shadow}. Skill makes the line wider and the hand slower; it never opens anything by itself.
static func make(seed_: int, grade: int, skill := {}) -> Dictionary:
	var g: Dictionary = GRADES[clampi(grade, 0, TOP)]
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_, grade, "pins"])
	var n: int = g.pins
	var l := {"grade": clampi(grade, 0, TOP), "need": [], "trap": [], "order": [], "done": [], "at": [], "pin": 0, "turn": 0, "strain": 0.0, "slips": 0, "lifting": false}
	for i in n:
		l.need.append(r.randf_range(0.42, 0.88))
		l.trap.append(-1.0)
		l.done.append(false)
		l.at.append(0.0)
		l.order.insert(r.randi() % (i + 1), i)
	for k in g.traps: # on the pins that bind last, where it hurts
		var i: int = l.order[n - 1 - k]
		l.trap[i] = l.need[i] - r.randf_range(0.17, 0.26)
	var much := float(skill.get("larceny", 0))
	l["width"] = g.width * (1.0 + 0.055 * much + 0.004 * skill.get("shadow", 0))
	l["hand"] = g.speed / (1.0 + 0.035 * much)
	l["sees"] = much >= SEES
	l["wind"] = g.wind * (1.0 + 0.08 * much)
	l["left"] = l.wind
	return l

static func binding(l: Dictionary) -> int: return l.order[l.turn] if l.turn < l.order.size() else -1
static func open(l: Dictionary) -> bool: return l.turn >= l.order.size()
static func move(l: Dictionary, by: int) -> void:
	if l.lifting: return
	l.pin = posmod(l.pin + by, l.need.size())

## Every frame. Returns "" or what has just happened: "broke" (the pick), "wound" (clockwork took a pin back).
static func tick(l: Dictionary, dt: float, lifting: bool) -> String:
	var i: int = l.pin
	var stiff: bool = i == binding(l)
	if lifting and not l.done[i]:
		l.lifting = true
		var past: float = l.at[i] - (l.need[i] + l.width)
		l.at[i] = minf(l.at[i] + dt * l.hand * (0.62 if stiff else 1.25), 1.0)
		if stiff and past > 0.0: # it is up against the case, and so is the pick
			l.strain += dt * (1.1 + past * 5.0)
			if l.strain >= 1.0:
				l.strain = 0.0
				l.at[i] = 0.0
				l.lifting = false
				return "broke"
	for k in l.need.size(): if not l.done[k] and not (k == i and l.lifting) and not _caught(l, k): l.at[k] = maxf(l.at[k] - dt * 3.2, 0.0)
	if not l.lifting: l.strain = maxf(l.strain - dt * 0.12, 0.0)
	if l.wind > 0.0 and l.turn > 0 and not open(l):
		l.left -= dt
		if l.left <= 0.0:
			l.left = l.wind
			_drop(l)
			return "wound"
	return ""
static func _caught(l: Dictionary, k: int) -> bool: # held up by a cut that is not one
	return k == binding(l) and l.trap[k] >= 0.0 and absf(l.at[k] - l.trap[k]) < 0.0001
static func _drop(l: Dictionary) -> void: # the last one set falls out again
	l.turn -= 1
	l.done[l.order[l.turn]] = false

## The pick comes down. "loose" (that one was not binding), "short", "false" (it clicked, and is wrong), "set", "open", "slip" (too far: and the last one falls).
static func let_go(l: Dictionary) -> String:
	if not l.lifting: return ""
	l.lifting = false
	var i: int = l.pin
	if i != binding(l): return "loose"
	var off: float = l.at[i] - l.need[i]
	if absf(off) <= l.width:
		l.at[i] = l.need[i]
		l.done[i] = true
		l.turn += 1
		l.left = l.wind
		return "open" if open(l) else "set"
	if off > 0.0:
		l.slips += 1
		l.strain = minf(l.strain + 0.22, 0.98)
		if GRADES[l.grade].falls and l.turn > 0: _drop(l)
		return "slip"
	if l.trap[i] >= 0.0 and absf(l.at[i] - l.trap[i]) <= l.width:
		l.at[i] = l.trap[i]
		return "false"
	return "short"
const NOISE := {"loose": 0.05, "short": 0.05, "false": 0.12, "set": 0.12, "open": 0.25, "slip": 0.55, "broke": 0.9, "wound": 0.2}

## For anybody who would rather let their hands do it: one roll, and slower.
static func odds(base: float, grade: int) -> float: return clampf(base + 0.24 - 0.15 * grade, 0.03, 0.97)
static func force_odds(might: float, grade: int) -> float: return clampf(0.62 + 0.035 * might - 0.19 * grade, 0.02, 0.95) # a shoulder and a crowbar
static func minutes(grade: int) -> float: return 5.0 + 5.0 * grade
static func title(grade: int) -> String: return GRADES[clampi(grade, 0, TOP)].name
static func carried(h: Dictionary) -> int: return h.get("picks", PICKS)
