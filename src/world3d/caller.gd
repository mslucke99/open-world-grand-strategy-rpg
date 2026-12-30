class_name Caller extends RefCounted
## Whoever a destiny has sent to find you. They come up to you on the road, or are at the fire when you wake, and they wait for an answer. The rules are in Callers.
const NEAR := 3.4
var f: Node3D
var who: Actor
var call_ := {}             # {f, beat}: the one being brought to you now
var open_ := false
var said := {}              # what came of your answer, once there is one
var _t := 2.0
var _left := 0.0            # seconds until they give up chasing you
var _bye := 0.0
static var off := false     # a scripted play that is about something else

func _init(field: Node3D) -> void: f = field

func quiet() -> bool: # not in the middle of something
	return f.live == null and f.dungeon == null and not f.player.dead and not f.in_danger and not G.ui.panel.visible and not f.player.airborne and f.player.perch.is_empty() and not f.in_water(f.player.position) and not f.in_room(f.player.position)

func scene() -> Dictionary: return Callers.of(call_.f).get(call_.beat, {})
func when(q: Dictionary) -> String: return "" if q.beat == "end" else Callers.of(q.f)[q.beat].get("when", "")
func late(q: Dictionary) -> bool: # it has waited for the right moment for long enough
	return f.world.s.hour > q.f.get("_since", f.world.s.hour) + 30.0

func tick(dt: float) -> void:
	if open_: _watch()
	if is_instance_valid(who) and not who.dead: _walk(dt)
	_t -= dt
	if _t > 0.0: return
	_t = 0.8
	if off or open_ or is_instance_valid(who) or Shore.here(f.world) or not quiet(): return
	var q := Callers.due(f.world, G.hero.h)
	if q.is_empty(): return
	if not q.f.has("_since") or q.f.get("_beat", "") != q.beat:
		q.f["_since"] = f.world.s.hour
		q.f["_beat"] = q.beat
	if q.beat == "end": return _show(q)
	var w := when(q)
	if w == "dark" and World.daylight(f.world.s.hour) and not late(q): return
	if w == "rest" or Callers.of(q.f)[q.beat].get("as", "") == "": # nobody walks up to you with these. You find them when you stop
		if late(q) and f.player.vel.length() < 0.5: _show(q)
		return
	_come(q)

func at_rest() -> void:
	if f.third.low_fire(): return # you have made camp, or taken a room, and slept
	if off or open_ or Shore.here(f.world) or f.live or f.player.dead or f.in_danger: return
	var q := Callers.due(f.world, G.hero.h)
	if q.is_empty(): return
	_drop()
	if G.ui.panel.visible: G.ui.close()
	_show(q)

func _come(q: Dictionary) -> void:
	var p: Player = f.player
	var here: Vector2 = f.flat(p.position)
	var ahead := Vector2(-sin(p.yaw), -cos(p.yaw))
	var spot := Vector2.INF
	for i in 16: # in front of you if there is ground to stand on, or else wherever there is
		var d := ahead.rotated((i / 2 + i % 2) * 0.4 * (1 if i % 2 == 0 else -1))
		var c := here + d * (20.0 if i < 10 else 13.0)
		var at_: Vector3 = f.at(c)
		if f.in_water(at_) or f.in_room(at_) or absf(at_.y - p.position.y) > 7.0 or f.flat(f.resolve(at_, 0.5)).distance_to(c) > 0.3: continue
		spot = c
		break
	if spot == Vector2.INF: return
	call_ = q
	var x := scene()
	who = f.spawn("militia", -1, f.at(spot))
	who.calm = true
	dress(who, x, hash([q.f.id, q.beat]))
	who.slot = 1
	who.post = p.position
	who.title = Callers.fill(x.who, Callers.names(f.world, G.hero.h, q.f))
	_left = 50.0
	Sfx.play("command")
	G.say("%s is coming to meet you" % who.title if not "ghost" in x.get("as", "") else "Somebody is standing in the road", Color.THISTLE)

static func dress(a: Actor, x: Dictionary, n: int) -> void:
	var kind: String = x.get("as", "m")
	var small := kind in ["c", "child_ghost"]
	if not kind in ["soldier", "ghost"]:
		var coat := Color(x.coat) if x.get("coat", "") != "" else Color(0.45, 0.4, 0.35)
		var skirts := kind == "f" or kind in ["c", "old"] and n % 2 == 0
		var cut: int = [Models.Cut.LONG, Models.Cut.BRAID, Models.Cut.SCARF][posmod(n, 3)] if skirts else Models.Cut.SHORT if small else [Models.Cut.SHORT, Models.Cut.BEARD, Models.Cut.CAP][posmod(n, 3)]
		a.model.free()
		a.model = Models.person("civ", coat, coat.lightened(0.25), "plain", Models.looks(posmod(n / 7, 4), 4 if kind == "old" else posmod(n / 11, 4), cut))
		a.add_child(a.model)
	a.model.scale = Vector3.ONE * (0.7 if small else 1.0)
	if "ghost" in kind:
		for g in a.model.find_children("*", "GeometryInstance3D", true, false): g.transparency = 0.45

func _walk(dt: float) -> void:
	var p: Player = f.player
	var gap: float = who.position.distance_to(p.position)
	if _bye > 0.0: # they have said it
		_bye -= dt
		if _bye <= 0.0 or gap > 45.0: _drop()
		return
	if f.live or f.dungeon or f.in_danger or p.dead: return _drop()
	who.post = p.position
	who.stride = 6.4 if gap > 14.0 else 3.4 if gap > 6.0 else 2.2
	_left -= dt
	if gap > 80.0 or _left <= 0.0: # you ride well. They will be wherever you stop
		call_.f["_since"] = -INF
		_drop()
		_t = 40.0
		return
	if gap < NEAR and quiet(): _show(call_)

func _drop() -> void:
	if is_instance_valid(who) and not who.dead: f.remove(who)
	who = null
	_bye = 0.0

# ---------------------------------------------------------------- the scene
func _show(q: Dictionary) -> void:
	call_ = q
	said = {}
	open_ = true
	f.player.vel = Vector3.ZERO
	if is_instance_valid(who):
		var to: Vector3 = f.player.position - who.position
		who.rotation.y = atan2(-to.x, -to.z)
	Sfx.play("faith" if q.beat == "end" else "command")
	G.ui.open(panel, Vector2(760, 500))
	_mine = G.ui.builder
var _mine: Callable

func _watch() -> void: # you turned your back on them, which is an answer
	if G.ui.panel.visible and G.ui.builder == _mine: return
	open_ = false
	if said.is_empty() and call_.beat != "end":
		if call_.beat == "late": call_.f["again"] = f.world.s.hour + 10.0
		else:
			var got := Callers.answer(f.world, G.hero.h, call_.f, call_.beat, "later")
			G.say(got.said.replace("[i]", "").replace("[/i]", ""), Color.THISTLE)
			G.say(got.cost.split("\n")[0], Color.SALMON)
			G.hero.refresh(f.world)
	if is_instance_valid(who):
		_bye = 14.0
		who.post = who.position + (who.position - f.player.position).normalized() * 40.0
		who.stride = 2.0

func panel() -> void:
	var ui: CanvasLayer = G.ui
	var w: World = f.world
	var q: Dictionary = call_.f
	if call_.beat == "end": return _end(ui, w, q)
	var x := scene()
	var n := Callers.names(w, G.hero.h, q)
	ui.head(Callers.fill(x.who, n))
	var v: Node = ui.scroll()
	if said.is_empty():
		ui.text(Callers.fill(x.say, n), v, 17)
		ui.text(" ", v, 8)
		for a in Callers.answers(w, q, call_.beat):
			ui.button(a.text, _answer.bind(a.do), v, false, false)
			ui.text(ui.col(a.note, Color.GRAY), v, 13)
		return
	ui.text(said.said, v, 17)
	if said.cost != "": ui.text(ui.col(said.cost, Color.SALMON), v)
	if said.did == "take":
		if call_.beat == "first" or not q.has("_told"):
			q["_told"] = true
			ui.text(ui.col(Callers.fill(Callers.of(q).yours, n), Color.THISTLE), v)
		for c in said.clues: ui.text("%s  %s" % [ui.col("You know this now:", Color.GOLD), c], v)
		if Fate.at_least(q, "named"): ui.text(ui.col(Callers.fill(Callers.of(q).after, n), Color.KHAKI), v)
		var on := Callers.goal(w, q)
		ui.text("%s  %s." % [ui.col(Callers.title(q) + ":", Color.GOLD), on.text.replace("  [J]", "")], v)
		if on.has("pos"): ui.button("Mark it on the map", func():
			ui.marker = on.pos
			ui.close(), v, false, false)
	ui.button("Go on", ui.close, null, false, false)

func _answer(what: String) -> void:
	said = Callers.answer(f.world, G.hero.h, call_.f, call_.beat, what)
	said["did"] = what
	G.hero.refresh(f.world)
	G.ui.map_dirty = true
	if what == "take": G.hero.gain_level_xp(40.0)
	G.ui.refresh()
	f.sync_retinue()

func _end(ui: CanvasLayer, w: World, q: Dictionary) -> void: # it is over, and this is how
	Callers._asked(q, "end")
	var yours := Fate.yours(q)
	var other: int = q.get("settled_by", -1)
	var n := Callers.names(w, G.hero.h, q)
	if other >= 0: n.rival = Rivals.by_id(w, other).name
	ui.head(Fate.ALL[q.id].name)
	var v: Node = ui.scroll()
	ui.text(ui.col("It is over.", Color.GOLD), v)
	ui.text(q.tale, v, 17)
	if yours or other >= 0: ui.text(Callers.fill(Callers.of(q)["won" if yours else "lost"], n), v, 17) # nobody ended it: then there is only what happened
	for r in Relics.all(w): if r.get("fate", "") == q.id: ui.text(ui.col("%s: %s." % [Relics.cap(Relics.name_of(r)), "it is yours now  [C]" if r.at.k == "hero" else Relics.holder(w, r)], Keepsakes.tint(r)), v)
	ui.button("Go on", ui.close, null, false, false)
