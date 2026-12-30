class_name Telling extends RefCounted
## A scene from a file, one step at a time. It knows nothing about the country or the screen: Talk plays it, and a test can run through it a hundred times.
## A scene is {start, beats: {name: [steps]}}. A step is one of these, and any that is a record may have "if": {facts}.
##   ["berta", "words"]        somebody speaks. "*" is what you see, "you" is you. A third thing, {facts}, is when it may be said: that is how somebody stands in
##   {"wait": 2}               nothing, for a while
##   {"choose": [{"say", "to", "if", "do"}], "secs": 14, "silent": "beat"}     what you may say or do. Saying nothing is always allowed
##   {"to": "beat"}            go on there
##   anything else             something for whoever is playing it to do: mien, hands, look, go, gone, remember, mark, sound, hours, give, act
var data := {}
var facts: Callable
var beat := ""
var left: Array = []
var over := false
var used := {}              # answers already given: each is there once, unless it says "again"

func _init(d: Dictionary, f: Callable) -> void:
	data = d
	facts = f
	go(d.get("start", d.beats.keys()[0]))

func go(b: String) -> void:
	beat = b
	left = data.beats.get(b, []).duplicate()
	over = false

func next() -> Dictionary: # {who, say} or a step or {over: true}
	for guard in 200:
		if left.is_empty():
			over = true
			return {"over": true}
		var s: Variant = left.pop_front()
		if s is Array:
			if s.size() > 2 and not Lines.fits(s[2], facts.call()): continue
			return {"who": s[0], "say": s[1]}
		if s.has("if") and not Lines.fits(s["if"], facts.call()): continue
		if s.has("choose"):
			var can := answers(s)
			if can.is_empty() and not s.has("silent"): continue
			return s
		if s.has("to"):
			go(s.to)
			continue
		return s
	push_error("A scene goes round and round at %s" % beat)
	over = true
	return {"over": true}

func answers(s: Dictionary) -> Array:
	var now: Dictionary = facts.call()
	return s.choose.filter(func(o): return not used.has(o.get("id", o.say)) and Lines.fits(o.get("if", {}), now))
func answer(o: Dictionary) -> void:
	if not o.get("again", false): used[o.get("id", o.say)] = true
	if o.has("to"): go(o.to)

## What is wrong with a scene, for the test: beats that nothing leads to, roads that lead nowhere, people nobody introduced.
const STEPS := ["if", "to", "choose", "silent", "secs", "wait", "mien", "hands", "look", "remember", "mark", "sound", "hours", "gold", "act", "gone", "over", "say", "who"]
static func faults(id: String, d: Dictionary) -> Array:
	var out := []
	var reach := {}
	var todo := [d.get("start", d.beats.keys()[0])]
	for k in ["leave", "cut"]: if d.get(k, "") != "": todo.append(d[k]) # "" is somebody who may be walked away from, and says nothing
	todo.append_array(d.get("cues", [])) # beats that something out in the world begins
	while not todo.is_empty():
		var b: String = todo.pop_back()
		if reach.has(b): continue
		reach[b] = true
		if not d.beats.has(b):
			out.append("%s: nothing is called %s" % [id, b])
			continue
		for s in d.beats[b]:
			if s is Array:
				if s.size() < 2 or s.size() > 3 or s.size() == 3 and not s[2] is Dictionary: out.append("%s/%s: a speech wants somebody and some words" % [id, b])
				elif not s[0] in ["*", "you"] and not d.get("who", {}).has(s[0]): out.append("%s/%s: who is %s?" % [id, b, s[0]])
				elif String(s[1]).length() > 170: out.append("%s/%s: that is a speech of %d letters: %s" % [id, b, String(s[1]).length(), s[1]])
				continue
			for k in s: if not k in STEPS: out.append("%s/%s: nobody knows how to %s" % [id, b, k])
			for x in [s] + s.get("choose", []): for k in x.get("if", {}): # an array is any one of those. A range is [">", 40]
				if x["if"][k] is Array and x["if"][k].any(func(v): return v is float and v >= 999.0): out.append("%s/%s: %s is not a range" % [id, b, x["if"][k]])
			for k in ["to", "silent"]: if s.has(k): todo.append(s[k])
			for o in s.get("choose", []): if o.has("to"): todo.append(o.to)
	for b in d.beats: if not reach.has(b): out.append("%s: nobody ever gets to %s" % [id, b])
	return out
