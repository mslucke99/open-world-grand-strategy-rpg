class_name Charter extends RefCounted
## Three cities that share a province and do not get on. When all three are ours the Warden can lay a charter before them. Each has something against
## the next one, and will not sign until that is dealt with. Once sworn it holds for as long as all three cities do.
## province.charter = {kind, nation, state: "talking" or "sworn", since, until, by, parts: {county: {g, against: sid, heard, how: "" "truth" "paid" "told"}}}
const PRICE := 25           # influence, to have it drawn up
const PAY := 110            # gold, to a city that would rather have the money
const TELL := 14            # influence, to a city that is simply told
const GRUDGED := 24.0       # days a charter lasts if anybody was told to sign
const KINDS := {
	"arms": {"name": "The Oath of Arms", "does": "when one of its places is besieged, the others send it men the same day"},
	"road": {"name": "The Common Road", "does": "hosts of ours march a quarter faster here"},
	"bread": {"name": "The Shared Granary", "does": "each day the fullest store sends bread to the emptiest"},
	"watch": {"name": "The Joined Watches", "does": "hosts of theirs that come near are seen, and nobody here can be bought"}}
## say: what they hold against the other city. ward and who: where somebody over there knows better. truth: what that person says. end: how it is settled.
const GRIEVANCES := [
	{"head": "the bell", "ward": "crafts", "who": "a bell founder", "say": "%s has our bell. It went there to be mended in my grandfather's time, and it has been ringing for their dinners ever since.",
		"truth": "Your bell? It cracked the first winter. My father cast you another out of his own pocket, and your aldermen sent it back because it was a tone too low. It is in the shed. I dust it.", "end": "They send a cart for the bell. It is a tone too low. Everybody says it is perfect."},
	{"head": "the carter they hanged", "ward": "poor", "who": "a carter's widow", "say": "%s hanged a carter of ours for a thief, and he was not one. His brother sits on this council. You see how it is.",
		"truth": "He was no thief. He was no carter either. He was my husband here, and he was somebody's husband there. He is in the next valley with a third. They hanged his coat.", "end": "The brother is quiet for some time. Then he asks for the pen."},
	{"head": "the toll on the bridge", "ward": "merchants", "who": "a toll clerk", "say": "%s takes a toll of us at the bridge that it takes of nobody else. A penny a wheel. We have started sending things on sledges.",
		"truth": "The penny a wheel is in the book, yes. Under it, in the same hand: 'until the flood money is paid back.' It was paid back forty years ago. Nobody turned the page.", "end": "The page is turned, with some ceremony."},
	{"head": "the well", "ward": "gardens", "who": "an old gardener", "say": "They fouled our upper well, in the dry year. %s did. We found the dog in it.",
		"truth": "That was my dog. She went after a duck. I walked all the way there to say so, and there was a crowd with torches, so I walked home. I have not had another dog.", "end": "Somebody brings the old man a puppy. It takes a week to agree on who paid for it."},
	{"head": "the levy that never came", "ward": "citadel", "who": "an old sergeant", "say": "When the tents were outside our wall, %s swore to send three hundred. We counted the road for eleven days. Do you want to know how many came?",
		"truth": "We set out. Two hundred and eighty of us. The bridge was down and we went by the hill in the snow. I can show you where they are. There is a stone, but nobody from your side has ever asked about it.", "end": "They go up the hill together, both councils, and nobody makes a speech."},
	{"head": "the saint's arm", "ward": "temple", "who": "a sacristan", "say": "The arm of our own saint is in a box in %s, and they charge people to look at it.",
		"truth": "It is not your saint's arm. It is not anybody's. It is a very good arm, carved in pear wood, and we took it in exchange for a debt. I have been waiting thirty years for somebody to ask me.", "end": "Neither city mentions the arm again. The box goes back empty, and people pay to look at that."}]

static func of(w: World, pid: int) -> Dictionary: return w.s.provinces[pid].get("charter", {})
static func has(w: World, pid: int, nat: int, kind: String) -> bool:
	var q := of(w, pid)
	return not q.is_empty() and q.state == "sworn" and q.nation == nat and q.kind == kind
static func seats(w: World, pid: int) -> Array: return w.s.provinces[pid].counties.map(func(cid): return w.s.setts[w.s.counties[cid].seat])
static func whole(w: World, pid: int, nat: int) -> bool: return seats(w, pid).all(func(t): return t.owner == nat)

static func lay(w: World, pid: int, kind: String, nat: int) -> void:
	var r := Chamber.roll(w, ["charter", pid, int(w.s.hour / 24.0)])
	var left := range(GRIEVANCES.size())
	var parts := {}
	var list: Array = w.s.provinces[pid].counties
	for i in list.size(): parts[list[i]] = {"g": left.pop_at(r.randi() % left.size()), "against": w.s.counties[list[(i + 1) % list.size()]].seat, "heard": false, "how": ""}
	w.s.provinces[pid]["charter"] = {"kind": kind, "nation": nat, "state": "talking", "since": w.s.hour, "until": INF, "by": "you", "parts": parts}

static func part(w: World, t: Dictionary) -> Dictionary: # what this city still holds against another, while the talking lasts
	var q := of(w, t.province)
	if q.is_empty() or q.state != "talking" or q.nation != t.owner or not t.seat: return {}
	var p: Dictionary = q.parts.get(t.county, {})
	return p if not p.is_empty() and p.how == "" else {}
static func about(w: World, t: Dictionary) -> Array: # and what somebody in this city could say about it: [{part, from: sid}]
	var q := of(w, t.province)
	if q.is_empty() or q.state != "talking": return []
	var out := []
	for cid in q.parts: if q.parts[cid].against == t.id and q.parts[cid].how == "" and not q.parts[cid].heard: out.append({"part": q.parts[cid], "from": w.s.counties[cid].seat})
	return out

static func settle(w: World, t: Dictionary, how: String) -> void:
	var p := part(w, t)
	if p.is_empty(): return
	var other: Dictionary = w.s.setts[p.against]
	p.how = how
	if how == "truth":
		for x in [t, other]:
			x["mood"] = minf(x.get("mood", 0.5) + 0.05, 1.0)
			Quarters.like(w, x.id, "citadel", 10.0)
	elif how == "told": t["mood"] = maxf(t.get("mood", 0.5) - 0.08, 0.0)
static func ready(w: World, pid: int) -> bool:
	var q := of(w, pid)
	return not q.is_empty() and q.state == "talking" and q.parts.values().all(func(p): return p.how != "")
static func swear(w: World, pid: int) -> void:
	var q := of(w, pid)
	q.state = "sworn"
	q.since = w.s.hour
	if q.parts.values().any(func(p): return p.how == "told"): q.until = w.s.hour + 24.0 * GRUDGED
	if q.nation == w.s.player_nation and q.by == "you":
		for t in seats(w, pid): Seats.mark(w, "edict", t.id, "you brought %s to swear" % w.s.provinces[pid].name)
	w.log_event("charter", "%s is sworn in %s: %s." % [KINDS[q.kind].name, w.s.provinces[pid].name, KINDS[q.kind].does], {"sid": Warden.capital(w, pid).id, "to": q.nation})

static func dawn(w: World) -> void:
	for p in w.s.provinces:
		var q := of(w, p.id)
		if q.is_empty(): # a council that holds a whole province in peace sometimes manages it without anybody's help
			var nat: int = seats(w, p.id)[0].owner
			if nat == w.s.player_nation and whole(w, p.id, nat) and not p.get("asked", false):
				p["asked"] = true
				w.log_event("charter", "All three cities of %s are ours. The Warden in %s wonders whether they could be made to agree on something." % [p.name, Warden.capital(w, p.id).name], {"sid": Warden.capital(w, p.id).id, "to": nat})
			var r := Chamber.roll(w, ["charters", p.id, int(w.s.hour / 24.0)])
			if w.s.hour < 24.0 * 15.0 or r.randf() > 1.0 / 90.0 or not whole(w, p.id, nat) or seats(w, p.id).any(func(t): return t.has("siege") or t.battle >= 0): continue
			p["charter"] = {"kind": KINDS.keys()[r.randi() % KINDS.size()], "nation": nat, "state": "talking", "since": w.s.hour, "until": INF, "by": "council", "parts": {}}
			swear(w, p.id)
			continue
		if not whole(w, p.id, q.nation) or w.s.hour > q.until:
			var why := "ran out, and nobody who was told to sign it signed again" if w.s.hour > q.until else "is so much paper: one of its cities is under another flag"
			p.erase("charter")
			w.log_event("charter", "%s of %s %s." % [KINDS[q.kind].name, p.name, why], {"sid": Warden.capital(w, p.id).id, "to": q.nation, "over": true})
			continue
		if q.state != "sworn": continue
		var folk: Array = w.s.setts.filter(func(t): return t.province == p.id and t.owner == q.nation)
		match q.kind:
			"bread":
				var open: Array = folk.filter(func(t): return t.battle < 0 and t.get("siege", {}).get("ring", 0.0) < 0.9)
				if open.size() < 2: continue
				var full := func(t: Dictionary) -> float: return t.food / Logistics.STORAGE[t.type]
				var most: Dictionary = open.reduce(func(a, b): return b if full.call(b) > full.call(a) else a)
				var least: Dictionary = open.reduce(func(a, b): return b if full.call(b) < full.call(a) else a)
				var much: float = minf(minf(most.food * 0.25, Logistics.STORAGE[least.type] - least.food), 16.0)
				if full.call(most) - full.call(least) < 0.2: continue
				most.food -= much
				least.food += much
			"watch": if q.nation == w.s.player_nation:
				for a in w.s.armies: if not a.known and w.at_war(a.nation, q.nation) and folk.any(func(t): return t.pos.distance_to(a.pos) < w.far(700.0)): a.known = true

## Tents went up outside one of them. The rest send whoever can be spared, before the ring closes.
static func called(w: World, t: Dictionary) -> void:
	if not has(w, t.province, t.owner, "arms"): return
	var from: Array = w.s.setts.filter(func(x): return x.province == t.province and x.owner == t.owner and x.id != t.id and x.battle < 0 and not x.has("siege"))
	var all: float = from.reduce(func(s, x): return s + x.garrison, 0.0)
	var came := minf(all * 0.14, World.CAP[t.type] * 0.25) # a quarter of a full garrison, at the most
	for x in from: x.garrison -= came * x.garrison / maxf(all, 1.0)
	t.garrison += came
	if came >= 1.0: w.log_event("charter", "%d people from the rest of %s get into %s before the ring closes. They swore they would." % [came, w.s.provinces[t.province].name, t.name], {"sid": t.id, "to": t.owner})
static func pace(w: World, a: Dictionary) -> float: # of a host on the road
	return 1.25 if a.loc >= 0 and has(w, w.s.setts[a.loc].province, a.nation, "road") else 1.0
