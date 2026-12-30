class_name Stagehand extends RefCounted
## Whoever moves things about behind a written scene: sends somebody down a stair, has somebody knock, brings the morning on. A scene asks for these by name.
var f: Node3D
var scene := ""
var id := ""
var at := Vector3.INF
var talk: Talk
var extra := {}               # role -> somebody brought in for this, who goes when it is over
var node: Node3D

func _init(field: Node3D, name_: String, who: String, where: Vector3) -> void:
	f = field
	scene = name_
	id = who
	at = where

func acts() -> Dictionary: return {"knock": _knock,"she_goes": _goes, "she_comes_back": _back, "old_woman": _old_woman, "old_woman_goes": _old_goes, "morning": _morning, "egg": _egg, "give_egg": _give_egg, "sit": _sit}

func over() -> void:
	for r in extra: if is_instance_valid(extra[r]) and not extra[r].dead: f.remove(extra[r])
	if is_instance_valid(node): node.queue_free()
	var a: Actor = f.cast.body(id)
	if a and not a.model.visible: _back()

func _bring(role: String, p: Vector3, look: Dictionary, title: String) -> Actor: # somebody nobody has met
	var a: Actor = f.spawn("militia", -1, p)
	Cast.dress(a, look)
	a.calm = true
	a.slot = 1
	a.post = p
	a.title = title
	extra[role] = a
	talk.who[role] = a
	return a

# ---------------------------------------------------------------- nine minutes
func _gate() -> Dictionary: return f.cast.spot(id, "river_gate")
func _goes() -> void: # down the steps, and you can hear every one of them
	var a: Actor = f.cast.body(id)
	if a == null: return
	var g := _gate()
	a.hands = ""
	a.gaze = Vector3.INF
	a.stride = 1.5
	a.post = a.position - g.dir * 26.0
	for i in 6: f.get_tree().create_timer(0.7 + i * 0.75).timeout.connect(func(): if is_instance_valid(f) and is_instance_valid(a): f.sound("step", a.position))
	f.get_tree().create_timer(9.0).timeout.connect(func():
		if is_instance_valid(a) and f.talk.on() and f.talk.id == scene: a.model.visible = false)
func _old_woman() -> void:
	var g := _gate()
	var p: Vector3 = g.gate + g.dir * 4.2
	var a := _bring("woman", Vector3(p.x, f.ground(p.x, p.z), p.z), {"skin": 0, "cut": "scarf", "coat": "#5b4a3c", "trim": "#7d8a6a", "age": 74, "grey": 0.95, "tall": 0.90}, "An old woman with a hen")
	a.hands = "both"
	a.rotation.y = atan2(g.dir.x, g.dir.z)
	var hen := MB.new()
	hen.ball(Vector3(0, 0, 0), 0.13, Color(0.72, 0.46, 0.26), 0.85, 7).ball(Vector3(0.0, 0.13, -0.10), 0.055, Color(0.76, 0.50, 0.30), 1.1, 6)
	hen.box(Vector3(0, 0.195, -0.10), Vector3(0.012, 0.045, 0.06), Color(0.78, 0.16, 0.13)).box(Vector3(0, 0.125, -0.165), Vector3(0.02, 0.018, 0.035), Color(0.90, 0.70, 0.30)).box(Vector3(0, 0.07, 0.13), Vector3(0.05, 0.13, 0.06), Color(0.55, 0.33, 0.20), Vector3(-0.5, 0, 0))
	var h := hen.node()
	h.position = Vector3(0, 1.06, -0.40)
	a.model.add_child(h)
func _old_goes() -> void:
	var a: Actor = extra.get("woman")
	if a == null or not is_instance_valid(a): return
	a.stride = 1.3
	a.post = a.position - _gate().dir * 30.0
	a.gaze = Vector3.INF
func _old_goes_at_once() -> void: # it is hours later
	var a: Variant = extra.get("woman")
	if a != null and is_instance_valid(a) and not a.dead: f.remove(a)
	extra.erase("woman")
func _sit() -> void: Sfx.play("step")
func _knock() -> void: # three, and then a wait
	for i in 3: f.get_tree().create_timer(0.05 + i * 0.46).timeout.connect(func(): if is_instance_valid(f): f.sound("knock", _gate().get("gate", at)))
func _morning() -> void:
	talk.held = true
	Curtain.over(G.ui, "Until it is light", func() -> void:
		var w: World = f.world
		G.pass_time(fposmod(6.4 - fmod(w.s.hour, 24.0), 24.0))
		if not f.talk.on(): return
		_back()
		talk.go("dawn"))
func _back() -> void:
	var a: Actor = f.cast.body(id)
	if a == null: return
	var g := _gate()
	a.model.visible = true
	_old_goes_at_once()
	a.position = g.pos - g.dir * 3.0
	a.post = g.pos
	a.mien = "tired"
	a.stride = 1.5
func _egg() -> void: G.hero.h["egg"] = true
func _give_egg() -> void: G.hero.h.erase("egg")
