class_name Council extends RefCounted
## Two captains in front of a hall who do not agree, and a hollow above the enemy's town from which you can see which of them is right.
const OWNER := -7700000
var f: Node3D
var cw: CityWork
var town: Town
var cast := []
var hide := Vector2.INF      # on the map
var _node: Node3D
var _for := -1
var _t := 0.0
func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func on() -> bool: return is_instance_valid(town) and town == cw.town and Campaign.now(f.world).get("from", -1) == town.t.id and town.t.owner == G.nation() and Dissent.open(f.world) and f.moot.on()

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	_hollow()
	if cw.town != town or not on():
		for a in cast: if is_instance_valid(a) and not a.dead: f.remove(a)
		cast.clear()
		town = cw.town
	if not on() or not cast.is_empty(): return
	var at: Vector2 = f.moot._at()
	var to: Vector2 = f.moot._toward()
	var sides: Array = Dissent.now(f.world).sides
	for i in 2: # either side of the way to the Warden, face to face
		var side := to.orthogonal() * (1.0 if i == 0 else -1.0)
		var a := cw._somebody(cw._open(at + to * 3.6 + side * 2.0), 1601 + i * 7 + sides[i].host, f.world.nation(G.nation()).color.darkened(0.15 + 0.25 * i), 1.05, false)
		a.title = "%s, captain" % sides[i].name
		a.rotation.y = atan2(-side.x, -side.y)
		cast.append(a)

func _hollow() -> void:
	var w: World = f.world
	var sid: int = Campaign.now(w).sid if Dissent.open(w) else -1
	if sid != _for:
		_for = sid
		hide = place(w, w.s.setts[sid]) if sid >= 0 else Vector2.INF
		if is_instance_valid(_node): _node.queue_free()
		_node = null
	if sid < 0: return
	var near: bool = f.flat(f.player.position).distance_to(hide) < 220.0
	if near and not is_instance_valid(_node): _build()
	elif is_instance_valid(_node):
		_node.position = f.at(hide) # the scene moves under us now and then
		if not near:
			_node.queue_free()
			_node = null
static func place(w: World, t: Dictionary) -> Vector2: # dry, off the road, and as high as there is
	var best := Vector2.INF
	var top := -INF
	for i in 24:
		var p: Vector2 = t.pos + Vector2.from_angle(i * TAU / 24.0) * (World.radius(t) + 105.0)
		var h: float = w.land.ground(p.x, p.y)
		if h < 1.0 or w.land.has_road(p.x, p.y) or p.distance_to(t.pos + World.camp_offset(t)) < 70.0: continue
		if h > top:
			top = h
			best = p
	return best if best != Vector2.INF else t.pos + World.camp_offset(t) * 1.4
func _build() -> void: # cut thorn leaned on three stakes, and a blanket behind it
	_node = Node3D.new()
	f.add_child(_node)
	_node.position = f.at(hide)
	var d: Vector2 = f.world.s.setts[_for].pos - hide
	_node.rotation.y = atan2(d.x, d.y)
	var b := MB.new()
	for i in 3: b.cyl(Vector3((i - 1) * 1.1, 0, 0.9), 0.04, 0.03, 1.15, Dressing.WOOD, 6)
	for i in 22:
		var x := -1.5 + i * 0.143
		b.box(Vector3(x, 0.42 + 0.12 * sin(i * 2.3), 0.95 + 0.06 * cos(i * 1.7)), Vector3(0.05, 1.0, 0.05), Color("#4a4a2c").lerp(Color("#6a5a38"), fposmod(i * 0.37, 1.0)), Vector3(0.35 * sin(i * 1.9), 0, 0.7 * cos(i * 2.7)))
	b.box(Vector3(0, 0.05, -0.35), Vector3(1.2, 0.06, 1.9), Color("#6b5b49"), Vector3(0, 0.12, 0))
	b.box(Vector3(0.1, 0.13, -1.1), Vector3(0.55, 0.14, 0.32), Color("#8a7a5c"), Vector3(0, 0.2, 0))
	_node.add_child(b.node())

func spots() -> Array:
	var out := []
	if on() and cast.size() == 2 and is_instance_valid(cast[0]) and is_instance_valid(cast[1]):
		out.append({"pos": (cast[0].position + cast[1].position) * 0.5, "r": 3.2, "label": "Ask what the shouting is about", "do": hear})
	if is_instance_valid(_node) and Dissent.open(f.world): out.append({"pos": _node.position, "r": 3.0, "label": "Lie down behind the thorn and watch %s" % f.world.s.setts[_for].name, "do": watch})
	return out

func hear() -> void:
	G.ui.open_deeds("Two captains", words, deeds)
func words() -> String:
	var w: World = f.world
	var d := Dissent.now(w)
	var t: Dictionary = w.s.setts[Campaign.now(w).sid]
	var out := []
	for s in d.sides:
		var p: Dictionary = Dissent.PLANS[s.plan]
		var line := "[color=#e6c56a]%s[/color]: \"%s\"\nIt works if %s." % [s.name, p.says, p.claim]
		if d.seen.has(s.plan): line += " " + ("[color=#a8d8a0]It is so. You saw it %s.[/color]" if d.seen[s.plan].so else "[color=#e8a07a]It is not so. You saw it %s.[/color]") % _ago(w.s.hour - d.seen[s.plan].h)
		else: line += " [color=#9a9384]Nobody has been to look.[/color]"
		out.append(line)
	out.append("There is a hollow above %s with thorn in front of it. Walls and bread can be seen from there by day, fires and tempers by night. What is not so today can also be made so, by somebody who burns the right wagons or makes the right friends." % t.name)
	return "\n\n".join(out)
static func _ago(h: float) -> String: return "today" if h < 20.0 else "a day ago" if h < 44.0 else "%d days ago" % roundi(h / 24.0)
func deeds() -> Array:
	var d := Dissent.now(f.world)
	var out := []
	for s in d.sides:
		var o: Dictionary = d.sides.filter(func(x): return x != s)[0]
		out.append({"text": "\"%s is right.\"" % s.name, "note": "%s.%s" % [Dissent.PLANS[s.plan].name, "" if d.seen.has(o.plan) else " %s will want to know how you can be so sure without having looked." % o.name], "block": "", "do": settle.bind(s.plan)})
	out.append({"text": "\"Neither. We do it as it has always been done.\"", "note": "Nothing gained, and nothing risked.", "block": "", "do": settle.bind("none")})
	return out
func settle(plan: String) -> void:
	Dissent.pick(f.world, plan)
	G.did("speak", "dissent")
	Sfx.play("command")
	G.ui.close()
	G.ui.map_dirty = true
	G.say("They look at each other, and then at you, and both of them are disappointed" if plan == "none" else "%s it is, then" % Dissent.PLANS[plan].name, Color.WHEAT)
	_t = 0.0

func watch() -> void:
	if f.live: return G.say("Not with somebody after you", Color.SALMON)
	var day := World.daylight(f.world.s.hour)
	var told := Dissent.look(f.world, day)
	G.did("site", "hollow")
	G.pass_time(2.0)
	G.ui.map_dirty = true
	var said := told.map(func(k): return Dissent.PLANS[k]["so" if Dissent.now(f.world).seen[k].so else "not"]) if not Dissent.now(f.world).is_empty() else []
	if said.is_empty(): said = ["You lie there for two hours. What they are arguing about cannot be seen %s. Come back %s." % ["by day" if day else "in the dark", "after dark" if day else "in daylight"]]
	else: G.hero.gain_level_xp(40.0)
	G.ui.open_deeds("Behind the thorn", func() -> String: return "\n\n".join(said), func() -> Array: return [])
