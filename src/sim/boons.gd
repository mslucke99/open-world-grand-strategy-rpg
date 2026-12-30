class_name Boons extends RefCounted
## What a nation's holdings are worth. Always recomputed from the map, never adjusted in place,
## so losing a county cleanly removes everything it gave.
const ALLY_SHARE := 0.35

static func compute(w: World, nat: int) -> Dictionary:
	var out := {"mods": {}, "list": [], "abilities": {}, "arrows": {"broad": "always"}, "troops": {}, "themes": {}, "wards": {}}
	var world_themes := {}
	for t in w.s.setts:
		var wt := World.weight(t)
		world_themes[t.theme] = world_themes.get(t.theme, 0) + wt
		if t.owner != nat or t.get("silent", 0.0) > w.s.hour: continue
		out.themes[t.theme] = out.themes.get(t.theme, 0) + wt
		_add(out, "settlement", t.id, t.name, site_mods(t), Sleep.gift(w, t.county), t.theme)
		match int(t.site):
			0: out.abilities[DB.ability_of(t.theme, DB.SITE_ABILITY)] = t.name
			1:
				for a in DB.ARROWS:
					if DB.ARROWS[a].get("theme", "") == t.theme: out.arrows[a] = t.name
			2:
				out.troops["t_" + t.theme] = out.troops.get("t_" + t.theme, 0) + wt
				if t.type > 0: out.troops["c_" + t.theme] = out.troops.get("c_" + t.theme, 0) + 1 # towns keep stables
	for p in w.s.provinces:
		var arch: Dictionary = DB.PROVINCES[p.arch]
		var held := {}
		for cid in p.counties:
			if w.county_control(cid, nat) > 0: held[w.s.counties[cid].theme] = cid
		for th in held:
			var c: Dictionary = w.s.counties[held[th]]
			var d: Array = DB.DOCTRINES[th][c.doctrine]
			var whole: bool = w.county_control(c.id, nat) == 2
			var k := (1.25 if whole else 1.0) * Sleep.gift(w, c.id)
			if whole: out.troops["c_" + th] = out.troops.get("c_" + th, 0) + 1 # a county held whole raises its riders
			var note := ""
			if held.has(DB.OPPOSED.get(th, "")):
				k *= 0.6
				note = " (weakened: feuds with %s)" % w.s.counties[held[DB.OPPOSED[th]]].name
			_add(out, "county", c.id, "%s: %s%s" % [c.name, d[0], note], d[1], k, th)
			out.abilities[DB.ability_of(th, DB.COUNTY_ABILITY)] = c.name
		if held.size() == 3: _add(out, "province", p.id, "%s: %s" % [p.name, arch.relic], arch.mods, 1.0, arch.a)
		elif held.has(arch.a) and held.has(arch.b):
			var part := {}
			for k in arch.mods:
				if not String(k).begins_with("f_"): part[k] = arch.mods[k]
			_add(out, "accord", p.id, "%s: Accord of %s and %s" % [p.name, DB.SKILL_NAMES[arch.a], DB.SKILL_NAMES[arch.b]], part, 0.5, arch.a)
	for th in DB.SKILLS: out.wards[th] = float(out.themes.get(th, 0)) / maxf(world_themes.get(th, 1), 1.0)
	return out

static func site_mods(t: Dictionary) -> Dictionary:
	var out := {}
	DB.add_mods(out, DB.SITES[t.theme][t.site][1], DB.SIZE_MULT[t.type] * (0.4 if t.has("r") else 0.8)) # a large island has twice the places
	if out.has("retinue"): out.retinue = 0.5 if t.has("r") else 1.0
	return out

static func _add(out: Dictionary, tier: String, id: int, text: String, mods: Dictionary, k: float, theme: String) -> void:
	DB.add_mods(out.mods, mods, k)
	out.list.append({"tier": tier, "id": id, "name": text, "mods": mods, "k": k, "theme": theme})

## How much a hero with these skill levels would gain from a set of mods. Drives every "good for your build" hint.
static func fit(mods: Dictionary, skills: Dictionary) -> float:
	var total := 1.0
	for k in skills: total += maxf(skills[k] - 6.0, 0.0)
	var v := 0.0
	for m in mods:
		var th := ""
		if m.begins_with("dmg_") and m != "dmg_all": th = m.substr(4)
		elif m in ["block", "armor"]: th = "bulwark"
		elif m in ["heal"]: th = "faith"
		elif m in ["stealth"]: th = "shadow"
		elif m.begins_with("retinue") or m == "influence": th = "command"
		if th != "" and skills.has(th): v += maxf(skills[th] - 6.0, 0.0) / total * (mods[m] * 4.0 if absf(mods[m]) < 1.0 else 0.6)
		elif m.begins_with("f_"): v += 0.25 * _flag_fit(m, skills, total)
		else: v += 0.05
	return v

const FLAG_THEMES := {"f_shatter": ["frost", "great"], "f_ignite_arrows": ["archery", "fire"], "f_ignite_blade": ["blade", "fire"], "f_chain4": ["blade", "storm", "great"],
	"f_block_nova": ["bulwark", "faith"], "f_block_heal": ["bulwark"], "f_first_strike": ["shadow", "archery"], "f_rage": ["great", "blade"], "f_superconduct": ["frost", "storm"],
	"f_burn_explode": ["fire"], "f_kill_stealth": ["shadow"], "f_execute": ["great", "blade"], "f_thorns": ["bulwark"], "f_frost_armor": ["frost", "bulwark"], "f_conduct": ["storm"],
	"f_poison": ["shadow"], "f_last_stand": ["bulwark", "command"]}

static func _flag_fit(f: String, skills: Dictionary, total: float) -> float:
	var v := 0.0
	for th in FLAG_THEMES.get(f, []): v += maxf(skills.get(th, 5) - 6.0, 0.0) / total
	return v * 3.0

## Value to a build of taking (or losing) one settlement: its site, plus any doctrine or relic that would flip with it.
static func swing(w: World, sid: int, nat: int, skills: Dictionary) -> Dictionary:
	var t: Dictionary = w.s.setts[sid]
	var real: int = t.owner
	var held := real == nat
	var before := _tier_mods(w, t, nat)
	t.owner = nat if not held else (nat + 1) % w.s.nations.size()
	var after := _tier_mods(w, t, nat)
	t.owner = real
	var hi := before if held else after
	var lo := after if held else before
	var v := fit(site_mods(t), skills)
	var notes: Array[String] = []
	for k in hi:
		if not lo.has(k):
			v += fit(hi[k], skills)
			notes.append(k)
	return {"value": v, "notes": notes}

static func _tier_mods(w: World, t: Dictionary, nat: int) -> Dictionary:
	var out := {}
	var c: Dictionary = w.s.counties[t.county]
	if w.county_control(c.id, nat) > 0:
		var d: Array = DB.DOCTRINES[c.theme][c.doctrine]
		out[d[0]] = d[1]
	if w.province_control(t.province, nat) == 3:
		var arch: Dictionary = DB.PROVINCES[w.s.provinces[t.province].arch]
		out[arch.relic] = arch.mods
	return out
