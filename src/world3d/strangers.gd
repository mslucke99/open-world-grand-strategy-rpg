class_name Strangers extends RefCounted
## What passes between people who never meet: a box at a shelter where one leaves something and the next one finds it, and pages that
## say where a thing is buried. There is no mark on the map for either.
var f: Node3D
var _dug := {}               # where you have already turned the ground over, until you leave

func _init(field: Node3D) -> void: f = field

static func _yaw(m: Dictionary) -> float:
	var toward: Vector2 = -m.dir.orthogonal() * m.side
	return atan2(toward.x, toward.y)
static func boxed(m: Dictionary, kind: String) -> bool: return kind == "rest" or kind in ["cottage", "tower"] and m.seed % 3 == 0
static func spot(m: Dictionary, kind: String) -> Vector2: # measured from the mark itself
	var q: Vector3 = Basis(Vector3.UP, _yaw(m)) * {"rest": Vector3(1.9, 0, -1.2), "cottage": Vector3(1.9, 0, 1.3), "tower": Vector3(0.6, 0, -1.6)}.get(kind, Vector3.ZERO)
	return Vector2(q.x, q.z)
static func dig_at(m: Dictionary, kind: String) -> Vector2:
	var q: Vector3 = Basis(Vector3.UP, _yaw(m)) * {"circle": Vector3(1.6, 0, 0.9), "tower": Vector3(-0.8, 0, 0.4), "statue": Vector3(0, 0, 2.2), "cottage": Vector3(0, 0, -1.0)}.get(kind, Vector3(0.0, 0, 1.4))
	return Vector2(q.x, q.z)

static func box(b: MB, q: Vector2, yaw: float, foot: Callable) -> void: # a chest under a little roof, with a hand painted on the lid
	var p: Vector3 = foot.call(q)
	var bs := Basis(Vector3.UP, yaw)
	var turn := Vector3(0, yaw, 0)
	var wood := Color(0.45, 0.33, 0.22)
	b.box(p + Vector3.UP * 0.30, Vector3(0.95, 0.46, 0.58), wood, turn).box(p + Vector3.UP * 0.57, Vector3(1.02, 0.10, 0.64), wood.lightened(0.12), turn)
	for x in [-0.34, 0.34]: b.box(p + bs * Vector3(x, 0.32, 0.0), Vector3(0.07, 0.52, 0.62), Color(0.24, 0.24, 0.26), turn)
	for x in [-0.66, 0.66]: b.box(p + bs * Vector3(x, 0.80, -0.30), Vector3(0.10, 1.7, 0.10), wood.darkened(0.2), turn)
	for s in [-1, 1]: b.box(p + bs * Vector3(0, 1.62, -0.10 + s * 0.27), Vector3(1.7, 0.07, 0.66), Color(0.36, 0.30, 0.24), Vector3(s * 0.42, yaw, 0))
	b.box(p + Vector3.UP * 0.63, Vector3(0.20, 0.02, 0.22), Color(0.90, 0.84, 0.68), turn)
	for i in 4: b.box(p + bs * Vector3(-0.075 + i * 0.05, 0.63, 0.17), Vector3(0.032, 0.02, 0.15), Color(0.90, 0.84, 0.68), turn)

func spots() -> Array:
	var out := []
	var here: Vector2 = f.flat(f.player.position)
	var pages: Array = G.hero.h.get("pages", [])
	for m in f.landmarks.marks:
		if m.node == null or m.pos.distance_squared_to(here) > 400.0: continue
		var kind: String = f.landmarks.kind_of(m)
		if boxed(m, kind): out.append({"pos": f.at(m.pos + spot(m, kind)), "r": 2.6, "label": "Open the strangers' box", "do": open_box.bind(m)})
		if not pages.is_empty() and OldPages.THINGS.has(kind) and not _dug.has(m.seed): out.append({"pos": f.at(m.pos + dig_at(m, kind)), "r": 5.0, "label": "Dig here (1 hour)", "do": dig.bind(m)})
	return out

# ---------------------------------------------------------------- the box
func open_box(m: Dictionary) -> void:
	G.ui.open_deeds("The strangers' box", _box_words.bind(m), _box_deeds.bind(m))
func _box_words(m: Dictionary) -> String:
	var q := OldPages.box(f.world, m.seed)
	var rule := "There is a hand painted on the lid. The custom is older than the road: take what you need, leave what you can, and do not wait to see who comes."
	match q.kind:
		"nothing": return rule + "\n\n" + ("What you left is still there, folded into a cloth." if f.world.s.get("boxes", {}).get(m.seed, {}).has("gave") else "It is empty, and has been swept.")
		"thanks": return rule + "\n\nWhat you left is gone. There is a note: " + OldPages.THANKS[q.gift][q.h % 2]
	return rule + "\n\n" + {"herbs": "Two bundles of dried herbs, tied with somebody's hair ribbon.", "coins": "A few coins in a mitten.", "grain": "Half a sack of grain.", "potion": "A stoppered bottle, still good.",
		"news": "A letter that was never sent. The first half is about a cow.", "page": "A page folded very small, in a hand that did not want to be read."}[q.kind]

func _box_deeds(m: Dictionary) -> Array:
	var out := []
	var h: Dictionary = G.hero.h
	var put := func(text: String, what: Callable, block := "", note := "") -> void: out.append({"text": text, "do": what, "block": block, "note": note})
	var q := OldPages.box(f.world, m.seed)
	if q.kind != "nothing": put.call("Take it" if q.kind != "news" else "Read it", _take.bind(m, q), "You have three pages already, and no idea about any of them" if q.kind == "page" and h.get("pages", []).size() >= OldPages.MOST else "")
	if not f.world.s.get("boxes", {}).get(m.seed, {}).has("gave"):
		put.call("Leave 20 gold", _give.bind(m, "gold"), "You have not got it" if h.gold < 20 else "", "Somebody will find it. You will not know who.")
		put.call("Leave 20 grain", _give.bind(m, "grain"), "You carry no grain" if h.get("grain", 0) < 20 else "")
		put.call("Leave a bundle of herbs", _give.bind(m, "herbs"), "You have none" if h.herbs < 1 else "")
	return out

func _give(m: Dictionary, what: String) -> void:
	var h: Dictionary = G.hero.h
	match what:
		"gold": if not G.pay(20): return
		"grain": h.grain -= 20
		"herbs": h.herbs -= 1
	var q := OldPages.own(f.world, m.seed)
	q["gave"] = f.world.s.hour
	q["gift"] = what
	h["honour"] = h.get("honour", 0.0) + 1.0
	G.say("You put it in and close the lid, and feel slightly watched", Color.WHEAT)

func _take(m: Dictionary, q: Dictionary) -> void:
	var w: World = f.world
	var h: Dictionary = G.hero.h
	var mine := OldPages.own(w, m.seed)
	mine["taken"] = int(w.s.hour / OldPages.REFILL)
	match q.kind:
		"herbs":
			h.herbs += 2
			G.say("+2 herbs", Color.LIGHT_GREEN)
		"coins": G.say("+%d gold" % G.earn(8.0 + q.h % 18, false), Color.GOLD)
		"grain":
			h["grain"] = h.get("grain", 0) + 20
			G.say("+20 grain", Color.LIGHT_GREEN)
		"potion":
			h.potions.health += 1
			G.say("+1 health potion", Color.LIGHT_GREEN)
		"news": _letter(q.h)
		"page": give_page(m.pos, q.h)
		"thanks":
			mine.erase("gave")
			mine.erase("gift")
			h["honour"] = h.get("honour", 0.0) + 2.0
			var near: Array = w.s.get("hamlets", []).filter(func(x): return x.empty <= 0.0)
			near.sort_custom(func(a, b): return a.pos.distance_squared_to(m.pos) < b.pos.distance_squared_to(m.pos))
			if not near.is_empty() and Hamlets.like(w, near[0], 8.0): G.hero.refresh(w)
			if h.get("pages", []).size() < OldPages.MOST and q.h % 5 < 2: give_page(m.pos, q.h)
			elif q.h % 5 == 2:
				var it := DB.make_item(G.rng, DB.SKILL_NAMES.keys()[q.h % DB.SKILL_NAMES.size()], clampi(1 + h.level / 9, 0, 5), "charm", 2)
				h.bag.append(it)
				G.say("With the note: %s" % it.name, DB.RARITY_COLORS[it.rarity])
			else: G.say("They talk about the box in %s. +%d influence" % [near[0].name if not near.is_empty() else "the next village", G.gain_influence(3.0)], Color.LIGHT_GREEN)
	G.ui.refresh()

func _letter(h: int) -> void: # the second half is about the war
	var w: World = f.world
	var hosts: Array = w.s.armies.filter(func(a): return a.nation != G.nation() and not a.known and w.at_war(a.nation, G.nation()))
	if hosts.is_empty(): return G.say("The second half is about the cow as well", Color.WHEAT)
	var a: Dictionary = hosts[h % hosts.size()]
	a.known = true
	G.ui.map_dirty = true
	G.say("The second half says where the %s %s was camped, and that the food is bad. It is on your map now." % [w.nation(a.nation).adj, a.name], Color.KHAKI)

# ---------------------------------------------------------------- pages
func give_page(near: Vector2, seed_: int) -> bool:
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.world.s.seed, seed_, "page"])
	var mine: Array = G.hero.h.get_or_add("pages", [])
	var done: Array = f.world.s.get("dug", [])
	var m := OldPages.choose(f.world, f.landmarks.marks, f.landmarks.kind_of, near, r, done + mine.map(func(q): return q.seed))
	if m.is_empty(): return false
	var q := OldPages.describe(f.world, m, f.landmarks.kind_of(m), r)
	q.merge({"seed": m.seed, "kind": f.landmarks.kind_of(m), "tier": r.randi_range(0, 2), "wrong": 0})
	mine.append(q)
	G.say("An old page. Read it in your journal  [J]", Color.KHAKI)
	return true

func remember() -> void: # a page keeps its word, whatever has been built since
	for q in G.hero.h.get("pages", []): for m in f.landmarks.marks: if m.seed == q.seed: m["kind"] = q.kind

func dig(m: Dictionary) -> void:
	_dug[m.seed] = true
	G.pass_time(1.0)
	var pages: Array = G.hero.h.get("pages", [])
	var hit := pages.filter(func(q): return q.seed == m.seed)
	if hit.is_empty():
		for q in pages: q.wrong += 1
		G.say(["Roots, stones, and one very old boot", "Somebody has dug here before you, and was no luckier", "A horseshoe. You decide that it is lucky", "Nothing. A crow has watched the whole thing"][m.seed % 4], Color.GRAY)
		return
	var q: Dictionary = hit[0]
	pages.erase(q)
	f.world.s.get_or_add("dug", []).append(m.seed)
	var h: Dictionary = G.hero.h
	var theme: String = f.world.s.setts[q.from].theme
	var it := DB.make_item(G.rng, theme, clampi(q.tier + h.level / 8 + 1, 0, 5), "", 3 if G.rng.randf() < 0.3 + 0.1 * q.tier else 2)
	h.bag.append(it)
	Sfx.play("coin")
	G.say("%s! +%d gold" % [OldPages.HOARDS[m.seed % OldPages.HOARDS.size()].capitalize().substr(0, 1) + OldPages.HOARDS[m.seed % OldPages.HOARDS.size()].substr(1), G.earn(45.0 + 40.0 * q.tier + 6.0 * h.level)], Color.GOLD)
	G.say("And with it: %s" % it.name, DB.RARITY_COLORS[it.rarity])
	G.gain_influence(3.0)
	G.did("site")
	if m.seed % 100 < 30 and pages.size() < OldPages.MOST and give_page(m.pos, m.seed): G.say("At the bottom there is another page, in the same hand", Color.KHAKI)
	elif m.seed % 100 > 62: # you were not the only one who could read
		for i in 3 + int(h.level > 12):
			var a := i * 0.7 + float(m.seed % 6)
			var u: Actor = f.spawn("bandit" if i % 3 else "bandit_archer", Actor.MONSTER, f.at(m.pos + Vector2.from_angle(a) * 17.0), f.foe_power())
			u.aggro = 60.0
		G.say("\"Thank you for the digging,\" says somebody behind you", Color.SALMON)

static func panel(v: Node, ui: Node) -> void: # in the journal
	var pages: Array = G.hero.h.get("pages", [])
	if pages.is_empty(): return
	ui.head("Old pages", v)
	ui.text("Nothing here is on your map. Follow the words, and dig where they say.", v, 13)
	for q in pages.duplicate():
		ui.text("[color=#d8c9a3][i]%s[/i][/color]" % q.text, v)
		ui.button("Throw it away", func(): pages.erase(q), v)
