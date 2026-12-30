class_name Rivals extends RefCounted
## The other Freehands. world.s.rivals: [{name, class, level, temper, nation, at, pos, to, eta, regard, state, wins, deeds}].
## They follow the rules you follow: a pledge, a company, three nights. They clear the sites you leave, and turn up where the war is.
const CLASSES := ["knight", "reaver", "ranger", "pyromancer", "stormfrost", "warpriest", "nightblade", "captain"]
const TEMPERS := {"honest": "says what they think, which has cost them two eyebrows and a marriage", "vain": "asks whether you have heard the song about them", "hungry": "counts the exits, then the silver", "grim": "has not laughed since a town you have never heard of", "merry": "buys the first round and remembers who bought the second"}

static func begin(w: World) -> void:
	if w.s.has("rivals"): return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "freehands"])
	w.s["rivals"] = []
	for i in [6, 5, 9][w.s.size]:
		var t: Dictionary = w.s.setts[r.randi() % w.s.setts.size()]
		w.s.rivals.append({"id": i, "name": "%s %s" % [World._FIRST[(r.randi() + i * 5) % 24], World._LAST[(r.randi() + i * 3) % 20]], "class": CLASSES[(i + r.randi() % 3) % 8], "level": 2.0 + r.randf() * 3.0, "temper": TEMPERS.keys()[r.randi() % 5],
			"nation": t.owner, "at": t.id, "pos": t.pos, "to": t.id, "regard": 0.0, "state": "free", "until": 0.0, "wins": 0, "deeds": [], "met": false})

static func by_id(w: World, id: int) -> Dictionary: return w.s.rivals[id]
static func here(w: World, sid: int) -> Array: return w.s.rivals.filter(func(q): return q.at == sid and q.state == "free" and w.s.hour >= q.until)
static func deed(w: World, q: Dictionary, text: String) -> void:
	q.deeds.push_front({"h": w.s.hour, "text": text})
	if q.deeds.size() > 5: q.deeds.pop_back()

static func dawn(w: World) -> void:
	for q in w.s.rivals:
		if q.state == "dead" or w.s.hour < q.until: continue
		if q.state != "free": q.state = "free"
		q.level += 0.11 + 0.05 * w.rng.randf() # about the pace of a busy player
		if w.nation(q.nation).has("fallen"): q.nation = Realms.living(w)[w.rng.randi() % Realms.living(w).size()].id
		var t: Dictionary = w.s.setts[q.at]
		if w.rng.randf() < 0.3: # they do the work you leave undone
			for p in w.s.pois: if p.cleared < 0.0 and not DB.POIS[p.kind].foes.is_empty() and p.pos.distance_to(t.pos) < w.far(700.0) and q.level > 4.0 + p.tier * 5.0:
				p.cleared = w.s.hour
				Country.cleared(w, p, q.nation)
				for x in Relics.at(w, "poi", p.id): if x.kind == "band": x.at = {"k": "rival", "id": q.id} # what was in it, and fitted
				deed(w, q, "cleared %s" % p.name)
				News.add(w, "folk", "%s, a Freehand, has cleared %s." % [q.name, p.name], p.pos, {"rival": q.id})
				break
		var sieges: Array = w.s.setts.filter(func(x): return x.has("siege") and x.pos.distance_to(t.pos) < w.far(2200.0) and (x.owner == q.nation or w.at_war(x.owner, q.nation)))
		var next: Dictionary = sieges[w.rng.randi() % sieges.size()] if not sieges.is_empty() and w.rng.randf() < 0.6 else w.s.setts[w.links[t.id][w.rng.randi() % w.links[t.id].size()]]
		q.at = next.id
		q.pos = next.pos
		q.until = w.s.hour + World.march_hours(t.pos.distance_to(next.pos), World.SPEED * w.pace(), w.s.hour)
		if next.has("siege"): # one more sword, and everybody has heard of them
			if next.owner == q.nation: next.siege.will = minf(next.siege.will + 0.02 + 0.002 * q.level, 1.0)
			else: for a in w.s.armies: if a.nation == q.nation and a.target == next.id: Morale.lift(a, 0.03 + 0.002 * q.level)

## Where a wound or a lost duel leaves them.
static func beaten(w: World, q: Dictionary, spared: bool) -> void:
	q.state = "away" if spared else "dead"
	q.until = w.s.hour + 24.0 * 8.0
	q.regard = clampf(q.regard + (18.0 if spared else 0.0), -100.0, 100.0)
	deed(w, q, "lost a duel to you, and was let live" if spared else "was killed by you")
	if not spared:
		w.s["warrant"] = w.s.get("warrant", 70.0) - 30.0
		News.add(w, "folk", "%s the Freehand is dead. It was another Freehand who did it." % q.name, q.pos, {"rival": q.id})
