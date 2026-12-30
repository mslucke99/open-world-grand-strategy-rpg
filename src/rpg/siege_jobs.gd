class_name SiegeJobs extends RefCounted
## What one person can do about a siege on foot, besides fighting in the assault. Each changes the same record the commanders use.

static func _side(t: Dictionary) -> int: # 1 inside, 0 outside, -1 neither
	if t.owner == G.nation() or not G.world.at_war(t.owner, G.nation()) and G.world.besiegers(t.id).any(func(a): return G.world.at_war(a.nation, G.nation())): return 1
	return 0 if G.world.besiegers(t.id).any(func(a): return not G.world.at_war(a.nation, G.nation())) else -1

static func list(t: Dictionary) -> Array:
	var w := G.world
	var h := G.hero
	if not t.has("siege"): return []
	var g: Dictionary = t.siege
	var f: Dictionary = t.fort
	var out := []
	var add := func(id: String, text: String, note: String, cost := 0, coin := "influence", hours := 0.0) -> void:
		out.append({"id": id, "text": text, "note": note, "cost": cost, "coin": coin, "hours": hours, "used": g.get("did", {}).get(id, -99.0) + 24.0 > w.s.hour})
	if _side(t) == 0:
		if not G.nation() in f.known: add.call("flaw", "Ask about the walls among people who used to live there", "Every place has a weakness. Scouts and Shadow help you find it. %d%% chance." % (_find(h) * 100), 25, "gold", 4.0)
		for k in Siege.WORKS:
			if Siege.WORKS[k].walls <= t.type and g.works.get(k, 0.0) < 1.0 and g.job != k and k != "lanterns": add.call("ask_" + k, "Persuade them to build %s next" % Siege.WORKS[k].name, "", 6)
		if t.type > 0:
			var mine := [Posts.gate(w, t, g.front), Posts.tower(w, t, g.front)]
			if not mine.all(func(p): return Posts.knows(w, t, p.id, G.nation())): add.call("angry", "Find out who on that wall is angry", "%s and %s face the camp. Somebody out here used to drink with them." % [Posts.cap(mine[0].name), mine[1].name], 12, "gold", 3.0)
			if Great.has(t) and Great.rec(t).left > 0 and not G.nation() in Great.rec(t).ready: add.call("ready", Great.about(t).ready, "This place has %s. %s Better to have something in hand." % [Great.about(t).name, Great.about(t).about], 20, "gold", 3.0)
			if mine.all(func(p): return Posts.knows(w, t, p.id, G.nation())): for p in mine: if Posts.mood(w, t, p, G.nation()) < 0.9: add.call("turn%d" % p.id, "Talk to %s, at %s, over the ditch" % [p.who, p.name], "They are %s. %d%% chance that they find something else to look at tonight." % [Posts.word(Posts.mood(w, t, p, G.nation())), _turn(h, t, p) * 100], 6, "influence", 2.0)
		if g.job != "": add.call("work", "Work beside the sappers on %s" % Siege.WORKS[g.job].name, "Six hours that do the work of %s." % ("fifteen" if Company.has(h, "sapper") else "ten"), 0, "gold", 6.0)
		if not f.lanterns.is_empty() and f.lanterns[g.front] > 0.05: add.call("snuff", "Go over the wall at night for a ward-lantern", "%d%% chance to put it out and be gone. You are hurt if they catch you." % (_sneak(h, t) * 100), 0, "gold", 5.0)
		if g.terms.is_empty(): add.call("parley", "Walk to the gate and talk terms", "They will listen if hope is running out. %d%% chance." % (_parley(h, t) * 100), 8, "influence", 1.0)
		add.call("wait", "Talk the commander out of storming for another day", "", 8)
	elif _side(t) == 1:
		if not f.walls.is_empty() and f.get("funded", 0.0) < w.s.hour: add.call("fund", "Pay masons to mend the walls by night", "Repairs go six times faster for two days.", 90 + 60 * t.type, "gold")
		add.call("watch", "Stand a night on the wall, listening", "If they are digging, you will hear it. The garrison takes heart either way.", 0, "gold", 8.0)
		if Great.can(t) and not Great.awake(w, t): add.call("great", "Go down to the hearth, and wake %s" % Great.about(t).name, "%s %s It can be done %s." % [Great.about(t).about, Great.about(t).cost, "twice in one siege" if Great.rec(t).left == 2 else "once more"], 8)
		add.call("steady", "Speak to the frightened captains", "The garrison's will to hold rises.", 10)
		if not g.get("hoard", false): add.call("hoard", "Find out who is hiding grain", "Somebody always is.", 0, "gold", 5.0)
		if ["engines", "ram", "tower"].any(func(k): return g.works.get(k, 0.0) > 0.0): add.call("burn", "Slip out at night and burn what they are building", "%d%% chance. You are hurt if they catch you." % (_sneak(h, t) * 100), 0, "gold", 5.0)
		if not g.terms.is_empty(): add.call("hold", "Persuade the council of %s to hold on past the date they named" % t.name, "", 14)
	return out

static func _find(h: Hero) -> float: return clampf(0.35 + h.lvl("shadow") * 0.006 + h.h.attrs.presence * 0.02 + (0.2 if Company.has(h, "scout") else 0.0), 0.0, 0.95)
static func _sneak(h: Hero, t: Dictionary) -> float: return clampf(0.3 + 0.02 * Crafts.rank(h.h, "larceny") + h.lvl("shadow") * 0.009 + h.st("stealth") * 0.4 - 0.08 * t.type + (0.1 if h.nation_flaw(t) == "postern" else 0.0), 0.05, 0.95)
static func _turn(h: Hero, t: Dictionary, p: Dictionary) -> float: return clampf((1.0 - Posts.mood(G.world, t, p, G.nation())) * 1.5 + h.h.attrs.presence * 0.01 + h.lvl("command") * 0.003, 0.05, 0.85)
static func _parley(h: Hero, t: Dictionary) -> float:
	return clampf(minf((0.55 - t.siege.will) * 2.2, 0.6) + t.siege.ring * 0.15 + h.lvl("command") * 0.004 + h.h.attrs.presence * 0.015 + (0.1 if h.h.get("company", 0) >= 3 else 0.0) - (0.4 if Siege.relief(G.world, t) else 0.0), 0.02, 0.95)

static func block(t: Dictionary, j: Dictionary) -> String:
	if G.field == null or G.field.live or G.field.dungeon or G.field.in_danger or G.field.player.dead: return "Find safety first."
	if t.battle >= 0: return "The assault has begun."
	if G.field.flat(G.field.player.position).distance_to(t.pos) > World.radius(t) + 145.0: return "Go to the siege first."
	if j.used: return "You did that today."
	if (G.hero.h.gold if j.coin == "gold" else G.hero.h.influence) < j.cost: return "You need %d %s." % [j.cost, j.coin]
	return ""

static func act(t: Dictionary, j: Dictionary) -> bool:
	if block(t, j) != "": return false
	var w := G.world
	var h := G.hero
	var g: Dictionary = t.siege
	h.h[j.coin] -= j.cost
	g.get_or_add("did", {})[j.id] = w.s.hour
	if j.id in ["work", "fund", "watch"]: G.did("works", "%s%d" % [j.id, t.id])
	elif j.id in ["parley", "steady", "wait", "hold"]: G.did("speak", "%s%d" % [j.id, t.id])
	var good := true
	match j.id:
		"flaw":
			good = G.rng.randf() < _find(h)
			if good:
				t.fort.known.append(G.nation())
				G.say("%s has %s. %s" % [t.name, Siege.FLAWS[t.fort.flaw].text, Siege.FLAWS[t.fort.flaw].use], Color.GOLD)
				h.gain("shadow", 40.0, w)
			else: G.say("Nobody will say anything useful today.", Color.GRAY)
		"work":
			var q: float = 6.0 * (1.5 if Company.has(h, "sapper") else 0.7) / (Siege.WORKS[g.job].share * w.siege_hours(t.type))
			g.works[g.job] = minf(g.works.get(g.job, 0.0) + q, 0.999)
			G.say("You haul and hammer with the rest. They will remember it.", Color.LIGHT_GREEN)
			h.gain("command", 20.0, w)
			for a in w.besiegers(t.id): if a.nation == G.nation(): Morale.lift(a, 0.05)
		"snuff":
			good = G.rng.randf() < _sneak(h, t)
			if good:
				Siege.quench(w, t, g.front, 1.0)
				Siege.note(w, t, "In the night a ward-lantern goes out on the walls of %s." % t.name)
				G.say("The light over the wall dies, and nobody sees you go. +%d influence" % G.gain_influence(6.0), Color.LIGHT_GREEN)
				h.gain("shadow", 60.0, w)
			else: _caught(t)
		"parley":
			good = G.rng.randf() < _parley(h, t)
			if good:
				Siege.offer(w, t)
				G.say("They will open the gates%s. +%d influence" % ["" if t.type == 0 else " unless help comes first", G.gain_influence(8.0)], Color.GOLD)
				if t.type == 0: Siege.yield_place(w, t, Siege.crew(w, t))
			else: G.say("\"Come back when we are hungry,\" somebody shouts from the wall.", Color.GRAY)
			h.gain("command", 25.0, w)
		"wait":
			for a in w.besiegers(t.id): a.until = maxf(a.until, w.s.hour + 24.0)
			G.say("\"One more day, then. I hope you are right.\"", Color.WHEAT)
		"fund":
			t.fort["funded"] = w.s.hour + 48.0
			G.say("Carts of stone go up to the wall as soon as it is dark.", Color.LIGHT_GREEN)
		"watch":
			g.will = minf(g.will + 0.06, 1.0)
			if Ring.under(t) and G.field.ringwork.on() and G.field.ringwork.town.t.id == t.id: # it is not over yet: find where
				G.ui.close()
				G.field.ringwork.call_out()
				return true
			if g.works.get("mine", 0.0) > 0.0 and g.works.mine < 1.0:
				g.works.mine = 0.0
				Siege.note(w, t, "The defenders of %s break into a tunnel under the wall and fire it." % t.name)
				G.say("The water in the bowl shivers. You find the tunnel before it finds you. +%d influence" % G.gain_influence(8.0), Color.GOLD)
			else: G.say("A quiet night. The watch is glad of the company.", Color.WHEAT)
		"steady":
			g.will = minf(g.will + 0.12, 1.0)
			if g.will > 0.5 and not g.terms.is_empty(): g.terms = {}
			G.say("You find them the words they were looking for.", Color.LIGHT_GREEN)
			h.gain("command", 25.0, w)
		"hoard":
			g["hoard"] = true
			t.food = minf(t.food + 22.0, Logistics.STORAGE[t.type])
			g.will = minf(g.will + 0.04, 1.0)
			G.say("Behind a false wall in a chandler's cellar there is grain for days.", Color.GOLD)
		"burn":
			good = G.rng.randf() < _sneak(h, t)
			if good:
				var what: String = ["engines", "tower", "ram"].filter(func(k): return g.works.get(k, 0.0) > 0.0)[0]
				g.works[what] = 0.0
				g.will = minf(g.will + 0.08, 1.0)
				Siege.note(w, t, "Fire takes %s outside %s in the night." % [Siege.WORKS[what].name, t.name])
				G.say("It burns well. +%d influence" % G.gain_influence(8.0), Color.LIGHT_GREEN)
				h.gain("shadow", 60.0, w)
			else: _caught(t)
		"hold":
			g.terms = {}
			g.will = maxf(g.will, 0.42)
			G.say("They will hold. They are looking at you when they say it.", Color.WHEAT)
		"ready":
			Great.rec(t).ready.append(G.nation())
			G.say("It takes three hours, and nobody asks what it is for until it is done.", Color.LIGHT_GREEN)
		"great":
			var bit: bool = Great.wake(w, t)
			G.say(Great.about(t).live, Color("#f1c27a"))
			if not bit: G.say("They had thought of that, out there.", Color.GRAY)
			h.gain(t.theme, 40.0, w)
		"angry":
			for p in [Posts.gate(w, t, g.front), Posts.tower(w, t, g.front)]:
				Posts.learn(w, t, p.id, G.nation())
				G.say("%s is kept by %s, and they are %s. %s" % [Posts.cap(p.name), p.who, Posts.word(Posts.mood(w, t, p, G.nation())), Posts.why(w, t, p, G.nation())], Color.KHAKI)
			h.gain("shadow", 25.0, w)
		_:
			if j.id.begins_with("turn"):
				var p := Posts.one(w, t, int(j.id.substr(4)))
				good = G.rng.randf() < _turn(h, t, p)
				if good:
					Posts.lift(w, t, p.id, -0.3)
					if p.kind == "gate": t.fort.gates[p.q] = maxf(t.fort.gates[p.q] - 0.35, 0.0)
					else: Siege.quench(w, t, p.q, 0.6)
					Siege.note(w, t, "In the night there was nobody at %s. They had all gone home, to see about something." % p.name)
					G.say("Nobody says yes. Somebody says that it is a cold night, and that they might go down for a blanket. +%d influence" % G.gain_influence(6.0), Color.LIGHT_GREEN)
				else: G.say("\"We're angry with THEM,\" somebody says, from up there. \"We're not angry with you. We don't KNOW you.\"", Color.GRAY)
				h.gain("command", 25.0, w)
			if j.id.begins_with("ask_"):
				g["asked"] = j.id.substr(4)
				g.job = g.asked
				G.say("\"Very well. We will try it your way.\"", Color.WHEAT)
	if good and _side(t) == 1 and t.type > 0: Ring.stand(t, 0.06)
	if j.hours > 0.0: G.pass_time(j.hours)
	return good

static func _caught(t: Dictionary) -> void:
	G.hero.hp = maxf(G.hero.hp - G.hero.st("max_hp") * 0.45, 1.0)
	G.say("Somebody shouts. You get away over the ditch at %s with an arrow in you." % t.name, Color.TOMATO)

## The state of a siege in lines anyone could read.
static func report(t: Dictionary) -> Array:
	var w := G.world
	var g: Dictionary = t.siege
	var f: Dictionary = t.fort
	var inside := _side(t) == 1
	var out := []
	out.append("Ring: %s" % ("closed. Nothing gets in." if g.ring >= 0.99 else "%d%% closed. Food and riders still slip through." % (g.ring * 100)))
	out.append("Inside: %s" % ("they mean to hold" if g.will > 0.65 else "they are tired, and holding" if g.will > 0.42 else "they are losing hope" if g.will > 0.2 else "they are close to opening the gates") + ("   (food %d of %d)" % [t.food, Logistics.STORAGE[t.type]] if inside else ""))
	if inside and g.get("stood", 0.0) > 0.0: out.append("[color=#a8d8a0]You have been here with them. Each of them will count for %d%% more when the storm comes.[/color]" % (40.0 * g.stood))
	if inside and not Ring.now(w, t).is_empty(): out.append("[color=#f1d489]They need an answer: %s. The quartermaster is by the hall.[/color]" % Ring.now(w, t).head.to_lower())
	var made: Array = Siege.WORKS.keys().filter(func(k): return g.works.get(k, 0.0) >= 1.0).map(func(k): return Siege.WORKS[k].name)
	if not made.is_empty(): out.append("Ready: " + ", ".join(made))
	if g.job != "" and g.works.get(g.job, 0.0) < 1.0 and not (inside and g.job == "mine"): out.append("Building: %s, %d%% done" % [Siege.WORKS[g.job].name, 100 * g.works.get(g.job, 0.0)]) # nobody inside knows of a mine
	if not f.walls.is_empty():
		var q: int = g.front
		out.append("Wall facing the camp: %s.   Gate: %s.   Ward-lantern: %s." % ["breached" if f.walls[q] <= Ramparts.BREACH else "%d%% sound" % (f.walls[q] * 100), "broken" if f.gates[q] <= Ramparts.BREACH else "%d%% sound" % (f.gates[q] * 100), "dark" if f.lanterns[q] <= 0.05 else "lit"])
	if t.type > 0: for p in [Posts.gate(w, t, g.front), Posts.tower(w, t, g.front)]:
		out.append("%s is kept by %s%s" % [Posts.cap(p.name), p.who, ", who are %s. %s" % [Posts.word(Posts.mood(w, t, p, Siege.leader(Siege.crew(w, t)).get("nation", -1))), Posts.why(w, t, p, Siege.leader(Siege.crew(w, t)).get("nation", -1))] if Posts.knows(w, t, p.id, G.nation()) else "."])
	if g.get("held", false): out.append("[color=#f0a070]The besiegers hold the ditch. The next storm begins at the gate.[/color]")
	if Great.has(t): out.append("Under it: %s. %s%s" % [Great.about(t).name, Great.about(t).about, " [color=#f1c27a]It is awake.[/color]" if Great.awake(w, t) else ""])
	if G.nation() in f.known: out.append("Its flaw: %s. %s" % [Siege.FLAWS[f.flaw].text, Siege.FLAWS[f.flaw].use])
	if not g.terms.is_empty(): out.append("Terms are agreed. It opens in %d hours if no relief comes." % maxf(g.terms.until - w.s.hour, 0.0))
	else: out.append("If they stormed it now: about %d in 100." % (Siege.odds(w, t) * 100))
	return out
