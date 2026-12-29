class_name Guildwork extends RefCounted
## The street two guilds want: their colours over its doors, so that you can see who is winning, and by day the two masters, each under their own cloth.
## The rules are in Guilds; this is where it happens.
const SIGNS := 12
const NEED := 5
const FROM := 7.5
const TO := 20.0
var f: Node3D
var town: Town
var masters := {}            # kind -> Actor
var lads: Array[Actor] = []
var job := {}                # hanging colours: {for, left: [sign], done: [sign], caught}
var _node: Node3D
var _key := []
var _t := 0.0

func _init(field: Node3D) -> void: f = field
func _rec() -> Dictionary: return Guilds.own(f.world, town.t)
func ward() -> int: # the street in question: where things are made, or else where they are sold
	for use in ["crafts", "merchants", "yard", "temple", "gardens"]: for i in town.plan.wards.size(): if town.plan.wards[i].use == use: return i
	return 0

func tick(dt: float) -> void:
	if not job.is_empty(): _watched()
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	if f.citywork.town != town:
		clear()
		town = f.citywork.town
	if not is_instance_valid(town) or not Guilds.has(town.t) or f.live: return
	if town.plan.wards.is_empty(): return
	_draw()
	_people()

func clear() -> void:
	for a in masters.values() + lads: if is_instance_valid(a) and not a.dead: f.remove(a)
	masters.clear()
	lads.clear()
	if is_instance_valid(_node): _node.queue_free()
	_node = null
	_key = []
	if not job.is_empty(): G.say("You leave the colours where they are", Color.GRAY)
	job = {}

# ---------------------------------------------------------------- the colours
func signs() -> Array: # [{at: under it, top: where it hangs, out}], always in the same order
	var out := []
	var w: Dictionary = town.plan.wards[ward()]
	var list: Array = town.plan.plots.filter(func(p): return p.pos.distance_to(w.c) < w.r + 14.0 and Houses.kind_of(p) != "")
	list.sort_custom(func(a, b): return a.pos.distance_squared_to(w.c) < b.pos.distance_squared_to(w.c))
	for p in list.slice(0, SIGNS):
		var dir := Vector2(sin(p.rot), cos(p.rot))
		var side: Vector2 = dir.orthogonal() * minf(p.w * 0.34, 1.7)
		var wall: Vector2 = p.pos + dir * p.d * 0.5 + side
		out.append({"at": p.pos + dir * (p.d * 0.5 + 1.1) + side, "wall": wall, "out": dir})
	return out
func colours(n: int) -> Array: # whose cloth hangs at each
	var q := _rec()
	if q.won == "both": return range(n).map(func(i): return q.a if i % 2 == 0 else q.b)
	var theirs := roundi(n * (1.0 + q.tilt) / 2.0)
	if q.won == "": theirs = clampi(theirs, 1, n - 1)
	var out := range(n).map(func(i): return q.b if (i * 5) % n < theirs else q.a) # spread along the street, not from one end
	for i in job.get("done", []): if i < n: out[i] = job["for"]
	return out

func _draw() -> void:
	var all := signs()
	if all.is_empty(): return
	var who := colours(all.size())
	var key := who + [town.t.id, _rec().out > f.world.s.hour]
	if key == _key and is_instance_valid(_node): return
	_key = key
	if is_instance_valid(_node): _node.queue_free()
	var b := MB.new()
	for i in all.size():
		var s: Dictionary = all[i]
		var k: Dictionary = Guilds.KINDS[who[i]]
		var out := Vector3(s.out.x, 0, s.out.y)
		var foot: Vector3 = _ground(s.wall)
		var arm := foot + Vector3.UP * 3.15
		Flora.limb(b, arm - out * 0.25, arm + out * 1.25, 0.035, 0.028, Color("#3a2c20"), 6)
		Flora.limb(b, arm - Vector3.UP * 0.5, arm + out * 0.55, 0.022, 0.022, Color("#3a2c20"), 5)
		b.ball(arm + out * 1.27, 0.055, Color(k.mark), 1.0, 7)
		Dressing.flag(b, arm + out * 0.28 - Vector3.UP * 0.03, out, 0.82, 1.15, Color(k.col), Color(k.mark))
	for j in 2: # and a tall one where each master stands
		var kind: String = _rec().a if j == 0 else _rec().b
		if not _here(kind): continue
		var k: Dictionary = Guilds.KINDS[kind]
		var foot := _ground(_stand(j) + _side() * (1.1 if j == 0 else -1.1))
		Flora.limb(b, foot, foot + Vector3.UP * 4.3, 0.055, 0.04, Color("#4a3726"), 7)
		b.ball(foot + Vector3.UP * 4.36, 0.09, Color(k.mark), 1.0, 8)
		var d: Vector2 = _side() * (1.0 if j == 0 else -1.0)
		Dressing.flag(b, foot + Vector3.UP * 4.2, Vector3(d.x, 0, d.y), 1.5, 1.9, Color(k.col), Color(k.mark), true)
	_node = b.node()
	town.add_child(_node)
func _ground(q: Vector2) -> Vector3: # measured from the middle of the town, as everything hung on it is
	var p: Vector3 = f.citywork.at(q)
	return Vector3(q.x, f.ground(p.x, p.z) - town.position.y, q.y)

# ---------------------------------------------------------------- the people
func _here(k: String) -> bool:
	var q := _rec()
	return k in [q.a, q.b] and (q.won in ["", "both"] or q.won == k)
func _side() -> Vector2: return town.plan.wards[ward()].dir.orthogonal()
func _stand(j: int) -> Vector2:
	var w: Dictionary = town.plan.wards[ward()]
	return f.citywork.court(w) + _side() * (6.0 if j == 0 else -6.0)
func _people() -> void:
	var q := _rec()
	var h := fmod(f.world.s.hour, 24.0)
	var up: bool = h > FROM and h < TO and town.t.battle < 0 and not town.t.has("siege")
	for k in masters.keys(): if not is_instance_valid(masters[k]) or masters[k].dead or not up or not _here(k):
		if is_instance_valid(masters[k]) and not masters[k].dead: f.remove(masters[k])
		masters.erase(k)
	if not up: return
	for j in 2:
		var k: String = q.a if j == 0 else q.b
		if masters.has(k) or not _here(k): continue
		var cw: CityWork = f.citywork
		var a := cw._somebody(cw._open(_stand(j)), town.t.id * 53 + Guilds.KINDS.keys().find(k), Color(Guilds.KINDS[k].col), 1.05, false)
		a.title = "%s, of %s" % [Chamber.person(f.world, ["guild", town.t.id, k]), Guilds.KINDS[k].name]
		var d: Vector2 = -town.plan.wards[ward()].dir
		a.rotation.y = atan2(d.x, d.y) + PI
		masters[k] = a
func _apprentices() -> void:
	var foe := Guilds.other(_rec(), job["for"])
	var all := signs()
	var cw: CityWork = f.citywork
	for i in 2:
		var a := cw._somebody(cw._open(all[(i * all.size() / 2 + 1) % all.size()].at), town.t.id * 53 + 20 + i, Color(Guilds.KINDS[foe].col).darkened(0.15), 0.94, false)
		a.title = "a %s's apprentice" % Guilds.KINDS[foe].one
		a.stride = 1.5
		lads.append(a)

# ---------------------------------------------------------------- hanging colours
func hang(k: String) -> void:
	var who := colours(signs().size())
	var left := range(who.size()).filter(func(i): return who[i] != k)
	job = {"for": k, "left": left, "done": [], "need": mini(NEED, left.size()), "caught": 0, "to": [0, 0]}
	_apprentices()
	G.say("A few rolls of cloth and a hooked pole. Not while the other side's apprentices are looking", Color(Guilds.KINDS[k].col).lightened(0.45))
func _hang(i: int) -> void:
	f.prowl.busy = {"text": "Hang the colours", "left": 2.2, "secs": 2.2, "at": f.player.position, "bad": false, "guild": true, "done": func() -> void:
		if job.is_empty(): return
		job.left.erase(i)
		job.done.append(i)
		Sfx.play("creak")
		if job.done.size() >= job.need: return _hung()
		G.say("%d of %d" % [job.done.size(), job.need], Color.WHEAT)}
func _hung() -> void:
	var k: String = job["for"]
	_done()
	if not Guilds.push(f.world, town.t, k, "hang", 0.24, 14.0): G.say("It is %s street from here to the corner. Until somebody else gets up early" % _whose(k), Color.GOLD)
	G.hero.gain("shadow", 22.0, f.world)
	_key = []
func _whose(k: String) -> String: return {"masons": "a masons'", "bakers": "a bakers'", "smiths": "a smiths'", "wagoners": "a wagoners'", "surgeons": "a surgeons'", "weavers": "a weavers'"}[k]
func _done() -> void:
	job = {}
	for a in lads: if is_instance_valid(a) and not a.dead: f.remove(a)
	lads.clear()
func _watched() -> void: # the apprentices go from door to door, and look round
	if lads.any(func(a): return not is_instance_valid(a) or a.dead):
		_done()
		return
	var all := signs()
	var me: Vector3 = f.player.position
	for i in lads.size():
		var a := lads[i]
		if a.position.distance_to(a.post) < 1.8:
			job.to[i] = (job.to[i] + 1 + randi() % 3) % all.size()
			a.post = f.citywork.at(f.citywork._open(all[job.to[i]].at))
		if not f.prowl.busy.get("guild", false): continue
		var d: Vector3 = (me - a.position).slide(Vector3.UP)
		if d.length() > 11.0 or (-a.basis.z).dot(d.normalized()) < 0.35 or not f.clear_line(a.position + Vector3.UP * 1.5, me + Vector3.UP * 1.5): continue
		f.prowl.busy = {}
		job.caught += 1
		G.say(["\"Oi! That is our door!\"", "\"You again! Get down from there!\"", "\"Right. I am fetching everybody.\""][mini(job.caught - 1, 2)], Color.SALMON)
		if job.caught >= 3:
			var k: String = job["for"]
			_done()
			Guilds.own(f.world, town.t).did["hang " + k] = f.world.s.hour
			G.say("Six of them take the cloth, and carry it round the square singing", Color.SALMON)
		return

func marks() -> Array:
	if job.is_empty() or not is_instance_valid(town) or f.dungeon: return []
	var all := signs()
	return job.left.map(func(i): return {"pos": f.flat(f.citywork.at(all[i].at)), "name": "Colours", "col": Color(Guilds.KINDS[job["for"]].col).lightened(0.4)})
func spots() -> Array:
	var out := []
	if not is_instance_valid(town) or f.dungeon: return out
	for k in masters: if is_instance_valid(masters[k]): out.append({"pos": masters[k].position, "r": 3.0, "label": "Speak with %s" % masters[k].title, "do": speak.bind(k)})
	if not job.is_empty() and f.prowl.busy.is_empty():
		var all := signs()
		for i in job.left:
			var p: Vector3 = f.citywork.at(all[i].at)
			out.append({"pos": Vector3(p.x, f.player.position.y, p.z), "r": 1.8, "label": "Take that down, and hang the colours of %s" % Guilds.KINDS[job["for"]].name, "do": _hang.bind(i)})
	return out

# ---------------------------------------------------------------- talking to a master
func speak(k: String) -> void:
	var d: Vector3 = f.player.position - masters[k].position
	masters[k].rotation.y = atan2(-d.x, -d.z)
	G.ui.open_deeds(masters[k].title, _words.bind(k), deeds.bind(k))
func _words(k: String) -> String:
	var t: Dictionary = town.t
	var q := _rec()
	var g: Dictionary = Guilds.KINDS[k]
	var out: String = g.say
	var street: String = town.plan.wards[ward()].name
	if q.won == "":
		var share := roundi(50.0 * (1.0 + (q.tilt if k == q.b else -q.tilt)))
		var o := Guilds.other(q, k)
		out += "\n\n%s want %s, and so do %s. As it stands, %d doors in 100 are for %s." % [Guilds._cap(g.name), street, Guilds.KINDS[o].name, share, g.name]
		out += "\n\nIf %s get it, %s for forty days. If %s do, %s." % [g.name, g.gift, Guilds.KINDS[o].name, Guilds.KINDS[o].gift]
	else:
		out += "\n\n%s %s for another %d days. In %s, %s." % [Guilds._cap(g.name), "share %s with %s" % [street, Guilds.KINDS[Guilds.other(q, k)].name] if q.won == "both" else "have %s" % street, ceili((q.until - f.world.s.hour) / 24.0), t.name, g.bad if q.out > f.world.s.hour else g.gift]
	if f.world.at_war(t.owner, G.nation()): out += "\n\n[color=#9a9384]This is a city of the %s. What helps it does not help us.[/color]" % f.world.nation(t.owner).adj
	return out + "\n\n[color=#9a9384]%s[/color]" % ("They would do a good deal for you." if Guilds.liked(t, k) >= Guilds.TRUST else "They like you." if Guilds.liked(t, k) >= Guilds.FRIEND else "They do not like you." if Guilds.liked(t, k) < -8.0 else "They hardly know you.")

func book(k: String) -> Dictionary: # the other side's pattern book, and the house it is kept in
	var o := Guilds.other(_rec(), k)
	var t: Dictionary = town.t
	for kind in ["guildhall", "workshop", "warehouse", "shop"]:
		var list := range(town.plan.plots.size()).filter(func(i): return Houses.kind_of(town.plan.plots[i]) == kind and f.prowl.of(t.id, i).trouble == "")
		if list.is_empty(): continue
		var i: int = list[posmod(hash([f.world.s.seed, t.id, o, _rec().n]), list.size())]
		var h: Dictionary = f.prowl.of(t.id, i)
		return {"type": "lift", "sid": t.id, "i": i, "item": "the pattern book of %s" % Guilds.KINDS[o].name, "week": _rec().n, "grade": h.grade, "gold": 40 + 15 * h.grade, "inf": 6, "guild": k,
			"text": "Fetch the pattern book of %s from %s in %s, for %s" % [Guilds.KINDS[o].name, Houses.title(f.world, t, h), t.name, Guilds.KINDS[k].name]}
	return {}

func deeds(k: String) -> Array:
	var out := []
	var w: World = f.world
	var t: Dictionary = town.t
	var q := _rec()
	var g: Dictionary = Guilds.KINDS[k]
	var hero: Dictionary = G.hero.h
	var put := func(text: String, note: String, what: Callable, block := "") -> void: out.append({"text": text, "note": note, "block": block, "do": what})
	for c in hero.contracts.duplicate(): if c.type == "lift" and c.get("guild", "") == k and c.sid == t.id and Swag.holds(hero, c): put.call("Put %s on the bench" % c.item, "", func() -> void:
		Swag.deliver(hero, c)
		G.finish(c, "Four people read it at once, and one of them laughs.")
		Guilds.push(w, t, k, "book", 0.32, 20.0)
		_again())
	if q.won == "":
		put.call("\"Give me your colours. I will hang them.\"", "Five doors at most, while the other side's apprentices are not looking.", func() -> void:
			G.ui.close()
			hang(k), "You are at it already" if not job.is_empty() else "Everybody is still talking about the last time" if Guilds.lately(w, t, k, "hang") else "")
		var b := book(k)
		if not b.is_empty() and not hero.contracts.any(func(c): return c.get("guild", "") != "" and c.sid == t.id): put.call("\"What do they know that you do not?\"", "%s. There is %s on that door. %d gold." % [b.text, Locks.title(b.grade), b.gold], func() -> void:
			G.accept(b)
			_again(), "You have enough to do" if hero.contracts.size() >= 6 else "They know it already" if Guilds.lately(w, t, k, "book") else "")
		put.call("\"Sit down with the other one. I will pour.\" (%d%%)" % roundi(100.0 * Guilds.odds(t, G.craft("speech"))), "Both would hold the street, and each would give half of what they promise.", func() -> void:
			var good := Guilds.table(w, t, G.craft("speech"))
			G.did("table", t.name)
			G.say("They shake hands as if both hands were hot. But they shake hands" if good else "It ends with a jug on the floor. They both blame the jug, and you", Color.GOLD if good else Color.SALMON)
			_again(), Guilds.table_block(w, t))
	var a := Guilds.host(w, t)
	put.call("Place an order: %d gold" % Guilds.cost(t, k), "Half of the worst stretch of wall is made good." if k == "masons" else "" if a.is_empty() else "%s for the %s: %s." % [MarketDay.LOTS[g.load].name, a.name, MarketDay.LOTS[g.load].does], func() -> void:
		hero.gold -= Guilds.cost(t, k)
		G.say(Guilds.order(w, t, k), Color.GOLD)
		Sfx.play("coin")
		_again(), Guilds.order_block(w, t, k, hero.gold))
	if w.at_war(t.owner, G.nation()):
		put.call("Leave 60 gold for their sick and their widows", "It is remembered.", func() -> void:
			hero.gold -= 60
			Guilds.push(w, t, k, "gift", 0.05, 13.0)
			_again(), "They will not take more so soon" if Guilds.lately(w, t, k, "gift") else "You have not got the gold" if hero.gold < 60 else "")
		put.call("\"What if you all had a cold? For a fortnight?\"", "Their tools go down, and %s." % g.bad, func() -> void:
			Guilds.down(w, t, k)
			G.gain_influence(10)
			G.say("By noon there is not a hammer, a loom or an oven to be heard. It is a remarkable cold", Color.GOLD)
			_again(), Guilds.down_block(w, t, k))
	return out
func _again() -> void:
	_key = []
	G.ui.refresh()
