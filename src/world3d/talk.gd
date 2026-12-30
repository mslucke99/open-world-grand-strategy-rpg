class_name Talk extends RefCounted
## People talking, out in the open. You are never held still: walk off in the middle and they will notice. What is said comes from a Telling. While you stand still
## the picture drifts in until it holds two people and a light; move, and it lets go.
const REACH := 9.0            # further from them than this and you have left
var f: Node3D
var tale: Telling
var id := ""
var who := {}                 # role -> Actor, or null for somebody only heard
var names := {}
var at := Vector3.INF
var line := {}                # {who, name, text, col, t, long}
var options: Array = []
var clock := INF              # how long they wait for an answer
var _silent := ""
var _wait := 0.0
var _gone := 0.0
var lean := 0.0               # how far the picture has drifted in
var acts := {}                # what the scene may ask of whoever began it: name -> Callable
var done: Callable            # told how it ended: "", "left" or "cut"
var _spawned: Array = []
var point := Vector3.INF      # something to look at, when there is nobody
var held := false             # the scene is waiting for something out in the world
static var hasty := false     # for tests: nobody reads

func _init(field: Node3D) -> void: f = field
func on() -> bool: return tale != null
func quiet() -> bool: return not on()

## who: {role: Actor}. Roles that are missing and have a look in the file are made, near `where`.
func begin(name_: String, data: Dictionary, people: Dictionary, where: Vector3, acts_ := {}, done_ := Callable(), more := {}) -> void:
	if on(): stop("cut")
	id = name_
	who = people.duplicate()
	at = where
	acts = acts_
	done = done_
	names = People.names(Soundings.tale(f.world), id if People.made(id) else "", G.hero.h)
	names.merge(more.get("names", {}), true)
	_more = more.get("facts", {})
	line = {}
	options = []
	clock = INF
	_wait = 0.0
	_gone = 0.0
	held = false
	point = Vector3.INF
	_cast = data.get("who", {})
	tale = Telling.new(data, func() -> Dictionary: return facts())
	for r in who: if is_instance_valid(who[r]): who[r].gaze = f.player.position + Vector3(0, 1.6, 0)
var _cast := {}
var _more := {}              # what else is true, just for this scene

func facts() -> Dictionary:
	var main: String = _cast.values().filter(func(x): return x is String and People.made(x))[0] if _cast.values().any(func(x): return x is String and People.made(x)) else ""
	var told := Soundings.tale(f.world)
	var out := People.facts(told, main, G.hero.h) if main != "" else {}
	for k in People.story(told): out[k] = true
	out["mounted"] = f.player.mounted
	out["gold"] = G.hero.h.gold
	out["grain"] = G.hero.h.get("grain", 0)
	out["company"] = G.hero.h.retinue.size()
	if f.player.dead: out["dead"] = true
	out.merge(_more, true)
	return out

func title(role: String) -> String:
	if role == "you": return G.hero.h.name
	var x: Variant = _cast.get(role, role)
	if x is String and People.made(x): return People.file(x).get("short", People.file(x).name)
	return String(x.get("name", role.capitalize())).format(names) if x is Dictionary else String(x)
func tint(role: String) -> Color:
	var x: Variant = _cast.get(role, {})
	if x is String and People.made(x): return Color(People.file(x).get("ink", "#e8d5a8"))
	return Color(x.get("ink", "#d8cdb4")) if x is Dictionary else Color("#d8cdb4")

func focus() -> Vector3: # whoever is speaking, or whom it is about
	if not on(): return Vector3.INF
	var a := body(line.who) if not line.is_empty() else null
	if a == null: for r in who: if a == null: a = body(r)
	if a == null and point != Vector3.INF: return point
	return a.position if a and a.model.visible else Vector3.INF
func aside(text: String) -> void: # something you see, with nobody speaking
	if on(): return
	line = {"who": "*", "name": "", "text": text, "col": Color("#cfc6b2"), "t": 1.8 + text.length() * 0.055, "long": 1.8 + text.length() * 0.055}
func remark(name_: String, text: String, col := Color("#e8dcc0")) -> void: # somebody says one thing, and does not wait for an answer
	if on(): return
	var long := 1.7 + text.length() * 0.06
	line = {"who": "?", "name": name_, "text": text, "col": col, "t": long, "long": long}
func involves(id_: String) -> bool: return _cast.values().has(id_)
func body(role: String) -> Actor:
	var a: Variant = who.get(role)
	return a if a != null and is_instance_valid(a) and not a.dead else null

func tick(dt: float) -> void:
	var want := 1.0 if on() and f.player.vel.length() < 0.6 else 0.0
	lean = move_toward(lean, want, dt * (0.55 if want > 0.0 else 1.6))
	if not on():
		if not line.is_empty():
			line.t -= dt
			if line.t <= 0.0: line = {}
		return
	var them := focus()
	if want > 0.0 and not f.player.mounted: f.player.rotation.y = lerp_angle(f.player.rotation.y, atan2(f.player.position.x - them.x, f.player.position.z - them.z) if them != Vector3.INF else f.player.yaw, minf(dt * 4.0, 1.0))
	for r in who: # you can only look so far over your shoulder
		var x := body(r)
		if x == null or x.gaze == Vector3.INF or x.moving > 0.3: continue
		var way := atan2(x.position.x - x.gaze.x, x.position.z - x.gaze.z)
		if absf(angle_difference(x.rotation.y, way)) > 1.0: x.rotation.y = lerp_angle(x.rotation.y, way, minf(dt * 2.2, 1.0))
	if f.player.dead or f.live != null or f.in_danger: return stop("cut")
	var main := body(who.keys()[0]) if not who.is_empty() else null
	if main and not tale.data.get("stays", false): at = main.position
	var far: float = f.player.position.distance_to(at)
	_gone = _gone + dt if far > tale.data.get("reach", REACH) else 0.0
	if _gone > 0.7 and tale.beat != tale.data.get("leave", "") or _gone > 9.0: return _leave()
	if main and main.moving < 0.3 and not tale.data.get("busy", false):
		var to: Vector3 = f.player.position - main.position
		if to.length() < 8.0: main.rotation.y = lerp_angle(main.rotation.y, atan2(-to.x, -to.z), minf(dt * 3.0, 1.0))
	if hasty and not line.is_empty(): line.t = 0.0
	if not line.is_empty():
		line.t -= dt
		if line.t <= 0.0: line = {}
		else: return
	if held: return
	if _wait > 0.0:
		_wait -= dt * (30.0 if hasty else 1.0)
		return
	if not options.is_empty() or clock < INF:
		clock -= dt
		if clock > 0.0: return
		var quiet_ := _silent
		_shut()
		if quiet_ != "": tale.go(quiet_)
		return
	_step(tale.next())

func _shut() -> void:
	options = []
	clock = INF
	_silent = ""

func _step(s: Dictionary) -> void:
	if s.has("over"): return stop("")
	if s.has("say"): return _speak(s.who, String(s.say).format(names))
	if s.has("choose"):
		options = tale.answers(s)
		_silent = s.get("silent", "")
		clock = s.get("secs", 18.0) if _silent != "" else INF
		return
	if s.has("wait"): _wait = s.wait
	for role in s.get("mien", {}): if body(role): body(role).mien = s.mien[role]
	for role in s.get("hands", {}): if body(role): body(role).hands = s.hands[role]
	for role in s.get("look", {}):
		var a := body(role)
		if a == null: continue
		var to: String = s.look[role]
		a.gazing = false
		a.gaze = f.player.position + Vector3(0, 1.6, 0) if to == "you" else body(to).position + Vector3(0, 1.6, 0) if body(to) else Vector3.INF if to == "down" else a.position + Vector3(8, 1.2, 5)
	if s.has("remember"): People.remember(Soundings.tale(f.world), s.remember[0], s.remember[1], s.remember[2], s.remember[3] if s.remember.size() > 3 else true)
	if s.has("mark"): People.mark(Soundings.tale(f.world), s.mark)
	if s.has("sound"): Sfx.play(s.sound)
	if s.has("hours"): G.pass_time(s.hours)
	if s.has("gold"):
		G.hero.h.gold = maxi(G.hero.h.gold + int(s.gold), 0)
	if s.has("act"): if acts.has(s.act): acts[s.act].call()
	if s.has("gone"): fade(s.gone)

func _speak(role: String, text: String) -> void:
	line = {"who": role, "name": "" if role == "*" else title(role), "text": text, "col": tint(role), "t": 1.5 + text.length() * 0.052, "long": 1.5 + text.length() * 0.052}
	var a := body(role)
	if a:
		a.gazing = false
		if a.gaze == Vector3.INF and not tale.data.get("busy", false): a.gaze = f.player.position + Vector3(0, 1.6, 0)
		for r in who: if r != role and body(r) and body(r).gaze == Vector3.INF: body(r).gaze = a.position + Vector3(0, 1.6, 0)

func skip() -> void: if not line.is_empty() and line.long - line.t > 0.25: line.t = 0.0
func pick(i: int) -> void:
	if i < 0 or i >= options.size() or not line.is_empty(): return
	var o: Dictionary = options[i]
	_shut()
	if o.has("do") and acts.has(o.do): acts[o.do].call()
	if not on(): return
	if o.has("to"): tale.answer(o)
	else: tale.used[o.get("id", o.say)] = true
	if o.get("aloud", true): _speak("you", String(o.say).format(names))
	if not line.is_empty(): line.t = minf(line.t, 0.9 + String(o.say).length() * 0.02)

func go(beat: String) -> void: # something happened out in the world
	if not on(): return
	line = {}
	held = false
	_wait = 0.0
	_shut()
	tale.go(beat)

func _leave() -> void: # you walked away
	line = {}
	held = false
	_shut()
	var b: String = tale.data.get("leave", "")
	if b == "" or tale.beat == b: return stop("left")
	tale.go(b)
	_gone = -6.0

func stop(how: String) -> void:
	var then := done
	for r in who:
		var a := body(r)
		if a:
			a.gaze = Vector3.INF
			a.gazing = false
	tale = null
	line = {}
	_shut()
	who = {}
	acts = {}
	done = Callable()
	if then.is_valid(): then.call(how)

func fade(role: String) -> void: # they are not there any more
	var a := body(role)
	if a == null: return
	who[role] = null
	var tw := f.create_tween()
	for g in a.model.find_children("*", "GeometryInstance3D", true, false): tw.parallel().tween_property(g, "transparency", 1.0, 1.6)
	tw.finished.connect(func(): if is_instance_valid(a): f.remove(a))
