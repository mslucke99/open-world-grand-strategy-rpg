class_name Unsworn extends RefCounted
## Somebody whose name is on nobody's list. They are the guest of whoever holds the ground they stand on: doors open, shops sell, that side's gifts of the land are
## lent to them for as long as they stay, and no council listens to a word they say. hero.unsworn = true. Any town hall has a list, for when they think of somebody.
const DEEP := 60.0            # so far over the line before you count as being on the other side of it

static func now(h: Dictionary) -> bool: return h.get("unsworn", false)
static func begin(w: World, h: Dictionary) -> void:
	h["unsworn"] = true
	w.s.petitions = []

static func host(w: World, p: Vector2) -> int: # whose ground this is: nobody changes hosts for standing on a border
	var near := w.nearest_sett(p)
	if near.is_empty() or near.owner == w.s.player_nation: return w.s.player_nation
	var ours := w.nearest_sett(p, func(x): return x.owner == w.s.player_nation)
	return near.owner if ours.is_empty() or ours.pos.distance_to(p) - near.pos.distance_to(p) > w.far(DEEP) else w.s.player_nation

static func follow(w: World, h: Dictionary, p: Vector2) -> bool: # true when you have crossed into somebody else's country
	if not now(h) or Shore.here(w): return false
	var to := host(w, p)
	if to == w.s.player_nation: return false
	w.s.player_nation = to
	w.s.petitions = []
	w.s.version += 1
	return true
