class_name Custody extends RefCounted
## The third night. A Freehand who takes a place may hold it for three days and must then give it up, on terms. world.s.custody:
## {sid, since, night (0-3 answered), nation (sponsor), from (who held it), keys, gaol, claims, heard}. Promises made here are clauses in
## world.s.clauses: {id, sid, kind, by (who must keep it), pid (who it serves), h, until, state: kept | broken | void}.
const NIGHTS := ["the keys", "the claims", "the banner"]
const KEYS := {"watch": ["Leave the old watch at every door", "They know the locks, and which of them drink."], "own": ["Your own people take every door", "Safe, and noticed. The town will remember who stood there."], "folk": ["Give the granary to the townsfolk, and keep the rest", "They will eat tonight. So will their cousins."]}
const TERMS := {
	"market": {"text": "The market stays free: no new tolls", "who": "the merchants and weavers", "breach": "has put a toll on the market"},
	"levy": {"text": "No levy from this town for a year", "who": "every family with a son", "breach": "is taking men for the levy"},
	"amnesty": {"text": "Nobody is punished for which side they served", "who": "the old garrison and its families", "breach": "has begun arresting people who served the other side"},
	"charter": {"text": "The old family keeps its house and its seat", "who": "the family with the charter", "breach": "has turned the old family out of its house"}}

static func open(w: World, t: Dictionary, sponsor: int, from: int) -> void:
	w.s["custody"] = {"sid": t.id, "since": w.s.hour, "night": 0, "nation": sponsor, "from": from, "keys": "", "gaol": false, "heard": []}
static func current(w: World) -> Dictionary: return w.s.get("custody", {})
static func left(w: World) -> float: return current(w).since + 72.0 - w.s.hour
static func due(w: World) -> bool: # is the next night here?
	var q := current(w)
	return not q.is_empty() and q.night < 3 and w.s.hour >= q.since + [0.0, 14.0, 38.0][q.night]

static func claims(w: World) -> Array: # three people who each want the town, and what each cannot do
	var q := current(w)
	var t: Dictionary = w.s.setts[q.sid]
	var f := Folk.town(w, q.sid)
	var clerk: Array = f.people.filter(func(p): return p.state == "here" and p.age > 25)
	var heir: Dictionary = clerk[0] if not clerk.is_empty() else f.people[0]
	var guild: Dictionary = clerk[clerk.size() / 2] if not clerk.is_empty() else f.people[0]
	return [{"id": "warden", "pid": -1, "name": "The Warden of the %s" % w.nation(q.nation).name, "text": "\"You have done well, and you are done. The crown will take it from here.\"", "weak": "They have forty men on the road and none in the town."},
		{"id": "heir", "pid": heir.id, "name": heir.name, "text": "\"My grandmother's seal is on that charter. I do not want the gate. I want the house, and the chair in the hall that goes with it.\"", "weak": "The charter is real. The house has had eleven people living in it since spring."},
		{"id": "guild", "pid": guild.id, "name": guild.name, "text": "\"Whoever holds the keys, let us trade with whoever has money. We will bake your bread. Both sides eat bread.\"", "weak": "They can close every shop in %s for a week. They cannot hold a wall for an hour." % t.name}]

static func answer_keys(w: World, how: String, gaol: bool) -> String:
	var q := current(w)
	var t: Dictionary = w.s.setts[q.sid]
	q.keys = how
	q.gaol = gaol
	q.night = 1
	var out := ""
	match how:
		"own":
			t["mood"] = maxf(t.get("mood", 0.5) - 0.05, 0.0)
			t.garrison += 6.0
		"folk":
			t["mood"] = minf(t.get("mood", 0.5) + 0.12, 1.0)
			t.food *= 0.8
		"watch": if w.rng.randf() < 0.4:
			t.food *= 0.85
			out = "In the morning eleven sacks are gone, and so is one of the watch."
	if gaol: # one of them knows where the treasury went
		q["gold"] = 90 + 60 * int(t.type)
		for p in Folk.town(w, t.id).people: if p.state in ["jailed", "taken"]: Folk.home(w, p, "the night the gaol was opened")
	return out

## Hand it over. `to`: sponsor, back, free. `terms`: up to two clauses.
static func settle(w: World, to: String, terms: Array) -> String:
	var q := current(w)
	var t: Dictionary = w.s.setts[q.sid]
	var by: int = q.nation if to != "back" else q.from
	if to == "back":
		w.set_owner(t.id, q.from)
		t.garrison = maxf(t.garrison, 40.0)
		Court.recall(w, q.nation, q.from, "gave %s back when it could have been kept" % t.name, 0.25)
		w.log_event("capture", "%s is given back to the %s, on terms." % [t.name, w.nation(by).name], {"sid": t.id, "from": q.nation, "to": by})
	for k in terms:
		var who: Array = claims(w)
		w.s.get_or_add("clauses", []).append({"id": w._id(), "sid": t.id, "kind": k, "by": by, "pid": who[1 if k == "charter" else 2].pid, "h": w.s.hour, "until": w.s.hour + Country.YEAR * 24.0, "state": "kept"})
		t["mood"] = minf(t.get("mood", 0.5) + 0.08, 1.0)
	w.s.erase("custody")
	return "%s is handed over%s." % [t.name, "" if terms.is_empty() else " with %d promise%s in writing" % [terms.size(), "" if terms.size() == 1 else "s"]]

static func dawn(w: World) -> void:
	var q := current(w)
	if not q.is_empty() and (w.s.setts[q.sid].owner != q.nation or left(w) < -12.0): # retaken, or you never came back: the sponsor moves in
		w.log_event("custody", "Your three days in %s are over. %s" % [w.s.setts[q.sid].name, "The town was retaken; what you promised there still stands." if w.s.setts[q.sid].owner != q.nation else "The Warden did not wait for a ceremony."], {"sid": q.sid})
		w.s.erase("custody")
	for c in w.s.get("clauses", []):
		if c.state != "kept": continue
		var t: Dictionary = w.s.setts[c.sid]
		if w.s.hour > c.until:
			c.state = "void"
			t.erase("toll")
			continue
		if t.owner != c.by: # a new lord is asked to honour it, and starts out wanting to
			c.by = t.owner
			continue
		var need: float = {"levy": 1.0 - clampf(t.garrison / World.CAP[t.type], 0.0, 1.0), "market": 0.6 if t.food < Logistics.STORAGE[t.type] * 0.5 else 0.25, "amnesty": 0.3, "charter": 0.3}[c.kind]
		if w.s.hour > c.h + 24.0 * 5.0 and w.rng.randf() < 0.035 * need * (1.4 if Court.of(w, t.owner).weary > 0.5 else 1.0): breach(w, c)
		elif c.kind == "market":
			t["toll"] = 0.4
			t.trade = maxf(t.trade, 0.3)
	for c in w.s.get("clauses", []): if c.state == "broken": # what a broken promise costs, every day
		var t: Dictionary = w.s.setts[c.sid]
		t["mood"] = maxf(t.get("mood", 0.5) - 0.012, 0.0)
		match c.kind:
			"levy": t.garrison = minf(t.garrison + 1.0, World.CAP[t.type])
			"market": t["toll"] = 2.0

static func breach(w: World, c: Dictionary) -> void:
	c.state = "broken"
	c["broke"] = w.s.hour
	var t: Dictionary = w.s.setts[c.sid]
	var p := Folk.person(w, c.pid)
	if not p.is_empty(): p.want = {"kind": "clause", "h": w.s.hour, "clause": c.id}
	w.log_event("clause", "The %s Warden of %s %s. You put your name to the paper that says they may not." % [w.nation(t.owner).adj, t.name, TERMS[c.kind].breach], {"sid": t.id})

## Three ways to make them keep it: {id, text, odds, block}
static func remedies(w: World, c: Dictionary, h: Dictionary, presence: int) -> Array:
	var t: Dictionary = w.s.setts[c.sid]
	var judge: Dictionary = Court.seat(w, t.owner, "Justiciar")
	var speaks: int = Folk.town(w, c.sid).people.filter(func(p): return p.state == "here" and p.regard >= 25.0).size()
	return [{"id": "read", "text": "Read the clause aloud in the hall, with witnesses", "odds": clampf(0.25 + presence * 0.02 + 0.02 * Crafts.rank(h, "speech") + speaks * 0.1 + h.get("honour", 0.0) * 0.004, 0.05, 0.95), "hours": 2.0, "note": "%d people of %s would stand beside you." % [speaks, t.name]},
		{"id": "court", "text": "Lay it before the Justiciar, %s" % judge.name, "odds": clampf(0.4 + judge.regard * 0.008 + (w.s.get("warrant", 70.0) - 50.0) * 0.006, 0.05, 0.95), "hours": 20.0, "note": "A day's wait on a bench. A ruling binds the next Warden too."},
		{"id": "strike", "text": "Ask the town to shut every shop until it is mended", "odds": clampf(0.2 + t.get("mood", 0.5) * 0.7, 0.05, 0.95), "hours": 8.0, "note": "It costs them a day's bread, and the Warden every friend."}]

static func enforce(w: World, c: Dictionary, how: Dictionary) -> bool:
	var t: Dictionary = w.s.setts[c.sid]
	if how.id == "strike": t.food *= 0.93
	if w.rng.randf() > how.odds: return false
	c.state = "kept"
	c.h = w.s.hour + (24.0 * 60.0 if how.id == "court" else 24.0 * 10.0) # how long before anybody tries again
	t["mood"] = minf(t.get("mood", 0.5) + 0.15, 1.0)
	t["last_deed"] = "made the Warden keep the terms"
	var p := Folk.person(w, c.pid)
	if not p.is_empty():
		p.want = {}
		Folk.remember(w, p, "You wrote it down, and then you came back and made them keep it.", 50.0)
	w.log_event("clause", "The Warden of %s backs down. The terms stand." % t.name, {"sid": t.id})
	return true
