class_name Keepsakes extends RefCounted
## Bands, glasses and long books on the screen, and all the ways of coming by one. The rules are in Relics, the words in content/relics.json.
const HEART := Color("#e0a070")
const SAND := Color("#a8d5a0")
const INK := Color("#d8cbb0")
static var _q := {}
static var _step := 0
static var _said := ""

static func tint(q: Dictionary) -> Color: return {"band": HEART, "glass": SAND, "book": INK}[q.kind]
static func named(q: Dictionary) -> String: return G.ui.col(Relics.cap(Relics.name_of(q)), tint(q))

# ---------------------------------------------------------------- what you wear and carry
static func open() -> void: G.ui.open(panel, Vector2(1000, 780))
static func panel() -> void:
	var ui: CanvasLayer = G.ui
	var w: World = G.world
	ui._leaves("Keepsakes")
	var v: Node = ui.scroll()
	if Relics.mine(w).is_empty() and Relics.at(w, "mate").is_empty():
		ui.head("Your wrists are bare", v)
		ui.text("That is how most people go through life.", v)
	else:
		_wrists(ui, v, w)
		_people(ui, v, w)
		_glasses(ui, v, w)
		_books(ui, v, w)
	_elsewhere(ui, v, w)
	ui.button("Close", ui.close, null, false, false)

static func _wrists(ui: CanvasLayer, v: Node, w: World) -> void:
	if Relics.mine(w, "band").is_empty(): return
	ui.head("On your wrists", v)
	for side in ["left", "right"]:
		var q := Relics.on(w, side)
		var r: Node = ui.row(v)
		if q.is_empty():
			ui.text("The %s one is bare." % side, r)
			continue
		var b: Dictionary = Relics.words().bands[q.id]
		var how := {"asleep": "It is as near asleep as makes no difference.", "stirring": "It is stirring. There is a beat you can feel now.", "awake": "It is awake: %s." % b.awake}[Relics.state(q)] as String
		ui.text("%s   %s\n%s%s" % [named(q), Relics.text(q), ui.col(how, Color.GRAY), ui.col("\n" + b.habit, Color.THISTLE) if q.nights >= 2 else ""], r)
		if q.has("knew"): ui.text(ui.col("It skipped, when you put it on. You have never seen it before in your life.", Color.GRAY), v, 13)
		ui.button("Take it off", _do.bind(Relics.wear.bind(w, q, "")), r)
	var two := Relics.pair_worn(w)
	if two != "":
		var p: Dictionary = Relics.words().pairs[two]
		ui.text("%s   %s" % [ui.col("The two hearts have fallen into step: " + p.name, Color.GOLD), Relics.cap(p.does) + "."], v)
	elif Relics.worn(w).size() == 2: ui.text(ui.col("Two hearts, a little out of step with each other. They do not seem to have met.", Color.GRAY), v, 13)
	var loose: Array = Relics.mine(w, "band").filter(func(q): return q.at.on == "")
	if not loose.is_empty(): ui.head("In your pack, ticking", v)
	for q in loose:
		var r: Node = ui.row(v)
		ui.text("%s   %s   %s" % [named(q), Relics.text(q), ui.col(Relics.state(q), Color.GRAY)], r)
		for side in ["left", "right"]: ui.button(side.capitalize() + " wrist", _do.bind(func():
			Relics.wear(w, q, side)
			_met(w)), r)
		ui.button("Lend it to somebody", lend.bind(q), r, G.hero.h.retinue.is_empty(), false)
	ui.text(ui.col("Take the first watch with one on, and tell the fire something you did. That is what they are for.", Color.GRAY), v, 13)
	if w.s.get("seating", false): ui.text(ui.col("You copied down who sat where, in a ring: %s, and so back to the first." % ", ".join(Relics.RING.map(func(id): return Relics.words().stones[id])), Color.THISTLE), v, 13)

static func _met(w: World) -> void: # they know each other, or they do not. You can hear it
	var two := Relics.pair_worn(w)
	if two != "": G.say("The two hearts, which were out of step, fall into step. %s" % Relics.words().pairs[two].name, Color.GOLD)

static func _people(ui: CanvasLayer, v: Node, w: World) -> void:
	var lent := Relics.at(w, "mate")
	if not lent.is_empty(): ui.head("On other people's", v)
	for q in lent:
		var r: Node = ui.row(v)
		ui.text("%s   %s wears it. You feel half of it: %s" % [named(q), q.at.name, Relics.text(q)], r)
		ui.button("Ask for it back", _do.bind(Relics.wear.bind(w, q, "")), r)
	var with := Relics.company(w, G.hero.h)
	for k in Relics.watches(with.map(func(q): return q.id)):
		var x: Dictionary = Relics.words().watches[k]
		ui.text("%s   All of %s, in one company: %s." % [ui.col(x.name, Color.GOLD), x.who, x.does], v)
	if Relics.table(w, G.hero.h): ui.text(ui.col("All ten, in one company. Nobody who is with you will be let go of.", Color.GOLD), v)

static func _glasses(ui: CanvasLayer, v: Node, w: World) -> void:
	var list := Relics.mine(w, "glass")
	if list.is_empty(): return
	ui.head("Glass", v)
	for q in list:
		var g: Dictionary = Relics.words().glasses[q.id - 1]
		var r: Node = ui.row(v)
		ui.text("%s   Round the rim, worn almost flat: %s\n%s" % [named(q), ui.col("..." + g.rim + "...", INK), ui.col("A host whose captain wears it %s. Round your own neck, %s." % [g.short, g.own], Color.GRAY)], r)
		if q.at.on == "neck": ui.button("Take it off", _do.bind(Relics.wear.bind(w, q, "")), r)
		else: ui.button("Round your neck", _do.bind(Relics.wear.bind(w, q, "neck")), r)
		ui.button("Lay it on its side", stop.bind(q), r, hearth() == "", false)
	ui.text(ui.col("To give one to a captain, go and see them at their camp.%s" % ("" if hearth() != "" else " To lay one down you need a hearthstone, and any village has one."), Color.GRAY), v, 13)

static func _books(ui: CanvasLayer, v: Node, w: World) -> void:
	var list := Relics.mine(w, "book")
	if list.is_empty(): return
	ui.head("Books", v)
	for q in list:
		var b: Dictionary = Relics.words().books[q.id]
		var r: Node = ui.row(v)
		ui.text("%s   %s\n%s" % [named(q), ui.skill(b.skill), ui.col("%s. On a library's shelf, every host of that realm %s." % ["You have read %d chapter%s" % [q.chapters, "" if q.chapters == 1 else "s"] if q.chapters > 0 else "You have not opened it", b.shelf], Color.GRAY)], r)
		var no := Relics.read_block(w, G.hero.h)
		ui.button("Read a chapter: 2 hours" if no == "" else no, read.bind(q), r, no != "" or G.in_danger(), false)
		if q.chapters < 1: continue
		var had := TenNights.learned(G.hero.h).has(q.id)
		var r2: Node = ui.row(v)
		ui.text(ui.col(TenNights.where(w, q.id) + ("  You were there." if had else ""), Color.GRAY), r2, 13)
		if q.id == "hallow" or Shore.here(w): continue
		if TenNights.book_here(w, G.field.flat(G.field.player.position)).get("id", "") == q.id and G.field.dungeon == null and not G.in_danger():
			var x := aloud(q)
			ui.button(x.label, func():
				ui.close()
				x["do"].call(), r2, false, false)
		else: ui.button("Mark", func(): ui.marker = TenNights.abbey(w, q.id).pos, r2)

static func _eleventh(ui: CanvasLayer, v: Node, w: World) -> void: # the one that is not in the book
	if not w.s.has("eleven"): return
	ui.head(String(Eleven.words().journal).format({"hamlet": w.s.eleven.name}), v)
	for l in Eleven.lines(w): ui.text("%s: %s." % l, v)
	if Eleven.alive(w).is_empty(): ui.text("There is nobody in %s at the moment. A hearth cannot do much by itself." % w.s.eleven.name, v, 14)
static func _elsewhere(ui: CanvasLayer, v: Node, w: World) -> void: # what you have been told, and never how many there are
	var list: Array = Relics.all(w).filter(func(q): return q.at.k != "hero" and q.at.k != "mate" and (q.known or not q.lead.is_empty()))
	if list.is_empty(): return
	ui.head("What you have been told", v)
	for q in list:
		var r: Node = ui.row(v)
		if q.known: ui.text("%s: %s." % [named(q), Relics.holder(w, q)], r, 14)
		else: ui.text("%s Near %s: %s." % [Relics.words().leads[q.kind], q.lead.near, q.lead.text], r, 14)
		var p: Vector2 = q.lead.pos if not q.lead.is_empty() and not q.known else Relics.where(w, q)
		if p != Vector2.INF and not Shore.here(w): ui.button("Mark", func(): ui.marker = p, r)

static func _do(what: Callable) -> void:
	what.call()
	G.hero.refresh(G.world)
	G.ui.refresh()

static func lend(q: Dictionary) -> void:
	G.ui.open_deeds("Who should have it?", func(): return "It is worth more than the horse, and the cart, and the road. You are going to hand it to somebody, and they are going to know that.",
		func(): return G.hero.h.retinue.filter(func(m): return not m.has("until") and not m.has("away")).slice(0, 14).map(func(m): return {"text": "%s, %s" % [m.name, DB.TROOPS[m.type].name.to_lower()], "note": "", "block": "", "do": func():
			Relics.lend(G.world, q, m)
			G.hero.refresh(G.world)
			G.say("%s turns it round once, and puts it to one ear. \"Oh,\" they say." % m.name, HEART)
			open()}))

# ---------------------------------------------------------------- reading
static func aloud(q: Dictionary) -> Dictionary: # at the hearth that it was written by: see TenNights
	var x: Dictionary = TenNights.words().read
	if TenNights.open(G.world): return {"label": x.label.format({"title": Relics.words().books[q.id].title}), "do": Nights.begin.bind(G.field, q.id)}
	return {"label": x.wait, "do": func():
		G.field.talk.aside(x.where)
		G.pass_time(fposmod(TenNights.FROM + 0.1 - fmod(G.world.s.hour, 24.0), 24.0))}
static func read(q: Dictionary) -> void:
	var w: World = G.world
	var got := Relics.read(w, G.hero.h, q)
	G.pass_time(2.0)
	G.hero.gain(got.skill, got.xp, w)
	G.hero.refresh(w)
	Sfx.play("click")
	var b: Dictionary = Relics.words().books[q.id]
	G.ui.open_deeds("\"%s\"" % b.title, func(): return "%s%s\n\n%s" % [got.text, "\n\n" + Relics.words().late if got.late else "", G.ui.col("Until tomorrow you will be better at it: %s." % DB.mods_text(Relics.page(q.id)), Color.GRAY)],
		func(): return [{"text": "Turn over", "note": "", "block": "", "do": func():
			_said = "There is another page. You put it down before you can start it."
			G.say(_said, INK)
			G.ui.close()}])

static func stones(q: Dictionary) -> void: # ten seats, and somebody's mark worn into each of them. Nobody has ever told the scholars
	G.ui.open_deeds(q.name, func():
		var marks: Dictionary = Relics.words().stones
		var out := "You walk round them twice, to count them. It is ten, and then it is nine.\n\nEach of them is worn on top, as a step is worn. And on the inner side of each, low down, where a hand would hang, somebody has cut a small thing:\n"
		for i in Relics.RING.size(): out += "\n    %s" % marks[Relics.RING[i]]
		return out + "\n\nThe last is next to the first. It is not a circle of stones, you think. It is a circle of chairs.",
		func(): return [{"text": "Copy it down", "note": "It is in your keepsakes, whenever you want to look at it.", "block": "", "do": func():
			G.world.s["seating"] = true
			G.ui.close()}])

static func library(ui: CanvasLayer, v: Node, t: Dictionary, mine: bool) -> void: # in the hall of any great city
	var w: World = G.world
	if not Relics.library(w, t) or Shore.here(w): return
	ui.head("The library of %s" % t.name, v)
	var here := Relics.at(w, "shelf", t.id)
	if here.is_empty(): ui.text("Eleven rooms of other books. They end.", v, 13)
	for q in here:
		var b: Dictionary = Relics.words().books[q.id]
		q.known = true
		q.lead = {}
		ui.text("%s is on a shelf by itself. A clerk copies out a page every morning, and it goes round with the bread. Every host of the %s %s." % [named(q), w.nation(t.owner).adj, b.shelf], v, 14)
		if mine:
			var r: Node = ui.row(v)
			var no := Relics.read_block(w, G.hero.h)
			ui.button("Read a chapter here: 2 hours" if no == "" else no, read.bind(q), r, no != "", false)
			ui.button("Ask for it back: 15 influence", func():
				if G.hero.h.influence < 15.0: return
				G.hero.h.influence -= 15.0
				Relics.take(w, q)
				w.s.version += 1
				ui.refresh(), r, G.hero.h.influence < 15.0)
		elif w.at_war(t.owner, G.nation()):
			var light := World.daylight(w.s.hour)
			ui.button("Come back for it by the window (%d%%)" % (G.pick_odds() * 100), burgle.bind(q, t), v, light, false)
			if light: ui.text("There is a clerk at every table until dark.", v, 13)
	if not mine: return
	for q in Relics.mine(w, "book"):
		ui.button("Give them %s" % Relics.name_of(q), func():
			Relics.give_book(w, q, t.id)
			G.did("table", "library%d" % t.id)
			G.say("The librarian reads the last page, and turns over, and sits down. By the end of the week every host of ours %s. +%d influence" % [Relics.words().books[q.id].shelf, G.gain_influence(18.0)], Color.GOLD)
			ui.refresh(), v, not here.is_empty())
		if not here.is_empty(): ui.text("They have one already, and it takes up all of the clerk's mornings.", v, 13)

static func burgle(q: Dictionary, t: Dictionary) -> void:
	G.ui.close()
	G.pass_time(2.0)
	if G.rng.randf() < G.pick_odds():
		Relics.take(G.world, q)
		G.world.s.version += 1
		G.did("burgle", "library%d" % t.id)
		G.say("You leave by the window with %s. Behind you a clerk turns over a page, and there is nothing on it." % Relics.name_of(q), INK)
		G.hero.refresh(G.world)
	else:
		G.stain(6.0, "a window in %s" % t.name)
		G.say("A library is a very quiet place to fall off a ladder. You get out, without the book.", Color.SALMON)

# ---------------------------------------------------------------- glasses
static func hearth() -> String: # the village whose fire you are standing near
	if G.field == null or G.field.dungeon or G.field.live or G.in_danger(): return ""
	var p: Vector2 = G.field.flat(G.field.player.position)
	var t := G.world.nearest_sett(p)
	if t.pos.distance_to(p) < World.radius(t) + 12.0 and not G.world.at_war(t.owner, G.nation()): return t.name
	for h in G.world.s.get("hamlets", []): if h.pos.distance_to(p) < 60.0 and h.empty <= 0.0: return h.name
	return ""

static func stop(q: Dictionary) -> void:
	G.ui.open_deeds("The fire at %s" % hearth(), func(): return "You could win a good deal with this. It is the best thing in the whole war, and it is about as big as a plum stone.\n\nSomebody's hours are in it. You do not know whose. If you lay it on its side here, and say so, they will stop.",
		func(): return [{"text": "Lay it down. \"Nothing is owing.\"", "note": "It will never help anybody again.", "block": "", "do": func():
			var w: World = G.world
			Relics.stop(w, q, w.nearest_sett(G.field.flat(G.field.player.position)).county)
			G.did_tell("stopped")
			G.hero.h["honour"] = G.hero.h.get("honour", 0.0) + 4.0
			G.hero.refresh(w)
			G.ui.close()
			Sfx.play("faith")
			G.say("The sand stops. Every dog in the place lies down. Somewhere on a hill a tired woman in old mail counts her people, and frowns, and counts them again.", SAND)}])

static func camp(ui: CanvasLayer, v: Node, a: Dictionary) -> void: # at the fire of a host of ours
	var w: World = G.world
	if Shore.here(w): return
	var on_ := Relics.of_host(w, a)
	if not on_.is_empty():
		on_.known = true
		ui.text("%s has something on a cord, under the collar. \"This? Regimental. My colonel had it before me. We've never been late for anything.\" It is %s, and a host that has it %s." % [a.captain.name, ui.col("a bead of green glass, with sand running up", SAND), Relics.words().glasses[on_.id - 1].short], v, 14)
	for q in Relics.mine(w, "glass"):
		ui.button("Hang %s round their neck" % Relics.name_of(q), func():
			var old := Relics.hang(w, q, a)
			G.hero.refresh(w)
			G.say("%s holds it up to the light. The sand is running the wrong way, and they are too polite to say so. From now on the %s %s.%s" % [a.captain.name, a.name, Relics.words().glasses[q.id - 1].short, "" if old.is_empty() else " They give you the old one."], SAND)
			ui.refresh(), v)
		ui.text("A host with %s %s." % [Relics.name_of(q), Relics.words().glasses[q.id - 1].short], v, 13)

static func lift(a: Dictionary) -> void: # out of an enemy's camp, by night, in soft boots
	var w: World = G.world
	var q := Relics.of_host(w, a)
	if q.is_empty(): return
	a["burned"] = w.s.hour # they will be awake for the rest of the night either way
	if G.rng.randf() < G.pick_odds() * 0.8:
		Relics.take(w, q)
		G.hero.refresh(w)
		G.did("burgle", "host%d" % a.id)
		G.say("%s sleeps with one hand on it. You put something else in the hand. It is a plum stone." % a.captain.name, SAND)
	else:
		G.say("Somebody says, quite clearly, in their sleep: \"Who is it?\" And then they are all awake.", Color.TOMATO)
		G.field.begin_skirmish(a)

# ---------------------------------------------------------------- the old one who never goes to bed
static func sitter(h: Dictionary) -> Dictionary: # who has something, in this hamlet
	var w: World = G.world
	if Shore.here(w):
		var far := Relics.at(w, "far")
		return far[0] if not far.is_empty() and h.id == w.s.hamlets[0].id else {}
	var list := Relics.at(w, "sitter", h.id)
	return {} if list.is_empty() else list[0]
static func hamlet(h: Dictionary) -> Array: # what the hamlet's page offers
	var q := sitter(h)
	if q.is_empty(): return []
	if h.empty > 0.0: return []
	var who: String = q.at.get("who", "the woman on the quay")
	var light := World.daylight(G.world.s.hour)
	var note := "%s sits by the fire all night, with something on one wrist, and has done for as long as anybody can remember." % who if q.kind == "band" else "%s sits by the fire all night with a book, and has done for as long as anybody can remember." % who
	if q.at.k == "far": note = "There is a pot on her fire that has been there for a very long time. She looks at your clothes, and then at your wrists. \"You kept them?\" she says. \"You're meant to give them back in the morning.\""
	return [{"text": "Sit up with %s. All night." % who, "note": note, "block": "Come back when the light goes" if light else "Not now" if G.in_danger() else "", "do": func():
		_q = q
		_step = 0
		_said = ""
		G.ui.open_deeds(Relics.cap(who), _sit_words.bind(h, who), _sit_deeds.bind(h, who))}]

static func _line(key: String, who: String) -> String:
	var x: Variant = Relics.words().sitter[key]
	return String(x if x is String else x[posmod(hash([G.world.s.seed, who, key]), x.size())]).format({"who": who})
static func _sit_words(_h: Dictionary, who: String) -> String:
	match _step:
		0: return _line("door", who)
		1: return _line("dusk", who)
		2: return _line("midnight", who)
		3: return _line("asks" if not Deeds.untold(G.hero.h).is_empty() else "asks_none", who)
		4: return _line("heard", who)
	return _line("morning" if _q.kind == "band" else "book", who)
static func _sit_deeds(h: Dictionary, who: String) -> Array:
	var on_ := func(label: String) -> Dictionary: return {"text": label, "note": "", "block": "", "do": func():
		_step += 1
		G.ui.refresh()}
	match _step:
		0: return [on_.call("Take the other chair")]
		1: return [on_.call("Put some wood on")]
		2: return [on_.call("Listen")]
		3:
			var list := Deeds.untold(G.hero.h)
			if list.is_empty(): return [on_.call("Tell it about your boots")]
			return list.slice(0, 4).map(func(d): return {"text": "Tell it about " + Deeds.text(d), "note": "", "block": "", "do": func():
				d.told = true
				Eleven.told(G.hero.h, d.kind)
				_step = 4
				G.ui.refresh()})
		4: return [on_.call("Wait for the light")]
	return [{"text": "Pick it up" if _q.kind == "band" else "Take the book", "note": "", "block": "", "do": func():
		var w: World = G.world
		G.ui.close()
		G.pass_time(fposmod(6.0 - fmod(w.s.hour, 24.0), 24.0))
		Relics.take(w, _q)
		if not Shore.here(w):
			Sleep.stir(w, h.county, 0.06)
			Hamlets.like(w, h, 14.0)
		G.did_tell("sat", h.name)
		G.hero.refresh(w)
		G.say("%s. It is warm. %s sleeps until the evening of the next day, and the whole hamlet goes about on tiptoe" % [Relics.cap(Relics.name_of(_q)), who], tint(_q))
		_met(w)}]

# ---------------------------------------------------------------- other people who have one
static func duel(q: Dictionary, spared: bool) -> void: # you fought a Freehand for it, whether you knew or not
	for x in Relics.at(G.world, "rival", q.id):
		Relics.take(G.world, x)
		G.say("%s holds out a wrist. \"Take it. I always thought that it was me.\" %s" % [q.name, Relics.cap(Relics.name_of(x))] if spared else "There is %s on the wrist. It goes on after the rest has stopped." % Relics.plain(x), HEART)
	G.hero.refresh(G.world)
	_met(G.world)
static func rival(ui: CanvasLayer, v: Node, q: Dictionary) -> void: # at the good table
	for x in Relics.at(G.world, "rival", q.id):
		var first: String = q.name.split(" ")[0]
		if x.kind == "band": ui.text("%s keeps one cuff buttoned. When the room goes quiet you can hear something ticking." % first, v, 13)
		var cost := 420 - int(q.regard * 2.0)
		if q.regard >= 55.0: ui.button("\"What have you got up your sleeve?\"", func():
			Relics.take(G.world, x)
			G.hero.refresh(G.world)
			G.say("%s looks at it for a while, and then slides it off, and across the table. \"I sleep badly with it on,\" they say. \"You look as if you sleep badly anyway.\" %s" % [first, Relics.cap(Relics.name_of(x))], HEART)
			_met(G.world)
			ui.refresh(), v)
		elif q.regard >= 15.0: ui.button("Offer to buy what is under the cuff: %d gold" % cost, func():
			if not G.pay(cost): return
			Relics.take(G.world, x)
			G.hero.refresh(G.world)
			G.say("%s counts it twice. \"It's only lucky,\" they say, and look at the bare wrist. %s" % [first, Relics.cap(Relics.name_of(x))], HEART)
			_met(G.world)
			ui.refresh(), v, G.hero.h.gold < cost)

static func person(p: Dictionary) -> Array: # a good chair, a good lamp, and a dull book
	if Shore.here(G.world): return []
	var out := []
	for q in Relics.at(G.world, "person", p.id):
		var b: Dictionary = Relics.words().books[q.id]
		var got := func(how: String) -> void:
			Relics.take(G.world, q)
			G.say(how, INK)
			G.ui.refresh()
		if p.regard >= 30.0: out.append({"text": "\"Are you enjoying that?\"", "note": "They have been reading the same book for eleven years.", "block": "", "do": got.bind("\"No,\" says %s, with real feeling. \"I keep thinking that it must be nearly over. Please. Take it.\" \"%s\"" % [p.name, b.title])})
		else: out.append({"text": "Offer to take that dull book off their hands: 90 gold", "note": "They have been reading the same book for eleven years. They would want to be asked nicely, or to be paid.", "block": "You have not got 90 gold" if G.hero.h.gold < 90 else "", "do": func(): if G.pay(90): got.call("%s watches it go, and then looks at the clock, and then goes to bed, for the first time in a long while before ten. \"%s\"" % [p.name, b.title])})
		out.append({"text": "Take it while they are looking for their spectacles (%d%%)" % (G.pick_odds() * 100), "note": "", "block": "", "do": func():
			if G.rng.randf() < G.pick_odds():
				G.did("burgle", "book%d" % p.id)
				got.call("The spectacles were on their head. \"%s\"" % b.title)
			else:
				Folk.remember(G.world, p, "tried to steal a book from me, of all things", -20.0)
				G.stain(3.0, "a book")
				G.say("The spectacles were on their head, and so were the eyes.", Color.SALMON)
				G.ui.refresh()})
	return out

static func market(t: Dictionary) -> Array: # the last box of the day, which nobody has looked into
	if Shore.here(G.world): return []
	return Relics.at(G.world, "market", t.id).map(func(q): return {"text": "The last box: 70 gold", "note": "\"One box, fishing things. Weights, a net, a thing with sand in it. I have not turned it over and I am not going to.\"" if q.kind == "glass" else "\"One box, papers. Mostly accounts. There is one that I could not get to the end of.\"", "block": "You have not got 70 gold" if G.hero.h.gold < 70 else "", "do": func():
		if not G.pay(70): return
		Relics.take(G.world, q)
		G.hero.refresh(G.world)
		G.say("There is a net in it, and some weights. One of the weights is %s." % Relics.name_of(q) if q.kind == "glass" else "Accounts, accounts, somebody's sums. At the bottom, %s." % Relics.name_of(q), tint(q))
		G.ui.refresh()})

static func ground(poi: Dictionary) -> void: # you came out with it
	if Shore.here(G.world): return
	for q in Relics.at(G.world, "poi", poi.id):
		Relics.take(G.world, q)
		G.say({"band": "Behind a stone, folded in a cloth, a plain warm band, the colour of a kettle. You put it to your ear. There is a heart in it. %s", "glass": "Among the pots, a bead of thick green glass. You turn it over, and the sand runs up. %s", "book": "One shelf is dry, and on it there is one book. You read the last page, and turn over, and there is another page. %s"}[q.kind] % Relics.cap(Relics.name_of(q)), tint(q))
		G.hero.refresh(G.world)
		_met(G.world)

# ---------------------------------------------------------------- the first watch
static func night(w: World) -> bool: # is there a watch to take? From dusk until long before light, and once a night
	var h := fmod(w.s.hour, 24.0)
	return (h >= 17.0 or h < 4.0) and w.s.hour > G.hero.h.get("watched", -99.0) + 14.0

static func watch_panel(ui: CanvasLayer, herb: bool) -> void:
	var w: World = G.world
	ui.head("\"Who takes first watch?\"")
	var v: Node = ui.scroll()
	ui.button("\"I will.\"", tell.bind(herb), v, false, false)
	for m in G.hero.h.retinue.filter(func(m): return not m.has("away") and not m.has("until")).slice(0, 7): ui.button("%s, %s" % [m.name, DB.TROOPS[m.type].name.to_lower()], other.bind(m, herb), v, false, false)
	ui.button("\"Nobody. We are all too tired.\"", func():
		if G.camp_rest(herb):
			G.hero.h["watched"] = w.s.hour
			Sleep.stir(w, Sleep.county_at(w, w.s.get("fire", Vector2.ZERO)), -0.015)
			ui.close(), v, false, false)

static var _home := {} # the town, when it is not a camp
static func by_a_hearth(t: Dictionary) -> void: # the same, in a town, with somebody else's wood
	_home = t
	G.ui.open_deeds("The fire in the square", func(): return "Everybody has gone to bed. There is a bench, and somebody has left the wood where you can reach it. You put some on.\n\nA shutter opens, somewhere, and somebody looks at you for a while, and it shuts again.\n\nWhat do you tell it?",
		func(): return (Deeds.untold(G.hero.h).slice(0, 5) + [Deeds.small(G.world)]).map(func(d): return {"text": "Tell it about " + Deeds.text(d), "note": "", "block": "", "do": told.bind(d, false)}))
static func _until_light(herb: bool) -> bool:
	if _home.is_empty(): return G.camp_rest(herb)
	var t: Dictionary = _home
	_home = {}
	var w: World = G.world
	w.s["fire"] = t.pos
	G.hero.sp = G.hero.st("max_sp")
	G.hero.hp = minf(G.hero.hp + G.hero.st("max_hp") * 0.3, G.hero.st("max_hp"))
	G.hero.mp = minf(G.hero.mp + G.hero.st("max_mp") * 0.5, G.hero.st("max_mp"))
	Marks.again(w, "watch", t.id)
	G.pass_time(fposmod(6.0 - fmod(w.s.hour, 24.0), 24.0))
	return true
static func tell(herb: bool) -> void:
	_home = {}
	G.ui.open_deeds("The fire has burned low", func(): return "Everybody else is asleep. You have your back against a saddle, and there is nothing to do but look at it. It is quite good company, for a fire.\n\nAfter a while you find that you are telling it something.",
		func(): return (Deeds.untold(G.hero.h).slice(0, 5) + [Deeds.small(G.world)]).map(func(d): return {"text": "Tell it about " + Deeds.text(d), "note": "", "block": "", "do": told.bind(d, herb)}))

static func told(d: Dictionary, herb: bool) -> void:
	var w: World = G.world
	var at: Vector2 = w.s.get("fire", Vector2.ZERO)
	var was: String = Sleep.word(w, Sleep.county_at(w, at))
	G.ui.close()
	if not _until_light(herb): return
	at = w.s.get("fire", at)
	d.told = true
	Eleven.told(G.hero.h, d.kind)
	var small: bool = d.kind == "road"
	G.hero.h["watched"] = w.s.hour
	G.hero.h["watches"] = G.hero.h.get("watches", 0) + 1
	w.s.get_or_add("nights", []).append({"h": w.s.hour, "pos": at, "who": "you", "what": Deeds.text(d)})
	for id in Powers.heard(w, "watch"): G.power_done(id)
	Sleep.stir(w, Sleep.county_at(w, at), 0.02 if small else 0.05)
	G.say("You told it about %s." % Deeds.text(d), Color.KHAKI)
	for q in Relics.heard(w):
		var b: Dictionary = Relics.words().bands[q.id]
		G.say("%s is stirring. There is a beat in it that you can feel, slower than yours" % b.name if q.nights < Relics.WAKES else "%s is awake: %s" % [b.name, b.awake], HEART)
	if Eleven.give(w, G.hero.h, at): # it has been listening
		G.hero.refresh(w)
		G.ui.map_dirty = true
		G.ui.open_deeds.call_deferred(Eleven.words().title, func(): return Eleven.text(w), func(): return [{"text": Eleven.words().go, "note": "", "block": "", "do": G.ui.close}])
		return
	G.hero.refresh(w)
	var n: int = G.hero.h.watches
	if n % 3 == 0 or w.rng.randf() < 0.3:
		var q := Relics.dream(w, at, w.rng)
		if not q.is_empty():
			G.say("%s Near %s: %s. It is in your journal  [J]" % [Relics.words().leads[q.kind], q.lead.near, q.lead.text], Color.THISTLE)
			G.ui.map_dirty = true
			return
	morning(was)

static func morning(was: String) -> void: # and you do not connect the two
	var w: World = G.world
	var said := Lines.say(w, "morning", {"sleep": was, "season": Country.season(w), "wet": w.logistics.weather() in [1, 3], "kethra": Tale.did(w, "far_stood"), "company": not G.hero.h.retinue.is_empty()})
	if said != "": G.say(said, Color.WHEAT)

static func other(m: Dictionary, herb: bool) -> void: # you lie there half asleep, and hear them tell it something about you
	var w: World = G.world
	var at: Vector2 = w.s.get("fire", Vector2.ZERO)
	G.ui.close()
	if not G.camp_rest(herb): return
	G.hero.h["watched"] = w.s.hour
	var band: Array = Relics.at(w, "mate").filter(func(q): return q.at.name == m.name)
	var last: Array = G.hero.h.get("deeds", [])
	var facts := {"days": m.get("days", 0), "gold": G.hero.h.gold, "honour": G.hero.h.get("honour", 0.0), "dread": G.hero.h.get("dread", 0.0), "hp": m.hp, "band": not band.is_empty(), "nights": band[0].nights if not band.is_empty() else 0,
		"spec": m.get("spec", ""), "grade": Company.grade(m), "season": Country.season(w), "last": last[-1].kind if not last.is_empty() and w.s.hour - last[-1].h < 96.0 else ""}
	m["sat"] = m.get("sat", 0) + 1
	w.s.get_or_add("nights", []).append({"h": w.s.hour, "pos": at, "who": m.name, "what": ""})
	Sleep.stir(w, Sleep.county_at(w, at), 0.03)
	for q in band:
		var before := Relics.state(q)
		q.nights += 1
		if Relics.state(q) != before: G.say("%s, on %s's wrist, is %s" % [Relics.words().bands[q.id].name, m.name, Relics.state(q)], HEART)
	var said := Lines.say(w, "mates", facts, {"name": m.name.split(" ")[0]})
	G.say("Half asleep, you hear it: " + said if said != "" else "%s sits up. You sleep like a stone." % m.name, Color.WHEAT)
	G.hero.refresh(w)
