class_name Dissent extends RefCounted
## Two captains who are to march on the same place, and do not agree how. Each plan stands on something that is either so or not so in the world: how many
## are on the wall, how much bread is inside, who is near enough to help, and how the people feel. You can go and look. You can also go and make it so.
## w.s.campaign.dissent = {sides: [{host, name, plan}, two of them], seen: {plan: {h, so}}, pick: plan, "none" or "", came: ""}
const PLANS := {
	"storm": {"temper": "bold", "name": "Ladders, the first night", "says": "There is nobody on that wall. Go up it before they have finished counting our tents.",
		"claim": "the wall is thinly held", "by": "day", "so": "You count heads along the wall, twice. There are gaps you could walk a cow through.", "not": "You count heads along the wall, and give up, and count spears instead. It is a full wall.",
		"good": "the ladders are up before anybody inside is ready", "bad": "the wall is full, and many of the first ones up do not come down"},
	"ring": {"temper": "careful", "name": "Close the ring, and wait", "says": "Every ladder has somebody at the top of it. Shut the roads, sit down, and let their cooks win it for us.",
		"claim": "there is not much bread inside", "by": "day", "so": "No smoke from the bakers' street, and a queue at the granary that does not move. Somebody is selling a dog.", "not": "Carts go in full and come out empty, one after another. You can smell the baking from here.",
		"good": "there was less bread in there than they let on", "bad": "they have more bread than we do, and they eat it where we can see them"},
	"drums": {"temper": "proud", "name": "By the front gate, with drums", "says": "Let them see all of us at once. People who know that nobody is coming do not fight for long.",
		"claim": "no host of theirs is near enough to help", "by": "night", "so": "Dark, all the way to the edge of the world. Not one camp fire that is not a shepherd's.", "not": "Fires, on the far side: rows of them, straight ones. That is a host, and it is not one of ours.",
		"good": "they look for help from the wall all day, and none comes", "bad": "they heard the drums, and so did their friends"},
	"talk": {"temper": "kind", "name": "Send somebody to talk first", "says": "Half of them do not want to be in there. Somebody ought to ask them before we start throwing things.",
		"claim": "the people inside are tired of it", "by": "night", "so": "Somebody is shouting at the watch from a window, and other windows join in. The watch goes round by another street.", "not": "They are singing in there. It is their song, and they know all of it.",
		"good": "a good many of them had been waiting to be asked", "bad": "they thank us for the warning, and use it"}}

static func now(w: World) -> Dictionary: # the quarrel, while there is still something to decide or to see
	return Campaign.now(w).get("dissent", {})
static func open(w: World) -> bool: return Campaign.laying(w) and now(w).get("pick", "-") == ""

static func so(w: World, t: Dictionary, plan: String) -> bool: # is it true, this hour
	match plan:
		"storm": return w.muster_of(t.id) < World.CAP[t.type]
		"ring": return t.food < Logistics.STORAGE[t.type] * 0.45
		"drums": return not w.s.armies.any(func(a): return a.nation == t.owner and not a.get("patrol", false) and a.men > 100.0 and a.pos.distance_to(t.pos) < w.far(420.0))
		"talk": return t.get("mood", 0.5) < 0.45 or t.home != t.owner or not Seats.with_us(t).is_empty()
	return false

static func begin(w: World) -> void: # half a day after the campaign is named, if two captains with different tempers are near enough to care
	var q := Campaign.now(w)
	if q.has("dissent") or w.s.hour < q.set + 12.0 or w.s.hour > q.day - 48.0: return
	var t: Dictionary = w.s.setts[q.sid]
	var list: Array = w.s.armies.filter(func(a): return a.nation == q.nation and not a.get("patrol", false) and a.has("captain"))
	list.sort_custom(func(a, b): return a.pos.distance_squared_to(t.pos) < b.pos.distance_squared_to(t.pos))
	var sides := []
	for a in list:
		var plan := _plan(a.captain)
		if sides.is_empty() or sides.size() == 1 and sides[0].plan != plan: sides.append({"host": a.id, "name": a.captain.name, "plan": plan})
	if sides.size() < 2: return
	q["dissent"] = {"sides": sides, "seen": {}, "pick": "", "came": ""}
	w.log_event("dissent", "%s and %s do not agree how %s is to be taken. They are in front of the hall in %s, and everybody can hear them." % [sides[0].name, sides[1].name, t.name, w.s.setts[q.from].name], {"sid": q.from, "to": q.nation})
static func _plan(c: Dictionary) -> String:
	var temper := Comrades.temper(c)
	return PLANS.keys().filter(func(k): return PLANS[k].temper == temper)[0]

static func look(w: World, day: bool) -> Array: # what can be seen from the hollow at this hour. Returns the plans it says something about
	var d := now(w)
	var out := []
	for s in d.sides: if PLANS[s.plan].by == ("day" if day else "night"):
		d.seen[s.plan] = {"h": w.s.hour, "so": so(w, w.s.setts[Campaign.now(w).sid], s.plan)}
		out.append(s.plan)
	return out

static func _captain(w: World, s: Dictionary) -> Dictionary:
	var a := w.army(s.host)
	return a.captain if a.has("captain") and a.captain.name == s.name else {}
static func pick(w: World, plan: String) -> void: # whoever is overruled minds less if you went and looked first
	var d := now(w)
	d.pick = plan
	for s in d.sides:
		if plan == "none": continue
		var c := _captain(w, s)
		if s.plan == plan: Comrades.gain(c, 6.0)
		elif not d.seen.has(s.plan): Comrades.gain(c, -6.0)

## The hosts stand before the place. What was so when you looked may not be so any more.
static func arrive(w: World, t: Dictionary, a: Dictionary) -> void:
	var q := Campaign.now(w)
	var d := now(w)
	if d.is_empty() or d.pick in ["", "none"] or d.came != "" or q.state != "marching" or t.id != q.sid or not a.id in q.hosts: return
	var p: Dictionary = PLANS[d.pick]
	var good := so(w, t, d.pick)
	d.came = "good" if good else "bad"
	var g: Dictionary = t.siege
	match d.pick:
		"storm":
			if good:
				g.works["ladders"] = 1.0
				g.will -= 0.10
				a.until = lerpf(w.s.hour, a.until, 0.5)
			else: a.men = maxf(a.men * 0.92, 60.0)
		"ring":
			if good:
				g.ring = maxf(g.ring, 0.6)
				t.food *= 0.7
			else: a.supply = maxf(a.supply - 25.0, 10.0)
		"drums": g.will += -0.18 if good else 0.10
		"talk":
			if good: g.will -= 0.22
			else: t.garrison = minf(t.garrison * 1.1, World.CAP[t.type])
	g.will = clampf(g.will, 0.05, 1.0)
	for s in d.sides: if (s.plan == d.pick) == good: Comrades.gain(_captain(w, s), 8.0) # it is pleasant to have been right
	var who: String = d.sides.filter(func(s): return s.plan == d.pick)[0].name
	w.log_event("dissent", "Before %s they do it the way %s wanted, and %s." % [t.name, who, p.good if good else p.bad], {"sid": t.id, "to": q.nation, "good": good})
