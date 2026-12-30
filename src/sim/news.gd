class_name News extends RefCounted
## What has happened, and how far word of it has travelled. world.s.news is a list of {id, h, kind, text, pos, data}, newest first.
## How fast word travels is in post.gd, with everything else that rides.
const KEEP := 70


static func add(w: World, kind: String, text: String, pos: Vector2, data := {}) -> Dictionary:
	var q := {"id": w._id(), "h": w.s.hour, "kind": kind, "text": text, "pos": pos, "data": data, "told": false}
	w.s.get_or_add("news", []).push_front(q)
	if w.s.news.size() > KEEP: w.s.news.pop_back()
	return q

static func known(w: World, at: Vector2) -> Array: return w.s.get("news", []).filter(func(q): return w.s.hour >= Post.due(w, q.pos, at, q.h))
static func age(w: World, h: float) -> String:
	var d := int((w.s.hour - h) / 24.0)
	return "today" if d < 1 else "yesterday" if d == 1 else "%d days old" % d

## Who we believe holds a place. The truth is t.owner, and nobody at your fire may have heard it yet.
static func holder(w: World, t: Dictionary) -> int:
	var q: Dictionary = t.get("rumour", {})
	return q.owner if not q.is_empty() and w.s.hour < q.until else t.owner

static func fell(w: World, t: Dictionary, old: int, from: Vector2) -> void: # a place has changed hands; the map learns of it when the rider gets there
	if w.s.diff > 0: t["rumour"] = {"owner": holder(w, t) if t.has("rumour") and w.s.hour < t.rumour.until else old, "until": Post.due(w, t.pos, from)}

## Enemy hosts are drawn where they were last seen.
static func tick(w: World, player: Vector2) -> void:
	WatchReport.tick(w, player)
	for a in w.s.armies:
		if a.nation == w.s.player_nation or not a.known: continue
		var see: bool = w.s.diff == 0 or not a.has("spot") or player.distance_to(a.pos) < w.far(520.0)
		if not see: for t in w.s.setts: if t.owner == w.s.player_nation and t.pos.distance_to(a.pos) < w.far(430.0):
			see = true
			break
		if not see: see = w.s.armies.any(func(o): return o.nation == w.s.player_nation and o.pos.distance_to(a.pos) < w.far(430.0))
		if see: a["spot"] = {"pos": a.pos, "h": w.s.hour, "men": a.men}
		elif w.s.hour > a.spot.h + 96.0:
			a.known = false
			a.erase("spot")
static func spot(a: Dictionary) -> Dictionary: return a.get("spot", {"pos": a.pos, "h": -1.0, "men": a.men})
