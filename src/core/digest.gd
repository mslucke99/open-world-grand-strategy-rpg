class_name Digest extends RefCounted
## What is worth interrupting you for. The war goes on everywhere at once, and most of it is somebody else's morning: that goes into the journal, and into
## one line at the start of the next day. What happens near you, to a city of yours or to something you are busy with is said at once.
const ROUTINE := ["capture", "battle", "fray", "siege", "held", "field", "front", "reinforce", "convoy", "convoy_lost", "delivery", "prize", "logistics", "siege_news"]
const NEAR := 900.0
var took := []
var lost := []
var others := 0
var wagons := 0

static func yours(w: World, h: Dictionary) -> Array: # places you have something to do with just now
	var out := [Keys.mine(w).get("sid", -1), Menace.now(w).get("sid", -1), Campaign.now(w).get("sid", -1), Campaign.now(w).get("next", -1)]
	for c in h.get("contracts", []): for k in ["sid", "dest", "seat"]: if c.has(k): out.append(c[k])
	for t in Founding.made(w): out.append(t.id) # whoever founded a place wants to know
	return out.filter(func(x): return x >= 0)

static func matters(w: World, h: Dictionary, here: Vector2, kind: String, data: Dictionary) -> bool:
	if not kind in ROUTINE: return true
	var me: int = w.s.player_nation
	var sid: int = data.get("sid", -1)
	if sid >= 0:
		var t: Dictionary = w.s.setts[sid]
		if sid in yours(w, h) or t.pos.distance_to(here) < w.far(NEAR): return true
		if t.type > 0 and (kind in ["siege", "held"] and t.owner == me or kind == "capture" and me in [data.get("from", -1), data.get("to", -1)]): return true
	elif data.has("battle"):
		var b := w.battle(data.battle)
		return not b.is_empty() and b.has("pos") and b.pos.distance_to(here) < w.far(NEAR)
	return false

func note(w: World, kind: String, data: Dictionary) -> void: # kept for the morning
	if kind == "capture" and data.has("sid"):
		var nm: String = w.s.setts[data.sid].name
		if data.get("to", -1) == w.s.player_nation: took.append(nm)
		elif data.get("from", -1) == w.s.player_nation: lost.append(nm)
		else: others += 1
	elif kind == "convoy_lost" and data.get("to", -1) == w.s.player_nation: wagons += 1

func morning() -> String: # and forget it
	var out := []
	if not took.is_empty(): out.append("we took %s" % _names(took))
	if not lost.is_empty(): out.append("we lost %s" % _names(lost))
	if others > (0 if not out.is_empty() else 2): out.append("%d %s changed hands between the others" % [others, "place" if others == 1 else "places"])
	if wagons > 0: out.append("%d of our wagon trains did not arrive" % wagons)
	took = []
	lost = []
	others = 0
	wagons = 0
	return "Word from elsewhere: %s  [J]" % "; ".join(out) if not out.is_empty() else ""
static func _names(list: Array) -> String:
	return " and ".join(list) if list.size() < 3 else "%s, %s and %d more" % [list[0], list[1], list.size() - 2]
