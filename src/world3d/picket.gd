class_name Picket extends RefCounted
## A strike, on foot: a fire in a barrel and a crowd in the crafts quarter, three people who each know something, and the head of the house on the steps of the hall.
const OWNER := -7600000
var f: Node3D
var cw: CityWork
var town: Town
var cast := {}               # {part or "house": actor}
var crowd := []
var _node: Node3D
var _t := 0.0
func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func on() -> bool: return is_instance_valid(town) and town == cw.town and Strike.now(f.world).get("sid", -1) == town.t.id and town.t.owner == G.nation()
func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	if cw.town != town or not on():
		_clear()
		town = cw.town
	if not on() or is_instance_valid(_node): return
	_build()

func _clear() -> void:
	for a in cast.values() + crowd: if is_instance_valid(a) and not a.dead: f.remove(a)
	cast.clear()
	crowd.clear()
	if is_instance_valid(_node): _node.queue_free()
	_node = null
	f.clear_obstacles(OWNER)
func _ward(use: String, n: int) -> Dictionary:
	var w := cw.ward(use)
	return w if not w.is_empty() else town.plan.wards[n % town.plan.wards.size()]
func _build() -> void:
	var here := cw._open(cw.court(_ward("crafts", 0)) + Vector2(3.5, 0).rotated(town.t.id))
	_node = Node3D.new()
	town.add_child(_node)
	var b := MB.new()
	var p := Vector3(here.x, 0, here.y)
	b.cyl(p, 0.36, 0.4, 0.95, Color("#4a3a2e"), 10)
	for h in [0.2, 0.7]: b.cyl(p + Vector3.UP * h, 0.41, 0.41, 0.07, Color("#2e2c2b"), 10)
	for i in 5: b.box(p + Vector3(cos(i * 1.3) * 0.16, 1.0, sin(i * 1.3) * 0.16), Vector3(0.09, 0.5, 0.09), Color("#2a1c12"), Vector3(0.4 * cos(i), i, 0.4 * sin(i)))
	var side := Vector3(2.6, 0, 0).rotated(Vector3.UP, town.t.id * 1.7) # their banner, a bedsheet between two poles
	var back := side.normalized().cross(Vector3.UP) * 2.1
	var yaw := atan2(-side.z, side.x)
	for x in [-0.62, 0.62]: b.cyl(p + back + side * x, 0.05, 0.05, 2.7, Dressing.WOOD, 6)
	b.box(p + back + Vector3.UP * 2.1, Vector3(3.2, 0.95, 0.03), Color("#e6dfcc"), Vector3(0, yaw, 0))
	_node.add_child(b.node())
	var words := Label3D.new()
	words.text = {"boots": "WALK THERE YOURSELF", "arms": "FORGE IT YOURSELF", "wagons": "PULL IT YOURSELF"}[Strike.now(f.world).trade]
	words.font = Ornament.serif()
	words.font_size = 64
	words.pixel_size = 0.0040
	words.outline_size = 0
	words.modulate = Color("#6e1f1a")
	words.position = p + back + Vector3.UP * 2.1 - back.normalized() * 0.03
	words.rotation.y = atan2(-back.x, -back.z)
	_node.add_child(words)
	var behind: Label3D = words.duplicate() # it can be read from either side
	behind.position += back.normalized() * 0.06
	behind.rotation.y += PI
	_node.add_child(behind)
	var fire := OmniLight3D.new()
	fire.light_color = Color("#ff9a4a")
	fire.omni_range = 9.0
	fire.light_energy = 1.8
	fire.position = p + Vector3.UP * 1.6
	_node.add_child(fire)
	var o: Vector3 = cw.at(here)
	f.add_obstacle([o.x, o.z, 0.5, OWNER])
	for i in 6: # round the fire, with their hands out
		var d := Vector2.from_angle(i * TAU / 6.0 + 0.4)
		var a := cw._somebody(cw._open(here + d * 1.9), 1501 + i * 3 + town.t.id, Color.from_hsv(0.07 + 0.02 * i, 0.35, 0.36 + 0.03 * i), 1.0, false)
		a.rotation.y = atan2(-d.x, -d.y)
		crowd.append(a)
	cast["bought"] = crowd.pop_front()
	var q := cw._open(cw.court(_ward("merchants", 1)) + Vector2(-3, 1.5).rotated(town.t.id))
	cast["short"] = cw._somebody(q, 1531, Color("#39414d"), 1.0, false)
	q = cw._open(cw.court(_ward("poor", 2)) + Vector2(2, -3).rotated(town.t.id))
	cast["dead"] = cw._somebody(q, 1537, Color("#5a4a52"), 0.96, false)
	for k in Strike.PARTS: cast[k].title = Strike.PARTS[k].who
	var way := town.plan.hall_dir()
	cast["house"] = cw._somebody(cw._open(town.plan.seats.hall.pos + way * 7.6 - way.orthogonal() * 1.4), 1543, Color("#44304f"), 1.04, false)
	cast.house.title = "The head of the house"
	cast.house.rotation.y = atan2(-way.x, -way.y)

func spots() -> Array:
	var out := []
	if not on(): return out
	for k in Strike.PARTS: if not k in Strike.now(f.world).heard and _up(k): out.append({"pos": cast[k].position, "r": 3.0, "label": Strike.PARTS[k].ask, "do": ask.bind(k)})
	if _up("house"): out.append({"pos": cast.house.position, "r": 3.0, "label": "Speak with the head of the house", "do": steps})
	return out
func _up(k: String) -> bool: return cast.has(k) and is_instance_valid(cast[k]) and not cast[k].dead

func ask(k: String) -> void:
	var s: Dictionary = Strike.PARTS[k]
	var cost: int = {"short": 0 if Quarters.rec(town.t, "merchants").like >= 12.0 else 25, "dead": 0, "bought": 8}[k]
	if cost > 0 and not G.pay(cost): return G.say("You have not got %d gold" % cost, Color.SALMON)
	var real := Strike.hear(f.world, k)
	G.did("speak", "strike" + k)
	G.ui.map_dirty = true
	G.ui.open_deeds(s.who, func() -> String: return "%s%s" % [s.real if real else s.not, "\n\n[color=#e6c56a]So that is it: %s.[/color]" % s.found if real else ""], func() -> Array: return [])

func steps() -> void:
	var w: World = f.world
	var q := Strike.now(w)
	if q.is_empty(): return
	var who: String = Strike.TRADES[q.trade].who
	G.ui.open_deeds("On the steps of the hall", func() -> String:
		var out := "\"They want more,\" says the head of the house. \"Everybody wants more. There is a war on, and the %s are standing round a barrel.\"\n\nAs long as they are, %s." % [who, Strike.TRADES[q.trade].bad]
		if Strike.known(w): out += "\n\n[color=#e6c56a]You know what it is about: %s.[/color]" % Strike.PARTS[q.why].found
		elif q.heard.size() > 0: out += "\n\nYou have asked %d of the three who might know. It was not that." % q.heard.size()
		else: out += "\n\n[color=#9a9384]Three people might know more: a clerk in the merchants' streets, a woman in the poor quarter, and whoever is loudest at the fire.[/color]"
		return out, func() -> Array: return [
			{"text": "Say out loud what it is about", "note": "In front of everybody. After that they will work nights for us: %s, for a fortnight." % Strike.TRADES[q.trade].good, "block": "" if Strike.known(w) else "You do not know yet", "do": end.bind("truth")},
			{"text": "Pay them yourself: 160 gold", "note": "They go back in.", "block": "You have not got 160 gold" if G.hero.h.gold < 160 else "", "do": end.bind("paid")},
			{"text": "Go and stand by the barrel  ·  10 influence", "note": "They win. A week of nights for us, and the merchants will remember it.", "block": "Ask two of the three first, or nobody will know why you are there" if q.heard.size() < 2 else "Your name does not carry that far yet" if G.hero.h.influence < 10.0 else "", "do": end.bind("side")},
			{"text": "Send in the watch", "note": "It will be over in an hour. Some people do not forget that kind of hour.", "block": "", "do": end.bind("broken")}])
func end(how: String) -> void:
	var w: World = f.world
	if Strike.now(w).is_empty() or how == "paid" and not G.pay(160): return
	if how == "side": G.hero.h.influence -= 10.0
	var said := Strike.settle(w, how)
	if how == "broken": G.hero.h["honour"] = G.hero.h.get("honour", 0.0) - 8.0
	if how in ["truth", "side"]:
		Seats.mark(w, "raise", town.t.id, "you ended the strike of its %s" % Strike.TRADES[w.s.strike.trade].who)
		G.hero.gain_level_xp(90.0)
	G.did("speak", "strike")
	G.ui.close()
	G.ui.map_dirty = true
	Sfx.play("level" if how != "broken" else "command")
	G.say("%s +%d influence" % [said, G.gain_influence({"truth": 18.0, "side": 9.0, "paid": 6.0, "broken": 2.0}[how])], Color.GOLD if how == "truth" else Color.SALMON if how == "broken" else Color.WHEAT)
	_t = 0.0
