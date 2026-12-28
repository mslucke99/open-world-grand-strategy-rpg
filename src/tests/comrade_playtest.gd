extends RefCounted
## A captain of ours, met at their camp: supper, a favour, and what is left when they die.
var p: Node
func _init(test: Node) -> void: p = test
func play(seed_: int) -> void:
	G.new_game(seed_, 0, 1, "knight", "Test")
	p.prepare("knight", 14, 4)
	var f := G.field
	var w: World = f.world
	var a: Dictionary = w.s.armies.filter(func(x): return x.nation == G.nation() and x.state == "idle" and not x.get("patrol", false) and Comrades.temper(x.captain) != "kind")[0]
	a.rest = 90.0
	w.s.hour = floorf(w.s.hour / 24.0) * 24.0 + 18.5
	f.place_player(a.pos + Vector2(0, 6))
	await p.wait(1.5)
	var s: Dictionary = f.interact_spot()
	print(s.get("label", "nobody to speak to"))
	G.ui.open_camp(a)
	await p.wait(0.3)
	await p.shot("comrade-camp")
	Comrades.gain(a.captain, 10.0)
	assert(_press("Sit down to supper"), "no supper")
	await p.wait(0.3)
	var q := Comrades.wish(w, a)
	print(q.text, "  ", q.says)
	assert(_press(q.text), "no favour")
	assert(G.hero.h.contracts.any(func(c): return c.get("cap", "") == a.captain.name))
	await p.wait(0.3)
	await p.shot("comrade-friend")
	G.ui.close()
	var was := Comrades.trust(a.captain)
	var c: Dictionary = G.hero.h.contracts.filter(func(x): return x.has("cap"))[0]
	if c.type == "courier": G.progress("courier", c.sid)
	else: G.finish(c, "Done.")
	assert(Comrades.trust(a.captain) > was + 15.0, "they never heard of it")
	var name_: String = a.captain.name
	for i in 40:
		if a.captain.name != name_: break
		w.s.hour += 1.0
		Comrades.broken(w, a, ", in the field")
	await p.wait(0.2)
	assert(G.hero.h.contracts.any(func(x): return x.has("last")), "nothing to take home")
	G.ui.open_journal()
	await p.wait(0.3)
	await p.shot("comrade-journal")
	G.ui.close()

func _press(like: String) -> bool: return _find(G.ui, like)
func _find(n: Node, like: String) -> bool:
	if n is Button and like in n.text and not n.disabled and n.is_visible_in_tree():
		n.pressed.emit()
		return true
	for x in n.get_children(): if _find(x, like): return true
	return false
