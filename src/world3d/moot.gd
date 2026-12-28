class_name Moot extends RefCounted
## Where a province speaks to its Warden: three county banners on a stone ring outside the hall of its capital, a lamp lit under each that will speak
## up for you, and the order of the day on a board. What an order does is in Warden.
const Building := preload("res://src/gfx/regional_building.gd")
const OWNER := -7300000
var f: Node3D
var cw: CityWork
var town: Town
var warden: Actor
var _node: Node3D
var _drawn := ""
var _t := 0.0

func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func _at() -> Vector2: return town.plan.moot
func on() -> bool: return is_instance_valid(town) and town == cw.town and _at() != Vector2.INF

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	if cw.town != town:
		if is_instance_valid(warden) and not warden.dead: f.remove(warden)
		warden = null
		if is_instance_valid(_node): _node.queue_free()
		_node = null
		f.clear_obstacles(OWNER)
		_drawn = ""
		town = cw.town
	if not on(): return
	var pid: int = town.t.province
	var look := "%d %s %s" % [town.t.owner, Warden.order(f.world, pid).get("kind", ""), Warden.voices(f.world, pid, G.nation())]
	if look != _drawn:
		_drawn = look
		_draw()
	if town.t.owner == G.nation() and town.t.battle < 0 and (not is_instance_valid(warden) or warden.dead):
		warden = cw._somebody(_at() + _toward() * 1.0, town.t.province * 57 + 3, Color("#5a4632"), 1.05, false)
		warden.title = Warden.title(f.world, pid) + ", Warden"
		var d := _toward()
		warden.rotation.y = atan2(d.x, d.y)
func _toward() -> Vector2: # it faces the middle of the square
	return -_at().normalized() if _at().length() > 1.0 else town.plan.hall_dir()

func _draw() -> void:
	if is_instance_valid(_node): _node.queue_free()
	f.clear_obstacles(OWNER)
	_node = Node3D.new()
	town.add_child(_node)
	var w: World = f.world
	var b := MB.new()
	var stone := b.surface(RegionalArt.material(RegionalArt.Surface.STONE))
	var p := Vector3(_at().x, 0, _at().y)
	var to := _toward()
	var bs := Basis(Vector3.UP, atan2(to.x, to.y))
	stone.cyl(p, 2.5, 2.4, 0.22, Color("#a59c88"), 14)
	stone.cyl(p + bs * Vector3(0, 0.2, -0.7), 1.5, 1.4, 0.2, Color("#b3aa95"), 12)
	var list: Array = w.s.provinces[town.t.province].counties
	var with := Warden.voices(w, town.t.province, G.nation())
	for i in 3: # each county's own colours, whoever holds it
		var c: Dictionary = w.s.counties[list[i]]
		var q := p + bs * Vector3((i - 1) * 1.7, 0.2, -1.5 - (0.5 if i == 1 else 0.0))
		var tall := 5.6 if i == 1 else 4.8
		var held: bool = w.s.setts[c.seat].owner == town.t.owner
		b.cyl(q, 0.08, 0.05, tall, Dressing.WOOD, 6)
		b.box(q + Vector3.UP * (tall - 0.25), Vector3(1.15, 0.07, 0.07), Dressing.WOOD, Vector3(0, bs.get_euler().y, 0))
		var cloth: Color = DB.COLORS[c.theme] if held else Color("#6b665d")
		b.box(q + bs * Vector3(0, tall - 1.35, 0.07), Vector3(0.95, 2.1, 0.03), cloth.darkened(0.12), bs.get_euler())
		b.box(q + bs * Vector3(0, tall - 1.35, 0.095), Vector3(0.12, 2.1, 0.02), Color("#efe2bd"), bs.get_euler())
		var lamp := q + bs * Vector3(0, 1.7, 0.3)
		b.box(lamp + bs * Vector3(0, 0.32, -0.14), Vector3(0.05, 0.05, 0.34), Dressing.WOOD, bs.get_euler())
		if list[i] in with: Building.lantern(b, lamp, 0.0)
		else: b.box(lamp, Vector3(0.2, 0.3, 0.2), Color("#3b3733"), bs.get_euler())
	var e := Warden.order(w, town.t.province)
	var board := p + bs * Vector3(2.0, 0, 0.7)
	for x in [-0.75, 0.75]: b.box(board + bs * Vector3(x, 0.95, 0), Vector3(0.10, 1.9, 0.10), Dressing.WOOD, bs.get_euler())
	b.box(board + Vector3.UP * 1.45, Vector3(1.7, 0.85, 0.07), Color("#5b4630"), bs.get_euler())
	b.box(board + bs * Vector3(0, 1.45, 0.045), Vector3(1.45, 0.68, 0.02), Color("#e8dcbb"), bs.get_euler())
	_node.add_child(b.node())
	var l := Label3D.new()
	l.text = "By order\n%s" % (Warden.EDICTS[e.kind].name if not e.is_empty() else "No order today")
	l.font = Ornament.serif()
	l.font_size = 44
	l.pixel_size = 0.0028
	l.modulate = Color("#2a1f14")
	l.outline_size = 0
	l.width = 480
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.position = board + bs * Vector3(0, 1.45, 0.062)
	l.basis = bs
	_node.add_child(l)
	var o: Vector3 = cw.at(_at())
	for x in [-1.7, 0.0, 1.7]:
		var q: Vector3 = o + bs * Vector3(x, 0, -1.7)
		f.add_obstacle([q.x, q.z, 0.3, OWNER])
	var q: Vector3 = o + bs * Vector3(2.0, 0, 0.7)
	f.add_obstacle([q.x, q.z, 0.75, OWNER])

func spots() -> Array:
	if not on() or town.t.owner != G.nation(): return []
	return [{"pos": cw.at(_at() + _toward() * 1.0), "r": 4.0, "label": "Speak with the Warden of %s" % f.world.s.provinces[town.t.province].name, "do": open}]

func open() -> void:
	if is_instance_valid(warden) and not warden.dead:
		var d: Vector3 = f.player.position - warden.position
		warden.rotation.y = atan2(d.x, d.z)
	G.ui.open_deeds("%s, Warden of %s" % [Warden.title(f.world, town.t.province), f.world.s.provinces[town.t.province].name], words, deeds)

func words() -> String:
	var w: World = f.world
	var pid: int = town.t.province
	var p: Dictionary = w.s.provinces[pid]
	var nat := G.nation()
	var with := Warden.voices(w, pid, nat)
	var need := Warden.needed(w, pid, nat)
	var e := Warden.order(w, pid)
	var out := ["\"I give one order at a time. If I gave two, they would keep the easier one.\""]
	out.append("[color=#e6c56a]%s[/color]: across %s, %s. It stands for %d more days%s." % [Warden.EDICTS[e.kind].name, p.name, Warden.EDICTS[e.kind].does, ceili((e.until - w.s.hour) / 24.0), ", because you asked" if e.by == "you" else ""] if not e.is_empty() else "There is no order on the board today.")
	var said := []
	for cid in p.counties:
		var c: Dictionary = w.s.counties[cid]
		var seat: Dictionary = w.s.setts[c.seat]
		said.append("%s: %s" % [c.name, "[color=#9fc79a]speaks for you[/color], for %d more days" % ceili((p.voices[cid] - w.s.hour) / 24.0) if cid in with else "in the hands of the %s" % w.nation(seat.owner).name if seat.owner != nat else "has nothing to say for you yet. Do something from the war table in %s" % seat.name])
	out.append("\n".join(said))
	out.append("\"%s\"" % ("Well. They tell me I should ask you. What is it to be?" if with.size() >= need else "I listen to counties, and not to people. Bring me %d of them." % need))
	var plan := Campaign.now(w)
	if not plan.is_empty(): out.append("[color=#e6c56a]The campaign against %s[/color]: %s" % [w.s.setts[plan.sid].name, "the hosts are at it." if plan.state == "marching" else "%d of 5 things done, %d hosts will march, in %s. It is all in your journal." % [Campaign.ready(w), Campaign.want(w), G.ui._days(plan.day - w.s.hour)]])
	return "\n\n".join(out)

func plan_words() -> String:
	return "The Warden sends everyone else out and unrolls the other map.\n\n\"One place, and one day. The hosts will be kept back for it. What gets done before then is what they will march with: one host for nothing, two for a little, four if you do all of it.\""
func plan_deeds() -> Array:
	var w: World = f.world
	var out := []
	for t in Campaign.targets(w, G.nation(), town.t.id):
		var c: Dictionary = w.s.counties[t.county]
		var gain: Array = Boons.swing(w, t.id, G.nation(), {}).notes
		out.append({"text": "%s, of the %s  ·  %d influence" % [t.name, w.nation(t.owner).name, Campaign.PRICE], "block": "Your name does not carry that far yet" if G.hero.h.influence < Campaign.PRICE else "",
			"note": "\n%s %s, %d km away.%s If the hosts within reach stormed it today: %s." % [World.TYPE_NAMES[t.type], "and seat of " + c.name + (", and the city all of %s looks to" % w.s.provinces[t.province].name if Warden.is_capital(w, t) else "") if t.seat else "in " + c.name,
				ceili(t.pos.distance_to(town.t.pos) / 500.0), " We would gain: %s." % ", ".join(gain) if not gain.is_empty() else "", Seats.pct(Seats.storm(w, t.id, G.nation()))], "do": lay.bind(t)})
	return out
func lay(t: Dictionary) -> void:
	G.hero.h.influence -= Campaign.PRICE
	Campaign.lay(f.world, t.id, town.t.id)
	G.did("speak", "campaign")
	Sfx.play("command")
	G.say("%s, in ten days. What has to be done first is in your journal" % t.name, Color.GOLD)
	G.ui.map_dirty = true
	open()
func bread() -> void:
	if not G.pay(Campaign.BREAD): return
	f.world.s.campaign.bread = true
	G.say("It is baked twice, so that it will keep, and so that nobody will steal it", Color.KHAKI)
	G.ui.refresh()
func call_off() -> void:
	Campaign.end(f.world, false, "The campaign is called off")
	G.ui.refresh()

func deeds() -> Array:
	var w: World = f.world
	var pid: int = town.t.province
	var nat := G.nation()
	var short := Warden.needed(w, pid, nat) - Warden.voices(w, pid, nat).size()
	var e := Warden.order(w, pid)
	var out := []
	var plan := Campaign.now(w)
	if plan.is_empty():
		var some: bool = not Campaign.targets(w, nat, town.t.id).is_empty()
		out.append({"text": "\"Send them out. I want to talk about a campaign.\"", "note": "Name an enemy town and a day. Ten days of work, and then the hosts march on it together.", "block": "" if some else "There is no enemy town that our roads lead to", "do": func(): G.ui.open_deeds("The other map", plan_words, plan_deeds)})
	elif plan.state == "laying":
		out.append({"text": "Pay for the bread: %d gold" % Campaign.BREAD, "note": "Every host sets out with full wagons.", "block": "It is paid for" if plan.bread else "You have not got %d gold" % Campaign.BREAD if G.hero.h.gold < Campaign.BREAD else "", "do": bread})
		out.append({"text": "Call off the campaign", "note": "", "block": "", "do": call_off})
	for k in Warden.EDICTS:
		var q: Dictionary = Warden.EDICTS[k]
		var no := "It is on the board already" if e.get("kind", "") == k else "%d more %s would have to speak for you" % [short, "county" if short == 1 else "counties"] if short > 0 else ""
		out.append({"text": q.name, "note": "Across %s, %s." % [w.s.provinces[pid].name, q.does], "block": no, "do": ask.bind(k)})
	return out

func ask(kind: String) -> void:
	Warden.declare(f.world, town.t.province, kind, "you")
	G.did("speak", "warden" + kind)
	Sfx.play("command")
	G.say("%s, for twenty days. The counties have said their piece, and the lamps go out. +%d influence" % [Warden.EDICTS[kind].name, G.gain_influence(12.0)], Color.GOLD)
	G.ui.close()
