class_name Destinies extends RefCounted
## What you can do about a destiny, and the people you meet because of it. The stories themselves are in Fate; this is your side of them.
var f: Node3D
var toll: Actor           # Old Toll, when his bridge is near
var foe: Actor            # whoever a destiny has put in front of you
var fate := {}
var missing := []         # what the Magister has taken from the fight: [{what, pos}]
var _past := []           # where you were, ten seconds ago
var _t := 0.0

func _init(field: Node3D) -> void: f = field

# ---------------------------------------------------------------- the bridge king
static func bridge(w: World) -> Dictionary: # one bridge in each world has always had a giant on it
	if w.land.bridges.is_empty(): return {}
	if not w.s.has("toll"):
		var list: Array = range(w.land.bridges.size()).filter(func(i): return w.land.bridges[i].half > 5.0)
		var r := Fate.rng(w, "toll")
		w.s["toll"] = {"i": list[r.randi() % list.size()] if not list.is_empty() else 0, "paid": 0, "state": "sitting", "until": 0.0, "proof": false, "known": false}
	return w.s.toll

func tick(dt: float) -> void:
	_t -= dt
	_coin -= dt
	var w: World = G.world
	var p: Player = f.player
	if foe and is_instance_valid(foe) and not foe.dead and foe.brain and foe.brain.kind == "magister": _absence(dt)
	if _t > 0.0: return
	_t = 0.5
	if f.dungeon or f.live: return
	var q := bridge(w)
	if q.is_empty() or q.state == "dead": return
	var b: Dictionary = w.land.bridges[q.i]
	var at_: Vector2 = b.pos + b.dir * (b.half + 7.0)
	var dist := at_.distance_to(f.flat(p.position))
	if dist < 130.0 and (toll == null or not is_instance_valid(toll)) and w.s.hour >= q.until:
		toll = f.spawn("troll", Actor.MONSTER, f.at(at_), f.foe_power() * 0.9)
		toll.post = toll.position
		toll.title = Boss.KINDS.toll.name
		toll.calm = true
	elif toll and is_instance_valid(toll) and dist > 190.0:
		f.remove(toll)
		toll = null

func spots() -> Array:
	var out := []
	var w: World = G.world
	var p: Vector3 = f.player.position
	if toll and is_instance_valid(toll) and not toll.dead:
		var near: bool = toll.position.distance_to(p) < 9.0
		if toll.calm and near and w.s.hour >= w.s.toll.get("passed", -99.0): out.append({"pos": toll.position, "r": 9.0, "label": "Speak to Old Toll", "do": G.ui.open_deeds.bind("Old Toll", toll_text, toll_deeds)})
		elif not toll.calm and w.s.toll.known and toll.brain and toll.brain.mocked <= 0.0 and _coin <= 0.0 and G.hero.h.gold > 0 and toll.position.distance_to(p) < 22.0: out.append({"pos": p, "r": 3.0, "label": "Throw down a coin", "do": func():
			G.hero.h.gold -= 1
			_coin = 22.0
			toll.brain.distract(3.5)
			G.say("He stops. He always stops.", Color.KHAKI)})
	for q in missing: if q.pos.distance_to(f.flat(p)) < 3.5: out.append({"pos": p, "r": 3.0, "label": "Say what was here: %s" % q.name, "do": _name.bind(q)})
	if foe and is_instance_valid(foe) and not foe.dead and foe.brain and foe.brain.kind == "orsane" and _drum != Vector2.INF and _drum.distance_to(f.flat(p)) < 5.0: out.append({"pos": p, "r": 3.0, "label": "Break the drum", "do": func():
		_drum = Vector2.INF
		if is_instance_valid(_drum_node): _drum_node.queue_free()
		G.say("The drum breaks. Nobody else gets up.", Color.GOLD)})
	return out
var _coin := 0.0
var _drum := Vector2.INF
var _drum_node: Node3D

func toll_text() -> String:
	var q: Dictionary = G.world.s.toll
	return "He has sat here for sixty years. He built the third arch himself. \"%s\"" % ["Twelve gold. Everybody pays.", "You again. Twelve gold. You are all right, you count it out properly.", "You. Go on. Sit a minute. Nobody sits."][clampi(q.paid, 0, 4) / 2]
func toll_deeds() -> Array:
	var q: Dictionary = G.world.s.toll
	var b: Dictionary = G.world.land.bridges[q.i]
	var out := [{"text": "Pay him: 12 gold", "note": "", "block": "You have not got 12 gold" if G.hero.h.gold < 12 else "", "do": func():
		G.hero.h.gold -= 12
		q.paid += 1
		q["passed"] = G.world.s.hour + 6.0
		G.ui.close()
		G.say("He counts it twice, and lifts the pole", Color.WHEAT)}]
	if q.paid >= 2 and not q.known: out.append({"text": "\"What do you do with the coins?\"", "note": "", "block": "", "do": func():
		q.known = true
		G.say("\"Pick them up,\" he says, and looks at the river. You have learned something you hope you will not need.", Color.KHAKI)})
	if not q.proof: out.append({"text": "Ask who last paid for repairs", "note": "There was a contract once. The older houses at either end may still have half of it.", "block": "Nobody has shown you the contract: a rank in Lore would help you read it" if G.craft("lore") < 2 else "", "do": func():
		q.proof = true
		G.did("site", "toll")
		G.say("The contract says: carts of the sick go free. He reads it slowly, with his lips moving. \"Then they do,\" he says.", Color.KHAKI)
		for sid in [b.edge.x, b.edge.y]: G.world.s.setts[sid].trade = minf(G.world.s.setts[sid].trade + 0.3, 1.0)})
	var e := Vector2i(mini(b.edge.x, b.edge.y), maxi(b.edge.x, b.edge.y))
	if q.paid >= 2: out.append({"text": "Hire him to hold the bridge for our side for ten days: 90 gold", "note": "No host at war with us will cross while he sits there.", "block": "You have not got 90 gold" if G.hero.h.gold < 90 else "He has given his word already" if G.world.s.get("held_ways", {}).has(e) else "", "do": func():
		G.hero.h.gold -= 90
		G.world.s.get_or_add("held_ways", {})[e] = {"nation": G.nation(), "until": G.world.s.hour + 240.0}
		G.say("\"Ten days,\" says Old Toll. \"Then it is twelve gold again.\"", Color.GOLD)})
	out.append({"text": "\"I am not paying.\"", "note": "He stands up. It takes a while.", "block": "", "do": func():
		G.ui.close()
		fight_toll()})
	return out

func fight_toll() -> void:
	toll.calm = false
	Boss.raise(toll, "toll")
	toll.brain.on_end = func():
		G.world.s.toll.state = "dead"
		G.did("boss", "toll")
		G.christen("beast", "Old Toll")
		G.say("Old Toll is dead. The bridge is an ordinary road now. There are 4,000 coins under it, and none of them were ever spent. +%d gold" % G.earn(260), Color.GOLD)
	G.say("Old Toll stands up", Color.ORANGE_RED)

func player_fell() -> void: # a loss costs something, and there is always a way back
	missing.clear()
	if toll and is_instance_valid(toll) and not toll.calm:
		var q: Dictionary = G.world.s.toll
		var purse: int = mini(G.hero.h.gold, 60)
		G.hero.h.gold -= purse
		q.until = G.world.s.hour + 12.0
		if q.proof: G.say("Old Toll takes %d gold from your coat, and lets the ambulance carts through, because that is what the paper says." % purse, Color.KHAKI)
		f.remove(toll)
		toll = null
	if foe and is_instance_valid(foe) and not foe.dead:
		if not fate.is_empty(): fate["lost"] = fate.get("lost", 0) + 1
		if foe.brain and foe.brain.kind == "magister" and not fate.known_weak: G.say("You got out. Most people do not remember that much.", Color.KHAKI)
		_leave_field()

func _leave_field() -> void:
	for a in f.actors.duplicate(): if a == foe or a.has_meta("fate"): f.remove(a)
	foe = null
	if is_instance_valid(_drum_node): _drum_node.queue_free()
	_drum = Vector2.INF
	missing.clear()

# ---------------------------------------------------------------- the Magister fights with absence
const TAKES := ["your strongest art", "the last ten seconds", "your company", "the light"]
func fight_magister(q: Dictionary) -> void:
	fate = q
	var c: Dictionary = q.suspects[q.culprit]
	var who := Folk.person(G.world, c.pid)
	foe = f.spawn("t_shadow", Actor.MONSTER, f.player.position + Vector3(0, 0, -11), f.foe_power() * 1.25)
	foe.title = "%s, the Hollow Magister" % who.name
	var b := Boss.raise(foe, "magister")
	q["known_weak"] = q.steps.all(func(s): return s.done)
	b.immune = not q.known_weak
	_next_take = 7.0
	if b.immune: G.say("Your blade goes through them, and finds nobody. You cannot win this today. Get away.", Color.ORANGE_RED)
	b.on_turn = func(ph): if ph == 2: missing.clear()
	b.on_end = func():
		_leave_field()
		Fate.settle(G.world, q, "beaten", "%s of %s is dead: the kind neighbour, the one with %s. A tower has come back in the wrong place, facing the wrong way, and everybody pretends not to notice." % [who.name, G.world.s.setts[who.sid].name, c.ink], "dead")
		_won(q)

var _next_take := 7.0
func _absence(dt: float) -> void:
	_past.append([f.player.position, G.hero.hp])
	if _past.size() > int(10.0 / maxf(dt, 0.01)): _past.pop_front()
	if foe.brain.phase >= 2: return
	_next_take -= dt
	if foe.brain.immune and f.player.position.distance_to(foe.position) > 48.0:
		G.say("They let you go. That is worse, somehow.", Color.KHAKI)
		_leave_field()
		return
	if _next_take > 0.0 or missing.size() >= 2: return
	_next_take = [16.0, 12.0, 10.0, 8.0][clampi(G.world.s.diff, 0, 3)]
	var what: String = TAKES[randi() % TAKES.size()]
	if missing.any(func(q): return q.name == what): return
	match what:
		"the last ten seconds":
			f.player.position = _past[0][0]
			G.hero.hp = minf(G.hero.hp, _past[0][1])
			G.say("You are standing where you were ten seconds ago", Color.MEDIUM_PURPLE)
			return
		"your strongest art":
			for id in G.hero.h.hotbar: if id != "": f.player.cds[id] = 999.0
		"your company":
			for a in f.actors: if a.leader == f.player: a.position = a.position + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
	missing.append({"name": what, "pos": f.flat(f.player.position) + Vector2.from_angle(randf() * TAU) * 8.0})
	var m: Dictionary = missing.back()
	f.fx_ball(f.at(m.pos, 1.5), 1.2, Color.MEDIUM_PURPLE)
	G.say("Something is missing: %s. There is a hole in the air where it was" % what, Color.MEDIUM_PURPLE)

func _name(q: Dictionary) -> void:
	missing.erase(q)
	f.fx_ring(f.player.position, 4.0, Color.MEDIUM_PURPLE)
	G.say("You say its name, and it is there again", Color.LIGHT_GREEN)
	if q.name == "your strongest art": for id in f.player.cds.keys(): if f.player.cds[id] > 60.0: f.player.cds.erase(id)
	if foe and is_instance_valid(foe): foe.brain.distract(2.5) # they had not expected anybody to remember

# ---------------------------------------------------------------- the marshal and her drum
func fight_orsane(q: Dictionary) -> void:
	fate = q
	var at_: Vector2 = G.world.s.pois[q.poi].pos
	foe = f.spawn("skeleton", Actor.MONSTER, f.at(at_ + Vector2(0, 6)), f.foe_power() * 2.1)
	foe.poi = q.poi
	var b := Boss.raise(foe, "orsane")
	_drum = at_ + Vector2(9, -9)
	_drum_node = Node3D.new()
	var n := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.9
	m.bottom_radius = 0.9
	m.height = 1.2
	n.mesh = m
	n.material_override = f.glow(Color(0.5, 0.2, 0.12))
	_drum_node.add_child(n)
	f.outdoors.add_child(_drum_node)
	_drum_node.position = f.at(_drum, 0.6)
	b.on_turn = func(ph):
		if ph == 1: _raise_rank(5)
		if ph == 2:
			_drum = Vector2.INF
			if is_instance_valid(_drum_node): _drum_node.queue_free()
			for a in f.actors.duplicate(): if a.has_meta("fate"): f.remove(a)
	b.on_end = func():
		_leave_field()
		G.world.s.pois[q.poi].cleared = G.world.s.hour
		Fate.settle(G.world, q, "beaten", "The marshal went down on one knee, and asked who had relieved her. The drum is broken. All over the country, people in old armour sat down in the road.")
		_won(q)
	_raise_rank(4)
func _raise_rank(n: int) -> void:
	for i in n:
		var u: Actor = f.spawn("skeleton" if i % 3 else "wraith", Actor.MONSTER, foe.position + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / n) * 5.0, f.foe_power())
		u.aggro = 60.0
		u.set_meta("fate", true)
func rank_falls(u: Actor) -> void: # while the drum beats, somebody else stands up
	if u.has_meta("fate") and foe and is_instance_valid(foe) and not foe.dead and _drum != Vector2.INF and foe.brain.phase < 2 and f.actors.filter(func(a): return a.has_meta("fate") and not a.dead).size() < 6: f.get_tree().create_timer(4.0).timeout.connect(func():
		if _drum != Vector2.INF and is_instance_valid(foe) and not foe.dead: _raise_rank(1))

# ---------------------------------------------------------------- somebody with your face
func fight_double(q: Dictionary) -> void:
	fate = q
	var w: Dictionary = DB.BASES[G.hero.weapon().base]
	var look: String = "t_" + (w.skill if w.skill != "archery" else "blade")
	foe = f.spawn(look, Actor.MONSTER, f.player.position + Vector3(0, 0, -9), f.foe_power() * 1.15)
	foe.title = G.hero.h.name
	var b := Boss.raise(foe, "double")
	b.on_end = func():
		_leave_field()
		G.ui.call_deferred("open_deeds", G.hero.h.name, func(): return "They are lying in the road with your face on. \"Go on,\" they say. \"One of us should.\"", double_end.bind(q))
func double_end(q: Dictionary) -> Array: return [
	{"text": "Finish it", "note": "", "block": "", "do": func():
		G.ui.close()
		G.stain(6.0, "somebody with your face was found in the road")
		Fate.settle(G.world, q, "killed", "There is one of you now. The cases against you are still open, and nobody is left to share them.")
		_won(q)},
	{"text": "Let them go", "note": "They will be somewhere, being you, better or worse.", "block": "", "do": func():
		G.ui.close()
		for c in G.world.s.get("cases", []): if c.kind == "burglary" and c.state != "closed" and c.look == 0: c.state = "closed"
		G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 8.0
		Fate.settle(G.world, q, "freed", "They went west. They have taken the blame for all of it, theirs and yours. Now and then somebody thanks you for a thing you did not do.")
		_won(q)}]

func _won(q: Dictionary) -> void:
	G.did("boss", q.id)
	G.christen("beast", Fate.ALL[q.id].name)
	G.hero.h["renown"] = G.hero.h.get("renown", 0.0) + 20.0
	G.hero.gain_level_xp(250.0)
	G.gain_influence(20.0)
	Sfx.play("level")

# ---------------------------------------------------------------- what can be done about it, and where
static func here() -> Dictionary: # the town you are standing in
	if G.field == null: return {}
	var p: Vector2 = G.field.flat(G.field.player.position)
	var t := G.world.nearest_sett(p)
	return t if t.pos.distance_to(p) < World.radius(t) + 30.0 else {}

static func did(q: Dictionary, what: String, title := "", sid := -1) -> void: # one of the eleven: what you said, or paid for, and what it came to
	var h: Dictionary = G.hero.h
	var was: String = q.stage
	var got := OldTales.did(G.world, q, what, h, sid)
	if got.get("gold", 0) != 0:
		h.gold = maxi(h.gold + int(got.gold), 0)
		G.say("%+d gold" % int(got.gold), Color.GOLD)
	if got.has("inf"): G.gain_influence(got.inf)
	for k in ["honour", "dread", "renown"]: if got.has(k): h[k] = h.get(k, 0.0) + got[k]
	if got.has("rest"):
		G.hero.hp = G.hero.st("max_hp")
		for m in h.retinue: m["heart"] = 1.0
	if got.has("say"): G.say(got.say, Color.WHEAT)
	if q.stage == "resolved" and was != "resolved":
		if q.id == "tenant" and q.ending == "asleep": G.field.sights.home()
		if Fate.yours(q):
			G.hero.gain_level_xp(150.0)
			G.gain_influence(12.0)
	G.ui.map_dirty = true
	if got.has("hours"): Curtain.over(G.ui, title, func() -> void: G.pass_time(got.hours))
	if G.ui.panel.visible: G.ui.refresh()
	G.save_soon()
static func deeds(q: Dictionary) -> Array:
	if OldTales.has(q.id): return OldDeeds.list(q) if not Shore.here(G.world) else []
	if Shore.here(G.world): return far_deeds(q)
	var out := []
	var w: World = G.world
	var h: Dictionary = G.hero.h
	var at_ := here()
	var me: Vector2 = G.field.flat(G.field.player.position)
	var put := func(text: String, what: Callable, block := "", note := "") -> void: out.append({"text": text, "do": what, "block": block, "note": note})
	var go := func(sid: int) -> String: return "" if at_.get("id", -1) == sid else "You would have to be in %s" % w.s.setts[sid].name
	var say := func(s: String) -> void: G.say(s, Color.KHAKI)
	match q.id:
		"magister":
			if Fate.at_least(q, "named"): for c in q.suspects:
				var p := Folk.person(w, c.pid)
				if c.accused or p.state == "dead": continue
				if not c.seen: put.call("Spend an evening with %s of %s: 3 hours" % [Folk.title(p), w.s.setts[p.sid].name], func():
					G.pass_time(3.0)
					c.seen = true
					G.did("speak", str(p.id))
					say.call("%s is good company. %s" % [p.name, " ".join(["ink", "hand", "moon", "scent"].map(func(k): return ASIDE_OF(c, k)))]), go.call(p.sid))
				elif not q.known: put.call("Say it to %s's face: \"It is you.\"" % p.name, accuse.bind(q, c), go.call(p.sid), "If you are wrong, you will have ruined somebody.")
			if q.known:
				var home: int = Folk.person(w, q.suspects[q.culprit].pid).sid
				if not q.has("told_weak"): put.call("Find out what keeps them alive: 6 hours in the archive", func():
					G.pass_time(6.0)
					q["told_weak"] = true
					say.call(Fate.WEAK[q.weak].text), "You need rank 2 in Lore, or eight threads on the board" if G.craft("lore") < 2 and Fate.found(q).size() < 8 else "")
				else: for s in q.steps: if not s.done: put.call(s.text + ", in %s: 4 hours" % w.s.setts[s.sid].name, func():
					G.pass_time(4.0)
					s.done = true
					say.call("It is done. Somewhere, somebody has put their hand to their chest.")
					if q.steps.all(func(x): return x.done): G.say("They can be hurt now, or helped", Color.GOLD), go.call(s.sid))
				put.call("Face them", func():
					G.ui.close()
					G.field.destinies.fight_magister(q), go.call(home) if G.field.destinies.foe == null else "It has begun", "" if q.steps.all(func(s): return s.done) else "Nothing you do will hurt them yet.")
				put.call("Take it to the Assize: every thread, in order", func():
					Fate.settle(w, q, "exposed", "You read it all out: the ink, the cup, the window. %s stood up, said \"Yes,\" and has not said anything since." % Folk.person(w, q.suspects[q.culprit].pid).name, "gone")
					w.s["warrant"] = minf(w.s.get("warrant", 70.0) + 15.0, 100.0)
					G.gain_influence(30.0)
					G.christen("beast", "The Hollow Magister"), "A court will want all four facts, and nine threads" if Fate.facts(q).size() < 4 or Fate.found(q).size() < 9 else "You need a town with a bench" if at_.is_empty() or at_.type == 0 else "")
				if q.steps.all(func(s): return s.done): put.call("Talk them back: a night", func():
					G.pass_time(8.0)
					G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 15.0
					G.learn_word("They teach you one thing before they stop")
					Fate.settle(w, q, "talked", "It took all night. In the morning they went and opened their shutters, and burned a great many papers. They still live there. They are trying.", "here"), go.call(home) if G.craft("speech") >= 3 else "You need rank 3 in Speech")
		"oldhost":
			if Fate.active(q):
				var pos: Vector2 = w.s.pois[q.poi].pos
				var near: String = "" if me.distance_to(pos) < 60.0 else "Their camp is near %s" % w.nearest_sett(pos).name
				put.call("Challenge the marshal", func():
					w.s.pois[q.poi].found = true
					G.ui.close()
					G.field.destinies.fight_orsane(q), near if near != "" else "It has begun" if G.field.destinies.foe != null else "")
				put.call("Read them the last order: \"Until relieved.\"", func():
					Graves.settle_all(w, 0.5)
					h["honour"] = h.get("honour", 0.0) + 20.0
					G.learn_word("The marshal gives you her word, since she has no more use for it")
					Fate.settle(w, q, "relieved", "You told them they were relieved. The marshal looked at you for a long time, saluted, and gave the order. They stood easy. Then they lay down."), near if near != "" else "You need somebody's word for what the order was: nine threads" if Fate.found(q).size() < 9 else "")
				put.call("Sound the horn, and take them with you", func():
					h["dread"] = h.get("dread", 0.0) + 10.0
					G.ui.close()
					LooseEnds.blow(w, q), near if near != "" else "" if LooseEnds.holds(w, LooseEnds.HORN) else "The horn belongs to a province. Our realm would have to hold all of it.")
				put.call("Give her a relief that you have had printed: 80 gold", func():
					if not G.pay(80): return
					h["honour"] = h.get("honour", 0.0) - 8.0
					G.ui.close()
					LooseEnds.forge(w, q), near if near != "" else "You need 80 gold. The paper has to be very old." if h.gold < 80 else "")
				for d in out: if d.text.begins_with("Read them"): d.note = "There are %d in the rank, and %d dead in the open for it to call on. Below %d it cannot hold. Every burial counts, theirs and ours." % [q.rank, Graves.unburied(w), Fate.RANK_HOLDS]
		"farsails":
			if Fate.active(q):
				var t: Dictionary = w.s.setts[q.landing]
				if not q.has("nation"):
					var days := ceili((q.until - w.s.hour) / 24.0)
					var foes: Array = Realms.living(w).filter(func(n): return w.at_war(n.id, t.owner))
					put.call("Ask the crowns for a common banner until they have landed: 25 influence", func():
						h.influence -= 25.0
						for a in Realms.living(w): for b in Realms.living(w): if a.id < b.id: Realms.sign_truce(w, a.id, b.id, days + 8.0, "to meet the fleet together")
						G.did("table", "banner"), "You need 25 influence" if h.influence < 25 else "You need five threads to prove it" if Fate.found(q).size() < 5 else "They have all signed" if foes.is_empty() else "",
						"%d days. %d people would stand on the beach at %s today. It will take about %d." % [days, Fate.stand_at(w, t), t.name, Fate.FLEET * 0.75])
					put.call("Send our nearest host to %s: 10 influence" % t.name, func():
						h.influence -= 10.0
						var list: Array = w.s.armies.filter(func(a): return not a.get("patrol", false) and not w.at_war(a.nation, t.owner) and a.state in ["idle", "muster", "march"] and a.target != t.id)
						list.sort_custom(func(a, b): return a.pos.distance_to(t.pos) < b.pos.distance_to(t.pos))
						if not list.is_empty() and w._order(list[0], "defend", t.id): say.call("%s turns for the coast" % list[0].name)
						else: say.call("Nobody can get there in time"), "You need 10 influence" if h.influence < 10 else "")
					put.call("Offer them a coast of their own before they land: 30 influence", invite.bind(q), "You need 30 influence" if h.influence < 30 else "You would have to know what they want: eight threads" if Fate.found(q).size() < 8 else "")
				else:
					put.call("Challenge the Tidemother on the sand", func():
						G.ui.close()
						G.field.destinies.fight_tide(q), go.call(t.id) if G.field.destinies.foe == null else "It has begun")
					put.call("Sing the line that is missing", invite.bind(q), go.call(t.id) if Fate.found(q).size() >= 9 else "A fisherman's widow knows it: nine threads")
		"reavers":
			if Fate.active(q):
				if q.has("raid"):
					var t: Dictionary = w.s.setts[q.raid.sid]
					put.call("Pay %s to arm its fishermen: 70 gold" % t.name, func():
						h.gold -= 70
						t.garrison += 90.0
						say.call("Ninety people who can already row stand on the beach with new spears"), go.call(t.id) if h.gold >= 70 else "You have not got 70 gold")
					put.call("Walk down to the boats with your hands open", func():
						G.pass_time(5.0)
						t.trade = 1.0
						w.s["far_trade"] = t.id
						G.did("table", "reavers")
						Fate.settle(w, q, "treaty", "They will winter at %s, mend what they can mend, and pay for fish. Their captain showed you the list of names. It is the same length as yours." % t.name),
						"You have to be on the beach near %s" % t.name if me.distance_to(w.s.pois[q.raid.poi].pos) > 90.0 else "They have no reason to trust you: eight threads, or rank 3 in Speech" if Fate.found(q).size() < 8 and G.craft("speech") < 3 else "")
					put.call("Hire their captain, ships and all: 400 gold", func():
						h.gold -= 400
						w._raise(G.nation(), "Far Shore Company", w.s.setts[G.world.nation(G.nation()).get("capital", t.id)], 420.0, 24.0)["supply"] = 90.0
						Fate.settle(w, q, "hired", "They had been waiting for somebody to ask what they cost. The Far Shore Company marches under your banner now, and complains about the bread."), "You have not got 400 gold" if h.gold < 400 else "You have to be on the beach" if me.distance_to(w.s.pois[q.raid.poi].pos) > 90.0 else "")
				else: out.append({"text": "Wait for sails", "note": "%d ships are left. They land somewhere every week or so. The town they choose has two days." % q.ships, "block": "Nobody has landed today", "do": Callable()})
		"fever":
			if Fate.active(q):
				if not at_.is_empty() and at_.has("sick"): put.call("Nurse the sick of %s: 6 hours, 2 herbs" % at_.name, func():
					h.herbs -= 2
					G.pass_time(6.0)
					at_.sick -= 0.18 + 0.05 * G.craft("medicine")
					at_["mood"] = minf(at_.get("mood", 0.5) + 0.05, 1.0)
					G.did("heal", at_.name + str(int(w.s.hour)))
					say.call("You wash your hands until they are red for a better reason"), "You need two bundles of herbs" if h.herbs < 2 else "")
				if not q.has("sealed"): put.call("Shut the mill", func():
					q["sealed"] = true
					G.did("heal", "mill")
					h["renown"] = h.get("renown", 0.0) + 10.0
					Folk.remember(w, Folk.town(w, q.mill).people[0], "You shut the mill, and you were right, and we were hungry until spring.", 6.0)
					say.call("The miller of %s cries, and shows you the grain. It had seemed a shame to waste it. The fever will burn out now." % w.s.setts[q.mill].name),
					"You do not know where it starts: seven threads, or rank 3 in Medicine" if Fate.found(q).size() < 7 and G.craft("medicine") < 3 else go.call(q.mill))
				var hill := Fate.by_id(w, "soldiers")
				if not q.has("sealed") and not hill.is_empty() and Fate.active(hill): put.call("Ask the Soldiers' Kingdom to dig for clean water", func(): # they have shovels, and nobody has asked them for anything since the peace
					q["sealed"] = true
					hill.men = maxf(hill.men - 400.0, 0.0)
					G.did("heal", "spring")
					say.call("Four hundred of them come down off the hill with shovels. They find a spring under the third field, and they stay to see that nobody shuts it."), "They have not come this far down: five threads" if Fate.found(q).size() < 5 else "")
		"double":
			if Fate.active(q):
				var next := Fate.next_stop(w, q)
				if next >= 0 and Fate.found(q).size() >= 4:
					put.call("Wait for them at the inn in %s" % w.s.setts[next].name, func():
						G.pass_time(8.0)
						G.ui.close()
						G.field.destinies.fight_double(q), go.call(next), "They are walking your road in order. You know where they have not been yet.")
					put.call("Leave them a letter at %s: \"You had it first.\"" % w.s.setts[next].name, func():
						Fate.settle(w, q, "believed", "The answer came a week later in your own handwriting. \"Thank you,\" it says. \"I will use my middle name.\" You did not know that you had one.")
						h["honour"] = h.get("honour", 0.0) + 10.0
						Destinies.reward(q), go.call(next) if Fate.found(q).size() >= 8 else "You would have to believe it: eight threads")
		"oath":
			if Fate.active(q) and q.has("who"):
				var m: Array = h.retinue.filter(func(r): return r.name == q.who)
				if m.is_empty(): Fate.settle(w, q, "gone", "%s is gone, and so is whatever they had been about to tell you." % q.who)
				else:
					put.call("\"I know who you are. Get your horse.\"", func():
						m[0]["sworn"] = true
						m[0]["heart"] = 1.0
						h["honour"] = h.get("honour", 0.0) + 8.0
						Fate.settle(w, q, "trusted", "%s was %s. You said it made no difference, and then you did not let it. They will not run, whatever happens to anybody else." % [q.who, q.truth])
						Destinies.reward(q))
					put.call("\"You should go home.\"", func():
						h.retinue.erase(m[0])
						G.field.sync_retinue()
						G.gain_influence(12.0)
						Fate.settle(w, q, "sent home", "%s, who was %s, left before light, and left the good blanket." % [q.who, q.truth]))
					put.call("Hand them over: 300 gold", func():
						h.retinue.erase(m[0])
						h.gold += 300
						h["honour"] = h.get("honour", 0.0) - 25.0
						G.field.sync_retinue()
						for r in h.retinue: r["heart"] = maxf(r.get("heart", 0.6) - 0.3, 0.0)
						Fate.settle(w, q, "sold", "%s did not look surprised. The others have stopped talking when you sit down." % q.who))
		"soldiers":
			if Fate.active(q):
				var men: int = int(q.men)
				put.call("Pay what they are owed, for 400 of them: 200 gold", settle_men.bind(q, 400.0, 200, 0.0), "You have not got 200 gold" if h.gold < 200 else "", "%d are still on the hill%s. Below %d there is nothing left to found a kingdom with." % [men, ", with a banner and four towns" if q.has("nation") else "", q.men0 * 0.3])
				put.call("Find land for 700 of them: 15 influence", settle_men.bind(q, 700.0, 0, 15.0), "Nobody would sign it for you: 15 influence" if h.influence < 15 else "You have to be in a town of ours" if at_.is_empty() or at_.owner != G.nation() else "This town has taken all it can" if at_.get("settled", 0) >= 2 else "")
				put.call("Drink with them, and ask what they did: 8 hours", settle_men.bind(q, 150.0 + 60.0 * G.craft("speech"), 0, 0.0), "They have told you today" if w.s.hour < q.get("drank", -99.0) + 24.0 else "")
				if q.has("nation"): put.call("Speak for them at court: a realm like any other", func():
					for n in Realms.living(w): if n.id != q.nation: w.s.truces[Realms.pair(n.id, q.nation)] = INF
					Fate.settle(w, q, "recognised", "Every crown has signed it. The Soldiers' Kingdom has borders, a tax office and a very good band."), "You would need to be heard: 40 influence" if h.influence < 40 else "")
		"statute":
			if Fate.active(q):
				out.append({"text": "Stay out of sight", "note": "%d days until the law is due to be read again. Your warrant will not be worth anything until then." % ceili((q.until - w.s.hour) / 24.0), "block": "Doors with a chalked hand will let you in", "do": Callable()})
				var c := Court.of(w, G.nation())
				var just: Array = c.seats.filter(func(s): return s.seat == "Justiciar") if c.seats is Array else []
				put.call("Have it struck down before the Justiciar: 25 influence", func():
					h.influence -= 25.0
					w.s["warrant"] = 80.0
					Fate.settle(w, q, "struck down", "It was the wording. It said \"Freehands\", and there is no such thing in law. There are only people who come when they are asked."), "You need 25 influence" if h.influence < 25 else "Nine threads would make a case" if Fate.found(q).size() < 9 else "")
				put.call("Hide another Freehand for a week: 60 gold", func():
					h.gold -= 60
					var r: Dictionary = w.s.rivals[w.rng.randi() % w.s.rivals.size()]
					r.regard = minf(r.regard + 40.0, 100.0)
					q.until -= 24.0 * 6.0
					say.call("%s sleeps in your coat for a week, and has begun to talk to people. There are more on your side than there were." % r.name), "You have not got 60 gold" if h.gold < 60 else "")
	return out

static func invite(q: Dictionary) -> void:
	var w: World = G.world
	var t: Dictionary = w.s.setts[q.landing]
	if not q.has("nation"):
		G.hero.h.influence -= 30.0
		q["nation"] = Realms.found(w, "Kethran Coast", "Kethran", Color(0.15, 0.6, 0.62), [t.id], "the Tidemother")
	for n in Realms.living(w): if n.id != q.nation: w.s.truces[Realms.pair(n.id, q.nation)] = INF
	w.s["fog_open"] = "The Tidemother's own chart"
	Fate.settle(w, q, "invited", "She heard you out on the wet sand with her shoes in her hand. The fleet has %s and the marsh behind it. By spring there are terraces." % t.name)
	reward(q)
static func far_deeds(q: Dictionary) -> Array: # what the far shore lets you do about a story at home
	var out := []
	var hs: Dictionary = Shore.home(G.world)
	var at_ := here()
	if q.id in ["reavers", "farsails"] and Fate.active(q):
		var quay: String = "" if not at_.is_empty() and not Shore.harbour(G.world, at_.id).is_empty() else "You would have to be in a Kethran harbour"
		out.append({"text": "Speak to the people who sent them: 20 influence", "note": "They left because the water is going. A hundred carts of seed grain would change more minds than a victory.", "block": quay if quay != "" else "You need 20 influence" if G.hero.h.influence < 20 else "", "do": func():
			G.hero.h.influence -= 20.0
			if q.has("nation"): for n in hs.nations: if n.id != q.nation: hs.truces[Realms.pair(n.id, q.nation)] = INF
			hs["far_trade"] = Shore.harbours(G.world.far_world)[0].sid
			at_["mood"] = 1.0
			Fate.settle(G.world.far_world, q, "followed home", "You went to them instead. There was a long table, a dry harbour, and an old man who had drawn our coast from memory. The ships have been called back.")
			reward(q)})
		out.append({"text": "Burn the slips where they build the ships", "note": "It would work.", "block": quay if quay != "" else "Not by daylight" if World.daylight(G.world.s.hour) else "", "do": func():
			at_["mood"] = 0.0
			G.stain(20.0, "a harbour burned on a shore that had never heard of the Assize")
			Fate.settle(G.world.far_world, q, "burned", "The slips burned for two days. Nobody will come from there again. Nobody could.")
			reward(q)})
	return out
func fight_tide(q: Dictionary) -> void:
	fate = q
	foe = f.spawn("t_storm", Actor.MONSTER, f.player.position + Vector3(0, 0, -11), f.foe_power() * 1.4)
	var b := Boss.raise(foe, "tide")
	b.on_end = func():
		_leave_field()
		for a in G.world.s.armies: if a.nation == q.nation: a.men *= 0.4
		for t in G.world.s.setts: if t.owner == q.nation: t.garrison *= 0.35
		G.say("The Tidemother kneels in the shallows. Her captains look at each other, and then at the children.", Color.GOLD)
		_won(q)

static func ASIDE_OF(c: Dictionary, k: String) -> String: return Fate.ASIDE[c[k]]
static func reward(q: Dictionary) -> void:
	G.hero.gain_level_xp(150.0)
	G.gain_influence(12.0)
	G.christen("beast", Fate.ALL[q.id].name)
static func settle_men(q: Dictionary, n: float, gold: int, inf: float) -> void:
	var h: Dictionary = G.hero.h
	h.gold -= gold
	h.influence -= inf
	var at_ := here()
	if inf > 0.0:
		at_["settled"] = at_.get("settled", 0) + 1
		at_.garrison = minf(at_.garrison + 60.0, G.world.full(at_))
	if gold == 0 and inf == 0.0:
		q["drank"] = G.world.s.hour
		G.pass_time(8.0)
		G.did("speak", "soldiers%d" % int(G.world.s.hour))
	q.men = maxf(q.men - n, 0.0)
	if q.has("nation"): for a in G.world.s.armies: if a.nation == q.nation: a.men = maxf(a.men - n * 0.3, 60.0)
	h["renown"] = h.get("renown", 0.0) + 4.0
	G.say("%d of them have gone home, or found one" % n, Color.LIGHT_GREEN)

static func accuse(q: Dictionary, c: Dictionary) -> void:
	var w: World = G.world
	var p := Folk.person(w, c.pid)
	if q.suspects[q.culprit] == c:
		q.known = true
		G.say("%s puts the cup down. \"I wondered whether it would be you,\" they say, quite kindly. \"I am sorry about the bridge.\"" % p.name, Color.GOLD)
		w.log_event("fate", "It is %s of %s." % [Folk.title(p), w.s.setts[p.sid].name], {"fate": q.id})
		return
	c.accused = true
	p.regard = minf(p.regard - 40.0, -20.0)
	for o in Folk.family(w, p): o.regard -= 20.0
	Folk.remember(w, p, "You stood in my kitchen and called me a monster, and people heard you.")
	w.s["warrant"] = w.s.get("warrant", 70.0) - 8.0
	G.say("%s only looks frightened. You were wrong. By morning the whole street has heard it." % p.name, Color.SALMON)
