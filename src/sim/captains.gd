class_name Captains extends RefCounted
## The named commanders of both nations. They win names for themselves in battles nobody watched, take the field in
## the ones you fight, and remember what you did to them. Plain data on each army: army.captain.
const MAX_RANK := 6
const RANKS := ["", "Captain", "Veteran captain", "Knight-captain", "Lord-captain", "Warlord", "Legend"]

static func make(w: World, nat: int, rank := 0) -> Dictionary:
	var themes: Dictionary = {}
	for t in w.s.setts: if t.owner == nat: themes[t.theme] = themes.get(t.theme, 0) + World.weight(t)
	var total := 0
	for k in themes: total += themes[k]
	var roll := w.rng.randi() % maxi(total, 1)
	var pick := "command"
	for k in themes:
		roll -= themes[k]
		if roll < 0:
			pick = k
			break
	return {"name": w.person(), "nation": nat, "theme": pick, "rank": rank if rank > 0 else w.rng.randi_range(1, 3), "epithet": "", "wins": 0, "grudge": 0, "debt": false, "met": false, "until": 0.0}

static func title(c: Dictionary) -> String: return c.name + (", " + c.epithet if c.epithet != "" else "")

static func give(w: World, a: Dictionary, c: Dictionary) -> void:
	a["captain"] = c
	a["commander"] = c.name

## How much good leadership is worth to a side when nobody is watching.
static func worth(w: World, ids: Array) -> float:
	var best := 0
	for id in ids:
		var c: Dictionary = w.army(id).get("captain", {})
		if not c.is_empty() and c.until <= w.s.hour: best = maxi(best, c.rank)
	return 1.0 + 0.025 * best

static func fit(w: World, a: Dictionary) -> bool:
	var c: Dictionary = a.get("captain", {})
	return not c.is_empty() and c.until <= w.s.hour

static func won(w: World, a: Dictionary, place: Dictionary, attacking: bool) -> void:
	var c: Dictionary = a.get("captain", {})
	if c.is_empty(): return
	c.wins += 1
	if c.wins % 3 == 0 and c.rank < MAX_RANK: c.rank += 1
	if not place.is_empty() and place.type > 0 and (c.epithet == "" or place.type == 2) and not c.epithet.begins_with("Bane"):
		c.epithet = ("Breaker of %s" if attacking else "Shield of %s") % place.name

static func beat_player(w: World, c: Dictionary, hero_name: String) -> void:
	c.met = true
	c.rank = mini(c.rank + 1, MAX_RANK)
	c.epithet = "Bane of " + hero_name
	w.log_event("captain", "%s boasts of striking down %s." % [c.name, hero_name], {"nation": c.nation})

## The captain is out of the war for now, and a lieutenant takes over the host.
static func taken(w: World, a: Dictionary) -> Dictionary:
	var c: Dictionary = a.captain
	give(w, a, make(w, a.nation, 1))
	c.met = true
	return c

static func send_home(w: World, c: Dictionary, days: float) -> void:
	c["back"] = w.s.hour + days * 24.0
	w.s.exiles.append(c)

static func tick(w: World) -> void: # freed and escaped captains take a command again
	for c in w.s.exiles.duplicate():
		if c.back > w.s.hour: continue
		var hosts: Array = w.s.armies.filter(func(a): return a.nation == c.nation and a.state != "fight" and a.captain.epithet == "")
		if hosts.is_empty(): continue
		hosts.sort_custom(func(a, b): return a.captain.rank < b.captain.rank)
		w.s.exiles.erase(c)
		c.until = 0.0
		give(w, hosts[0], c)
		w.log_event("captain", "%s is back in command of the %s%s." % [title(c), hosts[0].name, ", and has not forgotten you" if c.grudge > 0 else ""], {"nation": c.nation})
