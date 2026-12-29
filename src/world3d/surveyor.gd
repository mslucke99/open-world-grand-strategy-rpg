class_name Surveyor extends RefCounted
## Somebody with a sketchbook, by a gate of the city the other side has picked. They move on when they are looked at for too long.
var f: Node3D
var cw: CityWork
var who: Actor
var _t := 0.0
var _gate := -1
func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func on() -> bool:
	var q := Menace.now(f.world)
	return not q.is_empty() and q.state == "laying" and not q.undone.has("eyes") and cw.town != null and cw.town.t.id == q.sid
func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	if not on() or not World.daylight(f.world.s.hour):
		if is_instance_valid(who) and not who.dead: f.remove(who)
		who = null
		return
	if is_instance_valid(who) and not who.dead: return
	_gate = posmod(hash([f.world.s.menace.set, int(f.world.s.hour / 24.0)]), 4) # a different gate each day
	var a: Vector2 = cw.town.plan.axis(_gate)
	who = cw._somebody(cw._open(a * (cw.town.plan.rad - 14.0) + a.orthogonal() * 4.0), 7007 + _gate, Color("#4c4a3e"), 1.0, false)
	who.title = "Somebody with a sketchbook"
	who.rotation.y = atan2(-a.x, -a.y)
func spots() -> Array:
	return [{"pos": who.position, "r": 3.2, "label": "Ask what they are drawing", "do": ask}] if on() and is_instance_valid(who) and not who.dead else []
func ask() -> void:
	G.ui.open_deeds("Somebody with a sketchbook", func() -> String: return "They shut the book, not quite quickly enough. Four gates, a count of paces, and a note about the drain.\n\n\"Buildings,\" they say. \"I am very fond of buildings.\"", func() -> Array: return [
		{"text": "Take the book", "note": "", "block": "", "do": take.bind("you took their drawings of the walls", 0)},
		{"text": "\"This gate is wrong. Let me show you.\"", "note": "Draw them a weak place where there is none. The first host to try it will not enjoy it.", "block": "You would have to know more about walls, or about lying" if G.craft("speech") < 3 and G.hero.lvl("shadow") < 15.0 else "", "do": take.bind("you corrected their drawings of the walls", 1)}])
func take(how: String, lie: int) -> void:
	var q := Menace.now(f.world)
	var said := Menace.undo(f.world, "eyes", how)
	if lie: q["lied"] = true
	G.did("speak", "surveyor")
	G.say("%s +%d influence" % [said, G.gain_influence(10.0 + 4.0 * lie)], Color.GOLD)
	G.ui.map_dirty = true
	G.ui.close()
	if is_instance_valid(who) and not who.dead: f.remove(who)
	who = null
