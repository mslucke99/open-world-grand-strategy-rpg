class_name CityWork extends RefCounted
## What there is to do in the quarters of a town: somebody who speaks for each, a thief to run down, a child to bring home, glass to carry,
## a roof on fire. The rules are in Quarters; this is where it happens. Places are kept as measured from the middle of the town.
var f: Node3D
var town: Town
var folk := {}               # quarter -> who speaks for it
var job := {}                # what you are in the middle of: {kind, use, need, ...}
var _cast: Array[Actor] = []
var _signs: Array[Node3D] = []
var _t := 0.0
var _ward := -1
var _told := {}
var _warned := -1

func _init(field: Node3D) -> void: f = field
func at(q: Vector2) -> Vector3: return town._org + Vector3(q.x, 0, q.y)
func _me() -> Vector2: return Vector2(f.player.position.x - town._org.x, f.player.position.z - town._org.z)
func court(w: Dictionary) -> Vector2: return w.c - w.dir * w.r * 0.35
func ward(use: String) -> Dictionary:
	for w in town.plan.wards: if w.use == use: return w
	return {}

func tick(dt: float) -> void:
	var here: Town = null
	if f.dungeon == null and f.live == null and not f.player.dead: for sid in f.towns:
		var t: Town = f.towns[sid]
		if t.t.type > 0 and t.t.battle < 0 and t.people and t.position.distance_to(f.player.position) < t.plan.rad + 25.0: here = t
	if here != town: _leave(here)
	if town == null: return
	if job.has("tick"): job.tick.call(dt)
	_t -= dt
	if _t > 0.0 or town == null: return
	_t = 0.4
	_speakers()
	_notice()
	if job.is_empty():
		var q := Quarters.fire(f.world, town.t.id)
		if not q.is_empty() and _me().length() < town.plan.rad: _fire(q)
		else: _prowl()

func _leave(next: Town) -> void:
	if not job.is_empty() and is_instance_valid(town) and not job.get("idle", false): G.say("You walked away from it.", Color.GRAY)
	_end()
	for k in folk.keys(): _drop(folk[k])
	folk.clear()
	town = next
	_ward = -1

func _open(q: Vector2) -> Vector2: # somewhere to stand near there
	var p: Vector3 = f.resolve(at(q), 0.5) - town._org
	return town.stand(Vector2(p.x, p.z))

func _drop(a: Variant) -> void: if is_instance_valid(a) and not a.dead: f.remove(a)
func _end() -> void:
	for a in _cast: _drop(a)
	for n in _signs: if is_instance_valid(n): n.queue_free()
	_cast.clear()
	_signs.clear()
	job = {}

func _notice() -> void: # where you are, said once in a while
	var p := _me()
	var i := -1
	if p.length() < town.plan.rad: for k in town.plan.wards.size(): if p.distance_to(town.plan.wards[k].c) < town.plan.wards[k].r + 8.0: i = k
	if i == _ward: return
	_ward = i
	if i < 0 or _told.get([town.t.id, i], -99.0) > f.world.s.hour - 6.0: return
	_told[[town.t.id, i]] = f.world.s.hour
	G.say(town.plan.wards[i].name, Color.WHEAT)

# ---------------------------------------------------------------- who speaks for a quarter
func voice(use: String) -> Dictionary: # one of the named people of the place, of a fitting trade
	var taken := []
	for w in town.plan.wards:
		var best := {}
		var list: Array = Folk.town(f.world, town.t.id).people.filter(func(p): return p.state == "here" and p.age > 20 and not p.id in taken)
		for trade in Quarters.SPEAKS[w.use]:
			var fit := list.filter(func(p): return p.trade == trade)
			if not fit.is_empty() and best.is_empty(): best = fit[0]
		if best.is_empty() and not list.is_empty(): best = list[0]
		if best.is_empty(): continue
		taken.append(best.id)
		if w.use == use: return best
	return {}
func is_voice(sid: int, pid: int) -> bool: return is_instance_valid(town) and town.t.id == sid and folk.values().any(func(a): return is_instance_valid(a) and a.get_meta("pid", -1) == pid)

func _speakers() -> void:
	var h := fmod(f.world.s.hour, 24.0)
	var up: bool = h > 7.0 and h < 22.5
	for w in town.plan.wards:
		var a: Variant = folk.get(w.use)
		if is_instance_valid(a) and not a.dead:
			if not up and a.position.distance_to(f.player.position) > 14.0:
				_drop(a)
				folk.erase(w.use)
			continue
		if not up: continue
		var p := voice(w.use)
		if p.is_empty(): continue
		var who := _somebody(_open(court(w)), p.id, Color.from_hsv(fposmod(p.id * 0.137, 1.0), 0.36, 0.50))
		who.set_meta("pid", p.id)
		who.title = p.name
		who.rotation.y = atan2(w.dir.x, w.dir.y) # towards the square, where people come from
		folk[w.use] = who

func _somebody(q: Vector2, pid: int, col: Color, tall := 1.0, near := true) -> Actor:
	var a: Actor = f.spawn("militia", -1, at(q))
	town._dress(a, col, "town", posmod(hash([pid, town.t.id]), 997), pid if near else -1)
	a.model.scale *= tall
	a.slot = 1
	a.stride = 2.4
	a.post = a.position
	return a

func _sign(text: String, q: Vector2, h := 3.2, on: Node3D = null) -> Label3D: # hangs over whatever you are looking for
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.outline_size = 10
	l.pixel_size = 0.0011
	l.fixed_size = true
	l.no_depth_test = true
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color("#f1d489")
	l.position = Vector3(q.x, h, q.y) if on == null else Vector3.UP * h
	(town if on == null else on).add_child(l)
	_signs.append(l)
	return l

func spots() -> Array:
	if not is_instance_valid(town): return []
	var out := []
	for w in town.plan.wards:
		var a: Variant = folk.get(w.use)
		if is_instance_valid(a) and not a.dead: out.append({"pos": a.position, "r": 3.2, "label": "Speak with %s, who speaks for %s" % [a.title, w.name], "do": speak.bind(w.use)})
	if job.has("spots"): out.append_array(job.spots.call())
	return out

func speak(use: String) -> void:
	var a: Actor = folk[use]
	var d: Vector3 = f.player.position - a.position
	a.rotation.y = atan2(-d.x, -d.z)
	G.ui.open_deeds("%s, for %s" % [a.title, ward(use).name], words.bind(use), deeds.bind(use))

func words(use: String) -> String:
	var q := Quarters.rec(town.t, use)
	var need := Quarters.need(f.world, town.t.id, use)
	var mood: float = town.t.get("mood", 0.5)
	var lines := [Quarters.ABOUT[use]]
	lines.append("\"%s\"" % ("I would rather you did not come here." if q.like < -5.0 else "I do not think we have met." if q.like < 12.0 else "You again. Good." if q.like < Quarters.KNOWN else "There is a chair, if you have time." if q.like < Quarters.FRIEND else "They ask after you when you are away, you know."))
	if town.t.has("siege"): lines.append("\"People here listen to the engines all night and open their shops in the morning. I do not know how long they can keep doing it.\"")
	elif mood < 0.35: lines.append("\"It is bad. People have stopped complaining, and that is how you can tell.\"")
	elif mood > 0.7: lines.append("\"I have nothing to complain of, and I have looked.\"")
	if f.world.at_war(town.t.owner, G.nation()) and use != "citadel" and q.like >= Quarters.KNOWN * 0.5: lines.append("\"%s\"" % ("If your people ever come over that wall, nobody in these streets will stand in the way. I have asked them." if use in Seats.with_us(town.t) else "If it ever comes to that, there will be fewer spears in these streets than the captain thinks."))
	if f.alley.holds(use) and not Lanes.rec(town.t).mine: lines.append("\"%s come round after dark, for what they call the lamp money. I have not told you that. If you are here after eight you will see who.\"" % (Lanes.gang(f.world, town.t).left(1).to_upper() + Lanes.gang(f.world, town.t).substr(1)))
	if not need.is_empty(): lines.append("\"%s\"" % _ask(need) if need.kind != "quarrel" else _ask(need))
	elif q.last == Quarters.period(f.world): lines.append("\"We are all right for now. That is partly you.\"")
	lines.append("[color=#9a9384]%s would give you %s, wherever you are. They think of you: %d of %d.[/color]" % [ward(use).name, DB.mods_text(Quarters.MODS[use]), maxf(q.like, 0.0), Quarters.FRIEND] if q.like < Quarters.FRIEND else "[color=#e8c873]You are one of theirs: %s.[/color]" % DB.mods_text(Quarters.MODS[use]))
	return "\n\n".join(lines)

func _ask(need: Dictionary) -> String:
	match need.kind:
		"child": return Quarters.JOBS.child.ask % [_child_name(need), _elsewhere(need).name]
		"quarrel": return Quarters.QUARRELS[need.seed / 7 % Quarters.QUARRELS.size()].text
	return Quarters.JOBS[need.kind].ask
func _child_name(need: Dictionary) -> String: return World._FIRST[need.seed / 11 % World._FIRST.size()]
func _elsewhere(need: Dictionary) -> Dictionary: # another quarter of the same town
	var others: Array = town.plan.wards.filter(func(w): return w.use != need.use)
	return others[need.seed / 13 % others.size()]

func deeds(use: String) -> Array:
	var out := []
	var w: World = f.world
	var sid: int = town.t.id
	var q := Quarters.rec(town.t, use)
	var put := func(text: String, what: Callable, block := "", note := "") -> void: out.append({"text": text, "do": what, "block": block, "note": note})
	var need := Quarters.need(w, sid, use)
	var busy := "You are in the middle of something" if not job.is_empty() and not job.get("idle", false) else ""
	if not need.is_empty():
		var late := "" if Quarters.open_at(need.kind, w.s.hour) else "Come back in the morning"
		match need.kind:
			"child": put.call("Go and look", _start.bind(_child, need), busy if busy != "" else late)
			"parcel": put.call("Take the parcel", _start.bind(_parcel, need), busy if busy != "" else late)
			"bread":
				put.call("Pay for supper: 35 gold", _feed.bind(need, "gold"), "You have not got 35 gold" if G.hero.h.gold < 35 else "")
				put.call("Give 20 grain", _feed.bind(need, "grain"), "You carry no grain" if G.hero.h.get("grain", 0) < 20 else "")
				if G.hero.h.influence >= 6.0: put.call("Lean on somebody who has a full cellar: 6 influence", _feed.bind(need, "influence"))
			"quarrel":
				for say in Quarters.QUARRELS[need.seed / 7 % Quarters.QUARRELS.size()].say:
					put.call(say[0], _judge.bind(need, say), "You have not got it" if G.hero.h.gold < -say[2].get("gold", 0.0) else "")
			"thief": put.call("\"I will walk the lanes tonight.\"", func():
				G.say("%s after eight. Go quietly." % ward(use).name, Color.KHAKI)
				G.ui.close())
	if w.at_war(town.t.owner, G.nation()): _cause_deeds(use, q, put)
	f.molehunt.deeds(use, put)
	if q.owed >= 1.0: put.call("Collect what your stall has made: %d gold" % q.owed, func():
		var mine := Quarters.own(town.t, use)
		G.say("+%d gold" % G.earn(mine.owed, false), Color.GOLD)
		mine.owed = 0.0)
	if q.like >= Quarters.KNOWN * 0.5 and not (use == "merchants" and q.stall):
		var wait: float = q.used + Quarters.WAIT - w.s.hour
		var block := "They do not know you well enough yet" if q.like < Quarters.KNOWN else "Ask again in %d hours" % ceili(wait) if wait > 0.0 and use != "merchants" else ""
		if block == "": block = _cannot(use)
		put.call(Quarters.FAVOURS[use], _favour.bind(use), block)
	return out

func _cause_deeds(use: String, q: Dictionary, put: Callable) -> void: # what a quarter of an enemy town will do for somebody it trusts
	var sid: int = town.t.id
	var p: Dictionary = Seats.PLEDGES[use]
	var with := Seats.with_us(town.t)
	if not use in with: put.call(p.ask, _pledge.bind(use), "They would have to trust you first: %d of %d" % [maxf(q.like, 0.0), Quarters.KNOWN] if q.like < Quarters.KNOWN else "", p.does + ".")
	elif town.t.seat or town.t.type == 2: put.call("\"Tonight. All of you, and the hall.\"", f.wartable.rise, Seats.not_yet(f.world, sid), "%d of the %d quarters of %s are with you. They cannot be asked twice." % [with.size(), town.plan.wards.size(), town.t.name])
func _pledge(use: String) -> void:
	var p: Dictionary = Seats.PLEDGES[use]
	var came := Seats.pledge(f.world, town.t.id, use, town.plan.wards.size())
	G.hero.gain("shadow", 45.0, f.world)
	G.did("speak", "%d%s" % [town.t.id, use])
	G.say(p.said, Color.WHEAT)
	G.say("%s +%d influence" % [came, G.gain_influence(6.0)], Color.LIGHT_GREEN)
	G.ui.map_dirty = true
	G.ui.refresh()

func _cannot(use: String) -> String:
	match use:
		"merchants": return "You have not got 150 gold" if G.hero.h.gold < 150 else ""
		"citadel", "crafts", "yard": return "They will not do that for the other side" if f.world.at_war(town.t.owner, G.nation()) else "The walls are sound" if use != "citadel" and _worst()[1] >= 0.99 else "The garrison is full" if use == "citadel" and town.t.garrison >= World.CAP[town.t.type] else ""
		"poor": return "Nobody is looking for you here" if Law.wanted(f.world, town.t.id).is_empty() else ""
	return ""
func _worst() -> Array: # [which wall, how sound]
	var walls: Array = Siege.fort(f.world, town.t).walls
	var i := 0
	for k in walls.size(): if walls[k] < walls[i]: i = k
	return [i, walls[i] if not walls.is_empty() else 1.0]

func _favour(use: String) -> void:
	var t: Dictionary = town.t
	var q := Quarters.own(t, use)
	if use == "merchants" and not G.pay(150): return
	q.used = f.world.s.hour
	match use:
		"merchants":
			q.stall = true
			G.say("A third of a stall, a quarter of the awning, and an opinion on every sale. It pays by the day.", Color.GOLD)
		"citadel":
			var n := minf(14.0 + 8.0 * t.type, World.CAP[t.type] - t.garrison)
			t.garrison += n
			Seats.mark(f.world, "aid", t.id, "you talked %d more onto its walls" % n)
			G.say("%d more on the walls of %s by nightfall. Somebody's mother looks at you." % [n, t.name], Color.LIGHT_GREEN)
		"crafts", "yard":
			var walls: Array = Siege.fort(f.world, t).walls
			var i: int = _worst()[0]
			walls[i] = minf(walls[i] + 0.35, 1.0)
			Seats.mark(f.world, "mend", t.id, "you had its worst wall mended")
			G.did("works")
			G.say("Ladders, mortar, and a good deal of advice. The worst of the wall stands at %d%% now." % (walls[i] * 100), Color.LIGHT_GREEN)
		"temple", "chapel":
			G.hero.hp = G.hero.st("max_hp")
			G.hero.mp = G.hero.st("max_mp")
			for r in G.hero.h.retinue: r.hp = 1.0
			G.pass_time(2.0)
			G.say("They will not hear of payment. They will hear about how you got every one of the scars.", Color.LIGHT_GREEN)
		"gardens": G.say("Tea with nine people who matter, and one who will. +%d influence" % G.gain_influence(9.0), Color.LIGHT_GREEN)
		"poor":
			q.eyes = f.world.s.hour
			Law.close(f.world, Law.wanted(f.world, t.id), "cold")
			G.say("By evening nobody in %s can agree on your height." % t.name, Color.KHAKI)

# ---------------------------------------------------------------- things done standing still
func _paid(need: Dictionary, by: float, gold: float, words_: String, mood := 0.04) -> void:
	var one := Quarters.done(f.world, need, by, mood)
	G.hero.gain("command", 18.0, f.world)
	var got := G.earn(gold) if gold > 0.0 else 0
	G.say(words_ + ("  +%d gold" % got if got > 0 else ""), Color.LIGHT_GREEN)
	if one:
		G.say("%s counts you as one of its own" % ward(need.use).name, Color.GOLD)
		G.hero.refresh(f.world)
	var p := voice(need.use)
	if not p.is_empty(): Folk.remember(f.world, p, "You helped us when nobody had asked you to.", 12.0)

func _feed(need: Dictionary, how: String) -> void:
	match how:
		"gold": if not G.pay(35): return
		"grain":
			G.hero.h.grain -= 20
			town.t.food = minf(town.t.food + 4.0, Logistics.STORAGE[town.t.type])
		"influence": G.hero.h.influence -= 6.0
	G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + (2.0 if how != "influence" else 0.0)
	_paid(need, 24.0, 0.0, "Forty people eat. Somebody starts to sing and is asked to stop." if how != "influence" else "The cellar is opened. Its owner watches every ham go by.", 0.05)
	G.did("bury") if how == "grain" and need.use in ["temple", "chapel"] else G.did("speak", str(need.seed))

func _judge(need: Dictionary, say: Array) -> void:
	var r: Dictionary = say[2]
	if r.get("gold", 0.0) < 0.0 and not G.pay(int(-r.gold)): return
	G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + r.get("honour", 0.0)
	G.did("speak", str(need.seed))
	_paid(need, r.like, r.get("gold", 0.0), say[1], r.get("mood", 0.01))

func _start(what: Callable, need: Dictionary) -> void:
	_end()
	G.ui.close()
	what.call(need)

# ---------------------------------------------------------------- a thief in the lanes
func _prowl() -> void:
	if not Quarters.open_at("thief", f.world.s.hour): return
	for w in town.plan.wards:
		var need := Quarters.need(f.world, town.t.id, w.use)
		if need.get("kind", "") != "thief" or _me().distance_to(w.c) > w.r + 30.0: continue
		var a := _somebody(court(w), need.seed, Color(0.13, 0.13, 0.17), 1.0, false)
		_cast.append(a)
		job = {"kind": "thief", "use": w.use, "need": need, "idle": true, "a": a, "wind": 7.0, "left": 80.0, "tick": _chase, "spots": func() -> Array: return []}
		return

func _chase(dt: float) -> void:
	var a: Actor = job.a
	if not is_instance_valid(a): return _end()
	var d: float = a.position.distance_to(f.player.position)
	if job.idle:
		if d > 75.0 or not Quarters.open_at("thief", f.world.s.hour): return _end()
		if d > (5.0 if f.player.walking or G.hero.st("stealth") > 0.3 else 16.0): return
		job.idle = false
		G.say("Somebody drops a lockpick, looks at you, and runs", Color.SALMON)
		_sign("Thief", Vector2.ZERO, 2.5, a)
		_bolt()
	if d < 2.1:
		job["tick"] = func(_dt: float) -> void: # turn your back on them and they are off
			if G.ui.panel.visible: return
			G.say("You look round for a moment, and there is nobody there.", Color.GRAY)
			Quarters.own(town.t, job.use).last = job.need.period
			_end()
		a.post = a.position
		G.ui.open_deeds("The end of the lane", func() -> String: return "%s, out of breath. Young. The sack has a clock in it, and it strikes." % _child_name(job.need) if not job.is_empty() else "They are gone.", _caught)
		return
	job.left -= dt
	job.wind -= dt
	a.stride = 8.4 if job.wind > 0.0 else 4.5 # nobody can run for ever
	if job.wind < -2.6: job.wind = 6.0
	if a.position.distance_to(a.post) < 2.5 or job.get("turn", 0.0) <= 0.0: _bolt()
	job["turn"] = job.get("turn", 0.0) - dt
	if job.left <= 0.0 or d > 70.0:
		G.say("They are over a wall and gone. There will be another night.", Color.GRAY)
		Quarters.own(town.t, job.use).last = job.need.period
		_end()

func _bolt() -> void: # away from you, by streets, and never into a corner if it can be helped
	var a: Actor = job.a
	var best: Vector3 = a.position
	var bs := -INF
	var to: Array = town.plan.wards.map(court) + range(4).map(func(g): return town.plan.axis(g) * town.plan.rad * 0.7) + [town.plan.well * 1.5]
	for q in to:
		var p := at(q)
		if p.distance_to(a.position) < 8.0: continue
		var way: Vector3 = town.way(a.position, p) - a.position
		var from: Vector3 = f.player.position - a.position
		var score := p.distance_to(f.player.position) - 0.4 * p.distance_to(a.position) - 40.0 * maxf(way.normalized().dot(from.normalized()), 0.0) + randf() * 6.0
		if score > bs:
			bs = score
			best = p
	a.post = best
	job["turn"] = 4.0

func _caught() -> Array:
	if job.is_empty(): return []
	var need: Dictionary = job.need
	var out := []
	var put := func(text: String, note: String, what: Callable, block := "") -> void: out.append({"text": text, "note": note, "block": block, "do": func():
		G.ui.close()
		what.call()
		_end()})
	put.call("Walk them to the watch", "", func():
		Quarters.like(f.world, town.t.id, "poor", -8.0) if not ward("poor").is_empty() else false
		G.did("enforce")
		_paid(need, 24.0, 45.0 + 20.0 * town.t.type, "The watch is delighted, and claims it was nine different people."))
	put.call("Take the sack back and let them go", "", func():
		if not ward("poor").is_empty(): Quarters.like(f.world, town.t.id, "poor", 14.0)
		G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 2.0
		_paid(need, 18.0, 0.0, "They are gone before you have finished being kind. The clock goes home."))
	put.call("Keep the sack", "Nobody is looking.", func():
		Quarters.own(town.t, need.use).last = need.period
		Quarters.like(f.world, town.t.id, need.use, -6.0)
		G.hero.h["honour"] = G.hero.h.get("honour", 0.0) - 4.0
		G.did("pocket", str(need.seed))
		G.say("+%d gold, and a clock" % G.earn(70.0 + 40.0 * town.t.type), Color.GOLD))
	return out

# ---------------------------------------------------------------- a child who is not afraid of anything
func _child(need: Dictionary) -> void:
	var w := _elsewhere(need)
	var q: Vector2 = court(w)
	var greens: Array = town.plan.greens.filter(func(g): return g.c.distance_to(w.c) < w.r + 14.0)
	if not greens.is_empty(): q = greens[need.seed / 17 % greens.size()].c
	q = _open(q)
	var a := _somebody(q, need.seed, Color(0.62, 0.32, 0.26), 0.62, false)
	_cast.append(a)
	G.say("%s. Look near %s." % [_child_name(need), w.name], Color.KHAKI)
	job = {"kind": "child", "use": need.use, "need": need, "a": a, "with": false, "tick": _lead, "spots": func() -> Array:
		return [] if job.with else [{"pos": a.position, "r": 3.0, "label": "Hold out a hand to " + _child_name(need), "do": func():
			job["with"] = true
			G.say("\"I was not lost. I knew where I was the whole time.\"", Color.WHEAT)
			_sign("Take %s home" % _child_name(need), court(ward(need.use)))}]}

func _lead(_dt: float) -> void:
	var a: Actor = job.a
	if not is_instance_valid(a): return _end()
	if not job.with: return
	a.stride = 5.6
	var d: float = a.position.distance_to(f.player.position)
	a.post = f.player.position if d > 2.6 else a.position
	if a.position.distance_to(at(court(ward(job.use)))) < 6.0:
		var need: Dictionary = job.need
		_paid(need, 26.0, 0.0, "There is shouting, and then there is not. Somebody cuts you a very large piece of cake.", 0.04)
		_end()

# ---------------------------------------------------------------- glass
func _parcel(need: Dictionary) -> void:
	var from := court(ward(need.use))
	var far := []
	for i in town.homes.size(): if (town.homes[i] - at(from)).length() > town.plan.rad * 0.7: far.append(i)
	if far.is_empty(): far = range(town.homes.size())
	var door: int = far[need.seed / 19 % far.size()]
	var q: Vector3 = town.homes[door] - town._org
	var length: float = from.distance_to(Vector2(q.x, q.z))
	_sign("Deliver here", Vector2(q.x, q.z), 3.4)
	G.say("Carry it as you would an argument: steadily, and to the right door", Color.KHAKI)
	job = {"kind": "parcel", "use": need.use, "need": need, "whole": 1.0, "left": 25.0 + length * 0.75, "hp": G.hero.hp, "tick": _carry, "spots": func() -> Array:
		return [{"pos": town.homes[door], "r": 3.4, "label": "Hand over the parcel (%s)" % _state(), "do": func():
			var k: float = job.whole
			G.did("contract")
			_paid(need, 8.0 + 18.0 * k, (30.0 + 14.0 * town.t.type) * k, "Not a scratch on it. They look almost disappointed." if k > 0.9 else "It rattles. They pay for the parts that do not." if k > 0.35 else "They pour it out on the step and look at it.", 0.01 + 0.02 * k)
			_end()}]}
func _state() -> String: return "whole" if job.whole > 0.9 else "chipped" if job.whole > 0.35 else "in pieces"
func _carry(dt: float) -> void:
	var was := _state()
	var v := Vector2(f.player.vel.x, f.player.vel.z).length()
	if f.player.mounted: job.whole -= dt * 0.10
	elif v > 7.0: job.whole -= dt * 0.075
	if f.player.airborne and not job.get("air", false): job.whole -= 0.2
	job["air"] = f.player.airborne
	if G.hero.hp < job.hp - 1.0: job.whole -= 0.25
	job.hp = G.hero.hp
	job.whole = maxf(job.whole, 0.0)
	if _state() != was: G.say("Something in the parcel goes tink", Color.SALMON)
	job.left -= dt
	if job.left < 0.0:
		G.say("They have bought somebody else's. You take the parcel back.", Color.GRAY)
		Quarters.own(town.t, job.use).last = job.need.period
		Quarters.like(f.world, town.t.id, job.use, -3.0)
		_end()

# ---------------------------------------------------------------- fire
func _fire(q: Dictionary) -> void:
	var near: Array = town.plan.plots.filter(func(p): return p.use in ["house", "shop", "workshop", "hovel"] and p.pos.distance_to(_me()) > 16.0 and p.pos.distance_to(town.plan.well) < town.plan.rad * 0.62)
	if near.is_empty(): return
	town.t["fire"] = q.day
	var p: Dictionary = near[q.seed / 23 % near.size()]
	var w := {}
	for x in town.plan.wards: if w.is_empty() or x.c.distance_to(p.pos) < w.c.distance_to(p.pos): w = x
	var root := Node3D.new()
	root.position = Vector3(p.pos.x, 0, p.pos.y)
	town.add_child(root)
	_signs.append(root)
	var top: float = town.paint.height(p)
	var side := Basis(Vector3.UP, p.rot)
	f.ambience.blaze(root, Vector3.UP * (top + 0.8), 0.9)
	var soot := MB.new()
	var front: float = town.paint.face(p)
	var tongues := []
	for i in 3:
		var x: float = (i - 1) * p.w * 0.31
		var h: float = top * (0.52 + 0.08 * (i % 2))
		var c := side * Vector3(x, h, front + 0.16)
		var last := []
		for k in 9: # what the smoke has done to the wall: wide at the window, ragged above
			var a: float = PI * k / 8.0
			var e := c + side * Vector3(cos(a) * 0.95, sin(a) * (2.0 if k % 2 else 1.45), 0.0)
			if not last.is_empty(): soot.tri(c, last[0], e, c - side * Vector3(0, 0, 1), Color(0.10, 0.08, 0.075))
			last = [e]
		tongues.append(_tongue(root, c + side * Vector3(0, -0.2, 0.12), p.rot, 1.0))
		tongues.append(_tongue(root, side * Vector3((i - 1) * p.w * 0.24, top + 0.2 - absi(i - 1) * 0.5, (i - 1) * p.d * 0.22 + 0.4), p.rot + i, 1.35))
		f.ambience.flame(root, c + side * Vector3(0, 0.2, 0.3), 2.2, false)
	f.ambience.smoke(root, side * Vector3(0, top * 0.8, p.d * 0.5 + 0.5), 2.2, 0.8)
	root.add_child(soot.node())
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.omni_range = 22.0
	light.light_energy = 3.0
	light.position = side * Vector3(0, top * 0.7, p.d * 0.5 + 2.5)
	root.add_child(light)
	var door: Vector2 = p.pos + Vector2(sin(p.rot), cos(p.rot)) * (p.d * 0.5 + 2.6)
	var well: Vector2 = town.plan.well
	_sign("Fire", p.pos, top + 5.0)
	_sign("Water", well, 3.0)
	job = {"kind": "fire", "use": w.use, "need": {"kind": "fire", "seed": q.seed, "use": w.use, "sid": town.t.id, "period": Quarters.rec(town.t, w.use).last}, "heat": 0.6, "line": false, "wet": false, "root": root, "tongues": tongues, "light": light, "door": door, "tick": _burn, "spots": _fire_spots}
	for i in 4:
		var a := _somebody(well.lerp(door, i * 0.3), q.seed + i, Color.from_hsv(i * 0.23, 0.3, 0.5), 1.0, false)
		a.stride = 5.2
		a.set_meta("out", i % 2 == 0)
		_cast.append(a)
	Sfx.play("command")
	G.say("Bells. Fire in %s! Bring water from the well" % w.name, Color.ORANGE)

static var _flames: ArrayMesh
func _tongue(root: Node3D, q: Vector3, yaw: float, size: float) -> Node3D: # a flame cut from three colours
	if _flames == null:
		var b := MB.new()
		var glow := StandardMaterial3D.new()
		glow.vertex_color_use_as_albedo = true
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		var m := b.surface(glow)
		for k in 3:
			var c: Color = [Color(0.93, 0.27, 0.07), Color(1.0, 0.56, 0.12), Color(1.0, 0.88, 0.42)][k]
			var w: float = [0.78, 0.52, 0.28][k]
			for turn in 3:
				var out := Vector3(cos(turn * PI / 3.0), 0, sin(turn * PI / 3.0))
				var z := Vector3(0, 0, k * 0.10)
				for peak in [[-0.62, 1.15], [0.12, 1.95], [0.68, 0.95]]:
					var tip: Vector3 = out * peak[0] * w + Vector3.UP * peak[1] * (1.0 - k * 0.24) + z
					m.tri(out * (peak[0] - 0.42) * w + z, out * (peak[0] + 0.42) * w + z, tip, Vector3(0, 0, -9), c)
		_flames = b.mesh()
	var n := MeshInstance3D.new()
	n.mesh = _flames
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = q
	n.rotation.y = yaw
	var hold := Node3D.new()
	hold.scale = Vector3.ONE * size
	hold.position = q
	n.position = Vector3.ZERO
	hold.add_child(n)
	root.add_child(hold)
	return n

func _fire_spots() -> Array:
	var out := []
	if not job.wet: out.append({"pos": at(town.plan.well), "r": 4.2, "label": "Fill a bucket", "do": func():
		job["wet"] = true
		Sfx.play("step")})
	else: out.append({"pos": at(job.door), "r": 6.0, "label": "Throw it on the fire", "do": func():
		job["wet"] = false
		_douse(0.2)})
	if not job.wet and G.hero.lvl("frost") >= 5 and G.hero.mp >= 40.0: out.append({"pos": at(job.door), "r": 6.0, "label": "Breathe frost over the roof (40 mana)", "do": func():
		G.hero.mp -= 40.0
		G.hero.gain("frost", 25.0, f.world)
		_douse(0.3)})
	elif not job.wet and not job.line: out.append({"pos": at(job.door), "r": 6.0, "label": "Shout them into a line", "do": func():
		job["line"] = true
		Sfx.play("command")
		G.hero.gain("command", 20.0, f.world)
		G.say("A line forms, mostly out of surprise. The buckets start to move.", Color.WHEAT)})
	return out

func _douse(k: float) -> void:
	job.heat -= k
	Sfx.play("frost")
	f.sparks.burst(at(job.door) + Vector3.UP * 2.5, Color(0.8, 0.86, 0.9), 22, 3.5, "dust", 1.2)

func _burn(dt: float) -> void:
	job.heat += dt * (0.0065 - (0.009 if job.line else 0.002) - (0.006 if f.world.logistics.weather() in [1, 3] else 0.0))
	if is_instance_valid(job.root): for n in job.root.get_children(): if n is GPUParticles3D: n.amount_ratio = clampf(job.heat * 1.2, 0.1, 1.0)
	var now := Time.get_ticks_msec() * 0.001
	for i in job.tongues.size(): # they jump, and shrink as the water tells
		var k: float = clampf(job.heat * 1.5, 0.15, 1.3)
		job.tongues[i].scale = Vector3(k * (1.0 + 0.10 * sin(now * 9.0 + i * 2.0)), k * (1.0 + 0.24 * sin(now * 13.0 + i * 1.7)), k)
	job.light.light_energy = (2.0 + 0.8 * sin(Time.get_ticks_msec() * 0.013)) * clampf(job.heat * 1.5, 0.2, 1.4)
	for a in _cast:
		if not is_instance_valid(a): continue
		var out: bool = a.get_meta("out")
		a.post = at(job.door if out else town.plan.well + (job.door - town.plan.well).normalized() * 2.6)
		if a.position.distance_to(a.post) < 2.6: a.set_meta("out", not out)
	if job.heat <= 0.0:
		var need: Dictionary = job.need
		G.did("bridge")
		_paid(need, 30.0, 0.0, "It hisses and goes black. Everyone sits down in the street where they are. Somebody brings beer.", 0.06)
		_end()
	elif job.heat >= 1.0:
		town.t["mood"] = maxf(town.t.get("mood", 0.5) - 0.05, 0.0)
		G.say("The roof goes in. They got the family out, and the family's goat.", Color.SALMON)
		_end()
