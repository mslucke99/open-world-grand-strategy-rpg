class_name Court extends RefCounted
## How realms decide, and what they think of each other. world.s.courts[nation] = {seats: [{seat, name, regard, want}], weary}. What it votes on formally is in Chamber.
## world.s.ties[pair] = {trust, memory: [{h, text}]}. A council is seven people; a plan needs four of them.
const SEATS := ["Crown", "Marshal", "Chancellor", "Steward", "Justiciar", "Whisper", "Hearthkeeper"]
const WANTS := {
	"Crown": {"kind": "land", "text": "wants back a place that was ours at the start of this war"},
	"Marshal": {"kind": "captive", "text": "wants an enemy commander to question"},
	"Chancellor": {"kind": "truce", "text": "wants one front to go quiet, by any treaty that can be signed"},
	"Steward": {"kind": "grain", "text": "wants 40 grain for the winter reserve, and no questions about last year's"},
	"Justiciar": {"kind": "warrant", "text": "wants to see your warrant clean before being seen with you"},
	"Whisper": {"kind": "flaw", "text": "wants the weak place in an enemy wall, any wall"},
	"Hearthkeeper": {"kind": "graves", "text": "wants the dead of some battlefield under the ground"}}

static func of(w: World, nat: int) -> Dictionary:
	var all: Dictionary = w.s.get_or_add("courts", {})
	if all.has(nat): return all[nat]
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, nat, "court"])
	var q := {"seats": [], "weary": 0.0, "dead": 0.0, "charter": Chamber.draw(w, nat)}
	for k in SEATS: q.seats.append({"seat": k, "name": w.nation(nat).marshal if k == "Marshal" else "%s %s" % [World._FIRST[r.randi() % 24], World._LAST[r.randi() % 20]], "regard": 0.0, "asked": false, "done": -999.0, "temper": r.randf_range(-0.25, 0.25)})
	all[nat] = q
	return q
static func seat(w: World, nat: int, k: String) -> Dictionary: # by the name of the office: who sits in it changes, and so may the order they sit in
	for q in of(w, nat).seats: if q.seat == k: return q
	return {}
static func tie(w: World, a: int, b: int) -> Dictionary: return w.s.get_or_add("ties", {}).get_or_add(Realms.pair(a, b), {"trust": 0.4, "memory": []})
static func recall(w: World, a: int, b: int, text: String, trust := 0.0) -> void:
	var q := tie(w, a, b)
	q.trust = clampf(q.trust + trust, 0.0, 1.0)
	q.memory.push_front({"h": w.s.hour, "text": text})
	if q.memory.size() > 5: q.memory.pop_back()

# ---------------------------------------------------------------- a plan and seven opinions
## Who is for it, who is against, and why: [{seat, name, vote (-1..1), why}]
static func votes(w: World, nat: int, kind: String, sid: int) -> Array:
	var t: Dictionary = w.s.setts[sid]
	var c := of(w, nat)
	var men := 0.0
	var supply := 0.0
	var hosts := 0
	for a in w.s.armies: if a.nation == nat and not a.get("patrol", false) and a.pos.distance_to(t.pos) < w.far(1700.0):
		men += a.men
		supply += a.supply
		hosts += 1
	var ratio := men / maxf(w.defence(sid), 1.0) if kind == "attack" else 1.0
	var out := []
	for q in c.seats:
		var v := 0.0
		var why := ""
		var defend := kind == "defend"
		match q.seat:
			"Crown":
				v = 0.7 if defend else 0.5 if t.home == nat else 0.15 - c.weary * 0.8
				why = "It is ours to hold." if defend else "It was ours. It will be again." if t.home == nat else "Another place to garrison." if v < 0.0 else "Results are results."
			"Marshal":
				v = clampf((ratio - 1.3) * 0.9, -1.0, 1.0) if not defend else 0.4
				why = "The numbers are there." if v > 0.0 else "With what army?"
			"Chancellor":
				var top: Dictionary = Realms.living(w).reduce(func(a, b): return a if w.share(a.id) > w.share(b.id) else b)
				v = 0.2 if defend else 0.45 if t.owner == top.id else -0.15 - tie(w, nat, t.owner).trust * 0.5
				why = "They are the ones to worry about." if t.owner == top.id else "Everybody agrees to defend. That is why it is dull." if defend else "I had them nearly talking."
			"Steward":
				var fed := supply / maxf(hosts, 1.0)
				v = (fed - 62.0) / 40.0 - (0.35 if Country.season(w) == 3 and not defend else 0.0)
				why = "The wagons can carry it." if v > 0.0 else "It is winter, and you want to camp outside a wall." if Country.season(w) == 3 and not defend else "They will be eating their belts by the second week."
			"Justiciar":
				v = (w.s.get("warrant", 70.0) - 55.0) / 60.0
				why = "The petitioner's papers are in order." if v > 0.0 else "I would sooner know who is asking."
			"Whisper":
				var known: bool = nat in Siege.fort(w, t).known
				v = 0.6 if known and not defend else 0.1 if defend else -0.25
				why = "I know something about that wall." if known else "I know nothing about that place, and it bothers me."
			"Hearthkeeper":
				v = 0.5 if defend else 0.1 - c.weary - (0.25 if Graves.total(w) > 4000.0 else 0.0)
				why = "Keep them safe." if defend else "How many names, this time?" if v < 0.0 else "If it ends this sooner."
		if q.has("you"): out.append({"seat": q.seat, "name": q.name, "vote": 1.0, "why": "You asked for it.", "regard": 0.0}) # your own voice, once
		else: out.append({"seat": q.seat, "name": q.name, "vote": clampf(v + q.temper + q.regard * 0.012, -1.0, 1.0), "why": why, "regard": q.regard})
	return out

static func tally(list: Array) -> int: return list.filter(func(v): return v.vote > 0.0).size()
static func weight(w: World, nat: int, kind: String, sid: int) -> float: return 0.55 + 0.15 * tally(votes(w, nat, kind, sid)) # four of seven is an ordinary hearing

static func can_please(w: World, nat: int, seat: Dictionary, h: Dictionary) -> String: # "" when you have what they want
	if w.s.hour < seat.done + 24.0 * 12.0: return "They are content for now"
	match seat.seat:
		"Crown": return "" if w.s.setts.any(func(t): return t.home == nat and t.owner == nat and t.get("retaken", -999.0) > seat.done and t.has("retaken")) else "Nothing of ours has come back since"
		"Marshal": return "" if w.s.get("captives", []).any(func(c): return c.nation != nat) else "You hold nobody worth questioning"
		"Chancellor": return "" if w.s.truces.keys().any(func(k): return nat in [k.x, k.y] and not is_inf(w.s.truces[k])) else "No truce holds on any of our borders"
		"Steward": return "" if h.get("grain", 0) >= 40 else "You do not carry 40 grain"
		"Justiciar": return "" if w.s.get("warrant", 70.0) >= 70.0 else "Your warrant has a stain on it"
		"Whisper": return "" if w.s.setts.any(func(t): return w.at_war(t.owner, nat) and t.has("fort") and nat in t.fort.known and t.home != nat and not t.fort.get("sold", false)) else "You know no wall they do not"
	return "" if h.get("buried", 0) > h.get("buried_told", 0) else "The dead are still lying where they fell"

static func please(w: World, nat: int, seat: Dictionary, h: Dictionary) -> void:
	seat.done = w.s.hour
	seat.regard = minf(seat.regard + 26.0, 100.0)
	match seat.seat:
		"Marshal": w.s.captives.erase(w.s.captives.filter(func(c): return c.nation != nat)[0])
		"Steward":
			h.grain -= 40
			for t in w.s.setts: if t.owner == nat and t.type == 2: t.food = minf(t.food + 12.0, Logistics.STORAGE[2])
		"Whisper": for t in w.s.setts: if w.at_war(t.owner, nat) and t.has("fort") and nat in t.fort.known and not t.fort.get("sold", false):
			t.fort["sold"] = true
			break
		"Hearthkeeper": h["buried_told"] = h.buried

# ---------------------------------------------------------------- each dawn
static func dawn(w: World) -> void:
	var alive := Realms.living(w)
	for n in alive:
		var c := of(w, n.id)
		var mine: Array = w.s.setts.filter(func(t): return t.owner == n.id)
		if mine.is_empty(): continue
		var hungry: float = mine.filter(func(t): return t.food < Logistics.STORAGE[t.type] * 0.25).size() / float(mine.size())
		var lost: float = mine.size() * -1.0 + w.s.setts.filter(func(t): return t.home == n.id).size()
		var dead: float = w.s.get("dead", {}).get(n.id, 0.0) if w.s.get("dead", {}) is Dictionary else 0.0
		var toll := clampf((dead - c.dead) / (mine.size() * 90.0), 0.0, 0.004)
		c.dead = dead
		var peace: bool = alive.all(func(o): return o.id == n.id or not w.at_war(o.id, n.id))
		c.weary = clampf(c.weary + (0.0005 + toll * 0.6 + hungry * 0.0012 + clampf(lost / 500.0, 0.0, 0.001)) if not peace else c.weary - 0.006, 0.0, 1.0)
	for k in w.s.get("ties", {}): w.s.ties[k].trust = move_toward(w.s.ties[k].trust, 0.4, 0.002)
	if alive.size() < 2 or w.s.winner >= 0: return
	for i in alive.size(): for j in range(i + 1, alive.size()): # two tired realms that half believe each other stop, for a while
		var a: int = alive[i].id
		var b: int = alive[j].id
		if Crowns.on(w) or not w.at_war(a, b) or EightDays.binds(w, a, b) or w.rng.randf() > readiness(w, a, b) * 0.1 - 0.05: continue
		if Realms.sign_truce(w, a, b, w.rng.randi_range(10, 18), "both too tired to go on"): recall(w, a, b, "signed a truce because nobody could afford not to", 0.05)

static func readiness(w: World, a: int, b: int) -> float: return (of(w, a).weary + of(w, b).weary) * 0.5 + (tie(w, a, b).trust - 0.4) * 0.8

# ---------------------------------------------------------------- your part at the table
## What you can put on the table before the court of `other`, for the realm you are pledged to: [{id, text, worth, block}]
static func evidence(w: World, me: int, other: int, h: Dictionary) -> Array:
	var them := of(w, other)
	var top: Dictionary = Realms.living(w).reduce(func(a, b): return a if w.share(a.id) > w.share(b.id) else b)
	var held: Array = w.s.get("captives", []).filter(func(c): return c.nation == other)
	return [{"id": "tired", "text": "Read them the names of their own dead", "worth": 0.05 + them.weary * 0.5, "block": ""},
		{"id": "captive", "text": "Bring %s home, unharmed and unransomed" % held[0].name if not held.is_empty() else "Return a prisoner", "worth": 0.25, "block": "" if not held.is_empty() else "You hold none of theirs"},
		{"id": "buried", "text": "Tell them where you buried their soldiers", "worth": 0.12, "block": "" if h.get("buried", 0) > 0 else "You have buried nobody"},
		{"id": "leader", "text": "Unroll a map and point at the %s" % top.name, "worth": clampf((w.share(top.id) * Realms.crowns(w) - 1.0) * 0.5, 0.0, 0.35), "block": "" if not top.id in [me, other] else "The strongest realm is in this room"},
		{"id": "word", "text": "Give your own word that it will hold", "worth": clampf(h.get("honour", 0.0) * 0.006, -0.2, 0.3), "block": ""}]

static func talk(w: World, me: int, other: int, chosen: Array, h: Dictionary) -> float: # chance that they sign
	var o: float = -0.28 + 0.02 * Crafts.rank(h, "speech") + of(w, me).weary * 0.25 + (tie(w, me, other).trust - 0.4) * 0.8
	for e in evidence(w, me, other, h): if e.id in chosen and e.block == "": o += e.worth
	return clampf(o, 0.02, 0.95)
