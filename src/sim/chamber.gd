class_name Chamber extends RefCounted
## The formal side of a council: the charter it sits under, the motions before it, votes that bind, and the seat a Freehand may borrow.
## Petitions (World.petition) stay what they were: a plea that weighs in a plan. A motion here has a date, a tally and somebody who carries it out.
## On each court: charter (its id), docket [motion], past [motion], reserve {sid, loads, until}, and on each seat `vacant` {since, until, deputy, why} or `you`.
## world.s.seal: your seat {id, nation, office, since, until, sponsor, deputy, credit, instruct, emergency, kept, lost, missed, record, name}, with `ended` and `why` once it is over.
## world.s.writs: orders under way {id, nation, kind, dest, source, host, h, due, state, by, note, convoy}. state: riding, done, landed, lost, refused, revoked.
const OFFICES := {
	"Steward": {"may": "send loads from a store the council has set aside", "ask": "Setting a store aside needs a vote."},
	"Marshal": {"may": "send one resting host at a time to relieve a place of ours", "ask": "Attacking anybody needs a vote."}}
const LOADS := 3             # what one vote sets aside
const SEASON := 24.0 * 24.0
const ROUND := 24.0 * 6.0    # how often a council that you sit in finds something to vote on
const FEE := 15.0            # influence, to be heard at all when you have no seat

## What a realm agreed to be ruled by. Each world draws one of its two for each of the old realms. weights: voices worth more than one. veto: whose No sends a carried
## motion to a second sitting. bar: the share of voices cast it takes to seat somebody Whole. delegates: voices from outside the seven seats.
const CHARTERS := {
	"concord": {"name": "the old Concord form", "realm": "", "text": "Seven seats, one voice each. More for than against carries it.", "weights": {}, "delegates": [], "veto": "", "bar": 0.5, "term": 48.0, "quorum": 4},
	"crown": {"name": "the Crown's council", "realm": "Valmeran", "text": "One voice each, but the Crown may send a carried motion back once. The second sitting binds even the Crown.", "weights": {}, "delegates": [], "veto": "Crown", "bar": 0.55, "term": 48.0, "quorum": 4},
	"estates": {"name": "the Estates", "realm": "Valmeran", "text": "Since a bad harvest the towns and the shires each send a delegate, and they vote beside the seven seats.", "weights": {}, "delegates": ["Towns", "Shires"], "veto": "", "bar": 0.5, "term": 48.0, "quorum": 5},
	"iron": {"name": "the Iron Vote", "realm": "Drakhan", "text": "The captains elect a Dominar, who sits as the Crown. Their voice and the Marshal's count double. A Dominar who has lost ground is replaced when the season turns.", "weights": {"Crown": 2.0, "Marshal": 2.0}, "delegates": [], "veto": "", "bar": 0.5, "term": 24.0, "quorum": 4},
	"captains": {"name": "the turning chair", "realm": "Drakhan", "text": "The chair passes to another seat every season and counts double. Whatever was set aside under the old chair lapses with it.", "weights": {"chair": 2.0}, "delegates": [], "veto": "", "bar": 0.5, "term": 24.0, "quorum": 4},
	"shares": {"name": "the Houses' shares", "realm": "Sarn", "text": "The houses vote by what they have paid in: the Steward's three voices, the Crown's and the Chancellor's two each, and one for everybody else.", "weights": {"Steward": 3.0, "Crown": 2.0, "Chancellor": 2.0}, "delegates": [], "veto": "", "bar": 0.55, "term": 48.0, "quorum": 4},
	"wards": {"name": "the debt settlement", "realm": "Sarn", "text": "The houses' votes are capped at one each. The wards and the docks elect a delegate apiece, who vote the way their people are eating.", "weights": {}, "delegates": ["Wards", "Docks"], "veto": "", "bar": 0.45, "term": 48.0, "quorum": 5},
	"synod": {"name": "the synod", "realm": "Dawnsee", "text": "The Hearthkeeper sits in the middle and has two voices, and may ask for a thing to be felt about again. Nothing is ever voted down. It is felt that nothing should be said.", "weights": {"Hearthkeeper": 2.0}, "delegates": [], "veto": "Hearthkeeper", "bar": 0.55, "term": 48.0, "quorum": 4},
	"moot": {"name": "the Moot", "realm": "Ulvar", "text": "Everybody sits on the ground, in a ring, and the chair is wherever the kettle is. It passes on every season and counts double. A family that does not like the vote is gone by the morning.", "weights": {"chair": 2.0}, "delegates": ["Families"], "veto": "", "bar": 0.45, "term": 24.0, "quorum": 3},
	"meeting": {"name": "the meeting", "realm": "Greenhold", "text": "Whoever turned up. Two voices each from the benches and the barns, one from each seat, and then again after the break, because somebody has thought of something.", "weights": {}, "delegates": ["Benches", "Barns", "Shires"], "veto": "", "bar": 0.4, "term": 72.0, "quorum": 3},
	"bench": {"name": "the bench", "realm": "Skerry", "text": "One oar, one voice. The Marshal calls the stroke and has two. Nobody may speak who has not rowed there.", "weights": {"Marshal": 2.0}, "delegates": ["Boats"], "veto": "", "bar": 0.5, "term": 24.0, "quorum": 4},
	"table": {"name": "the Household", "realm": "Ysmerin", "text": "The Regent speaks for a crown that nobody is wearing, with three voices, and may send a thing back to the kitchen once. The others stand.", "weights": {"Crown": 3.0}, "delegates": [], "veto": "Crown", "bar": 0.65, "term": 48.0, "quorum": 4},
	"papers": {"name": "the marked papers", "realm": "College", "text": "Votes are written down, without names, and marked. The Justiciar's and the Whisper's papers are the best, and count double. A tie is published.", "weights": {"Justiciar": 2.0, "Whisper": 2.0}, "delegates": [], "veto": "", "bar": 0.6, "term": 72.0, "quorum": 4},
	"masks": {"name": "the masks", "realm": "Maravel", "text": "Seven people in masks. The Whisper knows who all of them are, and has three voices. What is decided is announced as a compliment.", "weights": {"Whisper": 3.0}, "delegates": ["Schoolroom"], "veto": "", "bar": 0.55, "term": 48.0, "quorum": 4}}

static func roll(w: World, salt: Variant) -> RandomNumberGenerator: # its own dice, so that no council ever changes how a war falls out
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, "chamber", salt])
	return r
static func draw(w: World, nat: int) -> String: # which charter this world wrote for them
	var own: Array = CHARTERS.keys().filter(func(k): return CHARTERS[k].realm == w.nation(nat).adj)
	return "concord" if own.is_empty() or w.nation(nat).has("small") or w.nation(nat).has("own") else own[roll(w, ["charter", nat]).randi() % own.size()]
static func charter(w: World, nat: int) -> Dictionary: return CHARTERS[Court.of(w, nat).get("charter", "concord")] # courts from before there were charters keep the old form
static func chair(w: World, nat: int) -> String: # whose turn it is, where the chair turns
	return Court.SEATS[posmod(int(w.s.hour / SEASON) + hash([w.s.seed, nat, "chair"]), Court.SEATS.size())]
static func weight(w: World, nat: int, who: String) -> float:
	var ch := charter(w, nat)
	return ch.weights.get("chair", 1.0) if ch.weights.has("chair") and who == chair(w, nat) else ch.weights.get(who, 1.0)
static func hall(w: World, nat: int) -> Dictionary: # where they sit: the capital, or the largest place still theirs
	var cap: int = w.nation(nat).capital
	if cap >= 0 and w.s.setts[cap].owner == nat: return w.s.setts[cap]
	var best := {}
	for t in w.s.setts: if t.owner == nat and (best.is_empty() or t.type > best.type): best = t
	return best

# ---------------------------------------------------------------- who sits
static func office(w: World, nat: int, k: String) -> Dictionary: return Court.seat(w, nat, k)
static func seal(w: World) -> Dictionary: # the seat you hold now, or nothing
	var q: Dictionary = w.s.get("seal", {})
	return q if not q.is_empty() and not q.has("ended") and q.nation == w.s.player_nation else {}
static func holds(w: World, k: String) -> bool: return seal(w).get("office", "") == k
static func suspended(w: World) -> bool: return w.s.get("warrant", 70.0) < 20.0 # the Assize takes the warrant back, and the seal rests on it
static func may_sign(w: World, k: String) -> bool: return holds(w, k) and not suspended(w)

static func person(w: World, salt: Variant) -> String:
	var r := roll(w, salt)
	return "%s %s" % [World._FIRST[r.randi() % World._FIRST.size()], World._LAST[r.randi() % World._LAST.size()]]
static func fill(w: World, nat: int, k: String, name_ := "") -> Dictionary: # somebody new, whom nobody at the table owes anything
	var q := office(w, nat, k)
	if not q.has("you") and not q.has("vacant"): Court.of(w, nat).get_or_add("former", []).push_front({"name": q.name, "seat": k, "regard": q.regard, "temper": q.temper})
	q.name = name_ if name_ != "" else person(w, [nat, k, w.s.hour])
	q.regard = 0.0
	q.asked = false
	q.done = -999.0
	q.temper = roll(w, [nat, k, w.s.hour, "temper"]).randf_range(-0.25, 0.25)
	q.erase("vacant")
	q.erase("you")
	if k == "Marshal": w.nation(nat).marshal = q.name
	return q
static func vacate(w: World, nat: int, k: String, why: String, days := 10.0, deputy := "") -> void:
	var q := office(w, nat, k)
	if q.has("vacant"): return
	Court.of(w, nat).get_or_add("former", []).push_front({"name": q.name, "seat": k, "regard": q.regard, "temper": q.temper})
	q["vacant"] = {"since": w.s.hour, "until": w.s.hour + days * 24.0, "why": why, "was": q.name}
	q.name = deputy if deputy != "" else person(w, [nat, k, w.s.hour, "deputy"])
	q.regard = 0.0

## You take the seat. The seal stays with the office: nothing about it is yours but the use.
static func sit(w: World, nat: int, k: String, name_: String, sponsor: String, emergency := false, days := 0.0) -> Dictionary:
	var q := office(w, nat, k)
	var deputy: String = q.name if q.has("vacant") else person(w, [nat, k, w.s.hour, "deputy"])
	if not q.has("vacant"): Court.of(w, nat).get_or_add("former", []).push_front({"name": q.name, "seat": k, "regard": q.regard, "temper": q.temper})
	q.erase("vacant")
	q["you"] = true
	q.name = name_
	q.regard = 0.0
	if k == "Marshal": w.nation(nat).marshal = name_
	if w.s.has("seal"): w.s.get_or_add("old_seals", []).push_front(w.s.seal)
	w.s["seal"] = {"id": w._id(), "nation": nat, "office": k, "since": w.s.hour, "until": w.s.hour + (days if days > 0.0 else charter(w, nat).term) * 24.0, "sponsor": sponsor, "deputy": deputy, "credit": 0,
		"instruct": "relief", "emergency": emergency, "kept": 0, "lost": 0, "missed": 0, "record": [], "name": name_, "next": w.s.hour + 48.0}
	note(w, "Sworn in as %s, on the word of %s%s." % [k, sponsor, ", under the emergency clause" if emergency else ""])
	return w.s.seal
static func note(w: World, text: String) -> void: # the public account of your time in office
	var q: Dictionary = w.s.get("seal", {})
	if q.is_empty(): return
	q.record.push_front({"h": w.s.hour, "text": text})
	if q.record.size() > 24: q.record.pop_back()

## The seat is over. What was signed before word of it arrives is still good; anything that would be read later is not.
static func rise(w: World, why: String, to := "") -> void:
	var q: Dictionary = w.s.get("seal", {})
	if q.is_empty() or q.has("ended"): return
	note(w, why)
	q["ended"] = w.s.hour
	q["why"] = why
	var from := hall(w, q.nation)
	for o in w.s.get("writs", []): if o.state == "riding" and o.by == "seal":
		var stop: float = Post.due(w, from.pos, _desk(w, o)) if not from.is_empty() else w.s.hour
		if o.due > stop: o["stop"] = stop
	for m in Court.of(w, q.nation).get("docket", []).duplicate(): if m.kind in ["confirm", "recall"]: Court.of(w, q.nation).docket.erase(m)
	if not w.nation(q.nation).has("fallen"): fill(w, q.nation, q.office, to if to != "" else q.deputy)

# ---------------------------------------------------------------- the table and what is on it
static func docket(w: World, nat: int) -> Array: return Court.of(w, nat).get_or_add("docket", [])
static func reserve(w: World, nat: int) -> Dictionary: # the store set aside, while it lasts
	var q: Dictionary = Court.of(w, nat).get("reserve", {})
	return q if not q.is_empty() and q.loads > 0 and w.s.hour < q.until and w.s.setts[q.sid].owner == nat else {}
static func held(w: World, sid: int) -> float: # grain in this place that nobody else may load
	var all: Dictionary = w.s.get("courts", {})
	var nat: int = w.s.setts[sid].owner
	if not all.has(nat) or not all[nat].has("reserve"): return 0.0
	return Logistics.CARGO.relief if reserve(w, nat).get("sid", -1) == sid else 0.0
static func unspoken(w: World, nat: int) -> int: # loads that no rider is already on his way to claim
	return reserve(w, nat).get("loads", 0) - w.s.get("writs", []).filter(func(o): return o.nation == nat and o.kind == "grain" and o.state == "riding" and o.by == "seal").size()
static func keeper(w: World, sid: int) -> String: # who has the key of the granary
	var list: Array = Folk.town(w, sid).people.filter(func(p): return p.state == "here" and p.sid == sid and p.age > 17)
	for k in ["clerk", "miller", "chandler", "baker"]: for p in list: if p.trade == k: return p.name
	return list[0].name if not list.is_empty() else "the reeve"
static func stores(w: World, nat: int) -> Array: # places that could be asked to set grain aside, fullest first
	var list: Array = w.s.setts.filter(func(t): return t.owner == nat and t.battle < 0 and not t.has("siege") and t.food >= Logistics.CARGO.relief + 24.0)
	list.sort_custom(func(a, b): return a.food > b.food)
	return list

## Puts something before the council. Sits the next forenoon but one, or within hours when it cannot wait.
static func lay(w: World, nat: int, kind: String, data := {}, by := "you", urgent := false) -> Dictionary:
	var at: float = w.s.hour + 12.0 if urgent else (floorf((w.s.hour + 14.0) / 24.0) + 1.0) * 24.0 + 10.0
	var m := {"id": w._id(), "kind": kind, "by": by, "h": w.s.hour, "sits": at, "round": 1, "lean": {}, "state": "open"}
	m.merge(data)
	docket(w, nat).append(m)
	return m
static func same(w: World, nat: int, kind: String, sid := -1) -> bool: return docket(w, nat).any(func(m): return m.kind == kind and m.get("sid", -1) == sid)
static func yours(w: World) -> Dictionary: # the one matter of yours they are hearing
	for m in docket(w, w.s.player_nation): if m.get("yours", false): return m
	return {}
static func title(w: World, m: Dictionary) -> String:
	var at: String = w.s.setts[m.sid].name if m.get("sid", -1) >= 0 else ""
	return {"reserve": "Set %d loads of grain aside at %s" % [LOADS, at], "relief": "Send a relief train to %s" % at, "defend": "Send a host to relieve %s" % at, "attack": "March on %s" % at,
		"appoint": "Lend you the seal of the %s" % m.get("office", ""), "confirm": "Keep you as %s, or seat %s" % [m.get("office", ""), m.get("rival", "")], "recall": "Take back the seal of the %s" % m.get("office", "")}[m.kind]
static func terms(w: World, nat: int, m: Dictionary) -> String: # cost, how long, who signs and who carries it out
	match m.kind:
		"reserve": return "%s keeps the key at %s. The Steward may then send up to %d loads of %d, one at a time, until the season is out. Nothing leaves the store until a load is called for, and nobody else may load the last %d." % [keeper(w, m.sid), w.s.setts[m.sid].name, LOADS, Logistics.CARGO.relief, Logistics.CARGO.relief]
		"relief": return "One load of %d from the nearest store that can spare it. The wagons still have to get there." % Logistics.CARGO.relief
		"defend": return "The nearest rested host goes. Its captain may refuse if it is not fit to march."
		"attack": return "The strongest free host near it musters. Its captain may refuse a wall they cannot take."
		"appoint": return "Sponsor: %s. A borrowed seal: %d days, one voice, no title, nothing your children can have." % [m.sponsor, charter(w, nat).term]
		"confirm": return "%s stands against you. You take no part in the vote." % m.rival
	return "Laid by %s. You take no part in the vote." % m.by

## How each voice leans on a motion, and why: [{seat, name, vote (-1..1), why, weight, says (1, 0, -1), you, regard}]
static func voices(w: World, nat: int, m: Dictionary) -> Array:
	var c := Court.of(w, nat)
	var out: Array = Court.votes(w, nat, m.kind, m.sid) if m.kind in ["attack", "defend"] else []
	if out.is_empty(): for q in c.seats: out.append(_view(w, nat, m, q))
	for k in charter(w, nat).delegates: out.append(_delegate(w, nat, m, k))
	for v in out:
		v["weight"] = weight(w, nat, v.seat)
		var q: Dictionary = office(w, nat, v.seat) if v.seat in Court.SEATS else {}
		if q.has("you"):
			v["you"] = true
			v.merge(_yours(w, m), true)
			continue
		v.vote = clampf(v.vote + m.lean.get(v.seat, 0.0) + m.get("argued", 0.0), -1.0, 1.0)
		v["says"] = 1 if v.vote > 0.04 else -1 if v.vote < -0.04 else 0
	return out
static func _yours(w: World, m: Dictionary) -> Dictionary: # what will be read out in your name
	if m.kind in ["confirm", "recall"]: return {"vote": 0.0, "says": 0, "why": "You stand aside.", "aside": true}
	if suspended(w): return {"vote": 0.0, "says": 0, "why": "The Assize has your warrant. Your chair is empty."}
	var q: Dictionary = m.get("mine", {})
	if not q.is_empty() and q.due <= maxf(m.sits, w.s.hour): return {"vote": float(q.vote), "says": q.vote, "why": "Your own voice." if q.here else "Your letter, read out by %s." % seal(w).deputy}
	var says: int = {"relief": 1 if m.kind in ["reserve", "relief", "defend"] else 0, "caution": -1 if m.kind == "attack" else 0}.get(seal(w).get("instruct", ""), 0)
	return {"vote": float(says), "says": says, "why": "%s, as you told them to." % seal(w).deputy if says != 0 else "Nobody has heard from you.", "proxy": true}

static func _need(w: World, nat: int) -> float: # how badly the worst-off besieged place of ours wants bread
	var worst := 0.0
	for t in w.s.setts: if t.owner == nat and (t.has("siege") or t.battle >= 0): worst = maxf(worst, 1.0 - t.food / (Logistics.STORAGE[t.type] * 0.7))
	return clampf(worst, 0.0, 1.0)
static func _service(w: World, nat: int) -> float: # what a seated Freehand has to show for it
	var q := seal(w)
	return clampf(q.kept * 0.14 - q.lost * 0.07 - q.missed * 0.1 - q.credit * 0.03, -0.6, 0.6) if not q.is_empty() and q.nation == nat else 0.0
static func _view(w: World, nat: int, m: Dictionary, q: Dictionary) -> Dictionary:
	var warrant: float = w.s.get("warrant", 70.0)
	var v := 0.0
	var why := ""
	var need := _need(w, nat)
	match m.kind:
		"reserve", "relief":
			var from: Dictionary = w.s.setts[m.sid] if m.kind == "reserve" else {}
			var full: float = from.food / Logistics.STORAGE[from.type] if not from.is_empty() else 0.6
			match q.seat:
				"Crown":
					v = 0.12 + need * 0.4
					why = "Our arms are carved over that gate." if need > 0.2 else "It costs nothing to be ready."
				"Marshal":
					v = need * 0.7 - 0.12
					why = "Hungry men open gates." if v > 0.0 else "My hosts eat from the same barns."
				"Chancellor":
					v = 0.06 + need * 0.2
					why = "It reads well abroad."
				"Steward":
					v = (full - 0.55) * 1.4 + need * 0.25
					why = "I have counted the sacks. It can be done." if v > 0.0 else "You are giving away what we eat in spring."
				"Justiciar":
					v = (warrant - 50.0) / 90.0
					why = "Three signatures and a numbered store. Good." if v > 0.0 else "And who signs for it? Them?"
				"Whisper":
					v = need * 0.5 - 0.1
					why = "I know what they are eating in there." if v > 0.0 else "A full store that everyone has voted on is a target."
				"Hearthkeeper":
					v = 0.55
					why = "Somebody will be warm because of it."
		"appoint":
			var there: bool = q.seat == m.office
			v = -0.2 + clampf((warrant - 60.0) / 110.0, -0.5, 0.3) * (2.0 if q.seat == "Justiciar" else 1.0) + m.get("credit", 0.0) + (0.28 if m.get("vacant", false) else -0.05)
			why = "They have done more for us than some who sit here." if v > 0.0 else "A Whole hand on the seal. My grandmother would have left the room."
			if there and not q.has("vacant"):
				v = -0.75
				why = "I am sitting in it."
		"confirm":
			v = 0.08 + _service(w, nat) + m.get("credit", 0.0) * 0.5 - (0.12 if seal(w).get("emergency", false) else 0.0) - (0.25 if m.get("original", false) else 0.0) + clampf((warrant - 60.0) / 160.0, -0.4, 0.2)
			why = "The wagons went where they said." if v > 0.0 and seal(w).get("kept", 0) > 0 else "They will do." if v > 0.0 else "%s was chosen properly." % m.rival if m.get("original", false) else "We lent it. Let us have it back."
		"recall":
			v = 0.05 - _service(w, nat) - clampf((warrant - 50.0) / 90.0, -0.5, 0.4)
			why = "Enough." if v > 0.0 else "What for?"
	var fond: float = q.temper * 0.6 + q.regard * 0.014
	return {"seat": q.seat, "name": q.name, "vote": v + (-fond if m.kind == "recall" else fond), "why": why, "regard": q.regard}
static func _delegate(w: World, nat: int, m: Dictionary, k: String) -> Dictionary:
	var towns: bool = not k in ["Shires", "Barns", "Families"]
	var mine: Array = w.s.setts.filter(func(t): return t.owner == nat and (t.type > 0) == towns)
	var fed := 0.0
	var mood := 0.0
	for t in mine:
		fed += t.food / Logistics.STORAGE[t.type] / mine.size()
		mood += t.get("mood", 0.5) / mine.size()
	var v := 0.0
	var why := ""
	match m.kind:
		"reserve", "relief":
			v = 0.15 + _need(w, nat) * 0.4 if towns else -0.1 + (fed - 0.5) * 1.2
			if m.kind == "reserve" and not towns and w.s.setts[m.sid].type == 0: v -= 0.25
			why = "It will be our turn one day." if v > 0.0 else "It is always our barns."
		"attack":
			v = (fed - 0.6) * 0.8 - Court.of(w, nat).weary * 0.8
			why = "Then be quick about it." if v > 0.0 else "Who brings in the harvest?" if not towns else "We are paying for the last one."
		"defend":
			v = 0.5
			why = "Go. Today."
		"recall":
			v = -_service(w, nat) - 0.05
			why = "They never came when it mattered." if v > 0.0 else "Leave them be. The carts ran."
		_:
			v = 0.05 + (mood - 0.45) * 0.4 + _service(w, nat) + m.get("credit", 0.0)
			why = "At least they have been outside." if v > 0.0 else "We asked for one of our own."
	return {"seat": k, "name": person(w, [nat, k]), "vote": clampf(v, -1.0, 1.0), "why": why, "regard": 0.0, "delegate": true}

## How it would go if they voted now: {yes, no, none, cast, quorum, carried, list, checked}
static func count(w: World, nat: int, m: Dictionary) -> Dictionary:
	var ch := charter(w, nat)
	var list := voices(w, nat, m)
	var t := {"yes": 0.0, "no": 0.0, "none": 0, "cast": 0, "quorum": ch.quorum, "list": list, "checked": false}
	for v in list:
		if v.says > 0: t.yes += v.weight
		elif v.says < 0: t.no += v.weight
		else: t.none += 1
		t.cast += int(v.says != 0)
	var share: float = t.yes / maxf(t.yes + t.no, 0.001)
	t["carried"] = t.cast >= t.quorum and share > (ch.bar if m.kind in ["appoint", "confirm"] else 0.5)
	if t.carried and ch.veto != "" and m.round < 2 and not m.kind in ["recall", "confirm"]: t.checked = list.any(func(v): return v.seat == ch.veto and v.says < 0)
	return t

# ---------------------------------------------------------------- your part
static func present(w: World, nat: int) -> bool: # in the town where they sit
	var t := hall(w, nat)
	return not t.is_empty() and w.s.get("fire", Vector2.INF).distance_to(t.pos) < World.radius(t) + 60.0
static func cast(w: World, m: Dictionary, vote: int, speech := 0.0) -> void: # -1, 0 or 1. By letter unless you are there; being there lets you argue it
	var nat: int = seal(w).nation
	var here := present(w, nat)
	m["mine"] = {"vote": vote, "here": here, "due": w.s.hour if here else Post.due(w, w.s.get("fire", hall(w, nat).pos), hall(w, nat).pos)}
	m["argued"] = vote * clampf(0.06 + speech * 0.012, 0.0, 0.25) if here else 0.0
static func press(m: Dictionary, seat: String, sense: int, much: float) -> bool: # ask one of them to think again. Once each: the second time is an insult
	if m.lean.has(seat): return false
	m.lean[seat] = sense * much
	return true
static func press_cost(w: World, nat: int, seat: String) -> int: return roundi((7.0 if seat in Court.SEATS and office(w, nat, seat).regard > 20.0 else 11.0) * w.diff().petition)

static func sponsor(w: World, nat: int, k: String) -> Dictionary: # whoever at the table thinks best of you, if anybody does
	var best := {}
	for q in Court.of(w, nat).seats: if not q.has("you") and not q.has("vacant") and q.seat != k and q.regard >= 10.0 and (best.is_empty() or q.regard > best.regard): best = q
	return best
static func seat_block(w: World, k: String) -> String: # why you cannot ask for this seat, or ""
	var nat: int = w.s.player_nation
	if w.nation(nat).has("own"): return "This is your own realm. The seven seats answer to you."
	if not seal(w).is_empty(): return "You hold a seal already."
	if w.s.get("warrant", 70.0) < 40.0: return "The Assize will not attest your warrant as it stands."
	if docket(w, nat).any(func(m): return m.kind == "appoint"): return "Your name is before them already."
	if w.s.hour < Court.of(w, nat).get("refused", -9999.0) + 24.0 * 8.0: return "They have said no. Give it a week."
	if sponsor(w, nat, k).is_empty(): return "Nobody at the table will put their name to yours. Bring one of them something they want."
	return ""
static func ask_seat(w: World, k: String, credit: float) -> Dictionary:
	if seat_block(w, k) != "": return {}
	var nat: int = w.s.player_nation
	return lay(w, nat, "appoint", {"office": k, "sponsor": sponsor(w, nat, k).name, "credit": credit, "vacant": office(w, nat, k).has("vacant")})

# ---------------------------------------------------------------- orders
static func _desk(w: World, o: Dictionary) -> Vector2: # who has to read it: the keeper of the store, or the captain in his camp
	if o.kind == "grain": return w.s.setts[o.source].pos
	var a := w.army(o.host)
	return a.pos if not a.is_empty() else hall(w, o.nation).get("pos", Vector2.ZERO)
static func _writ(w: World, nat: int, kind: String, dest: int, by: String, from: Vector2, data := {}) -> Dictionary:
	var o := {"id": w._id(), "nation": nat, "kind": kind, "dest": dest, "source": -1, "host": -1, "h": w.s.hour, "due": 0.0, "state": "riding", "by": by, "note": "", "convoy": -1}
	o.merge(data, true)
	o.due = Post.due(w, from, _desk(w, o))
	var all: Array = w.s.get_or_add("writs", [])
	all.push_front(o)
	if all.size() > 24: all.pop_back()
	return o

## The Steward's order: a load from the store the council set aside. The same wagons, road and dangers as any other relief.
static func grain_block(w: World, sid: int) -> String:
	if not holds(w, "Steward"): return "Only the Steward may open the reserve."
	if suspended(w): return "The Assize has your warrant. The seal is no use without it."
	var nat: int = w.s.player_nation
	if reserve(w, nat).is_empty(): return "The council has set nothing aside. Lay it before them."
	if unspoken(w, nat) < 1: return "Every load is spoken for."
	var q := reserve(w, nat)
	if q.sid == sid: return "The reserve is kept here."
	if w.s.get("writs", []).any(func(o): return o.nation == nat and o.kind == "grain" and o.dest == sid and o.state == "riding"): return "Your order is already on the road."
	return "" if not w.logistics.relief_plan(sid, nat, q.sid).is_empty() else relief_block(w, sid, nat, q.sid)
static func relief_block(w: World, sid: int, nat: int, source: int) -> String: # the same answer whoever asks for it
	var t: Dictionary = w.s.setts[sid]
	if t.owner != nat or w.besiegers(sid).is_empty() and not w.staged(w.battle(t.battle)): return "They are not under siege."
	if w.s.caravans.any(func(c): return c.dest == sid and c.nation == nat and c.kind == "relief"): return "A relief train is already on its way there."
	if source >= 0 and w.s.setts[source].food < Logistics.CARGO.relief + 24.0: return "%s is down to %d. A load is %d, and the place must keep some." % [w.s.setts[source].name, w.s.setts[source].food, Logistics.CARGO.relief]
	return "No road is open to them from there."
static func send_grain(w: World, sid: int) -> Dictionary:
	if grain_block(w, sid) != "": return {}
	var nat: int = w.s.player_nation
	return _writ(w, nat, "grain", sid, "seal", w.s.get("fire", hall(w, nat).pos), {"source": reserve(w, nat).sid})

## The Marshal's order: one rested host to the relief of a place of ours.
static func free_host(w: World, sid: int, nat: int, attack := false) -> Dictionary:
	var best := {}
	var bd := INF
	for a in w.s.armies:
		if a.nation != nat or a.get("patrol", false) or a.state != "idle" or a.loc == sid or a.men < World.ARMY_MAX * 0.45 or attack and a.rest > 0.0: continue
		if w.path_to(a.loc, sid, nat).is_empty(): continue
		var d: float = a.pos.distance_to(w.s.setts[sid].pos) - (a.men * 1.2 if attack else 0.0)
		if d < bd:
			bd = d
			best = a
	return best
static func host_block(w: World, sid: int) -> String:
	if not holds(w, "Marshal"): return "Only the Marshal may move a host."
	if suspended(w): return "The Assize has your warrant. The seal is no use without it."
	var nat: int = w.s.player_nation
	var t: Dictionary = w.s.setts[sid]
	if t.owner != nat: return "Your mandate ends at our own walls. Lay it before the council."
	if w.besiegers(sid).is_empty() and not w.staged(w.battle(t.battle)): return "They are not under siege."
	for o in w.s.get("writs", []): if o.by == "seal" and o.kind == "defend" and o.nation == nat:
		var a := w.army(o.host)
		if o.state == "riding" or o.state == "done" and not a.is_empty() and a.order == "defend" and a.target == o.dest: return "You have a host out already. One at a time."
	return "" if not free_host(w, sid, nat).is_empty() else "No rested host can reach them."
static func send_host(w: World, sid: int) -> Dictionary:
	if host_block(w, sid) != "": return {}
	var nat: int = w.s.player_nation
	return _writ(w, nat, "defend", sid, "seal", w.s.get("fire", hall(w, nat).pos), {"host": free_host(w, sid, nat).id})

static func _carry_out(w: World, o: Dictionary) -> void: # the rider has arrived, and somebody reads it
	var t: Dictionary = w.s.setts[o.dest]
	var ours: bool = o.nation == w.s.player_nation
	if o.has("stop"):
		_close(w, o, "revoked", "Your order to %s was handed back unopened. Word that you had lost the seal got there first." % t.name)
		return
	if o.kind == "grain":
		var store: Dictionary = w.s.setts[o.source]
		var who := keeper(w, o.source)
		if o.by == "seal" and reserve(w, o.nation).get("sid", -1) != o.source:
			_close(w, o, "refused", "%s at %s will not open the store: the council's leave has run out." % [who, store.name])
			return
		var plan := w.logistics.relief_plan(o.dest, o.nation, o.source)
		var c := w.logistics._send(plan.source, o.dest, "relief", plan.path) if not plan.is_empty() else {}
		if c.is_empty():
			_close(w, o, "refused", "%s at %s sends nothing to %s. %s" % [who, store.name, t.name, relief_block(w, o.dest, o.nation, o.source)])
			return
		c["writ"] = o.id
		o.convoy = c.id
		o.state = "done"
		if o.by == "seal":
			var q: Dictionary = Court.of(w, o.nation).reserve
			q.loads -= 1
			note(w, "%d food released at %s for %s. %d loads left." % [c.food, store.name, t.name, q.loads])
		o.note = "%s has opened the store. The wagons are out." % who
		if ours: w.log_event("council", "%s reads the seal at %s and opens the store. The wagons leave for %s." % [who, store.name, t.name], {"sid": o.dest, "good": true})
		return
	var a := w.army(o.host)
	var name_: String = a.get("captain", {}).get("name", "The captain")
	if a.is_empty() or a.state != "idle":
		_close(w, o, "refused", "The host you wanted for %s has marched already." % t.name)
		return
	var few: bool = o.kind == "attack" and (not w.at_war(t.owner, o.nation) or a.men * 1.6 < w.defence(o.dest))
	var tired: bool = o.kind == "attack" and (a.rest > 0.0 or a.supply < 49.0 or Morale.heart(a) < 0.3) # what the planners would not ask of them either
	if few or tired or o.kind == "defend" and (t.owner != o.nation or a.supply < 25.0):
		_close(w, o, "refused", "%s will not march on %s: %s" % [name_, t.name, "\"Come and count my men, and then count theirs.\"" if few else "\"They have not slept in a bed since the last one. Not yet.\"" if tired else "\"They have eaten their boots. Ask me in three days.\""])
		return
	if not w._order(a, o.kind, o.dest):
		_close(w, o, "refused", "%s can find no road to %s." % [name_, t.name])
		return
	w.s.petitions = w.s.petitions.filter(func(p): return p.nation != o.nation or p.kind != o.kind or p.sid != o.dest) # the plea has been answered
	o.state = "done"
	o.note = "The %s has its orders." % a.name
	if o.by == "seal": note(w, "The %s sent to %s." % [a.name, t.name])
	if ours: w.log_event("council", "%s has the order. The %s marches %s %s." % [name_, a.name, "on" if o.kind == "attack" else "to", t.name], {"sid": o.dest, "good": true})
static func _close(w: World, o: Dictionary, state: String, text: String) -> void:
	o.state = state
	o.note = text
	if o.nation == w.s.player_nation: w.log_event("council", text, {"sid": o.dest})

static func landed(w: World, c: Dictionary, safe: bool) -> void: # what became of the wagons, told once
	Breach.landed(w, c, safe)
	if not c.has("writ"): return
	var id: int = c.writ
	c.erase("writ")
	for o in w.s.get("writs", []): if o.id == id and o.state == "done":
		o.state = "landed" if safe else "lost"
		o.note = "The load reached %s." % w.s.setts[o.dest].name if safe else "The load for %s was lost on the road." % w.s.setts[o.dest].name
		var q := seal(w)
		if o.by == "seal" and not q.is_empty() and q.nation == o.nation:
			q["kept" if safe else "lost"] += 1
			note(w, o.note)
			if safe: for x in Court.of(w, o.nation).seats: if not x.has("you"): x.regard = minf(x.regard + (6.0 if x.seat == "Hearthkeeper" else 2.0), 100.0)

# ---------------------------------------------------------------- hour by hour
static func tick(w: World) -> void:
	var nat: int = w.s.player_nation
	var q: Dictionary = w.s.get("seal", {})
	if not q.is_empty() and not q.has("ended") and (q.nation != nat or w.nation(q.nation).has("fallen")): rise(w, "Gave up the seal with the pledge it rested on.")
	for o in w.s.get("writs", []).duplicate(): if o.state == "riding" and w.s.hour >= o.due: _carry_out(w, o)
	if not w.s.get("courts", {}).has(nat): return
	for m in docket(w, nat).duplicate():
		if w.s.hour > m.sits + 24.0: docket(w, nat).erase(m) # from before you left them. Nobody kept the paper
		elif w.s.hour >= m.sits: _sitting(w, nat, m)

static func _sitting(w: World, nat: int, m: Dictionary) -> void:
	var t := count(w, nat, m)
	var c := Court.of(w, nat)
	var q := seal(w)
	var said := "%d for, %d against" % [t.yes, t.no] + (", %d silent" % t.none if t.none > 0 else "")
	for v in t.list: if v.get("you", false) and not v.has("aside"):
		if v.says == 0:
			q.missed += 1
			note(w, "Absent from the vote: %s." % title(w, m))
		elif v.has("proxy"): q.credit += 1 # they are learning the work, and people are learning their name
	if t.checked or t.cast < t.quorum and m.round < 2:
		m.round += 1
		m.sits = w.s.hour + 48.0
		w.log_event("council", ("%s carried, and sent it back. They sit again in two days. (%s)" % [charter(w, nat).veto + " will not sign. The council had it", said]) if t.checked else "Too few would say either way. The council will take it up again in two days: %s. (%s)" % [title(w, m).to_lower(), said])
		return
	c.docket.erase(m)
	m["state"] = "carried" if t.carried else "dropped" if t.cast < t.quorum else "lost"
	m["tally"] = said
	m["voted"] = t.list.map(func(v): return [v.seat, v.says])
	m["at"] = w.s.hour
	var past: Array = c.get_or_add("past", [])
	past.push_front(m)
	if past.size() > 12: past.pop_back()
	var words := title(w, m)
	w.log_event("council", "%s: %s. (%s)" % [words, {"carried": "carried", "lost": "voted down", "dropped": "dropped for want of voices"}[m.state], said], {"good": t.carried, "sid": m.get("sid", -1)})
	_enact(w, nat, m, t.carried)

static func _enact(w: World, nat: int, m: Dictionary, carried: bool) -> void:
	var from := hall(w, nat)
	match m.kind:
		"appoint":
			if carried: sit(w, nat, m.office, m.get("name", "You"), m.sponsor)
			else: Court.of(w, nat)["refused"] = w.s.hour
		"confirm":
			var q := seal(w)
			if q.is_empty(): return
			if carried:
				q.until = w.s.hour + charter(w, nat).term * 24.0
				q.emergency = false
				q.credit = 0
				note(w, "Kept in office by a vote of the council.")
			else: rise(w, "The council seated %s instead." % m.rival, m.rival)
		"recall": if carried and not seal(w).is_empty(): rise(w, "Recalled by a vote of the council.")
		"reserve": if carried:
			Court.of(w, nat)["reserve"] = {"sid": m.sid, "loads": LOADS, "until": w.s.hour + SEASON}
		"relief": if carried:
			var plan := w.logistics.relief_plan(m.sid, nat)
			if plan.is_empty(): w.log_event("council", "Nothing leaves for %s. %s" % [w.s.setts[m.sid].name, relief_block(w, m.sid, nat, -1)], {"sid": m.sid})
			else: _writ(w, nat, "grain", m.sid, "council", from.pos, {"source": plan.source.id})
		"attack", "defend": if carried:
			var a := free_host(w, m.sid, nat, m.kind == "attack")
			if a.is_empty(): w.log_event("council", "The council has voted it, and no host is free to do it.", {"sid": m.sid})
			else: _writ(w, nat, m.kind, m.sid, "council", from.pos, {"host": a.id})

static func dawn(w: World) -> void:
	var day := int(w.s.hour / 24.0)
	var turn: bool = day % 24 == 0
	for n in Realms.living(w):
		var c := Court.of(w, n.id)
		var ch := charter(w, n.id)
		var ours: bool = n.id == w.s.player_nation
		if turn and ch.weights.has("chair") and c.has("reserve"): # the new chair signs nothing the old one signed
			if ours and c.reserve.loads > 0: w.log_event("council", "The chair passes to the %s. What was set aside under the last one goes back to the common store." % chair(w, n.id))
			c.erase("reserve")
		var held_: int = w.s.setts.filter(func(t): return t.owner == n.id).size()
		if turn and Court.of(w, n.id).get("charter", "") == "iron":
			if held_ < c.get("ground", held_) and not office(w, n.id, "Crown").has("you"):
				var was: String = office(w, n.id, "Crown").name
				fill(w, n.id, "Crown")
				if ours: w.log_event("council", "The captains have voted. %s lost ground and is Dominar no longer. %s is." % [was, office(w, n.id, "Crown").name])
			c["ground"] = held_
		for q in c.seats:
			if q.has("vacant"):
				if w.s.hour >= q.vacant.until and not docket(w, n.id).any(func(m): return m.kind == "appoint" and m.office == q.seat):
					var acting: String = q.name
					fill(w, n.id, q.seat, acting)
					if ours: w.log_event("council", "%s is confirmed as %s." % [acting, q.seat])
			elif not q.has("you") and roll(w, ["vacancy", n.id, q.seat, day]).randf() < 1.0 / 380.0: # one empty chair in every seven or eight weeks
				var was: String = q.name
				var why: String = ["died in the night, at a good age", "has been thrown by a horse and will not sit again", "has gone home to bury a brother, and stayed", "was found out, and has resigned for their health"][roll(w, ["why", n.id, day]).randi() % 4]
				vacate(w, n.id, q.seat, why)
				if ours: w.log_event("council", "%s, the %s, %s. %s keeps the seal until the council chooses." % [was, q.seat, why, q.name])
	var q := seal(w)
	if q.is_empty(): return
	var nat: int = q.nation
	if w.s.get("warrant", 70.0) <= 0.0:
		rise(w, "Struck off by the Assize.")
		w.log_event("council", "Your warrant is gone, and the seal with it. %s has your chair." % q.deputy)
		return
	if w.s.hour >= q.until - 48.0 and not docket(w, nat).any(func(m): return m.kind in ["confirm", "recall"]):
		lay(w, nat, "confirm", {"office": q.office, "rival": q.deputy}, "the charter")
		w.log_event("council", "Your term as %s is nearly out. The council votes on it, and %s is standing%s." % [q.office, q.deputy, ". They have done most of the work" if q.credit > 3 else ""])
	elif not docket(w, nat).any(func(m): return m.kind in ["confirm", "recall"]) and w.s.hour > q.since + 24.0 * 6.0:
		var sum := 0.0
		for x in Court.of(w, nat).seats: if not x.has("you"): sum += x.regard
		if sum / 6.0 < -20.0 or q.missed >= 4 + q.kept:
			var worst: Dictionary = Court.of(w, nat).seats.filter(func(x): return not x.has("you")).reduce(func(a, b): return a if a.regard <= b.regard else b)
			q.missed = 0
			lay(w, nat, "recall", {"office": q.office}, worst.name)
			w.log_event("council", "%s, the %s, has moved to take back your seal." % [worst.name, worst.seat])
	if w.s.hour >= q.next:
		q.next = w.s.hour + ROUND
		_business(w, nat)

static func _business(w: World, nat: int) -> void: # what the others bring to the table, from how things stand
	if docket(w, nat).any(func(m): return m.kind in ["relief", "attack", "defend", "reserve"]): return
	var hungry: Array = w.s.setts.filter(func(t): return t.owner == nat and t.has("siege") and t.food < Logistics.STORAGE[t.type] * 0.55)
	hungry.sort_custom(func(a, b): return a.food / Logistics.STORAGE[a.type] < b.food / Logistics.STORAGE[b.type])
	var m := {}
	for t in hungry: if m.is_empty() and not w.logistics.relief_plan(t.id, nat).is_empty(): m = lay(w, nat, "relief", {"sid": t.id}, office(w, nat, "Hearthkeeper").name)
	if m.is_empty():
		for o in w.options(nat): if m.is_empty() and o.kind == "attack" and o.ratio > 1.15 and not free_host(w, o.sid, nat, true).is_empty(): m = lay(w, nat, "attack", {"sid": o.sid}, office(w, nat, "Marshal").name if not holds(w, "Marshal") else office(w, nat, "Crown").name)
	if m.is_empty() and reserve(w, nat).is_empty() and not stores(w, nat).is_empty() and not holds(w, "Steward"): m = lay(w, nat, "reserve", {"sid": stores(w, nat)[0].id}, office(w, nat, "Steward").name)
	if not m.is_empty(): w.log_event("council", "Before the council: %s. Moved by %s. They vote in %d hours." % [title(w, m).to_lower(), m.by, m.sits - w.s.hour], {"sid": m.get("sid", -1)})
