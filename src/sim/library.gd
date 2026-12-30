class_name Library extends RefCounted
## Everything that can be picked up and read. Each piece is a file under content/library: a few lines about it (title, hand, kind, where, if, note), an empty line, and then
## its pages with --- between them. It lies where somebody would have left it, in the same place each time you come. What you have read is in hero.h.read = {id: hour}.
## Besides these there is a sheet from the printer every fourth day, made out of what really happened, and right about one time in five.
const EVERY := 4             # days between sheets
const KEEP := 4
const WAITS := {"mother": ["My mother", "She has heard. She has questions about your feet."], "teacher": ["My teacher", "Letters in red ink, with corrections."], "left": ["Somebody I left", "One letter. You decide when to open it. It keeps."],
	"owed": ["A man I owe money", "Forty crowns. He is very regular."], "nobody": ["Nobody", "Now and then an innkeeper asks."]}
static var _all := {}

static func all() -> Dictionary:
	if _all.is_empty(): for x in DirAccess.get_files_at("res://content/library"): if x.ends_with(".md"): _all[x.trim_suffix(".md")] = parse(FileAccess.get_file_as_string("res://content/library/" + x))
	return _all
static func parse(raw: String) -> Dictionary:
	var out := {"title": "", "hand": "plain", "kind": "paper", "where": "desk", "if": {}, "pages": []}
	raw = raw.replace("\r", "")
	var cut := raw.find("\n\n")
	for l in raw.left(cut).split("\n", false):
		var k := l.get_slice(":", 0).strip_edges()
		var v := l.substr(l.find(":") + 1).strip_edges()
		out[k] = JSON.parse_string(v) if k in ["if", "sealed"] else v
	for p in raw.substr(cut + 2).split("\n---\n"):
		var s: String = p.strip_edges()
		var page := {"text": s, "hand": out.hand}
		if s.begins_with("["):
			var mark := s.substr(1, s.find("]") - 1)
			page.text = s.substr(s.find("]") + 1).strip_edges()
			if mark.begins_with("hand:"): page.hand = mark.trim_prefix("hand:")
			else: page["pic"] = mark
		out.pages.append(page)
	return out

static func facts(w: World, h: Dictionary) -> Dictionary:
	var waits: Dictionary = h.get("waits", {})
	return {"day": floorf(w.s.hour / 24.0), "season": Country.season(w), "war": not w.s.battles.is_empty() or w.s.hour > 220.0, "sea": false, "burnt": w.s.get("hamlets", []).any(func(x): return x.empty > 0.0),
		"waits": waits.get("who", "nobody"), "home_lost": not waits.is_empty() and w.s.setts[waits.sid].owner != waits.nat}

static func fill(w: World, t: Dictionary, text: String) -> String:
	if not "{" in text: return text
	var other: Dictionary = w.s.setts[w.links[t.id][0]] if not w.links[t.id].is_empty() else t
	var foe := w.nearest_sett(t.pos, func(x): return x.owner != t.owner)
	return text.format({"town": t.name, "TOWN": t.name.to_upper(), "other": other.name, "crown": w.nation(t.owner).name, "foe": w.nation(foe.owner).name if not foe.is_empty() else "the sea", "foeman": w.nation(foe.owner).adj.to_upper() if not foe.is_empty() else "A STRANGER"})

## What lies about in this place today: {where: [id]}. It is the same tomorrow, unless something it needed has changed.
static func lying(w: World, t: Dictionary, h: Dictionary) -> Dictionary:
	var out := {}
	var f := facts(w, h)
	f.sea = not Shore.harbour(w, t.id).is_empty()
	var many := {"stone": 3 + t.type * 2, "door": 1 + t.type * 2, "wall": 1 + t.type, "board": 1 + t.type, "gate": 1, "milestone": 1, "odd": 1, "desk": 99, "shelf": 1}
	for where in many:
		var some := []
		for id in all():
			var x: Dictionary = all()[id]
			if x.where != where or not Lines.fits(x.if, f): continue
			var r := hash([w.s.seed, t.id, id])
			if where == "odd" and r % 5 != 0: continue
			some.append([r, id])
		some.sort()
		out[where] = some.slice(0, many[where]).map(func(q): return q[1])
	return out
static func at_desk(w: World, t: Dictionary, h: Dictionary, house: int) -> String: # what lies on a table in this house, or "". One in two has something
	var list: Array = lying(w, t, h).desk
	var r := hash([w.s.seed, t.id, house, "desk"])
	return "" if r % 2 == 0 or list.is_empty() else list[(r / 2) % list.size()]

# ---------------------------------------------------------------- letters for you
static func post(w: World, h: Dictionary) -> Array: # what is waiting, oldest first
	var f := facts(w, h)
	var out: Array = all().keys().filter(func(id): return all()[id].where == "post" and Lines.fits(all()[id].if, f) and not h.get("read", {}).has(id))
	out.sort_custom(func(a, b): return all()[a].if.day[1] < all()[b].if.day[1])
	return out
static func note(w: World, h: Dictionary, id: String) -> bool: # true the first time
	var q: Dictionary = h.get_or_add("read", {})
	if q.has(id): return false
	q[id] = w.s.hour
	return true
static func pages(w: World, t: Dictionary, id: String) -> Array: # ready to be opened
	var x: Dictionary = all()[id]
	var out: Array = x.pages.map(func(p): return p.merged({"text": fill(w, t, p.text), "kind": x.kind, "title": fill(w, t, x.title)}, true))
	if x.has("note"): out[0]["note"] = fill(w, t, x.note)
	if x.has("back"): out.append({"text": "*%s*" % x.back, "hand": x.hand, "kind": x.kind, "title": x.title, "last": true})
	return out

## Whoever is waiting for you lives in a village on this map, and the war can reach them.
static func wait_for(w: World, h: Dictionary, who: String) -> void:
	if who == "nobody" or who == "": return
	var from: Vector2 = h.get("pos", w.s.setts[w.nation(w.s.player_nation).capital].pos)
	var list: Array = w.s.setts.filter(func(t): return t.type == 0 and t.owner == w.s.player_nation)
	if list.is_empty(): list = w.s.setts.filter(func(t): return t.owner == w.s.player_nation)
	list.sort_custom(func(a, b): return a.pos.distance_squared_to(from) < b.pos.distance_squared_to(from))
	var t: Dictionary = list[mini(3, list.size() - 1)]
	h["waits"] = {"who": who, "sid": t.id, "nat": t.owner}

# ---------------------------------------------------------------- the printer
static func dawn(w: World) -> void:
	var day := int(w.s.hour / 24.0)
	var list: Array = w.s.get_or_add("sheets", [])
	if day % EVERY != 0 or not list.is_empty() and list[0].day == day: return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.s.seed, day, "sheet"])
	list.push_front(sheet(w, day, r, list[0] if not list.is_empty() else {}))
	if list.size() > KEEP: list.pop_back()
static func sheet(w: World, day: int, r: RandomNumberGenerator, last := {}) -> Dictionary:
	var c: Dictionary = Content.file("sheets")
	var rank := {"fair": 9, "bell": 9, "capture": 6, "fall": 8, "place": 5, "truce": 7, "battle": 3, "siege": 2}
	var best := {}
	for l in w.s.log:
		if l.h < w.s.hour - EVERY * 24.0 or l.text.length() > 190: continue
		if best.is_empty() or rank.get(l.kind, 1) > rank.get(best.kind, 1): best = l
	var kind: String = {"bell": "fair", "fairday": "fair", "fall": "capture"}.get(best.get("kind", "season"), best.get("kind", "season"))
	var heads: Array = c.heads.get(kind, c.heads.any)
	var head: Array = heads[r.randi() % heads.size()]
	var right := r.randf() < 0.2
	var truth: String = best.get("text", "Nothing whatever has happened. People are asked to stay calm.")
	var out := {"day": day, "no": day / EVERY + 1, "head": head[0], "sub": head[1], "pic": Woodcut.STOCK[r.randi() % Woodcut.STOCK.size()], "truth": truth, "right": right}
	out["body"] = "%s %s" % [truth, c.right[r.randi() % c.right.size()]] if right else "%s %s" % [_twist(w, truth, r), c.wrong[r.randi() % c.wrong.size()]]
	out["fix"] = c.fix[r.randi() % c.fix.size()].format({"truth": last.truth}) if not last.is_empty() and not last.right else c.fixes_small[r.randi() % c.fixes_small.size()]
	out["small"] = c.small[r.randi() % c.small.size()]
	return out
static func _twist(w: World, s: String, r: RandomNumberGenerator) -> String: # one thing in it is not so
	var digits := RegEx.create_from_string("\\d+")
	var m := digits.search(s)
	if m and int(m.get_string()) > 9: return s.left(m.get_start()) + str(int(m.get_string()) * r.randi_range(2, 9)) + s.substr(m.get_end())
	var names: Array = w.s.setts.filter(func(t): return t.name in s).map(func(t): return t.name)
	if not names.is_empty(): return s.replace(names[0], w.s.setts[r.randi() % w.s.setts.size()].name)
	return s
static func sheet_pages(w: World) -> Array:
	var list: Array = w.s.get("sheets", [])
	if list.is_empty(): return []
	var q: Dictionary = list[0]
	return [{"title": "The sheet, number %d" % q.no, "kind": "sheet", "hand": "print", "pic": q.pic, "head": q.head, "sub": q.sub, "text": q.body},
		{"title": "The sheet, number %d, the other side" % q.no, "kind": "sheet", "hand": "print", "text": "%s\n\n%s\n\n%s" % [q.fix, q.small, Content.file("sheets").printer]}]
