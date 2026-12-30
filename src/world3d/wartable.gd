class_name WarTable extends RefCounted
## The war table outside the hall of a county seat, the great work the town is building, and the night a town opens its own gates.
## What any of it does to the war is in Seats; this is where you stand while it happens.
const OWNER := -7200000
var f: Node3D
var cw: CityWork
var town: Town
var officer: Actor
var table := Vector2.INF     # as measured from the middle of the town
var site := Vector2.INF      # where the great work stands
var fight := {}              # {why: "rise" or "raid", foes, ours, wave, left}
var _node: Node3D
var _drawn := ""
var _t := 0.0
var _risk := 0.0

func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func _here() -> bool: return is_instance_valid(town) and town == cw.town
func ours() -> bool: return _here() and town.t.owner == G.nation()
func foe() -> bool: return _here() and f.world.at_war(town.t.owner, G.nation())

func tick(dt: float) -> void:
	if cw.town != town: _leave()
	if town == null: return
	if not fight.is_empty(): _press(dt)
	_t -= dt
	if _t > 0.0 or town == null: return
	_t = 0.5
	var look := "%s %s %s %d" % [town.t.owner, town.t.get("work", {}).get("kind", ""), town.t.get("work", {}).get("state", ""), int(town.t.get("work", {}).get("part", 0.0) * 4.0)]
	if look != _drawn:
		_drawn = look
		_draw()
	if ours() and town.t.seat and table != Vector2.INF:
		var h := fmod(f.world.s.hour, 24.0)
		if not is_instance_valid(officer) or officer.dead:
			officer = cw._somebody(table + _out() * 1.5, town.t.id * 31 + 7, f.world.nation(town.t.owner).color.darkened(0.35), 1.04, false)
			officer.title = Seats.officer(f.world, town.t)
			var back := -_out()
			officer.rotation.y = atan2(-back.x, -back.y)
		if fight.is_empty() and Seats.night_of(f.world, town.t) and (h > 21.5 or h < 4.0) and cw._me().length() < town.plan.rad: _raid()

func _leave() -> void:
	if not fight.is_empty(): _over(false, true)
	if is_instance_valid(officer) and not officer.dead: f.remove(officer)
	officer = null
	if is_instance_valid(_node): _node.queue_free()
	_node = null
	f.clear_obstacles(OWNER)
	town = cw.town
	_drawn = ""
	table = Vector2.INF
	site = Vector2.INF
	if town == null: return
	if town.t.seat:
		table = town.plan.table
		site = town.plan.site
		if ours() and not G.hero.h.get("met_table", false):
			G.hero.h["met_table"] = true
			G.say("%s is a county seat. Outside its hall there is a table with the war on it, and work that will change it." % town.t.name, Color.KHAKI)

func _out() -> Vector2: return Vector2(sin(town.plan.seats.hall.rot), cos(town.plan.seats.hall.rot)) # the way the hall faces
func _door() -> Vector2: return town.plan.seats.hall.pos + _out() * 7.5

# ---------------------------------------------------------------- what stands there
func _draw() -> void:
	if is_instance_valid(_node): _node.queue_free()
	f.clear_obstacles(OWNER)
	_node = Node3D.new()
	town.add_child(_node)
	var b := MB.new()
	if ours() and table != Vector2.INF: _trestle(b)
	if not Seats.work(town.t).is_empty() and site != Vector2.INF: _great(b)
	_node.add_child(b.node())

func _trestle(b: MB) -> void: # a map as big as a door, and blocks of wood that stand for thousands of people
	var p := Vector3(table.x, 0, table.y)
	var yaw := atan2(_out().x, _out().y)
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	var col: Color = f.world.nation(town.t.owner).color
	b.box(p + Vector3.UP * 0.92, Vector3(2.5, 0.09, 1.35), Dressing.WOOD, turn)
	for x in [-0.95, 0.95]: for z in [-0.42, 0.42]: b.box(p + bs * Vector3(x, 0.45, z), Vector3(0.10, 0.92, 0.10), Dressing.WOOD.darkened(0.2), Vector3(0.12 * signf(z), yaw, 0))
	b.box(p + bs * Vector3(0, 0.972, 0), Vector3(2.15, 0.02, 1.12), Color("#d9c795"), turn)
	b.box(p + bs * Vector3(-0.2, 0.985, 0.05), Vector3(0.07, 0.012, 1.05), Color("#7fa3b8"), Vector3(0, yaw + 0.5, 0)) # the river
	for q in [Vector2(-0.7, 0.2), Vector2(0.35, -0.25), Vector2(0.75, 0.3)]: b.ball(p + bs * Vector3(q.x, 0.985, q.y), 0.16, Color("#8fa36a"), 0.25, 6)
	var foes: Array = f.world.s.nations.filter(func(n): return f.world.at_war(n.id, town.t.owner))
	for i in 7:
		var q := Vector3(-0.85 + i * 0.29, 1.03, sin(i * 2.3) * 0.36)
		var c: Color = col if i < 4 or foes.is_empty() else foes[i % foes.size()].color
		b.box(p + bs * q, Vector3(0.11, 0.10, 0.11), c, Vector3(0, yaw + i, 0))
		b.cyl(p + bs * (q + Vector3.UP * 0.05), 0.012, 0.012, 0.22, Color("#4a3a2a"), 4)
		b.box(p + bs * (q + Vector3(0.06, 0.22, 0)), Vector3(0.12, 0.07, 0.01), c.lightened(0.15), turn)
	var pole := p + bs * Vector3(-1.6, 0, 0.75)
	b.cyl(pole, 0.06, 0.05, 3.5, Dressing.WOOD, 6)
	Dressing.flag(b, pole + Vector3.UP * 3.4, bs * Vector3(1, 0, 0), 1.3, 0.75, col, Color("#efe2bd"), true)
	Dressing.brazier(b, p + bs * Vector3(1.75, 0, 0.7), 0.8)
	Dressing.crate(b, p + bs * Vector3(1.7, 0, -0.7), yaw + 0.4, 0.55)
	var o: Vector3 = cw.at(table)
	for x in [-0.8, 0.0, 0.8]:
		var q: Vector3 = o + bs * Vector3(x, 0, 0)
		f.add_obstacle([q.x, q.z, 0.75, OWNER])

func _great(b: MB) -> void:
	var q := Seats.work(town.t)
	var p := Vector3(site.x, 0, site.y)
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	var col: Color = f.world.nation(town.t.owner).color
	var part: float = 1.0 if q.state == "done" else q.part
	var grey := Color("#a59c88")
	stone.cyl(p, 2.7, 2.6, 0.35, grey, 12)
	match q.kind:
		"beacon":
			for i in 3: for k in ceili(part * 4.0): stone.cyl(p + Vector3.UP * (0.35 + k * 1.5), 1.35 - k * 0.16, 1.27 - k * 0.16, 1.5, grey.darkened(0.04 * k), 10)
			if part >= 1.0:
				b.cyl(p + Vector3.UP * 6.35, 0.6, 1.0, 0.7, Color("#3a3633"), 9)
				f.ambience.flame(_node, p + Vector3.UP * 7.0, 2.4, false)
		"lodge":
			for x in [-1.6, 1.6]: for z in [-1.3, 1.3]: b.box(p + Vector3(x, 1.6 * maxf(part, 0.4), z), Vector3(0.24, 3.2 * maxf(part, 0.4), 0.24), Dressing.WOOD)
			if part > 0.6: for s in [-1, 1]: b.box(p + Vector3(0, 3.55, s * 0.85), Vector3(4.2, 0.14, 2.1), Color("#7d4a38"), Vector3(s * 0.5, 0, 0))
			for i in 6: stone.box(p + Vector3(-0.9 + (i % 3) * 0.9, 0.62 + (i / 3) * 0.5, 0.1 * i - 0.2), Vector3(0.8, 0.5, 0.55), grey.lightened(0.03 * i), Vector3(0, i * 0.1, 0))
			b.cyl(p + Vector3(2.3, 0, 0), 0.14, 0.10, 5.4, Dressing.WOOD, 6).box(p + Vector3(1.4, 5.2, 0), Vector3(3.6, 0.2, 0.2), Dressing.WOOD, Vector3(0, 0, 0.12)).cyl(p + Vector3(-0.2, 2.6, 0), 0.02, 0.02, 2.3, Color("#8d7a55"), 4)
		"yard":
			for i in 5:
				var a := i * TAU / 5
				var c := p + Vector3(cos(a), 0, sin(a)) * 1.9
				b.cyl(c, 0.10, 0.09, 2.0 * maxf(part, 0.35), Dressing.WOOD, 6)
				if part > 0.6: b.ball(c + Vector3.UP * 1.5, 0.3, Color("#b89a5b"), 1.5, 7).box(c + Vector3.UP * 1.5, Vector3(1.1, 0.10, 0.10), Dressing.WOOD, Vector3(0, a, 0))
			b.cyl(p, 0.12, 0.08, 6.0 * maxf(part, 0.4), Dressing.WOOD, 6)
			if part >= 1.0: Dressing.flag(b, p + Vector3.UP * 5.9, Vector3(1, 0, 0), 2.2, 1.2, col, Color("#efe2bd"), true)
		"ward":
			for s in [-1, 1]: b.box(p + Vector3(0, 1.35 * maxf(part, 0.5), s * 0.95), Vector3(4.6, 0.08, 2.5), Color("#e6dcc4"), Vector3(s * 0.85, 0, 0))
			for x in [-2.2, 0.0, 2.2]: b.cyl(p + Vector3(x, 0, 0), 0.07, 0.06, 2.35, Dressing.WOOD, 5)
			for i in ceili(part * 3.0): b.box(p + Vector3(-1.4 + i * 1.4, 0.55, 0.0), Vector3(0.7, 0.16, 1.7), Color("#c9bda2")).box(p + Vector3(-1.4 + i * 1.4, 0.66, -0.6), Vector3(0.55, 0.12, 0.35), Color("#f3ecdb"))
		"kilns":
			for i in ceili(part * 3.0):
				var c := p + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 1.35
				stone.cyl(c + Vector3.UP * 0.3, 0.95, 0.85, 1.7, Color("#a5745a"), 10)
				b.cyl(c + Vector3.UP * 2.0, 0.98, 0.16, 1.9, Color("#6f5040"), 10)
				if part >= 1.0 and i == 0: f.ambience.smoke(_node, c + Vector3.UP * 3.9, 1.0, 0.4)
	if q.state != "done": # poles and planks round whatever there is so far
		for i in 6:
			var a := i * TAU / 6
			var c := p + Vector3(cos(a), 0, sin(a)) * 3.0
			b.cyl(c, 0.07, 0.06, 4.2, Color("#8a6d49"), 5)
			for y in [1.7, 3.2]: b.box(c.lerp(p + Vector3(cos(a + TAU / 6), 0, sin(a + TAU / 6)) * 3.0, 0.5) + Vector3.UP * y, Vector3(0.45, 0.07, 3.1), Color("#9c7d55"), Vector3(0, -a - TAU / 12, 0))
	var o: Vector3 = cw.at(site)
	f.add_obstacle([o.x, o.z, 3.0, OWNER])

# ---------------------------------------------------------------- what you can do
func orders_of(type: String, sid: int) -> Dictionary:
	for c in G.hero.h.contracts: if c.type == type and c.get("sid", -1) == sid: return c
	return {}

func spots() -> Array:
	var out := []
	if not _here() or not fight.is_empty(): return out
	var sid: int = town.t.id
	if ours() and town.t.seat and table != Vector2.INF: out.append({"pos": cw.at(table), "r": 4.0, "label": "The war table of %s" % Seats.county(f.world, town.t).name, "do": open})
	var m := orders_of("master", sid)
	if not m.is_empty(): out.append({"pos": cw.at(town.plan.well), "r": 6.0, "label": "Ask for the master who knows how to build it", "do": ask_master.bind(m)})
	if foe():
		var d := orders_of("walls", sid)
		if not d.is_empty(): for g in 4: if not g in d.seen:
			out.append({"pos": gate(g), "r": 7.0, "label": "Draw this stretch of the wall (%d of 4 done)%s" % [d.seen.size(), "" if watched(g) < 0.12 else ", in plain sight of the watch"], "do": sketch.bind(d, g)})
		if not orders_of("wreck", sid).is_empty() and site != Vector2.INF:
			var day := World.daylight(f.world.s.hour)
			out.append({"pos": cw.at(site), "r": 6.5, "label": "Set fire to %s" % Seats.WORKS[town.t.work.kind].name if not day else "Too many eyes by day. Come back after dark", "do": wreck if not day else G.say.bind("Not by daylight", Color.GRAY)})
	return out

func gate(g: int) -> Vector3:
	return f.resolve(cw.at(town.plan.axis(g) * (town.plan.rad - 8.0)), 0.6)
func watched(g: int) -> float: # the chance that drawing here ends badly
	var p := gate(g)
	var near: bool = f.actors.any(func(a): return not a.dead and a.side == town.t.owner and a.position.distance_to(p) < 20.0)
	var x := 0.34 if near and World.daylight(f.world.s.hour) else 0.18 if near else 0.06
	return clampf(x - G.hero.st("stealth") * 0.4 - G.hero.lvl("shadow") * 0.003, 0.02, 0.5) if not Quarters.forgets(f.world, town.t.id) else 0.0

func sketch(d: Dictionary, g: int) -> void:
	var bad := randf() < watched(g)
	d.seen.append(g)
	G.pass_time(0.5)
	if bad:
		G.say("\"What have you got there?\" says somebody with a spear", Color.TOMATO)
		f.ambush(3 + town.t.type, town.t.owner)
	if d.seen.size() < 4: return G.say(["A sketch, a count of paces, and a note about the drain", "Good stone, bad mortar. You write that down", "You lean on the wall and look bored, and draw"][d.seen.size() - 1], Color.KHAKI)
	var w: World = f.world
	var was := Seats.storm(w, d.sid, G.nation())
	Seats.drawn(w, d.sid, G.nation())
	var x: Dictionary = w.s.setts[d.sid]
	Seats.mark(w, "walls", d.sid, "you drew its walls from the inside")
	G.finish(d, "Four sheets, and the thing its masons do not talk about: %s. Chance if our hosts stormed %s today: %s, and it was %s." % [Siege.FLAWS[Siege.fort(w, x).flaw].text, x.name, Seats.pct(Seats.storm(w, d.sid, G.nation())), Seats.pct(was)])

func wreck() -> void:
	var c := orders_of("wreck", town.t.id)
	var k: Dictionary = Seats.WORKS[town.t.work.kind]
	Seats.hurt(f.world, town.t.id, 1.0)
	Seats.mark(f.world, "wreck", town.t.id, "you burned %s" % k.name)
	f.fx_ball(cw.at(site) + Vector3.UP * 2.0, 4.0, DB.COLORS.fire)
	Sfx.play("boom")
	G.hero.gain("shadow", 70.0, f.world)
	G.finish(c, "It burns like something built by people in a hurry. For twenty days, no more of this across %s: %s." % [Seats.county(f.world, town.t).name, k.does])
	f.ambush(4 + town.t.type, town.t.owner)

# ---------------------------------------------------------------- the table
func open() -> void:
	if is_instance_valid(officer) and not officer.dead:
		var d: Vector3 = f.player.position - officer.position
		officer.rotation.y = atan2(-d.x, -d.z)
	Summons.seen(f.world, "table")
	G.ui.open_deeds("The war table of %s" % Seats.county(f.world, town.t).name, words, deeds)

func words() -> String:
	var w: World = f.world
	var t := town.t
	var c := Seats.county(w, t)
	var held: int = c.setts.filter(func(s): return w.s.setts[s].owner == t.owner).size()
	var out := ["%s, who runs the war from here with a stick and a wet thumb, moves a block of wood out of your way." % Seats.officer(w, t)]
	out.append("%s holds %d of the %d places in %s. %d stand on these walls, and there is food for a siege of %s." % [w.nation(t.owner).name, held, c.setts.size(), c.name, t.garrison, "a week or two" if t.food < Logistics.STORAGE[t.type] * 0.35 else "a month" if t.food < Logistics.STORAGE[t.type] * 0.7 else "a season"])
	var q := Seats.work(t)
	if not q.is_empty(): out.append("[color=#d8c9a3]%s: %s. Across %s, %s.[/color]" % [_big(Seats.WORKS[q.kind].name), "finished" if q.state == "done" else "%d%% built" % (q.part * 100.0), c.name, Seats.WORKS[q.kind].does])
	var mine := Seats.hand(w, t.id).filter(func(x): return x.came != "")
	if not mine.is_empty(): out.append("[color=#9fc79a]They have not forgotten: %s. %s.[/color]" % [mine[0].text, mine[0].came])
	var bad := Menace.now(w)
	if not bad.is_empty(): out.append("[color=#e8a07a]\"They are coming for %s%s. %s\"[/color]" % [w.s.setts[bad.sid].name, " in %s" % G.ui._days(bad.day - w.s.hour) if bad.state == "laying" else ", and they have set out", "%d hosts, unless somebody spoils it. What they still count on is in your journal." % Menace.want(w) if bad.state == "laying" else "Be there."])
	out.append("\"This is what I would do, if there were six of me.\"")
	return "\n\n".join(out)
static func _big(x: String) -> String: return x.left(1).to_upper() + x.substr(1)

func deeds() -> Array:
	var out := []
	var w: World = f.world
	var t := town.t
	var h: Dictionary = G.hero.h
	var put := func(text: String, what: Callable, block := "", note := "") -> void: out.append({"text": text, "do": what, "block": block, "note": note})
	var r := orders_of("raise", t.id)
	if not r.is_empty() and r.men > 0:
		var a := _weakest()
		put.call("Put the %d from the hamlets on these walls" % r.men, swear.bind(r, -1), "", "Garrison of %s: %d, then %d." % [t.name, t.garrison, t.garrison + r.men])
		if not a.is_empty(): put.call("Send the %d to the %s" % [r.men, a.name], swear.bind(r, a.id), "", "%s has %d men, and would have %d." % [a.name, a.men, minf(a.men + r.men, World.ARMY_MAX)])
	for o in Seats.orders(w, t.id):
		var got: bool = h.contracts.any(func(c): return c.text == o.text)
		put.call("%s  ·  %d gold, %d influence" % [o.text, o.gold, o.inf] if not got else "%s  ·  you are on it" % o.text, take.bind(o), "" if not got else "It is on your map", "\n%s\n[color=#e6c56a]%s[/color]" % [o.why, o.gain])
	var thin := Relief.hungriest(w, c_setts())
	if not thin.is_empty(): put.call("Ask for bread wagons to %s: %d gold" % [thin.name, Relief.PRICE], bread.bind(thin.id), Relief.block(w, thin, h.gold), "Its stores stand at %d in a hundred. Ride in beside the wagons, and people there will know who brought them." % roundi(Warden.level(thin, "bread") * 100.0))
	put.call("Write to a captain", f.writing.start.bind({}, w.s.setts[t.id].pos), "" if not Letter.hosts(w, t.pos).is_empty() else "Every host of ours has its orders", "Take a place or hold one, when to give it up, and where to go then. It goes by rider.")
	if not Keys.holds(w, t.id):
		var left := Keys.short(w, t)
		var no := "You have the keys of %s already" % w.s.setts[Keys.mine(w).sid].name if not Keys.mine(w).is_empty() else "%d more %s for %s first" % [left, "deed" if left == 1 else "deeds", t.name] if left > 0 else "Ask again when the tents are gone" if t.has("siege") else "Your name does not carry that far yet" if h.influence < Keys.PRICE else ""
		put.call("\"Who has the keys of %s?\"  ·  %d influence" % [t.name, Keys.PRICE], keys, no, "Answer for the city yourself: say what it works at, hear people out in front of the hall, and be the one they look for when it is besieged. It goes to somebody who has done enough for the place.")
	var q := Seats.work(t)
	if q.is_empty() and orders_of_seat(t.id).is_empty():
		var k: Dictionary = Seats.WORKS[Seats.kind(w, t)]
		var who := Seats.masters(w, t.id)
		var no := "There is nobody left who knows how" if who.is_empty() else "You have not got %d gold" % Seats.PRICE if h.gold < Seats.PRICE else "The town has other things on its mind" if t.has("siege") else ""
		put.call("Build %s: %d gold" % [k.name, Seats.PRICE], commission.bind(who), no, "The great work of %s. Finished, it means that across the county %s, for whoever holds the town.%s" % [Seats.county(w, t).name, k.does, " The master who can build it lives in %s." % who.name if not who.is_empty() else ""])
	return out
func c_setts() -> Array: return Seats.county(f.world, town.t).setts.map(func(s): return f.world.s.setts[s])
func bread(sid: int) -> void: G.ask_bread(sid)
func orders_of_seat(sid: int) -> Dictionary:
	for c in G.hero.h.contracts: if c.type == "master" and c.seat == sid: return c
	return {}
func _weakest() -> Dictionary:
	var list: Array = f.world.s.armies.filter(func(a): return a.nation == G.nation() and not a.get("patrol", false) and a.state in ["idle", "muster"] and a.men < World.ARMY_MAX - 20.0)
	return list.reduce(func(a, b): return a if a.men < b.men else b) if not list.is_empty() else {}

func keys() -> void:
	G.hero.h.influence -= Keys.PRICE
	Keys.give(f.world, town.t)
	G.did("speak", "keys")
	Sfx.play("level")
	G.ui.close()
	G.ui.map_dirty = true
	G.say("Three keys on a ring, and one of them does not fit anything. There is a chair for you in front of the hall of %s" % town.t.name, Color.GOLD)

func take(o: Dictionary) -> void:
	G.accept(o)
	if o in G.hero.h.contracts: G.say("It is on your map: %s" % o.text, Color.KHAKI)
	G.ui.refresh()

func swear(r: Dictionary, host: int) -> void:
	Seats.swear_in(f.world, town.t.id, r.men, host, r.get("home", 0))
	var a: Dictionary = f.world.army(host)
	Seats.mark(f.world, "raise", town.t.id, "you brought %d people in from the hamlets" % r.men)
	G.finish(r, "%d of them, with their own boots. %s" % [r.men, "The garrison of %s stands at %d." % [town.t.name, town.t.garrison] if a.is_empty() else "The %s marches with %d." % [a.name, a.men]])
	G.ui.refresh()

func commission(who: Dictionary) -> void:
	if G.hero.h.contracts.size() >= 6: return G.say("Six contracts are enough for anyone", Color.GRAY)
	if not G.pay(Seats.PRICE): return
	G.accept({"type": "master", "sid": who.id, "seat": town.t.id, "gold": 0, "inf": 8, "from": town.t.id, "text": "Bring a master builder from %s to %s" % [who.name, town.t.name]})
	G.say("The timber is ordered. Now somebody has to fetch the one person who can read the drawings", Color.KHAKI)
	G.ui.refresh()

func ask_master(m: Dictionary) -> void:
	var w: World = f.world
	var r := Chamber.roll(w, ["master", m.seat, "who"])
	var who := "%s %s" % [World._FIRST[r.randi() % World._FIRST.size()], World._LAST[r.randi() % World._LAST.size()]]
	var to: Dictionary = w.s.setts[m.seat]
	var done := func(words_: String) -> void:
		Seats.begin(w, m.seat, "you")
		G.finish(m, words_ + " %s will be six days building. Somebody may not want it built: be in %s when the walls are half up." % [_big(Seats.WORKS[Seats.kind(w, to)].name), to.name])
		G.ui.close()
	var speech: float = clampf(0.4 + 0.04 * G.craft("speech") + G.hero.h.attrs.presence * 0.03, 0.2, 0.95)
	G.ui.open_deeds(who, func() -> String: return "By the well, asleep in the sun with a plumb line round one wrist. One eye opens.\n\n\"%s? I built one of those. It is still up. I do not go to places with a war in them, as a rule. I was in one when I made the rule.\"" % to.name,
		func() -> Array: return [
			{"text": "\"Sixty gold, and nobody tells you where to put the door.\"", "note": "", "block": "You have not got 60 gold" if G.hero.h.gold < 60 else "", "do": func(): if G.pay(60): done.call("\"Nobody? Then I am coming.\"")},
			{"text": "\"It will still be standing when nobody remembers who won.\"  (%s)" % Seats.pct(speech), "note": "", "block": "You have said that already" if m.has("tried") else "", "do": func():
				m["tried"] = true
				if G.rng.randf() < speech:
					G.did("speak", str(m.seat))
					done.call("There is a long pause. \"That is what they said about the last one,\" and the other eye opens.")
				else:
					G.say("\"They all stand until somebody wants the stone. It will be sixty.\"", Color.SALMON)
					G.ui.refresh()},
			{"text": "\"Then come as my guest, and leave when you like.\"  (8 influence)", "note": "", "block": "Your name does not carry that far yet" if G.hero.h.influence < 8.0 else "", "do": func():
				G.hero.h.influence -= 8.0
				done.call("\"With a letter? With a seal on it? My sister will want to see that.\"")}])

# ---------------------------------------------------------------- nights
func _somebodies(n: int, side: int, kinds: Array, around: Vector2, spread: float, power: float) -> Array:
	var out := []
	for i in n:
		var u: Actor = f.spawn(kinds[i % kinds.size()], side, cw.at(around + Vector2.from_angle(i * TAU / n + randf() * 0.5) * randf_range(spread * 0.5, spread)), power)
		u.aggro = 60.0
		out.append(u)
	return out

func _raid() -> void: # somebody has been paid to see that it is never finished
	town.t.work.night = int(f.world.s.hour / 24.0)
	var from := site - site.normalized() * -16.0
	fight = {"why": "raid", "t": town.t, "rest": 3 + mini(G.hero.h.level / 5, 5), "from": from, "ours": _somebodies(4, G.nation(), ["militia"], site, 5.0, f.foe_power()), "foes": _somebodies(7 + mini(G.hero.h.level / 4, 6), Actor.MONSTER, ["bandit", "bandit_archer", "bandit"], from, 8.0, f.foe_power()), "left": 150.0, "wave": 1}
	Sfx.play("command")
	G.say("Lanterns by the scaffolding, and nobody is singing. Somebody has come to burn %s!" % Seats.WORKS[town.t.work.kind].name, Color.ORANGE)

func rise() -> void:
	if not foe() or Seats.not_yet(f.world, town.t.id) != "": return
	G.ui.close()
	var t := town.t
	var guards := clampi(5 + int(t.garrison / 45.0), 7, 17)
	var with: Array = Seats.with_us(t)
	var at: Vector2 = table if table != Vector2.INF else _door()
	var mine := []
	for use in with:
		var ward := cw.ward(use)
		if not ward.is_empty(): mine.append_array(_somebodies(3, G.nation(), ["militia", "militia", "archer"], at.lerp(ward.c, 0.35), 3.0, f.foe_power() * 1.1))
	fight = {"why": "rise", "t": t, "ours": mine, "foes": _somebodies(ceili(guards * 0.6), t.owner, ["spearman", "militia", "archer"], at, 6.0, f.foe_power()), "rest": floori(guards * 0.4), "left": 260.0, "wave": 1, "at": at}
	Sfx.play("command")
	G.say("Shutters open all down the street, and people come out of them with whatever they had. Take the hall!", Color.GOLD)

func _press(dt: float) -> void:
	fight.left -= dt
	if f.player.dead or cw._me().length() > town.plan.rad + 45.0 or fight.left <= 0.0: return _over(false)
	if fight.foes.any(func(u): return is_instance_valid(u) and not u.dead): return
	if fight.get("rest", 0) > 0:
		var n: int = fight.rest
		fight.rest = 0
		fight.wave = 2
		if fight.why == "raid":
			fight.foes = _somebodies(n, Actor.MONSTER, ["t_shadow", "bandit", "t_fire", "bandit_archer"], fight.from, 8.0, f.foe_power())
			Sfx.play("command")
			return G.say("That was the noise. The ones who know what they are doing come over the roofs behind you", Color.ORANGE)
		fight.foes = _somebodies(n, town.t.owner, ["t_command", "spearman", "t_" + town.t.theme], _door(), 3.0, f.foe_power())
		var cap: Actor = fight.foes[0]
		cap.title = "Captain of the watch"
		cap.max_hp *= 1.8
		cap.hp = cap.max_hp
		Sfx.play("command")
		return G.say("The doors of the hall open. The captain of the watch has put on a shirt for this", Color.ORANGE)
	_over(true)

func _over(won: bool, gone := false) -> void:
	var q := fight
	fight = {}
	var t: Dictionary = q.t # the town itself may be gone already, if you are far enough away
	for u in q.ours + (q.foes if not won else []): if is_instance_valid(u) and not u.dead: f.remove(u)
	var w: World = f.world
	if q.why == "raid":
		if won:
			Seats.mark(w, "guard", t.id, "you stood by the scaffolding all night")
			G.say("They drop the lamp oil and run. The masons go back up at first light. +%d influence" % G.gain_influence(8.0), Color.LIGHT_GREEN)
		else:
			Seats.hurt(w, t.id, 0.4)
			G.say("%s burns until morning. Half the work is to do again" % _big(Seats.WORKS[t.work.kind].name), Color.SALMON)
		return
	if won:
		var from: int = t.owner
		Seats.mark(w, "pledge", t.id, "you led its people to the hall")
		Seats.turned(w, t.id, G.nation())
		G.gain_influence(20.0)
		for use in cw.town.plan.wards.map(func(x): return x.use): Quarters.like(w, t.id, use, 15.0)
		G.hero.refresh(w)
		G.settle_orders()
		G.take_keys(t, from)
	else:
		Seats.failed(w, t.id)
		G.say("The watch holds the square. Doors close, one after another" + (", behind you" if gone else ""), Color.SALMON)
