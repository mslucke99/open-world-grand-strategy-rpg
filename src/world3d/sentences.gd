class_name Sentences extends RefCounted
## Spells you say. hero.h.sentences = [{verb, shape, bind, price}], hero.h.words = shapes and bindings you have learnt.
## A verb is in your mouth only while your side holds a sanctum of its tradition, or while you carry something it was carved into.
const VERBS := {
	"burn": {"theme": "fire", "text": "Sets them alight."}, "chill": {"theme": "frost", "text": "Slows, then stops. Water freezes hard enough to walk on."},
	"leap": {"theme": "storm", "text": "Throws you there, and everyone near it back."}, "mend": {"theme": "faith", "text": "Heals your side."},
	"veil": {"theme": "shadow", "text": "Hides you, and they lose whoever they were after."}, "bind": {"theme": "bulwark", "text": "Holds them where they stand."},
	"break": {"theme": "great", "text": "Opens armour, shields and stances."}, "call": {"theme": "command", "text": "Brings them all to one place."}}
const SHAPES := {
	"bolt": {"cost": 14.0, "k": 1.5, "text": "one of them"}, "ring": {"cost": 20.0, "k": 1.0, "text": "everyone round you"}, "wall": {"cost": 26.0, "k": 0.45, "text": "a line across the way, for eight seconds"},
	"breath": {"cost": 20.0, "k": 1.25, "text": "everyone in front of you"}, "thread": {"cost": 22.0, "k": 0.9, "text": "from one to the next, five times"}, "storm": {"cost": 32.0, "k": 0.55, "text": "a wide place, five times over"},
	"seed": {"cost": 24.0, "k": 2.0, "text": "a place, three seconds from now"}, "rune": {"cost": 24.0, "k": 1.9, "text": "a place, when somebody steps there"}}
const BINDS := {
	"now": {"cost": 1.0, "k": 1.0, "text": "at once"}, "struck": {"cost": 0.9, "k": 1.35, "text": "when I am struck"}, "still": {"cost": 1.7, "k": 0.6, "text": "while I stand still"},
	"spoken": {"cost": 1.8, "k": 0.55, "text": "until I speak again"}, "dawn": {"cost": 1.5, "k": 1.0, "text": "at dawn"}}
const PRICES := {
	"mana": {"k": 1.0, "text": "mana"}, "health": {"k": 1.1, "text": "blood"}, "sound": {"k": 1.1, "text": "my voice, for twenty seconds"},
	"warmth": {"k": 1.15, "text": "warmth, for half a minute"}, "memory": {"k": 3.2, "text": "a memory of somebody"}}
const START := ["bolt", "ring", "now"]

var f: Node3D
var live := []                           # what is still happening: {s, p (map Vector2), n, t, every, r, k, wait}
var armed := {}                          # a sentence waiting to be struck
var held := {}                           # one being said while still, or until spoken again
var mute := 0.0
var ice := []                            # [{p, r, t}] frozen water
func _init(field: Node3D) -> void: f = field

static func text(s: Dictionary) -> String: return "%s, %s, %s. Paid with %s." % [s.verb.capitalize(), s.shape, BINDS[s.bind].text, PRICES[s.price].text]
static func words(h: Dictionary) -> Array: return h.get_or_add("words", START.duplicate())
static func unknown(h: Dictionary) -> Array: return (SHAPES.keys() + BINDS.keys()).filter(func(k): return not k in words(h))
static func carved(h: Dictionary) -> Array: return h.gear.values().filter(func(i): return i != null and i.has("word")).map(func(i): return i.word)
## Where a verb comes from today, or "" when it has gone quiet.
static func voice(w: World, h: Dictionary, verb: String) -> String:
	if verb in carved(h): return "what you carry"
	if h.skills[VERBS[verb].theme].lvl < 12: return ""
	if w.s.get("warrant", 70.0) <= 0.0: return ""
	for t in w.s.setts: if t.owner == w.s.player_nation and t.theme == VERBS[verb].theme and int(t.site) == 0: return t.name
	return ""
static func cost(hero: Hero, s: Dictionary) -> float: return SHAPES[s.shape].cost * BINDS[s.bind].cost * (1.0 - hero.st("cost")) * (1.0 - 0.02 * Crafts.rank(hero.h, "lore"))
static func remembered(w: World) -> Array: # who you could forget, the dearest first
	var out := []
	for sid in w.s.get("folk", {}): for p in w.s.folk[sid].people: if p.regard >= 20.0 and p.state != "dead" and not p.get("forgotten", false): out.append(p)
	out.sort_custom(func(a, b): return a.regard > b.regard)
	return out

func block(s: Dictionary) -> String:
	if s.is_empty(): return "You have not put a sentence together yet  [C]"
	if mute > 0.0: return "You have no voice for %.0f more seconds" % mute
	if voice(G.world, G.hero.h, s.verb) == "": return "\"%s\" is quiet in your mouth. The stone it came from is not ours" % s.verb.capitalize()
	var c := cost(G.hero, s)
	match s.price:
		"mana": if G.hero.mp < c: return "Not enough mana"
		"health": if G.hero.hp <= c * 1.4: return "You have not got the blood for it"
		"memory": if remembered(G.world).is_empty(): return "There is nobody dear enough to forget"
	return ""

func speak(s: Dictionary, agreed := false) -> void:
	if not held.is_empty(): # said again: let it go
		held = {}
		G.say("You let it go.", Color.GRAY)
		return
	var why := block(s)
	if why != "":
		G.say(why, Color.GRAY)
		return
	if s.price == "memory" and not agreed: # the actual price, before you agree to it
		G.ui.open_price(s, remembered(G.world)[0])
		return
	var pl: Actor = f.player
	var c := cost(G.hero, s)
	match s.price:
		"mana": G.hero.mp -= c
		"health": G.hero.hp -= c * 1.2
		"sound": mute = 20.0
		"warmth":
			pl.chill = 3.0
			pl.buffs.append({"mods": {"move": -0.18, "armor": -12.0}, "t": 30.0, "id": "cold"})
	pl.swing(0.45)
	pl.lock_face = 0.4
	Sfx.play("faith" if s.verb == "mend" else "storm")
	var k: float = SHAPES[s.shape].k * BINDS[s.bind].k * PRICES[s.price].k
	match s.bind:
		"now": _shape(s, k, pl.aim_point(45.0))
		"struck":
			armed = {"s": s, "k": k, "t": 45.0}
			G.say("It waits under your skin.", DB.COLORS[VERBS[s.verb].theme])
		"still", "spoken": held = {"s": s, "k": k, "t": 0.0, "n": 14 if s.bind == "spoken" else 8, "at": f.flat(pl.position), "aim": f.flat(pl.aim_point(45.0))}
		"dawn":
			G.world.s.get_or_add("dawn_words", []).append({"verb": s.verb, "pos": f.flat(pl.position), "k": PRICES[s.price].k, "h": G.world.s.hour})
			G.say("You say it to the ground. It will be answered at first light.", DB.COLORS[VERBS[s.verb].theme])
	G.hero.gain(VERBS[s.verb].theme, 6.0 + c * 0.35, G.world)

func struck(by: Actor) -> void:
	if armed.is_empty(): return
	var q := armed
	armed = {}
	_shape(q.s, q.k, by.chest() if by != null and is_instance_valid(by) else f.player.position)

func tick(dt: float) -> void:
	mute = maxf(mute - dt, 0.0)
	if not armed.is_empty():
		armed.t -= dt
		if armed.t <= 0.0: armed = {}
	if not held.is_empty():
		held.t -= dt
		if held.s.bind == "still" and f.player.position.distance_to(f.at(held.at)) > 1.6 or f.player.dead or held.n <= 0: held = {}
		elif held.t <= 0.0:
			held.t = 1.5
			held.n -= 1
			_shape(held.s, held.k, f.at(held.aim, 1.0))
	for q in ice.duplicate():
		q.t -= dt
		if q.t <= 0.0 and f.flat(f.player.position).distance_to(q.p) > q.r + 1.0: ice.erase(q)
	for q in live.duplicate():
		q.t -= dt
		if q.t > 0.0: continue
		var p: Vector3 = f.at(q.p)
		if q.get("wait", false): # a rune: is anybody there yet?
			q.t = 0.2
			q.life -= 0.2
			if q.life <= 0.0: live.erase(q)
			if not f.near(p, q.r * 0.6).any(func(e): return f.hostile(f.player, e)): continue
			q.wait = false
			q.n = 1
		_strike(q.s, q.k, p, q.r)
		q.n -= 1
		q.t = q.every
		if q.n <= 0: live.erase(q)

func _shape(s: Dictionary, k: float, aim: Vector3) -> void:
	var pl: Actor = f.player
	var here := f.flat(pl.position) as Vector2
	var to := (f.flat(aim) as Vector2) - here
	var dir: Vector2 = to.normalized() if to.length() > 0.2 else Vector2(-sin(pl.yaw), -cos(pl.yaw))
	var far: Vector2 = here + dir * clampf(to.length(), 2.0, 45.0)
	var big: float = 1.0 + G.hero.st("aoe")
	match s.shape:
		"bolt":
			f.fx_beam(pl.chest(), aim, DB.COLORS[VERBS[s.verb].theme])
			_strike(s, k, f.at(far), 2.2)
		"ring": _strike(s, k, pl.position, 6.5 * big)
		"breath": for i in 3: _strike(s, k * 0.6, f.at(here + dir * (2.5 + i * 3.2)), (1.8 + i * 0.9) * big)
		"thread":
			var at := far
			var seen := []
			for i in 5:
				var next: Actor = null
				for e in f.near(f.at(at), 10.0): if not e in seen and e != pl and (e.side == pl.side if s.verb == "mend" else f.hostile(pl, e)) and (next == null or f.flat(e.position).distance_to(at) < f.flat(next.position).distance_to(at)): next = e
				if next == null: break
				seen.append(next)
				f.fx_beam(f.at(at, 1.2), next.chest(), DB.COLORS[VERBS[s.verb].theme])
				at = f.flat(next.position)
				_strike(s, k * pow(0.9, i), next.position, 0.9)
		"wall": for i in 7: live.append({"s": s, "k": k, "p": here + dir * clampf(to.length(), 4.0, 14.0) + dir.orthogonal() * (i - 3) * 2.6 if s.verb != "chill" else here + dir * (2.0 + i * 3.4), "r": 2.0, "n": 6, "every": 1.35, "t": 0.02 * i})
		"storm": live.append({"s": s, "k": k, "p": far, "r": 7.0 * big, "n": 5, "every": 0.9, "t": 0.2})
		"seed": live.append({"s": s, "k": k, "p": far, "r": 5.5 * big, "n": 1, "every": 1.0, "t": 3.0})
		"rune": live.append({"s": s, "k": k, "p": far, "r": 4.5 * big, "n": 1, "every": 1.0, "t": 0.2, "wait": true, "life": 90.0})

func _strike(s: Dictionary, k: float, p: Vector3, r: float) -> void:
	var pl: Actor = f.player
	var theme: String = VERBS[s.verb].theme
	var amount: float = pl.damage(theme) * k
	f.fx_ring(p, r, DB.COLORS[theme])
	f.sound(theme if Sfx.DEFS.has(theme) else "swing", p)
	if s.verb == "chill" and not f.land.water_at(f.flat(p)).is_empty(): ice.append({"p": f.flat(p), "r": maxf(r, 2.4), "t": 40.0})
	if s.verb == "mend":
		var got: float = f.heal(pl, amount * 0.55) if pl.position.distance_to(p) <= r + 1.0 else 0.0
		for e in f.near(p, r): if e != pl and e.side == pl.side and not e.calm: got += f.heal(e, amount * 0.6)
		G.hero.gain("faith", got * 0.1, G.world)
		return
	if s.verb == "veil" and (s.shape == "ring" or pl.position.distance_to(p) <= r): pl.veil = maxf(pl.veil, 2.0 + 2.5 * k)
	if s.verb == "leap" and s.shape in ["bolt", "ring", "breath"] and pl.position.distance_to(p) > 2.5:
		pl.position = f.at(f.flat(f.resolve(p, pl.radius)))
	for e in f.near(p, r + 0.4):
		if not f.hostile(pl, e): continue
		match s.verb:
			"burn": f.hit(pl, e, amount, theme, {"status": "burn", "area": true, "ability": true})
			"chill": f.hit(pl, e, amount * 0.6, theme, {"status": "chill", "area": true, "ability": true})
			"leap":
				f.hit(pl, e, amount * 0.6, theme, {"stagger": 0.6, "area": true, "ability": true})
				e.position = f.at(f.flat(f.resolve(e.position + (e.position - p).slide(Vector3.UP).normalized() * 3.5, e.radius)))
			"veil":
				e.target = null
				e.buffs.append({"mods": {"dmg_all": -0.3}, "t": 4.0 * k, "id": "lost"})
			"bind":
				f.hit(pl, e, amount * 0.25, theme, {"area": true, "ability": true})
				if not e.boss: e.status["freeze"] = maxf(e.status.get("freeze", 0.0), minf(1.6 + 1.4 * k, 5.0))
			"break":
				f.hit(pl, e, amount * 0.7, theme, {"stagger": 0.9, "area": true, "ability": true})
				e.armor = maxf(e.armor - 12.0 * k, 0.0)
			"call":
				f.hit(pl, e, amount * 0.35, theme, {"area": true, "ability": true})
				e.position = f.at(f.flat(f.resolve(e.position.lerp(p, 0.65), e.radius)))
				e.target = pl

func on_ice(p: Vector2) -> bool: return ice.any(func(q): return q.p.distance_to(p) < q.r)

## What was said to the ground is answered on the map, whoever is there to see it.
static func dawn(w: World) -> void:
	for q in w.s.get("dawn_words", []):
		var k: float = q.k
		var t := w.nearest_sett(q.pos)
		var close: bool = t.pos.distance_to(q.pos) < World.radius(t) + 60.0
		var hosts: Array = w.s.armies.filter(func(a): return a.pos.distance_to(q.pos) < w.far(180.0))
		var foes: Array = hosts.filter(func(a): return w.at_war(a.nation, w.s.player_nation))
		var said := ""
		match q.verb:
			"burn": for a in foes:
				a.supply = maxf(a.supply - 22.0 * k, 0.0)
				said = "The wagons of the %s caught fire at first light, all at once." % a.name
			"mend": for a in hosts: if a.nation == w.s.player_nation:
				a.men = minf(a.men * (1.0 + 0.04 * k), World.ARMY_MAX)
				Morale.lift(a, 0.05 * k)
				said = "The sick of the %s woke up hungry." % a.name
			"veil": if close and t.owner == w.s.player_nation:
				t["hidden"] = {"by": w.s.player_nation, "uses": 3 + int(k)}
				said = "Nobody can say where the road to %s went. Its wagons still find it." % t.name
			"bind": for a in foes:
				a.until = maxf(a.until, w.s.hour) + 14.0 * k
				said = "The %s cannot find its boots, its orders or its road this morning." % a.name
			"break": if close and t.owner != w.s.player_nation:
				var fort := Siege.fort(w, t)
				for i in fort.walls.size(): fort.walls[i] = maxf(fort.walls[i] - 0.1 * k, 0.0)
				said = "The walls of %s have settled in the night. Badly." % t.name
			"call": for a in w.s.armies: if a.nation == w.s.player_nation and a.state == "idle" and said == "" and a.pos.distance_to(q.pos) < w.far(1200.0):
				Morale.lift(a, 0.1 * k)
				said = "The %s woke knowing exactly where you were." % a.name
			"chill": for c in w.s.get("ways", {}).values(): if c.has("cut") and c.cut.get("at", Vector2.INF).distance_to(q.pos) < w.far(120.0):
				c["ford"] = c.cut.at
				said = "The river stopped in the night, as far as the old bridge. Carts are crossing."
			"leap": if close:
				t["scare"] = 0.0
				said = "Everybody in %s woke in the wrong bed. Nobody was hurt." % t.name
		w.log_event("dawn_word", said if said != "" else "The word you left in the ground found nothing to do.", {"sid": t.id})
	w.s.erase("dawn_words")
