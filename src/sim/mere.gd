class_name Mere extends RefCounted
## A field that somebody let the river into. It stays for three years. There are fish in it by the summer, and after a while somebody lives there.
## world.s.meres = [{id, pos, h, until, name, near}]
const ACROSS := 34.0         # metres from the middle to where it stops
const YEARS := 288.0         # days
const MOST := 6

static func make(w: World, pos: Vector2, near: String) -> Dictionary:
	var list: Array = w.s.get_or_add("meres", [])
	for m in list: if m.pos.distance_to(pos) < ACROSS * 2.0: # it is only deeper
		m.until = w.s.hour + YEARS * 24.0
		return m
	var m := {"id": w._id(), "pos": pos, "h": w.s.hour, "until": w.s.hour + YEARS * 24.0, "name": "%s Water" % near, "near": near}
	list.append(m)
	if list.size() > MOST: list.pop_front()
	return m
static func at(w: World, p: Vector2) -> Dictionary:
	for m in w.s.get("meres", []): if m.pos.distance_to(p) < ACROSS: return m
	return {}
static func days(w: World, m: Dictionary) -> float: return (w.s.hour - m.h) / 24.0
static func dawn(w: World) -> void:
	for m in w.s.get("meres", []).duplicate():
		if w.s.hour < m.until: continue
		w.s.meres.erase(m)
		w.log_event("mere", "%s has gone back into the ground. There is grass on it. Somebody has already argued about whose grass." % m.name, {"pos": m.pos})
