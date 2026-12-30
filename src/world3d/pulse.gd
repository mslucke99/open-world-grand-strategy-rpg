class_name Pulse extends RefCounted
## Nobody can fight hand to hand for two hours. A battle in the open goes in pushes of a minute or so, with lulls between them, in which people drink, swear, look to see
## who is missing, and call things across. Anything the battle turns on happens in the lulls, or grows out of one: see Hinge.
const PUSH := [58.0, 86.0]
const LULL := [24.0, 34.0]
const MOST := 5
const LINE := 15.0           # how far each side stands from the middle when it stops
const LANES := 3
var L: LiveBattle
var n := 1
var rest := false
var t := 70.0
var since := 0.0
var lanes := [[], []]        # by side: the companies in front, [{army, at, n0}], and the others wait their turn
var _base := [0, 0]
var _said := 0
var _talk := 3.0
var _hold := 0.0
var going := -1              # the side that is walking away
var _go := 0.0
var _named := false
var _queue: Array = []       # what is to be called across, [when, who, text]
static var brisk := 1.0      # for tests: how fast it all goes

func _init(battle: LiveBattle) -> void:
	L = battle
	t = randf_range(PUSH[0], PUSH[1])
	for s in 2: _line_up(s)

func text(k: String) -> String: return Content.file("battles")[k].pick_random()
func say(s: String) -> void: L.f.talk.aside(s)
func down(s: int) -> int: return L.fell[s] + L.ran[s] + L.taken[s]

## Three companies of each side stand in front. Whoever has been cut up goes back, and others take their place.
func _line_up(s: int) -> void:
	var w := G.world
	var all := []
	for id in L.hosts(s):
		var a := w.army(id)
		if a.is_empty() or a.get("patrol", false): continue
		Companies.settle(w, a)
		for c in a.companies: if c.n > 12.0: all.append({"army": id, "at": c.at, "n0": c.n, "lost": L.hit(id, c.at)})
	for x in all: if Companies.of(w.army(x.army), x.at).get("beside", -99.0) > w.s.hour - 30.0: x.n0 += 400.0 # you said that you would stand with them, so they are in front
	all.sort_custom(func(x, y): return x.n0 - x.lost * 2.0 > y.n0 - y.lost * 2.0)
	for x in all: x.n0 = Companies.of(w.army(x.army), x.at).n
	var keep: Array = lanes[s].filter(func(q): return all.any(func(x): return x.army == q.army and x.at == q.at and x.lost < x.n0 * 0.45))
	for x in all:
		if keep.size() >= LANES: break
		if not keep.any(func(q): return q.army == x.army and q.at == x.at): keep.append(x)
	lanes[s] = keep
func lane_of(s: int, i: int) -> Vector3: # the middle of a company's piece of the line
	var side := L._approach.cross(Vector3.UP)
	var k := maxi(lanes[s].size(), 1)
	return L.f.at(L.f.flat(L.center + L._approach * (LINE if s == 0 else -LINE) + side * (i - (k - 1) * 0.5) * 13.0))
func enlist(s: int, u: Actor) -> Vector3: # which company somebody belongs to, and where that puts them; INF when nobody has any
	if s > 1 or lanes[s].is_empty(): return Vector3.INF
	var i := 0
	var least := 99
	for k in lanes[s].size():
		var here := people(s, k).size()
		if here < least:
			least = here
			i = k
	u.company = lanes[s][i]
	return lane_of(s, i)
func people(s: int, i: int) -> Array: return L.units[s].filter(func(u): return is_instance_valid(u) and not u.dead and u.mood < 4 and not lanes[s].is_empty() and i < lanes[s].size() and u.company == lanes[s][i])

func tick(dt: float) -> void:
	dt *= brisk
	since += dt
	if going >= 0: return _leaving(dt)
	t -= dt
	if not _queue.is_empty() and since >= _queue[0][0]:
		var q: Array = _queue.pop_front()
		if q[1] != "": L.f.talk.remark(q[1], q[2], q[3])
		else: say(q[2])
	if not rest:
		var worn := false
		for s in 2: if down(s) - _base[s] >= maxi(9, int(L._want(s) * 0.6)): worn = true
		if (t <= 0.0 or worn and since > 24.0) and n < MOST and L.men(0) > L.men0(0) * 0.36 and L.men(1) > L.men0(1) * 0.32: stop()
		return
	_hold -= dt
	if _hold <= 0.0:
		_hold = 0.4
		for s in mini(L.units.size(), 2): for u in L.units[s]: _stand(u, s)
		L.hinge.look()
	if t <= 0.0: start()

func _stand(u: Actor, s: int) -> void: # back in line, face to them
	if u.dead or u.mood == 4 or not u.captain.is_empty() and lanes[s].is_empty(): return
	var k: int = lanes[s].find(u.company) if not u.company.is_empty() else posmod(u.get_instance_id(), maxi(lanes[s].size(), 1))
	var spread := Vector3(((u.get_instance_id() / 64) % 7 - 3) * 1.7, 0, 0).rotated(Vector3.UP, atan2(L._approach.x, L._approach.z))
	u.post = lane_of(s, maxi(k, 0)) + spread + L._approach * (((u.get_instance_id() / 448) % 3) * 1.6 * (1.0 if s == 0 else -1.0))
	if u.position.distance_to(u.post) < 1.6 and u.target == null: u.rotation.y = lerp_angle(u.rotation.y, atan2(L._approach.x, L._approach.z) * 1.0 + (0.0 if s == 0 else PI), 0.35)

func stop() -> void: # it drops like a wind
	rest = true
	t = randf_range(LULL[0], LULL[1])
	since = 0.0
	L.f.soundscape.hush = 0.5
	for g in L.units: for u in g:
		if not is_instance_valid(u) or u.dead: continue
		u.target = null
		u._pending = -1.0
	for s in mini(L.units.size(), 2): for u in L.units[s]: _stand(u, s)
	_queue = [[1.2, "", text("rest"), Color.WHITE]]
	L.hinge.find(false)
	if not L.hinge.busy(): _calls()
	else: _queue = [[t - 3.0, "", text("again"), Color.WHITE]] # there is something else to listen to

func _calls() -> void: # what is said in a lull: who is missing, and something shouted across
	var w := G.world
	var me: int = clampi(L.my_side, 0, 1)
	var foe: Color = w.nation(L.nat(1 - me)).color.lerp(Color.WHITE, 0.62)
	var ours: Color = w.nation(L.nat(me)).color.lerp(Color.WHITE, 0.62)
	if n == 1:
		_queue.append([7.0, "Somebody over there", "\"%s\"" % Reason.says(w, L.b, 1 - me, true), foe])
	else:
		var q := Lines.choose(w, Content.file("battles").lull, {"sky": w.logistics.weather(), "season": Country.season(w), "night": not World.daylight(w.s.hour), "even": absf(L.men(0) / maxf(L.men0(0), 1.0) - L.men(1) / maxf(L.men0(1), 1.0)) < 0.15}, _luck())
		if not q.is_empty():
			Lines.note(w, q.id)
			var names := {"home": Companies.name_of(w, lanes[1 - me][0].at) if not lanes[1 - me].is_empty() and lanes[1 - me][0].at != Companies.NONE else "home"}
			var first: String = "us" if q.find_key(q.us) == "us" and q.keys().find("us") < q.keys().find("them") else "them"
			var at_ := 7.0
			for k in [first, "them" if first == "us" else "us", "again"]:
				if not q.has(k): continue
				var them: bool = k == "them" or k == "again" and first == "them"
				_queue.append([at_, "Somebody over there" if them else "Somebody behind you", "\"%s\"" % String(q[k]).format(names), foe if them else ours])
				at_ += 2.6
	var worst := {}
	for x in lanes[me]: if x.at != Companies.NONE and (worst.is_empty() or L.hit(x.army, x.at) > L.hit(worst.army, worst.at)): worst = x
	if not worst.is_empty():
		var lost := roundi(L.hit(worst.army, worst.at))
		_queue.append([16.0, "", (text("missing") if lost >= 3 else text("few")).format({"n": Companies.count(lost, true), "m": Companies.count(lost), "place": Companies.name_of(w, worst.at)}), Color.WHITE])
	if not L.beside.is_empty() and L.beside.at != Companies.NONE and not _named: # once in a battle. It could say it of any of them, and it does not
		_named = true
		_queue.append([11.5, "", text("beside").format({"who": Companies.says(Companies.person(w, L.beside.at, int(Companies.home(w, L.beside.at).dead) + 2))}), Color.WHITE])
	_queue.append([t - 3.0, "", text("again"), Color.WHITE])
	_queue.sort_custom(func(x, y): return x[0] < y[0])
func _luck() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r

func start() -> void: # and up again
	rest = false
	since = 0.0
	_queue = []
	L.f.soundscape.hush = 1.0
	var off := _had_enough()
	if off >= 0: return leave(off)
	n += 1
	t = randf_range(PUSH[0], PUSH[1])
	for s in 2:
		_base[s] = down(s)
		_line_up(s)
		for u in L.units[s]: if not lanes[s].is_empty() and not u.company in lanes[s]: enlist(s, u)
	for g in L.units: for u in g: u.post = Vector3.INF
	Sfx.play("command")
	L.hinge.find(true)

## A side that is plainly losing goes home in good order if it is let. Most battles end like this, and not with the last thatcher.
func _had_enough() -> int:
	if n < 2 or L.units.size() > 2: return -1
	var a := L.men(0) / maxf(L.men0(0), 1.0)
	var d := L.men(1) / maxf(L.men0(1), 1.0)
	if absf(a - d) < 0.17 or minf(a, d) > 0.66: return -1
	return 0 if a < d else 1

# ---------------------------------------------------------------- walking away
func leave(s: int) -> void:
	going = s
	_go = 17.0
	since = 0.0
	L.b["drew"] = s
	L.f.soundscape.hush = 0.55
	Sfx.play("command")
	say(text("we_draw_off") if s == L.my_side else text("draws_off"))
	for u in L.units[s]:
		if not is_instance_valid(u) or u.dead: continue
		u.target = null
		u.post = L._refuge(s, u)
	L.hinge.parting(s)

func _leaving(dt: float) -> void:
	_go -= dt
	for u in L.units[going]: if is_instance_valid(u) and not u.dead and u.mood < 4 and u.post == Vector3.INF: u.post = L._refuge(going, u)
	if L.hinge.busy(): return
	if _go <= 0.0 or L.units[going].is_empty(): L._finish(going == 1)
func quiet() -> bool: return rest or going >= 0
