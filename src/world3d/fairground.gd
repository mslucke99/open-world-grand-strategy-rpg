class_name Fairground extends RefCounted
## The fair you can walk through, outside the gate that faces the neighbour, and the people caught there when the bell rings. What happens is in Fair; this is
## where you stand while it does. Places are map positions, so nothing here minds the ground moving under it.
class Straw extends Boss: # it stands there. That is all it is for
	var hits := {}
	func taken(_amount: float, by: Actor, _key: String) -> float:
		if by == G.field.player: G.field.fairground.struck(self)
		return 0.0
	func wants() -> bool: return true
	func tick(_dt: float) -> Vector3: return Vector3.ZERO

var f: Node3D
var sid := -1
var gate := Vector2.ZERO
var out := Vector2.RIGHT
var node: Node3D
var folk := {}          # who stands at the stalls: {role: Actor}
var straws := []
var taste := {}         # what you took to: skill -> how much
var taught := {}        # what the first battle has shown you already
var leading := false    # a small hand in yours
var noon: Noon          # the table, the pens, and ten seconds
var _t := 0.0
var _score := 0
var _shots := 0

func _init(field: Node3D) -> void:
	f = field
	noon = Noon.new(field)
func _story() -> bool: return _q().has("story") and _q().stage == "fair"
func here(o: float, s: float) -> Vector2: return gate + out * o + out.orthogonal() * s
func _q() -> Dictionary: return Fair.rec(f.world)
func _role(k: String) -> Dictionary: return Folk.person(f.world, _q()[k]) if _q().has(k) else {}

func tick(dt: float) -> void:
	noon.tick(dt)
	_t -= dt
	if folk.has("kid") and leading and is_instance_valid(folk.kid): folk.kid.post = f.player.position - f.player.position.direction_to(folk.kid.position) * -1.5
	if _t > 0.0: return
	_t = 0.4
	var w: World = f.world
	var q := _q()
	if q.is_empty() or f.dungeon: return
	var on := Fair.on(w)
	var place: int = q.get("at", q.sid) if q.has("today") else q.sid
	var near: bool = w.s.setts[place].pos.distance_to(f.flat(f.player.position)) < 260.0
	if on and node != null and (straws.is_empty() or not is_instance_valid(straws[0])): clear() # the ground was swept while you were moved
	if on and near and node == null and f.towns.has(place): _build(place)
	elif node != null and (not near or not on and q.stage != "battle"): clear()
	if node == null: give_back()
	if node and q.stage == "battle" and not folk.is_empty(): _leave()
	if q.stage == "battle" and near and f.towns.has(place):
		if sid != place: _face(place)
		var t: Dictionary = w.s.setts[q.sid]
		if not taught.has("joined") and t.battle >= 0 and f.live == null and not f.player.dead and t.pos.distance_to(f.flat(f.player.position)) < World.radius(t) + 60.0: # you are in it. From further off it is yours to watch or to walk back into
			taught["joined"] = true
			f.join_siege(t.battle)
		_teach()
	if q.stage == "after" and f.live == null and not f.player.dead: G.fair_night()
	elif q.stage == "telling" and not G.ui.panel.visible: G.ui.open_morning() # nobody lets you leave without an answer

func clear() -> void:
	_leave()
	if is_instance_valid(node): node.queue_free()
	node = null
	sid = -1
func _leave() -> void: # nobody stays at a stall when the bell goes
	noon.clear()
	for k in folk: if is_instance_valid(folk[k]) and not folk[k].dead: f.remove(folk[k])
	for a in straws: if is_instance_valid(a): f.remove(a)
	folk = {}
	straws = []
	leading = false

func _face(place: int) -> void: # which gate it lies outside
	sid = place
	var t: Dictionary = f.world.s.setts[place]
	var foe: Dictionary = f.world.nearest_sett(t.pos, func(x): return x.owner != t.owner)
	var town: Town = f.towns[place]
	gate = f.flat(town.closest_gate_to(foe.pos if not foe.is_empty() else Vector2.ZERO)) if not town.gates.is_empty() else t.pos + (foe.pos - t.pos).normalized() * World.radius(t)
	out = (gate - t.pos).normalized()
func _build(place: int) -> void:
	_face(place)
	var w: World = f.world
	var t: Dictionary = w.s.setts[place]
	var b := MB.new()
	var o: Vector3 = f.at(gate)
	var put := func(p: Vector2, h: float) -> Vector3: return f.at(p) - o + Vector3.UP * h
	var rot := atan2(-out.x, -out.y)
	var i := 0
	var fr := RandomNumberGenerator.new()
	fr.seed = hash([w.s.seed, place, "fair"])
	var posts := [here(8, 7), here(17, 7.4), here(26, 7), here(34, 6), here(34, -8), here(26, -8), here(17, -8), here(8, -7)]
	for k in posts.size():
		var q: Vector3 = put.call(posts[k], 0.0)
		b.cyl(q - Vector3.UP * 0.4, 0.07, 0.05, 5.0, Dressing.WOOD, 6)
		Dressing.flag(b, q + Vector3.UP * 4.55, Vector3(0.94, 0, 0.34), 1.0, 0.42, Wares.DYES[k % 5], Wares.DYES[(k + 2) % 5], true)
		if k % 4 < 3: Sites.bunting(b, q + Vector3.UP * 4.3, put.call(posts[k + 1], 4.3), k)
		if k < 4: Sites.bunting(b, q + Vector3.UP * 4.3, put.call(posts[7 - k], 4.3), k + 2)
	for k in 3:
		Dressing.hay(b, put.call(here(42 + k * 2.2, 15 + k % 2), 0.0), 1.0)
		Sites.tent(b, put.call(here(20 + k * 8.0, -19 - k % 2 * 2.0), 0.0), rot + PI / 2 + 0.2 * k, Vector3(3.4, 2.6, 4.2), Wares.DYES[k].lightened(0.25), func(v: Vector3) -> float: return f.ground(o.x + v.x, o.z + v.z) - o.y)
	Sites.pavilion(b, put.call(here(36, 16), 0.0), Wares.DYES[1], Wares.DYES[2])
	Sites.target(b, put.call(here(49, 12), 0.0), rot)
	for p in [here(12, 9), here(20, 10), here(28, 9), here(13, -10), here(22, -11)]: # stalls: a table and a striped cloth
		var c: Color = [Color(0.7, 0.25, 0.2), Color(0.25, 0.42, 0.6), Color(0.75, 0.6, 0.25), Color(0.35, 0.5, 0.3), Color(0.55, 0.35, 0.55)][i]
		Sites.stall(b, put.call(p, 0.0), atan2(-out.orthogonal().x, -out.orthogonal().y) + (PI if i > 2 else 0.0), c, ["smith", "bows", "clerk", "weaver", "table"][i], fr)
		i += 1
	if _q().stage == "fair": # the wagon in the gateway, with one wheel off
		var lean := Vector3(0.0, rot, 0.14)
		var wp: Vector3 = put.call(here(4, 1.6), -0.12)
		Dressing.wagon(b, wp, lean, Color(0.62, 0.24, 0.20), "food")
		for k in 3: Dressing.wheel(b, wp + Basis.from_euler(lean) * Dressing.WHEELS[k], rot, 0.62)
		b.cyl(put.call(here(5.6, 4.4), 0.1), 0.6, 0.6, 0.14, Color(0.3, 0.22, 0.14), 10)
	node = b.node()
	node.position = o
	if _q().stage == "fair":
		var loose := Models.person("horse", Color(0.52, 0.36, 0.22), Color(0.62, 0.24, 0.20), "", 0)
		loose.position = put.call(here(34, 24), 0.0)
		loose.rotation.y = rot + 0.8
		node.add_child(loose)
	f.outdoors.add_child(node)
	var stand := func(role: String, p: Vector2, look: String, who := {}) -> void:
		var a: Actor = f.spawn("militia", -1, f.at(p))
		a.calm = true
		a.model.free()
		a.model = Models.person("civ", Color.from_hsv(fposmod(hash(role) * 0.0001, 1.0), 0.35, 0.5), Color(0.55, 0.48, 0.36), look, Models.anyone(posmod(hash([role, t.id]), 960)))
		a.add_child(a.model)
		a.slot = 1
		a.stride = 1.6
		a.post = a.position
		if not who.is_empty(): a.title = who.name
		folk[role] = a
	if _story(): noon.build(node, o, here, out)
	else: # on the first of these there are people of your own acquaintance at those stalls
		stand.call("smith", here(12, 11), "field", _role("smith"))
		stand.call("clerk", here(28, 11), "field")
	stand.call("archer", here(20, 12), "field")
	stand.call("weaver", here(13, -12), "field", _role("weaver"))
	stand.call("table", here(22, -13), "field")
	if _q().stage == "fair":
		stand.call("driver", here(6, 4), "field", _role("driver"))
		stand.call("mother", here(9, -4), "field", _role("mother"))
		if _q().child == "lost": stand.call("kid", here(38, -26), "field", _role("kid"))
		for k in 5: stand.call("queue%d" % k, here(7 + k * 1.7, 1.2 + (k % 2) * 1.2), "field")
	for p in [here(46, 12), here(15, 6)]: # one for arrows, one for blades
		var a: Actor = f.spawn("militia", Actor.MONSTER, f.at(p))
		a.max_hp = 1e6
		a.hp = 1e6
		a.title = "Straw man"
		var s := Straw.new()
		s.a = a
		s.f = f
		s.kind = "straw"
		s.def = {"name": "Straw man"}
		a.brain = s
		straws.append(a)

func struck(s: Straw) -> void:
	var far: bool = s.a.position.distance_to(f.player.position) > 16.0
	var it: Dictionary = G.hero.h.gear.get("bow" if far else "weapon") if G.hero.h.gear.get("bow" if far else "weapon") is Dictionary else {}
	var k: String = it.get("skill", "blade")
	taste[k] = taste.get(k, 0.0) + 1.0
	if far and _shots > 0:
		_shots -= 1
		_score += 1
		G.say("%d of 3" % _score, Color.WHEAT)
		if _score == 3:
			_shots = 0
			G.hero.h.gold += 15
			Fair.act(f.world, "archery")
			G.say("Three in the straw. The stallholder pays 15 gold and asks you not to come back", Color.GOLD)

func spots() -> Array:
	if node == null: return []
	var w: World = f.world
	var q := _q()
	var res := []
	var put := func(p: Vector2, r: float, label: String, do: Callable) -> void: res.append({"pos": f.at(p), "r": r, "label": label, "do": do})
	put.call(here(12, 9), 3.6, "Try the smith's wares on the straw man", _lend)
	put.call(here(20, 10), 3.6, "Three arrows at the far straw man: 2 gold", _butts)
	put.call(here(22, -11), 3.6, "A game of Nine Bridges: 5 gold", _bridges)
	put.call(here(13, -10), 3.6, "Look at the banner on the loom", _banner)
	if q.stage != "fair":
		put.call(here(28, 9), 3.6, "Ask who remembers you", func(): G.say(Fair.welcome(w, G.hero.h), Color.WHEAT))
		return res
	put.call(here(28, 9), 3.6, "The Assize clerk: register as a Freehand", G.ui.open_fair)
	if Fair.wagon(w) < 1.0: put.call(here(4, 1.6), 4.2, "Lift the axle with the others", _lift)
	if q.horse == "loose": put.call(here(34, 24), 5.0, "Take the bridle of the loose horse", _horse)
	if q.purse == "lost": put.call(here(9.5, 5.5), 2.2, "Pick up the purse in the mud", G.ui.open_purse)
	if q.child == "lost":
		if not leading: put.call(here(38, -26), 4.0, "Kneel down: \"Who are you looking for?\"", func():
			leading = true
			G.say("%s has lost their mother and is not going to cry about it. She is near the gate" % _role("kid").name, Color.WHEAT))
		else: put.call(here(9, -4), 4.0, "Give %s back" % _role("kid").name.split(" ")[0], _home)
	return res

func _lift() -> void:
	var w: World = f.world
	var q := _q()
	q.wagon.work += 0.34
	w.advance(0.15)
	Fair.act(w, "wagon")
	taste["bulwark"] = taste.get("bulwark", 0.0) + 2.0
	var p := _role("driver")
	if Fair.wagon(w) >= 1.0:
		Folk.remember(w, p, "You put your back under my wagon when everybody else was laughing.", 25.0)
		G.say("The wheel goes on. %s pretends it was easy" % p.name, Color.LIGHT_GREEN)
	else: G.say("It lifts, and settles, and somebody swears. Again", Color.WHEAT)
func _horse() -> void:
	var q := _q()
	q.horse = "calm"
	Fair.act(f.world, "horse")
	taste["command"] = taste.get("command", 0.0) + 2.0
	G.hero.practice("trailcraft", 8)
	G.say("She puts her whole head against your chest and stops shaking", Color.LIGHT_GREEN)
func _home() -> void:
	var w: World = f.world
	leading = false
	_q().child = "home"
	Fair.act(w, "child")
	taste["faith"] = taste.get("faith", 0.0) + 3.0
	Folk.remember(w, _role("mother"), "You brought my child back through that crowd.", 35.0)
	Folk.remember(w, _role("kid"), "You held my hand at the fair.", 35.0)
	if folk.has("kid") and is_instance_valid(folk.kid): folk.kid.post = f.at(here(9, -5))
	G.say("%s says nothing at all, for some time" % _role("mother").name, Color.LIGHT_GREEN)
func purse(keep: bool) -> void:
	var w: World = f.world
	_q().purse = "kept" if keep else "returned"
	Fair.act(w, "purse")
	if keep:
		G.hero.h.gold += 35
		taste["shadow"] = taste.get("shadow", 0.0) + 3.0
		G.say("35 gold. There is a list of names in it, with ticks", Color.WHEAT)
	else:
		Folk.remember(w, _role("watch"), "You gave back the gate's wages. All of it. I counted twice.", 30.0)
		G.say("%s counts it twice. It is the gatekeepers' wages" % _role("watch").name, Color.LIGHT_GREEN)
func _lend() -> void: # the smith lets you try one of everything, one after the other
	var kinds := ["sword", "axe", "dagger", "staff_fire", "staff_frost", "staff_storm", "staff_faith"]
	var i: int = taught.get("lend", -1) + 1
	taught["lend"] = i
	if not G.hero.h.has("lent"): G.hero.h["lent"] = G.hero.h.gear.get("weapon") # kept with you, so no save can lose it
	if i >= kinds.size():
		give_back()
		G.say("That is all of them. Your own goes back on your belt", Color.WHEAT)
		return
	G.hero.h.gear["weapon"] = DB.make_item(G.rng, DB.BASES[kinds[i]].skill, 0, kinds[i], 0)
	G.hero.refresh(f.world)
	G.say("\"%s. Go on, he can take it.\" Ask again for the next" % DB.BASES[kinds[i]].names[0], Color.WHEAT)
func give_back() -> void:
	if G.hero.h.has("lent"):
		if G.hero.h.lent is Dictionary: G.hero.h.gear["weapon"] = G.hero.h.lent
		else: G.hero.h.gear.erase("weapon")
		G.hero.h.erase("lent")
		taught.erase("lend")
		G.hero.refresh(f.world)
func _butts() -> void:
	if not G.pay(2): return
	_shots = 3
	_score = 0
	G.say("Three arrows. The far one, not the stallholder", Color.WHEAT)
func _bridges() -> void:
	if not G.pay(5): return
	f.world.advance(0.3)
	Fair.act(f.world, "bridges")
	taste["storm"] = taste.get("storm", 0.0) + 1.5
	if G.rng.randf() < 0.4 + G.hero.h.attrs.intellect * 0.02:
		G.hero.h.gold += 12
		G.say("You close the river on the last stone. 12 gold, and a long look", Color.GOLD)
	else: G.say("They close the river on you. \"Again?\"", Color.WHEAT)
func _banner() -> void:
	var w: World = f.world
	var q := _q()
	if q.get("won") != null: G.say("There is a gap in the weave, a hand wide. %s stopped there when the bell rang, and never filled it" % _role("weaver").name, Color.WHEAT)
	else:
		var line := "" # one thing on the loom does not belong. Nobody points it out
		for x in Fate.all(w): if x.stage != "resolved" and line == "": line = {"quiet": "All the people along the bottom are asleep, and smiling. Somebody has unpicked the bell.", "tenant": "There is one hill too many in the background. It is a slightly different green.", "victors": "Two of the captains are holding the same corner of the cloth.", "grudge": "There is a row of people at the back with their arms folded. Nobody has asked them to stand there.",
			"reply": "Somebody has woven a pot, in the middle of the sea.", "prophet": "The two kings have got a gate for a table.", "regent": "One of the kings has very ordinary shoes.", "ledger": "There is a small box under the table, and a clerk with one foot on it.", "hunt": "The horsemen along the top are all looking at whoever is looking at them.", "hands": "There is a third chair. It has been unpicked, and put back.", "bought": "Every time that somebody falls down, along the hem, there is somebody else falling down behind them.", "magister": "One of the witnesses at the treaty table has no face yet. The weaver thinks they drew one.", "oldhost": "The soldiers along the hem are the wrong age, and there are more of them than were drawn.", "reavers": "Somebody has woven sails along the top edge. It was not the weaver.",
			"farsails": "Somebody has woven sails along the top edge. It was not the weaver.", "fever": "The people at the well are all lying down.", "double": "There is somebody on it who looks very like you.", "oath": "A line of old writing runs along the border, and stops.", "soldiers": "The soldiers on it have turned their backs to both kings.", "statute": "The clerk at the table is holding the page upside down."}.get(x.id, "")
		G.say("Two kings, one table. %s" % line, Color.WHEAT)

## Anybody outside when the gates closed.
func gate_spots() -> Array:
	var q := _q()
	if q.get("stage", "") != "battle" or q.outside.is_empty() or sid != q.sid: return []
	return [{"pos": f.at(here(5, 0)), "r": 9.0, "label": "Get people through the gate (%d still outside)" % q.outside.size(), "do": func():
		var n := Fair.shelter(f.world, 3)
		q["saved"] = q.get("saved", 0) + n
		Fair.act(f.world, "gate")
		G.say("%d in. %d to go" % [n, q.outside.size()] if not q.outside.is_empty() else "That is everybody", Color.LIGHT_GREEN)}]

## Each thing is said once, when it is true, and never again.
func _teach() -> void:
	give_back()
	var say := func(k: String, text: String) -> void:
		if not taught.has(k):
			taught[k] = true
			G.say(text, Color.GOLD)
	var q := _q()
	if not q.outside.is_empty(): say.call("gate", "There are people outside the gate. Stand in it and get them through  [E]")
	var l: LiveBattle = f.live
	if l == null: return
	var p: Player = f.player
	if f.actors.any(func(a): return not a.dead and f.hostile(a, p) and a.position.distance_to(p.position) < 14.0): say.call("fight", "Hold a block when they swing. Roll when it is too big to block")
	var town: Town = f.towns.get(q.sid)
	if town and town.ramparts and not town.ramparts.ladders.is_empty(): say.call("ladder", "Ladders. A wall is worth three of them for each of you, while it is yours")
	if l.my_side >= 0:
		if l.units[l.my_side].any(func(u): return is_instance_valid(u) and not u.dead and u.mood >= 2 and u.position.distance_to(p.position) < 26.0): say.call("morale", "They are wavering. Go and stand with them: people hold when somebody they can see is holding")
		if l.hope == null and not Hope.open_to(l, l.my_side).is_empty(): say.call("hope", "\"Who'll come with me?\" There is a job outside that a few people could do")
	var t: Dictionary = f.world.s.setts[q.sid]
	if t.owner == G.nation(): say.call("boon", "You feel the ground take your side: %s. The land you hold is the build you play  [C]" % DB.mods_text(Boons.site_mods(t), f.world.diff().boon))
