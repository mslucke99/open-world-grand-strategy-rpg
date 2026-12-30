class_name Eight extends RefCounted
## Eight lines that one watch says to the next. Everybody still says one of them, somewhere, and thinks that it is about something else. hero.eight = {k: {h, place}}: the ones
## you have heard, where you heard them. Nothing puts them together for you.
static func lines() -> Array: return Content.file("eight").lines
static func seen(k: String) -> Array: return Content.file("eight").seen.get(k, [])
static func heard(h: Dictionary, k: String) -> bool: return h.get("eight", {}).has(k)
static func hear(w: World, h: Dictionary, k: String, place: String) -> bool: # true the first time
	var q: Dictionary = h.get_or_add("eight", {})
	if q.has(k): return false
	q[k] = {"h": w.s.hour, "place": place}
	return true
static func notes(h: Dictionary) -> Array: # oldest first: [{h, text}]
	var out := []
	for l in lines(): if heard(h, l.k): out.append({"h": h.eight[l.k].h, "text": String(l.heard).format({"place": h.eight[l.k].place})})
	out.sort_custom(func(a, b): return a.h < b.h)
	return out
