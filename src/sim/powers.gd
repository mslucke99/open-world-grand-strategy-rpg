class_name Powers extends RefCounted
## Whoever can change what happens to a realm, and does not own one: ferries, brewers, a burial club, people underneath. Each is an entry in content/powers.json, with
## somebody who speaks for it. This is the one record for all of them. Guilds, lanes and orders keep their own trades, and `known` reads them for the same page.
## world.s.powers = {id: {seat, stage, task, like, next, given}}, where stage is quiet, asked, paid (and not thanked yet), done or late.
## world.s.moves = {id: {stage, sid, h}}: moods that may become something.
const AWAY := 2600.0         # half of them are looked for this close to where the story begins
const SULK := 12.0           # days before somebody that you let down will ask again

static var _by := {}
static func all() -> Array: return Content.file("powers").powers
static func entry(id: String) -> Dictionary:
	if _by.is_empty(): for q in all(): _by[q.id] = q
	return _by.get(id, {})
static func of_face(who: String) -> Dictionary:
	for q in all(): if q.face.id == who: return q
	return {}
static func faces() -> Array: return all().map(func(q): return q.face.id)
static func rec(w: World, id: String) -> Dictionary: return settle(w).get(id, {})

# ---------------------------------------------------------------- where in the country they are
static func settle(w: World) -> Dictionary:
	if w.s.has("powers"): return w.s.powers
	var out := {}
	w.s["powers"] = out
	if Shore.here(w): return out
	var used := {}
	var mid: Vector2 = w.s.setts[People.stage(w).fair].pos if People.stage(w).has("fair") else w.s.setts[0].pos
	for i in all().size():
		var q: Dictionary = all()[i]
		var sid := _seat(w, String(q.seat).rstrip("23"), used, mid if i % 2 == 0 else Vector2.INF, hash([w.s.seed, q.id]))
		if sid < 0: continue # there is no such place in this country
		used[sid] = true
		out[q.id] = {"seat": sid, "stage": "quiet", "like": 0.0, "next": w.s.hour + 24.0 * (3 + absi(hash([w.s.seed, q.id, "first"])) % 12)}
	return out
static func seat(w: World, id: String) -> int: return rec(w, id).get("seat", -1)
static func _seat(w: World, kind: String, used: Dictionary, near: Vector2, dice: int) -> int:
	if kind == "wall" and People.stage(w).has("wall"): return People.stage(w).wall
	var some: Array = w.s.setts.filter(func(t): return not used.has(t.id) and _suits(w, t, kind))
	if some.is_empty(): return -1
	if near != Vector2.INF:
		var close := some.filter(func(t): return t.pos.distance_to(near) < w.far(AWAY))
		if not close.is_empty(): some = close
	if kind == "high":
		some.sort_custom(func(a, b): return w.land.raw(a.pos.x, a.pos.y) > w.land.raw(b.pos.x, b.pos.y))
		return some[0].id
	if kind == "cave":
		var holes: Array = w.s.pois.filter(func(p): return p.kind == "cave")
		if holes.is_empty(): return -1
		var far := func(t: Dictionary) -> float: return holes.reduce(func(m, p): return minf(m, p.pos.distance_to(t.pos)), INF)
		return some.reduce(func(a, b): return b if far.call(b) < far.call(a) else a).id
	return some[absi(dice) % some.size()].id
static func _suits(w: World, t: Dictionary, kind: String) -> bool:
	match kind:
		"bridge": return t.type > 0 and not People.crossing(w, t).is_empty()
		"city": return t.type == 2
		"free": return t.type == 2 and w.s.nations.all(func(n): return n.capital != t.id)
		"market", "wall": return t.type == 1
		"coast": return Crowns.coastal(w, t.id)
		"water": return t.type == 0 and (Crowns.coastal(w, t.id) or not w.land.river_at(t.pos, 160.0).is_empty())
	return t.type == 0

# ---------------------------------------------------------------- somebody to talk to, made out of the entry
static var _files := {}
static func face_file(who: String) -> Dictionary:
	if _files.has(who): return _files[who]
	var q := of_face(who)
	if q.is_empty(): return {}
	var f: Dictionary = q.face.duplicate(true)
	var say := func(list: Array) -> Array: return list.map(func(s): return ["*", s.substr(1)] if s.begins_with("*") and s.count("*") % 2 == 1 else [who, s])
	var x: Dictionary = q.task
	var at_once: bool = x.kind in ["gold", "grain", "word"]
	var yes := {"say": x.yes, "to": "yes", "do": "power_take", "aloud": x.kind in ["letter", "deed", "visit", "word"]}
	if x.kind in ["gold", "grain"]: yes["if"] = {x.kind: [">", x.n - 1]}
	f.merge({"home": {"power": q.id}, "needs": "a place for %s" % q.name, "waits": {"who": "nobody", "is": "nobody"}, "works_on": true, "years": [],
		"day": q.day.map(func(d): return {"from": d[0], "to": d[1], "at": d[2], "hands": d[3]}), "again": q.again, "bye": q.bye, "off": q.off,
		"hello": [{"id": q.id + "_first", "if": {"met": 0.0}, "then": say.call(q.first)},
			{"id": q.id + "_paid", "if": {"power": "paid", "met": [">", 0]}, "then": [{"act": "power_thanks"}] + say.call(x.thanks)}],
		"talk": [{"id": "who", "ask": q.who.ask, "then": say.call(q.who.then)},
			{"id": "task", "ask": x.ask, "if": {"power": "quiet"}, "again": true, "then": say.call(x.then) + [{"to": "offer"}]},
			{"id": "gift", "ask": q.gift.ask, "if": {"power": ["paid", "done"], "power_rests": false}, "again": true, "then": say.call(q.gift.then) + [{"act": "power_gift"}]},
			{"id": "know", "ask": q.know.ask, "if": {"power": ["paid", "done"]}, "then": say.call(q.know.then)}],
		"beats": {"offer": [{"choose": [yes, {"say": x.no, "to": "ask"}], "secs": 24, "silent": "ask"}], "yes": (say.call(x.thanks) if at_once else []) + [{"to": "ask"}]}})
	if x.late != "": f.hello.append({"id": q.id + "_late", "if": {"power": "late", "met": [">", 0]}, "then": say.call([x.late])})
	if q.gift.has("cost"): f.talk[2]["if"]["gold"] = [">", q.gift.cost - 1]
	_files[who] = f
	return f
static func facts(w: World, who: String) -> Dictionary:
	var q := of_face(who)
	if q.is_empty(): return {}
	var r := rec(w, q.id)
	return {"power": r.get("stage", "quiet"), "power_rests": w.s.hour < r.get("given", -INF) + q.gift.every * 24.0}
static func names(w: World, id: String) -> Dictionary: # what its lines may call things
	var r := rec(w, id)
	if r.is_empty(): return {}
	var t: Dictionary = w.s.setts[r.seat]
	return {"home": t.name, "to": w.s.setts[r.get("to", _to(w, id))].name}

# ---------------------------------------------------------------- what they ask, and what they think of you after it
static func _to(w: World, id: String) -> int: # somewhere that is a day's ride off, and always the same place
	var r := rec(w, id)
	if r.has("to"): return r.to
	var here: Vector2 = w.s.setts[r.seat].pos
	var some: Array = w.s.setts.filter(func(t): return t.id != r.seat and (t.type > 0 or id == "ferries") and t.pos.distance_to(here) > w.far(500.0))
	some.sort_custom(func(a, b): return a.pos.distance_squared_to(here) < b.pos.distance_squared_to(here))
	r["to"] = some[absi(hash([w.s.seed, id, "to"])) % mini(5, some.size())].id if not some.is_empty() else r.seat
	return r.to
static func take(w: World, id: String) -> Dictionary: # you said yes. What it costs you there and then: {gold, grain}
	var x: Dictionary = entry(id).task
	var r := rec(w, id)
	if x.kind in ["gold", "grain", "word"]:
		_done(w, id)
		r.stage = "done"
		return {x.kind: int(x.n)} if x.kind != "word" else {}
	r.stage = "asked"
	r["task"] = {"n": 0, "until": w.s.hour + x.days * 24.0}
	if x.kind == "letter": r.task["pos"] = w.s.setts[_to(w, id)].pos
	if x.kind == "visit":
		var here: Vector2 = w.s.setts[r.seat].pos
		var some: Array = w.s.pois.filter(func(p): return p.kind == x.poi)
		if some.is_empty(): some = w.s.pois
		r.task["pos"] = some.reduce(func(a, b): return b if b.pos.distance_to(here) < a.pos.distance_to(here) else a).pos
	return {}
static func what(w: World, id: String) -> String: return String(entry(id).task.what).format(names(w, id))
static func open(w: World) -> Array: return settle(w).keys().filter(func(id): return w.s.powers[id].stage == "asked")
static func heard(w: World, kind: String) -> Array: # you have done something, and it may have been what somebody asked for
	var out := []
	if not w.s.has("powers"): return out
	for id in open(w):
		var x: Dictionary = entry(id).task
		if x.kind != "deed" or not kind in x.deeds: continue
		var r := rec(w, id)
		r.task.n += 1
		if r.task.n < x.n: continue
		_done(w, id)
		out.append(id)
	return out
static func near(w: World, pos: Vector2) -> Array: # or you have got somewhere
	var out := []
	if not w.s.has("powers"): return out
	for id in open(w):
		var r := rec(w, id)
		if r.task.has("pos") and r.task.pos.distance_to(pos) < (World.radius(w.s.setts[r.to]) if entry(id).task.kind == "letter" else 48.0):
			_done(w, id)
			out.append(id)
	return out
static func _done(w: World, id: String) -> void:
	var r := rec(w, id)
	r.stage = "paid"
	r.like += 1.0
	r.erase("task")
	People.remember(w, entry(id).face.id, "power_done", 2.5)
static func thanked(w: World, id: String) -> void: if rec(w, id).get("stage", "") == "paid": rec(w, id).stage = "done"

# ---------------------------------------------------------------- what they can do, for you or for anybody
## x is one of the "do" of the file: {slow: days, k}, {food}, {gold}, {men}, {truce: days}, {linger: days}, {will}, {miss: days}, {fort}, {door: days}, {sleep}, {mood}, {trade}, {honour}.
## Says what came of it, or "" when there was nothing of the sort to be done. The story may ask people for things. It cannot set a number, and neither can these: each is a thing somebody does.
static func turn(w: World, x: Dictionary, nat: int, sid: int, you := false) -> String:
	var t: Dictionary = w.s.setts[sid]
	var out := []
	for k in x:
		if x[k] is String: continue
		var n: float = x[k]
		match k:
			"slow":
				w.s.get_or_add("slow", []).append({"pos": t.pos, "far": w.far(1000.0), "k": x.get("k", 0.6), "until": w.s.hour + n * 24.0, "not": nat if you else -9})
				out.append("For %s days no army will get past %s without a great deal of trouble." % [Story.spell(int(n)), t.name] if not you else "For %s days nobody else's army will get past %s without a great deal of trouble." % [Story.spell(int(n)), t.name])
			"food":
				var some: Array = w.s.setts.filter(func(q): return q.owner == nat) if you and nat >= 0 else [t]
				some.sort_custom(func(a, b): return a.food / Logistics.STORAGE[a.type] < b.food / Logistics.STORAGE[b.type])
				for q in some.slice(0, 3): q.food = maxf(q.food + n / mini(3, some.size()), 0.0)
				out.append("There is bread in %s." % _list(some.slice(0, 3).map(func(q): return q.name)))
			"gold": if you: out.append("%d gold" % int(n))
			"men":
				var some: Array = w.s.armies.filter(func(a): return a.nation == nat and not a.get("patrol", false) and a.state != "fight")
				if some.is_empty(): # a realm with no host in the field keeps them on its walls
					t.garrison = clampf(t.garrison + n, 20.0, w.full(t) * 1.6)
					continue
				var a: Dictionary = some.reduce(func(a, b): return b if b.pos.distance_to(t.pos) < a.pos.distance_to(t.pos) else a)
				a.men = maxf(a.men + n, 60.0)
				out.append("%s of them have gone to join the %s." % [Companies.count(int(absf(n)), true), a.name])
			"truce":
				var foes: Array = w.s.nations.filter(func(q): return w.at_war(q.id, nat) and not q.has("fallen") and not EightDays.binds(w, q.id, nat)) if nat >= 0 else []
				if foes.is_empty(): # nobody left to make peace with, so the one that runs out first is made longer
					var soon: Array = w.s.nations.filter(func(q): return nat >= 0 and q.id != nat and not q.has("fallen") and float(w.s.truces.get(Realms.pair(q.id, nat), -1.0)) > w.s.hour)
					if soon.is_empty(): continue
					var near: Dictionary = soon.reduce(func(a, b): return b if w.s.truces[Realms.pair(b.id, nat)] < w.s.truces[Realms.pair(a.id, nat)] else a)
					w.s.truces[Realms.pair(near.id, nat)] += n * 24.0
					w.s.version += 1
					out.append("The truce between %s and %s has been made %s days longer." % [w.nation(nat).name, near.name, Story.spell(int(n))])
					continue
				var foe: Dictionary = foes.reduce(func(a, b): return b if w.share(b.id) > w.share(a.id) else a)
				if not Realms.sign_truce(w, foe.id, nat, n): continue # which also sends the besiegers home
				w.s.version += 1
				out.append("For %s days there is a truce between %s and %s." % [Story.spell(int(n)), w.nation(nat).name, foe.name])
			"linger":
				var some: Array = w.s.armies.filter(func(a): return w.at_war(a.nation, nat) and not a.get("patrol", false) and a.state in ["march", "muster", "idle"] and not a.has("errand")) if nat >= 0 else []
				if some.is_empty(): continue
				var a: Dictionary = some.reduce(func(a, b): return b if b.pos.distance_to(t.pos) < a.pos.distance_to(t.pos) else a)
				w._idle(a, n * 24.0)
				out.append("The %s of the %s are having a lovely time. They will be there for %s days." % [a.name, w.nation(a.nation).adj, Story.spell(int(n))])
			"will":
				var some: Array = w.s.setts.filter(func(q): return q.has("siege") and (nat < 0 or q.owner == nat or w.s.armies.any(func(a): return a.nation == nat and a.target == q.id and a.state == "siege")))
				if some.is_empty(): continue
				var q: Dictionary = some.reduce(func(a, b): return b if b.pos.distance_to(t.pos) < a.pos.distance_to(t.pos) else a)
				q.siege.will = clampf(q.siege.will + (n if q.owner == nat else -n), 0.05, 1.0)
				out.append("%s has done the sum. %s" % [q.name, "It comes out better than they had feared." if q.owner == nat else "It comes out on a Burnday."])
			"miss":
				w.s["miss"] = w.s.hour + n * 24.0
				out.append("For %s days a surprising number of arrows will hit nothing at all." % Story.spell(int(n)))
			"fort":
				var some: Array = w.s.setts.filter(func(q): return w.at_war(q.owner, nat) and q.has("fort") and not nat in q.fort.known) if nat >= 0 else []
				if some.is_empty(): continue
				var q: Dictionary = some.reduce(func(a, b): return b if b.pos.distance_to(t.pos) < a.pos.distance_to(t.pos) else a)
				q.fort.known.append(nat)
				w.s.version += 1
				out.append("You know where the wall of %s is weak. So do your captains, now." % q.name)
			"door":
				var some: Array = w.s.setts.filter(func(q): return w.at_war(q.owner, nat) and Lanes.has(q) and not Lanes.open_door(w, q)) if nat >= 0 else []
				if some.is_empty(): continue
				var q: Dictionary = some.reduce(func(a, b): return b if b.pos.distance_to(t.pos) < a.pos.distance_to(t.pos) else a)
				Lanes.own(w, q)["door"] = w.s.hour + n * 24.0
				out.append("For %s days there is a way into %s that is not quite locked." % [Story.spell(int(n)), q.name])
			"sleep":
				for c in w.s.counties.size(): if you or c == t.county: Sleep.stir(w, c, n)
				out.append("The whole country sleeps better for it." if you else "")
			"mood":
				for q in w.s.setts: if q.id == sid or you and q.owner == nat: q["mood"] = clampf(q.get("mood", 0.5) + n, 0.0, 1.0)
				out.append("People are smiling who had forgotten that they could." if n > 0.0 and you else "")
			"feed":
				for q in w.s.setts: if q.has("siege"): q.food += n
			"trade": t.trade = maxf(t.trade + n, 0.0)
			"garrison":
				t.garrison = clampf(t.garrison + n, 20.0, w.full(t) * 1.6)
				out.append("There are %s more people on the wall of %s." % [Story.spell(int(n)), t.name] if n > 0.0 else "There are %s fewer people on the wall of %s." % [Story.spell(int(-n)), t.name])
			"vote": # anybody may ask a council for something. It will still make up its own mind
				if nat < 0: continue
				var foes: Array = w.s.setts.filter(func(q): return w.at_war(q.owner, nat))
				if x.get("kind", "defend") == "attack" and foes.is_empty(): continue
				var q: Dictionary = t if x.get("kind", "defend") != "attack" else foes.reduce(func(a, b): return b if b.pos.distance_to(t.pos) < a.pos.distance_to(t.pos) else a)
				w.petition(nat, x.get("kind", "defend"), q.id, n)
				out.append("The council of %s has been asked to look to %s." % [w.nation(nat).name, q.name] if x.get("kind", "defend") != "attack" else "In %s they are talking about %s." % [w.nation(nat).name, q.name])
			"honour": out.append("People think a little better of you.")
	return " ".join(out.filter(func(s): return s != ""))
static func _list(names_: Array) -> String: return names_[0] if names_.size() == 1 else ", ".join(names_.slice(0, -1)) + " and " + names_[-1]
static func gift(w: World, id: String) -> Dictionary: # {say, gold, honour}: they do it, and then they rest
	var q := entry(id)
	var got := turn(w, q.gift.do, w.s.player_nation, seat(w, id), true)
	if got == "": return {"say": "There is nothing of that kind that they could do just now. They have not forgotten."}
	rec(w, id)["given"] = w.s.hour
	return {"say": got, "gold": int(q.gift.do.get("gold", 0)) - int(q.gift.get("cost", 0)), "honour": q.gift.do.get("honour", 0)}
static func slowed(w: World, a: Dictionary) -> float: # boats pulled up, washing on a bridge, four thousand people having their dinner on the road
	var k := 1.0
	for q in w.s.get("slow", []): if w.s.hour < q.until and a.nation != q.not and q.pos.distance_to(a.pos) < q.far: k = minf(k, q.k)
	return k
static func missing(w: World) -> bool: return w.s.get("miss", -1.0) > w.s.hour

# ---------------------------------------------------------------- and by themselves
static func dawn(w: World) -> void:
	if Shore.here(w): return
	if w.s.has("slow"): w.s.slow = w.s.slow.filter(func(q): return q.until > w.s.hour)
	var some := settle(w)
	for id in some:
		var r: Dictionary = some[id]
		if r.stage == "asked" and w.s.hour > r.task.until:
			r.stage = "late"
			r["cross"] = w.s.hour
			r.like -= 1.0
			r.erase("task")
			People.remember(w, entry(id).face.id, "power_late", -1.5)
		elif r.stage == "late" and w.s.hour > r.get("cross", 0.0) + SULK * 24.0: r.stage = "quiet"
		if w.s.hour < r.next: continue
		r.next = w.s.hour + 24.0 * (7 + absi(hash([w.s.seed, id, int(w.s.hour)])) % 11)
		_act(w, id)
	for m in Content.file("powers").movements: _move(w, m)
	for q in Content.file("powers").splits: _split(w, q)
	if absi(hash([w.s.seed, "notes", int(w.s.hour / 24.0)])) % 13 == 0: # somebody who remembers exactly what everybody signed
		var note: Dictionary = Content.file("powers").notes
		var t: Dictionary = w.s.setts[absi(hash([w.s.seed, int(w.s.hour)])) % w.s.setts.size()]
		News.add(w, "power", String(note.say[absi(hash([int(w.s.hour), "say"])) % note.say.size()]).format({"home": t.name, "realm": w.nation(t.owner).name}), t.pos, {"sid": t.id, "power": "undersigned"})
static func _act(w: World, id: String) -> void:
	var t: Dictionary = w.s.setts[seat(w, id)]
	if t.battle >= 0 or t.has("siege"): return
	var acts: Array = entry(id).acts
	var a: Dictionary = acts[absi(hash([w.s.seed, id, int(w.s.hour), "act"])) % acts.size()]
	var living := Realms.living(w)
	var nat: Dictionary = living[absi(hash([w.s.seed, id, int(w.s.hour), "nat"])) % living.size()] if "{realm}" in a.news else w.nation(t.owner)
	var foes: Array = w.s.nations.filter(func(n): return w.at_war(n.id, nat.id) and not n.has("fallen"))
	if "{foe}" in a.news and foes.is_empty(): return
	if turn(w, a.do, nat.id, t.id) == "" and (a.do.has("truce") or a.do.has("linger") or a.do.has("will") or a.do.has("men")): return
	News.add(w, "power", String(a.news).format({"home": t.name, "realm": nat.name, "foe": foes[0].name if not foes.is_empty() else ""}), t.pos, {"sid": t.id, "power": id})

## Once in every game each of the eight orders comes to a day on which it cannot agree with itself. Whoever belongs to it may say what they think. Nobody has to: it settles without you.
## w.s.splits = {order: {h, sid, siege, side}}
const TALK := 12.0           # days for which they argue
static func split(id: String) -> Dictionary:
	for q in Content.file("powers").splits: if q.id == id: return q
	return {}
static func arguing(w: World, id: String) -> bool: return w.s.get("splits", {}).has(id) and not w.s.splits[id].has("side")
static func _split(w: World, q: Dictionary) -> void:
	var all_: Dictionary = w.s.get_or_add("splits", {})
	if all_.has(q.id):
		if not all_[q.id].has("side") and w.s.hour > all_[q.id].h + TALK * 24.0: side(w, q.id, "ab"[absi(hash([w.s.seed, q.id, "side"])) % 2])
		return
	var at := Brotherhoods.houses(w, q.id)
	if at.is_empty() or w.s.hour < 24.0 * (q.after + absi(hash([w.s.seed, q.id, "day"])) % 24): return
	if all_.values().any(func(r): return not r.has("side")): return # one at a time
	var r := {"h": w.s.hour, "sid": at[0]}
	match q.need:
		"siege":
			var some: Array = w.s.setts.filter(func(t): return t.has("siege") and t.type > 0 and t.food < Logistics.STORAGE[t.type] * 0.35)
			if some.is_empty(): return
			r["siege"] = some[0].id
		"linnet": if not People.here(w, "linnet"): return
	all_[q.id] = r
	_word(w, q.starts, r.sid, q.id)
static func called(w: World, id: String, text: String) -> String:
	var r: Dictionary = w.s.splits[id]
	return text.format({"home": w.s.setts[r.sid].name, "siege": w.s.setts[r.get("siege", r.sid)].name})
static func side(w: World, id: String, which: String, you := false) -> String: # it is decided. Says what came of it, for the one who said so
	var q: Dictionary = split(id)[which]
	var r: Dictionary = w.s.splits[id]
	r["side"] = which
	r["you"] = you
	var x: Dictionary = q.do.duplicate()
	if x.has("will") and r.has("siege"): # it is that town, and no other
		var t: Dictionary = w.s.setts[r.siege]
		if t.has("siege"): t.siege.will = maxf(t.siege.will - x.will, 0.05)
		x.erase("will")
	var got := turn(w, x, w.s.player_nation if you else w.s.setts[r.sid].owner, r.sid, you)
	var said := called(w, id, q.news)
	News.add(w, "power", said, w.s.setts[r.sid].pos, {"sid": r.sid, "power": id})
	return said + (" " + got if got != "" else "")

## Some powers are not there at the start. They begin as a mood: two people notice something, and then forty do.
const GROWS := 5.0           # days from one step to the next, while it is still so
static func _move(w: World, m: Dictionary) -> void:
	var all_: Dictionary = w.s.get_or_add("moves", {})
	var r: Dictionary = all_.get(m.id, {})
	if r.get("rest", -INF) > w.s.hour or w.s.hour < r.get("h", -INF) + GROWS * 24.0: return
	var where := _stirs(w, m, r)
	if where < 0:
		if r.get("stage", 0) > 0:
			_word(w, m.fade, r.sid, m.id)
			all_[m.id] = {"stage": 0, "rest": w.s.hour + 20.0 * 24.0}
		return
	var n: int = r.get("stage", 0) + 1
	all_[m.id] = {"stage": n, "sid": where, "h": w.s.hour}
	_word(w, m[["notice", "grow", "peak"][n - 1]], where, m.id)
	if n < 3: return
	turn(w, m.do, w.s.setts[where].owner, where)
	all_[m.id] = {"stage": 0, "rest": w.s.hour + 60.0 * 24.0, "last": w.s.hour}
static func _word(w: World, text: String, sid: int, id: String) -> void: News.add(w, "power", text.format({"home": w.s.setts[sid].name}), w.s.setts[sid].pos, {"sid": sid, "power": id})
static func _stirs(w: World, m: Dictionary, r: Dictionary) -> int: # is there a reason for it just now? Where it would be, or -1
	var them := Crowns.by_kind(w, m.kind) if m.kind != "" else {}
	if them.is_empty(): # a country with other realms in it has the same troubles
		var living := Realms.living(w)
		them = living[absi(hash([w.s.seed, m.id])) % living.size()]
	var mine: Array = w.s.setts.filter(func(t): return t.owner == them.id)
	if mine.is_empty(): return -1
	var so := false
	match m.when:
		"dead":
			var n: float = mine.reduce(func(s, t): return s + w.s.get("homes", {}).get(t.id, {}).get("dead", 0.0), 0.0)
			var seen: Dictionary = w.s.get_or_add("moves_seen", {})
			var was: float = seen.get(m.id, n)
			if r.get("stage", 0) == 0 and n < was + 260.0: return -1
			so = n > was + 40.0
			seen[m.id] = n
		"bread": so = mine.reduce(func(s, t): return s + t.food / Logistics.STORAGE[t.type], 0.0) / mine.size() < 0.3
		"mood": so = Realms.living(w).filter(func(n): return _heart(w, n.id) < 0.4).size() >= mini(3, Realms.living(w).size() - 1)
		"secret": so = Tale.on(w) and (Tale.did(w, "page") or Tale.did(w, "know"))
		"late_year": so = Tale.on(w) and Story.now(w) > 2 * 96 + 8
		"book": so = Tale.on(w) and Book.count(w) >= 3
	if not so: return -1
	if r.has("sid") and w.s.setts[r.sid].battle < 0: return r.sid
	return mine[absi(hash([w.s.seed, m.id, int(w.s.hour)])) % mine.size()].id
static func _heart(w: World, nat: int) -> float:
	var mine: Array = w.s.setts.filter(func(t): return t.owner == nat)
	return mine.reduce(func(s, t): return s + t.get("mood", 0.5), 0.0) / maxf(mine.size(), 1.0)

# ---------------------------------------------------------------- people who know you
## One page, in your own hand: [{name, place, text, sid}]. No bars and no numbers. Whoever you let down is on it as well.
static func known(w: World, h: Dictionary) -> Array:
	var out := []
	var says: Dictionary = Content.file("known")
	for who in People.settle(w):
		var q := People.rec(w, who)
		if q.has("none") or q.met <= 0: continue
		var p := of_face(who)
		var text := ""
		if not p.is_empty():
			var r := rec(w, p.id)
			text = p.page.given if r.has("given") else p.page.get({"paid": "done", "asked": "met", "quiet": "met"}.get(r.stage, r.stage), p.page.met)
			if r.stage == "asked": text += " " + what(w, p.id) + "."
		else:
			var mine: Dictionary = says.people.get(who, {})
			for k in mine: if k != "" and People.happened(w, k) or k == People.stand(w, who) or k == "": text = mine[k]
			if q.state == "dead": text += " I would have liked to go on being known by them."
		out.append({"name": People.file(who).name, "place": w.s.setts[q.sid].name, "sid": q.sid, "text": text, "met": q.met})
	for t in w.s.setts:
		for k in t.get("guilds", {}).get("like", {}):
			var v: float = t.guilds.like[k]
			if absf(v) >= 20.0: out.append({"name": Guilds.KINDS[k].name, "place": t.name, "sid": t.id, "text": says.guild_for if v > 0.0 else says.guild_against, "met": 0})
		var l: float = Lanes.rec(t).get("like", 0.0)
		if absf(l) >= 20.0: out.append({"name": Lanes.gang(w, t).left(1).to_upper() + Lanes.gang(w, t).substr(1), "place": t.name, "sid": t.id, "text": says.lanes_for if l > 0.0 else says.lanes_against, "met": 0})
	for id in Brotherhoods.LIST:
		var n := Brotherhoods.rank(h, id)
		if n >= 0: out.append({"name": Brotherhoods.LIST[id].name, "place": "", "sid": -1, "text": String(says.orders[clampi(n, 0, says.orders.size() - 1)]), "met": 0})
	return out
