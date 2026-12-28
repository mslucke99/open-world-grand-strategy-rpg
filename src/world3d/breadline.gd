class_name Breadline extends RefCounted
## The last week of a starving town, in front of its hall: the queue, the doors to listen at, and the vote. Rules in LastLoaf.
var f: Node3D
var cw: CityWork:
	get: return f.citywork
var town: Town
var kind := ""               # what is standing there now
var crowd := []
var who: Actor               # the one to talk to
var doors := []              # for the count: {use, name, q, heard}
var _node: Node3D
var _t := 0.0
var _result := {}

func _init(field: Node3D) -> void: f = field
func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	if cw.town != town:
		clear()
		town = cw.town
	var k := LastLoaf.now(f.world, town.t) if is_instance_valid(town) else ""
	if kind == "count" and not doors.is_empty() and k == "": k = "count" if Ring.open(f.world, town.t) and not LastLoaf.rec(town.t).done.has("count") else "" # it does not stop because it got dark
	if k != kind or k != "" and (crowd + [who]).any(func(a): return not is_instance_valid(a)): clear()
	if k == "" or kind == k: return
	kind = k
	_build()

func clear() -> void:
	for a in crowd + [who]: if is_instance_valid(a) and not a.dead: f.remove(a)
	crowd.clear()
	doors.clear()
	who = null
	kind = ""
	if is_instance_valid(_node): _node.queue_free()
	_node = null

func _put(q: Vector2, seed_: int, look: Vector2, tall := 1.0) -> Actor:
	var a: Actor = cw._somebody(cw._open(q), town.t.id * 60 + seed_, Color.from_hsv(fposmod(seed_ * 0.23, 1.0), 0.2, 0.42), tall, false)
	a.rotation.y = atan2(-look.x, -look.y)
	return a
func _build() -> void:
	var d := town.plan.hall_dir() # from the hall towards the square
	var o: Vector2 = town.plan.seats.hall.pos + d * 9.0
	var side := d.orthogonal()
	who = _put(o - side * 1.6, 1, -d if kind == "vote" else d, 1.02)
	who.title = {"queue": "The one at the front", "count": "The quartermaster", "vote": "The reeve"}[kind]
	match kind:
		"queue":
			for i in 11: crowd.append(_put(o + side * (0.4 + 1.15 * i) + d * sin(i * 0.8) * 0.9, 3 + i, -side, 0.72 if i % 4 == 3 else 0.97 + 0.02 * (i % 3)))
			G.say("There is a queue in front of the hall. It has stopped being quiet", Color.ORANGE)
		"count": G.say("The quartermaster is adding something up for the third time", Color.KHAKI)
		"vote":
			var n: int = town.plan.wards.size() * 3
			for i in n:
				var a := TAU * i / n
				crowd.append(_put(o + d * 4.5 + Vector2.from_angle(a) * (3.6 + 0.8 * (i % 2)), 20 + i, -Vector2.from_angle(a)))
			_node = Node3D.new()
			town.add_child(_node)
			var b := MB.new()
			for i in 3: Dressing.brazier(b, Vector3((o + d * 4.5).x, 0, (o + d * 4.5).y) + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 2.0, 0.8)
			_node.add_child(b.node())
			for i in 3: f.ambience.flame(_node, Vector3((o + d * 4.5).x, 0.75, (o + d * 4.5).y) + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 2.0, 0.9, false)
			G.say("They have lit fires in front of the hall, and somebody from every quarter is standing round them", Color.ORANGE)
func marks() -> Array: return [] if kind != "count" else doors.filter(func(x): return not x.heard).map(func(x): return {"pos": f.flat(cw.at(x.q)), "name": x.name})
func spots() -> Array:
	if kind == "" or not is_instance_valid(who) or town != cw.town: return []
	var out := []
	if kind != "count" or doors.is_empty(): out.append({"pos": who.position, "r": 3.6, "label": {"queue": "Stand in the doorway", "count": "Ask what does not add up", "vote": "Step into the light"}[kind], "do": open})
	for x in doors: if not x.heard: out.append({"pos": cw.at(x.q), "r": 3.0, "label": "Listen at the cellar door", "do": listen.bind(x)})
	return out

func open() -> void:
	match kind:
		"queue": G.ui.open_deeds("The queue", func() -> String: return "Three hundred people, and a door. The one at the front has a bowl, and has been holding it out for some time. \"They say there is flour in there,\" they say. \"They say there is flour in there and it is for the wall. My daughter is on the wall. She says there is none there either.\"\n\nThere is food for about %s." % ("a day" if _days() == 1 else "%d days" % _days()), _queue)
		"count": G.ui.open_deeds("What does not add up", func() -> String: return "\"So much came in. So much was eaten. So much is on the floor,\" says the quartermaster, and puts a finger on the place where there should be a number. \"There are sixty sacks that were carried through that gate and never through this door. I cannot send soldiers. If I send soldiers, by noon everybody has a cellar. You, they know.\"", func() -> Array: return [{"text": "\"I will go for a walk.\"", "note": "There are three cellars that somebody was seen going down to after dark.", "block": "", "do": walk}])
		"vote":
			_result = {}
			G.ui.open_deeds("Round the fires", _vote_words, _vote)
func _days() -> int: return ceili(town.t.food / maxf((1.15 + 0.28 * town.t.type) / f.world.thrift() * LastLoaf.eats(town.t) * 24.0, 0.1))
func _queue() -> Array:
	var out := []
	var put := func(text: String, note: String, how: String, block := "") -> void: out.append({"text": text, "note": note, "block": block, "do": answer.bind(how)})
	put.call("Give them what you carry: 20 grain", "Will to hold +6%, and the poor quarter will know who it was.", "give", "You carry %d" % G.hero.h.get("grain", 0) if G.hero.h.get("grain", 0) < 20 else "")
	put.call("Tell them the truth, and make it sound like a plan", "%d in 100 that they listen. Will to hold +5%% if they do. If not, the door goes, and food with it." % roundi(LastLoaf.calm(G.craft("speech")) * 100), "speak")
	put.call("Open the doors and let them see the floor. Then cut the ration", "What is left lasts about 40% longer. Will to hold -3%, and people think worse of us.", "thin")
	put.call("Have the square cleared", "Will to hold +3%. People think much worse of us, and your name suffers.", "clear")
	return out
func answer(how: String) -> void:
	if LastLoaf.now(f.world, town.t) != "queue": return
	if how == "give": G.hero.h.grain -= 20
	if how in ["give", "clear"]: G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + (5.0 if how == "give" else -8.0)
	_told(LastLoaf.queue(f.world, town.t, how, G.craft("speech")))
func _told(said: String) -> void:
	G.ui.close()
	Seats.mark(f.world, "guard", town.t.id, "you were there in its last week")
	G.did("speak", "loaf%d%d" % [town.t.id, LastLoaf.rec(town.t).done.size()])
	G.say("%s +%d influence" % [said, G.gain_influence(6.0)], Color.WHEAT)
	clear()

func walk() -> void:
	G.ui.close()
	var list: Array = town.plan.wards.filter(func(w): return w.use != "citadel")
	var where := LastLoaf.hoard(f.world, town.t, list.map(func(w): return w.use))
	doors = []
	for w in list.slice(0, 3) if list.slice(0, 3).any(func(x): return x.use == where) else list.slice(0, 2) + list.filter(func(x): return x.use == where):
		doors.append({"use": w.use, "name": w.name, "q": cw._open(w.c + w.dir.orthogonal() * w.r * 0.7), "heard": false, "it": w.use == where, "n": doors.size()})
	G.say("A cellar in %s. Go and listen" % G._and(doors.map(func(x): return x.name)), Color.KHAKI)
func listen(x: Dictionary) -> void:
	if not x.it:
		x.heard = true
		var other: int = doors.filter(func(y): return y.heard and not y.it).size() - 1
		G.say(LastLoaf.DOORS[clampi(other, 0, 1)], Color.WHEAT)
		return
	var p := cw.voice(x.use)
	G.ui.open_deeds("Under a floor in %s" % x.name, func() -> String: return "No rats. That is what is wrong with it: every other cellar in %s has rats, and nothing to feed them. You lift the boards, and there it is. Sixty sacks.\n\nThe one holding the lamp for you is %s, who speaks for %s%s. \"I was going to say,\" they say. \"Every morning I was going to say.\"" % [town.t.name, p.get("name", "somebody you have met"), x.name, ", and has always had a chair for you" if Quarters.rec(town.t, x.use).like >= 12.0 else ""],
		func() -> Array: return [
			{"text": "\"Carry it out. By the front.\"", "note": "Food +16%, will to hold +6%. Every quarter thinks better of you, but for this one.", "block": "", "do": found.bind(x, "open")},
			{"text": "\"Tonight, by the back. Nobody needs to know whose it was.\"", "note": "Food +16%.", "block": "", "do": found.bind(x, "quiet")},
			{"text": "Put the boards back", "note": "They will not forget it. The town goes on as it was.", "block": "", "do": found.bind(x, "leave")}])
func found(x: Dictionary, how: String) -> void:
	if LastLoaf.rec(town.t).get("done", {}).has("count"): return
	LastLoaf.own(town.t)
	_told(LastLoaf.count(f.world, town.t, x.use, how))

func _vote_words() -> String:
	var name_ := func(use: String) -> String: return cw.ward(use).name
	if _result.is_empty():
		var out := "\"There %s in it,\" says the reeve. \"I will not make a speech. Those who want to hold go and stand by the hall. Those who want to ask what they would give us for the gates, by the well.\"\n\nThey look at you. What you say will count for as much as each of them thinks of you." % ("is one day" if _days() == 1 else "are %d days" % _days())
		for w in town.plan.wards:
			var v := LastLoaf.lean(f.world, town.t, w.use)
			out += "\n[color=%s]%s[/color]: %s" % ["#a6d189" if v > 0.0 else "#e78284", w.name, "will hold" if v > 0.2 else "would rather hold" if v > 0.0 else "would rather not" if v > -0.2 else "wants it to be over"]
		return out
	var out := "%s walk%s to the hall. %s" % [G._and(_result.hold.map(name_)) if not _result.hold.is_empty() else "Nobody", "s" if _result.hold.size() < 2 else "", "Nobody walks to the well." if _result.open.is_empty() else "%s to the well." % G._and(_result.open.map(name_))]
	return out + ("\n\nThey stand there for a moment, looking at each other. Then somebody puts the fires out, to save the wood. %s holds." % town.t.name if _result.stands else "\n\nThe reeve takes off the chain, looks at it, and puts it back on. A rider goes out with a white cloth. If nobody comes in time the garrison walks out with its arms, and nobody burns anything.")
func _vote() -> Array:
	if not _result.is_empty(): return []
	return [{"text": "\"Hold. I am staying too.\"", "note": "If it stands, will to hold goes up and nobody asks for terms for three days.", "block": "", "do": say_.bind("hold")},
		{"text": "\"Open them, while it is still us who opens them.\"", "note": "If it stands, the place is lost unless relief comes. The garrison and the houses are not.", "block": "", "do": say_.bind("open")},
		{"text": "Say nothing. It is their town", "note": "", "block": "", "do": say_.bind("")}]
func say_(word: String) -> void:
	if LastLoaf.now(f.world, town.t) != "vote": return
	var uses: Array = town.plan.wards.map(func(w): return w.use)
	_result = LastLoaf.vote(f.world, town.t, uses, word)
	Seats.mark(f.world, "guard", town.t.id, "you stood by the fires with them")
	G.did("speak", "loafvote%d" % town.t.id)
	G.gain_influence(10.0)
	if word == "": G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 2.0
	G.ui.refresh()
