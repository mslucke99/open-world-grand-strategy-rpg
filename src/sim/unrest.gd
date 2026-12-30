class_name Unrest extends RefCounted
## Towns that have had enough. Each settlement has mood (its Will); when that stays low, unrest grows in steps anybody can notice:
## 1 songs, 2 hidden weapons, 3 a murdered tax collector, 4 a banner. Its cause decides what the banner says.
const STEPS := ["quiet", "singing the wrong songs", "burying weapons under floors", "burying a tax collector", "in the streets"]
const LOW := 0.33

static func dawn(w: World) -> void:
	for t in w.s.setts:
		var fed: float = t.food / Logistics.STORAGE[t.type]
		var foreign: bool = t.owner != t.home and not w.nation(t.home).has("fallen")
		if not w.s.get("folk", {}).has(t.id): t["mood"] = clampf(lerpf(t.get("mood", 0.5), clampf(0.7 * fed + 0.3 - t.refugees * 0.004, 0.0, 1.0), 0.05), 0.0, 1.0)
		if foreign: t.mood = maxf(t.mood - 0.03 * (1.0 - clampf((w.s.hour - t.get("taken", 0.0)) / (24.0 * 60.0), 0.0, 1.0)), 0.0) # after two months they are used to it
		if t.battle >= 0 or t.has("siege"): continue
		var step: float = t.get("unrest", 0.0)
		if t.mood < LOW and t.garrison < w.full(t) * 0.75: step += 0.11 * (1.0 + (LOW - t.mood) * 2.0)
		else: step -= 0.09
		step = maxf(step, 0.0)
		if int(step) > int(t.get("unrest", 0.0)) and step < 4.0: w.log_event("unrest", "In %s they are %s." % [t.name, STEPS[int(step)]], {"sid": t.id, "to": t.owner})
		t["unrest"] = step
		if step >= 4.0:
			t.unrest = 0.0
			rise(w, t)

static func cause(w: World, t: Dictionary) -> String:
	if t.owner != t.home and not w.nation(t.home).has("fallen") and w.at_war(t.owner, t.home): return "restoration"
	if t.food < Logistics.STORAGE[t.type] * 0.3 or t.type == 0: return "bread"
	return "lord" if w.s.nations.size() < Realms.crowns(w) + 4 and w.share(t.owner) * Realms.crowns(w) > 0.7 else "bread"

static func rise(w: World, t: Dictionary) -> void:
	match cause(w, t):
		"restoration":
			var old: int = t.owner
			t.garrison = maxf(t.garrison * 0.3, 12.0) + 18.0 + 14.0 * t.type
			w.set_owner(t.id, t.home)
			t.mood = 0.7
			Court.recall(w, old, t.home, "%s rose for its old banner" % t.name, -0.06)
			w.log_event("capture", "%s has risen. The %s banner is back on the wall." % [t.name, w.nation(t.home).adj], {"sid": t.id, "from": old, "to": t.home})
		"bread":
			t.garrison *= 0.6
			t.food = maxf(t.food, Logistics.STORAGE[t.type] * 0.35) # the storehouse had more in it than they were told
			t.mood = 0.45
			w.log_event("unrest", "A bread rising in %s. The storehouse doors are off, and a third of the garrison went home with a sack." % t.name, {"sid": t.id, "to": t.owner})
		"lord":
			var led: Dictionary = Folk.town(w, t.id).people.filter(func(p): return p.state == "here" and p.age > 25).reduce(func(a, b): return a if a.regard > b.regard else b, {"regard": -999.0, "name": w.person(), "id": -1})
			var from: int = t.owner
			var land := [t.id]
			for n in w.links[t.id]: if land.size() < 4 and w.s.setts[n].owner == from and w.s.setts[n].type < 2 and w.s.setts[n].battle < 0 and w.s.setts[n].get("mood", 0.5) < 0.6: land.append(n)
			var id := Realms.found(w, "Free %s" % t.name, t.name, Color.from_hsv(fposmod(0.33 + w.s.nations.size() * 0.19, 1.0), 0.6, 0.75), land, led.name)
			Court.recall(w, from, id, "%s took a town out of their hands" % led.name, -0.2)
			w.log_event("war", "%s of %s has raised a banner of their own. %d places follow it." % [led.name, t.name, land.size()], {"between": [from, id], "sid": t.id})
			if led.id >= 0: led["leads"] = id
