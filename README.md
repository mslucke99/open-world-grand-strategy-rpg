# Banners & Boons

An open-world 3D RPG inside a grand strategy war. The land your nation holds *is* the build you play.
Made with Godot 4.8 and GDScript. Every mesh, sound and name is generated in code; there are no asset files.

**To play:** double-click `play.bat`. It looks for Godot in your Downloads folder, or at the path in the `GODOT` environment variable.
To open the project in the editor, import `project.godot`.

## Controls

| Key | Action | Key | Action |
|---|---|---|---|
| WASD, mouse | move, look | M | war map, travel, petitions |
| Shift / Space / Q | sprint / jump / dodge | C | attributes, skills, perks, ability bar |
| Left click | attack (hold, then release a bow) | I | gear |
| Right click | block | B | what the realm gives you |
| 1-6 | abilities | J | contracts, threats, chronicle |
| X / T | swap to bow / change arrows | E | talk, enter, open, climb |
| V | next loadout | H | mount, dismount, whistle for your horse |
| F / G | health / mana potion | R | raid the enemy village or town you are in |
| F5 | save | Esc / F1 | menu / help |

## How the two halves connect

- **Ten traditions** (Blades, Great Arms, Archery, Bulwark, Pyromancy, Cryomancy, Stormcalling, Faith, Shadow, Command) are both your skills and what places teach.
- **Settlements** give a small boon plus an ability, special wares and arrows, or a troop type. **Counties** add a Doctrine and a mighty ability. **Provinces** add a Relic that joins two traditions. Rival counties in one province feud and weaken each other.
- You get boons in full; your nation's soldiers get 35%. Lose the land and all of it goes.
- You don't command the war. Earn influence, then petition the council, or talk a camped commander into marching.
- Battles resolve on their own. Ride to one and it becomes a live fight, each soldier standing for several men.
- On higher difficulties your base power falls, boons grow, and enemies resist whatever their own land teaches.

## Fighting

- **Raids:** in an enemy village or town, `R` turns your own band on the garrison, with no army behind you. Surprise (night, Shadow) thins the defenders. Dying or fleeing loses the raid; winning takes the place, thinly held. Cities can't be raided. Taverns hire out a five-strong mercenary band for two days.
- **Good ground:** archer towers (stronger, longer shots and shelter), ley circles (spell power and mana), barricades (cover, armour, stop a charge), war standards (melee damage and stamina). They stand in every settlement and on every battlefield, and soldiers use them too.
- **Riders:** light riders everywhere; lancers, hussars, cataphracts, horse archers, mounted mages and templars from towns with barracks and counties held whole. A charge hits harder the faster it goes, and spears punish it. You can fight, shoot and cast from the saddle until a heavy blow throws you off.
- **Loadouts:** three sets of gear, ability bar and arrows, set up under `I` and `C`, swapped with `V`.

Sieges with engines are not in yet; walls are taken through gates.

## Code map

| Path | What it is |
|---|---|
| `src/data/` | all content tables: skills, abilities, perks, sites, doctrines, relics, troops, items, difficulties |
| `src/sim/world.gd` | world generation and the war. Pure data, no scene nodes, runs headless |
| `src/sim/boons.gd` | what holdings are worth, always recomputed from the map |
| `src/sim/land.gd` | terrain height, the single source for mesh, units and buildings |
| `src/rpg/hero.gd` | the character; stats derived from perks, gear and land |
| `src/core/game.gd` | session, saving, and actions linking RPG and strategy |
| `src/world3d/` | terrain streaming, combat, live battles, towns and their shops, dungeons. Towers, ley circles and cover are `works` in `field.gd` |
| `src/ui/` | HUD, map, menus |

Good knobs to turn: `DIFFS` in `src/data/db.gd`, `HOURS_PER_SEC` in `game.gd` (war speed), `ALLY_SHARE` in `boons.gd`, `CAP` in `live_battle.gd` (soldiers on screen).

## Tests

From Git Bash: `./run_tests.sh` runs headless checks in parallel (war balance, petitions, save/load, difficulty).
`./playtest.sh OUTDIR towns melee mage bow explore input deeds soak ride cav raidend` plays the real game by script and saves screenshots.
`raid-TYPE.BAND.LEVEL.MEN.CLASS` measures one raid, for example `raid-0.5.4.30.knight`.
