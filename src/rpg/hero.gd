class_name Hero extends RefCounted
## The player character. `h` is plain data (saved); `stats` is always derived from it plus the map.
signal changed
signal skill_up(skill: String, level: int)
signal minor_skill_up(skill: String, rank: int)
signal level_up(level: int)
const MINOR_SKILLS := {"trailcraft": "Trailcraft", "foraging": "Foraging", "camping": "Camping"}
const MAX_MINOR_RANK := 5
var h := {}
var stats := {}
var known := {}      # ability id -> where it comes from
var arrows := {}
var frugal := false
var lent := {}       # attribute points that are not yours: see Relics.gifts
var hp := 100.0
var mp := 50.0
var sp := 80.0

static func create(bg: String, nm: String, rng: RandomNumberGenerator) -> Hero:
	var x := Hero.new()
	var b: Dictionary = DB.BACKGROUNDS[bg]
	var skills := {}
	for k in DB.SKILLS: skills[k] = {"lvl": 5, "xp": 0.0}
	for k in b.skills: skills[k].lvl = maxi(b.skills[k], 5)
	var attrs := {}
	for a in DB.ATTRS: attrs[a] = 3 + b.attrs.get(a, 0)
	x.h = {"name": nm, "bg": bg, "attrs": attrs, "attr_points": 0, "level": 1, "xp": 0.0, "skills": skills, "perks": [], "gear": {}, "bag": [], "gold": 120, "influence": 25.0,
		"hotbar": ["", "", "", "", "", ""], "potions": {"health": 3, "mana": 2}, "arrow": "broad", "retinue": [], "contracts": [], "blessings": {}, "kills": 0, "battles": 0, "last_stand": -999.0}
	for g in b.gear:
		var theme: String = {"tome": "fire", "shield": "bulwark"}.get(g, DB.BASES[g].skill)
		var it := DB.make_item(rng, theme, 0, g, 0)
		x.h.gear[it.slot] = it
	if not x.h.gear.has("bow"): x.h.gear["bow"] = DB.make_item(rng, "archery", 0, "bow", 0) # anyone can carry one
	x.h.gear["armor"] = DB.make_item(rng, "fire" if g_is_mage(b) else "blade", 0, "robe" if g_is_mage(b) else "light", 0)
	x.migrate()
	return x

## How far your name goes before you, 0 to 1: what the enemy has heard of you.
func renown() -> float: return clampf(h.kills / 500.0 + h.battles / 40.0 + h.level / 80.0, 0.0, 1.0)

## Fills in anything a character saved by an older version lacks.
func migrate() -> void:
	var minor: Dictionary = h.get_or_add("minor_skills", {})
	for k in MINOR_SKILLS:
		minor.get_or_add(k, {"rank": 1, "xp": 0})
	h.get_or_add("herbs", 0)
	h.get_or_add("harvested", {})
	h.get_or_add("last_camp_practice", -6.0)
	for it in h.bag + h.gear.values():
		if it and not it.has("uid"): it["uid"] = randi()
	if not h.has("loadouts"):
		h["loadouts"] = [{}, {}, {}]
		h["loadout"] = 0
		h["seen"] = {}
		for id in h.hotbar: h.seen[id] = true

func minor_rank(skill: String) -> int:
	return h.minor_skills[skill].rank

func minor_need(skill: String) -> int:
	return 20 + 14 * (minor_rank(skill) - 1)

func practice(skill: String, xp: int) -> void:
	var progress: Dictionary = h.minor_skills[skill]
	if progress.rank >= MAX_MINOR_RANK: return
	progress.xp += xp
	while progress.rank < MAX_MINOR_RANK and progress.xp >= minor_need(skill):
		progress.xp -= minor_need(skill)
		progress.rank += 1
		minor_skill_up.emit(skill, progress.rank)
	if progress.rank == MAX_MINOR_RANK: progress.xp = 0

func terrain_speed(biome: Land.Biome) -> float:
	var base: float = Land.BIOME_SPEED[biome]
	if biome == Land.Biome.WATER: return base
	return lerpf(base, 1.0, (minor_rank("trailcraft") - 1) * 0.125)

func forage_yield() -> int:
	return 1 + (minor_rank("foraging") - 1) / 2

func harvest(id: int, hour: float) -> bool:
	if hour < h.harvested.get(id, 0.0): return false
	h.harvested[id] = hour + 48.0
	h.herbs += forage_yield()
	practice("foraging", 10)
	return true

func camp_recovery(use_herb: bool) -> float:
	return 0.25 + 0.05 * (minor_rank("camping") - 1) + (0.25 if use_herb else 0.0)

# ---------------------------------------------------------------- loadouts
## A loadout remembers which items are worn, the ability bar, the arrows and whether the bow is out.
func store_loadout(bow: bool) -> void:
	var g := {}
	for s in h.gear:
		if h.gear[s]: g[s] = h.gear[s].uid
	h.loadouts[h.loadout] = {"gear": g, "hotbar": h.hotbar.duplicate(), "arrow": h.arrow, "bow": bow, "lost": h.get("lost", {}).duplicate(), "name": h.loadouts[h.loadout].get("name", "")}

func use_loadout(i: int, bow: bool, world: World) -> bool: # returns whether the bow should be out
	store_loadout(bow)
	var nm: String = h.loadouts[i].get("name", "")
	h.loadout = i
	if not h.loadouts[i].has("gear"): # an empty one starts as a copy to change
		store_loadout(bow)
		h.loadouts[i].name = nm
		return bow
	var l: Dictionary = h.loadouts[i]
	for s in h.gear.keys():
		if h.gear[s]: h.bag.append(h.gear[s])
	h.gear = {}
	for s in l.gear:
		for it in h.bag:
			if it.uid == l.gear[s]:
				h.gear[s] = it
				h.bag.erase(it)
				break
	h.hotbar = l.hotbar.duplicate()
	h["lost"] = l.lost.duplicate()
	h.arrow = l.arrow
	refresh(world)
	return l.bow and h.gear.get("bow") != null

func unequip(slot: String) -> void:
	if h.gear.get(slot):
		h.bag.append(h.gear[slot])
		h.gear.erase(slot)

func in_loadout(it: Dictionary) -> bool:
	return h.loadouts.any(func(l): return it.uid in l.get("gear", {}).values())

func loadout_name(i: int) -> String:
	var l: Dictionary = h.loadouts[i]
	return l.name if l.get("name", "") != "" else ["First", "Second", "Third"][i]

func nation_flaw(t: Dictionary) -> String: return t.fort.flaw if G.nation() in t.fort.known else "" # what your side knows of its walls

func followers() -> int: # hired blades on a short contract do not count against the retinue
	return h.retinue.filter(func(r): return not r.has("until")).size()

static func g_is_mage(b: Dictionary) -> bool: return String(b.gear[0]).begins_with("staff") and not b.gear.has("shield")

func lvl(skill: String) -> int: return h.skills[skill].lvl
func levels() -> Dictionary:
	var o := {}
	for k in h.skills: o[k] = h.skills[k].lvl
	return o
func st(k: String) -> float: return stats.get(k, 0.0)
func flag(k: String) -> bool: return stats.has(k)

func refresh(world: World) -> void:
	var m := {}
	for id in h.perks: DB.add_mods(m, Perks.get_perk(id)[1])
	for slot in h.gear:
		if h.gear[slot]: DB.add_mods(m, h.gear[slot].mods)
	DB.add_mods(m, h.blessings)
	DB.add_mods(m, Hamlets.mods(world))
	DB.add_mods(m, Eleven.mods(world))
	DB.add_mods(m, Quarters.mods(world))
	DB.add_mods(m, Crafts.mods(self))
	var b := world.boons(world.s.player_nation)
	if world.s.get("warrant", 70.0) <= 0.0 or world.s.has("hushed"): b = {"mods": {}, "abilities": {}, "arrows": {"broad": "always"}} # an outlaw draws on nothing but the places that love them
	DB.add_mods(m, Shore.mods(h))
	if world.far_world and Shore.here(world): # home is a long way off. A live ember of its hearths brings it nearer
		DB.add_mods(m, world.far_world.boons(world.far_world.s.player_nation).mods, world.diff().boon * (0.5 if h.get("embers", 0.0) > world.s.hour else 0.2))
	if h.get("keen", 0.0) > world.s.hour: for k in ["dmg_blade", "dmg_great", "dmg_bulwark"]: m[k] = m.get(k, 0.0) + 0.05
	DB.add_mods(m, b.mods, (0.5 if Shore.here(world) else 1.0) * world.diff().boon * (1.5 if world.nation(world.s.player_nation).has("own") else 1.0))
	if h.has("old_pledge") and world.s.hour < h.old_pledge.until: DB.add_mods(m, world.boons(h.old_pledge.nation).mods, world.diff().boon * (h.old_pledge.until - world.s.hour) / 72.0)
	var a: Dictionary = h.attrs.duplicate()
	var kept := Relics.gifts(world, h) # what is on your wrists, and what you read this morning
	DB.add_mods(m, kept.mods)
	for k in kept.attrs: a[k] += kept.attrs[k]
	lent = kept.attrs
	frugal = Relics.on(world, "neck").get("id", 0) == 6
	for k in ["dmg_blade", "dmg_great", "dmg_bulwark"]: m[k] = m.get(k, 0.0) + a.might * 0.02
	for k in ["dmg_archery", "dmg_shadow"]: m[k] = m.get(k, 0.0) + a.agility * 0.02
	for k in DB.MAGIC: m["dmg_" + k] = m.get("dmg_" + k, 0.0) + a.intellect * 0.02
	m["armor"] = m.get("armor", 0.0) + a.might + a.intellect + lvl("bulwark") * 0.5 # muscle or warding, either turns a blade
	m["mp_regen"] = m.get("mp_regen", 0.0) + a.intellect * 0.1
	m["crit"] = m.get("crit", 0.0) + 0.05 + a.agility * 0.004
	m["retinue_dmg"] = m.get("retinue_dmg", 0.0) + a.presence * 0.03 + lvl("command") * 0.008
	m["influence"] = m.get("influence", 0.0) + a.presence * 0.03
	m["price"] = clampf(m.get("price", 0.0) + a.presence * 0.006, 0.0, 0.35)
	m["max_hp"] = (90.0 + h.level * 6.0 + a.vigor * 8.0 + m.get("hp", 0.0)) * (1.0 + m.get("hp_pct", 0.0))
	m["max_mp"] = 45.0 + h.level * 2.0 + a.intellect * 4.0 + m.get("mp", 0.0)
	m["max_sp"] = 80.0 + a.vigor * 3.0 + m.get("sp", 0.0)
	m["cdr"] = clampf(m.get("cdr", 0.0), 0.0, 0.5)
	m["cost"] = clampf(m.get("cost", 0.0), 0.0, 0.5)
	stats = m
	known.clear()
	for id in DB.ABILITIES:
		var ab: Dictionary = DB.ABILITIES[id]
		if ab.i < 2:
			if lvl(ab.skill) >= DB.ABILITY_LEVELS[ab.i]: known[id] = "skill"
		elif ab.i == DB.OLD_ART:
			if TenNights.learned(h).keys().any(func(k): return TenNights.skill(k) == ab.skill): known[id] = "night"
		elif b.abilities.has(id) and lvl(ab.skill) >= 12: known[id] = b.abilities[id]
	arrows = b.arrows
	if not arrows.has(h.arrow): h.arrow = "broad"
	for i in 6: # drop abilities whose land was lost; fill free slots with new ones
		if h.hotbar[i] != "" and not known.has(h.hotbar[i]):
			h["lost"] = h.get("lost", {})
			h.lost[h.hotbar[i]] = i
			h.hotbar[i] = ""
	for id in known:
		if id in h.hotbar:
			h.seen[id] = true
			continue
		var want: int = h.get("lost", {}).get(id, -1)
		if want < 0 and h.seen.has(id): continue # the player took it off the bar on purpose
		h.seen[id] = true
		if want < 0 or h.hotbar[want] != "": want = h.hotbar.find("")
		if want >= 0: h.hotbar[want] = id
		if h.has("lost"): h.lost.erase(id)
	hp = minf(hp, m.max_hp)
	mp = minf(mp, m.max_mp)
	sp = minf(sp, m.max_sp)
	changed.emit()

func power(skill: String) -> float: # multiplier from skill level and stats, before difficulty
	return (1.0 + lvl(skill) * 0.012) * (1.0 + st("dmg_" + skill) + st("dmg_all"))

func weapon(slot := "weapon") -> Dictionary:
	var w: Variant = h.gear.get(slot)
	if w: return w
	return {"base": "sword", "skill": "blade", "dmg": 8.0, "mods": {}, "name": "Fists", "slot": "weapon", "none": true}

func base_damage(skill: String) -> float:
	var w := weapon("bow" if skill == "archery" else "weapon")
	if w.skill == skill and not w.has("none"): return w.dmg
	return 12.0 + lvl(skill) * 0.3

func need(l: int) -> float: return 10.0 + l * 2.0 + l * l * 0.12
func need_level() -> float: return 60.0 + h.level * 30.0

func gain(skill: String, xp: float, world: World) -> void:
	if skill == "" or not h.skills.has(skill): return
	var k: Dictionary = h.skills[skill]
	if k.lvl >= 100: return
	k.xp += xp * (1.0 + st("xp")) * world.diff().xp
	while k.xp >= need(k.lvl) and k.lvl < 100:
		k.xp -= need(k.lvl)
		raise(skill, world)

func raise(skill: String, world: World) -> void:
	h.skills[skill].lvl += 1
	gain_level_xp(12.0 + h.skills[skill].lvl * 0.8)
	refresh(world)
	skill_up.emit(skill, h.skills[skill].lvl)

func gain_level_xp(v: float) -> void:
	h.xp += v
	while h.xp >= need_level():
		h.xp -= need_level()
		h.level += 1
		h.attr_points += 2
		level_up.emit(h.level)

func open_perks() -> Array: # tiers reached but not yet chosen: [skill, tier]
	var out := []
	for k in DB.SKILLS:
		for t in 4:
			if lvl(k) >= Perks.LEVELS[t] and not has_tier(k, t): out.append([k, t])
	return out

func has_tier(skill: String, tier: int) -> bool:
	return "%s:%d:0" % [skill, tier] in h.perks or "%s:%d:1" % [skill, tier] in h.perks

func retinue_cap() -> int: return Company.cap(self, 1 + lvl("command") / 15 + int(st("retinue")) + int(h.attrs.presence + lent.get("presence", 0)) / 5)

func equip(it: Dictionary) -> void:
	var old: Variant = h.gear.get(it.slot)
	h.bag.erase(it)
	h.gear[it.slot] = it
	if old: h.bag.append(old)

func two_handed() -> bool: return DB.BASES[weapon().base].get("two", false)
