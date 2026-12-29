class_name Prowl extends RefCounted
## Doors, eyes and ears. Which door you stand at and how it might open; who is watching while you do what you should not; and what happens when they are sure.
## Inside a house, Interior has the rooms and the people. This has your hands, the noise you make, and the alarm.
const REACH := 2.3
const SIGHT := 13.0
const LOUD := {"walk": 0.0, "run": 0.045, "sprint": 0.20}
const SHOUT := 24.0              # seconds until the watch is at the door
const NIGHT := [20.5, 5.5]
const WATCH := 1.35              # how much sharper the night watch looks

var f: Node3D
var busy := {}                   # what your hands are doing: {text, left, secs, at, bad, done}
var eyes := {}                   # actor: how sure they are, 0 to 1
var worst := 0.0
var loud := 0.0                  # the last noise, for the screen
var alarm := -1.0
var where := Vector3.INF         # outdoors: the door it happened at
var saw := {}                    # {pid, face}: who has seen you, once somebody has
var facing := {}                 # the one who has just caught you, while you talk
var patrol: Array = []           # the night watch
var _marks := {}                 # actor: what hangs over their head
var _doors := {}                 # town: [{i, at}]
var _homes := {}                 # town: {plot: household}
var _near: Array = []
var _at := 0.0
var _step := 0.0
var _beat := {}
var _waves := 0
var _guest := {}                 # "sid:i": until when you are a guest there
var _lantern: OmniLight3D

func _init(field: Node3D) -> void: f = field
func house() -> Interior: return f.dungeon as Interior

# ---------------------------------------------------------------- doors
func homes(sid: int) -> Dictionary:
	if not _homes.has(sid):
		var t: Dictionary = f.world.s.setts[sid]
		var got := Houses.addresses(f.world, t, f.town_plan(t))
		var out := {}
		for hh in got: out[got[hh]] = hh
		_homes[sid] = out
	return _homes[sid]
func of(sid: int, i: int) -> Dictionary:
	var t: Dictionary = f.world.s.setts[sid]
	return Houses.of(f.world, t, f.town_plan(t), i, homes(sid))
func doors(town: Town) -> Array: # [{i, at: in front of it, from the middle of the town}]
	var sid: int = town.t.id
	if not _doors.has(sid):
		var out := []
		for i in town.plan.plots.size():
			var p: Dictionary = town.plan.plots[i]
			if Houses.kind_of(p) == "": continue
			out.append({"i": i, "at": p.pos + Vector2(sin(p.rot), cos(p.rot)) * (p.d / 2.0 + 0.75)})
		if town.plan.keep != Vector2.INF: out.append({"i": Houses.SEATS.keep, "at": town.plan.keep - town.plan.keep.normalized() * 8.6})
		_doors[sid] = out
	return _doors[sid]

func spots() -> Array:
	var out := []
	if busy.is_empty() and f.player.walking and not f.player.mounted: for a: Actor in f.actors: # behind somebody, quietly
		if a == f.player or a.dead or not a.calm or a.leader == f.player or a.position.distance_to(f.player.position) > 1.9 or f.world.s.hour < a.get_meta("robbed", -99.0) + 24.0: continue
		if (-a.basis.z).dot((f.player.position - a.position).slide(Vector3.UP).normalized()) < 0.1: out.append({"pos": a.position, "r": 3.0, "label": "Try the pocket of %s" % (Folk.person(f.world, a.pid).name if a.pid >= 0 else a.title.to_lower() if a.side >= 0 and a.title != "" else "a guard" if a.side >= 0 else "whoever this is"), "do": pocket.bind(a)})
	for d in _near:
		var h := of(d.sid, d.i)
		var t: Dictionary = f.world.s.setts[d.sid]
		var name_ := Houses.title(f.world, t, h)
		out.append({"pos": Vector3(d.pos.x, f.player.position.y, d.pos.z), "r": 1.7, "label": name_.left(1).to_upper() + name_.substr(1), "do": open_door.bind(d.sid, d.i)})
	return out

func _look_for_doors() -> void:
	_near.clear()
	if f.dungeon or f.live or f.player.mounted or f.player.dead: return
	for sid in f.towns:
		var town: Town = f.towns[sid]
		if town.t.battle >= 0 or town.position.distance_to(f.player.position) > town.plan.rad + 30.0: continue
		var me := Vector2(f.player.position.x - town.position.x, f.player.position.z - town.position.z)
		for d in doors(town): if me.distance_squared_to(d.at) < REACH * REACH: _near.append({"sid": sid, "i": d.i, "pos": town.position + Vector3(d.at.x, 0, d.at.y)})

func shut(sid: int, service: Dictionary) -> void: # a hall, shop or school after hours
	open_door(sid, Houses.SEATS.get(service.kind, Houses.FAR))

func open_door(sid: int, i: int) -> void:
	var w: World = f.world
	var t: Dictionary = w.s.setts[sid]
	var h := of(sid, i)
	var name_ := Houses.title(w, t, h)
	where = f.player.position
	G.ui.open_deeds(name_.left(1).to_upper() + name_.substr(1), _door_words.bind(t, h), _door_deeds.bind(t, h))

func _door_words(t: Dictionary, h: Dictionary) -> String:
	var w: World = f.world
	if h.trouble == "quiet": return "The door is open. There is nothing in it but the marks where the furniture was."
	if h.trouble != "": return Houses.TROUBLES[h.trouble]
	var out := "%s on the door%s. " % [Locks.title(h.grade).left(1).to_upper() + Locks.title(h.grade).substr(1), ", and it is new" if Houses.rec(t, h.i).get("lock", 0) > 0 else ""]
	if h.kind == "keep": out += "There is a light in the slit above it. "
	if Houses.public(h, w.s.hour): return out + "It stands open: they are at work, and anybody may look in."
	if _has_key(t, h): out += "You have the key to it in your pocket. "
	if G.craft("larceny") >= 1:
		var who := Houses.inside(w, t, h)
		var up := who.filter(func(p): return not p.asleep).size()
		out += "You stand still and listen. " + ("Nobody is in." if who.is_empty() else "%d asleep, by the sound of it." % who.size() if up == 0 else "%d in there, and %s awake." % [who.size(), "all of them" if up == who.size() else str(up)])
	return out.strip_edges() + (" Somebody in the street could see you here." if _watchers() > 0 else "")

func _watchers() -> int: return f.actors.filter(func(a): return a.calm and not a.dead and a != f.player and a.leader != f.player and a.position.distance_to(f.player.position) < SIGHT).size()
func _has_key(t: Dictionary, h: Dictionary) -> bool: return "%d:%d" % [t.id, h.i] in G.hero.h.get("keys", [])

func _door_deeds(t: Dictionary, h: Dictionary) -> Array:
	var out := []
	var w: World = f.world
	var put := func(text: String, what: Callable, note := "", block := "") -> void: out.append({"text": text, "do": func():
		G.ui.close()
		what.call(), "note": note, "block": block})
	if t.battle >= 0: return []
	var here: String = "%d:%d" % [t.id, h.i]
	if h.trouble != "" or Houses.public(h, w.s.hour): put.call("Go in", enter.bind(t, h, "open"))
	elif w.s.hour < _guest.get(here, -1.0): put.call("Go back in", enter.bind(t, h, "guest"))
	else:
		var night: bool = fmod(w.s.hour, 24.0) >= 22.0 or fmod(w.s.hour, 24.0) < 6.5
		if not h.kind in ["barracks", "keep", "hall", "store", "school"]: put.call("Knock", knock.bind(t, h), "At this hour?" if night else "")
		if _has_key(t, h) or w.s.hour < Houses.rec(t, h.i).get("ajar", -1.0): put.call("Let yourself in", enter.bind(t, h, ""), "The key turns without a sound." if _has_key(t, h) else "It is still open, as you left it.")
		var n := Locks.carried(G.hero.h)
		put.call("Pick the lock", pick.bind(t, h), "%d picks. The street goes on behind you while you work." % n, "You have no picks left. A fence sells them, and so do most merchants" if n < 1 else "")
		put.call("Let your hands do it (%d%%)" % (Locks.odds(G.pick_odds(), h.grade) * 100), pick_blind.bind(t, h), "%d minutes at the door, and one try." % Locks.minutes(h.grade), "You have no picks left" if n < 1 else "")
		put.call("Put your shoulder to it (%d%%)" % (Locks.force_odds(G.hero.h.attrs.might, h.grade) * 100), force.bind(t, h), "Quick, and everybody in the house will know.")
	return out

func enter(t: Dictionary, h: Dictionary, welcome: String) -> void:
	var town: Town = f.towns.get(t.id)
	var at: Vector2 = f.flat(f.player.position)
	if welcome == "": Houses.own(t, h.i)["ajar"] = f.world.s.hour + 3.0
	var was := loud
	f.enter_house({"pos": at, "kind": "house", "name": Houses.title(f.world, t, h), "seed": h.seed, "tier": t.type, "theme": t.theme, "cleared": -1.0, "house": h, "welcome": welcome, "town": town})
	eyes.clear()
	if was > 0.6 and house(): house().hear(house().entry, 1.3)

func knock(t: Dictionary, h: Dictionary) -> void:
	var w: World = f.world
	Sfx.play("knock")
	var who := Houses.inside(w, t, h).filter(func(p): return not p.guard)
	if who.is_empty(): return G.say("Nobody comes. The house sounds empty", Color.WHEAT)
	if who.all(func(p): return p.asleep):
		noise(f.player.position, 0.5)
		return G.say("A window opens. \"Do you know what time it is?\"", Color.SALMON)
	var p: Dictionary = who.filter(func(x): return not x.asleep)[0]
	var like := 0.0
	if h.ward >= 0: like = Quarters.rec(t, f.town_plan(t).wards[h.ward].use).like * 0.6 if h.ward < f.town_plan(t).wards.size() else 0.0
	if p.pid >= 0: like += Folk.person(w, p.pid).regard
	if Houses.did(t, h.i, "leave") > 0.0: like += 30.0
	like += G.hero.h.get("honour", 0.0) * 0.3 + G.craft("speech") * 5.0 + G.hero.h.attrs.presence * 1.5 - (18.0 if w.at_war(t.owner, G.nation()) else 0.0)
	if not Law.wanted(w, t.id).is_empty(): like -= 30.0
	var roll := Chamber.roll(w, ["knock", t.id, h.i, int(w.s.hour / 24.0)]).randf_range(-14.0, 14.0)
	if like + roll > 12.0:
		_guest["%d:%d" % [t.id, h.i]] = w.s.hour + 3.0
		G.say("%s opens. \"Oh, it is you. Come in, mind the step.\"" % p.name, Color.LIGHT_GREEN)
		enter(t, h, "guest")
	else: G.say("%s opens it as far as the chain goes. \"We have everything we need, thank you.\"" % p.name, Color.WHEAT)

# ---------------------------------------------------------------- locks
func skill() -> Dictionary: return {"larceny": G.craft("larceny") + maxi(Brotherhoods.rank(G.hero.h, "quiet"), 0) / 2, "shadow": G.hero.lvl("shadow")}
func pick(t: Dictionary, h: Dictionary) -> void:
	where = f.player.position
	_waves = 0
	G.ui.lockpick.begin(Locks.make(hash([h.seed, Houses.rec(t, h.i).get("lock", 0)]), h.grade, skill()), "The door", _opened.bind(t, h))
func _opened(t: Dictionary, h: Dictionary) -> void:
	G.hero.gain("shadow", 8.0 + 9.0 * h.grade, f.world)
	if Crafts.learn(G.hero.h, "larceny", 3.0 + 4.0 * h.grade, "lock-%d:%d" % [t.id, h.i], f.world.s.hour): G.say("Larceny: rank %d" % G.craft("larceny"), Color.GOLD)
	enter(t, h, "")
func pick_blind(t: Dictionary, h: Dictionary) -> void:
	where = f.player.position
	G.pass_time(Locks.minutes(h.grade) / 60.0)
	if G.rng.randf() < Locks.odds(G.pick_odds(), h.grade): return _opened(t, h)
	G.hero.h["picks"] = Locks.carried(G.hero.h) - 1
	Sfx.play("snap")
	noise(f.player.position, 0.6)
	G.say("The pick snaps, and the lock stays as it was", Color.SALMON)
	_seen_at_door()
func force(t: Dictionary, h: Dictionary) -> void:
	where = f.player.position
	Sfx.play("boom")
	noise(f.player.position, 1.0)
	f.player.shake = 0.6
	if G.rng.randf() < Locks.force_odds(G.hero.h.attrs.might, h.grade):
		_seen_at_door()
		enter(t, h, "")
	else:
		G.say("The door holds. Your shoulder has an opinion about it", Color.SALMON)
		_seen_at_door()
func _seen_at_door() -> void: # a single look round, for what is done in one go
	var got := G.witness(f.player.position)
	if got.seen: _sure({"pid": got.pid, "face": got.face})

# ---------------------------------------------------------------- inside: what your hands do
func start(d: Interior, x: Dictionary) -> void:
	var a: Dictionary = Houses.ACTS[x.act]
	var w: World = f.world
	if a.has("lock") and Houses.rec(d.t, d.h.i).get("cracked", -9999.0) < w.s.hour - Houses.AGAIN:
		if Locks.carried(G.hero.h) < 1: return G.say("You have no picks left", Color.SALMON)
		G.ui.lockpick.begin(Locks.make(hash([d.h.seed, x.act, int(w.s.hour / 240.0)]), a.lock, skill()), "The strongroom" if x.act == "vault" else "The strongbox", func():
			Houses.own(d.t, d.h.i)["cracked"] = w.s.hour
			G.hero.gain("shadow", 10.0 * a.lock, w)
			start(d, x))
		return
	var secs: float = a.secs / (1.0 + (0.06 * G.craft("larceny") if a.bad else 0.0))
	busy = {"text": a.text, "left": secs, "secs": secs, "at": f.player.position, "bad": a.bad, "done": _finish.bind(d, x.act)}

func _finish(d: Interior, act: String) -> void:
	if not is_instance_valid(d) or f.dungeon != d: return
	var w: World = f.world
	var hero: Dictionary = G.hero.h
	var o := Houses.act(w, d.t, d.h, act, hero)
	var bad: bool = Houses.ACTS[act].bad and d.h.trouble == ""
	hero.gold = maxi(hero.gold + int(o.gold), 0)
	var got := []
	if int(o.gold) != 0: got.append("%+d gold" % int(o.gold))
	for g in o.goods:
		if Swag.take(w, hero, g):
			got.append(g.name)
			if bad: d.took.goods.append(g)
			else: g["nation"] = -1 # nobody is looking for this
		else: o.text += ". There was more than you could carry"
	if o.has("item"):
		var it := DB.make_item(G.rng, d.t.theme, clampi(d.t.type + hero.level / 8, 0, 4))
		hero.bag.append(it)
		got.append(it.name)
		if bad: o.worth += it.value * 0.4
	G.say("%s%s" % [o.text, "  (%s)" % ", ".join(got) if not got.is_empty() else ""], Color.GOLD if not got.is_empty() else Color.KHAKI)
	if bad:
		d.took.gold += maxf(o.gold, 0.0)
		d.took.worth += o.worth
		d.took.n += 1
		if o.worth > 0.0 and d.took.n == 1 or o.worth > 60.0: G.did("burgle", "%d:%d" % [d.t.id, d.h.i])
		G.hero.gain("shadow", 14.0 + o.worth * 0.12, w)
	if o.has("honour"): hero["honour"] = hero.get("honour", 0.0) + o.honour
	if o.has("grain"): hero["grain"] = hero.get("grain", 0) + o.grain
	if o.has("mana"): G.hero.mp = G.hero.st("max_mp")
	if o.has("craft"): G.did(o.craft, "house-%d" % d.h.i)
	if o.has("xp"): G.hero.gain(o.xp[0], o.xp[1], w)
	if o.has("influence"): G.say("+%d influence" % G.gain_influence(o.influence), Color.LIGHT_GREEN)
	if o.has("mark"): Seats.mark(w, o.mark[0], d.t.id, o.mark[1])
	if act == "leave" and d.h.ward >= 0 and d.town and d.h.ward < d.town.plan.wards.size(): Quarters.like(w, d.t.id, d.town.plan.wards[d.h.ward].use, 4.0)
	Sfx.play("coin" if o.gold != 0.0 else "step")
	d.hear(f.player.position, 0.10)
	if o.has("sleep"):
		f.leave_house()
		G.rest(8.0)
		G.say("Eight hours, and a straw behind your ear", Color.KHAKI)

func lift_key(sid: int, hh: int) -> void: # it was in the same pocket
	for i in homes(sid): if homes(sid)[i] == hh: _give_key(sid, i)
func _give_key(sid: int, i: int) -> void:
	var keys: Array = G.hero.h.get_or_add("keys", [])
	if "%d:%d" % [sid, i] in keys: return
	keys.append("%d:%d" % [sid, i])
	if keys.size() > 12: keys.pop_front()
	G.say("And a key. It fits %s" % Houses.title(f.world, f.world.s.setts[sid], of(sid, i)), Color.KHAKI)

func pocket(a: Actor) -> void: # from behind, at a walk, while they are looking at something else
	busy = {"text": "A hand in a pocket", "left": 1.3, "secs": 1.3, "who": a, "bad": true, "done": func() -> void:
		if not is_instance_valid(a): return
		var who := Folk.person(f.world, a.pid) if a.pid >= 0 else {}
		var odd: float = 0.22 - eyes.get(a, 0.0) * 0.6 - (0.25 if a.side >= 0 else 0.0)
		a.set_meta("robbed", f.world.s.hour)
		if G.rob(who, odd):
			var town: Town = _town_here()
			if town and a.side >= 0: for i in town.plan.plots.size(): if Houses.kind_of(town.plan.plots[i]) == "barracks" and G.rng.randf() < 0.6: return _give_key(town.t.id, i)
			if town and who.is_empty() and a.side < 0 and G.rng.randf() < 0.3:
				var near := doors(town).filter(func(d): return d.i < Houses.FAR and Houses.kind_of(town.plan.plots[d.i]) in ["home", "tall", "shop"] and not homes(town.t.id).has(d.i))
				if not near.is_empty(): _give_key(town.t.id, near[G.rng.randi() % near.size()].i)
		elif who.is_empty():
			where = f.player.position
			_caught(a)}
func _town_here() -> Town:
	for sid in f.towns: if f.towns[sid].position.distance_to(f.player.position) < f.towns[sid].plan.rad + 25.0: return f.towns[sid]
	return null

func marks() -> Array: # the door somebody has paid you to open
	var out := []
	if f.dungeon: return out
	for c in G.hero.h.contracts: if c.type == "lift" and f.towns.has(c.sid) and not Swag.holds(G.hero.h, c):
		var town: Town = f.towns[c.sid]
		for d in doors(town): if d.i == c.i: out.append({"pos": f.flat(town.position + Vector3(d.at.x, 0, d.at.y)), "name": "The door", "col": Color("#b9a2dd")})
	return out
func jobs(t: Dictionary, h: Dictionary) -> Array: return G.hero.h.contracts.filter(func(c): return c.type == "lift" and c.sid == t.id and c.i == h.i and not Swag.holds(G.hero.h, c))
func lift(d: Interior, c: Dictionary) -> void:
	busy = {"text": "Look for " + c.item, "left": 4.0, "secs": 4.0, "at": f.player.position, "bad": true, "done": func() -> void:
		if Swag.full(G.hero.h): return G.say("Your arms are full", Color.SALMON)
		Swag.take(f.world, G.hero.h, {"name": c.item, "worth": 0.0, "sid": c.sid, "nation": d.t.owner, "h": 0.0, "job": c.text})
		d.took.n += 1
		G.say("There it is: %s. Somebody in %s is waiting for it" % [c.item, d.t.name], Color.GOLD)
		Sfx.play("coin")}

func talk(d: Interior, p: Dictionary) -> void:
	if p.who.pid >= 0: return G.ui.open_person(Folk.person(f.world, p.who.pid))
	G.say("\"%s\"" % ["The roof lets in water, but only on my side of the bed", "You have come about the noise. It was not us", "My mother was born in this room. She says it was bigger", "Mind the third stair", "If the war comes here I shall take the clock and nothing else"][absi(hash([p.who.name, d.h.seed])) % 5], Color.KHAKI)

func found_hiding(d: Interior) -> void:
	var w: World = f.world
	var foe: bool = w.at_war(d.t.owner, G.nation())
	var end := func() -> void:
		d.cleared()
		for p in d.people:
			p["fetch"] = true
			p.t = 0.0
	G.ui.open_deeds("Behind the chimney", func() -> String: return "%d people and one blanket. The oldest puts a hand up, as if you had asked something. \"%s\"" % [d.people.size(), "We are from over the river. They count us at the gate, and every week the number has to be right." if foe else "They took our son for the wall. We took him back. We did not think further than that."], func() -> Array:
		return [{"text": "Give them 20 gold, and the name of somebody with a cart", "note": "They will be gone by morning, and the quarter will know who it was.", "block": "" if G.hero.h.gold >= 20 else "You have not got 20 gold", "do": func():
				G.ui.close()
				G.hero.h.gold -= 20
				G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 7.0
				d.t["mood"] = minf(d.t.get("mood", 0.5) + 0.03, 1.0)
				G.say("Nobody says thank you. They fold the blanket", Color.LIGHT_GREEN)
				end.call()},
			{"text": "Give them 10 grain", "note": "", "block": "" if G.hero.h.get("grain", 0) >= 10 else "You have no grain with you", "do": func():
				G.ui.close()
				G.hero.h.grain -= 10
				G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 4.0
				G.say("They stay another week. Somebody puts a pot on, very quietly", Color.LIGHT_GREEN)
				Houses.own(d.t, d.h.i)["fed"] = w.s.hour},
			{"text": "Tell the watch", "note": "There is 40 gold in it.", "block": "", "do": func():
				G.ui.close()
				G.say("+%d gold. You do not look round on the stairs" % G.earn(40, false), Color.GRAY)
				G.hero.h["honour"] = G.hero.h.get("honour", 0.0) - 14.0
				end.call()}])

# ---------------------------------------------------------------- eyes and ears
## How wrong is what you are doing, for whoever sees it? 0 is nothing at all.
func wrong() -> float:
	if G.hero.h.has("cell"): return 0.0 # they already have you
	var hot: bool = not busy.is_empty() and busy.bad or G.ui.lockpick.visible
	var d := house()
	if d:
		if d.welcome == "empty": return 0.0
		return 1.4 if hot and d.trespass(f.player.position) else 1.1 if hot else 1.0 if d.trespass(f.player.position) else 0.0
	return 1.0 if hot else 0.0

func bright(p: Vector3) -> float:
	var d := house()
	if d: return d.bright(p)
	var k := 0.95 if World.daylight(f.world.s.hour) else 0.22
	for sid in f.towns: for l in f.towns[sid]._square_lamps: if f.towns[sid].position.distance_squared_to(p) < 40000.0: k = maxf(k, 0.95 - (f.towns[sid]._org + l).distance_to(p) / 11.0)
	for a in patrol: if is_instance_valid(a): k = maxf(k, 0.9 - a.position.distance_to(p) / 13.0)
	return clampf(k, 0.0, 1.0)

func noise(at: Vector3, much: float, _what := "") -> void:
	loud = maxf(loud, much)
	var d := house()
	if d: return d.hear(at, much)
	for a in f.actors: if a.calm and not a.dead and a != f.player and a.position.distance_to(at) < 18.0 * much and wrong() > 0.0: eyes[a] = maxf(eyes.get(a, 0.0), 0.35 * much)

func _watch(dt: float) -> void: # everybody who might see you
	var me: Player = f.player
	var bad := wrong() if alarm < 0.0 else 0.0
	worst = 0.0
	var lit := -1.0
	for a: Actor in eyes.keys(): if not is_instance_valid(a) or a.dead: eyes.erase(a)
	for a: Actor in f.actors:
		if a == me or a.dead or not a.calm or a.leader == me: continue
		var k: float = eyes.get(a, 0.0)
		var to := me.position - a.position
		to.y = 0.0
		var l := to.length()
		if bad > 0.0 and l < SIGHT and not a.has_meta("settled") and f.clear_line(a.position + Vector3.UP * 1.5, me.position + Vector3.UP * 1.2) and me.veil <= 0.0:
			if lit < 0.0: lit = bright(me.position)
			var ahead := (-a.basis.z).dot(to / maxf(l, 0.01))
			var view := smoothstep(0.05, 0.75, ahead) if l > 1.4 else maxf(smoothstep(0.05, 0.75, ahead), 0.5)
			var gait := 0.6 if me.walking or me.moving < 0.4 else 1.5 if me.moving > 6.0 else 1.0
			var rate := bad * view * pow(1.0 - l / SIGHT, 1.3) * (0.10 + 0.90 * lit) * gait * (1.0 - minf(G.hero.st("stealth"), 0.75)) * 1.55
			if a in patrol: rate *= WATCH
			var coat: Dictionary = G.hero.h.get("coat", {})
			if coat.get("nation", -1) == a.side and a.side >= 0 and coat.until > f.world.s.hour and l > 3.5: rate *= 0.15
			k = k + rate * dt if rate > 0.01 else maxf(k - dt * 0.12, 0.0)
		else: k = maxf(k - dt * (0.12 if bad > 0.0 else 0.5), 0.0)
		if k <= 0.0:
			eyes.erase(a)
			_mark(a, "")
			continue
		var was: float = eyes.get(a, 0.0)
		eyes[a] = k
		worst = maxf(worst, minf(k, 1.0))
		if was < 0.4 and k >= 0.4 and k < 1.0: _wonders(a)
		_mark(a, "!" if k >= 1.0 else "?" if k >= 0.4 else "")
		if k >= 1.0: return _caught(a)

func _mark(a: Actor, text: String) -> void:
	var l: Variant = _marks.get(a)
	if text == "":
		if l != null:
			if is_instance_valid(l): l.queue_free()
			_marks.erase(a)
		return
	if l == null or not is_instance_valid(l):
		l = Label3D.new()
		l.font_size = 64
		l.outline_size = 14
		l.pixel_size = 0.0012
		l.fixed_size = true
		l.no_depth_test = true
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3.UP * 2.25
		a.add_child(l)
		_marks[a] = l
	l.text = text
	l.modulate = Color("#e8603c") if text == "!" else Color("#f1d489")

func _wonders(a: Actor) -> void: # half sure: they stop, turn, and come to look
	Sfx.play("pin")
	var to: Vector3 = f.player.position - a.position
	a.rotation.y = atan2(-to.x, -to.z)
	var d := house()
	if d: for p in d.people: if p.a == a and not p.gone:
		p.look = f.player.position
		p.t = 1.0

func _caught(a: Actor) -> void:
	eyes[a] = 0.0
	var d := house()
	_drop_hands()
	_mark(a, "!")
	var p := {}
	if d: for x in d.people: if x.a == a: p = x
	if d and not p.is_empty() and p.who.guard and f.world.at_war(d.t.owner, G.nation()): return _to_arms(d)
	facing = {"a": a, "p": p, "guard": a.side >= 0, "pid": p.who.pid if not p.is_empty() else a.pid, "name": p.who.name if not p.is_empty() else a.title if a.title != "" else "Somebody"}
	saw = {"pid": facing.pid, "face": f.player.position.distance_to(a.position) < 6.0}
	G.ui.open_deeds("\"What are you doing?\"", _caught_words, _caught_deeds)

func _drop_hands() -> void:
	busy = {}
	if G.ui.lockpick.visible: G.ui.lockpick.end()

func _to_arms(d: Interior) -> void: # guards of an enemy do not ask
	G.say("\"Swords!\"", Color.TOMATO)
	for p in d.people:
		if p.asleep: d.rouse(p, f.player.position)
		if p.who.guard and is_instance_valid(p.a) and not p.gone:
			p.a.calm = false
			p.a.aggro = 30.0
	_sure({"pid": -1, "face": true})

func _talk_odds() -> float:
	var d := house()
	var o: float = 0.34 + 0.06 * G.craft("speech") + 0.012 * G.hero.h.attrs.presence
	if d and d.took.n > 0: o -= 0.30
	if facing.get("guard", false): o -= 0.18
	if G.hero.h.get("coat", {}).get("until", -1.0) > f.world.s.hour: o += 0.2
	if facing.get("pid", -1) >= 0: o += clampf(Folk.person(f.world, facing.pid).regard * 0.006, -0.2, 0.35)
	return clampf(o, 0.03, 0.92)
func _hush() -> int: # what it costs to have been seen by nobody
	var d := house()
	return int((18 + 12 * (d.t.type if d else 1)) * (2.2 if facing.get("guard", false) else 1.0) + (d.took.worth * 0.3 if d else 0.0))

func _caught_words() -> String:
	if facing.is_empty(): return ""
	var d := house()
	if d == null: return "%s has stopped in the street, and is looking at your hands." % facing.name
	return "%s stands there%s and looks at you, and then at the door behind you." % [facing.name, " with a spear" if facing.guard else ""] + (" You have their things under your arm." if d.took.n > 0 else "") + "\n\n[color=#9a9384]Turn and run, and they will shout.[/color]"
func _caught_deeds() -> Array:
	if facing.is_empty(): return []
	var out := []
	var d := house()
	var put := func(text: String, what: Callable, note := "", block := "") -> void: out.append({"text": text, "note": note, "block": block, "do": func():
		var who := facing
		facing = {}
		G.ui.close()
		what.call(who)})
	put.call("\"%s\" (%d%%)" % ["I have the wrong house. I am so sorry." if d else "My own door. I have lost the key.", _talk_odds() * 100], func(who: Dictionary) -> void:
		if G.rng.randf() < _talk_odds():
			G.say("They want to believe it, and so they do. Go now", Color.LIGHT_GREEN)
			_settle(who)
		else: _shout(who))
	put.call("\"You have not seen me.\" %d gold" % _hush(), func(who: Dictionary) -> void:
		G.hero.h.gold -= _hush()
		Sfx.play("coin")
		G.say("They look at the coins, and then at the wall", Color.KHAKI)
		_settle(who), "", "You have not got that much" if G.hero.h.gold < _hush() else "")
	if d and d.took.n > 0: put.call("Put it all back, and say that you are sorry", func(who: Dictionary) -> void:
		G.hero.h.gold = maxi(G.hero.h.gold - int(d.took.gold), 0)
		for g in d.took.goods: Swag.list(G.hero.h).erase(g)
		d.took = {"gold": 0.0, "worth": 0.0, "goods": [], "n": 0}
		if who.pid >= 0: Folk.remember(f.world, Folk.person(f.world, who.pid), "You broke in, and gave it back. I do not know what to think.", -8.0)
		G.say("\"Just go,\" they say. \"Please.\"", Color.KHAKI)
		_settle(who), "No case, and no watch.")
	return out

func _settle(who: Dictionary) -> void:
	saw = {}
	eyes.clear()
	for a in _marks.keys(): _mark(a, "")
	if is_instance_valid(who.a): who.a.set_meta("settled", true)
	if not who.p.is_empty(): who.p["settled"] = true
func _shout(who: Dictionary) -> void:
	G.say("\"Thieves! THIEVES!\"", Color.TOMATO)
	Sfx.play("knock")
	if who.pid >= 0: Folk.remember(f.world, Folk.person(f.world, who.pid), "You were in our house, in the dark.", -30.0)
	if not who.p.is_empty() and not who.guard: who.p["fetch"] = true
	var d := house()
	if d: for p in d.people: if p.asleep: d.rouse(p, f.player.position)
	_sure({"pid": who.pid, "face": saw.get("face", true)})

func _sure(who: Dictionary) -> void: # somebody knows. The watch is on its way
	saw = who
	if alarm >= 0.0: return
	alarm = SHOUT + 4.0 * G.craft("larceny")
	_waves = 0
	G.say("Somebody has called the watch. Be somewhere else, quickly", Color.TOMATO)

func _case(worth: float) -> Dictionary:
	var sid: int = house().t.id if house() else f.world.nearest_sett(f.flat(where)).id
	var c := Law.commit(f.world, sid, "burglary", worth, G.hero.h.get("cloak", 0), saw.get("face", false), saw.pid if saw.get("pid", -1) >= 0 else 0 if not saw.is_empty() else -1)
	G.hero.h["dread"] = G.hero.h.get("dread", 0.0) + 1.0
	return c

func _alarm(dt: float) -> void:
	if alarm < 0.0: return
	alarm -= dt
	var d := house()
	if d == null and f.player.position.distance_to(where) > 45.0 and _waves == 0: # round two corners, and walking slowly
		alarm = -1.0
		_case(0.0)
		saw = {}
		G.say("You are round the corner before the lantern comes. They saw a %s cloak" % Law.CLOAKS[G.hero.h.get("cloak", 0)], Color.KHAKI)
		return
	if alarm > 0.0: return
	if d and f.world.at_war(d.t.owner, G.nation()):
		_waves += 1
		alarm = 22.0 if _waves < 2 else -1.0
		G.say("The watch is in the doorway, and nobody is asking questions", Color.TOMATO)
		for k in 1 + d.t.type:
			var u: Actor = f.spawn("spearman" if k % 2 else "militia", d.t.owner, d.entry + Vector3(k * 0.7 - 0.7, 0, 0), f.foe_power())
			u.aggro = 40.0
			u.target = f.player
		return
	alarm = -1.0
	var t: Dictionary = d.t if d else f.world.s.setts[f.world.nearest_sett(f.flat(where)).id]
	var c := _case(d.took.worth if d else 0.0)
	c["face"] = true
	c["state"] = "open"
	if d:
		_robbed(d)
		d.took.n = 0
		f.leave_house()
	saw = {}
	G.ui.open_law(t, [c])

func left(d: Interior) -> void: # out of the door, before it closes behind you
	_drop_hands()
	for a in _marks.keys(): _mark(a, "")
	eyes.clear()
	where = f.player.position
	if d.took.n > 0:
		_robbed(d)
		if d.took.worth > 0.0 or alarm >= 0.0: _case(d.took.worth)
		if alarm >= 0.0: G.say("Out, with %s behind you" % ("a face they will remember" if saw.get("face", false) else "nothing to go on but a cloak"), Color.WHEAT)
	elif alarm >= 0.0: _case(0.0)
	alarm = -1.0
	saw = {}
func _robbed(d: Interior) -> void:
	if d.took.worth <= 0.0: return
	Houses.robbed(f.world, d.t, d.h)
	G.hero.h.get("keys", []).erase("%d:%d" % [d.t.id, d.h.i]) # in the morning there is a new lock

# ---------------------------------------------------------------- the night watch
func _rounds(_dt: float) -> void:
	patrol = patrol.filter(func(a): return is_instance_valid(a) and not a.dead)
	var hour := fmod(f.world.s.hour, 24.0)
	var night: bool = hour >= NIGHT[0] or hour < NIGHT[1]
	var town: Town = null
	if f.dungeon == null and f.live == null and night: for sid in f.towns: if f.towns[sid].t.type > 0 and f.towns[sid].t.battle < 0 and f.towns[sid].position.distance_to(f.player.position) < f.towns[sid].plan.rad + 15.0: town = f.towns[sid]
	if town == null:
		for a in patrol: f.remove(a)
		patrol.clear()
		_beat = {}
		return
	if patrol.is_empty():
		var way: Array = town.plan.ways.filter(func(x): return x.rank <= 1 and x.pts.size() > 2)
		if way.is_empty(): return
		var pts: Array = []
		for k in 3: pts.append_array(way[G.rng.randi() % way.size()].pts)
		pts = pts.filter(func(x): return x.length() < town.plan.rad * 0.92)
		if pts.is_empty(): return
		var from := G.rng.randi() % pts.size()
		for k in 6: if (town.position + Vector3(pts[from].x, 0, pts[from].y)).distance_to(f.player.position) < 28.0: from = G.rng.randi() % pts.size() # never out of thin air
		_beat = {"pts": pts, "k": from, "sid": town.t.id}
		for k in 2:
			var a: Actor = f.spawn("spearman", town.t.owner, town.position + Vector3(pts[from].x + k * 1.2, 0, pts[from].y))
			a.calm = true
			a.stride = 1.5
			a.title = "The watch"
			patrol.append(a)
		_lantern = OmniLight3D.new()
		_lantern.light_color = Color(1.0, 0.74, 0.40)
		_lantern.omni_range = 9.0
		_lantern.light_energy = 2.2
		_lantern.position = Vector3(0.45, 1.25, -0.35)
		patrol[0].add_child(_lantern)
		var b := MB.new()
		preload("res://src/gfx/regional_building.gd").lantern(b, Vector3(0.45, 1.2, -0.35), 0.0)
		patrol[0].add_child(b.node())
	var pts: Array = _beat.pts
	var goal: Vector3 = town.position + Vector3(pts[_beat.k].x, 0, pts[_beat.k].y)
	var a: Actor = patrol[0]
	if Vector2(a.position.x - goal.x, a.position.z - goal.z).length() < 2.5 or G.rng.randf() < 0.004: _beat.k = (_beat.k + 1) % pts.size()
	a.post = goal
	if patrol.size() > 1: patrol[1].post = a.position + a.basis.x * 1.1 + a.basis.z * 0.5

# ---------------------------------------------------------------- frame
func tick(dt: float) -> void:
	loud = maxf(loud - dt * 0.8, 0.0)
	_at -= dt
	if _at <= 0.0:
		_at = 0.2
		_look_for_doors()
		_rounds(0.2)
	var d := house()
	if d: d.tick(dt)
	if not facing.is_empty() and not G.ui.panel.visible: # they were not given an answer
		var who := facing
		facing = {}
		_shout(who)
	if f.player.dead:
		_drop_hands()
		alarm = -1.0
		return
	var me: Player = f.player
	if d and me.moving > 0.6: # every step
		_step -= dt
		if _step <= 0.0:
			_step = 0.4
			noise(me.position, (LOUD.walk if me.walking else LOUD.sprint if me.moving > 6.0 else LOUD.run) * (1.0 - minf(G.hero.st("stealth"), 0.7)))
	if d and f.in_danger and d.welcome != "empty": noise(me.position, dt * 1.5)
	if not busy.is_empty():
		if f.in_danger or (me.position.distance_to(busy.at) > 0.7 if busy.has("at") else not is_instance_valid(busy.who) or me.position.distance_to(busy.who.position) > 2.2):
			G.say("You leave it half done", Color.GRAY)
			busy = {}
		else:
			busy.left -= dt
			if busy.left <= 0.0:
				var done: Callable = busy.done
				busy = {}
				done.call()
	_watch(dt)
	_alarm(dt)

# ---------------------------------------------------------------- on the screen
func draw(hud: Hud) -> void:
	var mid := Vector2(hud.size.x * 0.5, hud.size.y * 0.80)
	if not busy.is_empty():
		hud._bar(Rect2(mid.x - 130, mid.y - 60, 260, 9), busy.secs - busy.left, busy.secs, Color("#d9b35c"))
		hud._text(Vector2(0, mid.y - 68), busy.text, 16, Color(1, 0.95, 0.8), HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)
	if alarm >= 0.0: hud._text(Vector2(0, hud.size.y * 0.2), "The watch is coming: %d" % ceili(alarm), 26, Color("#e8603c"), HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)
	var d := house()
	if wrong() <= 0.0 and worst <= 0.0: return
	var c := Vector2(hud.size.x * 0.5, 96) # an eye that opens
	var k := clampf(worst, 0.0, 1.0)
	var col := Color("#cfc7b4").lerp(Color("#e8603c"), k)
	var lids := lerpf(3.0, 13.0, k)
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 17:
		var x := (i / 16.0 - 0.5) * 2.0
		top.append(c + Vector2(x * 24.0, -lids * (1.0 - x * x)))
		low.append(c + Vector2(x * 24.0, lids * (1.0 - x * x)))
	hud.draw_circle(c, 31.0, Color(0, 0, 0, 0.42))
	hud.draw_polyline(top, col, 2.5, true)
	hud.draw_polyline(low, col, 2.5, true)
	if k > 0.05: hud.draw_circle(c, minf(lids * 0.62, 7.5), col)
	var lit := bright(f.player.position)
	hud.draw_circle(c + Vector2(50, 0), 9.0, Color(0, 0, 0, 0.45)) # how much light you stand in
	hud.draw_circle(c + Vector2(50, 0), 7.0, Color(1.0, 0.86, 0.5, 0.12 + 0.85 * lit))
	hud.draw_circle(c - Vector2(50, 0), 9.0, Color(0, 0, 0, 0.45)) # and how much noise you make
	for i in 3: hud.draw_arc(c - Vector2(56, 0), 4.0 + i * 4.5, -0.8, 0.8, 8, Color(0.8, 0.86, 0.9, 0.95 if loud > 0.04 + i * 0.22 else 0.16), 2.0)
