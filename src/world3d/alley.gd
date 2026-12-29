class_name Alley extends RefCounted
## Whoever runs the lanes, after dark. In the last quarter they took there are collectors, going from door to door. In the first one, under a lamp, there is the
## boss, who would sooner talk. What they hold and what they know is in Lanes.
const FROM := 20.0
const TO := 4.0
const FEW := [0, 3, 4, 5]    # who comes to collect, by how many quarters they have
var f: Node3D
var town: Town
var boss: Actor
var men := []
var state := ""              # "", "out" (going round), "fight", "last" (the boss as well)
var _t := 0.0
var _night := -1

func _init(field: Node3D) -> void: f = field
static func dark(hour: float) -> bool: return fmod(hour, 24.0) >= FROM or fmod(hour, 24.0) < TO
func _rec() -> Dictionary: return Lanes.own(f.world, town.t)
func turf() -> Array: # their quarters, in the order they took them: the poor one first, the walls never
	var list: Array = town.plan.wards.filter(func(w): return w.use != "citadel")
	list.sort_custom(func(a, b): return a.use == "poor" and b.use != "poor")
	return list.slice(0, _rec().grip)
func holds(use: String) -> bool: return is_instance_valid(town) and Lanes.has(town.t) and turf().any(func(w): return w.use == use)

func tick(dt: float) -> void:
	if state in ["fight", "last"]: _fight()
	elif state == "knee" and not G.ui.panel.visible: # you walked off without an answer
		state = ""
		_night = int((f.world.s.hour + 4.0) / 24.0)
		G.say("When you look round there is only the doorstep. They still have the one quarter", Color.GRAY)
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	var cw: CityWork = f.citywork
	if cw.town != town:
		clear()
		town = cw.town
	if not is_instance_valid(town) or not Lanes.has(town.t): return
	var on: bool = dark(f.world.s.hour) and _rec().grip > 0 and not f.live
	if not on:
		if state != "fight" and state != "last": clear()
		return
	if state == "out" and men.any(func(a): return not is_instance_valid(a)): clear() # swept away by a load or a long step: they come round again
	var list := turf()
	if list.is_empty(): return
	if not is_instance_valid(boss) and state in ["", "out"]: _boss(list[0])
	var night := int((f.world.s.hour + 4.0) / 24.0)
	if state == "" and list.size() > 1 and _night != night: _collect(list.back())
	elif state == "out": _round(list.back())

func clear() -> void:
	for a in men + [boss]: if is_instance_valid(a) and not a.dead: f.remove(a)
	men = []
	boss = null
	state = ""

func _boss(w: Dictionary) -> void:
	var cw: CityWork = f.citywork
	var q: Vector2 = cw.court(w) + w.dir.orthogonal() * 4.5
	boss = cw._somebody(cw._open(q), town.t.id * 31 + 7, Color(0.24, 0.16, 0.24), 1.08, false)
	boss.title = "%s, of %s" % [Lanes.boss(f.world, town.t), Lanes.gang(f.world, town.t)]
	boss.rotation.y = atan2(w.dir.x, w.dir.y) # towards the square, where people come from
func _collect(w: Dictionary) -> void:
	var cw: CityWork = f.citywork
	state = "out"
	for i in FEW[_rec().grip]:
		var a := cw._somebody(cw._open(cw.court(w) + Vector2.from_angle(i * 2.1) * 2.2), town.t.id * 31 + 11 + i, Color(0.2, 0.17, 0.2).lightened(0.05 * i), 1.0, false)
		a.title = "one of " + Lanes.gang(f.world, town.t)
		a.stride = 1.7
		men.append(a)
func _round(w: Dictionary) -> void: # from one door to the next
	if men.is_empty() or men.any(func(a): return not is_instance_valid(a)): return
	if men[0].position.distance_to(men[0].post) > 2.0: return
	var near: Array = town.homes.filter(func(p): return Vector2(p.x - town._org.x, p.z - town._org.z).distance_to(w.c) < w.r + 16.0)
	if near.is_empty(): return
	var to: Vector3 = near[randi() % near.size()]
	for i in men.size(): men[i].post = to + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 1.6

# ---------------------------------------------------------------- the hard way
func fight(last := false) -> void:
	G.ui.close()
	var at_: Array = men.filter(func(a): return is_instance_valid(a)).map(func(a): return a.position)
	if at_.is_empty() and not last or last and not is_instance_valid(boss): return
	if last:
		at_ = [boss.position]
		for i in 3: at_.append(f.resolve(boss.position + Vector3(cos(i * 2.0), 0, sin(i * 2.0)) * 5.0, 0.5))
	clear()
	state = "last" if last else "fight"
	for i in at_.size():
		var chief: bool = last and i == 0
		var a: Actor = f.spawn("t_great" if chief else ["bandit", "bandit", "t_shadow"][i % 3], Actor.MONSTER, at_[i], f.foe_power() * (1.35 if chief else 0.85))
		if chief: a.title = Lanes.boss(f.world, town.t)
		a.target = f.player
		men.append(a)
	G.say("\"%s\"" % ["You have made a mistake, and there are witnesses.", "I did say I would sooner talk."][int(last)], Color.SALMON)
	Sfx.play("command")
func _fight() -> void:
	if f.player.dead or not is_instance_valid(town): return clear()
	if men.any(func(a): return not is_instance_valid(a)): return clear() # gone without a blow, by a load or a journey: nobody has won anything
	for a in men.duplicate():
		if a.dead: men.erase(a)
		elif a.hp < a.max_hp * 0.3 and not (state == "last" and a.title == Lanes.boss(f.world, town.t)): # none of this is worth dying for
			men.erase(a)
			f.remove(a)
			G.say("One of them has had enough, and goes over a wall", Color.WHEAT)
		elif a.hp < a.max_hp * 0.3: return _knee(a)
		elif a.position.distance_to(f.player.position) > 70.0: # you ran, or they did
			clear()
			_night = int((f.world.s.hour + 4.0) / 24.0)
			return G.say("They let you go. By morning everybody has heard it", Color.GRAY)
	if men.is_empty() and state == "fight": _won()
	elif men.is_empty(): _knee(null)
func _won() -> void:
	var w: Dictionary = turf().back()
	state = ""
	_night = int((f.world.s.hour + 4.0) / 24.0)
	Lanes.beaten(f.world, town.t)
	Quarters.like(f.world, town.t.id, w.use, 26.0)
	G.did("enforce")
	G.hero.gain_level_xp(90.0)
	G.hero.gain("command", 20.0, f.world)
	G.ui.map_dirty = true
	G.say("A shutter opens, and then all of them. %s is its own again. +%d influence" % [w.name, G.gain_influence(8.0)], Color.LIGHT_GREEN)
func _knee(a: Variant) -> void:
	for x in men: if is_instance_valid(x) and not x.dead: f.remove(x)
	men = []
	state = "knee"
	G.ui.open_deeds("The end of it", _knee_words, _knee_deeds)
func _knee_words() -> String: return "%s sits down on a doorstep, holding an arm. \"Well,\" they say. \"Somebody will run it. They always do. It might as well be somebody you know.\"\n\nThere are faces at every window, and nobody has lit a lamp." % Lanes.boss(f.world, town.t)
func _knee_deeds() -> Array:
	return [{"text": "Walk them to the watch", "note": "%s is rid of them, for as long as it is looked after." % town.t.name, "block": "", "do": end.bind("watch")},
		{"text": "\"Then it is mine. You work for me.\"", "note": "About 7 gold a day, bread past any ring, a gate or an ear for nothing. People will know whose lanes they are.", "block": "", "do": end.bind("mine")}]
func end(how: String) -> void:
	var w: Dictionary = turf()[0] if not turf().is_empty() else town.plan.wards[0]
	state = ""
	_night = int((f.world.s.hour + 4.0) / 24.0)
	Lanes.finish(f.world, town.t, how)
	G.ui.close()
	G.ui.map_dirty = true
	G.hero.gain_level_xp(160.0)
	if how == "watch":
		Quarters.like(f.world, town.t.id, w.use, 30.0)
		G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 4.0
		G.did("enforce")
		G.say("The watch has a cell ready. It has had it ready for eleven years. +%d influence" % G.gain_influence(16.0), Color.LIGHT_GREEN)
	else:
		Quarters.like(f.world, town.t.id, w.use, -12.0)
		G.hero.h["honour"] = G.hero.h.get("honour", 0.0) - 8.0
		G.did("pocket", "lanes%d" % town.t.id)
		G.say("By morning they have told everybody. Doors are held open for you in %s, by people who do not look up" % w.name, Color.GOLD)

# ---------------------------------------------------------------- and the other way
func spots() -> Array:
	var out := []
	if not is_instance_valid(town): return out
	if is_instance_valid(boss): out.append({"pos": boss.position, "r": 3.4, "label": "Speak with %s" % boss.title, "do": speak})
	if state == "out" and not men.is_empty() and is_instance_valid(men[0]): out.append({"pos": men[0].position, "r": 5.0, "label": "\"Give it back. All of it.\"", "do": fight})
	return out
func speak() -> void:
	var d: Vector3 = f.player.position - boss.position
	boss.rotation.y = atan2(-d.x, -d.z)
	G.ui.open_deeds(boss.title, _words, _deeds)
func _words() -> String:
	var q := _rec()
	var t: Dictionary = town.t
	var have: Array = turf().map(func(w): return w.name)
	var out := "\"%s\"" % ("Evening. It has been quiet, as you like it." if q.mine else "You have a nerve, coming here on foot." if q.like < -10.0 else "I have heard about you. Sit down, if you can find something clean." if q.like < 12.0 else "Ah. My favourite kind of trouble.")
	out += "\n\n%s %s. %s" % [Lanes.gang(f.world, t).left(1).to_upper() + Lanes.gang(f.world, t).substr(1), "run %s for you" % have[0] if q.mine else "hold %s" % G._and(have), "" if q.mine else "People here pay every week, and %s is a little sourer for it. If a siege comes, everybody already knows who will be all right." % t.name]
	if not q.mine: out += "\n\n[color=#9a9384]Whatever you buy here, they will want another street for it.[/color]"
	return out
func _deeds() -> Array:
	var w: World = f.world
	var t: Dictionary = town.t
	var out := []
	var note := {"bread": "Eleven people, one drain, and as many sacks as they can carry: about %d food, tonight." % (Logistics.STORAGE[t.type] * 0.14),
		"door": "For fourteen days one gate of %s is not quite locked. That counts as having somebody inside, for a campaign, and a town that suspects it holds out less." % t.name,
		"ears": "For ten days you hear about every enemy rider with orders for a host, wherever you are. Their horses are changed at stables that belong to friends."}
	for k in ["bread", "door", "ears"]:
		var c := Lanes.price(t, k)
		var why := Lanes.block(w, t, k)
		if why == "" and G.hero.h.gold < c: why = "You have not got %d gold" % c
		out.append({"text": {"bread": "\"Bread. Past the ring.\"", "door": "\"A gate that is not quite locked.\"", "ears": "\"Who rides, and when.\""}[k] + ("  ·  %d gold" % c if c > 0 else ""), "note": note[k], "block": why, "do": buy.bind(k)})
	out.append({"text": "\"I have some things. Or I could have.\"", "note": "They buy what no honest merchant would, and they always know of a house worth a look.", "block": "", "do": G.ui.open_fence.bind(t.id)})
	var q := _rec()
	if q.mine: out.append({"text": "Collect what is yours: %d gold" % q.owed, "note": "", "block": "" if q.owed >= 1.0 else "There is nothing yet", "do": func():
		G.say("+%d gold. It is all in small coins" % G.earn(q.owed, false), Color.GOLD)
		q.owed = 0.0
		G.ui.refresh()})
	else: out.append({"text": "\"This stops tonight.\"", "note": "There are four of them here, and the one you are talking to is the worst.", "block": "They still have somewhere to run to. Take %s back first" % turf().back().name if q.grip > 1 else "", "do": fight.bind(true)})
	return out
func buy(k: String) -> void:
	var w: World = f.world
	if Lanes.block(w, town.t, k) != "" or not G.pay(Lanes.price(town.t, k)): return
	var was: int = _rec().grip
	Lanes.deal(w, town.t, k)
	G.did("pocket", "lanes-%s%d" % [k, town.t.id])
	G.hero.gain("shadow", 30.0, w)
	G.ui.map_dirty = true
	G.say({"bread": "It comes up through the floor of a tannery, and smells of it. Nobody complains", "door": "\"The bolt is old. Bolts do that\"", "ears": "\"There is a boy at every stable between here and the sea. You will hear\""}[k], Color.KHAKI)
	if _rec().grip > was: G.say("%s have taken %s for their trouble" % [Lanes.gang(w, town.t).left(1).to_upper() + Lanes.gang(w, town.t).substr(1), turf().back().name], Color.SALMON)
	G.ui.refresh()
