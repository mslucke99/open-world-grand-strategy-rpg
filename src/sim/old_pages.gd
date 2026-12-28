class_name OldPages extends RefCounted
## Pages somebody wrote so that they could find a thing again. They name a road, a direction and something that stands there, and nothing is
## marked on the map: hero.h.pages = [{seed, kind, pos, text, tier, from, to, wrong}].
const MOST := 3
const THINGS := {"circle": "a ring of standing stones", "tower": "a round tower with no roof", "barrows": "some old graves, like loaves", "bigcairn": "a tall cairn with a rag on a stick",
	"statue": "a stone figure with a sword", "stand": "a hunter's perch on legs", "cottage": "a cottage with trees growing in the kitchen", "wreck": "the ribs of a ship",
	"boardwalk": "planks that go out over the wet and stop", "wishtree": "a tree with ribbons in it", "fold": "a sheepfold"}
const WHERE := {"circle": "under the flat stone", "tower": "inside, where the stair was", "barrows": "between the second and the third", "bigcairn": "on the side away from the wind", "statue": "at its feet, where people do not look",
	"stand": "under the ladder", "cottage": "beneath the hearth", "wreck": "where the keel goes into the sand", "boardwalk": "at the last post", "wishtree": "between the roots", "fold": "by the gate"}
const OPENERS := ["I am writing this down because my memory is not what it was, and nor is the company.", "If you are reading this I am dead, or careless.", "To my sister, who always said I would hide it somewhere stupid.",
	"Burn this when you have learned it.", "For the children, when they are old enough not to tell anyone.", "The captain does not know. The captain is not to know."]
const CLOSERS := ["Do not go at noon. People look up at noon.", "Take a spade. I had to use a helmet.", "Leave a little. It is only manners.", "If it is gone, it was Osric.", "There is more of it than I could carry, which is how this began.", "I meant to come back. Everyone does."]
const HOARDS := ["a pay chest, with the pay in it", "a church's silver, wrapped in an altar cloth", "somebody's whole inheritance in a cooking pot", "a strongbox and the hand that was holding it", "nine rings on a string, and a list of names", "coins from three kingdoms, none of which exist"]

static func compass(v: Vector2) -> String: return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(v.angle() / (PI / 4.0)), 8)]

static func along(t: float) -> String:
	return "Before you have properly got going" if t < 0.2 else "About a quarter of the way along" if t < 0.32 else "A third of the way along, or a little more" if t < 0.43 else "Half way, near enough" if t < 0.57 else "Two thirds of the way along" if t < 0.7 else "Three quarters of the way along" if t < 0.8 else "When you can nearly smell their cooking"

## The way there in words. mark: one of Landmarks' marks; the road runs from setts[edge[0]] to setts[edge[1]].
static func describe(w: World, mark: Dictionary, kind: String, r: RandomNumberGenerator) -> Dictionary:
	var e: Array = w.s.edges[mark.edge]
	var back: bool = mark.t > 0.5 # start from the nearer end
	var a: Dictionary = w.s.setts[e[1] if back else e[0]]
	var b: Dictionary = w.s.setts[e[0] if back else e[1]]
	var t: float = 1.0 - mark.t if back else mark.t
	var ahead: Vector2 = Land.road_point(w.s.setts[e[0]].pos, w.s.setts[e[1]].pos, 0.88 if back else 0.12) - a.pos
	var going: Vector2 = -mark.dir if back else mark.dir
	var middle := Land.road_point(w.s.setts[e[0]].pos, w.s.setts[e[1]].pos, mark.t)
	var right: bool = going.cross(mark.pos - middle) > 0.0 # y runs south
	var words := "%s\n\nLeave %s by the road that goes out to the %s, towards %s. %s, look to your %s: %s, some %d paces off the road. Dig %s.\n\n%s" % [OPENERS[r.randi() % OPENERS.size()],
		a.name, compass(ahead), b.name, along(t), "right" if right else "left", THINGS[kind], roundi(mark.off / 5.0) * 5, WHERE[kind], CLOSERS[r.randi() % CLOSERS.size()]]
	return {"text": words, "from": a.id, "to": b.id}

## Somewhere within reach that can be told apart from everything else on its side of that road. marks: Landmarks.marks, kind_of: Landmarks.kind_of
static func choose(w: World, marks: Array, kind_of: Callable, near: Vector2, r: RandomNumberGenerator, not_: Array) -> Dictionary:
	var far := w.far(1500.0)
	var fit := marks.filter(func(m): return m.off > 10.0 and not m.seed in not_ and m.pos.distance_to(near) > 260.0 and m.pos.distance_to(near) < far)
	for i in 40:
		if fit.is_empty(): return {}
		var m: Dictionary = fit.pop_at(r.randi() % fit.size())
		var kind: String = kind_of.call(m)
		if kind == "" or not THINGS.has(kind): continue
		if marks.any(func(o): return not is_same(o, m) and o.edge == m.edge and o.side == m.side and o.off > 10.0 and absf(o.t - m.t) < 0.3 and kind_of.call(o) == kind): continue
		var e: Array = w.s.edges[m.edge]
		if w.s.edges.any(func(x): return not is_same(x, e) and _crosses(w, x, m.pos)): continue # another road goes through it
		return m
	return {}
static func _crosses(w: World, e: Array, p: Vector2) -> bool:
	var a: Vector2 = w.s.setts[e[0]].pos
	var b: Vector2 = w.s.setts[e[1]].pos
	if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) > 40.0 + a.distance_to(b) * 0.09: return false
	for i in 41: if Land.road_point(a, b, i / 40.0).distance_to(p) < 24.0 + a.distance_to(b) / 80.0: return true
	return false

# ---------------------------------------------------------------- boxes at the shelters
const REFILL := 120.0
const FINDS := ["nothing", "herbs", "coins", "grain", "potion", "news", "page", "herbs", "coins", "nothing", "page", "news"]
static func box(w: World, seed_: int) -> Dictionary: # what is in it today: {kind, thanks}
	var q: Dictionary = w.s.get("boxes", {}).get(seed_, {})
	if q.has("gave") and w.s.hour > q.gave + 60.0: return {"kind": "thanks", "gift": q.gift, "h": posmod(hash([seed_, q.gave]), 100000)}
	var n := int(w.s.hour / REFILL)
	if q.get("taken", -1) == n or q.has("gave"): return {"kind": "nothing", "h": 0}
	var h := posmod(hash([w.s.seed, seed_, n, "box"]), 100000)
	return {"kind": FINDS[h % FINDS.size()], "h": h}
static func own(w: World, seed_: int) -> Dictionary: return w.s.get_or_add("boxes", {}).get_or_add(seed_, {})
const THANKS := {
	"gold": ["\"Eight of us crossed on that. We are all over the river now.\"", "\"I bought bread. I have put back what was left, and this, which was my father's.\""],
	"grain": ["\"The children ate standing up. We did not know who to thank, so we have thanked the box.\"", "\"It got a mule and a grandmother as far as town. The mule sends this.\""],
	"herbs": ["\"The fever broke on the second night. I can walk. I have left you the use of my luck.\"", "\"It was my brother's leg. He still has it.\""]}
