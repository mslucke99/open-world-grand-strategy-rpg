class_name LastNight extends RefCounted
## The last night of the third year, at the ford. It has eight bells. At each of them something is said, something has to be got through, and there is a rest by the fire. What
## comes is what you left behind, and who stands there is whoever you earned. world.s.tale.last = {bell, told: [deeds], boon, paid: {debt: how it was settled}}.
const AT := [0.0, 18.2, 19.5, 21.0, 22.5, 24.3, 26.4, 29.2, 30.6]
const DEBTS := ["held", "kept", "went", "host"]
const TELLS := 4
## What the land makes of a thing that you did. It gives it back in the next hour.
const BOONS := {
	"line": {"kinds": ["battle", "boss", "duel", "contract", "table"], "says": "It thinks about that. When you look round there are four more people standing on the bank, very close together. You do not know them. They know you."},
	"rest": {"kinds": ["bury", "found", "wreck", "murder"], "says": "It has gone very still. Out in the dark, some of those who were coming have sat down, and taken off their boots."},
	"hands": {"kinds": ["heal", "share", "spare", "sat"], "says": "Somebody has put a hand between your shoulders. It is quite warm. There is nobody there."},
	"wall": {"kinds": ["bridge", "works", "forge", "stopped"], "says": "There is a wall along the ford, to about the height of your knee. It is dry stone. Each of the stones sits as it ought to."},
	"lights": {"kinds": ["site", "marvel", "road", "sail"], "says": "The snow has begun to shine, a little, from underneath. You can see every one of them, a long way off, and they can see that you can."},
	"shorter": {"kinds": ["burgle", "pocket", "beaten", "enforce", "sack"], "says": "It has heard worse. It has heard worse from people who said that it was somebody else. It seems to like it that you did not. The next hour is a short one."}}
var f: Node3D
var pending := ""            # what is to be said as soon as it is quiet
var back := ""               # and what is said when the bank is clear
var foes: Array = []
var allies: Array = []
var lost: Actor
var guide: Actor
var _t := 0.0
var _long := 0.0
var _slide := 0.0            # hours still to go by, while everybody sits there
var _done := false
var ten := TenThings.new(self)

func _init(field: Node3D) -> void: f = field
func rec() -> Dictionary: return Tale.rec(f.world).get_or_add("last", {"bell": 0, "told": [], "boon": "", "paid": {}})
func on() -> bool: return f.occasion.on() and f.occasion.day.get("id", "") == "last_night"

# ---------------------------------------------------------------- what the stage manager asks of us
func dress(o: Occasion) -> void: # the set has just gone up
	pending = ""
	back = ""
	foes = []
	allies = []
	lost = null
	guide = null
	_slide = 0.0
	_done = false
	Tale.rec(f.world).occ[o.day.id]["on"] = true # nobody can miss it now
	o.data = o.data.duplicate()
	o.special = {"next": _next, "tell_or_next": _tell_or_next, "owe": _owe, "dark": _dark.bind(true), "light": _dark.bind(false), "lost": _lost, "sent": func(): _later("went4", 7.0), "marget_comes": _marget, "eight": func(): o._toll(8), "after": _after,
		"wave3": wave.bind("dreams", 0, "back3"), "wave5": wave.bind("deep", 3, "back5")}
	for i in 3: o.special["tell%d" % (i + 1)] = tell.bind(i)
	for k in DEBTS: o.special["wave_" + k] = _fight_debt.bind(k)
	for k in ["rota", "sit", "isaude", "tam", "crown", "notyet", "ash", "sell", "land", "back", "no"]: o.special["end_" + k] = end.bind(k)
	Story.quiet(f.world, 1.0, o.here, 1200.0)
	if rec().bell > 1: o.data["start"] = "b%d" % rec().bell # picked up where it was put down
func facts() -> Dictionary:
	var w: World = f.world
	var out := {"all_paid": unpaid().is_empty(), "ended": Tale.rec(w).get("ended", ""), "crowned": crowned(w, G.hero.h), "host_was": LooseEnds.host_was(w)}
	for k in ["berta", "hob", "linnet"]: out[k + "_here"] = People.here(w, k)
	var some := choices()
	for i in 3: out["has%d" % (i + 1)] = i < some.size()
	return out
func names() -> Dictionary:
	var w: World = f.world
	var t := w.nearest_sett(f.occasion.here)
	var small := w.nearest_sett(f.occasion.here, func(x): return x.id != t.id and x.type == 0)
	var who := Companies.living(w, t.id, 7)
	var out := {"lost_one": who.name, "lost_from": who.from, "Signed": Story.spell(Book.count(w)).left(1).to_upper() + Story.spell(Book.count(w)).substr(1), "small_place": small.get("name", t.name)}
	var some := choices()
	for i in some.size():
		out["deed%d" % (i + 1)] = "Tell it about %s." % Deeds.text(some[i])
		out["answer%d" % (i + 1)] = BOONS[boon_of(some[i].kind)].says
	return out
static func boon_of(kind: String) -> String:
	for k in BOONS: if kind in BOONS[k].kinds: return k
	return "lights"
static func crowned(w: World, h: Dictionary) -> bool: # whoever could take the whole of it
	var me: int = w.s.player_nation
	return me >= 0 and w.s.setts.filter(func(t): return t.owner == me).size() * 5 >= w.s.setts.size() * 3 or h.get("influence", 0.0) > 900.0
func choices() -> Array: # three things you did that it has not heard, as unlike one another as may be
	var told: Array = rec().told
	var out := []
	var had := {}
	for d in Deeds.untold(G.hero.h) + G.hero.h.get("deeds", []) + [Deeds.small(f.world)]:
		var k := boon_of(d.kind)
		if out.size() >= 3 or had.has(k) or told.any(func(x): return x.kind == d.kind and x.place == d.place): continue
		had[k] = true
		out.append(d)
	return out
func unpaid() -> Array:
	var w: World = f.world
	return DEBTS.filter(func(k): return not Tale.did(w, "debt_" + k) and not rec().paid.has(k))

# ---------------------------------------------------------------- the hours
func tick(dt: float) -> void:
	if not on(): return
	if _slide > 0.0:
		var step := minf(_slide, dt * 0.55) if not Talk.hasty else _slide
		_slide -= step
		f.world.advance(step)
	_long += dt
	_t -= dt
	if not foes.is_empty() or back != "" and pending == "" and lost == null: _watch(dt)
	if lost != null: _seek()
	if _t > 0.0 or pending == "" or _slide > 0.0: return
	if f.live or f.in_danger or f.player.dead or f.talk.on() or f.player.mounted or f.flat(f.player.position).distance_to(f.occasion.here) > 24.0: return
	var beat := pending
	pending = ""
	f.occasion.begin(beat)
func over() -> void: # a talk is finished, or something broke in on it, or you walked off. If nothing has come of it, it is said again when you are back
	f.player.hands = ""
	if pending == "" and back == "" and foes.is_empty() and lost == null and not _done: _later(f.occasion.beat, 2.0)
func _later(beat: String, secs := 1.2) -> void:
	pending = beat
	_t = secs if not Talk.hasty else 0.2
func _next() -> void:
	var q := rec()
	q.bell = maxi(q.bell, 1) + 1
	var to: float = AT[mini(q.bell, 8)]
	var h := fmod(f.world.s.hour, 24.0)
	if h < 12.0: h += 24.0
	_slide = maxf(to - h, 0.0)
	f.get_tree().create_timer(0.1 if Talk.hasty else _slide / 0.55).timeout.connect(func(): if is_instance_valid(f) and on(): f.occasion._toll(q.bell))
	_later("b%d" % q.bell, 3.0)
func _tell_or_next() -> void:
	if rec().told.size() < TELLS and not choices().is_empty(): _later("tell", 2.0)
	else: _next()
func tell(i: int) -> void:
	var some := choices()
	if i >= some.size(): return
	var d: Dictionary = some[i]
	rec().told.append({"kind": d.kind, "place": d.place, "n": d.n})
	d["told"] = true
	rec().boon = boon_of(d.kind)
	Tale.rec(f.world).get_or_add("told_it", []).append(Deeds.text(d))
	if rec().boon == "hands": f.heal(f.player, f.player.hero.st("max_hp"), false)
	if rec().boon == "wall": _wall()

func _wall() -> void: # it was not there when you last looked
	var o: Occasion = f.occasion
	var b := MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = 277
	for i in 30:
		var p := o._p((i - 14.5) * 0.72, -13.0 + absf(i - 14.5) * 0.12)
		for k in 2: b.box(p + Vector3(0, 0.16 + k * 0.30, 0), Vector3(0.68, 0.30, 0.44), Color("#8b877d").darkened(r.randf() * 0.25), Vector3(0, o.yaw + r.randf_range(-0.08, 0.08), 0))
	o.node.add_child(b.node())

# ---------------------------------------------------------------- what comes
func wave(kind: String, more: int, then: String) -> void:
	if ten.coming(kind): return _later(then, 3.0)
	more -= ten.fewer(kind)
	var w: World = f.world
	var o: Occasion = f.occasion
	var boon: String = rec().boon
	var full := Book.count(w)
	var n := clampi(12 + more - full / 9, 4, 14)
	var who := ["skeleton", "skeleton", "wraith"]
	match kind:
		"deep": who = ["skeleton", "wraith", "skeleton", "spider"]
		"held": who = ["wraith"]
		"went": who = ["t_blade", "archer", "spearman"]
	if kind in ["held", "went"]: n = 6
	if boon == "rest": n = maxi(roundi(n * 0.6), 3)
	if boon == "shorter": n = maxi(n - 3, 3)
	foes = []
	for i in n:
		var p := Vector2.INF
		for tries in 8:
			var q: Vector2 = o.here + Vector2.from_angle(-PI / 2.0 + (i - (n - 1) * 0.5) * 0.17 + tries * 0.21).rotated(-o.yaw) * (26.0 + (i % 3) * 3.0 + tries)
			if f.land.ground(q.x, q.y) > 0.4:
				p = q
				break
		if p == Vector2.INF: p = o.here + Vector2(0, -22).rotated(-o.yaw)
		var u: Actor = f.spawn(who[i % who.size()], Actor.MONSTER, f.at(p), f.foe_power() * (0.8 if boon != "wall" else 0.68))
		u.aggro = 80.0
		u.post = f.at(o.here)
		foes.append(u)
	if kind == "deep":
		var big: Actor = f.spawn("troll", Actor.MONSTER, f.at(o.here + Vector2(0, -31).rotated(-o.yaw)), f.foe_power() * 0.8)
		big.aggro = 80.0
		big.post = f.at(o.here)
		big.title = "Something that it dreamt"
		foes.append(big)
	if boon == "lights": for u in foes: u.max_hp *= 0.75
	if boon == "lights": for u in foes: u.hp = u.max_hp
	_stand(true)
	if boon == "line":
		for i in 4:
			var a: Actor = f.spawn("t_bulwark", f.player.side, o._p((i - 1.5) * 1.4, -9.5), f.foe_power() * 1.3)
			a.post = a.position
			a.title = "Somebody who was there"
			allies.append(a)
	ten.came(kind, foes)
	back = then
	_long = 0.0
	Sfx.play("horn")
func _stand(up: bool) -> void: # whoever has come to fight does, and the rest get behind the cart
	var o: Occasion = f.occasion
	for a in o.rest:
		if not is_instance_valid(a) or a.dead or not a.get_meta("fights", false): continue
		a.calm = not up
		a.side = f.player.side if up else -1
		a.hands = "" if up else "tuck"
	if not up:
		for a in allies: if is_instance_valid(a) and not a.dead: f.remove(a)
		allies = []
func _watch(dt: float) -> void:
	if rec().boon == "hands" and not f.player.dead: f.heal(f.player, f.player.hero.st("max_hp") * 0.025 * dt, false)
	foes = foes.filter(func(a): return is_instance_valid(a) and not a.dead)
	if _long > 110.0: # they are dreams. It turns over, and they are gone
		for a in foes: f.remove(a)
		foes = []
	if not foes.is_empty() or back == "": return
	_stand(false)
	ten.clear()
	rec().boon = ""
	_later(back, 2.4)
	back = ""
func _fight_debt(k: String) -> void:
	rec().paid[k] = "fought"
	G.hero.h["honour"] = G.hero.h.get("honour", 0.0) - 3.0
	wave(k, 0, "back6")
func fetch() -> void: # somebody has come to your door
	Curtain.over(G.ui, "Down to the ford", func() -> void:
		if f.talk.on(): f.talk.stop("")
		f.occasion.clear()
		if f.player.mounted: f.player.set_mounted(false)
		var p: Vector2 = Story.place(f.world, "last").pos
		var q: Vector2 = f.occasion._room(p + Vector2(0, 34), 2.0, 60)
		f.place_player(q))
func pick_up() -> void: # you went down. There are people here
	var p: Actor = f.player
	p.dead = false
	p.model.rotation = Vector3.ZERO
	p.status.clear()
	p.hero.hp = p.hero.st("max_hp") * 0.55
	p.position = f.occasion._p(0.6, 4.4)
	G.say("Somebody has you under the arms. You are by the fire. \"Up you get,\" they say. \"It's only four o'clock.\"", Color.WHEAT)
	if lost != null: _found(false)

# ---------------------------------------------------------------- who is still out
func _lost() -> void:
	var o: Occasion = f.occasion
	var at_ := o._room(o.here + Vector2(1, -0.25).rotated(-o.yaw) * 105.0, 3.0, 60)
	lost = f.spawn("militia", -1, f.at(at_))
	Cast.dress(lost, {"as": "f", "age": 38, "skin": 1, "cut": "scarf", "coat": "#6a4f48", "trim": "#c9bfa4"})
	lost.calm = true
	lost.slot = 1
	lost.post = lost.position
	lost.title = names().lost_one
	Occasion._lantern(lost.model, Vector3(-0.36, 0.72, -0.16))
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.4)
	glow.omni_range = 11.0
	glow.light_energy = 1.6
	glow.position = Vector3(-0.3, 1.4, -0.2)
	lost.model.add_child(glow)
	for i in 0 if ten.use("Nightfletch Mantle") else 3:
		var u: Actor = f.spawn(["wraith", "skeleton", "skeleton"][i], Actor.MONSTER, f.at(at_ + Vector2.from_angle(i * 2.1) * 9.0), f.foe_power() * 0.75)
		u.post = u.position
		foes.append(u)
	_long = 0.0
	G.ui.marker = at_
	G.say("There is a lantern, a good way along the river. It is on your compass.", Color.WHEAT)
func _seek() -> void:
	if not is_instance_valid(lost) or lost.dead: return _found(false)
	if guide == null:
		if lost.position.distance_to(f.player.position) < 5.0:
			guide = f.player
			f.talk.remark(lost.title, "Oh, thank goodness. Which way is it? I've been round this bush four times.", Color("#e8dcc0"))
	else:
		var to: Vector3 = f.player.position - lost.position
		lost.stride = 5.4 if to.length() > 9.0 else 3.4
		lost.post = f.player.position - to.normalized() * 2.4 if to.length() > 3.2 else lost.position
		if f.flat(lost.position).distance_to(f.occasion.here) < 15.0: return _found(true)
	if _long > 260.0: _found(false)
func _found(home: bool) -> void:
	for u in foes: if is_instance_valid(u) and not u.dead: f.remove(u)
	foes = []
	if G.ui.marker != Vector2.INF: G.ui.marker = Vector2.INF
	if is_instance_valid(lost) and home:
		f.occasion.folk["lost"] = lost
		lost.post = f.occasion._p(4.6, 1.4)
		for l in lost.model.find_children("*", "OmniLight3D", true, false): l.light_energy = 0.4
	elif is_instance_valid(lost): f.remove(lost)
	lost = null
	guide = null
	back = ""
	_later("home4" if home else "back4", 1.0)

# ---------------------------------------------------------------- what is owing
func _owe() -> void:
	var talked: String = f.occasion.beat
	if talked.begins_with("owe_"): rec().paid[talked.trim_prefix("owe_")] = "answered"
	var left := unpaid()
	if left.is_empty(): _tell_or_next()
	else: _later("owe_" + left[0], 2.0)
func _dark(yes: bool) -> void: # all the lamps
	if yes and ten.use("The Furnace Brand"): return
	for l in f.occasion.node.find_children("*", "OmniLight3D", true, false): l.visible = not yes
	for g in f.occasion.node.find_children("*", "GPUParticles3D", true, false): g.emitting = not yes

# ---------------------------------------------------------------- who has the watch
func end(how: String) -> void:
	var w: World = f.world
	var q := Tale.rec(w)
	q["ended"] = how
	Tale.mark(w, "ended")
	Tale.mark(w, "ended_" + how)
	if how in ["rota", "sit", "isaude", "tam", "sell", "land", "back", "no"]: Roster.rec(w)["ended"] = w.s.hour # nobody stands in the hedges any more
	match how:
		"rota": for c in w.s.counties.size(): Sleep.stir(w, c, 0.25 + Book.count(w) * 0.006)
		"sit", "isaude", "tam", "sell", "back": for c in w.s.counties.size(): Sleep.stir(w, c, 0.7)
		"land": for c in w.s.counties.size(): Sleep.stir(w, c, 0.9)
		"crown": for c in w.s.counties.size(): Sleep.stir(w, c, -1.0)
		"no": for c in w.s.counties.size(): Sleep.stir(w, c, Book.count(w) * 0.004)
		"ash": w.s["ash"] = true # there is nothing in the ground now but ground

	if how == "sit": Afterwards.keep_face(G.hero.h)
	w.log_event("story", {"rota": "The last night was stood at the ford by %s. In the morning somebody came down the lane to take the next one." % w.nearest_sett(f.occasion.here).name}.get(how, "The last night of the year was stood at the ford by %s." % w.nearest_sett(f.occasion.here).name), {"sid": w.nearest_sett(f.occasion.here).id})
	rec().bell = 8
	_later("b8", 3.0)
func _marget() -> void:
	var a: Actor = f.occasion.folk.get("marget")
	if a and is_instance_valid(a):
		a.stride = 1.5
		a.post = f.occasion._p(-1.0, -3.2)
func _after() -> void:
	_done = true
	var how: String = Tale.rec(f.world).ended
	Story.finish(f.world, "last_night")
	Afterwards.play(G.ui, f.world, how)
