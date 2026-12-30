class_name Fate extends RefCounted
## Destinies: stories bigger than the war. A world draws a few when it is made and tells nobody. world.s.fates = [{id, stage, h, clues, rival, ...}].
## Stages: buried, omens, named, rising, crisis, resolved. Clues lie with people, in hamlets and in old places; any five give the thing a name.
## Another Freehand is looking too. They find the same clues you do, and if you are slow they will finish it their way.
const STAGES := ["buried", "omens", "named", "rising", "crisis", "resolved"]
const ENOUGH := 5
const RECRUIT := 0.1        # of the unburied who stand up each night, once the Old Host is walking
const RANK_HOLDS := 700.0   # fewer than this and they cannot keep a line
static var d_print := false
const ALL := {
	"farsails": {"name": "The Far Sails", "kind": "great", "play": "diplomacy", "latest": 64, "page": "A fleet is coming from the other side of the fog, larger than any one realm. They are organised, and reasonable, and afraid. They have brought their children."},
	"magister": {"name": "The Hollow Magister", "kind": "great", "play": "investigation", "latest": 46, "page": "Somebody with an ordinary life is taking the world apart, one piece at a time. They are not a king or a monster. They have a door, and neighbours."},
	"oldhost": {"name": "The Old Host Wakes", "kind": "great", "play": "battle", "latest": 54, "page": "The first empire's legions are standing up again. They recruit from battlefields. Every body left in the open is one more in the rank."},
	"reavers": {"name": "The Reavers' Tide", "kind": "lesser", "play": "expedition", "latest": 36, "page": "Ships from the Far Shore are striking the coast. There are only a few, and somebody is counting their losses as carefully as you are."},
	"fever": {"name": "The Red Fever", "kind": "lesser", "play": "medicine", "latest": 30, "page": "A sickness travels by cart, the way bread does. It is nobody's plan. It is somebody's mistake."},
	"double": {"name": "The Double", "kind": "personal", "play": "crime", "latest": 24, "page": "Somebody with your face has been where you have been. Some people want them hanged, and some have named a child after them."},
	"oath": {"name": "The Oath in the Ranks", "kind": "personal", "play": "trust", "latest": 28, "page": "One of your own is not who they said."},
	"quiet": {"name": "The Lie-In", "kind": "great", "play": "company", "latest": 56, "page": "Everybody has been so careful not to wake it. It is sleeping much too well, and the counties are going pale, one after another. There is nobody to fight. What it needs is noise."},
	"tenant": {"name": "The Tenant", "kind": "great", "play": "siegecraft", "latest": 50, "page": "A hill has got to its feet. It goes from town to town, by night, and where it has been there is a flat place. It does not seem to be angry. It seems to be looking for something."},
	"prophet": {"name": "The Prophet of Ploughs", "kind": "lesser", "play": "persuasion", "latest": 32, "page": "A woman who grows leeks says that nobody ought to own a hearth. Hamlets have listened, and then garrisons. It is spreading by kindness, and it has already hanged somebody."},
	"regent": {"name": "The Masked Regent", "kind": "lesser", "play": "intrigue", "latest": 36, "page": "One crown has begun to answer its letters. It is the wrong height. Whoever is under it is doing very well, and somebody ought to decide what is to be done."},
	"ledger": {"name": "The Iron Ledger", "kind": "lesser", "play": "trade", "latest": 34, "page": "The Long Loan has lent to every side, and now it would like its money. It takes towns without a blow, by paying their garrisons on time. All of it rests on what is in one very small box."},
	"hunt": {"name": "The Wild Hunt", "kind": "lesser", "play": "pursuit", "latest": 30, "page": "On nights with no moon riders cross the whole country in one straight line, and the best-known person in it is not there in the morning. The list is getting shorter, and you can read."},
	"hands": {"name": "The Empty Hands", "kind": "personal", "play": "choice", "latest": 26, "page": "They have found a family tree, and it ends in you. Nobody is asking you to do anything. You would only have to stop saying no."},
	"bought": {"name": "The Bought Death", "kind": "personal", "play": "exploration", "latest": 28, "page": "Every time that you have fallen you have got up again, and every time somebody else in the same town has not. Somebody made a bargain, in your name."},
	"victors": {"name": "The Quarrel of Victors", "kind": "aftermath", "play": "strategy", "latest": 0, "page": "The two people that you won with have each been promised the same valley. Both of the promises are in your handwriting."},
	"grudge": {"name": "The Grudge Court", "kind": "aftermath", "play": "reputation", "latest": 0, "page": "Everybody you ever robbed, ransomed or forgot has met in an inn, by accident. They have hired a raft, and they would like to be heard."},
	"reply": {"name": "The Reply", "kind": "aftermath", "play": "diplomacy", "latest": 0, "page": "One ship has come, with no soldiers on it. It has brought the answer to a very old letter, and it would like to see whoever is in charge."},
	"soldiers": {"name": "The Soldiers' Kingdom", "kind": "aftermath", "play": "strategy", "latest": 0, "page": "Peace has put everybody who can fight out of work, on the same day, in the same rain."},
	"statute": {"name": "The Last Statute", "kind": "aftermath", "play": "stealth", "latest": 0, "page": "The war is over. Somebody has asked what Freehands are for."}}

static func rng(w: World, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, salt] if not w.s.has("age") else [w.s.seed, salt, w.s.age])
	return r
static func all(w: World) -> Array: return Shore.home(w).get("fates", [])
static func by_id(w: World, id: String) -> Dictionary:
	for f in all(w): if f.id == id: return f
	return {}
static func at_least(f: Dictionary, stage: String) -> bool: return STAGES.find(f.stage) >= STAGES.find(stage)
static func active(f: Dictionary) -> bool: return f.stage in ["rising", "crisis"]
static func found(f: Dictionary) -> Array: return f.clues.filter(func(c): return c.found)

static func fleet(w: World, t: Dictionary, hosts: int) -> int: # they land, and hold what they landed on
	var old: Array = Realms.living(w).filter(func(n): return n.name == "Kethran Fleet")
	if not old.is_empty(): return old[0].id
	var land := [t.id]
	for n in w.links[t.id]: if land.size() < hosts and w.s.setts[n].type < 2: land.append(n)
	var id := Realms.found(w, "Kethran Fleet", "Kethran", Color(0.15, 0.6, 0.62), land, "the Tidemother")
	for i in hosts:
		var a := w._raise(id, "%s Sail" % ["White", "Grey", "Last"][i], t, 680.0, 30.0)
		a["supply"] = 90.0
	for n in Realms.living(w): if n.id != id: w.s.truces.erase(Realms.pair(n.id, id))
	return id

# ---------------------------------------------------------------- at the making of the world
const ARRIVE := 200.0 # the hour at which a new game is handed to you
static func begin(w: World, told := []) -> void: # `told`: stories this world has already had
	if w.s.has("fates") or Shore.here(w): return
	w.s["fates"] = []
	var r := rng(w, "fates")
	var draw := func(kind: String) -> void:
		var from: Array = ALL.keys().filter(func(k): return ALL[k].kind == kind and not k in told and not (k == "reavers" and w.s.fates.any(func(f): return f.id == "farsails")) and not w.s.fates.any(func(f): return ALL[f.id].play == ALL[k].play))
		if from.is_empty(): return
		var id: String = from[r.randi() % from.size()]
		w.s.fates.append({"id": id, "stage": "buried", "h": 0.0, "omens": r.randf_range(3.0, 12.0) * 24.0, "clues": [], "rival": -1, "ending": "", "acts": 0})
	match int(w.s.size):
		1: for k in ["lesser", "personal"]: draw.call(k) # a March has no room for the end of the world
		_: for k in ["great", "lesser", "personal", "aftermath"]: draw.call(k)
	var small: Array = w.s.fates.filter(func(f): return ALL[f.id].kind in ["lesser", "personal"]) # one of the small ones finds you in the first two days, the great one in the first week
	if small.size() == 2 and (small[0].id == "oath" or small[1].id != "oath" and r.randf() < 0.5): small.reverse()
	var from := maxf(w.s.get("hour", 0.0), ARRIVE) # the war has been going for eight days when you get there, and nobody comes to see you before that
	for i in small.size(): small[i].omens = from + 24.0 * (r.randf_range(1.2, 1.8) if i == 0 else r.randf_range(9.0, 13.0))
	for f in w.s.fates: if ALL[f.id].kind == "great": f.omens = from + 24.0 * r.randf_range(4.0, 7.0)
	var who := range(w.s.rivals.size())
	for f in w.s.fates:
		if who.is_empty(): who = range(w.s.rivals.size())
		f.rival = who.pop_at(r.randi() % who.size())

static func _place(w: World, r: RandomNumberGenerator, i: int) -> Dictionary: # where a clue lies: two in three with somebody, the rest further out
	if i % 6 == 4 and not w.s.hamlets.is_empty():
		var h: Dictionary = w.s.hamlets[r.randi() % w.s.hamlets.size()]
		return {"hamlet": h.id, "pos": h.pos}
	if i % 6 == 5:
		var old: Array = w.s.pois.filter(func(p): return p.kind in ["ruin", "barrow", "cave", "camp"])
		if not old.is_empty():
			var q: Dictionary = old[r.randi() % old.size()]
			return {"poi": q.id, "pos": q.pos}
	for k in 20:
		var t: Dictionary = w.s.setts[r.randi() % w.s.setts.size()]
		var folk: Array = Folk.town(w, t.id).people.filter(func(p): return p.age > 15 and p.state == "here" and not p.has("clue"))
		if folk.is_empty(): continue
		var p: Dictionary = folk[r.randi() % folk.size()]
		p["clue"] = true
		return {"pid": p.id, "pos": t.pos}
	return {"poi": 0, "pos": w.s.pois[0].pos}

static func _sow(w: World, f: Dictionary) -> void: # omens: twelve small things, each with an ordinary explanation
	var r := rng(w, f.id)
	var lines: Array = OldTales.words(f.id).omens if OldTales.has(f.id) else []
	match f.id:
		"magister": lines = _magister(w, f, r)
		"oldhost": lines = ["A grave open from the inside. \"Foxes,\" they say, and do not look at it.", "A drum under a field. It stops when you stand still.", "A widow set a place for her husband again last week. He ate, she says.", "Armour stolen off a battlefield, all of it four hundred years out of fashion.", "A sentry who saluted a column at night, and only then counted the heads.", "The dead outside have been moved into straight lines.", "A child's rhyme: \"Orsane, Orsane, call them home, last to leave and first to roam.\"", "Boots in the mud, hundreds, going one way, and no tread on any of them.", "A priest who has stopped saying \"rest\".", "The last order Ysmere gave was never carried out. Nobody remembers what it said.", "They pass villages where the dead are buried, and do not stop.", "An old general's tomb, with the lid on and nobody home."]
		"farsails": lines = ["Foreign coins, the same day, in two harbours that do not speak.", "A fishing village with the kettles still warm.", "A dialect nobody knows, spoken quickly, behind a wall.", "Storms that keep the same shape, and come back.", "A lens washed ashore. Hold it to the light and there is a face in it, waiting.", "A list of names, eleven hundred of them, half in a child's hand.", "Seed, in jars, labelled for a dry hillside we do not have.", "Somebody has measured our beaches at night, with string.", "A fisherman's widow sings something with a line missing, and will not say who taught it to her.", "A chart with our coast on it, and a word where the harbours are: \"please\".", "They asked a captive how long our winters were, and wept when he told them.", "The sea is lower there, he said. It has been lower every year since his grandmother."]
		"reavers": lines = ["Coins with a hole in the middle. The smith says the silver is good.", "A fishing village with the kettles still warm, and nobody in it.", "A word nobody knows, cut into a mast: home, or harbour, or both.", "A net full of rope that floats.", "Storms that keep the same shape.", "Somebody has been buying charts of our coast, and paying in amber.", "A dead man with salt in his boots and a map of the wrong sea.", "They took the grain and left the church silver.", "They ask captives one question: how thick does your ice get?", "A child from the village was sent back, with a full belly and a carved horse.", "Their captain writes down the name of everybody they lose.", "Five sails, always five, until somebody burned one."]
		"fever": lines = ["Four sick in one street, and all of them buy from the same cart.", "The carters get it first. Then the bakers.", "It is worse where the bread is dark.", "The rats are fine. That is what worries the healer.", "Red hands, then red dreams.", "It skipped a hamlet that mills its own flour.", "A miller sold wet grain cheap in spring, and has been very quiet since.", "They closed the gates in one town, and it stopped. Then they starved.", "Black spurs on the rye. \"It has always looked like that.\"", "The Red Physicians have a name for it, two hundred years old.", "Everybody who only drank beer is well, and unbearable.", "One storehouse is where every sick cart was loaded."]
		"double": lines = ["\"You were here last week. You owe me for a window.\"", "\"You were here last week. You sat up with my mother. I never thanked you.\"", "A warrant with your face on it, for a night you spent forty miles away.", "A portrait of you, dated before you were born, with a different name under it.", "They hold a cup the way you do.", "They came through a month after you did. They always do.", "They asked an innkeeper what you had been like.", "First the town you saw first. Then the next. They are walking your road, in order.", "They wear your old cloak. The one you sold.", "They cried when somebody used your name.", "A boot print beside yours, the same size, the same worn heel.", "A letter, never sent: \"I had it first. I do not know how to prove it.\""]
		"oath": lines = ["They wake before you do and look at the horses.", "They answered to another name, once, in their sleep.", "A coin from the wrong army, worn smooth.", "They know the marching songs of the other side, and stop at the second verse.", "They will not go near one town, and never the same excuse twice.", "Somebody left a parcel for them. No name on it.", "They counted the enemy's tents correctly without looking up.", "A scar in the shape of a seal.", "They asked you, as a joke, what you would forgive.", "An old soldier in a tavern knelt to them by mistake.", "They burn their letters and keep the string.", "They have never once asked to be paid."]
		"soldiers": lines = ["A bridge with eleven armed people under it, sharing one onion.", "\"Forty months. I want forty months' pay, or somebody to shout at.\"", "They drill every morning. Nobody has told them to stop.", "A captain turned away from a banquet given for winning her battle.", "Banners bought by the yard, all one colour, from three towns.", "They are voting. On everything.", "A baker hired six, and is safe, and is terrified.", "They have written a song and it is not about any of the crowns.", "They have asked for a field. Any field.", "Somebody keeps a ledger of who was paid, and it is very short.", "Three garrisons have gone out to argue with them, and stayed.", "\"We know how to take a town. We have never been asked how to keep one.\""]
		"statute": lines = ["A clerk who will not meet your eye.", "The Assize has bought a great deal of rope.", "A new law, read quickly, at the end of a long day.", "Another Freehand's horse, with nobody on it.", "Your name on a list, spelled correctly for once.", "\"They thanked us,\" somebody says. \"That was when I packed.\"", "A sanctuary that does not ask names has run out of beds.", "The gate guard says you had better not be here tomorrow.", "A Justiciar who voted against it, and has been given a very small office.", "Somebody chalks an open hand on doors that will let you in.", "The Quiet Hands are offering a discount.", "It ends at midnight. It does not say which midnight."]
	for i in lines.size():
		var c := _place(w, r, i)
		c["text"] = String(lines[i] if lines[i] is String else lines[i].text).replace("{town}", w.nearest_sett(c.pos).name).replace("*", "")
		if lines[i] is Dictionary: c["fact"] = lines[i].fact
		c["found"] = false
		c["by"] = false
		f.clues.append(c)

# ---------------------------------------------------------------- the Magister, who is different in every world
const TRAITS := {"ink": ["green ink", "black ink"], "hand": ["the left hand", "the right hand"], "moon": ["away every new moon", "at home every new moon"], "scent": ["cloves", "tar", "nothing at all"]}
const ASIDE := {"green ink": "Writes in green ink.", "black ink": "Writes in black ink.", "the left hand": "Pours with the left hand.", "the right hand": "Pours with the right hand.", "away every new moon": "The neighbours say the house is dark every new moon.",
	"at home every new moon": "The neighbours say there is a lamp in the window every new moon.", "cloves": "Smells faintly of cloves.", "tar": "Smells faintly of tar.", "nothing at all": "Smells of nothing at all, which you notice only afterwards."}
const WEAK := {
	"anchors": {"text": "Their life is stored in three ordinary things, in three towns.", "steps": ["Break the bell that has never needed ringing", "Burn the chair nobody sits in", "Drown the clock that is always right"]},
	"name": {"text": "Nobody remembers their name, themselves included. It is written down somewhere.", "steps": ["Read the burnt parish book"]},
	"child": {"text": "They have a child, alive, who thinks they are dead.", "steps": ["Find the child, and tell them the truth", "Bring back what the child wants to say"]},
	"bargain": {"text": "They made a bargain, and it has a date on it.", "steps": ["Find the witness to the bargain", "Have the date read out before a clerk"]},
	"lost": {"text": "There is one tradition they cannot do, and used to. They are afraid of it.", "steps": ["Ask their old teacher what they lost"]},
	"crime": {"text": "They did one ordinary, shabby thing, long ago. They cannot bear to hear it told.", "steps": ["Take down what the neighbour saw", "Take down what the sister saw"]}}
static func _magister(w: World, f: Dictionary, r: RandomNumberGenerator) -> Array:
	var used := {}
	f["suspects"] = []
	var towns: Array = w.s.setts.filter(func(t): return t.type > 0)
	while f.suspects.size() < 6:
		var t: Dictionary = towns[r.randi() % towns.size()]
		var folk: Array = Folk.town(w, t.id).people.filter(func(p): return p.age > 28 and p.state == "here" and not p.has("clue") and p.trade != "carter")
		var q := {"seen": false, "accused": false}
		for k in TRAITS: q[k] = TRAITS[k][r.randi() % TRAITS[k].size()]
		var key := str([q.ink, q.hand, q.moon, q.scent])
		if folk.is_empty() or used.has(key): continue
		var p: Dictionary = folk[r.randi() % folk.size()]
		if f.suspects.any(func(x): return x.pid == p.id): continue
		used[key] = true
		q["pid"] = p.id
		f.suspects.append(q)
	f["culprit"] = r.randi() % 6
	f["weak"] = WEAK.keys()[r.randi() % 6]
	f["steps"] = WEAK[f.weak].steps.map(func(x): return {"text": x, "sid": towns[r.randi() % towns.size()].id, "done": false})
	f["known"] = false
	var c: Dictionary = f.suspects[f.culprit]
	return ["A tower gone from a town wall. Its shadow is still there, at noon.", {"fact": "ink", "text": "A letter, unsigned, that made a clerk forget his own street. It was written in %s." % c.ink}, {"fact": "hand", "text": "The marks on the inside of a door that should not exist were made with %s." % c.hand},
		{"fact": "moon", "text": "It has never once happened on a new moon." if c.moon.begins_with("away") else "Whatever is done is done at the new moon, and somebody keeps a lamp lit so as to be seen at home."}, {"fact": "scent", "text": "The dog will not go into the room. It smells of %s in there." % c.scent}, "A town that has forgotten its own name, and is embarrassed about it.",
		{"fact": "ink", "text": "The same hand, on an order for lamp oil: %s." % c.ink}, {"fact": "hand", "text": "A cup set down on the wrong side of the plate. They drank with %s." % c.hand}, {"fact": "scent", "text": "\"I passed somebody on the stair. I remember only the smell.\" It was %s." % c.scent},
		{"fact": "moon", "text": "An innkeeper's book: the same guest, every new moon, no name." if c.moon.begins_with("away") else "A neighbour swears by it: \"In every night. You could set a clock by that window.\""}, "Weather that obeys somebody, and does not seem to like it.", "A child's drawing of six people at a table, one of them rubbed out so hard the paper tore."]

static func facts(f: Dictionary) -> Dictionary: # what your clues prove about the culprit
	var out := {}
	if f.id == "magister": for c in found(f): if c.has("fact"): out[c.fact] = f.suspects[f.culprit][c.fact]
	return out
static func left(f: Dictionary) -> Array: # suspects you cannot yet rule out
	var k := facts(f)
	return f.suspects.filter(func(q): return not q.accused and (not q.seen or k.keys().all(func(x): return q[x] == k[x])))

const UNMADE := ["tower", "bridge", "stone", "captain", "name"]
static func _unmake(w: World, f: Dictionary) -> void: # something real stops having been there
	var kind: String = UNMADE[int(f.acts) % UNMADE.size()]
	f.acts += 1
	var t: Dictionary = w.s.setts[w.rng.randi() % w.s.setts.size()]
	match kind:
		"tower":
			var list: Array = w.s.setts.filter(func(x): return x.type > 0 and x.battle < 0)
			t = list[w.rng.randi() % list.size()]
			var fort := Siege.fort(w, t)
			fort.walls[w.rng.randi() % fort.walls.size()] = 0.0
			w.log_event("unmade", "A tower is gone from the wall of %s. There is no rubble. Its shadow is still there." % t.name, {"sid": t.id})
		"bridge":
			var list: Array = w.land.bridges.filter(func(b): return not b.get("gone", false))
			if list.is_empty(): return
			var b: Dictionary = list[w.rng.randi() % list.size()]
			Country.cut(w, b, "unmade")
			t = w.s.setts[b.edge.x]
			w.log_event("unmade", "The bridge near %s is not broken. It was never built. Everybody there agrees, and everybody there has crossed it." % t.name, {"sid": t.id})
		"stone":
			t["silent"] = w.s.hour + 24.0 * 25.0
			w.s.version += 1
			w.log_event("unmade", "The hearthstone of %s has forgotten what it was for." % t.name, {"sid": t.id})
		"captain":
			var list: Array = w.s.armies.filter(func(a): return a.captain.rank >= 3 and not a.captain.has("pupil") and a.state != "fight")
			if list.is_empty(): return
			var a: Dictionary = list[w.rng.randi() % list.size()]
			var gone: String = a.captain.name
			Captains.give(w, a, Captains.make(w, a.nation, 1))
			t = w.nearest_sett(a.pos)
			w.log_event("unmade", "%s led the %s for years. The soldiers say there was never anybody of that name." % [gone, a.name], {"sid": t.id})
		"name":
			t["mood"] = maxf(t.get("mood", 0.5) - 0.3, 0.0)
			t.trade = 0.0
			w.log_event("unmade", "Carts for %s are turning back. Nobody can remember where it is, including the people in it." % t.name, {"sid": t.id})
	var lie := OldTales.on(w, "quiet") # one of them wants less of the world. The other is running out of it
	if not lie.is_empty() and not t.county in lie.pale: OldTales._pale(w, lie, t.county)
	for n in Realms.living(w): if n.id != t.owner and w.rng.randf() < 0.5: Court.recall(w, t.owner, n.id, "each is sure the other did it, whatever happened at %s" % t.name, -0.06)

# ---------------------------------------------------------------- the coast
static func coast(w: World) -> Array: # [{sid, pos}] the settlements nearest the sea, and where a boat would land
	if w.s.has("coast"): return w.s.coast
	var out := []
	for t in w.s.setts:
		var best := {}
		for i in 12:
			var dir := Vector2.from_angle(TAU * i / 12.0)
			for d in range(120, 1500, 60):
				var p: Vector2 = t.pos + dir * d
				if absf(p.x) > w.land.hx - 8.0 or absf(p.y) > w.land.hz - 8.0: break
				if w.land.raw(p.x, p.y) < -1.5 and w.land.water_at(p).is_empty():
					if best.is_empty() or d < best.d: best = {"sid": t.id, "d": d, "pos": p - dir * 45.0}
					break
		if not best.is_empty(): out.append(best)
	out.sort_custom(func(a, b): return a.d < b.d)
	w.s["coast"] = out.slice(0, maxi(6, w.s.setts.size() / 8))
	return w.s.coast

static func _camp(w: World, f: Dictionary, at: Vector2, title: String, foes: Array, boss: String, tier: int) -> Dictionary: # a place on the real map, with people in it
	var q := {"id": w.s.pois.size(), "kind": "camp", "pos": at, "county": w.s.counties[w.land.nearest_county(at.x, at.y)].id, "theme": "command", "tier": tier, "name": title, "found": false, "cleared": -1.0, "seed": w.rng.randi(), "fate": f.id, "foes": foes, "boss": boss}
	w.s.pois.append(q)
	return q

static func _raid(w: World, f: Dictionary) -> void:
	if f.has("raid"):
		var t: Dictionary = w.s.setts[f.raid.sid]
		var q: Dictionary = w.s.pois[f.raid.poi]
		if q.cleared > 0.0: # somebody met them on the beach
			f.ships -= 1
			f.erase("raid")
			w.log_event("reavers", "The boats that landed near %s went home light. %d sails left." % [t.name, f.ships], {"sid": t.id})
		elif w.s.hour > f.raid.until:
			q.cleared = INF
			if w.muster_of(t.id) > 150.0 + 35.0 * f.ships:
				f.ships -= 1
				w.log_event("reavers", "%s was ready for them. One ship burned on the sand. %d sails left." % [t.name, f.ships], {"sid": t.id})
			else:
				t.food *= 0.35
				t.garrison *= 0.6
				t.trade = 0.0
				Folk.stormed(w, t, false)
				var to := w.nearest_sett(t.pos, func(x): return x.id != t.id)
				to.refugees += 14.0
				f.acts += 1
				w.log_event("reavers", "Reavers came up the beach at %s before dawn. They took the grain, and forty people who can mend boats." % t.name, {"sid": t.id})
			f.erase("raid")
		return
	if w.s.hour < f.get("next", 0.0): return
	f["next"] = w.s.hour + 24.0 * w.rng.randf_range(7.0, 11.0)
	var list := coast(w)
	if list.is_empty(): return
	var at: Dictionary = list.reduce(func(a, b): return a if w.muster_of(a.sid) + a.d * 0.1 < w.muster_of(b.sid) + b.d * 0.1 else b) if w.rng.randf() < 0.6 else list[w.rng.randi() % list.size()]
	var q := _camp(w, f, at.pos, "Reavers' Landing", ["bandit", "bandit_archer", "t_great"], "t_great", 2)
	f["raid"] = {"sid": at.sid, "poi": q.id, "until": w.s.hour + 60.0}
	w.log_event("reavers", "Strange sails off %s. They are putting boats in the water. The town has perhaps two days." % w.s.setts[at.sid].name, {"sid": at.sid, "poi": q.id})

# ---------------------------------------------------------------- each dawn
static func dawn(w: World) -> void:
	if Shore.here(w): return # these are the home shore's stories, and go on without you
	for f in all(w):
		var aftermath: bool = ALL[f.id].kind == "aftermath"
		if aftermath and not w.s.has("peace"): continue
		if aftermath and not f.has("peace"):
			f["peace"] = true
			f.omens = w.s.hour + 24.0 * (1.0 if f.id == "soldiers" else 6.0)
		match f.stage:
			"buried": if w.s.hour >= f.omens:
				_sow(w, f)
				_stage(w, f, "omens")
			"omens", "named":
				if f.stage == "omens" and found(f).size() >= ENOUGH: name_it(w, f)
				if _wakes(w, f, aftermath) and may_rise(w, f): _rise(w, f)
			"rising", "crisis": _act(w, f)
		if f.stage in ["omens", "named", "rising", "crisis"]: _rival(w, f)

static func _stage(w: World, f: Dictionary, stage: String) -> void:
	f.stage = stage
	f.h = w.s.hour
static func name_it(w: World, f: Dictionary) -> void:
	if at_least(f, "named"): return
	_stage(w, f, "named")
	w.log_event("fate", "It has a name now: %s. %s" % [ALL[f.id].name, ALL[f.id].page], {"fate": f.id})

static func _wakes(w: World, f: Dictionary, aftermath: bool) -> bool:
	if f.get("forced", false): return w.s.hour > f.h + 24.0 # it has been told to go away three times
	var day: float = w.s.hour / 24.0 + f.get("hurry", 0.0)
	if aftermath: return w.s.hour > f.h + 24.0 * 15.0 - f.get("hurry", 0.0) * 12.0
	if day >= ALL[f.id].latest: return true
	match f.id:
		"magister": # one realm sitting on the stones of rival traditions
			for n in Realms.living(w): for k in ["fire", "faith", "great"]:
				var a: Array = w.s.setts.filter(func(t): return t.owner == n.id and t.home != n.id and t.type == 2 and t.theme in [k, DB.OPPOSED[k]])
				if a.any(func(t): return t.theme == k) and a.any(func(t): return t.theme != k): return true
		"oldhost": return Graves.unburied(w) > 5500.0
		"farsails": return Realms.living(w).any(func(n): return Shore.harbours(w).filter(func(q): return w.s.setts[q.sid].owner == n.id).size() >= 5) and day > 60.0
		"reavers": return day > 20.0 and coast(w).slice(0, 5).any(func(c): return w.s.setts[c.sid].garrison < w.full(w.s.setts[c.sid]) * 0.12)
		"fever": return day > 14.0 and w.s.setts.any(func(t): return t.refugees > 45.0)
		"double", "oath": return found(f).size() > ENOUGH # it has a name, and you went on asking
	return OldTales.has(f.id) and OldTales.wakes(w, f, day)
## Crises keep their distance from each other, and from the week you lose a city.
static func may_rise(w: World, f: Dictionary) -> bool:
	if f.get("forced", false): return not all(w).any(func(o): return o != f and active(o) and ALL[o.id].kind == "great" and ALL[f.id].kind == "great")
	if all(w).any(func(o): return o != f and active(o) and ALL[o.id].kind != "personal"): return false
	if w.s.hour < w.s.get("last_rise", -999.0) + 24.0 * 12.0: return false
	return not w.s.setts.any(func(t): return t.type == 2 and t.home == w.s.player_nation and t.owner != t.home and w.s.hour - t.get("taken", -999.0) < 168.0)

static func _rise(w: World, f: Dictionary) -> void:
	name_it(w, f)
	_stage(w, f, "rising")
	w.s["last_rise"] = w.s.hour
	f["rose"] = w.s.hour
	if OldTales.has(f.id): return OldTales.rise(w, f)
	match f.id:
		"magister": f["next"] = w.s.hour
		"oldhost":
			f["next"] = w.s.hour + 48.0
			f["rank"] = clampf(Graves.total(w) * 0.12, 1800.0, 9000.0)
			var g: Dictionary = w.s.graves.reduce(func(a, b): return a if a.left > b.left else b)
			f["poi"] = _camp(w, f, g.pos + Vector2(70, 40), "The Standing Rank", ["skeleton", "skeleton", "wraith"], "skeleton", 3).id
			w.log_event("fate", "A drum near %s, all night. In the morning the field where they fell was empty, and there was a camp on the hill." % g.near, {"fate": f.id, "poi": f.poi})
		"farsails":
			var list := Shore.harbours(w)
			var at: Dictionary = list.reduce(func(a, b): return a if w.muster_of(a.sid) < w.muster_of(b.sid) else b)
			f["landing"] = at.sid
			f["until"] = w.s.hour + 24.0 * 22.0
			w.log_event("fate", "Two hundred sails, twenty days out. The wind will bring them to %s. Every host that goes to meet them is missing from a border." % w.s.setts[at.sid].name, {"fate": f.id, "sid": at.sid})
		"reavers": f["ships"] = 5
		"fever":
			var t: Dictionary = w.s.setts.reduce(func(a, b): return a if a.refugees > b.refugees else b)
			f["mill"] = w.links[t.id][0]
			t["sick"] = 0.2
			w.s.setts[f.mill]["sick"] = 0.2
			w.log_event("fate", "Red hands in %s, and in %s. The bakers have stopped coming to work." % [t.name, w.s.setts[f.mill].name], {"fate": f.id, "sid": t.id})
		"double": f["next"] = w.s.hour
		"soldiers":
			f["men"] = w.s.armies.reduce(func(v, a): return v + a.men, 0.0) * 0.55
			f["men0"] = f.men
			w.log_event("fate", "Discharged: %d people who know how to take a town. Paid: hardly any of them. They are camped together, and they have elected somebody." % f.men, {"fate": f.id})
		"statute":
			f["until"] = w.s.hour + 24.0 * 40.0
			w.s["warrant"] = -10.0
			w.s.version += 1
			w.log_event("fate", "The new law was read at noon. Every warrant ends at midnight. There is a price on each open hand, yours included.", {"fate": f.id})

static func _act(w: World, f: Dictionary) -> void:
	var days: float = (w.s.hour - f.rose) / 24.0
	if OldTales.has(f.id): return OldTales.act(w, f, days)
	match f.id:
		"magister":
			if w.s.hour >= f.next:
				f.next = w.s.hour + 24.0 * (9.0 if f.stage == "rising" else 6.0)
				_unmake(w, f)
				if f.acts >= 6 and f.stage == "rising":
					_stage(w, f, "crisis")
					w.log_event("fate", "Maps have begun to disagree with the ground. No crown will say so aloud. Whoever is doing this is doing it faster.", {"fate": f.id})
		"oldhost":
			f.rank = f.rank * 0.975 + Graves.unburied(w) * RECRUIT # some lie down every night. The unburied take their places
			var many: float = f.rank
			if w.s.pois[f.poi].cleared > 0.0: settle(w, f, "beaten", "The drum is broken. All over the country, people in old armour sat down in the road and did not get up.")
			elif many < RANK_HOLDS: settle(w, f, "rest", "Somebody has been burying the dead, everywhere, theirs and ours. The rank has nobody left to call. One morning the hill was only a hill.")
			elif w.s.hour >= f.next:
				f.next = w.s.hour + 24.0 * 7.0
				var at: Vector2 = w.s.pois[f.poi].pos
				var t := w.nearest_sett(at, func(x): return x.battle < 0 and not x.has("siege") and w.s.hour > x.get("walked", -999.0) + 24.0 * 40.0)
				if t.is_empty(): return
				t["walked"] = w.s.hour
				var bite := clampf(many / 9000.0, 0.1, 0.6)
				if d_print: print("  rank %d, unburied %d" % [many, Graves.unburied(w)])
				t.garrison = maxf(t.garrison * (1.0 - bite), 8.0)
				t["mood"] = maxf(t.get("mood", 0.5) - 0.25, 0.0)
				f.acts += 1
				w.s.pois[f.poi].pos = t.pos + (at - t.pos).normalized() * (World.radius(t) + 190.0)
				for n in Realms.living(w): Court.of(w, n.id).weary = minf(Court.of(w, n.id).weary + 0.02, 1.0)
				w.log_event("oldhost", "They walked past %s in step, from dusk until light. In the morning a good part of the garrison had gone with them." % t.name, {"sid": t.id, "poi": f.poi})
		"farsails":
			if not f.has("nation"):
				if w.s.hour < f.until: return
				var t: Dictionary = w.s.setts[f.landing]
				var stand := stand_at(w, t)
				if stand >= FLEET * 0.75:
					settle(w, f, "broken", "They were met on the sand at %s by people who had been killing each other in spring. The ships that could turn, turned. The sea brought back toys for a month." % t.name)
					return
				f["nation"] = fleet(w, t, 3)
				_stage(w, f, "crisis")
				w.log_event("fate", "They landed at %s against %d defenders. Behind the soldiers came carts, and goats, and eleven hundred children." % [t.name, stand], {"fate": f.id, "sid": t.id})
			elif w.s.setts.all(func(t): return t.owner != f.nation): settle(w, f, "broken", "The last of them surrendered on a quay, holding seed jars.")
			elif days > 100.0:
				for n in Realms.living(w): if n.id != f.nation: w.s.truces[Realms.pair(n.id, f.nation)] = INF
				settle(w, f, "neighbour", "Nobody could push them off, and nobody can remember why it mattered so much. They sell very good glass.")
		"reavers":
			_raid(w, f)
			if f.ships <= 0: settle(w, f, "beaten", "No sails for a fortnight. Then a plank came ashore with names cut into it, and room left for more.")
			elif days > 96.0: settle(w, f, "left", "The reavers have stopped coming. Nobody beat them. They had what they needed.")
		"fever": _fever(w, f)
		"double": if w.s.hour >= f.next: _double(w, f)
		"soldiers":
			if f.men < f.men0 * 0.3: settle(w, f, "settled", "The last fires on the hill are out. There is a new smith in most towns, and nobody asks where they learnt to use a hammer like that.")
			elif f.has("nation"):
				if w.s.setts.all(func(t): return t.owner != f.nation): settle(w, f, "beaten", "The Soldiers' Kingdom lasted %d days. It had the best roads anybody had ever seen." % days)
				elif days > 80.0: settle(w, f, "kept", "Nobody calls it a rising any more. It has a tax office.")
			elif days > 12.0: # nobody paid
				var t: Dictionary = w.s.setts.filter(func(x): return x.type == 1).reduce(func(a, b): return a if a.garrison < b.garrison else b)
				var land := [t.id]
				for n in w.links[t.id]: if land.size() < 4: land.append(n)
				var best: Dictionary = w.s.armies.reduce(func(a, b): return a if a.captain.wins + a.captain.rank > b.captain.wins + b.captain.rank else b).captain
				f["nation"] = Realms.found(w, "Soldiers' Kingdom", "Veteran", Color(0.45, 0.5, 0.4), land, best.name)
				for i in clampi(int(f.men / 900.0), 1, 4):
					var a := w._raise(f.nation, "%s Discharged" % ["First", "Second", "Third", "Fourth"][i], w.s.setts[land[i % land.size()]], 640.0, 24.0)
					a["supply"] = 90.0
					a["heart"] = 0.95
				for n in Realms.living(w): if n.id != f.nation: w.s.truces.erase(Realms.pair(n.id, f.nation))
				w.s["epilogue"] = true
				w.log_event("fate", "They took %s before breakfast, without breaking a window. %s has been elected to something. The banner says: PAID IN FULL." % [t.name, best.name], {"fate": f.id, "sid": t.id})
		"statute":
			w.s["warrant"] = minf(w.s.get("warrant", 0.0), -5.0)
			if w.s.hour > f.until:
				w.s["warrant"] = 55.0
				settle(w, f, "outlasted", "The law has been repealed, quietly, at the end of a long day. It turned out nobody else would clear the barrows.")

const FLEET := 4200.0
static func stand_at(w: World, t: Dictionary) -> float: # everybody who would fight on that beach: the town, and every host near it that is not at war with it
	return w.s.armies.reduce(func(v, a): return v + (a.men if not w.at_war(a.nation, t.owner) and a.pos.distance_to(t.pos) < w.far(700.0) else 0.0), w.muster_of(t.id))

static func _fever(w: World, f: Dictionary) -> void:
	var ill: Array = w.s.setts.filter(func(t): return t.get("sick", 0.0) > 0.0)
	for t in ill:
		t.sick += 0.07 if not f.has("sealed") else -0.02
		t["ill"] = t.get("ill", 0) + 1
		if t.ill > 16: t.sick -= 0.16 # it burns out where it has been longest
		t.garrison = maxf(t.garrison * (1.0 - 0.03 * clampf(t.sick, 0.0, 1.0)), 6.0)
		t["mood"] = maxf(t.get("mood", 0.5) - 0.02 * t.sick, 0.0)
		if t.sick <= 0.0:
			t.erase("sick")
			t["immune"] = w.s.hour + 24.0 * 60.0
	for c in w.s.caravans: # it goes where the bread goes
		var d: Dictionary = w.s.setts[c.dest]
		if w.s.setts[c.source].get("sick", 0.0) > 0.25 and d.get("sick", 0.0) <= 0.0 and d.get("immune", 0.0) < w.s.hour and w.rng.randf() < 0.3 and not f.has("sealed"):
			d["sick"] = 0.1
			d["ill"] = 0
			f.acts += 1
			w.log_event("fever", "The red fever is in %s. It came in with the flour." % d.name, {"sid": d.id})
	if ill.is_empty(): settle(w, f, "over", "Nobody has caught it for a month." if not f.has("sealed") else "With the mill shut, the fever had nowhere left to go.")
	elif f.stage == "rising" and ill.size() >= 7: _stage(w, f, "crisis")

static func _double(w: World, f: Dictionary) -> void: # they walk your road, a while behind you, in order
	var road: Array = w.s.setts.filter(func(t): return t.visited)
	road.sort_custom(func(a, b): return a.get("seen_h", 0.0) < b.get("seen_h", 0.0))
	if road.is_empty(): return
	var t: Dictionary = road[int(f.acts) % road.size()]
	f.acts += 1
	f["at"] = t.id
	f.next = w.s.hour + 24.0 * 5.0
	if f.acts % 2 == 0:
		t["mood"] = minf(t.get("mood", 0.5) + 0.12, 1.0)
		for p in Folk.town(w, t.id).people.slice(0, 3): Folk.remember(w, p, "You came back. After everything you did for us, you came back.", 14.0)
		w.log_event("double", "%s cannot stop talking about what you did there last night. You were not there last night." % t.name, {"sid": t.id})
	else:
		Law.commit(w, t.id, "burglary", 60.0, 0, true, 0)
		w.log_event("double", "A strongbox is gone in %s, and eleven people saw your face. You were not there." % t.name, {"sid": t.id})
static func next_stop(w: World, f: Dictionary) -> int:
	var road: Array = w.s.setts.filter(func(t): return t.visited)
	road.sort_custom(func(a, b): return a.get("seen_h", 0.0) < b.get("seen_h", 0.0))
	return -1 if road.is_empty() else road[int(f.acts) % road.size()].id

# ---------------------------------------------------------------- the other investigator
static func _rival(w: World, f: Dictionary) -> void:
	if f.rival < 0 or f.id in ["oath", "statute"]: return
	var q: Dictionary = Rivals.by_id(w, f.rival)
	if q.state == "dead":
		f.rival = -1
		return
	var left_: Array = f.clues.filter(func(c): return not c.by)
	var told: bool = f.get("stance", "") == "theirs" # you sent them everything you had, and stood back
	if w.rng.randf() < (0.22 if told else 0.075) and not left_.is_empty():
		left_.sort_custom(func(a, b): return a.pos.distance_to(q.pos) < b.pos.distance_to(q.pos))
		left_[0].by = true # you can still find it. They only got there as well
		var n: int = f.clues.size() - left_.size() + 1
		if n == 3: Rivals.deed(w, q, "has been asking odd questions in taverns, and writing down the answers")
		if n == ENOUGH + 1: Rivals.deed(w, q, "keeps a casebook now, and shuts it when anybody sits down")
	if active(f) and casebook(f).size() >= ENOUGH + 2 and w.s.hour > f.rose + 24.0 * (16.0 if told else 34.0) and w.rng.randf() < (0.3 if told else 0.12): rival_settles(w, f, q)
static func casebook(f: Dictionary) -> Array: return f.clues.filter(func(c): return c.by)

static func rival_settles(w: World, f: Dictionary, q: Dictionary) -> void: # they had what you could have had, and they were not you
	if OldTales.has(f.id):
		f["settled_by"] = q.id
		if not OldTales.rival(w, f, q): f.erase("settled_by")
		else: _sung(w, f, q)
		return
	q.wins += 1
	q["renown"] = q.get("renown", 0) + 1
	f["settled_by"] = q.id
	var who := q.name as String
	match f.id:
		"magister":
			var c: Dictionary = f.suspects[f.culprit]
			var p := Folk.person(w, c.pid)
			var t: Dictionary = w.s.setts[p.sid]
			var got := {}
			for x in casebook(f): if x.has("fact"): got[x.fact] = true
			var fit: Array = f.suspects.filter(func(x): return got.keys().all(func(k): return x[k] == c[k]) and not x.accused)
			var pick: Dictionary = fit[w.rng.randi() % fit.size()]
			if pick.pid != c.pid: # too few facts, and too sure of them
				pick.accused = true
				var poor := Folk.person(w, pick.pid)
				Folk.dead(w, poor, "at the end of a rope, for what somebody else did")
				w.log_event("fate", "%s has hanged %s of %s as the Hollow Magister. Two nights later another tower was gone." % [who, poor.name, w.s.setts[poor.sid].name], {"fate": f.id, "rival": q.id})
				Rivals.deed(w, q, "hanged the wrong person, and knows it")
				q.regard -= 0.0
				return
			f.known = true
			match q.temper:
				"honest": settle(w, f, "exposed", "%s read it all out before the Assize: the ink, the cup, the window. %s of %s stood up, said \"Yes,\" and has not said anything since." % [who, p.name, t.name], "gone")
				"hungry":
					Court.of(w, t.owner).weary = maxf(Court.of(w, t.owner).weary - 0.1, 0.0)
					settle(w, f, "bargain", "%s came to terms with %s of %s. Nothing more will be taken. Nobody may ask what was paid, and %s has a new horse." % [who, p.name, t.name, who], "here")
				_: settle(w, f, "killed", "There is a fresh grave outside %s with no name on it. %s will not talk about it. %s has not been seen since." % [t.name, who, p.name], "dead")
		"oldhost":
			Graves.settle_all(w, 0.6)
			settle(w, f, "rest", "%s found the wording of the old order, walked into the rank with it, and read it aloud. They stood easy. Then they lay down." % who)
		"farsails":
			if f.has("nation"): for n in Realms.living(w): if n.id != f.nation: w.s.truces[Realms.pair(n.id, f.nation)] = INF
			settle(w, f, "invited", "%s went out in a small boat, and came back with a treaty and a baby to hold while they signed it. The fleet has a coast now. It pays its taxes in glass." % who)
		"reavers": settle(w, f, "treaty", "%s rowed out alone and came back with a rope around their waist and a treaty. The reavers may winter at one harbour, and must pay for fish." % who)
		"fever":
			f["sealed"] = true
			for t in w.s.setts: if t.has("sick"): t["ill"] = 17
			f.rose = w.s.hour
			w.log_event("fate", "%s has shut the mill at %s, over the miller's objections and most of the town's." % [who, w.s.setts[f.mill].name], {"fate": f.id, "rival": q.id})
			f.rival = -1
			return
		"double":
			settle(w, f, "taken", "%s has caught somebody with your face, and will not say what became of them. \"I asked it which of you was real,\" they say. \"I did not like how long it thought.\"" % who)
		"soldiers":
			f.men *= 0.25
			w.log_event("fate", "%s has hired half the hill, on credit, to dig a canal. Nobody has asked where to." % who, {"fate": f.id, "rival": q.id})
			f.rival = -1
			return
	_sung(w, f, q, false)
static func _sung(w: World, f: Dictionary, q: Dictionary, count := true) -> void:
	if count:
		q.wins += 1
		q["renown"] = q.get("renown", 0) + 1
	var who := q.name as String
	Rivals.deed(w, q, "ended %s, and people buy them drinks for it" % ALL[f.id].name)
	News.add(w, "folk", "Everybody is singing about %s, who ended %s." % [who, ALL[f.id].name], q.pos, {"rival": q.id})

static func settle(w: World, f: Dictionary, ending: String, tale: String, person := "") -> void:
	if f.stage == "resolved": return
	_stage(w, f, "resolved")
	f.ending = ending
	f["tale"] = tale
	if f.id == "statute": w.log_event("fate", "In the town hall they have ruled a line under the last name in the roll. The pupil did it, with a ruler. \"Nobody new?\" said the pupil. \"Nobody new,\" said the woman who keeps it, and then she turned over, and there was a clean page.", {"fate": f.id})
	f.erase("raid")
	if f.id == "magister":
		var p := Folk.person(w, f.suspects[f.culprit].pid)
		if person == "dead": Folk.dead(w, p, "in a room nobody can find again")
		elif person != "": p.state = person
		for t in w.s.setts: if t.has("silent"): t.erase("silent")
		w.s.version += 1
	if f.has("poi") and w.s.pois[f.poi].cleared < 0.0: w.s.pois[f.poi].cleared = INF
	w.log_event("fate", tale, {"fate": f.id, "ending": ending})
	for q in Relics.fated(w, f, yours(f)): if yours(f): w.log_event("relic", "Among what was left of it there was %s. It is yours now." % Relics.plain(q), {"kind": q.kind, "id": q.id})

static func yours(f: Dictionary) -> bool: # was it you who ended it, and not somebody else, or time?
	return f.stage == "resolved" and f.get("settled_by", -1) < 0 and not f.ending in ["left", "kept", "neighbour", "outlasted", "gone", "settled"] and not f.ending in OldTales.NOT_YOURS

# ---------------------------------------------------------------- what is lying where you stand
static func clue_at(w: World, key: String, id: int) -> Dictionary: # {f, c} an unfound clue with this person, hamlet or place
	if Shore.here(w): return {}
	for f in all(w): if f.stage in ["omens", "named", "rising", "crisis"]:
		for c in f.clues: if not c.found and c.get(key, -1) == id: return {"f": f, "c": c}
	return {}
static func find(w: World, f: Dictionary, c: Dictionary) -> void:
	c.found = true
	c["h"] = w.s.hour
	if f.stage == "omens" and found(f).size() >= ENOUGH: name_it(w, f)
static func read_casebook(w: World, q: Dictionary) -> int: # everything they know that you do not
	var n := 0
	for f in all(w): if f.rival == q.id or f.get("settled_by", -1) == q.id: for c in casebook(f): if not c.found:
		find(w, f, c)
		n += 1
	return n
