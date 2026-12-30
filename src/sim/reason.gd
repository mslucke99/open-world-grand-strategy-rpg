class_name Reason extends RefCounted
## Why a battle is happening, in one sentence, and somebody always says it out loud. It is read off the war as it is; nothing here makes anything happen.
## battle.why = {kind, place, foe_place, men, captain}. Two of the ten sound the same from both sides.
static func of(w: World, b: Dictionary) -> Dictionary:
	if b.has("why"): return b.why
	var hosts: Array = b.armies.map(func(id): return w.army(id)).filter(func(a): return not a.is_empty())
	var foes: Array = b.defenders.map(func(id): return w.army(id)).filter(func(a): return not a.is_empty())
	var near: Dictionary = w.nearest_sett(b.pos) if b.sid < 0 else w.s.setts[b.sid]
	var fit := {}
	if b.has("relief"): fit["promise"] = 9.0
	if b.get("clash", false): fit["mistake"] = 5.0 if w.logistics.weather() == 2 or not World.daylight(w.s.hour) else 1.2
	for a in hosts + foes:
		if a.supply < 34.0: fit["bread"] = fit.get("bread", 0.0) + 3.0
		if Morale.heart(a) < 0.4: fit["pay"] = fit.get("pay", 0.0) + 2.4
		if a.state == "retreat" or a.get("resume", [""])[0] == "retreat": fit["home"] = 4.0
		if a.has("captain") and (a.captain.get("grudge", 0) > 0 or Comrades.temper(a.captain) == "proud"): fit["pride"] = 1.4
	for a in hosts: # a good part of them has its own roofs on the wrong side of this
		var lost := 0.0
		for c in a.get("companies", []): if Companies.mood(w, a, c) == "taken": lost += c.n
		if lost > a.men * 0.3: fit["home"] = 2.5
	for g in w.s.get("graves", []): if g.pos.distance_to(b.pos) < w.far(500.0) and g.n > 150.0: fit["funeral"] = 1.6
	if b.sid >= 0:
		if near.type == 2: fit["hearth"] = 2.0
		if near.food > 40.0: fit["bread"] = fit.get("bread", 0.0) + 1.6
	if Country.season(w) == 2 and fmod(Country.day(w), 24.0) > 15.0 or Country.season(w) == 3: fit["weather"] = 1.5
	fit["road"] = 1.3
	var best := "road"
	for k in fit: # near enough to even, it is whichever people there have settled on
		if fit[k] * (0.7 + 0.6 * (posmod(hash([w.s.seed, b.id, k]), 100) / 100.0)) > fit[best] * (0.7 + 0.6 * (posmod(hash([w.s.seed, b.id, best]), 100) / 100.0)): best = k
	var ours := w.nearest_sett(b.pos, func(t): return t.owner == b.atk)
	var theirs := w.nearest_sett(b.pos, func(t): return t.owner == b.def)
	var men := 0.0
	for a in hosts: men += a.men
	b["why"] = {"kind": best, "place": (w.s.setts[b.relief] if b.has("relief") else ours if not ours.is_empty() else near).name, "foe_place": (theirs if not theirs.is_empty() else near).name, "men": maxi(int(men / 100.0) * 100, 100), "captain": hosts[0].commander if not hosts.is_empty() else "the captain"}
	return b.why

## What it sounds like. `side` is who is speaking: 0 those who came, 1 those they came to.
static func says(w: World, b: Dictionary, side: int, across := false) -> String:
	var q := of(w, b)
	var list: Array = Content.file("battles").why[q.kind]["theirs" if across else "ours"]
	var names: Dictionary = q.duplicate()
	if side == 1: # it is the other way about for them
		names.place = q.foe_place
		names.foe_place = q.place
	return String(list[posmod(hash([w.s.seed, b.id, side]), list.size())]).format(names)
