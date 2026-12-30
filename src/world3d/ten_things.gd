class_name TenThings extends RefCounted
## Ten things came off one ship, and none of them was a weapon. If your realm holds the province that one of them is kept in, somebody has brought it down to the ford for the
## last night, and it does what it was made to do. Each works once. The words are in content/loose.json.
var last: LastNight

func _init(l: LastNight) -> void: last = l
func has(relic: String) -> bool: return not relic in last.rec().get("used", []) and LooseEnds.holds(last.f.world, relic)
func use(relic: String) -> bool: # is it here? Then it is used, and they are told
	if not has(relic): return false
	last.rec().get_or_add("used", []).append(relic)
	G.say(LooseEnds.book().things[relic].on, Color.AQUAMARINE)
	Sfx.play("bell")
	return true

func coming(kind: String) -> bool: # before anything comes over the bank. True: it is not coming after all
	return kind == "host" and use("Horn of the Old Host") or kind == "went" and use("Tempest Edge")
func fewer(kind: String) -> int: return 3 if kind == "deep" and use("Hammer of Broken Winter") else 0
func came(kind: String, foes: Array) -> void:
	if use("The Eclipse Rosary") or "The Eclipse Rosary" in last.rec().get("used", []): G.say(String(LooseEnds.book().things["The Eclipse Rosary"].each).format({"n": Story.spell(foes.size())}), Color.AQUAMARINE)
	if kind == "deep" and use("Superconducting Heart"): for u in foes: u.status["freeze"] = 9.6 # ninety-six, on the clock that they use
	if kind == "deep" and use("Aegis of the First Dawn"): for u in foes:
		u.max_hp *= 0.6
		u.hp = u.max_hp
	if kind in ["deep", "dreams"] and use("Standard of the Unbowed"):
		for i in 3:
			var a: Actor = last.f.spawn("t_bulwark", last.f.player.side, last.f.occasion._p((i - 1.0) * 1.5, -8.2), last.f.foe_power() * 1.3)
			a.post = a.position
			a.title = "Somebody who may say no"
			last.allies.append(a)
func clear() -> void: # it is quiet again
	if not use("Cinderfletch Crown"): return
	last.f.heal(last.f.player, last.f.player.hero.st("max_hp"), false)
	for m in G.hero.h.retinue: m.hp = 1.0
	last.f.sync_retinue()
