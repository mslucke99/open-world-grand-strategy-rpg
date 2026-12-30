class_name Ring extends RefCounted
## Inside a town of ours with the enemy round it. About once a day the people holding it are asked something nobody wants to answer. If you are there you
## answer it; if nobody does, it answers itself and nothing is gained by it.
## siege.stood, 0 to 1, is what your being there has been worth: at the most, each of them counts for 40% more when the storm comes.
## siege.ask = {n, next: hour of the next question, now: what it is, since, seen: [], said: [{day, what, how}]}
const FIRST := 5.0
const GAP := 20.0
const PATIENCE := 16.0
## Each answer: what you say, what comes of it in words, and in numbers. food is a share of a full store, will and mood are out of 1, wall is a share of the wall
## facing the camp, men join or leave the garrison, day keeps the besiegers off for so many hours, like is {quarter: how much}.
const ASKS := {
	"horses": {"head": "The horses", "text": "There are ninety horses in the lower stables, and they eat better than the lanes do. The cooks have noticed.",
		"say": [["Feed the people first. Then feed them the horses.", "Meat for a week. The riders will not look at you.", {"food": 0.14, "will": -0.03, "men": -6.0}],
			["Keep them fed. One morning we will want to ride out.", "Oats go down and heads go up.", {"food": -0.07, "will": 0.07}]]},
	"mouths": {"head": "The people in the square", "text": "Two hundred people came in from the villages the night the tents went up. They sleep under carts. The quartermaster has written a number next to each one, and it is a number of loaves.",
		"say": [["Open the postern tonight and send them out.", "The stores last. They sit between the ditch and the tents, and everybody on the wall can hear them.", {"food": 0.18, "will": -0.06, "mood": -0.14, "honour": -14.0, "out": true}],
			["Everybody eats the same, and everybody eats less.", "A thinner soup. Nobody is sent anywhere.", {"food": 0.05, "will": -0.05, "mood": 0.05, "honour": 5.0}],
			["Anybody who can carry a stone has a place by the wall.", "The wall facing the camp grows by night. They eat like people who carry stones.", {"food": -0.06, "wall": 0.14, "will": 0.02}]]},
	"letter": {"head": "A letter on an arrow", "text": "It came over the wall wrapped round an arrow. Open the gates and nobody will be hurt, it says, and it is very well written. Four people have read it. By supper it will be everybody.",
		"say": [["Read it out in the square, all of it.", "People who were holding laugh at it. People who were not, do not.", {"brave": 0.1}],
			["Burn it, and buy those four a drink.", "It stays four people, more or less.", {"gold": -20, "will": 0.02}],
			["Write back. Ask for time, and be very polite.", "They will not storm while they think you are thinking.", {"day": 24.0, "will": -0.02}]]},
	"boys": {"head": "Thirty from the tanneries", "text": "Thirty of them, and the oldest is seventeen. They have made their own shields out of barrel lids, and they want to stand on the wall.",
		"say": [["Give them spears.", "Thirty more on the wall. Their mothers know your name now.", {"men": 24.0, "mood": -0.06, "will": 0.02}],
			["Give them baskets. The wall needs stone more than it needs boys.", "They are insulted, and very quick.", {"wall": 0.1, "mood": 0.03}]]},
	"bells": {"head": "The bells", "text": "The smiths can shoe the gates again, but not out of nothing. There is a ton and a half of good metal in the tower of the temple, and it rings every evening.",
		"say": [["Take them down.", "The gates are as good as new. The evenings are very quiet.", {"gate": 1.0, "will": -0.03, "like": {"temple": -15.0, "crafts": 10.0}}],
			["Leave them. Ring them longer.", "They can hear it in the tents. That is the point.", {"will": 0.06, "like": {"temple": 10.0}}]]},
	"cellar": {"head": "Under the chandler's floor", "text": "Three weeks of flour, behind a false wall. The man who owns it says he was going to mention it. There is a crowd outside his door, and somebody in it has a rope.",
		"say": [["Take the flour, and let him go home.", "The merchants think it was theft. Everybody else thinks it was slow.", {"food": 0.16, "like": {"merchants": -15.0, "poor": 8.0}}],
			["Pay him what it was worth last month.", "He counts it twice. The crowd goes to queue for bread instead.", {"food": 0.16, "gold": -120, "like": {"merchants": 10.0}}],
			["Let the crowd have him.", "Nobody hides anything after that. Nobody says very much either.", {"food": 0.2, "will": 0.05, "mood": -0.08, "honour": -16.0}]]},
	"truce": {"head": "A white cloth on a pole", "text": "They want a day to bury their dead. They would do the same for us, they say. The ground out there is full of people we knew too.",
		"say": [["Give them the day.", "Nobody storms anything. Two people from either side share a shovel.", {"day": 24.0, "will": 0.03, "honour": 6.0}],
			["Say yes, and go out at them when they put their spears down.", "It works. You will be told about it for years.", {"hurt": 0.07, "will": 0.04, "honour": -25.0, "works": true}],
			["No. Let them smell it.", "So do we.", {"will": -0.02, "sick": 0.02}]]},
	"asleep": {"head": "Asleep on the wall", "text": "The same watchman, the second time, in the same corner. He has been up for four nights. The others are waiting to see what it costs.",
		"say": [["It costs what the law says it costs.", "Nobody sleeps on the wall again. Nobody sings there either.", {"will": 0.05, "mood": -0.06, "honour": -5.0}],
			["Send him home, and stand his watch yourself.", "Six hours of dark and wind. By morning the whole wall has heard who it was.", {"will": 0.08, "hours": 6.0, "honour": 4.0}],
			["He can carry stone until he is awake.", "He is awake.", {"wall": 0.05}]]},
	"skirts": {"head": "The houses outside", "text": "There are houses outside the wall, all along the road at every gate, with gardens. Anybody could hide in them. The people who live there are standing at the back of the hall, holding things.",
		"say": [["Burn them tonight, before anyone else does.", "It takes four minutes, and an hour, and all night. Nobody can come near the ditch now without being seen.", {"wall": 0.12, "mood": -0.12, "honour": -8.0, "skirts": "burn"}],
			["Hold them. Whoever lives there gets a spear, and whoever does not gets a turn.", "Somebody has painted the name of the street on a barrel, and put the barrel across it.", {"men": 14.0, "will": 0.05, "food": -0.03, "skirts": "hold"}],
			["Leave them, and bring in the people, and the beds.", "Within the week you can see who is sleeping there instead. They have fed the cat.", {"mood": 0.05, "food": -0.06, "skirts": "left"}]]},
	"harvest": {"head": "The last of the barley", "text": "It is standing out there, ripe, between the gate and the tents, and it is going to rain. The miller has counted the hours. The captain has counted the riders.",
		"say": [["Every cart, and every soldier, for one morning.", "They cut it with swords, some of them. The last cart comes in with an arrow in the horse's hat.", {"food": 0.2, "men": -10.0, "will": 0.04}],
			["Leave it. Count sacks.", "It rains. From the wall you can watch it go flat.", {"will": -0.05}]]},
	"meadow": {"head": "The sluice", "text": "Open the sluice, and the whole of the low meadow goes under, and nothing on wheels crosses it for a month. It is Edmund's meadow. Edmund is standing here. He has brought his hat, to hold.",
		"say": [["Open it. I am sorry, Edmund.", "He says that it was always a bit wet. The ram goes in up to the axles, and stays there.", {"works": true, "day": 24.0, "mood": -0.04}],
			["No. We will still have to eat, next year.", "He does not say anything at all. In the morning he is on the wall, with both his sons and the hat on.", {"men": 6.0, "will": 0.04}]]},
	"old_wall": {"head": "The old wall", "text": "There is another wall inside this one, from their great-grandmothers' time. It would do very well. Forty households have built their kitchens against it, and on it, and through it.",
		"say": [["Knock them through.", "By evening there is a second wall, and forty stoves in the street, all of them still warm.", {"wall": 0.18, "will": 0.03, "mood": -0.1}],
			["Leave the kitchens, and hope.", "Somebody brings you a pie. It is that sort of a decision.", {"mood": 0.05, "will": -0.02}],
			["Ask them which stones they could spare.", "Quite a lot, it turns out. There is one kitchen now with a really good view.", {"wall": 0.07, "mood": 0.02}]]},
	"bad_tower": {"head": "Who gets {tower}", "text": "It is where they will come. Everybody round the model knows it. {who} have it now, and they are looking at the table. Nobody wants to be the one to say it.",
		"say": [["The best we have go there, and {who} go where it is quiet.", "They go down the stairs one way, and the others come up it the other way, and somebody hands over a kettle.", {"post": 0.18, "will": 0.03}],
			["{who} stay where they are.", "They have understood the question. They go back up. They are very careful to shut the door quietly.", {"post": -0.12, "men": 4.0}],
			["I'll be up there with them.", "Nobody says anything. Then somebody moves the little wooden figure that is you, on the model, and stands it on top.", {"post": 0.25, "will": 0.05, "hours": 4.0, "honour": 4.0}]]},
	"parley": {"head": "Six people with a white cloth", "text": "Six of them want to go out and talk. The baker, the midwife, two carters, and a pair of sisters. The smith says he will throw them off the wall himself. One of them is his mother.",
		"say": [["Let them try.", "They come back at dusk, with nothing agreed, and a cheese. But both sides have had a day of it, and it was a good cheese.", {"day": 18.0, "will": -0.02, "mood": 0.04}],
			["Nobody goes out.", "The smith is pleased for about as long as it takes to get home.", {"will": 0.03, "mood": -0.03}],
			["Send the smith with them.", "He carries his mother's basket. He is a surprisingly good listener, for the size of him.", {"day": 24.0, "mood": 0.05}]]},
	"model": {"head": "The children and the model", "text": "Everybody has gone home. The children have got in, as they do, and are playing with the model, and one of them has walked her little wooden soldier straight into the middle of the town. She did not use a gate.",
		"say": [["Show me that again.", "She shows you. It is a drain. It has been a drain for a hundred and ten years. By midnight it is a wall.", {"wall": 0.12, "will": 0.03}],
			["Bed, all of you.", "They go. In the morning the little soldier is still standing in the square, looking pleased.", {"mood": 0.01}]]}}

static func open(w: World, t: Dictionary) -> bool: # is this a place where you would be asked
	return t.has("siege") and t.type > 0 and t.owner == w.s.player_nation and t.battle < 0 and t.siege.terms.is_empty()
static func now(w: World, t: Dictionary) -> Dictionary: # what they want to know, or {}
	var k: String = t.get("siege", {}).get("ask", {}).get("now", "")
	return _fill(w, t, ASKS[k]) if k != "" and open(w, t) else {}
static func _fill(w: World, t: Dictionary, q: Dictionary) -> Dictionary: # with the names of the place in it
	var p := Posts.tower(w, t, t.siege.front)
	var names := {"tower": p.get("name", "the tower"), "who": p.get("who", "the watch")}
	var put := func(x: String) -> String:
		var y := x.format(names)
		return y.left(1).to_upper() + y.substr(1)
	return {"head": put.call(q.head), "text": put.call(q.text), "say": q.say.map(func(a): return [put.call(a[0]), put.call(a[1]), a[2]])}

static func hour(w: World, t: Dictionary) -> void: # of a siege
	if not open(w, t): return
	var q: Dictionary = t.siege.get_or_add("ask", {"n": 0, "next": t.siege.since + FIRST, "now": "", "since": 0.0, "seen": [], "said": []})
	if q.now != "":
		if w.s.hour < q.since + PATIENCE: return
		q.said.append({"h": w.s.hour, "what": _fill(w, t, ASKS[q.now]).head, "how": "Nobody decided, so it was decided by nobody."})
		q.now = ""
		q.next = w.s.hour + GAP - PATIENCE
		return
	var day := fmod(w.s.hour, 24.0)
	if w.s.hour < q.next or day < 6.0 or day > 21.0: return
	var left: Array = ASKS.keys().filter(func(k): return not k in q.seen)
	if left.is_empty(): return
	q.now = left[Chamber.roll(w, ["ring", t.id, int(t.siege.since), q.n]).randi() % left.size()]
	q.seen.append(q.now)
	q.n += 1
	q.since = w.s.hour
	w.log_event("ring", "In %s they need an answer: %s. Somebody is waiting by the hall." % [t.name, _small(_fill(w, t, ASKS[q.now]).head)], {"sid": t.id, "to": t.owner})

static func stand(t: Dictionary, by: float) -> void: if t.has("siege"): t.siege["stood"] = minf(t.siege.get("stood", 0.0) + by, 1.0)
static func _cost(w: World, t: Dictionary, share: float) -> void: # what a bad night costs them
	var lead := Siege.leader(Siege.crew(w, t))
	if not lead.is_empty(): lead.men = maxf(lead.men * (1.0 - share), 40.0)

static func _small(x: String) -> String: return x.left(1).to_lower() + x.substr(1)

## What an answer would do, in a few words, so nobody has to guess.
static func does(a: Array) -> String:
	var e: Dictionary = a[2]
	var out := []
	var sign_ := func(k: String, up: String, down: String) -> void: if e.get(k, 0.0) != 0.0: out.append(up if e[k] > 0.0 else down)
	sign_.call("food", "food +%d%%" % roundi(e.get("food", 0.0) * 100), "food %d%%" % roundi(e.get("food", 0.0) * 100))
	sign_.call("will", "will to hold +%d%%" % roundi(e.get("will", 0.0) * 100), "will to hold %d%%" % roundi(e.get("will", 0.0) * 100))
	if e.has("brave"): out.append("will to hold up 10% if they mean to hold, down 10% if they do not")
	sign_.call("men", "%d more on the wall" % e.get("men", 0.0), "%d fewer on the wall" % -e.get("men", 0.0))
	if e.has("wall"): out.append("wall +%d%%" % roundi(e.wall * 100))
	if e.has("gate"): out.append("the gate facing them made good")
	if e.has("day"): out.append("no storm for a day")
	if e.has("hurt"): out.append("they lose 7% and what they are building")
	elif e.has("works"): out.append("what they are building is lost")
	sign_.call("post", "those on that tower take heart", "those on that tower will remember it")
	sign_.call("mood", "people think better of us", "people think worse of us")
	sign_.call("honour", "your name gains by it", "your name suffers")
	if e.has("gold"): out.append("%d gold" % -e.gold)
	if e.has("hours"): out.append("%d hours" % e.hours)
	return ", ".join(out)

## Your answer, by number. Returns {said, gold, honour, hours} for the hero's side of it.
static func answer(w: World, t: Dictionary, i: int) -> Dictionary:
	var q: Dictionary = t.siege.ask
	var asked := _fill(w, t, ASKS[q.now])
	var a: Array = asked.say[i]
	var e: Dictionary = a[2]
	var g: Dictionary = t.siege
	if e.has("post"): Posts.lift(w, t, Posts.tower(w, t, g.front).id, e.post, "stood up for them, round the model" if e.post > 0.0 else "")
	var f := Siege.fort(w, t)
	t.food = clampf(t.food + (e.get("food", 0.0) - e.get("sick", 0.0)) * Logistics.STORAGE[t.type], 0.0, Logistics.STORAGE[t.type])
	g.will = clampf(g.will + e.get("will", 0.0) + (e.get("brave", 0.0) * (1.0 if g.will > 0.5 else -1.0)), 0.0, 1.0)
	t["mood"] = clampf(t.get("mood", 0.5) + e.get("mood", 0.0), 0.0, 1.0)
	t.garrison = clampf(t.garrison + e.get("men", 0.0), 10.0, maxf(w.full(t) * 1.2, t.garrison))
	if not f.walls.is_empty():
		f.walls[g.front] = minf(f.walls[g.front] + e.get("wall", 0.0), 1.0)
		f.gates[g.front] = minf(f.gates[g.front] + e.get("gate", 0.0), 1.0)
	if e.has("out"): t.refugees = 0.0
	if e.has("skirts"): Skirts.answer(w, t, e.skirts)
	if e.has("day"): for a_ in Siege.crew(w, t): a_.until = maxf(a_.until, w.s.hour + e.day)
	if e.has("hurt"): for a_ in Siege.crew(w, t): a_.men = maxf(a_.men * (1.0 - e.hurt), 40.0)
	if e.has("works") and g.job != "": g.works[g.job] = 0.0
	for use in e.get("like", {}): Quarters.like(w, t.id, use, e.like[use])
	q.said.append({"h": w.s.hour, "what": asked.head, "how": a[1]})
	g.log.push_front({"h": w.s.hour, "text": "%s: %s" % [asked.head, a[1]]})
	stand(t, 0.12)
	q.now = ""
	q.next = w.s.hour + GAP
	return {"said": a[1], "gold": e.get("gold", 0), "honour": e.get("honour", 0.0), "hours": e.get("hours", 0.0)}

# ---------------------------------------------------------------- nights
## What tonight brings to a wall with tents outside it: "dig" if they are under it, "climb" on most other nights, or "".
static func night(w: World, t: Dictionary) -> String:
	if not open(w, t) or t.siege.get("night", -1) == _eve(w): return ""
	var h := fmod(w.s.hour, 24.0)
	if h < 21.5 and h > 3.5 or w.s.hour < t.siege.since + 4.0: return ""
	if under(t): return "dig"
	return "climb" if Chamber.roll(w, ["climb", t.id, _eve(w)]).randf() < 0.65 else ""
static func under(t: Dictionary) -> bool: return t.has("siege") and t.siege.works.get("mine", 0.0) > 0.1 and t.siege.works.mine < 1.0
static func _eve(w: World) -> int: return int((w.s.hour - 12.0) / 24.0) # a night belongs to the day before it
static func begun(w: World, t: Dictionary) -> void: t.siege["night"] = _eve(w)
static func where(w: World, t: Dictionary) -> float: # how far along the stretch of wall they are digging, 0 to 1
	return Chamber.roll(w, ["dig", t.id, int(t.siege.since)]).randf_range(0.14, 0.86)

static func dug(w: World, t: Dictionary, won: bool) -> void: # you met them underneath
	if not t.has("siege"): return
	if won:
		t.siege.works["mine"] = 0.0
		stand(t, 0.25)
		_cost(w, t, 0.05)
		t.siege.will = minf(t.siege.will + 0.1, 1.0)
		Siege.note(w, t, "The tunnel under the wall of %s is broken into and fired." % t.name)
	else: t.siege.works["mine"] = minf(t.siege.works.get("mine", 0.0) + 0.2, 0.99)
static func climbed(w: World, t: Dictionary, won: bool) -> void:
	if not t.has("siege"): return
	if won:
		stand(t, 0.25)
		_cost(w, t, 0.05)
		t.siege.will = minf(t.siege.will + 0.08, 1.0)
		if t.siege.works.get("ladders", 0.0) > 0.0: t.siege.works.ladders = 0.0
		Siege.note(w, t, "They came over the wall of %s in the dark, and did not go back." % t.name)
	else:
		t.siege.will = maxf(t.siege.will - 0.08, 0.0)
		if not t.fort.gates.is_empty(): t.fort.gates[t.siege.front] = minf(t.fort.gates[t.siege.front], 0.15)
		Siege.note(w, t, "Climbers have thrown down the bar of a gate of %s, and broken its hinges." % t.name)
