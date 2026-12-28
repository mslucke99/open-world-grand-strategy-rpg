class_name StreetWar extends RefCounted
## A storm that is over the wall is not over. While the hosts push for the square, every quarter of the place is somebody's: guards hold them against you when
## you attack, and parties with torches go into them when you defend. A quarter that knows you has fewer guards in it, and one that promised you something has none.
## battle.wards = {use: {by: 0 the attackers or 1 the defenders, you: you had a hand in it, burnt: it burned}}, from the moment the gate falls.
const FROM := 2              # the position after the gate
const WORTH := 0.25          # what of the defenders' hold on the square goes with all the quarters
const CUT := 0.03            # of the men they began with, cut off in each quarter that turns

static func on(w: World, b: Dictionary) -> bool: return w.staged(b) and w.s.setts[b.sid].type > 0 and b.get("phase", 0) >= FROM
static func lay(w: World, b: Dictionary, uses: Array) -> Dictionary:
	if b.has("wards"): return b.wards
	var with: Array = Seats.with_us(w.s.setts[b.sid]) if b.atk == w.s.player_nation else []
	b["wards"] = {}
	for use in uses: b.wards[use] = {"by": 0 if use in with else 1, "you": use in with, "burnt": false}
	return b.wards
static func lost(b: Dictionary) -> int: return b.get("wards", {}).values().filter(func(q): return q.by == 0).size()
static func worth(b: Dictionary) -> float: return 1.0 - WORTH * lost(b) / maxf(b.get("wards", {}).size(), 1.0)
static func guards(w: World, b: Dictionary, use: String) -> int:
	var t: Dictionary = w.s.setts[b.sid]
	var like: float = Quarters.rec(t, use).like if b.atk == w.s.player_nation else 0.0
	return maxi(3 + t.type - (2 if like >= Quarters.KNOWN else 1 if like >= Quarters.KNOWN * 0.5 else 0), 2)

static func turn(b: Dictionary, use: String, to: int, you: bool, burnt := false) -> void:
	var q: Dictionary = b.wards[use]
	if q.by == to: return
	q.by = to
	q.you = you
	q.burnt = q.burnt or burnt
	if to == 0: b.def_men = maxf(b.def_men - b.def0 * CUT, 0.0)

## What is left of it in the morning, after end_battle. me: 0 if you came over the wall, 1 if you stood on it. Returns {saved: [use], lost: [use]}.
static func after(w: World, b: Dictionary, atk_won: bool, me: int) -> Dictionary:
	var out := {"saved": [], "lost": []}
	var t: Dictionary = w.s.setts[b.sid]
	var mood := 0.0
	for use in b.get("wards", {}):
		var q: Dictionary = b.wards[use]
		if me == 0 and atk_won: # whoever got there first decided what the soldiers did there
			(out.saved if q.by == 0 else out.lost).append(use)
			Quarters.like(w, b.sid, use, 18.0 if q.by == 0 else -6.0)
			mood += 0.05 if q.by == 0 else -0.04
			if q.by == 0: t.food = minf(t.food + Logistics.STORAGE[t.type] * 0.04, Logistics.STORAGE[t.type])
		elif me == 1:
			if q.by == 1 and q.you:
				out.saved.append(use)
				Quarters.like(w, b.sid, use, 10.0 if atk_won else 24.0) # they remember, whoever's flag it is
				mood += 0.0 if atk_won else 0.04
			elif q.by == 0 or q.burnt:
				out.lost.append(use)
				mood -= 0.05
	t["mood"] = clampf(t.get("mood", 0.5) + mood, 0.0, 1.0)
	return out
