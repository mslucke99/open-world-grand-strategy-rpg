class_name Courier extends RefCounted
## The enemy's rider, on the road for as long as you are near enough to see him. He keeps riding if he is shot at. He stops if he is hurt badly,
## or if somebody with three swords at their back is standing in the road.
var f: Node3D
var a: Actor
var _gone := 0.0
var _told := -1.0
func _init(field: Node3D) -> void: f = field

func _pals() -> int: return f.actors.filter(func(x): return not x.dead and x.leader == f.player and x.position.distance_to(f.player.position) < 26.0).size()
func _drop() -> void:
	if is_instance_valid(a) and not a.dead: f.remove(a)
	a = null
func tick(dt: float) -> void:
	var w: World = f.world
	var q := Satchel.now(w)
	if q.is_empty() or f.dungeon != null or f.live != null: return _drop()
	var p := Satchel.at(w)
	var gap: float = p.distance_to(f.flat(f.player.position))
	if gap > 280.0: return _drop()
	if q.get("stopped", false): return
	if not is_instance_valid(a):
		if gap > 250.0: return
		a = f.spawn("c_rider", q.nation, f.at(p))
		a.title = "a rider of the %s" % w.nation(q.nation).adj
		if _told != q.left:
			_told = q.left
			G.say("A rider of the %s, going hard, with a satchel. Bring him down, or stand in his way" % w.nation(q.nation).adj, Color.ORANGE)
	if a.dead or a.hp < a.max_hp * 0.4: return _halt(true)
	var to: Vector3 = f.at(p) - a.position
	to.y = 0.0
	if to.length() > 40.0: a.position = f.at(p)
	elif to.length() > 0.02:
		a.position = f.at(f.flat(a.position + to * minf(dt * 8.0, 1.0)))
		a.rotation.y = lerp_angle(a.rotation.y, atan2(-to.x, -to.z), minf(dt * 7.0, 1.0))
	a.pace = Satchel.pace(w) * w.hours_per_second()
	a.target = null # he has one thing to do, and it is not this
	var me: Vector3 = f.player.position - a.position
	me.y = 0.0
	if me.length() < 9.0 and me.normalized().dot(-Vector3(sin(a.rotation.y), 0, cos(a.rotation.y))) > 0.6 and _pals() >= 3: _halt(false)

func _halt(hurt: bool) -> void:
	Satchel.stop(f.world, f.flat(a.position))
	if not a.dead: a.calm = true
	G.hero.gain_level_xp(60.0)
	Sfx.play("command")
	G.say("He comes off the horse, and the satchel comes off him" if hurt else "He counts you, and pulls up. \"It is only paper,\" he says", Color.GOLD)

func spots() -> Array:
	var q := Satchel.now(f.world)
	return [{"pos": f.at(q.at), "r": 4.5, "label": "Open the satchel", "do": open}] if q.get("stopped", false) and q.at.distance_to(f.flat(f.player.position)) < 60.0 else []

func open() -> void:
	G.ui.open_deeds("Orders, in somebody else's hand", words, deeds)
func words() -> String:
	var w: World = f.world
	var q := Satchel.now(w)
	var h := Satchel.host(w)
	if h.is_empty(): return "The orders are for yesterday."
	var t: Dictionary = w.s.setts[q.sid]
	return "[color=#e6dcc0]\"To %s, with the %s. You will take %s. March in %s, whatever the weather. You will not be told twice.\"[/color]\n\nThat is %d men, and %s has %d on its walls. %s is said to be %s." % [h.commander, h.name, t.name, "%d hours" % ceili(h.until - w.s.hour), h.men, t.name, t.garrison, h.commander, Comrades.TEMPER[Comrades.temper(h.captain)].is if h.has("captain") else "nobody in particular"]
func deeds() -> Array:
	var w: World = f.world
	if Satchel.host(w).is_empty(): return []
	var t: Dictionary = w.s.setts[Satchel.now(w).sid]
	var coat: bool = not is_instance_valid(a) or a.dead
	var help := Satchel.helpers(w, t.id).map(func(o): return "the " + o.name)
	var odds := Satchel.doubt(w, G.craft("speech"), coat)
	return [
		{"text": "Keep it", "note": "Nobody marches on orders that did not come. They will wait two or three days, and then somebody will write them again.", "block": "", "do": use.bind("keep")},
		{"text": "Seal it again, and warn %s" % t.name, "note": "They come on the day it says, and find the bells ringing and the county on the walls%s." % (", and %s inside" % G._and(help) if not help.is_empty() else ". No host of ours is near enough to be there first"), "block": "", "do": use.bind("warn")},
		{"text": "Change the name of the place", "note": "The host goes off to guard somewhere quiet, for eight days. About %d in 100 that the captain looks twice and marches here all the same.%s" % [roundi(odds * 100.0), " One of yours will have to wear the coat." if coat else ""], "block": "Nobody here can wear the coat" if coat and G.hero.h.retinue.is_empty() else "", "do": use.bind("place")}]
func use(what: String) -> void:
	var w: World = f.world
	if Satchel.host(w).is_empty(): return G.ui.close()
	G.ui.close()
	G.did("table", "satchel%d" % int(w.s.hour))
	Satchel.use(w, what, G.craft("speech"), not is_instance_valid(a) or a.dead)
	G.gain_influence(8.0)
	G.ui.map_dirty = true
	_drop()
