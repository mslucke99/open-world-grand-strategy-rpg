class_name MoleHunt extends RefCounted
## Finding whoever has sold a town: what the quarters noticed, four people who could have done it, and what you do with the one who did.
var f: Node3D
var cw: CityWork
var town: Town
var cast := []               # [{who, a}]
var _t := 0.0

func _init(field: Node3D) -> void:
	f = field
	cw = field.citywork
func on() -> bool: return is_instance_valid(town) and town == cw.town and town.t.owner == G.nation() and not Intrigue.mole(town.t).is_empty()

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	if cw.town != town or not cast.is_empty() and not on(): _clear()
	town = cw.town
	if not on() or not cast.is_empty(): return
	var list := Intrigue.suspects(f.world, town.t)
	for i in 4: # each about their business in a different part of the town
		var ward: Dictionary = town.plan.wards[i % town.plan.wards.size()]
		var q: Vector2 = cw._open(ward.c + Vector2.from_angle(i * 1.9 + town.t.id) * ward.r * 0.45)
		var a := cw._somebody(q, list[i].pid + i, Color.from_hsv(fposmod(0.09 + i * 0.27, 1.0), 0.30, 0.42), 1.0, false)
		a.title = list[i].name
		cast.append({"who": list[i], "a": a})

func _clear() -> void:
	for c in cast: if is_instance_valid(c.a) and not c.a.dead: f.remove(c.a)
	cast.clear()

func spots() -> Array:
	var out := []
	if on(): for c in cast: if is_instance_valid(c.a) and not c.a.dead: out.append({"pos": c.a.position, "r": 3.0, "label": "Look closely at %s, %s" % [c.who.name, c.who.trade], "do": look.bind(c)})
	return out

## What the one who speaks for a quarter adds to their list, while there is a traitor about.
func deeds(use: String, put: Callable) -> void:
	if not on(): return
	var q := Intrigue.mole(town.t)
	if use in q.asked or q.heard.size() >= Intrigue.TRAITS.size(): return
	var like: float = Quarters.rec(town.t, use).like
	put.call("\"Who has been out after the bell?\"" + ("" if like >= 12.0 else "  (15 gold)"), _ask.bind(use, like), "You have not got 15 gold" if like < 12.0 and G.hero.h.gold < 15 else "", "Somebody in %s has been bought by the %s. Each quarter has seen a little." % [town.t.name, f.world.nation(q.nation).adj])
func _ask(use: String, like: float) -> void:
	if like < 12.0 and not G.pay(15): return
	var k := Intrigue.ask(town.t, use)
	if k == "": return
	var truth := Intrigue.guilty(f.world, town.t)
	G.did("speak", "mole" + use)
	G.say("\"%s\"" % Intrigue.TRAITS[k][truth[k]][1], Color.WHEAT)
	G.say("You are looking for somebody with %s" % known(), Color.KHAKI)
	G.ui.refresh()
func known() -> String:
	var truth := Intrigue.guilty(f.world, town.t)
	return " and ".join(Intrigue.mole(town.t).heard.map(func(k): return Intrigue.TRAITS[k][truth[k]][0]))

func look(c: Dictionary) -> void:
	var d: Vector3 = f.player.position - c.a.position
	c.a.rotation.y = atan2(-d.x, -d.z)
	G.ui.open_deeds("%s, %s" % [c.who.name, c.who.trade], func() -> String:
		var seen := "You see %s; %s; and %s." % [Intrigue.TRAITS.hands[c.who.hands][0], Intrigue.TRAITS.boots[c.who.boots][0], Intrigue.TRAITS.purse[c.who.purse][0]]
		var heard := known() if on() else ""
		return "%s\n\n%s\n\n[color=#9a9384]%s[/color]" % [seen, c.who.says, "You are looking for somebody with %s." % heard if heard != "" else "Nobody has told you what to look for yet. Those who speak for the quarters might have seen something."],
		_answers.bind(c))
func _answers(c: Dictionary) -> Array:
	if not on(): return []
	if c.get("caught", false): return [
		{"text": "\"You are going to keep writing to them. I will tell you what.\"", "note": "The nearest host of the %s will be sent the wrong way, hungry." % f.world.nation(Intrigue.mole(town.t).nation).adj, "block": "", "do": _settle.bind("turn")},
		{"text": "\"You can explain it to the Assize.\"", "note": "Your warrant is the better for it, and so is the mood of the town.", "block": "", "do": _settle.bind("assize")},
		{"text": "\"Go home. Take this letter.\"", "note": "The %s will remember it when somebody next talks of peace." % f.world.nation(Intrigue.mole(town.t).nation).adj, "block": "", "do": _settle.bind("home")}]
	return [{"text": "\"It was you.\"", "note": "If you are wrong, the town will remember, and whoever did it will hurry.", "block": "You have nothing to go on yet" if Intrigue.mole(town.t).heard.is_empty() else "You have already said so" if c.get("wrong", false) else "", "do": _accuse.bind(c)}]

func _accuse(c: Dictionary) -> void:
	if Intrigue.accuse(f.world, town.t, c.who):
		c["caught"] = true
		G.say("%s looks at the door, and at you, and sits down. \"How much did they tell you I got?\"" % c.who.name, Color.GOLD)
	else:
		c["wrong"] = true
		G.say("%s has a mother, two cousins and a priest, and they all come and tell you where they were" % c.who.name, Color.SALMON)
	G.ui.refresh()

func _settle(how: String) -> void:
	var t := town.t
	var came := Intrigue.settle(f.world, t, how)
	if Menace.now(f.world).get("sid", -1) == t.id: G.spoil("inside", "you found the one they had bought")
	var c: Dictionary = f.wartable.orders_of("mole", t.id)
	if not c.is_empty(): G.finish(c, came)
	else: G.say("%s +%d influence" % [came, G.gain_influence(14.0)], Color.GOLD)
	if how == "home": G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 4.0
	G.ui.close()
	_clear()
