class_name Houses extends RefCounted
## What is behind every door of a town, and who. All of it follows from the seed and the plan of the place; only what has been changed is kept:
## sett.houses = {number: {lock: grades added, robbed: hour, did: {act: hour}, key, cleared: hour, seen}}. A number is a plot of the plan, or from FAR on a place with a trade of its own.
const FAR := 1000
const SEATS := {"hall": FAR, "merchant": FAR + 1, "trainer": FAR + 2, "keep": FAR + 3}
const AGAIN := 240.0         # hours before a place has anything in it again
const WAR := 72.0            # and before the same kind of harm can be done to the same town
## name, lock, hours in which anybody may walk in, and the rooms of each floor from the street up
const KINDS := {
	"home": {"name": "house", "lock": 1, "floors": [["hall", "kitchen"], ["bedroom", "study"]]},
	"tall": {"name": "tall house", "lock": 2, "floors": [["hall", "kitchen", "store"], ["parlour", "study"], ["bedroom", "bedroom"]]},
	"hovel": {"name": "one-room house", "lock": 0, "floors": [["hovel"]]},
	"shop": {"name": "shop", "lock": 2, "floors": [["shop", "stockroom"], ["bedroom", "study"]]},
	"workshop": {"name": "workshop", "lock": 2, "open": [8.0, 17.5], "floors": [["workroom", "stockroom"], ["bedroom"]]},
	"guildhall": {"name": "guild workshop", "lock": 3, "open": [8.0, 17.5], "floors": [["workroom", "workroom", "stockroom", "office"]]},
	"barn": {"name": "barn", "lock": 0, "floors": [["barn"]]},
	"warehouse": {"name": "warehouse", "lock": 2, "floors": [["bays", "bays", "office"]]},
	"barracks": {"name": "barracks", "lock": 3, "floors": [["dormitory", "armoury", "guardroom"]]},
	"chapel": {"name": "chapel", "lock": 1, "open": [6.0, 20.0], "floors": [["nave", "vestry"]]},
	"temple": {"name": "temple", "lock": 1, "open": [6.0, 20.0], "floors": [["nave", "vestry", "almonry"]]},
	"exchange": {"name": "exchange", "lock": 3, "open": [9.0, 17.0], "floors": [["counting", "office", "strongroom"]]},
	"hall": {"name": "hall", "lock": 3, "floors": [["court", "office", "treasury"]]},
	"store": {"name": "back of the shop", "lock": 2, "floors": [["shop", "stockroom"]]},
	"school": {"name": "school", "lock": 2, "floors": [["floor", "study"]]},
	"keep": {"name": "keep", "lock": 4, "floors": [["guardroom", "armoury"], ["maproom", "office"]]}}
const USES := {"house": "home", "hovel": "hovel", "shop": "shop", "workshop": "workshop", "barn": "barn", "warehouse": "warehouse", "barracks": "barracks", "temple": "temple", "chapel": "chapel", "merchants": "exchange", "crafts": "guildhall", "yard": "guildhall"}
const LIVES := {"shop": ["brewer", "weaver", "chandler", "baker"], "workshop": ["smith", "mason", "tanner"], "hovel": ["widow", "carter", "fisher"], "home": ["miller", "healer", "clerk", "watch", "carter", "fisher", "widow", "mason"]}
const TROUBLES := {
	"squatters": "Three planks over the door, and somebody has taken two of them down again.",
	"smugglers": "Nobody has lived here for years, and the hinges are oiled.",
	"gang": "There is a chalk mark by the door. People cross the street to walk past it.",
	"bones": "The windows are bricked up from the inside.",
	"hiding": "It is empty. Somebody inside is trying very hard not to cough."}
const PLOTS_KEPT := ["home", "tall", "hovel", "workshop", "warehouse"] # what can stand empty

static func kind_of(p: Dictionary) -> String:
	var k: String = USES.get(p.use, "")
	return "tall" if k == "home" and p.floors >= 3 else k
static func recs(t: Dictionary) -> Dictionary: return t.get("houses", {})
static func rec(t: Dictionary, i: int) -> Dictionary: return recs(t).get(i, {}) # to look at
static func own(t: Dictionary, i: int) -> Dictionary: return t.get_or_add("houses", {}).get_or_add(i, {}) # to write in
static func did(t: Dictionary, i: int, act: String) -> float: return rec(t, i).get("did", {}).get(act, -9999.0)
static func note(w: World, t: Dictionary, i: int, act: String) -> void: own(t, i).get_or_add("did", {})[act] = w.s.hour

## Where the named households live: {household: plot}. By trade, near each other or not, always the same.
static func addresses(w: World, t: Dictionary, plan: TownPlan) -> Dictionary:
	var out := {}
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, t.id, "addresses"])
	var free := {}
	for i in plan.plots.size():
		var k := kind_of(plan.plots[i])
		if k != "": free.get_or_add("home" if k == "tall" else k, []).append(i)
	for hh in Folk.town(w, t.id).homes:
		var want: Array = LIVES.keys().filter(func(k): return hh.trade in LIVES[k])
		if hh.trade == "clerk": want.append("home")
		for k in want + ["home", "hovel", "shop", "workshop"]:
			var list: Array = free.get(k, [])
			if list.is_empty(): continue
			out[hh.id] = list.pop_at(r.randi() % list.size())
			break
	return out

## Everything about one address. `homes`: addresses() turned round, {plot: household}.
static func of(w: World, t: Dictionary, plan: TownPlan, i: int, homes: Dictionary) -> Dictionary:
	var h := {"i": i, "sid": t.id, "seed": hash([w.s.seed, t.id, i, "house"]), "hh": homes.get(i, -1), "trouble": ""}
	if i >= FAR:
		h.merge({"kind": {0: "hall", 1: "store", 2: "school", 3: "keep"}[i - FAR], "w": [11.0, 9.0, 8.0, 13.0][i - FAR], "d": [9.0, 8.0, 8.0, 12.0][i - FAR], "floors": 1, "ward": -1})
	else:
		var p: Dictionary = plan.plots[i]
		h.merge({"kind": kind_of(p), "w": p.w, "d": p.d, "floors": p.floors, "ward": p.ward})
	var r := RandomNumberGenerator.new()
	r.seed = h.seed
	var luck := r.randf()
	h["family"] = World._LAST[r.randi() % World._LAST.size()]
	h["trade"] = {"shop": ["chandler", "draper", "baker", "bookseller", "glover"], "workshop": ["cooper", "smith", "potter", "saddler", "joiner"], "hovel": ["porter", "washerwoman", "rag-picker", "ditcher"]}.get(h.kind, ["clerk", "carter", "notary", "seamstress", "retired soldier", "midwife"])[r.randi() % 4]
	if h.hh >= 0:
		var hh: Dictionary = Folk.town(w, t.id).homes[h.hh]
		h.family = hh.name
		h.trade = hh.trade
		if hh.get("gone", false): h.trouble = "squatters" if luck < 0.5 else "hiding"
	elif h.kind in PLOTS_KEPT and luck < 0.07 + maxf(0.5 - t.get("mood", 0.5), 0.0) * 0.12 + (0.05 if h.kind == "hovel" else 0.0):
		h.trouble = ["squatters", "smugglers", "bones", "hiding", "gang"][r.randi() % 5]
		if h.trouble == "gang" and Lanes.grip(t) == 0: h.trouble = "squatters"
	if h.trouble != "" and rec(t, i).get("cleared", -9999.0) > w.s.hour - 24.0 * 60.0: h.trouble = "quiet" # nobody has moved in again yet
	h["grade"] = clampi(KINDS[h.kind].lock + (1 if h.kind in ["home", "shop"] and h.floors > 2 else 0) + rec(t, i).get("lock", 0), 0, Locks.TOP) if h.trouble == "" else 0
	h["cellar"] = h.trouble in ["smugglers", "gang", "bones"] or h.trouble == "" and h.kind in ["tall", "shop", "exchange", "temple"] and luck > 0.45
	return h

static func title(w: World, t: Dictionary, h: Dictionary) -> String: # what is said at the door
	if h.trouble == "quiet": return "an empty house"
	if h.trouble != "": return "a boarded-up house" if h.trouble != "smugglers" else "a shuttered house"
	match h.kind:
		"hall": return ["the reeve's house", "the town hall", "the war council's hall"][t.type]
		"store": return "the back of %s's shop" % t.merchant.get_slice(" ", 0)
		"school": return "the school of %s" % DB.SKILL_NAMES[t.trainer.skill]
		"keep": return "the keep"
		"home", "tall", "hovel", "shop", "workshop":
			var what: String = {"home": "house", "tall": "tall house", "hovel": "one room"}.get(h.kind, h.kind)
			if h.hh >= 0 or t.has("book"): return "the %s%s %s" % [h.family, "'" if h.family.ends_with("s") else "s'", what]
			return "%s %s's %s" % ["an" if h.trade.left(1) in "aeiou" else "a", h.trade, what]
	return ("an " if KINDS[h.kind].name.left(1) in "aeiou" else "a ") + KINDS[h.kind].name

static func public(h: Dictionary, hour: float) -> bool: # may anybody walk in now?
	var q: Array = KINDS[h.kind].get("open", [])
	return h.trouble == "" and not q.is_empty() and fmod(hour, 24.0) >= q[0] and fmod(hour, 24.0) < q[1]

## Who is in: [{pid or -1, name, trade, asleep, guard, room}]
static func inside(w: World, t: Dictionary, h: Dictionary) -> Array:
	var out := []
	if h.trouble != "": return out
	var hour := fmod(w.s.hour, 24.0)
	var night: bool = hour >= 22.0 or hour < 6.5
	var work: bool = hour >= 8.0 and hour < 18.0
	var r := RandomNumberGenerator.new()
	r.seed = hash([h.seed, int(w.s.hour / 24.0)])
	var put := func(name_: String, trade: String, room: String, asleep: bool, guard := false, pid := -1) -> void: out.append({"pid": pid, "name": name_, "trade": trade, "asleep": asleep, "guard": guard, "room": room})
	var first := func() -> String: return World._FIRST[r.randi() % World._FIRST.size()]
	match h.kind:
		"home", "tall", "hovel", "shop", "workshop":
			var bed: String = {"hovel": "hovel"}.get(h.kind, "bedroom")
			var at_work: String = {"shop": "shop", "workshop": "workroom"}.get(h.kind, "")
			var people := []
			if h.hh >= 0:
				for p in Folk.town(w, t.id).people: if p.hh == h.hh and p.state == "here" and p.age > 12: people.append([p.name, p.trade, p.id])
			else:
				for k in 1 + r.randi() % (2 if h.kind != "tall" else 3): people.append(["%s %s" % [first.call(), h.family], h.trade if k == 0 else "of the household", -1])
			for k in people.size():
				var q: Array = people[k]
				if night: put.call(q[0], q[1], bed, true, false, q[2])
				elif work and k == 0 and at_work != "": put.call(q[0], q[1], at_work, false, false, q[2])
				elif work and r.randf() < 0.72: continue # out, like everybody else
				else: put.call(q[0], q[1], ["kitchen", "hall", "hovel", "stockroom"][["home", "tall", "hovel"].find(h.kind) if h.kind in ["home", "tall"] else 2 if h.kind == "hovel" else 3], false, false, q[2])
		"guildhall": if work: for k in 2: put.call("%s %s" % [first.call(), World._LAST[r.randi() % World._LAST.size()]], ["mason", "smith", "joiner"][r.randi() % 3], "workroom", false)
		"warehouse": put.call("%s %s" % [first.call(), h.family], "watchman" if not work else "storekeeper", "bays", night and r.randf() < 0.45)
		"barracks":
			for k in 3: put.call(first.call(), "soldier", "dormitory" if night else "guardroom", night, true)
			put.call(first.call(), "sergeant", "guardroom", false, true)
		"chapel", "temple": if not night: put.call("%s %s" % [first.call(), h.family], "keeper of the lamp", "nave", false)
		"exchange":
			if work: for k in 2: put.call("%s %s" % [first.call(), World._LAST[r.randi() % World._LAST.size()]], "clerk", "counting", false)
			put.call(first.call(), "guard", "counting", false, true)
		"hall": put.call(first.call(), "guard", "court", false, true)
		"store": if night: put.call(t.merchant, "merchant", "stockroom", true)
		"keep":
			for k in 2: put.call(first.call(), "guard", "guardroom", false, true)
			put.call(first.call(), "guard", "maproom", night, true)
	return out

# ---------------------------------------------------------------- what can be done there
## text: on the button. secs: with your hands full. bad: something nobody may see. again: hours before it can be done here again, or for "town" anywhere in town.
const ACTS := {
	"chest": {"text": "Go through the chest", "secs": 3.0, "bad": true}, "strongbox": {"text": "Empty the strongbox", "secs": 2.5, "bad": true, "lock": 3},
	"letters": {"text": "Read what is on the desk", "secs": 2.5, "bad": true}, "leave": {"text": "Leave 15 gold on the table", "secs": 1.0, "bad": false, "again": 72.0},
	"till": {"text": "Empty the till", "secs": 2.0, "bad": true}, "stock": {"text": "Take something from the shelves", "secs": 2.5, "bad": true}, "ledger": {"text": "Read the ledger", "secs": 3.0, "bad": true},
	"study": {"text": "Look at how it is made", "secs": 3.0, "bad": false}, "tools": {"text": "Take the good tools", "secs": 2.0, "bad": true}, "spoil": {"text": "File through what is meant for the garrison", "secs": 4.5, "bad": true, "foe": true, "again": WAR, "town": true},
	"sacks": {"text": "Shoulder two sacks of grain", "secs": 2.5, "bad": true}, "damp": {"text": "Let the damp in", "secs": 4.0, "bad": true, "foe": true, "again": WAR, "town": true}, "bills": {"text": "Read where the wagons go", "secs": 3.0, "bad": true, "foe": true},
	"roster": {"text": "Read the duty roster", "secs": 3.0, "bad": true, "foe": true}, "strings": {"text": "Cut the bowstrings", "secs": 4.0, "bad": true, "foe": true, "again": WAR, "town": true}, "coat": {"text": "Take a guard's coat", "secs": 2.0, "bad": true},
	"candle": {"text": "Light a candle", "secs": 1.0, "bad": false, "again": 20.0}, "box": {"text": "Empty the poor box", "secs": 2.0, "bad": true}, "names": {"text": "Read the book of names", "secs": 3.0, "bad": false},
	"figure": {"text": "Change one figure in the army's account", "secs": 4.0, "bad": true, "foe": true, "again": WAR, "town": true}, "vault": {"text": "Empty the strongroom", "secs": 4.0, "bad": true, "lock": 4},
	"roll": {"text": "Burn the tax roll", "secs": 3.0, "bad": true, "again": 480.0, "town": true}, "seal": {"text": "Write a letter, and use the seal", "secs": 4.5, "bad": true, "foe": true, "again": WAR, "town": true},
	"master": {"text": "Read the master's own book", "secs": 4.0, "bad": true, "again": 720.0}, "hay": {"text": "Sleep in the hay", "secs": 1.0, "bad": false, "again": 0.0},
	"map": {"text": "Copy the map on the table", "secs": 4.0, "bad": true, "foe": true}, "bar": {"text": "Saw through the bar of the postern", "secs": 5.0, "bad": true, "foe": true, "again": 120.0, "town": true},
	"cache": {"text": "Open it", "secs": 2.0, "bad": false, "again": 1440.0}}

static func block(w: World, t: Dictionary, h: Dictionary, act: String, hero: Dictionary) -> String: # why not, or ""
	var a: Dictionary = ACTS[act]
	if a.get("foe", false) and not w.at_war(t.owner, w.s.player_nation): return "none of our business"
	var last: float = t.get("harm", {}).get(act, -9999.0) if a.get("town", false) else did(t, h.i, act)
	if w.s.hour < last + a.get("again", AGAIN): return "nothing left to do here"
	match act:
		"leave": if hero.gold < 15: return "you have not got 15 gold"
		"sacks":
			if hero.get("grain", 0) > 40: return "you cannot carry more grain"
			if t.food < 40.0: return "there is hardly anything here"
		"damp": if t.food < 40.0: return "there is hardly anything here"
	if act in Swag.LIFTS and Swag.full(hero): return "your arms are full"
	return ""

## Does it. Returns {text, good (Color hint), gold, goods, worth, mark: [kind, text for the record], honour, mood, xp: [skill, much], influence, grain, sleep, item, potion}
static func act(w: World, t: Dictionary, h: Dictionary, what: String, hero: Dictionary) -> Dictionary:
	var a: Dictionary = ACTS[what]
	if a.get("town", false): t.get_or_add("harm", {})[what] = w.s.hour
	note(w, t, h.i, what)
	var r := Chamber.roll(w, ["house", t.id, h.i, what, int(w.s.hour / 24.0)])
	var hh: Dictionary = Folk.town(w, t.id).homes[h.hh] if h.hh >= 0 else {}
	var rich: float = {"hovel": 0.25, "home": 0.8, "tall": 1.9, "shop": 1.3, "exchange": 2.4, "hall": 1.8, "store": 1.5, "keep": 1.6}.get(h.kind, 1.0) * (0.8 + 0.25 * t.type)
	var o := {"text": "", "gold": 0.0, "goods": [], "worth": 0.0}
	match what:
		"chest":
			o.gold = minf(maxf(hh.purse, 0.0) * 0.5, 60.0) if h.hh >= 0 else r.randf_range(6, 26) * rich
			if rich > 0.5 or r.randf() < 0.3: o.goods.append(Swag.find(w, t, "home", r, rich))
			if rich > 1.6: o.goods.append(Swag.find(w, t, "home", r, rich))
			o.text = "Winter blankets, and under them what they were saving"
			if h.kind == "hovel": o.merge({"text": "Four coins in a stocking. You know what it cost to put them there", "honour": -4.0}, true)
		"strongbox":
			o.gold = r.randf_range(35, 70) * rich
			o.goods.append(Swag.find(w, t, "fine", r, rich))
			o.text = "They will have thought it was safe"
		"till":
			o.gold = r.randf_range(18, 40) * rich
			o.text = "Mostly copper. Enough of it"
		"stock":
			o.goods.append(Swag.find(w, t, "shop", r, rich))
			o.text = "You take the one that was put away for somebody"
			if h.kind == "store": o["item"] = true
		"tools":
			o.goods.append(Swag.find(w, t, "tools", r, rich))
			o.text = "Worn to one person's hand"
		"vault":
			o.gold = r.randf_range(130, 230) * (0.7 + 0.3 * t.type)
			for k in 2: o.goods.append(Swag.find(w, t, "fine", r, 2.4))
			o.text = "It is very quiet in here, and very yellow"
		"cache":
			o.gold = r.randf_range(35, 80) * (1.0 + 0.4 * t.type)
			o.goods.append(Swag.find(w, t, "fine" if h.trouble in ["smugglers", "gang"] else "home", r, 1.6))
			o.text = {"smugglers": "Half of this has a customs stamp on it, from a port that has none", "gang": "Everybody in this quarter has paid into this chest", "bones": "Whoever they were, they were buried with what they loved"}.get(h.trouble, "It was left behind in a hurry")
			if h.trouble == "bones": o["item"] = true
		"letters":
			var told := _letters(w, t, h, r)
			o.merge(told, true)
		"leave":
			o.gold = -15.0
			if h.hh >= 0:
				hh.purse += 15.0
				for p in Folk.town(w, t.id).people: if p.hh == h.hh and p.state == "here": Folk.remember(w, p, "Somebody left fifteen gold on our table. I think I know who.", 12.0)
			o.merge({"honour": 3.0, "mood": 0.015 if h.kind == "hovel" else 0.006, "text": "You put it where the bread was"}, true)
		"ledger":
			t["ledger"] = w.s.hour + 240.0
			o.text = "What things cost, and what they are sold for, in two columns. For ten days nobody in %s will get the better of you" % t.name
		"study":
			o.merge({"text": "The trick is in the third heating. Nobody would have told you that", "craft": "forge"}, true)
		"spoil":
			var n: float = t.garrison * 0.07
			t.garrison -= n
			o.merge({"text": "Forty spearheads, each with one neat cut under the socket. That is about %d of the garrison with a stick in their hands" % n, "mark": ["sabotage", "you spoiled the arms of %d of its garrison" % n], "influence": 7.0}, true)
		"sacks":
			t.food = maxf(t.food - 20.0, 0.0)
			o.merge({"grain": 20, "text": "Twenty measures of grain. It is heavier when it is not yours"}, true)
		"damp":
			var n: float = minf(Logistics.STORAGE[t.type] * 0.09, t.food)
			t.food -= n
			o.merge({"text": "Two shutters and a pulled drain. By the end of the week %d food will be black" % n, "mark": ["sabotage", "you spoiled %d of its food" % n], "influence": 7.0}, true)
		"bills":
			var seen := _reveal(w, t, 1500.0)
			o.merge({"text": "Six wagons of oats to one place says there are horses there. You know now where %d of their hosts stand" % seen if seen > 0 else "Every wagon goes to people you already knew about", "influence": 4.0}, true)
		"roster":
			var f := Siege.fort(w, t)
			if not w.s.player_nation in f.known: f.known.append(w.s.player_nation)
			o.merge({"text": "%d names. And a note about the walls: %s" % [t.garrison, Siege.FLAWS[f.flaw].text], "mark": ["flaw", "you read what is wrong with its walls"], "influence": 6.0}, true)
		"strings":
			var n: float = t.garrison * 0.06
			t.garrison -= n
			o.merge({"text": "Every spare string in the place, cut into lengths a cat would like. %d fewer on that wall" % n, "mark": ["sabotage", "you cut the bowstrings of %d of its garrison" % n], "influence": 6.0}, true)
		"coat":
			hero["coat"] = {"nation": t.owner, "until": w.s.hour + 96.0}
			o.text = "It smells of somebody else's pipe. For four days the guards of the %s will take you for one of them, from a little way off" % w.nation(t.owner).adj
		"candle": o.merge({"honour": 1.0, "mana": true, "text": "There are eleven others burning already. You wonder who for"}, true)
		"box": o.merge({"gold": r.randf_range(8, 22) * (1.0 + 0.4 * t.type), "honour": -9.0, "mood": -0.02, "text": "Farthings, a button, and a note that says sorry it is not more"}, true)
		"names":
			t["book"] = w.s.hour
			o.text = "Every birth, marriage and burial in %s, by street. You know now who lives behind which door" % t.name
		"figure":
			var near: Array = w.s.armies.filter(func(x): return x.nation == t.owner and not x.get("patrol", false))
			near.sort_custom(func(x, y): return x.pos.distance_squared_to(t.pos) < y.pos.distance_squared_to(t.pos))
			o.merge({"text": "A seven becomes a one. Nobody will notice until the wrong people are paid", "influence": 8.0}, true)
			if not near.is_empty():
				near[0].supply = maxf(near[0].supply - 30.0, 5.0)
				o.merge({"text": "A seven becomes a one. The %s will be sent a third of its bread, and a very polite letter" % near[0].name, "mark": ["stores", "you cut the supplies of the %s" % near[0].name]}, true)
		"roll": o.merge({"mood": 0.07, "honour": 2.0, "text": "It burns badly, like all paper that matters. Nobody in %s will owe anything until they have written it out again" % t.name}, true)
		"seal":
			var list: Array = w.s.armies.filter(func(x): return x.nation == t.owner and not x.get("patrol", false) and x.order == "attack" and x.state in ["muster", "march"] and not x.has("letter"))
			list.sort_custom(func(x, y): return x.pos.distance_squared_to(t.pos) < y.pos.distance_squared_to(t.pos))
			o.merge({"text": "You write that the thing in the north has been settled. Somebody will spend a week finding out what thing", "influence": 5.0}, true)
			if not list.is_empty():
				var x: Dictionary = list[0]
				var aim: String = w.s.setts[x.target].name
				w._idle(x, 60.0)
				o.merge({"text": "\"Stand down until you hear from us.\" The seal is still warm when it goes out. The %s will not march on %s" % [x.name, aim], "mark": ["orders", "a letter with its seal on it stopped the %s" % x.name], "influence": 14.0}, true)
		"master": o.merge({"xp": [t.trainer.skill, 170.0], "text": "%s has crossed out the same line in three different years. You know which one was right" % t.trainer.name}, true)
		"hay": o.merge({"text": "It is warmer than most inns, and nobody asks your name", "sleep": true}, true)
		"map":
			_reveal(w, t, INF)
			var plans: Array = w.s.armies.filter(func(x): return x.nation == t.owner and x.order == "attack" and x.state in ["muster", "march"] and x.target >= 0)
			o.merge({"text": "Every host of theirs is on it. " + ("; ".join(plans.slice(0, 2).map(func(x): return "the %s is meant for %s" % [x.name, w.s.setts[x.target].name])).left(1).to_upper() + "; ".join(plans.slice(0, 2).map(func(x): return "the %s is meant for %s" % [x.name, w.s.setts[x.target].name])).substr(1) if not plans.is_empty() else "Not one of them has orders to move"), "mark": ["orders", "you copied the map on its table"], "influence": 12.0}, true)
		"bar":
			var f := Siege.fort(w, t)
			f["opened"] = w.s.hour + 36.0
			if t.has("siege"): f.gates[t.siege.front] = 0.0
			o.merge({"text": "You leave a finger's width, and rub soot into the cut. For a day and a half a good kick will open %s" % t.name, "mark": ["gate", "you sawed through the bar of a gate"], "influence": 12.0}, true)
	if h.hh >= 0 and o.gold > 0.0: hh.purse -= o.gold
	o.worth = maxf(o.gold, 0.0) + o.goods.reduce(func(n, g): return n + g.worth, 0.0)
	if o.get("mood", 0.0) != 0.0: t["mood"] = clampf(t.get("mood", 0.5) + o.mood, 0.0, 1.0)
	return o

static func _reveal(w: World, t: Dictionary, far_: float) -> int:
	var n := 0
	for a in w.s.armies: if a.nation == t.owner and not a.known and (far_ == INF or a.pos.distance_to(t.pos) < w.far(far_)):
		a.known = true
		n += 1
	return n
static func _letters(w: World, t: Dictionary, h: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	if h.hh >= 0:
		for p in Folk.town(w, t.id).people: if p.hh == h.hh and p.secret != "" and not p.get("told", false):
			p["told"] = true
			if p.secret.begins_with("buried"): return {"gold": 90.0, "text": "A drawing of a garden with a cross on it, and in the garden, after all these years, ninety gold. %s had forgotten where" % p.name}
			if p.secret.begins_with("saw who"):
				var f := Siege.fort(w, t)
				if not w.s.player_nation in f.known: f.known.append(w.s.player_nation)
				return {"text": "A letter never sent. %s saw who opened the gate, and says how: %s" % [p.name, Siege.FLAWS[f.flaw].text]}
			return {"text": "A letter never sent. %s %s" % [p.name, p.secret]}
	if w.at_war(t.owner, w.s.player_nation) and r.randf() < 0.4:
		var near: Array = w.s.armies.filter(func(a): return a.nation == t.owner and not a.known)
		if not near.is_empty():
			near[0].known = true
			return {"text": "From a son in the %s. He says where they are, and that the food is bad" % near[0].name, "influence": 3.0}
	return {"text": ["Bills, all of them paid, and one that is not", "Somebody is learning to write, and has spelled the same word nine ways", "\"Do not come before the harvest. He suspects.\" It is eleven years old", "A list of names for a child. All but one are crossed out", "Half a poem. It should have been left at a third"][r.randi() % 5]}

static func robbed(w: World, t: Dictionary, h: Dictionary) -> void: # in the morning they look at the shelf, and buy a better lock
	var q := own(t, h.i)
	q["robbed"] = w.s.hour
	if KINDS[h.kind].lock + q.get("lock", 0) < Locks.TOP and h.trouble == "": q["lock"] = q.get("lock", 0) + 1
	if h.hh >= 0: Folk.note(w, Folk.town(w, t.id).homes[h.hh], "Somebody was in the house, and it was not one of us.")
static func cleared(w: World, t: Dictionary, h: Dictionary) -> void:
	own(t, h.i)["cleared"] = w.s.hour
	t["mood"] = minf(t.get("mood", 0.5) + 0.02, 1.0)
	if h.trouble == "gang": Lanes.own(w, t).drift -= 0.6
