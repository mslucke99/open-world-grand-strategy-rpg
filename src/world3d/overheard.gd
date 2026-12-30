class_name Overheard extends RefCounted
## What people in a town say on certain days and at certain hours, whoever is listening. Six of the eight lines are among it. Once you have heard one it is written in your
## journal, under the place and the day, and nobody tells you that it goes with anything.
var f: Node3D
var _t := 3.0
var _left := []             # what is still to be said of the one going on now
var _wait := 0.0
var _last := {}             # k -> day it was last put on

func _init(field: Node3D) -> void: f = field

func tick(dt: float) -> void:
	if not _left.is_empty():
		_wait -= dt
		if _wait <= 0.0 and f.talk.quiet() and f.talk.line.is_empty():
			var s: String = _left.pop_front()
			f.talk.aside(s)
			_wait = 0.4
		return
	_t -= dt
	if _t > 0.0: return
	_t = 1.2
	if f.dungeon or f.live or f.in_danger or f.player.dead or f.player.mounted and f.player.vel.length() > 4.0 or not f.talk.quiet() or not f.talk.line.is_empty() or Shore.here(f.world) or G.ui.panel.visible: return
	var w: World = f.world
	var here: Vector2 = f.flat(f.player.position)
	for sid in f.towns:
		var x: Town = f.towns[sid]
		if not is_instance_valid(x) or x.t.battle >= 0 or x.t.has("siege"): continue
		var d: float = x.t.pos.distance_to(here)
		if d > World.radius(x.t) + 45.0: continue
		var k := due(w, x, here, d)
		if k == "" or _last.get(k, -9) == Almanac.days(w): continue
		if Eight.heard(G.hero.h, k) and Almanac.days(w) - _last.get(k, -9) < 5: continue # once you know it is there, it goes by
		_last[k] = Almanac.days(w)
		put(k, x.t.name)
		return

func due(w: World, x: Town, here: Vector2, d: float) -> String:
	var h := fmod(w.s.hour, 24.0)
	if x.t.type > 0 and (absf(h - 6.0) < 0.75 or absf(h - 18.0) < 0.75): for g in x.gates: if f.flat(g).distance_to(here) < 17.0: return "watch"
	if h > 6.0 and h < 8.2: for p in x.plan.plots: if p.use in ["temple", "chapel"] and (x.t.pos + p.pos).distance_to(here) < 26.0: return "who"
	if Almanac.weekday(w) == 7 and h > 9.5 and h < 13.0 and d < x.plan.sq + 14.0: return "told"
	if Almanac.moon_ends(w) and h > 9.0 and h < 17.5 and d < x.plan.sq + 16.0 and x.t.type > 0: return "owing"
	if h > 8.0 and h < 16.0 and d > World.radius(x.t) and posmod(hash([x.t.id, Almanac.days(w)]), 5) == 0: # somebody is being buried, outside the wall
		if f.papers.town == x and f.papers.list.any(func(q): return q.label == "Read the stone" and q.pos.distance_to(f.player.position) < 20.0): return "bed"
	return ""

func put(k: String, place: String) -> void:
	_left = Eight.seen(k).duplicate()
	_wait = 0.0
	Eight.hear(f.world, G.hero.h, k, place)
	if k == "bed": for i in 8: f.get_tree().create_timer(0.3 + i * 1.3).timeout.connect(func(): if is_instance_valid(f): f.soundscape.call_out("bell", f.player.position + Vector3(0, 10, -40), 0.7, 500.0))
