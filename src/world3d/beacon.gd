class_name Beacon extends RefCounted
## The hill where The Last Dispatch begins: the fire, the strongbox and the one horse. Then the fight for it, the riders on the road behind you, whoever
## waits for you in the town, and the box, if you go back for the rest. What comes of it all is in Dispatch.
const OWNER := -700001
const LAST := 150.0          # seconds. Nobody has ever held it longer
var f: Node3D
var nodes := []
var runner: Actor
var deputy: Actor
var stood := 0.0
var _next := 0.0
var _wave := 0
var _t := 0.0
var _ride := 0.0
var _seen := false
var _warned := false
var _men := []               # those who have the hill now. q.guard is how many of them are left
var _said := ""

func _init(field: Node3D) -> void: f = field
func _q() -> Dictionary: return Dispatch.rec(f.world)
func here(o: float, s: float) -> Vector2: # o towards the place below
	var d: Vector2 = (Dispatch.below(f.world).pos - _q().at).normalized()
	return _q().at + d * o + d.orthogonal() * s

func tick(dt: float) -> void:
	var q := _q()
	if q.is_empty() or f.dungeon: return
	var gap: float = q.at.distance_to(f.flat(f.player.position))
	if q.stage == "post": _stand(dt, gap)
	elif q.stage == "ride" and not q.has("swapped"): return G.dispatch_swap() # also when the clock did it, or a save was read at the wrong moment
	elif q.stage == "ride" and not q.has("chased"): _chase(dt)
	_leave(dt)
	_t -= dt
	if _t > 0.0: return
	_t = 0.4
	if nodes.any(func(n): return not is_instance_valid(n)) or q.stage == "post" and q.sent == "" and not nodes.is_empty() and not is_instance_valid(runner): clear() # the ground was swept while you were moved
	if gap < 420.0 and nodes.is_empty(): _build()
	elif gap > 460.0 and not nodes.is_empty(): clear()
	if q.stage == "ride" and not q.left.is_empty(): _watch(gap)
	_town()

func clear() -> void:
	for n in nodes: if is_instance_valid(n): n.queue_free()
	nodes = []
	f.clear_obstacles(OWNER)
	if is_instance_valid(runner) and not runner.dead: f.remove(runner)
	runner = null

# ---------------------------------------------------------------- the last of the Marshal
func _stand(dt: float, gap: float) -> void:
	var q := _q()
	if q.sent == "" or f.player.dead: return
	if gap > 60.0 and not _warned:
		_warned = true
		G.say("The beacon is the only thing between them and the horse", Color.SALMON)
	stood += dt
	_next -= dt
	if _next <= 0.0:
		_next = 21.0
		_wave += 1
		var kinds := ["militia", "spearman", "militia", "t_blade", "spearman", "t_great", "t_command", "t_command"]
		var a := _wave * 1.9
		for i in mini(3 + _wave, 8):
			var u: Actor = f.spawn(kinds[(i + _wave - 1) % mini(2 + _wave, kinds.size())], q.foe, f.at(q.at + Vector2.from_angle(a + i * 0.13) * (34.0 + i % 3 * 2.0)), 0.8 + 0.18 * _wave)
			u.target = f.player
		G.say(["They are on the hill", "More of them, from the other side", "\"There is only one of them up there!\"", "The keeper is down. The fire is still burning", "They have stopped shouting"][mini(_wave - 1, 4)], Color.SALMON)
	if stood > LAST or gap > 95.0: f.hit(null, f.player, 99999.0, "archery") # an arrow you did not see
func _leave(dt: float) -> void: # the horse, going away
	var q := _q()
	if not is_instance_valid(runner) or q.sent == "": return
	_ride += dt * 9.5
	var foot := Satchel.along(q.line, q.from)
	var hill: float = q.at.distance_to(foot)
	var p: Vector2 = q.at.lerp(foot, _ride / hill) if _ride < hill else Satchel.along(q.line, q.from + _ride - hill)
	var to: Vector3 = f.at(p) - runner.position
	runner.position = f.at(f.flat(runner.position + to * minf(dt * 5.0, 1.0)))
	runner.pace = 9.5
	if to.slide(Vector3.UP).length() > 0.05: runner.rotation.y = lerp_angle(runner.rotation.y, atan2(-to.x, -to.z), minf(dt * 6.0, 1.0))
	if _ride > 190.0:
		f.remove(runner)
		runner = null

func box() -> void: G.ui.open_deeds("The strongbox", _box_words, _box_deeds)
func _box_words() -> String:
	var q := _q()
	var w: World = f.world
	return "There is one horse. The Statute says that a seal and a written order never travel in one bag, because whoever took both could command an army with them. So does common sense.\n\n%s is waiting with one foot in the stirrup, and does not ask what it will be.\n\n%d of them are on the road below, and will be at %s in about %d hours." % [q.you.name, w.army(q.host).get("men", 400.0), Dispatch.below(w).name, Dispatch.MUSTER + 5.0]
func _box_deeds() -> Array:
	var q := _q()
	var w: World = f.world
	var out := []
	if q.sent != "" or q.stage != "post": return out
	var note := {"letter": "To %s. With a day's warning %s can fill its wall, and any host of ours that is near can be there first." % [Dispatch.town(w).name, Dispatch.below(w).name],
		"seal": "To %s. Whoever finds it here can send our hosts wherever they like. Whoever brings it back may be asked to keep it." % Dispatch.town(w).name,
		"flour": "To %s, across the hill, where they have not eaten since the week before last. It will win no battle." % (Dispatch.hamlet(w).name if q.hamlet >= 0 else "")}
	for k in q.left: out.append({"text": {"letter": "Send the warning", "seal": "Send the seal", "flour": "Load the horse with flour"}[k], "note": note[k], "block": "", "do": send.bind(k)})
	return out
func send(k: String) -> void:
	var q := _q()
	if q.stage != "post" or q.sent != "": return
	q.sent = k
	q.left.erase(k)
	stood = 0.0
	_next = 5.0
	_ride = 0.0
	G.ui.close()
	Sfx.play("command")
	G.say("%s is gone down the hill before you have finished the sentence. Every minute you stand here is a minute's lead" % q.you.name, Color.GOLD)

# ---------------------------------------------------------------- the road
func _chase(dt: float) -> void:
	var q := _q()
	_ride += dt
	if _ride < 4.0: return
	q["chased"] = true
	if q.hunters == 0: return G.say("Nobody is behind you. You know what that cost", Color.WHEAT)
	for i in q.hunters:
		var u: Actor = f.spawn("c_rider", q.foe, f.at(Satchel.along(q.line, maxf(q.from - 12.0 - i * 5.0, 0.0)) + Vector2(i * 1.5, 0)), 0.7)
		u.target = f.player
	G.say("%s behind you, on the road. They are not faster than you are, if you do not stop" % ["", "One rider", "Two riders", "Three riders"][q.hunters], Color.SALMON)

func _watch(gap: float) -> void: # they have a hammer
	var q := _q()
	for u in _men.duplicate():
		if is_instance_valid(u) and not u.dead: continue
		if is_instance_valid(u): q["guard"] -= 1 # the others were only swept away with the ground, and will be back
		_men.erase(u)
	if gap > 75.0: return
	for i in range(_men.size(), q.get_or_add("guard", 4)):
		var u: Actor = f.spawn(["militia", "militia", "spearman", "militia"][i], q.foe, f.at(here(2.0 + i % 2 * 3.0, -5.0 + i * 3.0)), 0.8)
		u.post = u.position
		_men.append(u)

# ---------------------------------------------------------------- the town
func _waits() -> bool: return _q().stage == "ride" and _q().office == "" and is_instance_valid(f.citywork.town) and f.citywork.town.t.id == _q().town
func _town() -> void:
	if not _waits():
		if is_instance_valid(deputy) and not deputy.dead: f.remove(deputy)
		deputy = null
		return
	if is_instance_valid(deputy): return
	var cw: CityWork = f.citywork
	var way: Vector2 = cw.town.plan.hall_dir()
	deputy = cw._somebody(cw._open(cw.town.plan.seats.hall.pos + way * 7.4 + way.orthogonal() * -1.8), 2203, f.world.nation(_q().nation).color.darkened(0.3), 1.03, false)
	deputy.title = "%s, the Marshal's deputy" % _q().deputy
	deputy.rotation.y = atan2(-way.x, -way.y)
func speak() -> void:
	_said = ""
	G.ui.open_deeds("%s, the Marshal's deputy" % _q().deputy, _words, _deeds)
func _words() -> String:
	var q := _q()
	if _said != "": return _said
	if q.acts.any(func(k): return k in ["letter", "seal"]): return "\"Is there anything else? I would rather hear all of it today.\""
	return "\"You are from the beacon. It has been burning since dawn, and nobody has come down.\" %s looks at your horse, and then at you. \"Say it.\"" % q.deputy
func _deeds() -> Array:
	var q := _q()
	var out := []
	var put := func(text: String, note: String, do: Callable) -> void: out.append({"text": text, "note": note, "block": "", "do": do})
	if q.office != "": return out
	for k in q.have: if k != "flour": put.call({"letter": "Give them the warning", "seal": "Give them the seal"}[k], "", give.bind(k))
	if not out.is_empty(): return out
	var why := Dispatch.claim(f.world)
	if Dispatch.may(f.world):
		put.call("Take the seal under the emergency clause", " ".join(why) + " \"I can do the work. I cannot be the one they look at.\"\n\nEight days. You may send a host to relieve a place without asking first. The council votes on you before it runs out, and it dislikes the clause.", answer.bind("emergency"))
		put.call("Take it for a season, with a public account", "Twenty-four days. The other seats think better of you for it.", answer.bind("term"))
		put.call("\"No. It should be you.\"", "%s will remember who said so." % q.deputy, answer.bind("pass"))
	else:
		put.call("\"Then you are Marshal now.\"", "%sThe seal, or two things done, would be enough for the council to hear your name.%s" % [" ".join(why) + " " if not why.is_empty() else "", " There may still be something in the box on that hill." if not q.left.is_empty() else ""], answer.bind("pass"))
	return out
func give(k: String) -> void:
	_said = Dispatch.deliver(f.world, k)
	G.did("speak", "dispatch-" + k)
	G.gain_influence(6.0)
	G.hero.gain_level_xp(70.0)
	G.ui.map_dirty = true
	G.ui.refresh()
func answer(how: String) -> void:
	G.ui.close()
	Dispatch.take(f.world, how, G.hero.h.name)
	G.hero.gain("command", 14.0, f.world)
	_town()
	G.save_game()

# ---------------------------------------------------------------- what there is to do
func spots() -> Array:
	var q := _q()
	if q.is_empty() or not Dispatch.on(f.world): return []
	var out := []
	var put := func(p: Vector3, r: float, label: String, do: Callable) -> void: out.append({"pos": p, "r": r, "label": label, "do": do})
	if q.stage == "post":
		if q.sent == "":
			put.call(f.at(here(-2.0, 3.4)), 3.4, "Open the strongbox: one horse, and three things to send" if q.left.size() > 2 else "Open the strongbox: one horse, and two things to send", box)
			put.call(f.at(here(8.0, 0.0)), 4.0, "Count them", func():
				_seen = true
				var a: Dictionary = f.world.army(q.host)
				G.say("%d of the %s, with %s in front. %s has %d on its wall, and is asleep" % [a.men, f.world.nation(q.foe).adj, a.commander, Dispatch.below(f.world).name, Dispatch.below(f.world).garrison], Color.WHEAT))
		return out
	if not q.left.is_empty(): put.call(f.at(here(-2.0, 3.4)), 3.4, "Take what is left in the box", _back)
	if "flour" in q.have: put.call(f.at(Dispatch.hamlet(f.world).pos), 22.0, "Unload the flour", func():
		G.say(Dispatch.deliver(f.world, "flour"), Color.LIGHT_GREEN)
		G.did("speak", "dispatch-flour")
		G.hero.gain_level_xp(70.0)
		G.ui.map_dirty = true)
	if _waits() and is_instance_valid(deputy) and not deputy.dead: put.call(deputy.position, 3.4, "Speak with the Marshal's deputy", speak)
	return out
func _back() -> void:
	var got := Dispatch.fetch(f.world)
	G.say("You have %s. The Marshal is lying where the horse stood, and somebody has already had the boots" % " and ".join(got.map(func(k): return Dispatch.THINGS[k].what)), Color.GOLD)
	Sfx.play("command")

func marks() -> Array: # for the compass
	var q := _q()
	if not Dispatch.on(f.world): return []
	if q.stage == "post": return [{"pos": here(-2.0, 3.4), "name": "The strongbox"}] if q.sent == "" else []
	var out := []
	if q.have.any(func(k): return k != "flour") or q.office == "" and Dispatch.may(f.world): out.append({"pos": Dispatch.town(f.world).pos, "name": "%s: the deputy" % Dispatch.town(f.world).name})
	if "flour" in q.have: out.append({"pos": Dispatch.hamlet(f.world).pos, "name": Dispatch.hamlet(f.world).name})
	if not q.left.is_empty() and q.raid < INF: out.append({"pos": q.at, "name": "The box (%d h)" % ceili(q.raid - f.world.s.hour)})
	return out

# ---------------------------------------------------------------- the hill itself
func _build() -> void:
	var q := _q()
	var o: Vector3 = f.at(q.at)
	var put := func(p: Vector2, h := 0.0) -> Vector3: return f.at(p) - o + Vector3.UP * h
	var d: Vector2 = (Dispatch.below(f.world).pos - q.at).normalized()
	var yaw := atan2(-d.x, -d.y)
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, "beacon"])
	var b := MB.new()
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	for i in 26: # a ring of stones, open towards the road
		var a := i * TAU / 26.0
		var p: Vector2 = q.at + Vector2.from_angle(a) * 11.0
		if (p - q.at).normalized().dot(-d) > 0.9: continue
		stone.box(put.call(p, 0.3), Vector3(2.3, 0.8 + r.randf() * 0.35, 0.65), Color(0.55, 0.53, 0.49).darkened(r.randf() * 0.2), Vector3(0, -a + PI / 2 + r.randf_range(-0.1, 0.1), 0))
	for i in 5: stone.cyl(put.call(q.at, i * 0.62 + 0.2), 2.5 - i * 0.16, 2.4 - i * 0.16, 0.64, Color(0.52, 0.5, 0.47).darkened(0.06 * (i % 2)), 10)
	for i in 6: # the basket
		var a := i * TAU / 6.0
		b.cyl(put.call(q.at + Vector2.from_angle(a) * 1.0, 3.2), 0.07, 0.07, 1.5, Color(0.2, 0.2, 0.22), 4)
	b.cyl(put.call(q.at, 3.25), 1.15, 0.95, 0.35, Color(0.18, 0.17, 0.17), 8)
	for i in 7: b.box(put.call(q.at + Vector2.from_angle(i * 0.9) * 0.4, 3.75), Vector3(0.2, 0.2, 1.7), Models.WOOD.darkened(0.3), Vector3(0.3, i * 0.9, 0))
	Sites.tent(b, put.call(here(-5.5, -5.0)), yaw + 0.8, Vector3(3.2, 2.2, 3.6), Color(0.52, 0.47, 0.38), func(p: Vector3) -> float: return f.ground(o.x + p.x, o.z + p.z) - o.y)
	Dressing.woodpile(b, put.call(here(-6.5, 1.0)), yaw + PI / 2, 2.6)
	Dressing.barrel(b, put.call(here(-3.6, -6.8)))
	Dressing.trough(b, put.call(here(-7.6, 5.4)), yaw)
	Sites.spears(b, put.call(here(3.4, -6.0)), yaw)
	var box_: Vector3 = put.call(here(-2.0, 3.4))
	b.box(box_ + Vector3.UP * 0.34, Vector3(1.15, 0.62, 0.7), Color(0.30, 0.24, 0.18), Vector3(0, yaw, 0)).box(box_ + Vector3.UP * 0.70, Vector3(1.2, 0.14, 0.76), Color(0.24, 0.24, 0.27), Vector3(0, yaw, 0))
	if "flour" in q.left: Dressing.sacks(b, put.call(here(-3.6, 5.0)), 0.3)
	if q.stage != "post": # under a cloak
		b.ball(put.call(here(-4.6, 2.2), 0.18), 0.95, f.world.nation(q.nation).color.darkened(0.25), 0.32, 8)
		b.ball(put.call(here(-4.6, 0.9), 0.2), 0.24, Models.STEEL, 1.0, 7)
	var n: Node3D = b.node()
	n.position = o
	n.visibility_range_end = 620.0
	f.outdoors.add_child(n)
	nodes.append(n)
	f.ambience.flame(n, put.call(q.at, 3.9), 2.4)
	f.add_obstacle([o.x, o.z, 2.7, OWNER])
	if q.stage == "post" and q.sent == "":
		runner = f.spawn("c_rider", q.nation, f.at(here(-5.6, 3.0)))
		runner.calm = true
		runner.title = q.you.name
		runner.rotation.y = yaw
		runner.post = runner.position
