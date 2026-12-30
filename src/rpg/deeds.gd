class_name Deeds extends RefCounted
## What you have done, kept so that you can tell somebody: hero.h.deeds = [{h, kind, place, n, told}]. The words are in content/lines/told.json.
const MOST := 80

static func keep(w: World, h: Dictionary, kind: String, at: Vector2, name_ := "") -> void:
	if not Content.file("lines/told").has(kind): return
	var list: Array = h.get_or_add("deeds", [])
	var place: String = name_ if name_ != "" else w.nearest_sett(at).name
	for d in list.slice(-6): if d.kind == kind and d.place == place and w.s.hour - d.h < 48.0: return # the same story
	list.append({"h": w.s.hour, "kind": kind, "place": place, "n": posmod(hash([w.s.seed, w.s.hour, kind, place]), 1000), "told": false})
	if list.size() > MOST:
		var old: Array = list.filter(func(d): return d.told)
		list.erase(old[0] if not old.is_empty() else list[0])

static func text(d: Dictionary) -> String:
	var all: Array = Content.file("lines/told")[d.kind]
	return String(all[int(d.n) % all.size()]).format({"place": d.place})

static func untold(h: Dictionary) -> Array: # newest first
	var out: Array = h.get("deeds", []).filter(func(d): return not d.told)
	out.reverse()
	return out

static func small(w: World) -> Dictionary: # there is always something: boots, supper, a horse
	return {"h": w.s.hour, "kind": "road", "place": "", "n": int(w.s.hour / 24.0) + int(w.s.seed) % 7, "told": false}
