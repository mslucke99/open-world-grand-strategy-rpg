class_name Auction extends RefCounted
## Market day, on foot: a crier on a crate, the lots beside him, and the people you bid against. Rules in MarketDay.
var f: Node3D
var cw: CityWork:
	get: return f.citywork
var town: Town
var cast := {}               # "crier" and each of the buyers
var crowd := []
var here := Vector2.ZERO
var _node: Node3D
var _t := 0.0
var _said := ""

func _init(field: Node3D) -> void: f = field
func on() -> bool: return is_instance_valid(town) and town == cw.town and MarketDay.on(f.world, town.t)
func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	if cw.town != town or not on():
		if is_instance_valid(_node) and town == cw.town: G.say("The crier gets down from his crate. That was the market", Color.GRAY)
		clear()
		town = cw.town
	if not on(): return
	if is_instance_valid(_node):
		if (cast.values() + crowd).any(func(a): return not is_instance_valid(a)): clear() # swept away by a load: they set up again
		return
	_build()

func clear() -> void:
	for a in cast.values() + crowd: if is_instance_valid(a) and not a.dead: f.remove(a)
	cast.clear()
	crowd.clear()
	if is_instance_valid(_node): _node.queue_free()
	_node = null

func _build() -> void:
	var m := MarketDay.today(f.world, town.t)
	var w := cw.ward("merchants")
	if w.is_empty(): w = town.plan.wards[0]
	here = cw._open(cw.court(w) - w.dir * 3.0)
	var out: Vector2 = -w.dir # the crier looks towards the square
	var side := out.orthogonal()
	_node = Node3D.new()
	town.add_child(_node)
	var b := MB.new()
	var v := func(q: Vector2, y := 0.0) -> Vector3: return Vector3(q.x, y, q.y)
	Dressing.crate(b, v.call(here), 0.3, 0.7)
	for i in m.lots.size(): _lot(b, m.lots[i].k, v.call(here + side * (1.7 + 1.5 * i) - out * 0.5))
	Sites.bunting(b, v.call(here - side * 6.0 - out * 1.5, 3.4), v.call(here + side * 7.0 - out * 1.5, 3.4), town.t.id)
	for x in [-6.0, 7.0]: b.cyl(v.call(here + side * x - out * 1.5), 0.06, 0.05, 3.5, Dressing.WOOD, 6)
	_node.add_child(b.node())
	var put := func(q: Vector2, seed_: int, col: Color, look: Vector2, tall := 1.0) -> Actor:
		var a: Actor = cw._somebody(q, town.t.id * 40 + seed_, col, tall, false)
		a.rotation.y = atan2(-look.x, -look.y)
		return a
	cast["crier"] = put.call(here, 1, Color("#7a2f2a"), out)
	cast.crier.title = "The crier"
	cast.crier.position.y += 0.62
	cast.crier.calm = true
	for i in m.who.size():
		var k: String = m.who[i]
		if k in m.gone: continue
		cast[k] = put.call(here + out * 3.4 + side * (i * 1.9 - 1.9), 2 + i, {"guild": Color("#31506b"), "chancer": Color("#7d5a1e"), "factor": Color("#5c5a55")}[k], -out)
		cast[k].title = MarketDay._cap(MarketDay.called(f.world, m, k))
	for i in 7: crowd.append(put.call(here + out * (5.4 + 0.9 * (i % 3)) + side * ((i * 1.5 - 4.5) + (1.6 if i > 2 else -1.6)), 9 + i, Color.from_hsv(fposmod(i * 0.17 + 0.05, 1.0), 0.3, 0.5), -out, 0.95 + 0.03 * (i % 4)))
	Sfx.play("coin")
	G.say("It is market day in %s. Somebody on a crate is selling an army, a piece at a time" % town.t.name, Color.WHEAT)

func _lot(b: MB, k: String, p: Vector3) -> void:
	match k:
		"wheat": Dressing.sacks(b, p, 0.4)
		"salve": for i in 3: Dressing.crate(b, p + Vector3(0.1 * i, 0.5 * i, 0.0), 0.5 * i, 0.5, Color("#e8e2d2"))
		"boots":
			Dressing.crate(b, p, 0.2, 0.62, Color("#4a3020"))
			for i in 4: b.box(p + Vector3(0.45 - 0.3 * i, 0.12, 0.62), Vector3(0.13, 0.24, 0.28), Color("#4a3020"), Vector3(0, 0.3 * i, 0))
		"spears": for i in 7: b.cyl(p + Vector3(0.1 * i - 0.3, 0, 0), 0.025, 0.02, 2.4, Dressing.WOOD.lightened(0.15), 5, Vector3(0.12, 0, 0.05 * (i - 3)))
		"oxen":
			b.box(p + Vector3.UP * 0.9, Vector3(0.75, 0.75, 1.5), Color("#6b4630"))
			b.box(p + Vector3(0, 1.12, 0.98), Vector3(0.42, 0.42, 0.5), Color("#5a3a28"))
			for x in [-1, 1]:
				b.cyl(p + Vector3(0.2 * x, 1.28, 1.0), 0.045, 0.01, 0.34, Color("#e4dcc4"), 6, Vector3(0, 0, -0.9 * x))
				for z in [-0.55, 0.55]: b.cyl(p + Vector3(0.26 * x, 0, z), 0.09, 0.1, 0.6, Color("#5a3a28"), 6)

func spots() -> Array:
	if not on() or not cast.has("crier") or not is_instance_valid(cast.crier): return []
	var m := MarketDay.today(f.world, town.t)
	if MarketDay.up(m).is_empty(): return []
	return [{"pos": town._org + Vector3(here.x, 0, here.y), "r": 5.5, "label": "Stand with the buyers", "do": open}]
func open() -> void:
	_said = ""
	G.ui.open_deeds("Market day in %s" % town.t.name, _words, _deeds)

func _words() -> String:
	var w: World = f.world
	var m := MarketDay.today(w, town.t)
	var l := MarketDay.up(m)
	if l.is_empty(): return "The crate is empty, and the crier is counting. \"That is everything. Same day next week, if there is a next week.\""
	var q: Dictionary = MarketDay.LOTS[l.k]
	var out := "[color=#f1d489]%s.[/color] Lot %d of %d. For whoever wins it, %s.\n\"%s\"" % [q.name, m.at + 1, m.lots.size(), q.does, q.cry]
	if _said != "": out += "\n\n" + _said
	if not l.said.is_empty(): out += "\n\n" + " ".join(l.said)
	if l.sold == "you": return out + "\n\n[color=#a6d189]The hammer falls. It is yours for %d gold.[/color] Where is it going?" % l.price
	if l.sold != "": return out + "\n\nThe hammer falls. %s." % ("Nobody wanted it" if l.sold == "nobody" else "It goes to %s for %d gold" % [MarketDay.called(w, m, l.sold), l.price])
	if l.high == "": out += "\n\nIt starts at %d gold. Beside you: %s." % [l.price, "; ".join(MarketDay.left(m).map(func(x): return MarketDay.WHO[x].look if not (x == "factor" and m.known) else MarketDay.called(w, m, x)))]
	else: out += "\n\n[color=#f1d489]%d gold, from %s.[/color] The crier looks at you." % [l.price, MarketDay.called(w, m, l.high)]
	return out

func _deeds() -> Array:
	var w: World = f.world
	var t: Dictionary = town.t
	var m := MarketDay.today(w, t)
	var l := MarketDay.up(m)
	var out := []
	var put := func(text: String, note: String, what: Callable, block := "") -> void: out.append({"text": text, "note": note, "block": block, "do": what})
	if l.is_empty(): return Keepsakes.market(t)
	if l.sold == "you":
		for a in MarketDay.hosts(w, G.nation(), t.pos):
			put.call("To the %s" % a.name, "%d men, %s. There in about %d hours. The crown pays you half of it back." % [a.men, Morale.word(a), MarketDay.hours(w, t, a)], _send.bind(a.id))
		put.call("Sell it on: %d gold" % int(l.price * 0.8), "The one with the rings is already walking over.", _send.bind(-1))
		return out
	if l.sold != "":
		put.call("Next lot" if m.at + 1 < m.lots.size() else "Watch them pack up", "", _next)
		return out
	var c := MarketDay.next_price(l)
	var poor := func(n: int) -> String: return "You have not got %d gold" % n if G.hero.h.gold < n else ""
	put.call("Bid %d" % c, "", _bid.bind("bid"), poor.call(c))
	put.call("Bid %d, and look bored" % (c + MarketDay.JUMP - MarketDay.STEP), "Some people stop when they are frightened, long before they have to.", _bid.bind("jump"), poor.call(c + MarketDay.JUMP - MarketDay.STEP))
	for x in MarketDay.left(m): if not x in l.looked: put.call("Watch the hands of %s" % MarketDay.called(w, m, x), "", _look.bind(x))
	if m.known and not "factor" in m.gone and not w.at_war(t.owner, G.nation()): put.call("Say out loud whose money that is", "He will not be bidding again today.", _expose)
	if m.known and not m.sand and m.factor >= 0 and not "factor" in m.gone and Lanes.grip(t) > 0:
		var friend: bool = Lanes.rec(t).mine or Lanes.rec(t).like >= 10.0
		put.call("Have whatever he wins changed for sand on the way: 40 gold", "%s know every carter in %s." % [MarketDay._cap(Lanes.gang(w, t)), t.name], _sand, poor.call(40) if friend else "They would have to know you better. They are in the lanes after dark")
	put.call("Shake your head", "They will settle it among themselves.", _bid.bind("pass"))
	return out

func _look(x: String) -> void:
	_said = MarketDay.look(f.world, MarketDay.today(f.world, town.t), x, G.craft("speech"))
	G.did("speak", "market%d%s" % [town.t.id, x])
	G.ui.refresh()
func _bid(how: String) -> void:
	var m := MarketDay.today(f.world, town.t)
	_said = ""
	Sfx.play("coin")
	if MarketDay.bid(f.world, m, how) and MarketDay.up(m).sold == "you" and not G.pay(MarketDay.up(m).price): MarketDay.up(m).sold = "nobody"
	G.ui.refresh()
func _expose() -> void:
	var m := MarketDay.today(f.world, town.t)
	MarketDay.expose(m)
	town.t["mood"] = minf(town.t.get("mood", 0.5) + 0.03, 1.0)
	_said = "It goes quiet from the front to the back. He closes the purse, and people make room for him to leave, and not very much room. +%d influence" % G.gain_influence(6.0)
	if cast.has("factor") and is_instance_valid(cast.factor): f.remove(cast.factor)
	cast.erase("factor")
	G.did("enforce", "factor")
	G.ui.refresh()
func _sand() -> void:
	if not G.pay(40): return
	MarketDay.today(f.world, town.t).sand = true
	_said = "You find the right carter, and scratch your ear, and the carter scratches theirs. That is all there is to it."
	G.hero.gain("shadow", 25.0, f.world)
	G.ui.refresh()
func _send(id: int) -> void:
	var w: World = f.world
	var m := MarketDay.today(w, town.t)
	var l := MarketDay.up(m)
	if id < 0: G.say("+%d gold" % G.earn(l.price * 0.8, false), Color.GOLD)
	else:
		var a := w.army(id)
		MarketDay.send(w, town.t, l.k, a, true)
		G.earn(l.price * 0.5, false)
		G.hero.gain("command", 15.0, w)
		G.did("table", "market")
		G.say("%s: on the road to the %s, there in about %d hours. +%d influence" % [MarketDay.LOTS[l.k].name, a.name, MarketDay.hours(w, town.t, a), G.gain_influence(5.0)], Color.LIGHT_GREEN)
	m.at += 1
	_said = ""
	G.ui.refresh()
func _next() -> void:
	var m := MarketDay.today(f.world, town.t)
	var k: String = MarketDay.LOTS[MarketDay.up(m).k].name
	if MarketDay.gone(f.world, town.t, m):
		if m.known: G.say("%s: on the road to a host of the %s%s" % [k, f.world.nation(m.factor).adj, ". Sand and all" if m.sand else ""], Color.KHAKI if m.sand else Color.SALMON)
		else: G.say("%s leave by the north gate. Nobody takes wool out that way" % k, Color.SALMON)
	_said = ""
	G.ui.refresh()
