class_name OldDeeds extends RefCounted
## What the page of one of the eleven lets you do, wherever you are standing. Most of it wants doing in person: that is the scene, and OldTales.spot says where.
static func list(q: Dictionary) -> Array: # [{text, do, block, note}]
	var out := []
	if not Fate.active(q): return out
	var w: World = G.world
	var h: Dictionary = G.hero.h
	var at_ := Destinies.here()
	var n := Fate.found(q).size()
	var night := not World.daylight(w.s.hour)
	var put := func(text: String, what: Callable, block := "", note := "") -> void: out.append({"text": text, "do": what, "block": block, "note": note})
	var go := func(sid: int) -> String: return "" if at_.get("id", -1) == sid else "You would have to be in %s" % w.s.setts[sid].name
	var do_ := func(what: String, title := "") -> Callable: return func() -> void: Destinies.did(q, what, title, at_.get("id", -1))
	var purse := func(gold: int) -> String: return "" if h.gold >= gold else "You have not got %d gold" % gold
	var first := func(list_: Array) -> String: # the first thing that is in the way
		for s in list_: if s != "": return s
		return ""
	match q.id:
		"quiet":
			var pale: String = "" if not at_.is_empty() and at_.county in q.pale else "You would have to be in a town that has gone pale: %s" % ", ".join(q.pale.map(func(c): return w.s.setts[w.s.counties[c].seat].name)) if not q.pale.is_empty() else "Everybody is awake, for now"
			put.call("Ring every bell in the place, in the middle of the night", do_.call("bells", "In the middle of the night"), first.call([pale, "" if night else "Not by daylight. They would think that it was noon"]), "Four counties, woken by whatever means you like, and it would hear a party.")
			put.call("Pay for a wedding: 60 gold", do_.call("wedding", "A wedding"), first.call([pale, purse.call(60)]))
			put.call("Ask, quite loudly, whose wall that is", do_.call("argue"), pale, "It will be a real argument. Some of them will still be having it in the autumn.")
			put.call("Hold the loudest party in the history of the world: 200 gold", do_.call("party", "Two weddings, thirty-one feuds, and a play"), first.call(["You would have to be in a city" if at_.is_empty() or at_.type < 2 else "", "Nobody would come. Make more noise first: %d of 4" % mini(q.noise, 4) if q.noise < 4 else "", purse.call(200)]))
			put.call("Ask the crowns to go back to the war", do_.call("war"), "Nobody has stopped" if Realms.living(w).filter(func(a): return Realms.living(w).any(func(b): return w.at_war(a.id, b.id))).size() == Realms.living(w).size() else "The war is over" if w.s.winner >= 0 else "", "It would work.")
		"tenant":
			var t: Dictionary = w.s.setts[q.at]
			put.call("Get everybody out of %s: 8 hours" % t.name, do_.call("out", "Everybody, and the goats"), first.call(["They have gone. It is only a town" if t.id in q.out else "", go.call(t.id)]), "It comes at four in the morning. If there is somebody up when it does, and a light, it may listen. You could be that.")
			put.call("Hang a chain across the valley at %s: 120 gold" % t.name, do_.call("chain"), first.call(["That is enough chain for anybody" if q.chains >= 3 else "There is one here" if t.id in q.get("links", []) else "", go.call(t.id), purse.call(120)]), "%d of three. Then two hosts could bring it down, and two hosts would be a good deal smaller afterwards." % q.chains)
			var near: Array = w.s.armies.filter(func(a): return not a.get("patrol", false) and a.pos.distance_to(OldTales.where(w, q)) < w.far(1200.0))
			put.call("Give the word to bring it down", do_.call("down"), "It would only step over them: three chains" if q.chains < 3 else "There are not two hosts within a day of it" if near.size() < 2 else "")
			var p := OldTales.on(w, "prophet")
			if not p.is_empty(): put.call("Ask Wenna Stile to come and have a word with it", do_.call("fetched", "In her slippers"), go.call(p.home), "She has nine grandchildren.")
		"ledger":
			for sid in q.took: if at_.get("id", -1) == sid:
				var owes := 90 + 60 * int(at_.type)
				put.call("Pay what %s owes: %d gold" % [at_.name, owes], do_.call("buy"), purse.call(owes), "It would go back to whoever it was borrowed from.")
			put.call("Ask to see the witness's copy, with every page", do_.call("read"), "You would know what to look for with six threads" if n < 6 else "You have read it" if q.get("read", false) else go.call(q.at), "It is all on page nine, they say.")
		"hunt":
			var inn: String = "" if not at_.is_empty() and at_.type > 0 else "You would have to be somewhere with an inn"
			put.call("Tell the inn that it was Berta", do_.call("berta", "By the third time, it was a very good story"), first.call([inn, "They have heard it here" if at_.get("id", -1) in q.inns else "", "You do not know what they are following: three threads" if n < 3 else ""]), "%d of three inns. They take whoever is talked about." % q.told)
			if n >= 9 and not q.get("caught", false): put.call("Ask a carrier where all the fish is coming from", do_.call("caught"), "", "Somebody is keeping them somewhere. You could simply go.")
		"hands":
			if not q.get("sure", false) and n < 5: out.append({"text": "Look yourself up in the old roll, at %s" % Story.court(w).name, "block": "You would not know what to look for: five threads", "note": "The woman who keeps it has been doing so for a long time, and she knows what ink looks like.", "do": Callable()})
		"grudge":
			for p in Folk.town(w, at_.id).people if not at_.is_empty() else []: if p.regard <= -12.0 and p.state != "dead" and p.age > 12: put.call("Go and find %s, and ask what it was that you did" % Folk.title(p), func() -> void:
				p.regard = 0.0
				Folk.remember(w, p, "You came to the door, and asked, and then you listened.", 4.0)
				h["honour"] = h.get("honour", 0.0) + 2.0
				G.pass_time(2.0)
				OldTales.note(w, h)
				G.say("It takes two hours. You had no idea. %s says that they will not be needing the raft." % p.name, Color.WHEAT)
				G.ui.refresh())
			var names: Array = q.get("list", [])
			out.append({"text": "Read the list", "note": "There is nobody on it." if names.is_empty() else "On the benches: %s." % ", ".join(names), "block": "They sit until day %d" % (int(q.until / 24.0) + 1), "do": Callable()})
		"reply":
			var ask: String = "You would have to be in a town" if at_.is_empty() or at_.type == 0 else "They have told you what they think" if at_.id in q.asked else "They are waiting for you at the harbour" if at_.id == q.at else ""
			put.call("Ask %s who should answer: 2 hours" % (at_.name if not at_.is_empty() else "a town"), do_.call("voice"), ask, "So far: %s." % ", ".join(q.voices) if not q.voices.is_empty() else "It is a whole country that is being asked.")
		"victors":
			if not q.has("war"): put.call("Go into %s, and find out what they would like" % w.s.setts[q.at].name, do_.call("town"), first.call(["You have asked. Now somebody has to tell those two" if q.get("asked_town", false) else "", go.call(q.at)]), "Nobody has asked them.")
			else: put.call("Ride between them, with the salt", do_.call("salt", "Between two camps"), first.call([go.call(q.at), "They would not stop for you: honour 10" if h.get("honour", 0.0) < 10.0 else ""]))
	for s in OldTales.spots(w): if s.fate == q.id: out.append({"text": s.text, "note": "", "block": "It wants doing in person", "do": Callable()})
	return out
