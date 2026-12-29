extends RefCounted
## For the playtest recorder: what the player did, and what was there to do and was passed by. Panels opened, answers picked and [E] pressed go down as they happen.
## On leaving a place it notes what could be done there, which of it came near enough to be offered, and which was taken up.
const EVERY := 0.25          # seconds between looks at the prompt on the screen
const LOOK := 3.0            # and at everything the place has to offer
const PASSED := 1.0          # a prompt shown for less than this was only walked across
const EXITS := ["Leave", "Close", "Back"]
const SOURCES := ["wayside", "fairground", "terrace", "beacon", "alley", "auction", "breadline", "citywork", "strangers", "wartable", "molehunt", "moot", "surveyor",
	"ringwork", "chartering", "bench", "runner", "picket", "council", "envoy", "courier", "prowl", "guildwork"]

var put: Callable            # (kind, data): writes a line
var tally := {}              # prompt: {shown, used, seconds}
var panels := {}             # panel: {opened, answered}
var near := {}               # the prompt on the screen: {key, label, seconds, used}
var here := {}               # the place you are in: {sid, name, seconds, there, shown, used, answers, calls}
var panel := {}              # the panel that is open: {name, title, offered, blocked, answers}
var _t := 0.0
var _look := 0.0
var _digits := RegEx.create_from_string("\\d+")

func _init(put_: Callable) -> void:
	put = put_
	G.ui.opened.connect(_opened)
	G.ui.picked.connect(_picked)
	G.ui.closing.connect(_left_panel)
	G.ui.hud.used.connect(_used)

func key(label: String) -> String: # the same offer, whoever makes it and whatever the number in it
	return "Talk to somebody" if label.begins_with("Talk to ") else _digits.sub(label, "#", true)

# ---------------------------------------------------------------- panels
static func plain(b: Node) -> String: return b.get_parsed_text() if b is RichTextLabel else ""
static func words(b: Button) -> String: # a row of buttons that all say "Mark" also says what each one marks
	for c in b.get_parent().get_children():
		if b.get_parent() is HBoxContainer and plain(c) != "": return "%s: %s" % [plain(c).left(70), b.text.left(90)]
	return b.text.left(160)
func _opened() -> void:
	_left_panel()
	var ui: CanvasLayer = G.ui
	var title := ""
	for c in ui.body.find_children("*", "RichTextLabel", true, false):
		title = plain(c)
		if title != "": break
	panel = {"name": String(ui.builder.get_method()).trim_prefix("_").trim_suffix("_panel"), "title": title.left(90), "offered": [], "blocked": [], "answers": 0}
	for b in ui.body.find_children("*", "Button", true, false):
		if b.text in EXITS or b.text == "": continue
		var list: Array = panel.blocked if b.disabled else panel.offered
		if list.size() < 24: list.append(words(b))
	var p: Dictionary = panels.get_or_add(panel.name, {"opened": 0, "answered": 0})
	p.opened += 1
	put.call("panel_opened", {"panel": panel.name, "title": panel.title, "offered": panel.offered, "blocked": panel.blocked})
func _picked(button: Button) -> void:
	if button.text in EXITS: return
	if not panel.is_empty():
		panel.answers += 1
		if panel.answers == 1: panels[panel.name].answered += 1
	if not here.is_empty(): here.answers += 1
	put.call("answer", {"panel": panel.get("name", ""), "title": panel.get("title", ""), "answer": words(button)})
func _left_panel() -> void:
	if not panel.is_empty() and panel.answers == 0 and not panel.offered.is_empty():
		put.call("panel_left_unanswered", {"panel": panel.name, "title": panel.title, "offered": panel.offered})
	panel = {}

# ---------------------------------------------------------------- prompts
func _used(label: String) -> void:
	var k := key(label)
	tally.get_or_add(k, {"shown": 1, "used": 0, "seconds": 0.0}).used += 1
	if near.get("key", "") == k: near.used = true
	if not here.is_empty():
		here.shown[k] = true
		here.used[k] = true
	put.call("used", {"label": label})
func _prompt(label: String, dt: float) -> void:
	var k := key(label) if label != "" else ""
	if near.get("key", "") != k:
		if not near.is_empty() and not near.used and near.seconds >= PASSED and tally[near.key].used == 0 and not tally[near.key].has("told"):
			tally[near.key]["told"] = true
			put.call("prompt_passed", {"label": near.label, "seconds": snappedf(near.seconds, 0.1)})
		near = {}
		if k == "": return
		near = {"key": k, "label": label, "seconds": 0.0, "used": false}
		tally.get_or_add(k, {"shown": 0, "used": 0, "seconds": 0.0}).shown += 1
		if not here.is_empty(): here.shown[k] = true
	elif k != "":
		near.seconds += dt
		tally[k].seconds += dt

# ---------------------------------------------------------------- places
func tick(field: Node3D, at: Vector2, dt: float) -> void: # not while a panel is open
	_t += dt
	_look -= dt
	if not here.is_empty(): here.seconds += dt
	if _t < EVERY: return
	_prompt(G.ui.hud._spot.get("label", ""), _t)
	_t = 0.0
	if _look > 0.0: return
	_look = LOOK
	var w: World = G.world
	var t := w.nearest_sett(at) if field.dungeon == null else {}
	var inside: bool = not t.is_empty() and at.distance_to(t.pos) < World.radius(t) + (30.0 if here.get("sid", -1) == t.id else 12.0) # so the gate is not left ten times
	if not here.is_empty() and (not inside or here.sid != t.id): leave()
	if not inside: return
	if here.is_empty():
		here = {"sid": t.id, "name": t.name, "seconds": 0.0, "there": {}, "shown": {}, "used": {}, "answers": 0}
		put.call("arrived", {"place": t.name, "size": ["village", "town", "city"][t.type], "capital": t.type > 0 and Warden.is_capital(w, t), "ours": t.owner == w.s.player_nation, "calls": _calls(w, at)})
	for n in SOURCES: for s in field.get(n).spots(): here.there[key(s.label)] = true
func _calls(w: World, at: Vector2) -> Array: # what the journal says is going on here
	return Summons.calls(w, at).filter(func(c): return c.name == here.name).map(func(c): return c.text)
func leave() -> void:
	if here.is_empty(): return
	var w: World = G.world
	var never: Array = here.there.keys().filter(func(k): return not here.shown.has(k))
	var passed: Array = here.shown.keys().filter(func(k): return not here.used.has(k))
	put.call("left", {"place": here.name, "seconds": roundi(here.seconds), "answers": here.answers, "used": here.used.keys(), "passed_by": passed, "never_near": never,
		"calls_still_open": _calls(w, w.s.setts[here.sid].pos) if w != null and here.sid < w.s.setts.size() else []})
	here = {}
func ended(lost: bool) -> void: # back to the menu, another campaign, or the end of the session
	if lost: here = {}
	leave()
	near = {}
func summary() -> Dictionary:
	var out := {}
	for k in tally: out[k] = [tally[k].shown, tally[k].used, roundi(tally[k].seconds)]
	return {"prompts_shown_used_seconds": out, "panels": panels}
