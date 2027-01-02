class_name Logistics extends RefCounted

const STORAGE := [120.0, 190.0, 280.0]
const PRODUCTION := [1.9, 0.26, -0.46]
const CARGO := {"trade": 52.0, "relief": 92.0, "army": 76.0}
const WEATHER := ["Clear", "Rain", "Low fog", "Storm"]
const SITE_NAMES := {"watch": "Ridge watch", "wood": "Woodland hideout", "bridge": "Bridge watch"}
const PACE := [1.0, 0.82, 0.92, 0.65]
const HAUL := 2600.0          # how far (metres of road) captors will drive a prize; beyond that they burn it

var _world: WeakRef
var _posts_by_edge := {}

func _init(world: World) -> void:
	_world = weakref(world)
	var s: Dictionary = world.s
	s.get_or_add("caravans", [])
	s.get_or_add("posts", [])
	s.get_or_add("convoy_checks", {})
	for t in s.setts:
		t.get_or_add("food", STORAGE[t.type] * (0.66 if t.type == 2 else 0.72))
		t.get_or_add("trade", 0.65)
		t.get_or_add("shipment", s.hour + 8 + posmod(hash([s.seed, t.id]), 36))
	for a in s.armies: a.get_or_add("supply", 84.0)
	if not s.has("logistics_version"):
		_make_posts(world)
		s["logistics_version"] = 1
	for post in s.posts:
		_posts_by_edge.get_or_add(edge_key(post.a, post.b), []).append(post)

func world() -> World: return _world.get_ref()

static func edge_key(a: int, b: int) -> Vector2i: return Vector2i(mini(a, b), maxi(a, b))

func weather() -> int:
	var fixed: Dictionary = world().s.get("sky", {}) # a story may ask for a morning
	if fixed.get("until", -INF) > world().s.hour: return fixed.is
	return weather_at(world().s.hour)

var _asked := INF # the hour and the birth day last asked about: nearly everybody asks about the same one
var _born := INF
var _sky := 0
func weather_at(hour: float) -> int:
	var w := world()
	var born: float = w.s.get("born", 0.0)
	if hour == _asked and born == _born: return _sky
	_asked = hour
	_born = born
	var window := floori(hour / 18.0)
	var roll := posmod(hash([w.s.seed, window, "weather"]), 10)
	var day := fmod(hour / 24.0 + w.s.get("born", 0.0), Country.YEAR)
	var season := int(day / (Country.YEAR / 4.0)) % 4
	var table: Array = Country.SKIES[season]
	_sky = 3
	for i in 3: if roll < table[i]:
		_sky = i
		break
	return _sky

func road_factor(on_road: bool) -> float:
	var sky := weather()
	return PACE[sky] if on_road else [1.0, 0.73, 0.88, 0.52][sky]

func _make_posts(w: World) -> void:
	for bridge in w.land.bridges:
		var edge: Vector2i = bridge.edge
		_add_post(w, edge.x, edge.y, bridge.post, "bridge")
	for edge in w.s.edges:
		var a: Dictionary = w.s.setts[edge[0]]
		var b: Dictionary = w.s.setts[edge[1]]
		var key := posmod(hash([w.s.seed, a.id, b.id, "post"]), 12)
		if key >= 5: continue
		var p := Land.road_point(a.pos, b.pos, 0.5)
		if w.s.posts.any(func(q): return q.pos.distance_squared_to(p) < 140.0 ** 2): continue
		var side: Vector2 = (b.pos - a.pos).normalized().orthogonal()
		var pick := Vector2.INF
		var score := -INF
		var kind := "watch" if key < 3 else "wood"
		for j in [-1, 1]:
			for i in [32.0, 54.0, 78.0, 102.0]:
				var point: Vector2 = p + side * j * i
				var h := w.land.raw(point.x, point.y)
				var slope := absf(w.land.raw(point.x + 5.0, point.y) - h) + absf(w.land.raw(point.x, point.y + 5.0) - h)
				if h < 4.0 or slope > 8.0 or not w.land.river_at(point).is_empty(): continue
				var biome := w.land.biome(point.x, point.y, h)
				if kind == "wood" and biome != Land.Biome.WOODLAND: continue
				var rank := h - slope * 1.8 if kind == "watch" else -slope
				if rank > score:
					pick = point
					score = rank
		if pick == Vector2.INF or (kind == "watch" and w.land.raw(pick.x, pick.y) < 29.0): continue
		_add_post(w, a.id, b.id, pick, kind)

func _add_post(w: World, a: int, b: int, p: Vector2, kind: String) -> void:
	w.s.posts.append({"id": w.s.posts.size(), "a": a, "b": b, "pos": p, "kind": kind,
		"owner": -1, "until": 0.0, "rewarded": -120.0})

func post_name(p: Dictionary) -> String:
	var w := world()
	if p.kind == "bridge":
		return "%s–%s bridge" % [w.s.setts[p.a].name, w.s.setts[p.b].name]
	return "%s by %s" % [SITE_NAMES[p.kind], w.s.setts[p.a].name]

func claim(p: Dictionary, nat: int) -> bool:
	var w := world()
	if p.owner == nat and p.until > w.s.hour + 24.0: return false
	p.owner = nat
	p.until = w.s.hour + 108.0
	p["protected_until"] = w.s.hour + 42.0
	w.log_event("logistics", "%s now controls the road at %s for four days." % [w.nation(nat).name, post_name(p)], {"to": nat})
	return true

func _edge_post(a: int, b: int, nat: int, friendly: bool) -> Dictionary:
	for p in _posts_by_edge.get(edge_key(a, b), []):
		if p.owner >= 0 and (p.owner == nat if friendly else world().at_war(p.owner, nat)): return p
	return {}

func covered(p: Vector2, nat: int) -> bool:
	var w := world()
	if weather() == 2 or w.land.biome(p.x, p.y, w.land.raw(p.x, p.y)) == Land.Biome.WOODLAND: return true
	return w.s.posts.any(func(q): return q.owner == nat and q.pos.distance_squared_to(p) < 155.0 ** 2)

func market(t: Dictionary) -> float:
	return clampf(1.34 - 0.44 * t.food / STORAGE[t.type] - 0.14 * t.trade, 0.82, 1.34) + t.get("scare", 0.0)

func settlement_strength(t: Dictionary) -> float:
	return lerpf(0.48, 1.10, smoothstep(0.0, STORAGE[t.type] * 0.55, t.food))

static func army_strength(a: Dictionary) -> float:
	return lerpf(0.40, 1.12, smoothstep(0.0, 65.0, a.get("supply", 84.0))) * Morale.strength(a)

func battle_strength(b: Dictionary, attack: bool) -> float:
	var w := world()
	var ids: Array = b.armies if attack else b.defenders
	var force := 0.0
	var strength := 0.0
	for id in ids:
		var a := w.army(id)
		force += a.men
		strength += a.men * army_strength(a)
	if not attack and b.sid >= 0:
		force += b.garrison0
		strength += b.garrison0 * settlement_strength(w.s.setts[b.sid])
	return strength / force if force > 0.0 else 1.0

## What has happened to this load, in order. Anyone who meets the wagons can hear it.
func tell(c: Dictionary, what: String) -> void: c.get_or_add("story", []).append({"h": world().s.hour, "text": what})

func convoy(id: int) -> Dictionary:
	for c in world().s.caravans:
		if c.id == id: return c
	return {}

func destination(c: Dictionary) -> String:
	if c.kind == "army":
		var a := world().army(c.host)
		if not a.is_empty(): return "%s at %s" % [a.name, world().s.setts[c.dest].name]
	return world().s.setts[c.dest].name

func route(source: int, dest: int, nat: int, avoid_posts := true) -> Array:
	var w := world()
	var visited := {source: -1}
	var pending := [source]
	while not pending.is_empty():
		var current: int = pending.pop_front()
		if current == dest:
			var path := [dest]
			while current != source:
				current = visited[current]
				path.push_front(current)
			return path
		for next in w.links[current] + Country.trails(w, current):
			if visited.has(next) or Country.shut(w, current, next) or Country.held(w, current, next, nat) or (next != dest and w.at_war(w.s.setts[next].owner, nat)): continue # a truce opens their roads too
			if avoid_posts and not _edge_post(current, next, nat, false).is_empty(): continue
			visited[next] = current
			pending.append(next)
	return []

func _send(source: Dictionary, dest: int, kind: String, path: Array, host := -1) -> Dictionary:
	var w := world()
	var amount: float = CARGO[kind]
	if path.size() < 2 or source.food < amount + 24.0: return {}
	if kind == "trade" and Folk.drivers(w, source.id).is_empty(): return {} # nobody left who knows the horses
	source.food -= amount
	var c := {"id": w._id(), "nation": source.owner, "source": source.id, "dest": dest, "kind": kind, "host": host,
		"food": amount, "path": path, "leg": 0, "progress": 0.0, "pos": source.pos, "wait": 0.0,
		"escort": 0.0, "pledged": false, "story": []}
	tell(c, "%s sends %d food from %s to %s." % [w.nation(c.nation).name, amount, source.name, destination(c)])
	w.s.caravans.append(c)
	Folk.hire(w, c)
	if kind != "trade":
		w.log_event("convoy", "A %s supply train leaves %s for %s." % [w.nation(c.nation).adj, source.name, destination(c)], {"to": c.nation, "sid": dest})
	return c

## The relief of a besieged place, whoever asks for it: a plea to an officer, a vote, or the Steward's own seal. `only` names the store it must come from.
func relief_plan(dest: int, nat: int, only := -1) -> Dictionary:
	var w := world()
	var t: Dictionary = w.s.setts[dest]
	if t.owner != nat or (w.besiegers(dest).is_empty() and not w.staged(w.battle(t.battle))): return {}
	if w.s.caravans.any(func(c): return c.dest == dest and c.nation == nat and c.kind == "relief"): return {}
	var blockaded := {}
	for a in w.s.armies:
		if a.state == "siege": blockaded[a.target] = true
	return shipment_plan(dest, nat, "relief", blockaded, only)

func shipment_plan(dest: int, nat: int, kind: String, blockaded: Dictionary, only := -1) -> Dictionary:
	var w := world()
	var sources: Array = w.s.setts.filter(func(t):
		return t.owner == nat and t.id != dest and (only < 0 or t.id == only) and t.food >= CARGO[kind] + 24.0 + (Chamber.held(w, t.id) if only < 0 else 0.0) and t.battle < 0 and not blockaded.has(t.id))
	var target: Vector2 = w.s.setts[dest].pos
	sources.sort_custom(func(a, b): return a.pos.distance_squared_to(target) < b.pos.distance_squared_to(target))
	# Prefer a secure route. A threatened crossing can still be attempted and escorted.
	for secure in [true, false]:
		for source in sources:
			var path := route(source.id, dest, nat, secure)
			if not path.is_empty(): return {"source": source, "path": path}
	return Country.hop(w, dest, nat, sources) # no road is left: over the hills, then

func _trade(source: Dictionary, blockaded: Dictionary) -> void:
	var w := world()
	var buyers: Array = w.s.setts.filter(func(t):
		return t.owner == source.owner and t.type > 0 and t.food < STORAGE[t.type] * 0.73 and t.battle < 0 and not blockaded.has(t.id) and not w.s.caravans.any(func(c): return c.dest == t.id and c.kind == "trade"))
	buyers.sort_custom(func(a, b): return a.pos.distance_squared_to(source.pos) * (0.45 + a.food / STORAGE[a.type]) < b.pos.distance_squared_to(source.pos) * (0.45 + b.food / STORAGE[b.type]))
	for buyer in buyers:
		var path := route(source.id, buyer.id, source.owner)
		if not path.is_empty():
			_send(source, buyer.id, "trade", path)
			return

func tick(blockaded: Dictionary) -> void:
	var w := world()
	_recapture()
	for p in w.s.posts:
		if p.owner >= 0 and p.until <= w.s.hour: p.owner = -1
		if p.get("next_patrol", 0.0) > w.s.hour: continue
		p["next_patrol"] = w.s.hour + 5.0
		if p.get("protected_until", 0.0) > w.s.hour: continue
		for a in w.s.armies:
			if a.state != "march" or a.supply < 40.0 or a.path.is_empty(): continue
			if edge_key(a.loc, a.path[0]) != edge_key(p.a, p.b) or a.pos.distance_squared_to(p.pos) > (110.0 * w.pace()) ** 2: continue
			if p.owner == a.nation and p.until > w.s.hour + 20.0: break
			p.owner = a.nation
			p.until = w.s.hour + 52.0
			break
	for t in w.s.setts:
		var fighting := blockaded.has(t.id) or w.staged(w.battle(t.battle))
		var food: float = (-1.15 - 0.28 * t.type) / w.thrift() * LastLoaf.eats(t) * (1.0 - 0.15 * Guilds.gift(w, t, "bakers")) if fighting else PRODUCTION[t.type] * (Country.HARVEST[Country.season(w)] if t.type < 2 else 1.0) + (0.12 if t.type == 0 and weather() == 1 else 0.0)
		t.food = clampf(t.food + food, 0.0, STORAGE[t.type])
		if t.has("scare"): t.scare = maxf(t.scare - 0.0007, 0.0) # and in a week or so they forget
		t.trade = maxf(t.trade - (0.025 if fighting else 0.008) * t.get("toll", 1.0), 0.0) # a promise kept or broken there changes how fast merchants forget it
		if not fighting and t.type == 0 and t.shipment <= w.s.hour and t.food >= 86.0 + Chamber.held(w, t.id):
			t.shipment = w.s.hour + 30.0
			_trade(t, blockaded)
		if fighting and t.food <= STORAGE[t.type] * 0.64:
			_try_resupply(t.id, t.owner, "relief", blockaded)
	for a in w.s.armies:
		var local: Dictionary = w.s.setts[a.loc]
		if a.state in ["idle", "muster"] and local.owner == a.nation and not blockaded.has(local.id):
			var refill := minf(100.0 - a.supply, minf(local.food * 0.034, 2.7))
			a.supply += refill
			local.food -= refill * 0.26
		else:
			var use := 0.19 if w.camped(a) else 0.38 if a.state in ["march", "retreat"] else 1.05
			a.supply = maxf(a.supply - use / w.thrift() * Strike.felt(w, a, "wagons", 1.12, 1.0) * MarketDay.eats(w, a) * Relics.eats(w, a) * FourBanners.eats(w, a), 0.0)
			if a.state == "siege" or (a.state == "fight" and a.order == "attack" and a.target >= 0 and w.staged(w.battle(w.s.setts[a.target].battle))):
				if a.supply < 57.0: _try_resupply(a.target, a.nation, "army", blockaded, a.id)
				if a.state == "siege" and a.supply <= 0.0: a.men = maxf(a.men * 0.989, 60.0)

## Soldiers who meet stolen wagons on the road take them back.
func _recapture() -> void:
	var w := world()
	for c in w.s.caravans.duplicate():
		if c.kind != "prize": continue
		for a in w.s.armies:
			if not w.marching(a) or a.state == "retreat" or not w.at_war(a.nation, c.nation) or a.pos.distance_squared_to(c.pos) > (95.0 * w.pace()) ** 2: continue
			if w.s.armies.any(func(o): return o.nation == c.nation and o.state != "fight" and o.men > a.men * 0.6 and o.pos.distance_squared_to(c.pos) < (120.0 * w.pace()) ** 2): continue
			seize(c, a.nation, "the %s" % a.name)
			break

func _try_resupply(dest: int, nat: int, kind: String, blockaded: Dictionary, host := -1) -> void:
	var w := world()
	var key := Vector3i(dest, nat, host)
	if w.s.convoy_checks.get(key, -1.0) > w.s.hour: return
	if w.s.caravans.any(func(c): return c.kind == kind and c.dest == dest and c.nation == nat and c.host == host): return
	w.s.convoy_checks[key] = w.s.hour + 23.0
	var plan := shipment_plan(dest, nat, kind, blockaded)
	if not plan.is_empty(): _send(plan.source, dest, kind, plan.path, host)

## Who stands in the way: {why, by, host}. Empty when the road is clear.
func _risk(c: Dictionary, a: int, b: int) -> Dictionary:
	var w := world()
	var post := _edge_post(a, b, c.nation, false)
	if not post.is_empty(): return {"why": "enemy road watch", "by": post.owner, "host": -1}
	if c.progress < 0.79 or b != c.dest or c.kind == "army": return {}
	var hosts := w.besiegers(b)
	var quiet: Dictionary = w.s.setts[b].get("hidden", {})
	if quiet.get("by", -1) == c.nation and quiet.uses > 0: # by night, over a path only friends know
		if not c.has("hidden"):
			c["hidden"] = true
			quiet.uses -= 1
			if quiet.uses == 0: w.log_event("path_lost", "Too many have used the hidden way into %s. The besiegers have found it." % w.s.setts[b].name, {"sid": b})
		return {}
	if not hosts.is_empty(): return {"why": "siege blockade", "by": hosts[0].nation, "host": hosts[0].id}
	var battle := w.battle(w.s.setts[b].battle)
	if w.staged(battle): return {"why": "siege blockade", "by": battle.atk, "host": battle.armies[0] if not battle.armies.is_empty() else -1}
	return {}

func move(dt: float, escort_position: Vector2) -> void:
	var w := world()
	var pace := road_factor(true)
	for c in w.s.caravans.duplicate():
		if c.has("held"): continue # a wheel off, by the side of the road
		var source: int = c.path[c.leg]
		var next: int = c.path[c.leg + 1]
		var target: Dictionary = w.s.setts[next]
		if c.kind == "prize" and w.at_war(w.s.setts[c.dest].owner, c.nation): # the place they were making for has fallen
			seize(c, c.nation, "")
			continue
		var host := w.army(c.host) if c.kind == "army" else {}
		if (c.kind == "army" and (host.is_empty() or host.target != c.dest or not host.state in ["siege", "fight"] or w.s.setts[c.dest].owner == c.nation)):
			Folk.arrived(w, c)
			w.s.caravans.erase(c)
			continue
		if c.kind != "prize": # captors slip past hostile towns by night, honest carters cannot
			var shut := -1
			if w.at_war(w.s.setts[source].owner, c.nation): shut = source
			elif w.at_war(target.owner, c.nation) and (c.kind != "army" or next != c.dest): shut = next
			if shut >= 0:
				seize(c, w.s.setts[shut].owner, "the garrison of %s" % w.s.setts[shut].name)
				continue
		var with_player: bool = c.nation == w.s.player_nation and c.pledged and escort_position.distance_squared_to(c.pos) < 58.0 ** 2
		var old_escort: float = c.escort
		c.escort = clampf(c.escort + dt * (1.0 if with_player else -0.18), 0.0, 5.0)
		if with_player: c["escorted"] = c.get("escorted", 0.0) + dt
		var risk := _risk(c, source, next)
		var watched := not _edge_post(source, next, c.nation, true).is_empty()
		var army_escort: bool = risk.get("why", "") == "siege blockade" and w.s.armies.any(func(a):
			return a.nation == c.nation and a.state in ["march", "fight"] and a.pos.distance_squared_to(c.pos) < (105.0 * w.pace()) ** 2)
		var protected: bool = with_player or old_escort >= 2.0 or watched or army_escort
		if not risk.is_empty() and c.progress >= 0.43 and not protected:
			c.wait += dt
			if c.wait >= 8.0:
				var captor := w.army(risk.host)
				if captor.is_empty(): seize(c, risk.by, "an " + risk.why)
				else: _feed(c, captor)
			continue
		if not risk.is_empty() and protected and c.progress >= 0.43: c["passed_risk"] = true
		c.wait = 0.0
		var a: Vector2 = w.s.setts[source].pos
		var b: Vector2 = host.pos if c.kind == "army" and next == c.dest else target.pos
		if c.progress > 0.35 and c.progress < 0.65 and Country.shut(w, source, next): continue # they wait for the water to go down
		c.progress += (53.65 * w.pace()) * pace * dt / maxf(a.distance_to(b) * Country.toll(w, source, next, true), 1.0)
		var along := minf(c.progress, 1.0)
		c.pos = c.pos.move_toward(w.road_position(source, next, along) + (b - target.pos) * smoothstep(0.78, 1.0, along), 53.65 * w.pace() * dt * 2.6)
		if c.progress < 1.0: continue
		Country.tread(w, source, next, 0.05)
		c.leg += 1
		c.progress = 0.0
		if c.leg == c.path.size() - 1: _deliver(c, host)

func _deliver(c: Dictionary, host: Dictionary) -> void:
	var w := world()
	w.s.caravans.erase(c)
	Folk.arrived(w, c)
	Chamber.landed(w, c, true)
	if c.kind == "army":
		host.supply = minf(host.supply + c.food, 100.0)
	else:
		var t: Dictionary = w.s.setts[c.dest]
		t.food = minf(t.food + c.food, STORAGE[t.type])
		t.trade = minf(t.trade + (0.45 if c.kind == "trade" else 0.18), 1.0)
	var helped: bool = c.get("escorted", 0.0) >= 2.0 or (c.get("escorted", 0.0) >= 0.5 and c.get("passed_risk", false))
	if c.kind == "prize" and not helped:
		w.log_event("prize", "%d captured food is unloaded at %s." % [c.food, destination(c)], {"to": c.nation, "sid": c.dest})
	elif c.kind != "trade" or helped:
		w.log_event("delivery", "%s reached %s with %d food%s.%s" % [w.s.setts[c.source].name + " convoy", destination(c), c.food, " under your escort" if helped else "", Relief.came(w, c, helped)],
			{"to": c.nation, "escorted": helped, "sid": c.dest, "kind": c.kind})

## Another realm takes the wagons and drives them to its own nearest storehouse. It is the same load on the same road: nothing
## is made or lost, and it can be taken back. Only when no storehouse is in reach do the captors burn it.
func seize(c: Dictionary, by: int, who: String) -> void:
	var w := world()
	var from: int = c.path[c.leg]
	var to: int = c.path[c.leg + 1]
	var best := _haul(from, to, c.progress, by)
	var loser: int = c.nation
	var bound := destination(c)
	Chamber.landed(w, c, false)
	if loser != by:
		Folk.lost(w, c, by, who)
		for sid in [c.source, c.dest]: w.s.setts[sid]["scare"] = minf(w.s.setts[sid].get("scare", 0.0) + 0.14, 0.35) # nobody drives a robbed road at the old price
	if best.is_empty():
		w.s.caravans.erase(c)
		if loser != by: w.log_event("convoy_lost", "The convoy for %s was burned by %s." % [bound, who], {"to": loser, "by": by, "sid": c.dest})
		return
	c.nation = by
	c.kind = "prize"
	c.host = -1
	c.dest = best.path.back()
	c.path = best.path
	c.leg = 0
	c.progress = best.progress
	c.wait = 0.0
	c.escort = 0.0
	c.pledged = false
	for k in ["escorted", "passed_risk"]: c.erase(k)
	if loser == by:
		tell(c, "The road ahead is lost, so it turns for %s." % w.s.setts[c.dest].name)
		return
	tell(c, "Taken from %s by %s, near %s. Now bound for %s." % [w.nation(loser).name, who, w.nearest_sett(c.pos).name, w.s.setts[c.dest].name])
	w.log_event("convoy_lost", "The convoy for %s was seized by %s. Its %d food goes to %s under a %s banner." % [bound, who, c.food, w.s.setts[c.dest].name, w.nation(by).adj],
		{"to": loser, "by": by, "sid": c.dest, "convoy": c.id})

## The shortest way by road from where the wagons stand to a place this realm holds: {path, progress}.
func _haul(from: int, to: int, along: float, nat: int) -> Dictionary:
	var w := world()
	var leg: float = w.s.setts[from].pos.distance_to(w.s.setts[to].pos)
	var cost := {to: leg * (1.0 - along), from: leg * along}
	var back := {}
	var open := [from, to]
	while not open.is_empty():
		var at: int = open[0]
		for q in open: if cost[q] < cost[at]: at = q
		open.erase(at)
		if cost[at] > w.far(HAUL): return {}
		if w.s.setts[at].owner == nat and w.s.setts[at].battle < 0 and w.besiegers(at).is_empty():
			var path := [at]
			while back.has(path[0]): path.push_front(back[path[0]])
			path.push_front(from if path[0] == to else to)
			return {"path": path, "progress": along if path[0] == from else 1.0 - along}
		for next in w.links[at]:
			var d: float = cost[at] + w.s.setts[at].pos.distance_to(w.s.setts[next].pos)
			if d >= cost.get(next, INF): continue
			cost[next] = d
			back[next] = at
			if not next in open: open.append(next)
	return {}

## Besiegers eat what they catch on its way to the town.
func _feed(c: Dictionary, a: Dictionary) -> void:
	var w := world()
	w.s.caravans.erase(c)
	Chamber.landed(w, c, false)
	Folk.lost(w, c, a.nation, "the " + a.name)
	a.supply = minf(a.supply + c.food, 100.0)
	w.log_event("convoy_lost", "The convoy for %s ran into the siege. Its %d food feeds the %s %s instead." % [destination(c), c.food, w.nation(a.nation).adj, a.name], {"to": c.nation, "by": a.nation, "sid": c.dest})

## The player's band, or a test, falls on the wagons.
func raid(c: Dictionary, nat: int) -> bool:
	if not world().at_war(c.nation, nat) or not c in world().s.caravans: return false
	seize(c, nat, "raiders")
	return true
