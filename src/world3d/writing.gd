class_name Writing extends RefCounted
## Pen and paper: written orders for one host. In a camp you put them in the captain's hand and hear what is wrong with them. From a war table they go by rider.
var f: Node3D
var host := {}
var from := Vector2.INF      # where the rider starts, or nowhere if you are standing in front of them
var q := {}
func _init(field: Node3D) -> void: f = field

func start(a: Dictionary, at := Vector2.INF) -> void:
	host = a
	from = at
	q = {}
	_show()
func _show() -> void: G.ui.open_deeds("Written orders" if host.is_empty() else "Orders for the %s" % host.name, words, deeds)
func _put(k: String, v: Variant) -> void:
	q[k] = v
	if k == "stop" and v == "never": q["back"] = Letter.homes(f.world, host, q.sid)[0].id if not Letter.homes(f.world, host, q.sid).is_empty() else host.loc
	_show()
func _host(a: Dictionary) -> void:
	host = a
	_show()

func words() -> String:
	var w: World = f.world
	if host.is_empty(): return "Ink, sand, and a boy who can ride. Who is it for?"
	var who: String = host.commander
	if not q.has("task"): return "%s has %d men, near %s. What are they to do?" % [who, host.men, w.s.setts[host.loc].name]
	if not q.has("sid"): return "\"%s ...\"" % ("Take" if q.task == "take" else "Go to, and hold,")
	if not q.has("stop"): return "\"%s\"\n\nWhen are they to give it up? %s is %s, and may read it a little %s than you mean it." % ["Take %s." % w.s.setts[q.sid].name if q.task == "take" else "Hold %s." % w.s.setts[q.sid].name, who, Comrades.TEMPER[Comrades.temper(host.captain)].is, "sooner" if Comrades.temper(host.captain) in ["careful", "kind"] else "later"] if not Comrades.friend(host) else "When are they to give it up? %s knows your hand, and will do what it says." % who
	if not q.has("back"): return "And where are they to go then?"
	var out := "[color=#e6dcc0]\"%s\"[/color]\n\n" % Letter.text(w, q)
	if from != Vector2.INF:
		var r := Post.risk(w, from, host.pos, host.nation)
		return out + "It is about %d hours for a rider. %s Nobody here can tell you what %s will think of it." % [ceili(Post.ride(w, from, host.pos)), "The road is quiet." if r < 0.1 else "There are soldiers of theirs near that road, and the boy knows it." if r < 0.4 else "\"Through that?\" says the boy.", who]
	var bad := Letter.flaw(w, host, q)
	return out + ("%s reads it twice. \"%s\"" % [who, bad] if bad != "" else "%s reads it, folds it, and puts it inside their coat. \"Clear enough.\"" % who)

func price() -> int:
	if q.task == "hold": return roundi(8.0 * Comrades.price(host) * f.world.diff().petition)
	return int(G.petition_cost(q.sid) * clampf(2.0 - _ratio(q.sid), 0.5, 2.5) * Comrades.price(host))
func _ratio(sid: int) -> float: return host.men / maxf(f.world.defence(sid), 1.0)

func deeds() -> Array:
	var w: World = f.world
	var out := []
	var put := func(text: String, do: Callable, note := "", block := "") -> void: out.append({"text": text, "note": note, "block": block, "do": do})
	if host.is_empty():
		for a in Letter.hosts(w, from).slice(0, 5): put.call("%s, of the %s" % [a.commander, a.name], _host.bind(a), "%d men near %s. %s." % [a.men, w.s.setts[a.loc].name, "A friend of yours" if Comrades.friend(a) else WarTable._big(Comrades.TEMPER[Comrades.temper(a.captain)].is)])
	elif not q.has("task"):
		put.call("Take a place", _put.bind("task", "take"), "", "" if not Letter.places(w, host, "take").is_empty() else "Nothing of theirs is within reach")
		put.call("Hold a place", _put.bind("task", "hold"), "The council will not call them away for eight days.", "" if not Letter.places(w, host, "hold").is_empty() else "Nothing of ours needs it")
	elif not q.has("sid"):
		for t in Letter.places(w, host, q.task): put.call(t.name, _put.bind("sid", t.id), "%d on its walls.%s" % [t.garrison, " Odds %.1f to 1." % _ratio(t.id) if q.task == "take" else " Hostile soldiers near it: %d." % Letter.near(w, t.pos, host.nation)], "No captain would read past the first line" if q.task == "take" and _ratio(t.id) < 0.5 else "")
	elif not q.has("stop"):
		for k in Letter.STOPS: put.call("\"%s\"" % (Letter.STOPS[k].left(1).to_upper() + Letter.STOPS[k].substr(1)) if k != "never" else "Say nothing about giving up", _put.bind("stop", k))
	elif not q.has("back"):
		for t in Letter.homes(w, host, q.sid): put.call(t.name, _put.bind("back", t.id), "On the border." if w.links[t.id].any(func(n): return w.at_war(w.s.setts[n].owner, host.nation)) else "Behind our lines.")
	else:
		var c := price()
		put.call("%s  ·  %d influence" % ["Give it to the rider" if from != Vector2.INF else "\"Those are your orders.\"", c], _seal, "", "You need %d influence" % c if G.hero.h.influence < c else "They already have their orders" if host.state != "idle" or host.has("letter") else "")
		if from != Vector2.INF and q.task == "take":
			var half := ceili(c * 0.5)
			put.call("Send it by the road they watch  ·  %d influence" % half, _feint, "It is meant to be caught. If they believe it, the nearest host of theirs goes to guard %s for eight days. The %s stays where it is." % [w.s.setts[q.sid].name, host.name],
				"You need %d influence" % half if G.hero.h.influence < half else "Nobody of theirs is near that road to catch it" if Post.risk(w, from, host.pos, host.nation) < 0.1 else "")
	if not q.is_empty(): put.call("Begin again", start.bind(host if from == Vector2.INF else {}, from))
	return out

func _feint() -> void: _seal(true)
func _seal(feint := false) -> void:
	G.hero.h.influence -= ceili(price() * 0.5) if feint else price()
	Letter.send(f.world, host, q, from, feint)
	G.did("table", "letter%d" % int(f.world.s.hour))
	G.hero.gain("command", 25.0, f.world)
	Sfx.play("command")
	G.ui.close()
	G.ui.map_dirty = true
	if feint: G.say("The boy knows which road, and when to drop it", Color.KHAKI)
	elif from != Vector2.INF: G.say("The boy has it inside his shirt. You will hear, one way or the other", Color.KHAKI)
