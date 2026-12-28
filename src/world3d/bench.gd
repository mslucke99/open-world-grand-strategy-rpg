class_name Bench extends RefCounted
## The chair in front of the hall of the city whose keys you hold, and the people waiting to be heard. What is said there is in Keys.
const OWNER := -7500000
var f: Node3D
var cw: CityWork
var town: Town
var at := Vector2.INF
var line := []               # those who are waiting
var _node: Node3D
var _t := 0.0
func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func on() -> bool: return is_instance_valid(town) and town == cw.town and Keys.holds(f.world, town.t.id) and town.t.owner == G.nation()
func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	if cw.town != town or not on():
		_clear()
		town = cw.town
	if not on(): return
	if not is_instance_valid(_node): _build()
	var want: int = Keys.mine(f.world).waiting.size() if World.daylight(f.world.s.hour) else 0
	line = line.filter(func(a): return is_instance_valid(a) and not a.dead)
	while line.size() > want: f.remove(line.pop_front())
	var d := town.plan.hall_dir()
	while line.size() < want:
		var i := line.size()
		var a := cw._somebody(cw._open(at + d * (2.6 + i * 1.5) + d.orthogonal() * (0.5 if i % 2 else -0.4)), 1301 + i * 7 + town.t.id, Color.from_hsv(fposmod(0.07 + i * 0.23, 1.0), 0.32, 0.45), 1.0 - 0.03 * i, false)
		a.title = "Somebody waiting"
		a.rotation.y = atan2(-d.x, -d.y)
		line.append(a)
func _clear() -> void:
	for a in line: if is_instance_valid(a) and not a.dead: f.remove(a)
	line.clear()
	if is_instance_valid(_node): _node.queue_free()
	_node = null
	f.clear_obstacles(OWNER)
func _build() -> void:
	var d := town.plan.hall_dir()
	at = cw._open(town.plan.seats.hall.pos + d * 7.2 + d.orthogonal() * 5.4)
	_node = Node3D.new()
	town.add_child(_node)
	var b := MB.new()
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	var p := Vector3(at.x, 0, at.y)
	var bs := Basis(Vector3.UP, atan2(d.x, d.y))
	var e := bs.get_euler()
	stone.box(p + Vector3.UP * 0.1, Vector3(2.4, 0.2, 2.0), Color("#a59c88"), e)
	stone.box(p + bs * Vector3(0, 0.27, -0.2), Vector3(1.7, 0.16, 1.4), Color("#b3aa95"), e)
	var wood := Color("#5b3f28")
	b.box(p + bs * Vector3(0, 0.82, -0.3), Vector3(0.9, 0.1, 0.75), wood, e)
	b.box(p + bs * Vector3(0, 1.45, -0.66), Vector3(0.95, 1.4, 0.1), wood, e)
	b.box(p + bs * Vector3(0, 0.89, -0.28), Vector3(0.74, 0.08, 0.6), Color("#7d2b2b"), e)
	for x in [-0.45, 0.45]:
		b.box(p + bs * Vector3(x, 0.6, -0.3), Vector3(0.1, 0.5, 0.75), wood, e)
		b.box(p + bs * Vector3(x, 1.12, -0.3), Vector3(0.12, 0.08, 0.8), wood, e)
	for x in [-1.05, 1.05]: b.cyl(p + bs * Vector3(x, 0.2, -0.75), 0.06, 0.05, 2.75, wood, 6)
	b.box(p + bs * Vector3(0, 2.9, -0.25), Vector3(2.5, 0.05, 1.3), DB.COLORS[town.t.theme].darkened(0.1), e + Vector3(0.16, 0, 0))
	for x in 5: b.box(p + bs * Vector3((x - 2) * 0.5, 2.68, 0.4), Vector3(0.4, 0.28, 0.03), DB.COLORS[town.t.theme].darkened(0.1 if x % 2 else 0.3), e)
	# the keys themselves, on a nail
	var brass := Color("#c79a3c")
	for i in 3:
		b.cyl(p + bs * Vector3(-0.98 + i * 0.07, 1.35 - i * 0.05, -0.68), 0.018, 0.018, 0.34, brass, 5)
		b.box(p + bs * Vector3(-0.94 + i * 0.07, 1.39 - i * 0.05, -0.68), Vector3(0.09, 0.06, 0.02), brass, e)
	_node.add_child(b.node())
	var q: Vector3 = cw.at(at)
	f.add_obstacle([q.x, q.z, 0.8, OWNER])

func spots() -> Array:
	if not on() or not is_instance_valid(_node) or town.t.battle >= 0: return []
	var n := line.size()
	return [{"pos": cw.at(at), "r": 3.6, "label": "Take the chair (%d waiting)" % n if n > 0 else "See to %s" % town.t.name, "do": sit}]

func sit() -> void:
	if line.is_empty(): return G.ui.open_deeds("The keys of %s" % town.t.name, words, deeds)
	hear()
func words() -> String:
	var q := Keys.mine(f.world)
	var t := town.t
	var out := ["%s %s. It works at %s: %s." % [t.name, Keys.word(q.trust), Keys.RULES[q.rule].name.to_lower(), Keys.RULES[q.rule].does]]
	out.append("%d on the walls, stores %d%% full%s." % [t.garrison, 100.0 * t.food / Logistics.STORAGE[t.type], ", %d gold in the purse" % q.purse if q.purse >= 1.0 else ""])
	if not t.has("siege"): out.append("[color=#9a9384]The next hearing is in %s.[/color]" % G.ui._days(maxf(q.next - f.world.s.hour, 1.0)) if q.waiting.is_empty() else "[color=#9a9384]People are waiting to be heard. They come by day.[/color]")
	return "\n\n".join(out)
func deeds() -> Array:
	var w: World = f.world
	var q := Keys.mine(w)
	var out := []
	if q.is_empty(): return out
	if q.purse >= 1.0: out.append({"text": "Take the purse: %d gold" % q.purse, "note": "", "block": "", "do": purse})
	var a: Dictionary = f.wartable._weakest()
	out.append({"text": "Send the city's own company with %s" % ("the " + a.name if not a.is_empty() else "one of our hosts"), "note": "%d from the garrison, and they march in good heart." % minf(Keys.COMPANY, town.t.garrison * 0.3),
		"block": "They would have to think more of you first" if q.trust < Keys.FRIEND else "None of our hosts has room" if a.is_empty() else "Not with tents outside" if town.t.has("siege") else "The last one has only just gone" if w.s.hour < q.company else "", "do": company.bind(a)})
	for k in Keys.RULES: if k != q.rule:
		out.append({"text": "Have it work at %s" % Keys.RULES[k].name.to_lower(), "note": Keys.RULES[k].does.left(1).to_upper() + Keys.RULES[k].does.substr(1) + ".", "block": "You changed your mind only the other day" if w.s.hour < q.changed + 72.0 else "", "do": rule.bind(k)})
	out.append({"text": "Hang the keys up, and leave them there", "note": "Somebody else will have the city. You may be given another.", "block": "Not with tents outside" if town.t.has("siege") else "", "do": leave})
	return out
func purse() -> void:
	var q := Keys.mine(f.world)
	G.hero.h.gold += int(q.purse)
	G.say("%d gold, in small coins" % q.purse, Color.GOLD)
	q.purse = 0.0
	G.ui.refresh()
func company(a: Dictionary) -> void:
	Keys.company(f.world, a)
	Seats.mark(f.world, "raise", town.t.id, "you sent its own company out with the %s" % a.name)
	Sfx.play("command")
	G.say("They march out under the city's own flag. The %s has %d men now" % [a.name, a.men], Color.GOLD)
	G.ui.refresh()
func rule(k: String) -> void:
	Keys.rule(f.world, k)
	G.say("%s, then. It is cried in every quarter by noon" % Keys.RULES[k].name, Color.WHEAT)
	G.ui.refresh()
func leave() -> void:
	f.world.s.erase("keys")
	G.ui.close()
	G.say("You hang them on the nail. Nobody says anything, and then somebody says thank you", Color.WHEAT)

func hear() -> void:
	var q := Keys.mine(f.world)
	if q.is_empty() or q.waiting.is_empty(): return
	var c: Dictionary = Keys.CASES[q.waiting[0]]
	G.ui.open_deeds(c.who, func() -> String: return c.text, func() -> Array:
		var out := []
		for i in c.say.size():
			var a: Array = c.say[i]
			var cost: int = -a[2].get("gold", 0)
			out.append({"text": "\"%s\"" % a[0], "note": Keys.does(a), "block": "You have not got %d gold" % cost if G.hero.h.gold < cost else "", "do": answer.bind(i)})
		return out)
func answer(i: int) -> void:
	var q := Keys.mine(f.world)
	if q.is_empty() or q.waiting.is_empty(): return
	var r := Keys.hear(f.world, i)
	if r.gold < 0: G.pay(-r.gold)
	else: G.hero.h.gold += r.gold
	if r.honour != 0.0: G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + r.honour
	G.did("speak", "bench%d" % q.sid)
	G.ui.close()
	G.say("%s +%d influence" % [r.said, G.gain_influence(4.0)], Color.WHEAT)
	G.say("%s %s" % [town.t.name, "thinks more of you" if r.trust > 0 else "thinks less of you" if r.trust < 0 else "shrugs"], Color.LIGHT_GREEN if r.trust > 0 else Color.SALMON)
	if not line.is_empty(): f.remove(line.pop_front())
	if r.hours > 0.0: G.pass_time(r.hours)
	if on() and not Keys.mine(f.world).waiting.is_empty() and World.daylight(f.world.s.hour): hear()
