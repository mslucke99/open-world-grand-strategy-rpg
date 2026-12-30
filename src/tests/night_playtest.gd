extends RefCounted
## An evening by the fire: who takes first watch, what you tell it, what the land tells you, the old one who never goes to bed, a rival's cuff, a library and a captain's collar.
var pt: Node
func _init(p: Node) -> void: pt = p

func _press(like: String, nth := 0) -> bool:
	for b in G.ui.panel.find_children("*", "Button", true, false):
		if like in b.text and not b.disabled:
			if nth == 0:
				b.pressed.emit()
				return true
			nth -= 1
	return false
func _words() -> String:
	var out := ""
	for l in G.ui.panel.find_children("*", "RichTextLabel", true, false): out += l.get_parsed_text() + "\n"
	return out
func _evening() -> void: G.pass_time(fposmod(21.0 - fmod(G.world.s.hour, 24.0), 24.0))
func _open_ground() -> void:
	var f: Node3D = G.field
	var t: Dictionary = G.world.nearest_sett(f.flat(f.player.position))
	for i in 24:
		var p: Vector2 = t.pos + Vector2.from_angle(i * TAU / 24.0) * (World.radius(t) + 60.0)
		f.place_player(p)
		await pt.wait(0.3)
		if G.camp_blocker() == "": return

func run() -> void:
	var w: World = G.world
	var h: Dictionary = G.hero.h
	h.gold = 900
	h.influence = 90.0
	Relics.take(w, Relics.rec(w, "band", "fell"))
	Relics.take(w, Relics.rec(w, "band", "dale"))
	h.retinue = [Company.sign_on(w, {"type": "spearman", "name": "Edda Pike"}), Company.sign_on(w, {"type": "archer", "name": "Tam Oakes"})]
	G.hero.refresh(w)
	for k in ["battle", "bury", "bridge", "spare", "marvel"]: G.did_tell(k)
	assert(Relics.pair_worn(w) == "dale+fell" and G.hero.flag("f_execute"))
	# eight nights
	for n in Relics.WAKES:
		_evening()
		await _open_ground()
		await pt.key(KEY_K)
		assert(_press("Rest"), "There is a fire to sit by")
		if n == 0: await pt.shot("night-first-watch")
		assert(_press("I will"))
		if n == 0: await pt.shot("night-tell")
		assert(_press("Tell it about"))
		await pt.wait(0.2)
		assert(not G.ui.panel.visible and h.watches == n + 1)
	assert(Relics.rec(w, "band", "fell").nights == Relics.WAKES and Relics.state(Relics.rec(w, "band", "dale")) == "awake")
	assert(Relics.all(w).any(func(q): return not q.lead.is_empty()), "Sit up long enough and it tells you something")
	assert(h.deeds.filter(func(d): return d.told).size() == 5 and w.s.nights.size() == Relics.WAKES)
	# somebody else sits up, and it is about you
	_evening()
	await _open_ground()
	await pt.key(KEY_K)
	assert(_press("Rest") and _press("Edda Pike"))
	assert(h.retinue[0].sat == 1)
	# lend a band, get it back
	Relics.take(w, Relics.rec(w, "band", "holt"))
	Relics.take(w, Relics.rec(w, "glass", 2 if Relics.rec(w, "glass", 2).at.k != "host" else 5))
	Relics.take(w, Relics.rec(w, "book", "burn"))
	Keepsakes.open()
	await pt.shot("night-keepsakes")
	assert(_press("Lend it to somebody"))
	assert(_press("Edda Pike"))
	assert(Relics.rec(w, "band", "holt").at.k == "mate" and "You feel half of it" in _words())
	assert(_press("Read a chapter"))
	await pt.shot("night-book")
	assert("You never let it go out" in _words() and G.hero.st("dmg_fire") > 0.11)
	assert(_press("Turn over"))
	G.ui.open_map()
	await pt.wait(0.5)
	await pt.shot("night-map")
	G.ui.close()
	# the old one with the light on
	var q: Dictionary = Relics.at(w, "sitter").filter(func(x): return x.kind == "band")[0]
	var ham: Dictionary = w.s.hamlets[q.at.id]
	G.field.place_player(ham.pos + Vector2(6, 0))
	await pt.wait(1.0)
	_evening()
	ham.empty = 0.0
	G.ui.open_hamlet(ham)
	assert(_press("Sit up with"))
	for x in ["other chair", "wood on", "Listen"]:
		if x == "Listen": await pt.shot("night-sitter")
		assert(_press(x))
	assert(_press("Tell it about"))
	assert(_press("Wait for the light") and "go to bed" in _words())
	await pt.shot("night-morning")
	assert(_press("Pick it up") and q.at.k == "hero")
	assert(fmod(w.s.hour, 24.0) < 7.0)
	# a captain, and a library
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == G.nation() and not x.has("glass") and not x.get("patrol", false))[0]
	G.ui.open_camp(a)
	assert(_press("round their neck") and a.has("glass"))
	await pt.shot("night-captain")
	var city: Dictionary = w.s.setts[w.nation(G.nation()).capital]
	var there: Dictionary = Relics.at(w, "shelf", city.id)[0]
	G.ui.open_deeds("The hall", func(): return "", func(): return [])
	Keepsakes.library(G.ui, G.ui.body, city, true)
	await pt.shot("night-library")
	assert(_press("Ask for it back") and there.at.k == "hero")
	G.ui.open_deeds("The hall", func(): return "", func(): return [])
	Keepsakes.library(G.ui, G.ui.body, city, true)
	assert(_press("Give them \"The Pot\"") and Relics.shelf(w, G.nation()).has("burn"))
	# a Freehand with something under the cuff
	var r: Dictionary = Relics.at(w, "rival")[0]
	G.duel_end(w.s.rivals[r.at.id], true)
	assert(r.at.k == "hero")
	# put one down
	var last: Dictionary = Relics.rec(w, "glass", a.glass)
	Relics.take(w, last)
	G.field.place_player(city.pos + Vector2(4, 4))
	await pt.wait(1.0)
	Keepsakes.stop(last)
	await pt.shot("night-lay-it-down")
	assert(_press("Nothing is owing") and Relics.stopped(w) == 1)
	G.ui.open_journal()
	assert("What you have been told" in _words())
	Keepsakes.stones({"name": "The Quarrelling Stones"})
	await pt.shot("night-stones")
	assert(_press("Copy it down"))
	Keepsakes.open()
	assert("who sat where" in _words())
	G.ui.close()
	print("night ok: %d relics are yours" % Relics.mine(w).size())
