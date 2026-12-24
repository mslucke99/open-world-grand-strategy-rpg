class_name Perks extends RefCounted
## At each tier a skill offers two perks and you may take only one.
const LEVELS := [15, 30, 50, 75]
const T := {
	"blade": [[["Quick Wrists", {"aspd": 0.12}], ["Honed Edge", {"dmg_blade": 0.15}]], [["Bloodletter", {"lifesteal": 0.05}], ["Keen Eye", {"crit": 0.08}]],
		[["Executioner's Grace", {"f_execute": 1}], ["Storm-Tempered", {"f_chain4": 1}]], [["Blademaster", {"dmg_blade": 0.35, "aspd": 0.15}], ["Dance of Death", {"f_rage": 1, "move": 0.12}]]],
	"great": [[["Follow Through", {"dmg_great": 0.16}], ["Thick Skin", {"hp": 40}]], [["Relentless", {"sp": 30, "sp_regen": 4}], ["Brutality", {"crit_dmg": 0.35}]],
		[["Icebreaker", {"f_shatter": 1}], ["Headsman", {"f_execute": 1}]], [["Titan", {"dmg_great": 0.35, "hp_pct": 0.15}], ["Berserk", {"f_rage": 1, "aspd": 0.2}]]],
	"archery": [[["Steady Hand", {"dmg_archery": 0.15}], ["Nimble Fingers", {"aspd": 0.12}]], [["Hawkeye", {"crit": 0.10}], ["Skirmisher", {"move": 0.10, "sp_regen": 3}]],
		[["Piercing Shots", {"f_pierce": 1}], ["Twin Nock", {"f_double": 1}]], [["Heartseeker", {"crit_dmg": 0.6, "dmg_archery": 0.2}], ["Flame of the Hunt", {"f_ignite_arrows": 1, "dmg_archery": 0.2}]]],
	"bulwark": [[["Plated", {"armor": 20}], ["Hardy", {"hp": 40}]], [["Braced", {"block": 0.20}], ["Second Wind", {"hp_regen": 2, "sp_regen": 3}]],
		[["Spiked Rim", {"f_thorns": 1}], ["Blessed Guard", {"f_block_heal": 1}]], [["Immovable", {"armor": 60, "hp_pct": 0.15}], ["Undying", {"f_last_stand": 1, "hp_regen": 4}]]],
	"fire": [[["Kindling", {"status": 0.20}], ["Searing Focus", {"dmg_fire": 0.15}]], [["Ember Heart", {"mp": 40, "mp_regen": 1.0}], ["Wide Blaze", {"aoe": 0.25}]],
		[["Combustion", {"f_burn_explode": 1}], ["Echoing Flame", {"f_echo": 1}]], [["Archpyre", {"dmg_fire": 0.4, "cost": 0.15}], ["Living Inferno", {"dmg_fire": 0.2, "status": 0.5, "aoe": 0.2}]]],
	"frost": [[["Biting Cold", {"dmg_frost": 0.15}], ["Numbing", {"status": 0.20}]], [["Ice Veins", {"cdr": 0.12}], ["Rime Plate", {"armor": 25}]],
		[["Frozen Mail", {"f_frost_armor": 1, "armor": 15}], ["Shatterpoint", {"f_shatter": 1}]], [["Archwinter", {"dmg_frost": 0.4, "cdr": 0.1}], ["Absolute Zero", {"f_superconduct": 1, "status": 0.3}]]],
	"storm": [[["Static", {"dmg_storm": 0.15}], ["Quickened", {"cdr": 0.08}]], [["Capacitor", {"mp": 45}], ["Overcharge", {"crit": 0.10}]],
		[["Conductor", {"f_conduct": 1}], ["Thunder Echo", {"f_echo": 1}]], [["Archstorm", {"dmg_storm": 0.4, "crit": 0.08}], ["Eye of the Storm", {"dmg_storm": 0.2, "mp_regen": 3, "move": 0.12}]]],
	"faith": [[["Gentle Hands", {"heal": 0.25}], ["Zeal", {"dmg_faith": 0.18}]], [["Vigil", {"mp_regen": 1.4}], ["Sanctified", {"hp": 35, "hp_regen": 1}]],
		[["Radiant Guard", {"f_block_nova": 1}], ["Martyr's Promise", {"f_last_stand": 1}]], [["Saint", {"heal": 0.6, "retinue_hp": 0.25}], ["Inquisitor", {"dmg_faith": 0.45, "lifesteal": 0.05}]]],
	"shadow": [[["Backstabber", {"dmg_shadow": 0.16}], ["Soft Step", {"stealth": 0.25, "move": 0.05}]], [["Lethality", {"crit_dmg": 0.35}], ["Light Fingers", {"gold": 0.3, "price": 0.06}]],
		[["Envenom", {"f_poison": 1}], ["Opening Cut", {"f_first_strike": 1}]], [["Assassin", {"dmg_shadow": 0.35, "crit": 0.12}], ["One with Night", {"f_kill_stealth": 1, "dmg_shadow": 0.2}]]],
	"command": [[["Drillmaster", {"retinue_dmg": 0.18}], ["Provisioner", {"retinue_hp": 0.18}]], [["Silver Tongue", {"influence": 0.30, "price": 0.05}], ["Recruiter", {"retinue": 2}]],
		[["Hard March", {"retinue": 1, "move": 0.08, "retinue_dmg": 0.1}], ["Bodyguard", {"armor": 25, "retinue_hp": 0.2}]], [["Warlord", {"retinue": 4}], ["Paragon", {"retinue_dmg": 0.4, "dmg_all": 0.15}]]]}

static func get_perk(id: String) -> Array: # id = skill:tier:choice
	var p := id.split(":")
	return T[p[0]][int(p[1])][int(p[2])]
