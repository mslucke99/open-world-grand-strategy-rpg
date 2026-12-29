class_name Chartering extends RefCounted
## The people a province's charter hangs on: a delegate by the hall of each city that will not sign, and somebody in the city next door who knows better.
var f: Node3D
var cw: CityWork
var town: Town
var delegate: Actor
var knows := []              # [{a, part, from}]
var _t := 0.0
var _have := ""
func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	town = cw.town
	var want := ""
	var mine := {}
	var there := []
	if town != null and town.t.owner == G.nation():
		mine = Charter.part(f.world, town.t)
		there = Charter.about(f.world, town.t)
		want = "%d %s %s" % [town.t.id, not mine.is_empty(), there.map(func(x): return x.from)]
	if want == _have: return
	_have = want
	for a in [delegate] + knows.map(func(k): return k.a): if is_instance_valid(a) and not a.dead: f.remove(a)
	delegate = null
	knows.clear()
	if not mine.is_empty():
		var d := town.plan.hall_dir()
		delegate = cw._somebody(cw._open(town.plan.seats.hall.pos + d * 8.5 - d.orthogonal() * 3.0), 977 + town.t.id, Color("#6b3f4a"), 1.03, false)
		delegate.title = "Delegate of %s" % town.t.name
		delegate.rotation.y = atan2(-d.x, -d.y)
	for x in there:
		var g: Dictionary = Charter.GRIEVANCES[x.part.g]
		var ward: Dictionary = cw.ward(g.ward)
		if ward.is_empty(): ward = town.plan.wards[x.part.g % town.plan.wards.size()]
		var a := cw._somebody(cw._open(ward.c + Vector2.from_angle(town.t.id * 1.3 + x.part.g) * ward.r * 0.4), 1201 + x.part.g, Color("#7a6a45"), 0.98, false)
		a.title = g.who.left(1).to_upper() + g.who.substr(1)
		knows.append({"a": a, "part": x.part, "from": x.from})

func spots() -> Array:
	var out := []
	if is_instance_valid(delegate) and not delegate.dead: out.append({"pos": delegate.position, "r": 3.2, "label": "Speak with the delegate", "do": speak})
	for k in knows: if is_instance_valid(k.a) and not k.a.dead: out.append({"pos": k.a.position, "r": 3.2, "label": "Ask about %s" % Charter.GRIEVANCES[k.part.g].head, "do": ask.bind(k)})
	return out

func speak() -> void:
	var t: Dictionary = town.t
	var p := Charter.part(f.world, t)
	if p.is_empty(): return
	var g: Dictionary = Charter.GRIEVANCES[p.g]
	var other: Dictionary = f.world.s.setts[p.against]
	G.ui.open_deeds("The delegate of %s" % t.name, func() -> String: return "\"%s\"\n\n\"So no. We will not put our name under theirs.\"%s" % [g.say % other.name, "" if p.heard else "\n\n[color=#9a9384]Somebody in %s may remember it differently.[/color]" % other.name],
		func() -> Array: return [
			{"text": "Tell them what you heard in %s" % other.name, "note": "Both cities will think better of each other, and of you.", "block": "" if p.heard else "You have only heard one side of it", "do": settle.bind("truth")},
			{"text": "\"What would it cost to forget about it?\"  ·  %d gold" % Charter.PAY, "note": "It will be forgotten.", "block": "You have not got %d gold" % Charter.PAY if G.hero.h.gold < Charter.PAY else "", "do": settle.bind("paid")},
			{"text": "\"There is a war on. Sign it.\"  ·  %d influence" % Charter.TELL, "note": "They will. People here will think less of us, and the charter will only last %d days." % Charter.GRUDGED, "block": "Your name does not carry that far yet" if G.hero.h.influence < Charter.TELL else "", "do": settle.bind("told")}])
func settle(how: String) -> void:
	var t: Dictionary = town.t
	var p := Charter.part(f.world, t)
	if p.is_empty(): return
	if how == "paid" and not G.pay(Charter.PAY): return
	if how == "told": G.hero.h.influence -= Charter.TELL
	Charter.settle(f.world, t, how)
	G.did("speak", "charter%d" % t.id)
	G.ui.close()
	G.say({"truth": Charter.GRIEVANCES[p.g].end, "paid": "It is counted twice, and forgotten once.", "told": "They sign it so hard that the pen breaks."}[how], Color.WHEAT)
	var voice := Warden.lend(f.world, t.id) if how == "truth" else ""
	if voice != "": G.say(voice, Color.KHAKI)
	var left: int = Charter.of(f.world, t.province).parts.values().filter(func(x): return x.how == "").size()
	G.say("%s will sign. %s +%d influence" % [t.name, "%d more to go." % left if left > 0 else "That is all three. Tell the Warden in %s." % Warden.capital(f.world, t.province).name, G.gain_influence(8.0 if how == "truth" else 3.0)], Color.GOLD)
	G.ui.map_dirty = true
	_t = 0.0
func ask(k: Dictionary) -> void:
	var g: Dictionary = Charter.GRIEVANCES[k.part.g]
	var home: Dictionary = f.world.s.setts[k.from]
	G.ui.open_deeds(k.a.title, func() -> String: return "You tell them what %s is saying about %s.\n\n\"%s\"" % [home.name, g.head, g.truth], func() -> Array: return [
		{"text": "\"May I tell them that, in %s?\"" % home.name, "note": "", "block": "", "do": func():
			k.part.heard = true
			G.ui.close()
			G.ui.map_dirty = true
			G.say("\"I wish somebody would.\" Take it back to the delegate in %s" % home.name, Color.KHAKI)
			_t = 0.0}])
