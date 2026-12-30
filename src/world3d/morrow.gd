class_name Morrow extends RefCounted
## The morning after a battle you were in. Mist, crows, somebody with a list. You have until noon, and time for three things out of about seven. What you leave undone is done by others, or it is not.
## world.s.morrow = {pos, from, until, did, a, dead, names, foe, foe_a, host, captain, prisoners}
const TIME := 3
const LEAST := 45.0          # so many dead that there is a morning after
const DO := {
	"rows": {"at": Vector2(0, 0), "label": "Walk along the rows"},
	"surgeon": {"at": Vector2(17, -9), "label": "Look into the surgeon's tent"},
	"prisoners": {"at": Vector2(-19, 9), "label": "Go over to the prisoners"},
	"burial": {"at": Vector2(4, 31), "label": "Go to the edge of the field"},
	"letters": {"at": Vector2(12, 13), "label": "Stop at the writing board"},
	"tent": {"at": Vector2(26, 6), "label": "See what the shouting is"},
	"dog": {"at": Vector2(-8, -11), "label": "Watch the dog"}}
var f: Node3D
var node: Node3D
var folk := {}
var _t := 0.0
var _dog: Node3D

func _init(field: Node3D) -> void: f = field
static func rec(w: World) -> Dictionary: return w.s.get("morrow", {})

## Called when it is over. `mine` and `theirs` are the hosts on your side and the other.
static func after(w: World, b: Dictionary, mine: Array, theirs: Array, won: bool, nat: int, foe: int) -> void:
	var dead: float = (b.atk0 - b.atk_men + b.def0 - b.def_men) * Graves.FELL
	if dead < LEAST: return
	var worst := {}
	for id in mine: for c in w.army(id).get("companies", []): if c.at != Companies.NONE and c.h == w.s.hour and (worst.is_empty() or c.fell > worst.fell): worst = c
	var them := {}
	for id in theirs: for c in w.army(id).get("companies", []): if c.at != Companies.NONE and c.h == w.s.hour and (them.is_empty() or c.fell > them.fell): them = c
	if worst.is_empty() or worst.fell < 2.0: return
	var day := floorf((w.s.hour + 19.0) / 24.0) * 24.0 # the next five in the morning
	w.s["morrow"] = {"pos": b.pos, "from": day + 5.0, "until": day + 12.0, "did": [], "a": worst.at, "dead": roundi(worst.fell), "foe": foe, "foe_a": them.get("at", Companies.NONE), "nat": nat, "host": mine[0] if not mine.is_empty() else -1,
		"won": won, "prisoners": b.get("quarter", 0) > 0 or won, "told": false}

func _open() -> bool:
	var q := rec(f.world)
	return not q.is_empty() and f.world.s.hour >= q.from and f.world.s.hour < q.until and q.did.size() < TIME
func mist() -> float:
	if not _open(): return 0.0
	var q := rec(f.world)
	return 0.016 * (1.0 - smoothstep(60.0, 240.0, f.flat(f.player.position).distance_to(q.pos))) * (1.0 - smoothstep(q.from + 1.5, q.from + 4.5, f.world.s.hour))

func tick(dt: float) -> void:
	if is_instance_valid(_dog) and _open(): _sniff(dt)
	_t -= dt
	if _t > 0.0: return
	_t = 0.6
	var q := rec(f.world)
	if q.is_empty(): return
	var near: bool = f.dungeon == null and f.live == null and f.flat(f.player.position).distance_to(q.pos) < 190.0
	if _open() and near and not is_instance_valid(node): _build(q)
	elif is_instance_valid(node) and not near: clear()
	elif is_instance_valid(node) and not _open() and f.talk.quiet():
		if not q.told:
			q.told = true
			f.talk.aside("The drum goes. Everybody forms up, as if it had been nothing at all.")
			f.sound("command", f.at(q.pos))
		clear()
	if f.world.s.hour >= q.until + 1.0: _left_undone(q)

func _left_undone(q: Dictionary) -> void: # somebody else did it, or nobody did
	for g in f.world.s.get("graves", []): if g.pos.distance_to(q.pos) < 170.0 and "burial" in q.did: g.left = minf(g.left, g.n * 0.1)
	f.world.s.erase("morrow")
	clear()

func clear() -> void:
	for k in folk: for u in folk[k]: if is_instance_valid(u) and not u.dead: f.remove(u)
	folk = {}
	if is_instance_valid(node): node.queue_free()
	node = null

func at_(q: Dictionary, k: String) -> Vector2: return q.pos + DO[k].at.rotated(posmod(hash([q.from]), 628) / 100.0)
func _who(k: String, n: int, looks: Array, nat: int, title: String, hands := "") -> void:
	var p := at_(rec(f.world), k)
	folk[k] = []
	for i in n:
		var u: Actor = f.spawn("militia", nat if nat >= 0 else -1, f.at(p + Vector2.from_angle(i * 2.1 + 0.4) * (0.9 + i * 0.28)))
		Cast.dress(u, looks[i % looks.size()])
		u.calm = true
		u.post = u.position
		u.title = title if i == 0 else ""
		u.hands = hands
		u.rotation.y = i * 1.9
		folk[k].append(u)

func _build(q: Dictionary) -> void:
	clear()
	var w: World = f.world
	node = Node3D.new()
	f.outdoors.add_child(node)
	var o: Vector3 = f.at(q.pos)
	node.position = o
	var b := MB.new()
	var turn: float = posmod(hash([q.from]), 628) / 100.0
	var put := func(p: Vector2) -> Vector3: return f.at(p) - o
	for i in clampi(q.dead, 9, 34): # under blankets, in rows
		var p: Vector2 = q.pos + Vector2((i % 9 - 4) * 1.25, 2.4 + (i / 9) * 2.7).rotated(turn)
		var c: Color = [Color("#7a7264"), Color("#6b6456"), Color("#857a66")][i % 3]
		var along := func(z: float, h: float) -> Vector3: return put.call(p + Vector2(0, z).rotated(turn)) + Vector3.UP * h
		Models._rod(b, along.call(-0.42, 0.13), along.call(0.86, 0.09), 0.25, 0.15, c, 7)
		Models._rod(b, along.call(-0.78, 0.13), along.call(-0.40, 0.14), 0.13, 0.25, c.lightened(0.05), 7)
		b.ball(along.call(-0.88, 0.13), 0.14, c.lightened(0.08), 0.0, 7)
		for s in [-1, 1]: b.box(along.call(0.94, 0.12) + Basis(Vector3.UP, -turn) * Vector3(s * 0.08, 0, 0), Vector3(0.1, 0.2, 0.12), Color("#4b3a2a"), Vector3(0, -turn, 0))
		b.box(along.call(0.0, 0.015), Vector3(0.72, 0.03, 2.05), c.darkened(0.28), Vector3(0, -turn, 0))
	for k in ["surgeon", "tent"]:
		if k in q.did: continue
		var c: Vector3 = put.call(at_(q, k) + Vector2(0, -2.6).rotated(turn))
		var col: Color = Color("#d9cfb8") if k == "surgeon" else w.nation(q.nat).color.lerp(Color("#cfc3a4"), 0.45)
		for s in [-1, 1]: b.box(c + Vector3(0, 1.25, 0) + Basis(Vector3.UP, -turn) * Vector3(s * 1.05, 0, 0), Vector3(0.05, 3.1, 3.6), col, Vector3(0, -turn, s * 0.72))
		b.cyl(c + Basis(Vector3.UP, -turn) * Vector3(0, 0, 1.8), 0.05, 0.04, 2.6, Dressing.WOOD, 5)
	if not "letters" in q.did:
		var c: Vector3 = put.call(at_(q, "letters") + Vector2(0, -1.1).rotated(turn))
		for s in [-1, 1]: Dressing.barrel(b, c + Basis(Vector3.UP, -turn) * Vector3(s * 0.65, 0, 0), 0.72)
		b.box(c + Vector3.UP * 0.78, Vector3(1.9, 0.06, 0.6), Dressing.WOOD.lightened(0.1), Vector3(0, -turn, 0))
		for i in 5: b.box(c + Vector3.UP * (0.82 + i * 0.008) + Vector3(i * 0.02, 0, 0), Vector3(0.24, 0.008, 0.32), Color("#efe6cf"), Vector3(0, -turn + i * 0.1, 0))
	node.add_child(b.node())
	var plain := func(a: Color, x: int) -> Array: return range(x).map(func(i): return {"age": 19 + i * 9 % 33, "coat": a.lerp(Color("#6d6152"), 0.2 * (i % 3)).to_html(), "trim": "#4f4537", "cut": ["short", "beard", "bald", "braid"][i % 4], "hair": i % 4, "skin": (i * 3) % 4})
	var ours: Color = w.nation(q.nat).color.darkened(0.25)
	var theirs: Color = w.nation(q.foe).color.darkened(0.25)
	if not "rows" in q.did: _who("rows", 1, [{"age": 52, "coat": "#4a4640", "trim": "#8a7b5c", "cut": "bald", "hat": "cap"}], q.nat, "The clerk", "write")
	if not "surgeon" in q.did: _who("surgeon", 2, [{"as": "f", "age": 47, "coat": "#8a4038", "trim": "#d9cfb8", "cut": "scarf"}, {"age": 23, "coat": "#6d6152", "trim": "#4f4537", "cut": "short"}], q.nat, "The surgeon", "")
	if q.prisoners and not "prisoners" in q.did:
		_who("prisoners", 6, [plain.call(ours, 1)[0]] + plain.call(theirs, 5), q.nat, "The guard", "")
		for u in folk.prisoners.slice(1): u.hands = "sit"
	if not "burial" in q.did: _who("burial", 5, plain.call(theirs, 5), q.foe, "Somebody with a spade", "lean")
	if not "letters" in q.did: _who("letters", 1, [{"age": 15, "coat": "#6b5a72", "trim": "#c9b68a", "cut": "short", "tall": 0.88}], q.nat, "The clerk's boy", "write")
	if not "tent" in q.did and q.host >= 0: _who("tent", 2, [{"age": 49, "coat": w.nation(q.nat).color.to_html(), "trim": "#d3b45c", "cut": "beard", "wide": 1.1}, {"as": "f", "age": 41, "coat": "#5a5f4a", "trim": "#c9b68a", "cut": "braid"}], q.nat, w.army(q.host).get("commander", "The captain"), "hips")
	if not "dog" in q.did and not G.hero.h.has("dog"):
		_dog = MeshInstance3D.new()
		_dog.mesh = Critters.mesh("dog", posmod(hash([q.from, "dog"]), 3))
		node.add_child(_dog)
		_dog.position = put.call(at_(q, "dog"))

var _nose := 0.0
func _sniff(dt: float) -> void: # each one for the same length of time
	var q := rec(f.world)
	_nose += dt
	var i := int(_nose / 4.0) % clampi(q.dead, 9, 34)
	var turn: float = posmod(hash([q.from]), 628) / 100.0
	var to: Vector3 = f.at(q.pos + Vector2((i % 9 - 4) * 1.25, 1.1 + (i / 9) * 2.7).rotated(turn)) - node.position
	var way := (to - _dog.position).slide(Vector3.UP)
	if way.length() > 0.15:
		_dog.position += way.normalized() * minf(dt * 1.5, way.length())
		_dog.position.y = f.at(f.flat(_dog.position + node.position)).y - node.position.y
		_dog.rotation.y = lerp_angle(_dog.rotation.y, atan2(-way.x, -way.z), dt * 5.0)

func spots() -> Array:
	if not is_instance_valid(node) or not _open() or f.talk.on() or f.player.mounted: return []
	var q := rec(f.world)
	var out := []
	for k in DO:
		if k in q.did or k != "dog" and not folk.has(k) or k == "dog" and not is_instance_valid(_dog): continue
		var p: Vector3 = f.at(at_(q, k)) if k != "dog" else _dog.global_position
		if p.distance_squared_to(f.player.position) < 17.0: out.append({"pos": p, "r": 4.1, "label": DO[k].label, "do": begin.bind(k)})
	return out

func begin(k: String) -> void:
	var w: World = f.world
	var q := rec(w)
	var roll: Array = Companies.fallen(w, q.a, 12)
	while roll.size() < 3: roll.append(Companies.person(w, q.a, roll.size()))
	var foes := Companies.fallen(w, q.foe_a, 2) if q.foe_a != Companies.NONE else []
	var i: int = q.did.size() * 3 % maxi(roll.size() - 2, 1)
	var names := {"a": Companies.name_of(w, q.a), "dead_a": Companies.count(q.dead, true), "n1_home": roll[i].from, "foe_a": Companies.name_of(w, q.foe_a) if q.foe_a != Companies.NONE else "nowhere near here", "foe_n1": foes[0].name if not foes.is_empty() else "Him too", "captain": w.army(q.host).get("commander", "The captain") if q.host >= 0 else "The captain"}
	for j in 3: names["n%d" % (j + 1)] = "%s, %s, %s" % [roll[i + j].name, Companies.count(roll[i + j].age), roll[i + j].trade] if k == "rows" else roll[i + j].name
	var who := {}
	match k:
		"rows": who = {"clerk": folk.rows[0]}
		"surgeon": who = {"surgeon": folk.surgeon[0]}
		"prisoners": who = {"guard": folk.prisoners[0], "one": folk.prisoners[1]}
		"burial": who = {"spade": folk.burial[0]}
		"letters": who = {"clerk": folk.letters[0]}
		"tent": who = {"captain": folk.tent[0], "other": folk.tent[1]}
	var host := w.army(q.host) if q.host >= 0 else {}
	var c := Companies.of(host, q.a)
	var foe := {"a": q.a, "foe": q.foe_a, "nat": q.foe}
	var acts := {
		"done": func(): _did(k),
		"some": func(): q.did.append(k),
		"herbs": func(): G.hero.h.herbs -= 2,
		"home": func(): Turns.note(w, "prisoners", "home", foe),
		"fed": func(): Turns.note(w, "prisoners", "fed", foe),
		"dug": func(): Turns.note(w, "prisoners", "dug", foe),
		"in": func(): Turns.note(w, "burial", "in", foe),
		"praise": func(): if not c.is_empty(): c["praised"] = w.s.hour,
		"flatter": func(): if not host.is_empty(): Comrades.gain(host.captain, 5.0),
		"bread": func(): G.hero.h["grain"] = G.hero.h.get("grain", 0) + 10,
		"dog": func(): Dog.take(w, G.hero.h, q.a),
		"note": func(): Turns.note(w, "dog", "note", foe)}
	for x in ["alone", "afraid", "quick", "talk"]: acts["w_" + x] = func(): Turns.note(w, "letter", x, foe)
	f.talk.begin("morrow_" + k, Content.file("scenes/morrow_" + k), who, f.at(at_(q, k)) if k != "dog" else _dog.global_position, acts, Callable(), {"names": names, "facts": {"herbs": G.hero.h.get("herbs", 0)}})
	if k == "dog": f.talk.point = _dog.global_position

func _did(k: String) -> void:
	var w: World = f.world
	var q := rec(w)
	if k in q.did: return
	q.did.append(k)
	var host := w.army(q.host) if q.host >= 0 else {}
	match k:
		"rows": G.hero.h["names"] = G.hero.h.get("names", 0) + 3 # for the stone
		"surgeon":
			if not host.is_empty():
				host.men = minf(host.men + q.dead * 0.6, World.ARMY_MAX)
				Companies.settle(w, host)
			G.hero.gain("faith", 12.0, w)
		"burial": for g in w.s.get("graves", []): if g.pos.distance_to(q.pos) < 170.0: g.left *= 0.3
	for u in folk.get(k, []): if is_instance_valid(u) and k in ["burial", "prisoners"]: u.hands = "hammer" if k == "burial" else ""
	var left: int = TIME - q.did.size()
	if left > 0: G.say("There is time for %s before noon." % ("two more things" if left == 2 else "one more thing"), Color.KHAKI)
	G.save_soon()
