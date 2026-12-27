class_name School extends RefCounted
## Teaching the world your build. A technique is born from something your company went through, in a tradition whose word comes from a hearthstone.
## hero.h.lessons = [{id, kind, name, theme, source (sid or -1), h, dry}]; world.s.pupils = [{id, name, pid, lesson: {...}, h, state, sid, nation, regard, change}].
## `dry` means you have the judgement as well as the word: it works even when the stone it came from is lost.
const KINDS := {
	"wall": {"theme": "bulwark", "name": "the Walking Wall", "text": "Shields over the wounded, and everybody walks backwards.", "mods": {"armor": 14, "nerve": 0.05}, "changed": "they turned it round, and walk it forwards into archers"},
	"breach": {"theme": "command", "name": "the Second Door", "text": "Give the breach away, one pace at a time, until they are all in it.", "mods": {"dmg": 0.1, "nerve": 0.04}, "changed": "they use it to let a crowd out of a burning street"},
	"dressing": {"theme": "faith", "name": "the Red Thread", "text": "Tie it above the wound, count to forty, and send them back in.", "mods": {"hp": 0.14}, "changed": "they charge for it"},
	"quiet": {"theme": "shadow", "name": "the Cook's Hour", "text": "Go in when the fires are being lit, not when they are out.", "mods": {"dmg": 0.08, "nerve": 0.03}, "changed": "they do it to bakeries"},
	"volley": {"theme": "archery", "name": "the Late Volley", "text": "Half of you shoot. The rest wait until the shields come down.", "mods": {"dmg": 0.12}, "changed": "they have three halves"},
	"pikes": {"theme": "great", "name": "the Broken Fence", "text": "Leave a gap for the horses. Put the biggest person you have behind it.", "mods": {"dmg": 0.07, "armor": 8}, "changed": "there are two gaps now, and one is a lie"}}
const LEARNT := 8.0                      # days until a pupil can do it without you

static func source(w: World, theme: String, nat: int, at: Vector2) -> int: # the nearest hearth of that tradition your side holds
	var best := -1
	for t in w.s.setts: if t.owner == nat and t.theme == theme and (best < 0 or t.pos.distance_to(at) < w.s.setts[best].pos.distance_to(at)): best = t.id
	return best
static func lesson(h: Dictionary, kind: String) -> Dictionary:
	for l in h.get("lessons", []): if l.kind == kind: return l
	return {}
static func discover(w: World, h: Dictionary, kind: String, at: Vector2, where: String) -> Dictionary: # {} if you know it already
	if not lesson(h, kind).is_empty(): return {}
	var q: Dictionary = KINDS[kind]
	var l := {"id": w._id(), "kind": kind, "name": q.name, "theme": q.theme, "source": source(w, q.theme, w.s.player_nation, at), "far": Shore.here(w), "h": w.s.hour, "where": where, "dry": false}
	h.get_or_add("lessons", []).append(l)
	return l
## 1 when it works as it did, 0.4 once the stone behind it is in other hands.
static func strength(w: World, l: Dictionary, nat: int) -> float:
	var t := Shore.sett(w, l.source, l.get("far", false))
	if l.dry or t.is_empty(): return 1.0
	return 1.0 if t.owner == (nat if l.get("far", false) == Shore.here(w) else Shore.side(w, l.get("far", false)).player_nation) else 0.4
static func hearth(w: World, l: Dictionary) -> String: # where the word behind it comes from
	var t := Shore.sett(w, l.source, l.get("far", false))
	return t.name if not t.is_empty() else ""

static func pupils(w: World) -> Array: return w.s.get("pupils", [])
static func pupil(w: World, pid: int) -> Dictionary:
	for q in pupils(w): if q.pid == pid and q.state != "dead": return q
	return {}
static func teach(w: World, p: Dictionary, l: Dictionary) -> Dictionary:
	var q := {"id": w._id(), "name": p.name, "pid": p.id, "lesson": l.duplicate(true), "h": w.s.hour, "state": "student", "sid": p.sid, "nation": w.s.setts[p.sid].owner, "taught_as": w.s.player_nation, "army": -1, "change": ""}
	q.lesson.dry = true # what a teacher says out loud is exactly the part that is not in the word
	w.s.get_or_add("pupils", []).append(q)
	p["pupil"] = q.id
	Folk.remember(w, p, "You showed me %s, and you did not laugh." % l.name, 25.0)
	return q

static func dawn(w: World) -> void:
	for q in pupils(w):
		if q.state == "dead": continue
		var p := Folk.person(w, q.pid)
		if p.is_empty() or p.state == "dead":
			q.state = "dead"
			continue
		var here: Dictionary = w.s.setts[q.sid]
		var days: float = (w.s.hour - q.h) / 24.0
		match q.state:
			"student": if days >= LEARNT:
				q.state = "watch"
				q["since"] = w.s.hour
				News.add(w, "folk", "%s has begun drilling the watch of %s in something new." % [q.name, here.name], here.pos, {"pupil": q.id})
			"watch":
				q.nation = here.owner
				if q.change == "" and days >= LEARNT + 12.0:
					q.change = KINDS[q.lesson.kind].changed
					News.add(w, "folk", "In %s they do %s differently now: %s." % [here.name, q.lesson.name, q.change], here.pos, {"pupil": q.id})
				if days >= LEARNT + 16.0 and w.rng.randf() < 0.08: _enlist(w, q)
			"host": if w.army(q.army).is_empty() or w.army(q.army).get("captain", {}).get("pupil", -1) != q.id: # beaten, taken, or the host is gone
				q.state = "watch"
				q.h = w.s.hour - 24.0 * LEARNT
				q.army = -1
				p.state = "here"

static func _enlist(w: World, q: Dictionary) -> bool: # whoever holds their town now has a new captain
	var t: Dictionary = w.s.setts[q.sid]
	var best := {}
	for a in w.s.armies: if a.nation == t.owner and not a.get("patrol", false) and a.state != "fight" and not a.get("captain", {}).has("pupil") and (best.is_empty() or a.pos.distance_to(t.pos) < best.pos.distance_to(t.pos)): best = a
	if best.is_empty(): return false
	var c := Captains.make(w, t.owner, 3)
	c.name = q.name
	c.theme = q.lesson.theme
	c["pupil"] = q.id
	Captains.give(w, best, c)
	best["lesson"] = q.lesson.kind
	q.state = "host"
	q.army = best.id
	q.nation = t.owner
	Folk.person(w, q.pid).state = "away"
	News.add(w, "folk", "%s of %s has taken command of the %s." % [q.name, t.name, best.name], t.pos, {"pupil": q.id})
	return true

static func of_host(w: World, a: Dictionary) -> Dictionary: # the pupil who leads it, if one does
	var id: int = a.get("captain", {}).get("pupil", -1)
	for q in pupils(w): if q.id == id: return q
	return {}
static func of_town(w: World, sid: int) -> Dictionary:
	for q in pupils(w): if q.sid == sid and q.state == "watch": return q
	return {}
static func drilled(w: World, sid: int) -> float: return 1.0 if of_town(w, sid).is_empty() else 1.08 # a watch that knows one thing well
## They give you back what you gave them, with the part you never had to put into words.
static func relearn(w: World, h: Dictionary, q: Dictionary) -> bool:
	var l := lesson(h, q.lesson.kind)
	if l.is_empty() or l.dry: return false
	l.dry = true
	Folk.remember(w, Folk.person(w, q.pid), "You sat on the floor and asked me how it went.", 20.0)
	return true
