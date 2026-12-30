class_name DB extends RefCounted
## Static content tables. Everything that can grant power grants a "mods" dictionary
## ({stat: amount}); keys starting with f_ are on/off special effects handled in Combat.

## Realms in the order worlds take them. `riders` names their roaming warbands.
const REALMS := [
	{"name": "Kingdom of Valmere", "adj": "Valmeran", "riders": "Riders", "color": Color(0.25, 0.45, 0.85)},
	{"name": "Drakhan Dominion", "adj": "Drakhan", "riders": "Wardens", "color": Color(0.82, 0.24, 0.2)},
	{"name": "Sarn League", "adj": "Sarn", "riders": "Outriders", "color": Color(0.9, 0.68, 0.16)}]

const SKILLS := ["blade", "great", "archery", "bulwark", "fire", "frost", "storm", "faith", "shadow", "command"]
const SKILL_NAMES := {"blade": "Blades", "great": "Great Arms", "archery": "Archery", "bulwark": "Bulwark", "fire": "Pyromancy",
	"frost": "Cryomancy", "storm": "Stormcalling", "faith": "Faith", "shadow": "Shadow", "command": "Command"}
const SKILL_HELP := {
	"blade": "Swords. Fast, reliable melee. Trained by hitting with swords.",
	"great": "Axes and hammers. Slow, crushing, staggering blows.",
	"archery": "Bows. Trained by hitting with arrows; territory unlocks special arrows.",
	"bulwark": "Shields, armour and blocking. Trained by blocking blows.",
	"fire": "Burning spells: damage over time and explosions.",
	"frost": "Chilling spells: slow, freeze and control.",
	"storm": "Lightning: chains between foes, shocked foes take more damage.",
	"faith": "Healing and holy light. Trained by healing and smiting.",
	"shadow": "Daggers, stealth, poison and critical strikes.",
	"command": "Lead a retinue, rally allies, sway the war council. Trained by your followers' fighting."}
const COLORS := {"blade": Color(0.75, 0.8, 0.9), "great": Color(0.85, 0.5, 0.3), "archery": Color(0.55, 0.8, 0.35), "bulwark": Color(0.6, 0.6, 0.7),
	"fire": Color(1.0, 0.42, 0.12), "frost": Color(0.5, 0.85, 1.0), "storm": Color(0.75, 0.55, 1.0), "faith": Color(1.0, 0.88, 0.45),
	"shadow": Color(0.55, 0.35, 0.65), "command": Color(0.9, 0.3, 0.35)}
const MAGIC := ["fire", "frost", "storm", "faith"]
const OPPOSED := {"fire": "frost", "frost": "fire", "faith": "shadow", "shadow": "faith", "great": "bulwark", "bulwark": "great"}

const ATTRS := ["might", "agility", "intellect", "vigor", "presence"]
const ATTR_HELP := {"might": "+2% melee damage, +1 armour per point", "agility": "+2% bow & shadow damage, +0.4% crit per point",
	"intellect": "+2% spell damage, +4 mana, faster mana, +1 armour per point", "vigor": "+8 health, +3 stamina per point",
	"presence": "+3% retinue power, better prices, more sway with the council"}

const DIFFS := [
	{"name": "Story", "desc": "Blunder happily. You hit hard, take little, and any build works anywhere.", "out": 1.5, "in": 0.45, "boon": 1.0, "ward": 0.0, "enemy_levy": 0.92, "own_levy": 1.0, "covet": 0.0, "price": 0.9, "petition": 0.6, "death": 0.05, "xp": 1.4},
	{"name": "Adventurer", "desc": "Balanced. Territory helps your build, but skill can stand in for it.", "out": 1.0, "in": 0.8, "boon": 1.0, "ward": 0.2, "enemy_levy": 1.0, "own_levy": 0.92, "covet": 3.0, "price": 1.0, "petition": 1.0, "death": 0.12, "xp": 1.1},
	{"name": "Veteran", "desc": "Your base power drops; boons grow. Foes resist whatever themes their nation holds.", "out": 0.8, "in": 1.1, "boon": 1.25, "ward": 0.4, "enemy_levy": 1.08, "own_levy": 0.87, "covet": 5.0, "price": 1.15, "petition": 1.25, "death": 0.2, "xp": 1.0},
	{"name": "Warlord", "desc": "Alone you are weak. Pick a build the map can feed, steer the war to feed it, and deny the enemy theirs.", "out": 0.62, "in": 1.4, "boon": 1.6, "ward": 0.65, "enemy_levy": 1.18, "own_levy": 0.75, "covet": 8.0, "price": 1.3, "petition": 1.5, "death": 0.3, "xp": 1.0}]

const STATS := {
	"dmg_all": "damage", "dmg_blade": "Blade damage", "dmg_great": "Great Arms damage", "dmg_archery": "Archery damage", "dmg_bulwark": "Bulwark damage",
	"dmg_fire": "Fire damage", "dmg_frost": "Frost damage", "dmg_storm": "Storm damage", "dmg_faith": "Holy damage", "dmg_shadow": "Shadow damage", "dmg_command": "Command ability power",
	"aspd": "attack speed", "move": "movement speed", "hp": "#health", "hp_pct": "health", "mp": "#mana", "sp": "#stamina", "hp_regen": "#health/s", "mp_regen": "#mana/s",
	"sp_regen": "#stamina/s", "armor": "#armour", "crit": "critical chance", "crit_dmg": "critical damage", "lifesteal": "life steal", "block": "block strength",
	"cost": "ability cost reduction", "cdr": "cooldown reduction", "status": "status effect power", "heal": "healing power", "retinue": "#retinue size",
	"retinue_dmg": "retinue damage", "retinue_hp": "retinue health", "xp": "skill experience", "gold": "gold found", "aoe": "area size", "price": "merchant discount",
	"stealth": "stealth", "influence": "influence gained",
	"f_shatter": "!Heavy blows shatter chilled foes: +60% damage in a burst around them",
	"f_ignite_arrows": "!Your arrows ignite, and deal +30% damage to burning foes",
	"f_ignite_blade": "!Your blades ignite foes",
	"f_chain4": "!Every 4th melee hit unleashes chain lightning",
	"f_block_nova": "!Blocking a blow releases a burst of holy light",
	"f_block_heal": "!Blocking heals you",
	"f_first_strike": "!Attacks on unwounded foes always crit",
	"f_rage": "!Kills grant +8% damage for 8s, stacking 5 times",
	"f_superconduct": "!Foes both chilled and shocked take +40% damage from everything",
	"f_burn_explode": "!Burning foes explode when they die",
	"f_kill_stealth": "!Kills veil you in shadow for 3s",
	"f_pierce": "!Your arrows pierce through foes",
	"f_double": "!25% chance to loose a second arrow",
	"f_execute": "!+50% damage to foes below 30% health",
	"f_last_stand": "!Survive a lethal blow once every two minutes",
	"f_frost_armor": "!Attackers are chilled",
	"f_echo": "!Spells have a 20% chance to cost nothing and refresh",
	"f_poison": "!Shadow attacks poison",
	"f_thorns": "!Attackers take 25% of the damage they deal",
	"f_conduct": "!Shock spreads to a nearby foe on hit"}

const SITE_ABILITY := 2   # index into ABILITIES_BY[skill] of the ability a Sanctum unlocks
const COUNTY_ABILITY := 3 # ...and of the ability a county Doctrine unlocks
const OLD_ART := 4        # ...and of the one that only a night with a book teaches

## kind: bolt/volley/blast/nova/cone/chain/rain/dash/buff/heal/summon. cost uses res (mp or sp).
const ABILITIES := {
	"lunge": {"name": "Lunge", "skill": "blade", "i": 0, "kind": "dash", "dmg": 1.3, "res": "sp", "cost": 18, "cd": 4, "radius": 2.6, "range": 8, "desc": "Dash forward, cutting everything in the way."},
	"whirl": {"name": "Whirl of Steel", "skill": "blade", "i": 1, "kind": "nova", "dmg": 1.6, "res": "sp", "cost": 28, "cd": 7, "radius": 4.2, "desc": "Strike every foe around you."},
	"riposte": {"name": "Duelist's Tempo", "skill": "blade", "i": 2, "kind": "buff", "res": "sp", "cost": 25, "cd": 24, "dur": 9, "mods": {"aspd": 0.45, "crit": 0.2}, "desc": "9s of +45% attack speed and +20% crit."},
	"bladestorm": {"name": "Bladestorm", "skill": "blade", "i": 3, "kind": "nova", "dmg": 1.1, "ticks": 6, "res": "sp", "cost": 50, "cd": 28, "radius": 5.0, "desc": "Six whirling strikes while you keep moving."},
	"cleave": {"name": "Cleave", "skill": "great", "i": 0, "kind": "cone", "dmg": 1.7, "res": "sp", "cost": 22, "cd": 5, "radius": 5.0, "desc": "A sweeping blow through a wide arc."},
	"groundbreaker": {"name": "Groundbreaker", "skill": "great", "i": 1, "kind": "nova", "dmg": 1.6, "stagger": 1.2, "res": "sp", "cost": 32, "cd": 9, "radius": 5.5, "desc": "Slam the earth, staggering all nearby foes."},
	"skullsplitter": {"name": "Skullsplitter", "skill": "great", "i": 2, "kind": "cone", "dmg": 4.2, "stagger": 1.5, "res": "sp", "cost": 40, "cd": 12, "radius": 3.6, "desc": "One enormous overhead blow."},
	"earthshaker": {"name": "Earthshaker", "skill": "great", "i": 3, "kind": "nova", "dmg": 3.0, "stagger": 2.2, "res": "sp", "cost": 55, "cd": 26, "radius": 11, "desc": "A shockwave that flattens a whole line."},
	"powershot": {"name": "Power Shot", "skill": "archery", "i": 0, "kind": "bolt", "dmg": 2.2, "pierce": true, "speed": 62, "res": "sp", "cost": 20, "cd": 5, "desc": "A heavy arrow that pierces every foe in line."},
	"splitshot": {"name": "Split Shot", "skill": "archery", "i": 1, "kind": "volley", "dmg": 0.9, "n": 5, "speed": 50, "res": "sp", "cost": 26, "cd": 8, "desc": "Five arrows in a fan, carrying your current arrow type."},
	"arrowrain": {"name": "Arrow Rain", "skill": "archery", "i": 2, "kind": "rain", "dmg": 0.7, "ticks": 7, "dur": 3.5, "res": "sp", "cost": 40, "cd": 18, "radius": 7, "desc": "Darken the sky over the point you aim at."},
	"deadeye": {"name": "Deadeye", "skill": "archery", "i": 3, "kind": "buff", "res": "sp", "cost": 35, "cd": 35, "dur": 12, "mods": {"crit": 0.35, "crit_dmg": 0.5, "aspd": 0.25}, "desc": "12s of +35% crit, +50% crit damage, +25% speed."},
	"bash": {"name": "Shield Bash", "skill": "bulwark", "i": 0, "kind": "cone", "dmg": 1.1, "stagger": 1.6, "res": "sp", "cost": 16, "cd": 5, "radius": 3.4, "desc": "Slam foes ahead, staggering them."},
	"ironstance": {"name": "Iron Stance", "skill": "bulwark", "i": 1, "kind": "buff", "res": "sp", "cost": 25, "cd": 20, "dur": 10, "mods": {"armor": 60, "hp_regen": 4}, "desc": "10s of +60 armour and health regeneration."},
	"shieldwall": {"name": "Shield Wall", "skill": "bulwark", "i": 2, "kind": "buff", "ally": true, "res": "sp", "cost": 35, "cd": 30, "dur": 12, "radius": 18, "mods": {"armor": 70}, "desc": "You and all nearby allies gain +70 armour."},
	"unbreakable": {"name": "Unbreakable", "skill": "bulwark", "i": 3, "kind": "buff", "absorb": 160, "taunt": true, "res": "sp", "cost": 45, "cd": 40, "dur": 14, "radius": 14, "mods": {"f_thorns": 1}, "desc": "Absorb 160 damage, reflect blows and draw foes to you."},
	"firebolt": {"name": "Firebolt", "skill": "fire", "i": 0, "kind": "bolt", "dmg": 1.25, "status": "burn", "speed": 36, "res": "mp", "cost": 12, "cd": 1.0, "desc": "A quick bolt that sets foes alight."},
	"fireball": {"name": "Fireball", "skill": "fire", "i": 1, "kind": "blast", "dmg": 1.9, "status": "burn", "speed": 28, "res": "mp", "cost": 28, "cd": 5, "radius": 5, "desc": "Explodes, burning everyone near."},
	"firepillar": {"name": "Pillar of Flame", "skill": "fire", "i": 2, "kind": "rain", "dmg": 0.8, "ticks": 8, "dur": 4, "status": "burn", "res": "mp", "cost": 42, "cd": 14, "radius": 5, "desc": "Scorch the ground you aim at for 4s."},
	"meteor": {"name": "Meteor", "skill": "fire", "i": 3, "kind": "rain", "dmg": 6.5, "ticks": 1, "dur": 1.2, "status": "burn", "stagger": 1.5, "res": "mp", "cost": 70, "cd": 28, "radius": 9, "desc": "Call down ruin on a battle line."},
	"iceshard": {"name": "Ice Shard", "skill": "frost", "i": 0, "kind": "bolt", "dmg": 1.2, "status": "chill", "speed": 44, "res": "mp", "cost": 11, "cd": 1.0, "desc": "A shard that chills; chill builds to a freeze."},
	"frostnova": {"name": "Frost Nova", "skill": "frost", "i": 1, "kind": "nova", "dmg": 1.2, "status": "freeze", "res": "mp", "cost": 30, "cd": 9, "radius": 6.5, "desc": "Freeze everything around you."},
	"blizzard": {"name": "Blizzard", "skill": "frost", "i": 2, "kind": "rain", "dmg": 0.55, "ticks": 12, "dur": 6, "status": "chill", "res": "mp", "cost": 45, "cd": 16, "radius": 8, "desc": "A long, slowing storm of ice."},
	"glacier": {"name": "Glacial Spike", "skill": "frost", "i": 3, "kind": "blast", "dmg": 4.0, "status": "freeze", "speed": 34, "res": "mp", "cost": 60, "cd": 20, "radius": 6, "desc": "A great spear of ice that entombs all it touches."},
	"spark": {"name": "Spark", "skill": "storm", "i": 0, "kind": "chain", "dmg": 1.0, "n": 2, "status": "shock", "range": 26, "res": "mp", "cost": 12, "cd": 0.9, "desc": "Instant lightning that leaps once."},
	"thunderclap": {"name": "Thunderclap", "skill": "storm", "i": 1, "kind": "nova", "dmg": 1.6, "status": "shock", "stagger": 0.8, "res": "mp", "cost": 30, "cd": 8, "radius": 6, "desc": "Shock and stagger nearby foes."},
	"chainlightning": {"name": "Chain Lightning", "skill": "storm", "i": 2, "kind": "chain", "dmg": 2.0, "n": 7, "status": "shock", "range": 32, "res": "mp", "cost": 40, "cd": 9, "desc": "Leaps through seven foes."},
	"tempest": {"name": "Tempest", "skill": "storm", "i": 3, "kind": "rain", "dmg": 1.5, "ticks": 8, "dur": 6, "status": "shock", "res": "mp", "cost": 68, "cd": 28, "radius": 11, "desc": "Lightning hammers a wide area for 6s."},
	"mend": {"name": "Mend", "skill": "faith", "i": 0, "kind": "heal", "heal": 45, "radius": 7, "res": "mp", "cost": 24, "cd": 6, "desc": "Heal yourself and, for half, nearby allies."},
	"smite": {"name": "Smite", "skill": "faith", "i": 1, "kind": "bolt", "dmg": 2.2, "pierce": true, "speed": 48, "stagger": 0.6, "res": "mp", "cost": 18, "cd": 2.2, "desc": "A lance of light through every foe in line. Heals you for part of the damage.", "leech": 0.2},
	"sanctuary": {"name": "Sanctuary", "skill": "faith", "i": 2, "kind": "heal", "heal": 130, "radius": 16, "full": true, "res": "mp", "cost": 50, "cd": 24, "desc": "A great wave of healing for all allies near."},
	"avatar": {"name": "Avatar of Dawn", "skill": "faith", "i": 3, "kind": "buff", "ally": true, "radius": 16, "res": "mp", "cost": 65, "cd": 45, "dur": 14, "mods": {"dmg_all": 0.3, "hp_regen": 8, "armor": 30}, "desc": "You and allies burn with holy might for 14s."},
	"shadowstep": {"name": "Shadowstep", "skill": "shadow", "i": 0, "kind": "dash", "dmg": 0.0, "veil": 2.5, "range": 11, "radius": 0, "res": "sp", "cost": 20, "cd": 6, "desc": "Slip forward and vanish briefly; your next strike crits."},
	"veil": {"name": "Veil", "skill": "shadow", "i": 1, "kind": "buff", "veil": 8, "res": "sp", "cost": 30, "cd": 20, "dur": 8, "mods": {"move": 0.2}, "desc": "Vanish for 8s or until you strike. Strikes from stealth deal triple."},
	"nightshade": {"name": "Nightshade Cloud", "skill": "shadow", "i": 2, "kind": "rain", "dmg": 0.5, "ticks": 10, "dur": 5, "status": "poison", "res": "sp", "cost": 38, "cd": 16, "radius": 6, "desc": "A lingering cloud of poison."},
	"deathmark": {"name": "Death Mark", "skill": "shadow", "i": 3, "kind": "bolt", "dmg": 3.4, "status": "mark", "speed": 55, "res": "sp", "cost": 45, "cd": 18, "desc": "A marked foe takes +50% damage from everyone for 8s."},
	"rally": {"name": "Rally", "skill": "command", "i": 0, "kind": "buff", "ally": true, "radius": 18, "res": "sp", "cost": 22, "cd": 18, "dur": 10, "mods": {"dmg_all": 0.2, "move": 0.1}, "desc": "Allies near you deal +20% damage for 10s."},
	"warcry": {"name": "War Cry", "skill": "command", "i": 1, "kind": "nova", "dmg": 0.5, "stagger": 2.0, "res": "sp", "cost": 30, "cd": 14, "radius": 9, "desc": "Foes nearby falter."},
	"calltoarms": {"name": "Call to Arms", "skill": "command", "i": 2, "kind": "summon", "n": 3, "dur": 40, "res": "sp", "cost": 45, "cd": 50, "desc": "Three soldiers of your best troop type fight for 40s."},
	"banner": {"name": "Banner of Conquest", "skill": "command", "i": 3, "kind": "buff", "ally": true, "radius": 30, "res": "sp", "cost": 55, "cd": 55, "dur": 18, "mods": {"dmg_all": 0.35, "armor": 40, "hp_regen": 5}, "desc": "The whole line surges for 18s."},
	# the oldest of each, from the ten nights: see TenNights and OldArts
	"carefulcut": {"name": "Careful Cut", "skill": "blade", "i": 4, "kind": "old", "res": "sp", "cost": 30, "cd": 45, "dur": 20, "desc": "For 20s your blows are a fifth harder, and nobody you strike down dies of it. They sit down, and they are out of it."},
	"takeweight": {"name": "Take the Weight", "skill": "great", "i": 4, "kind": "old", "radius": 8, "res": "sp", "cost": 50, "cd": 70, "dur": 6, "desc": "For 6s nothing can put down you, or those next to you. A shut gate counts as something to be lifted."},
	"longlook": {"name": "Long Look", "skill": "archery", "i": 4, "kind": "old", "range": 170, "res": "sp", "cost": 20, "cd": 16, "dur": 30, "desc": "Whoever you are looking at, at any distance, is marked for 30s. Everybody hits them half as hard again."},
	"standdoor": {"name": "Stand in the Door", "skill": "bulwark", "i": 4, "kind": "old", "radius": 4, "res": "sp", "cost": 40, "cd": 45, "dur": 10, "desc": "For 10s you hardly move, and nothing comes past you. +120 armour, and they all have to deal with you."},
	"keepitin": {"name": "Keep It In", "skill": "fire", "i": 4, "kind": "old", "res": "mp", "cost": 35, "cd": 50, "dur": 30, "desc": "For 30s you carry the fire yourself. Every blow burns, no cold can get at you, and you can see where you are going."},
	"safeice": {"name": "Safe Ice", "skill": "frost", "i": 4, "kind": "old", "res": "mp", "cost": 30, "cd": 40, "dur": 40, "desc": "For 40s water bears you, and whoever steps where you stepped."},
	"answering": {"name": "Answering Stroke", "skill": "storm", "i": 4, "kind": "old", "radius": 22, "res": "mp", "cost": 45, "cd": 40, "desc": "One bell. Every foe within 22 paces stops for one breath."},
	"sayit": {"name": "Say It", "skill": "faith", "i": 4, "kind": "old", "radius": 24, "res": "mp", "cost": 40, "cd": 45, "dur": 12, "desc": "You tell them something true. Nobody near you is afraid, and those who were running stop. They mend a little, for 12s."},
	"nothere": {"name": "Not Here", "skill": "shadow", "i": 4, "kind": "old", "res": "sp", "cost": 40, "cd": 50, "dur": 7, "desc": "For 7s nobody can see you, even in the middle of a fight, and hitting somebody does not change that."},
	"waitforme": {"name": "Wait for Me", "skill": "command", "i": 4, "kind": "old", "radius": 26, "res": "sp", "cost": 40, "cd": 70, "dur": 45, "desc": "For 45s everybody near you holds where they are, with +60 armour and no thought of running. Go away and come back, and they mend."}}

static func many(one: String) -> String: return one.trim_suffix("man") + "men" if one.ends_with("man") else one + "s"

static func ability_of(skill: String, i: int) -> String:
	for id in ABILITIES:
		if ABILITIES[id].skill == skill and ABILITIES[id].i == i: return id
	return ""

const ABILITY_LEVELS := [10, 25]

## Three kinds of place per theme: 0 sanctum (unlocks an ability), 1 workshop (wares, arrows), 2 barracks (troop type)
const SITES := {
	"blade": [["Hall of Edges", {"dmg_blade": 0.10, "crit": 0.02}], ["Swordsmiths' Row", {"dmg_blade": 0.08, "aspd": 0.03}], ["Fencing Yard", {"dmg_blade": 0.06, "move": 0.02}]],
	"great": [["Titan's Anvil", {"dmg_great": 0.10, "hp": 10}], ["Hammerfall Forge", {"dmg_great": 0.08, "armor": 5}], ["Reaver Lodge", {"dmg_great": 0.07, "sp": 8}]],
	"archery": [["Eagle's Eyrie", {"dmg_archery": 0.10, "crit": 0.02}], ["Fletchers' Guild", {"dmg_archery": 0.08, "aspd": 0.03}], ["Longbow Butts", {"dmg_archery": 0.07, "crit_dmg": 0.08}]],
	"bulwark": [["Bastion Chapel", {"armor": 6, "block": 0.08}], ["Armourers' Quarter", {"armor": 7, "hp": 8}], ["Shieldwall Garrison", {"armor": 4, "hp": 14}]],
	"fire": [["Ember Sanctum", {"dmg_fire": 0.10, "status": 0.05}], ["Cinderglass Works", {"dmg_fire": 0.08, "mp": 8}], ["Pyre College", {"dmg_fire": 0.07, "aoe": 0.04}]],
	"frost": [["Rime Sanctum", {"dmg_frost": 0.10, "status": 0.05}], ["Frostglass Works", {"dmg_frost": 0.08, "mp": 8}], ["Winter College", {"dmg_frost": 0.07, "armor": 4}]],
	"storm": [["Stormspire", {"dmg_storm": 0.10, "crit": 0.02}], ["Lodestone Works", {"dmg_storm": 0.08, "mp_regen": 0.4}], ["Tempest College", {"dmg_storm": 0.07, "aspd": 0.02}]],
	"faith": [["Dawn Cathedral", {"dmg_faith": 0.10, "heal": 0.08}], ["Reliquary", {"heal": 0.10, "hp_regen": 0.4}], ["Templar Cloister", {"dmg_faith": 0.07, "hp": 12}]],
	"shadow": [["Veiled Shrine", {"dmg_shadow": 0.10, "stealth": 0.08}], ["Poisoners' Alley", {"dmg_shadow": 0.08, "status": 0.05}], ["Thieves' Den", {"dmg_shadow": 0.07, "gold": 0.08}]],
	"command": [["Hall of Banners", {"retinue_dmg": 0.10, "influence": 0.08}], ["Quartermaster's Depot", {"retinue_hp": 0.10, "price": 0.03}], ["Knights' Chapterhouse", {"retinue_dmg": 0.07, "retinue": 1}]]}
const SITE_KIND := ["Sanctum", "Workshop", "Barracks"]
const SIZE_MULT := [1.0, 1.5, 2.2]

## County doctrines: two variants per theme.
const DOCTRINES := {
	"blade": [["Doctrine of the Quick Edge", {"dmg_blade": 0.18, "aspd": 0.10}], ["Doctrine of the Red Duel", {"dmg_blade": 0.15, "lifesteal": 0.04, "crit": 0.04}]],
	"great": [["Doctrine of the Mountain", {"dmg_great": 0.20, "hp_pct": 0.08}], ["Doctrine of the Headsman", {"dmg_great": 0.16, "f_execute": 1}]],
	"archery": [["Doctrine of the Long Shot", {"dmg_archery": 0.18, "crit_dmg": 0.25}], ["Doctrine of the Black Rain", {"dmg_archery": 0.14, "aspd": 0.12}]],
	"bulwark": [["Doctrine of the Wall", {"armor": 18, "block": 0.15}], ["Doctrine of Thorns", {"armor": 12, "f_thorns": 1}]],
	"fire": [["Doctrine of Wildfire", {"dmg_fire": 0.18, "status": 0.20}], ["Doctrine of the Furnace", {"dmg_fire": 0.16, "aoe": 0.15}]],
	"frost": [["Doctrine of Deep Winter", {"dmg_frost": 0.18, "status": 0.20}], ["Doctrine of the Pale Mail", {"dmg_frost": 0.14, "f_frost_armor": 1}]],
	"storm": [["Doctrine of the Open Sky", {"dmg_storm": 0.18, "cdr": 0.08}], ["Doctrine of Conduction", {"dmg_storm": 0.15, "f_conduct": 1}]],
	"faith": [["Doctrine of Mercy", {"heal": 0.25, "hp_regen": 1.5}], ["Doctrine of Judgement", {"dmg_faith": 0.22, "mp_regen": 0.8}]],
	"shadow": [["Doctrine of Silence", {"dmg_shadow": 0.18, "stealth": 0.20}], ["Doctrine of Venom", {"dmg_shadow": 0.15, "f_poison": 1}]],
	"command": [["Doctrine of the Host", {"retinue": 2, "retinue_hp": 0.15}], ["Doctrine of the Vanguard", {"retinue_dmg": 0.22, "influence": 0.15}]]}

## Province archetypes: two themes that combine, and a relic that joins them.
const PROVINCES := [
	{"a": "fire", "b": "archery", "land": "Emberwood", "relic": "Cinderfletch Crown", "mods": {"f_ignite_arrows": 1, "dmg_fire": 0.12, "dmg_archery": 0.12}},
	{"a": "frost", "b": "great", "land": "Shatterpeak", "relic": "Hammer of Broken Winter", "mods": {"f_shatter": 1, "dmg_frost": 0.12, "dmg_great": 0.12}},
	{"a": "storm", "b": "blade", "land": "Stormreach", "relic": "Tempest Edge", "mods": {"f_chain4": 1, "dmg_storm": 0.12, "dmg_blade": 0.12}},
	{"a": "faith", "b": "bulwark", "land": "Dawnfields", "relic": "Aegis of the First Dawn", "mods": {"f_block_nova": 1, "f_block_heal": 1, "armor": 20, "dmg_faith": 0.12}},
	{"a": "shadow", "b": "archery", "land": "Gloamwood", "relic": "Nightfletch Mantle", "mods": {"f_first_strike": 1, "dmg_shadow": 0.12, "dmg_archery": 0.12}},
	{"a": "command", "b": "great", "land": "Warmarch", "relic": "Horn of the Old Host", "mods": {"f_rage": 1, "retinue": 2, "retinue_dmg": 0.15, "dmg_great": 0.12}},
	{"a": "fire", "b": "blade", "land": "Cinderforge", "relic": "The Furnace Brand", "mods": {"f_ignite_blade": 1, "f_burn_explode": 1, "dmg_blade": 0.12}},
	{"a": "frost", "b": "storm", "land": "Rimeskye", "relic": "Superconducting Heart", "mods": {"f_superconduct": 1, "dmg_frost": 0.12, "dmg_storm": 0.12}},
	{"a": "faith", "b": "shadow", "land": "Twilight Vale", "relic": "The Eclipse Rosary", "mods": {"f_kill_stealth": 1, "lifesteal": 0.06, "dmg_faith": 0.12, "dmg_shadow": 0.12}},
	{"a": "command", "b": "bulwark", "land": "Oathmoor", "relic": "Standard of the Unbowed", "mods": {"f_last_stand": 1, "retinue": 2, "retinue_hp": 0.2, "armor": 20}}]

## ai: melee / ranged / heal. skill picks which boons help this soldier.
const TROOPS := {
	"militia": {"name": "Militia", "skill": "command", "hp": 60, "dmg": 9, "cd": 1.3, "range": 2.2, "speed": 4.6, "armor": 0, "ai": "melee", "look": "sword", "cost": 30},
	"spearman": {"name": "Spearman", "skill": "bulwark", "hp": 78, "dmg": 11, "cd": 1.5, "range": 3.0, "speed": 4.4, "armor": 12, "ai": "melee", "look": "spear", "cost": 50},
	"archer": {"name": "Archer", "skill": "archery", "hp": 50, "dmg": 10, "cd": 2.2, "range": 32.0, "speed": 4.6, "armor": 0, "ai": "ranged", "look": "bow", "cost": 50},
	"t_blade": {"name": "Swordmaster", "theme": "blade", "skill": "blade", "hp": 95, "dmg": 17, "cd": 1.0, "range": 2.4, "speed": 5.4, "armor": 15, "ai": "melee", "look": "sword", "cost": 130},
	"t_great": {"name": "Reaver", "theme": "great", "skill": "great", "hp": 115, "dmg": 28, "cd": 1.9, "range": 2.8, "speed": 4.8, "armor": 12, "ai": "melee", "look": "axe", "stagger": 0.5, "cost": 140},
	"t_archery": {"name": "Longbowman", "theme": "archery", "skill": "archery", "hp": 65, "dmg": 19, "cd": 2.2, "range": 44.0, "speed": 4.8, "armor": 5, "ai": "ranged", "look": "bow", "cost": 130},
	"t_bulwark": {"name": "Shieldbearer", "theme": "bulwark", "skill": "bulwark", "hp": 150, "dmg": 12, "cd": 1.4, "range": 2.3, "speed": 4.2, "armor": 60, "ai": "melee", "look": "shield", "cost": 130},
	"t_fire": {"name": "Ember Adept", "theme": "fire", "skill": "fire", "hp": 60, "dmg": 18, "cd": 2.6, "range": 26.0, "speed": 4.4, "armor": 0, "ai": "ranged", "look": "staff", "status": "burn", "cost": 150},
	"t_frost": {"name": "Rime Adept", "theme": "frost", "skill": "frost", "hp": 60, "dmg": 16, "cd": 2.5, "range": 26.0, "speed": 4.4, "armor": 0, "ai": "ranged", "look": "staff", "status": "chill", "cost": 150},
	"t_storm": {"name": "Stormcaller", "theme": "storm", "skill": "storm", "hp": 60, "dmg": 17, "cd": 2.5, "range": 26.0, "speed": 4.4, "armor": 0, "ai": "ranged", "look": "staff", "status": "shock", "cost": 150},
	"t_faith": {"name": "Cleric", "theme": "faith", "skill": "faith", "hp": 80, "dmg": 11, "cd": 2.6, "range": 20.0, "speed": 4.4, "armor": 15, "ai": "heal", "look": "staff", "cost": 160},
	"t_shadow": {"name": "Shade", "theme": "shadow", "skill": "shadow", "hp": 70, "dmg": 22, "cd": 1.0, "range": 2.1, "speed": 6.4, "armor": 0, "ai": "melee", "look": "dagger", "cost": 140},
	"t_command": {"name": "Banner Knight", "theme": "command", "skill": "command", "hp": 170, "dmg": 22, "cd": 1.4, "range": 2.6, "speed": 5.2, "armor": 45, "ai": "melee", "look": "knight", "cost": 220},
	# Riders. Everyone fields light horse; the rest come from towns with barracks and from counties held whole.
	"c_rider": {"name": "Light Rider", "mounted": true, "skill": "command", "hp": 85, "dmg": 14, "cd": 1.5, "range": 2.8, "speed": 9.2, "armor": 8, "ai": "melee", "look": "sword", "cost": 110},
	"c_command": {"name": "Lancer", "mounted": true, "theme": "command", "skill": "command", "hp": 130, "dmg": 25, "cd": 1.9, "range": 3.4, "speed": 9.6, "armor": 30, "ai": "melee", "look": "lance", "stagger": 0.6, "cost": 260},
	"c_blade": {"name": "Hussar", "mounted": true, "theme": "blade", "skill": "blade", "hp": 100, "dmg": 20, "cd": 1.1, "range": 2.9, "speed": 10.4, "armor": 14, "ai": "melee", "look": "sword", "cost": 220},
	"c_great": {"name": "Headtaker", "mounted": true, "theme": "great", "skill": "great", "hp": 125, "dmg": 33, "cd": 2.2, "range": 3.2, "speed": 8.8, "armor": 16, "ai": "melee", "look": "axe", "stagger": 0.8, "cost": 240},
	"c_bulwark": {"name": "Cataphract", "mounted": true, "theme": "bulwark", "skill": "bulwark", "hp": 190, "dmg": 18, "cd": 1.8, "range": 3.2, "speed": 7.8, "armor": 70, "ai": "melee", "look": "lance", "stagger": 0.7, "cost": 270},
	"c_shadow": {"name": "Nightrider", "mounted": true, "theme": "shadow", "skill": "shadow", "hp": 85, "dmg": 22, "cd": 1.0, "range": 2.8, "speed": 11.2, "armor": 0, "ai": "melee", "look": "dagger", "status": "poison", "cost": 230},
	"c_archery": {"name": "Horse Archer", "mounted": true, "theme": "archery", "skill": "archery", "hp": 80, "dmg": 16, "cd": 2.0, "range": 34.0, "speed": 10.0, "armor": 4, "ai": "ranged", "look": "bow", "cost": 230},
	"c_fire": {"name": "Cinder Rider", "mounted": true, "theme": "fire", "skill": "fire", "hp": 80, "dmg": 17, "cd": 2.4, "range": 24.0, "speed": 9.4, "armor": 0, "ai": "ranged", "look": "staff", "status": "burn", "cost": 260},
	"c_frost": {"name": "Rime Rider", "mounted": true, "theme": "frost", "skill": "frost", "hp": 85, "dmg": 15, "cd": 2.3, "range": 24.0, "speed": 9.4, "armor": 5, "ai": "ranged", "look": "staff", "status": "chill", "cost": 260},
	"c_storm": {"name": "Storm Lancer", "mounted": true, "theme": "storm", "skill": "storm", "hp": 100, "dmg": 22, "cd": 1.7, "range": 3.4, "speed": 10.6, "armor": 10, "ai": "melee", "look": "lance", "status": "shock", "cost": 270},
	"c_faith": {"name": "Dawn Templar", "mounted": true, "theme": "faith", "skill": "faith", "hp": 140, "dmg": 16, "cd": 2.2, "range": 3.0, "speed": 8.8, "armor": 35, "ai": "melee", "heals": 13.0, "look": "sword", "cost": 280},
	"wolf": {"name": "Dire Wolf", "beast": true, "skill": "blade", "hp": 55, "dmg": 11, "cd": 1.1, "range": 2.0, "speed": 7.4, "armor": 0, "ai": "melee", "look": "wolf", "xp": 8},
	"bandit": {"name": "Bandit", "skill": "blade", "hp": 65, "dmg": 11, "cd": 1.3, "range": 2.3, "speed": 5.0, "armor": 5, "ai": "melee", "look": "axe1", "xp": 12},
	"bandit_archer": {"name": "Bandit Archer", "skill": "archery", "hp": 48, "dmg": 11, "cd": 2.3, "range": 28.0, "speed": 4.8, "armor": 0, "ai": "ranged", "look": "bow", "xp": 12},
	"skeleton": {"name": "Skeleton", "skill": "blade", "hp": 60, "dmg": 13, "cd": 1.4, "range": 2.3, "speed": 4.6, "armor": 10, "ai": "melee", "look": "bones", "xp": 12},
	"wraith": {"name": "Wraith", "skill": "frost", "hp": 55, "dmg": 15, "cd": 2.6, "range": 20.0, "speed": 4.6, "armor": 0, "ai": "ranged", "look": "wraith", "status": "chill", "xp": 16},
	"spider": {"name": "Cave Spider", "beast": true, "skill": "shadow", "hp": 42, "dmg": 9, "cd": 0.9, "range": 2.0, "speed": 6.6, "armor": 0, "ai": "melee", "look": "spider", "status": "poison", "xp": 10},
	"troll": {"name": "Troll", "skill": "great", "hp": 320, "dmg": 34, "cd": 2.2, "range": 3.6, "speed": 4.8, "armor": 20, "ai": "melee", "look": "troll", "stagger": 0.6, "xp": 55}}

const ARROWS := {
	"broad": {"name": "Broadhead", "desc": "Plain and dependable."},
	"bodkin": {"name": "Bodkin", "theme": "archery", "desc": "Ignores armour, +15% damage."},
	"fire": {"name": "Fire Arrows", "theme": "fire", "status": "burn", "desc": "Ignite the target."},
	"frost": {"name": "Frost Arrows", "theme": "frost", "status": "chill", "desc": "Chill the target."},
	"storm": {"name": "Storm Arrows", "theme": "storm", "status": "shock", "desc": "Shock the target."},
	"venom": {"name": "Venom Arrows", "theme": "shadow", "status": "poison", "desc": "Poison the target."}}

const BACKGROUNDS := {
	"knight": {"name": "Knight-Errant", "desc": "Sword and shield. Wants Blade and Bulwark lands.", "skills": {"blade": 18, "bulwark": 14, "command": 8}, "attrs": {"might": 3, "vigor": 3}, "gear": ["sword", "shield"], "want": ["blade", "bulwark"]},
	"reaver": {"name": "Reaver", "desc": "Two-handed ruin. Frost lands let your blows shatter.", "skills": {"great": 20, "frost": 11, "bulwark": 6}, "attrs": {"might": 4, "vigor": 2}, "gear": ["axe"], "want": ["great", "frost"]},
	"ranger": {"name": "Ranger", "desc": "Bow and blade. Every theme has an arrow for you.", "skills": {"archery": 20, "shadow": 12, "blade": 8}, "attrs": {"agility": 5, "vigor": 1}, "gear": ["sword", "bow"], "want": ["archery", "shadow", "fire"]},
	"pyromancer": {"name": "Pyromancer", "desc": "Burn the line. Frail without Ember Sanctums behind you.", "skills": {"fire": 20, "storm": 8, "faith": 6}, "attrs": {"intellect": 5, "vigor": 1}, "gear": ["staff_fire", "tome"], "want": ["fire"]},
	"stormfrost": {"name": "Tempest Scholar", "desc": "Chill and shock together. Superconduction awaits.", "skills": {"storm": 16, "frost": 16}, "attrs": {"intellect": 5, "agility": 1}, "gear": ["staff_storm", "tome"], "want": ["storm", "frost"]},
	"warpriest": {"name": "Warpriest", "desc": "Heal the line and hold it.", "skills": {"faith": 25, "bulwark": 10, "great": 3}, "attrs": {"intellect": 3, "vigor": 3}, "gear": ["staff_faith", "shield"], "want": ["faith", "bulwark"]},
	"nightblade": {"name": "Nightblade", "desc": "Stealth, poison, crits - and sabotage behind enemy lines.", "skills": {"shadow": 20, "blade": 12}, "attrs": {"agility": 5, "presence": 1}, "gear": ["dagger", "bow"], "want": ["shadow", "blade"]},
	"captain": {"name": "Free Captain", "desc": "Your weapon is other people. Strongest voice in council.", "skills": {"command": 20, "blade": 10, "bulwark": 10}, "attrs": {"presence": 5, "vigor": 1}, "gear": ["sword", "shield"], "want": ["command", "bulwark"]}}

## slot, base damage (or armour), seconds per swing, reach
const BASES := {
	"sword": {"slot": "weapon", "skill": "blade", "names": ["Arming Sword", "Longsword", "Runeblade"], "dmg": 20, "cd": 0.52, "reach": 2.9, "look": "sword"},
	"axe": {"slot": "weapon", "skill": "great", "names": ["Woodsplitter", "Greataxe", "Doomhammer"], "dmg": 40, "cd": 1.0, "reach": 3.4, "look": "axe", "two": true, "stagger": 0.5},
	"dagger": {"slot": "weapon", "skill": "shadow", "names": ["Dirk", "Stiletto", "Nightfang"], "dmg": 15, "cd": 0.36, "reach": 2.5, "look": "dagger", "mods": {"crit": 0.08}},
	"staff_fire": {"slot": "weapon", "skill": "fire", "names": ["Ash Wand", "Emberstaff", "Phoenix Rod"], "dmg": 17, "cd": 0.7, "reach": 28, "look": "staff", "ranged": true},
	"staff_frost": {"slot": "weapon", "skill": "frost", "names": ["Birch Wand", "Rimestaff", "Winter's Spine"], "dmg": 16, "cd": 0.7, "reach": 28, "look": "staff", "ranged": true},
	"staff_storm": {"slot": "weapon", "skill": "storm", "names": ["Copper Wand", "Stormstaff", "Skycaller"], "dmg": 16, "cd": 0.65, "reach": 28, "look": "staff", "ranged": true},
	"staff_faith": {"slot": "weapon", "skill": "faith", "names": ["Pilgrim's Staff", "Dawnstaff", "Sceptre of Morning"], "dmg": 18, "cd": 0.7, "reach": 28, "look": "staff", "ranged": true},
	"bow": {"slot": "bow", "skill": "archery", "names": ["Hunting Bow", "Longbow", "Windpiercer"], "dmg": 26, "cd": 0.85, "reach": 60, "look": "bow"},
	"shield": {"slot": "offhand", "skill": "bulwark", "names": ["Buckler", "Heater Shield", "Tower Shield"], "mods": {"block": 0.25, "armor": 10}},
	"tome": {"slot": "offhand", "skill": "", "names": ["Primer", "Grimoire", "Codex"], "mods": {"mp": 25, "mp_regen": 0.6}},
	"light": {"slot": "armor", "skill": "", "names": ["Leathers", "Shadowweave", "Wyrmhide"], "mods": {"armor": 12, "move": 0.04, "sp": 12}},
	"robe": {"slot": "armor", "skill": "", "names": ["Apprentice Robe", "Magister's Robe", "Starwoven Robe"], "mods": {"armor": 6, "mp": 30, "mp_regen": 0.8}},
	"plate": {"slot": "armor", "skill": "", "names": ["Chain Hauberk", "Plate Harness", "Dragonplate"], "mods": {"armor": 30, "hp": 20, "move": -0.03}},
	"charm": {"slot": "charm", "skill": "", "names": ["Token", "Amulet", "Relic"], "mods": {}}}
const SLOTS := ["weapon", "offhand", "bow", "armor", "charm"]
const RARITY := ["Common", "Fine", "Rare", "Legendary"]
const RARITY_COLORS := [Color(0.8, 0.8, 0.8), Color(0.45, 0.8, 0.45), Color(0.4, 0.6, 1.0), Color(1.0, 0.65, 0.2)]
const AFFIXES := {
	"blade": {"dmg_blade": 0.10, "aspd": 0.05, "crit": 0.03}, "great": {"dmg_great": 0.10, "hp": 15, "crit_dmg": 0.12},
	"archery": {"dmg_archery": 0.10, "crit": 0.03, "crit_dmg": 0.12}, "bulwark": {"armor": 12, "block": 0.08, "hp": 18},
	"fire": {"dmg_fire": 0.10, "status": 0.08, "mp": 14}, "frost": {"dmg_frost": 0.10, "status": 0.08, "cdr": 0.04},
	"storm": {"dmg_storm": 0.10, "crit": 0.03, "cost": 0.05}, "faith": {"dmg_faith": 0.10, "heal": 0.10, "hp_regen": 0.6},
	"shadow": {"dmg_shadow": 0.10, "crit_dmg": 0.12, "stealth": 0.08}, "command": {"retinue_dmg": 0.10, "retinue_hp": 0.10, "influence": 0.08}}
const LEGEND_FLAGS := {"blade": "f_chain4", "great": "f_execute", "archery": "f_double", "bulwark": "f_thorns", "fire": "f_burn_explode", "frost": "f_frost_armor",
	"storm": "f_conduct", "faith": "f_last_stand", "shadow": "f_first_strike", "command": "f_rage"}

const POIS := {
	"barrow": {"name": "Barrow", "foes": ["skeleton", "skeleton", "wraith"], "boss": "skeleton", "dungeon": true},
	"cave": {"name": "Cavern", "foes": ["spider", "spider", "wolf"], "boss": "troll", "dungeon": true},
	"ruin": {"name": "Ruined Keep", "foes": ["bandit", "bandit_archer", "bandit"], "boss": "bandit", "dungeon": true},
	"camp": {"name": "Bandit Camp", "foes": ["bandit", "bandit_archer"], "boss": "bandit"},
	"lair": {"name": "Troll Lair", "foes": ["wolf"], "boss": "troll"},
	"shrine": {"name": "Forgotten Shrine", "foes": []},
	"marvel": {"name": "Marvel", "foes": []}}

static func mods_text(mods: Dictionary, scale := 1.0) -> String:
	var out: Array[String] = []
	for k in mods:
		var label: String = STATS.get(k, k)
		var v: float = mods[k]
		if label.begins_with("!"): out.append(label.substr(1))
		elif label.begins_with("#"):
			v *= scale
			out.append("%s%s %s" % ["+" if v >= 0 else "", str(snappedf(v, 0.1)).trim_suffix(".0"), label.substr(1)])
		else: out.append("%s%d%% %s" % ["+" if v >= 0 else "", roundi(v * scale * 100), label])
	return ", ".join(out)

static func add_mods(into: Dictionary, mods: Dictionary, scale := 1.0) -> void:
	for k in mods:
		if String(k).begins_with("f_"): into[k] = 1.0
		else: into[k] = into.get(k, 0.0) + mods[k] * scale

static func make_item(rng: RandomNumberGenerator, theme: String, tier: int, base := "", rarity := -1) -> Dictionary:
	if base == "":
		var opts: Array = ["charm", "charm"]
		match theme:
			"blade": opts += ["sword", "sword", "light", "plate"]
			"great": opts += ["axe", "axe", "plate"]
			"archery": opts += ["bow", "bow", "light"]
			"bulwark": opts += ["shield", "shield", "plate"]
			"shadow": opts += ["dagger", "dagger", "light"]
			"command": opts += ["sword", "plate", "shield"]
			_: opts += ["staff_" + theme, "staff_" + theme, "tome", "robe"]
		base = opts[rng.randi() % opts.size()]
	var b: Dictionary = BASES[base]
	if rarity < 0:
		var r := rng.randf() + tier * 0.09
		rarity = 0 if r < 0.45 else 1 if r < 0.82 else 2 if r < 1.1 else 3
	if base == "charm": rarity = maxi(rarity, 1)
	var t := 1.0 + 0.32 * tier
	var it := {"base": base, "slot": b.slot, "skill": b.skill, "tier": tier, "rarity": rarity, "theme": theme, "mods": {}}
	if b.has("dmg"): it["dmg"] = roundf(b.dmg * t * (1.0 + rarity * 0.08) * rng.randf_range(0.95, 1.08))
	add_mods(it.mods, b.get("mods", {}), 1.0 + tier * 0.25)
	var keys: Array = AFFIXES[theme].keys()
	for i in rarity + (1 if base == "charm" else 0):
		var k: String = keys[rng.randi() % keys.size()]
		it.mods[k] = snappedf(it.mods.get(k, 0.0) + AFFIXES[theme][k] * rng.randf_range(0.8, 1.2) * (1.0 + tier * 0.2), 0.01)
	if rarity == 3: it.mods[LEGEND_FLAGS[theme]] = 1.0
	var nm: String = b.names[clampi(tier / 2, 0, 2)]
	const EPITHET := {"blade": "of the Duelist", "great": "of Ruin", "archery": "of the Hawk", "bulwark": "of the Wall", "fire": "of Cinders", "frost": "of Rime",
		"storm": "of Thunder", "faith": "of Dawn", "shadow": "of Whispers", "command": "of Banners"}
	it["uid"] = rng.randi()
	it["name"] = nm if rarity == 0 else "%s %s" % [nm, EPITHET[theme]]
	it["value"] = int((30 + 45 * tier + (it.get("dmg", 10)) * 1.5) * [1.0, 1.7, 3.2, 7.0][rarity])
	return it

static func item_text(it: Dictionary) -> String:
	var t := "%s %s" % [RARITY[it.rarity], {"weapon": "weapon", "offhand": "off-hand", "bow": "bow", "armor": "armour", "charm": "charm"}[it.slot]]
	if it.has("dmg"): t += "  |  %d damage (%s)" % [it.dmg, SKILL_NAMES.get(it.skill, "")]
	if not it.mods.is_empty(): t += "\n" + mods_text(it.mods)
	return t
