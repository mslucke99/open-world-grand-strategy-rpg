class_name Runner extends RefCounted
## The one who brings you the first letter. They find you in the first friendly town you stand still in, and are glad to stop running.
var f: Node3D
var cw: CityWork
var who: Actor
var line := ""              # what is suggested now, for the corner of the screen
var _t := 0.0
var _here := 0.0
func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	var w: World = f.world
	var q := Summons.of(w)
	line = ""
	if q.read:
		for k in Summons.turn(w):
			var s: Dictionary = Summons.ABOUT[k]
			G.say("Word gets about. +%d gold, +%d influence" % [G.earn(s.gold), G.gain_influence(s.inf)], Color.LIGHT_GREEN)
			if Summons.now(w) != "": G.say("%s  [J]" % Summons.text(w, Summons.now(w), _from()), Color.WHEAT)
		var calls := Summons.calls(w, _from()).filter(func(c): return c.soon < 24.0 * 12.0) if Summons.of(w).read and not Summons.of(w).off else []
		if not calls.is_empty(): line = "%s  (%s)" % [calls[0].text, G.ui._days(calls[0].soon)] # what will not wait goes first
		elif Summons.now(w) != "": line = Summons.text(w, Summons.now(w), _from())
		return
	var ok: bool = cw.town != null and cw.town.t.owner == G.nation() and not f.in_danger and not q.off and cw.job.is_empty() and World.daylight(w.s.hour)
	if not ok or is_instance_valid(who) and (who.dead or who.position.distance_to(f.player.position) > 60.0):
		if is_instance_valid(who) and not who.dead: f.remove(who)
		who = null
		_here = 0.0
		return
	_here += 0.5
	if not is_instance_valid(who):
		if _here < 12.0: return # let them look round first
		var me: Vector3 = f.player.position - cw.town._org
		var back := Vector2(sin(f.player.yaw), cos(f.player.yaw)) # from behind, at a run
		who = cw._somebody(cw._open(Vector2(me.x, me.z) + back * 16.0), 1409, Color("#8a4b2d"), 0.97, false)
		who.title = "Runner"
		who.stride = 5.4
		G.say("Somebody is running after you with a letter  [E]", Color.WHEAT)
	who.post = f.player.position if who.position.distance_to(f.player.position) > 2.6 else who.position
func _from() -> Vector2: return f.flat(f.player.position)
func spots() -> Array:
	return [{"pos": who.position, "r": 3.4, "label": "Take the letter", "do": read}] if is_instance_valid(who) and not who.dead else []
func read() -> void:
	var w: World = f.world
	var from := _from()
	var s: Dictionary = Summons.ABOUT.table
	G.ui.open_deeds("A letter, still warm", func() -> String: return "\"They told me to look for somebody who looks as if they were going somewhere,\" says the runner, and sits down on the ground.\n\n%s\n\n%s, war table of %s" % [s.why, Summons.officer(w, from), Summons.where(w, "table", from).get("name", "the nearest city")],
		func() -> Array: return [
			{"text": "\"Tell them I will come and look at it.\"", "note": "It goes in your journal, with one suggestion at a time after it. Whatever you have done already counts.", "block": "", "do": take.bind(false)},
			{"text": "\"Tell them I have plans of my own.\"", "note": "No more letters. You can change your mind in the journal.", "block": "", "do": take.bind(true)}])
func take(off: bool) -> void:
	var q := Summons.of(f.world)
	q.read = true
	q.off = off
	if not off:
		var at := Summons.where(f.world, "table", _from())
		if not at.is_empty() and G.ui.marker == Vector2.INF: G.ui.marker = at.pos
	G.ui.map_dirty = true
	G.ui.close()
	if is_instance_valid(who):
		who.stride = 2.0
		who.post = who.position - (f.player.position - who.position).normalized() * 25.0
	_leave(who)
	who = null
func _leave(a: Actor) -> void:
	await f.get_tree().create_timer(9.0).timeout
	if is_instance_valid(a) and not a.dead: f.remove(a)
