class_name Envoy extends RefCounted
## The marshal of a realm we have a truce with, in front of their own hall, for as long as there is something to ask them.
var f: Node3D
var cw: CityWork
var town: Town
var who: Actor
var _t := 0.0
func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func on() -> bool:
	return is_instance_valid(town) and town == cw.town and Accord.willing(f.world).any(func(n): return n.capital == town.t.id)
func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.7
	if cw.town != town or not on():
		if is_instance_valid(who) and not who.dead: f.remove(who)
		who = null
		town = cw.town
	if not on() or is_instance_valid(who): return
	var way := town.plan.hall_dir()
	var n: Dictionary = f.world.nation(town.t.owner)
	who = cw._somebody(cw._open(town.plan.seats.hall.pos + way * 7.8 + way.orthogonal() * 1.6), 1701 + n.id * 13, n.color.darkened(0.25), 1.06, false)
	who.title = "%s, marshal of the %s" % [n.marshal, n.adj]
	who.rotation.y = atan2(-way.x, -way.y)
func spots() -> Array:
	return [{"pos": who.position, "r": 3.2, "label": "Speak with the marshal of the %s" % f.world.nation(town.t.owner).adj, "do": open}] if on() and is_instance_valid(who) and not who.dead else []

func open() -> void:
	G.ui.open_deeds("The marshal of the %s" % f.world.nation(town.t.owner).adj, words, deeds)
func words() -> String:
	var w: World = f.world
	var q := Campaign.now(w)
	if q.is_empty(): return ""
	var foe: Dictionary = w.nation(w.s.setts[q.sid].owner)
	return "\"You came in by the front gate, and nobody shot at you. I am told that is called diplomacy.\"\n\nYou say that hosts of ours will stand before %s in %s, and that the %s cannot be in two places at once.\n\n\"No. That is what I like about them.\" The marshal looks at the map for a while. \"I have marched on other people's promises before. I still have the boots. What have you got?\"" % [w.s.setts[q.sid].name, G.ui._days(q.day - w.s.hour), foe.adj]
func deeds() -> Array:
	var w: World = f.world
	if not on(): return []
	var n: int = town.t.owner
	var ready := Campaign.ready(w)
	var same := "Up to two of their hosts attack another place of the enemy's on the same day."
	return [
		{"text": "\"Bread for the road.\"  ·  %d gold" % Accord.BREAD, "note": "%s The truce holds for twelve days after it." % same, "block": "You have not got %d gold" % Accord.BREAD if G.hero.h.gold < Accord.BREAD else "", "do": agree.bind(n, "bread")},
		{"text": "\"See for yourself what has been done.\"", "note": "Show them that this is not only talk. %d of 5 things are done, and they would want to see %d." % [ready, Accord.PROOF], "block": "Too little of it is done" if ready < Accord.PROOF else "", "do": agree.bind(n, "proof")},
		{"text": "\"Peace, and the time to enjoy what you take.\"", "note": "The truce holds for %d days after it. Our council will not touch anything of theirs until then, whatever they have taken." % Accord.PEACE, "block": "", "do": agree.bind(n, "peace")}]
func agree(n: int, why: String) -> void:
	var w: World = f.world
	if not on() or why == "bread" and not G.pay(Accord.BREAD): return
	Accord.agree(w, n, why)
	G.did("table", "accord%d" % n)
	G.hero.gain_level_xp(120.0)
	Sfx.play("command")
	G.ui.close()
	G.ui.map_dirty = true
	G.say("\"The same morning, then. If you are late, I shall tell everyone.\" +%d influence" % G.gain_influence(14.0), Color.GOLD)
	_t = 0.0
