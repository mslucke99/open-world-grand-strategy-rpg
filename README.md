# The Tenth Chair

> *Ten at the table, nine in the stone:*
> *keep the chair warm till the captain comes home.*

An open-world 3D RPG inside a grand strategy war. The land your nation holds *is* the build you play.
Until the third draft it was called *Banners & Boons*. The first time it starts under the new name it copies your saves and settings over from the old one's folder, and leaves the originals alone.
Made with Godot 4.8 and GDScript. The game generates its meshes and names and combines synthesized sound with field recordings. [Recording credits](assets/audio/CREDITS.md)

**To play:** double-click `play.bat`. It looks for Godot in your Downloads folder, or at the path in the `GODOT` environment variable.
To open the project in the editor, import `project.godot`.

**Windows playtest build:** run `tools/playtest/Build.ps1 -GodotPath <path to the Godot console executable>` to package a local copy with screenshots and gameplay diagnostics. [Playtest controls and report files](tools/playtest/README.md)

**Where it is going:** the plan for the second draft is in [docs/design](docs/design/README.md). The design for a third, which is being built now, is in [docs/third-draft](docs/third-draft/README.md), and [this page](docs/third-draft/PROGRESS.md) says how far it is.

## Controls

| Key | Action | Key | Action |
|---|---|---|---|
| WASD, mouse | move, look | M | war map, travel, petitions |
| Shift / Z | run flat out / switch between walk and run | R | storm the enemy settlement you are in |
| Alt (hold) | look round: how you are, what you have promised, the names of places | | |
| Space / Q | jump / dodge | C | attributes, skills, perks, ability bar |
| Left click | attack (hold, then release a bow) | I | gear |
| Right click | block | B | what the realm gives you |
| 1-6 | abilities | J | contracts, threats, chronicle |
| X / T | swap to bow / change arrows | E | talk, enter, open, climb |
| V | next loadout | H | mount, dismount, whistle for your horse |
| F / G | health / mana potion | | |
| F5 | quick save | Esc / F1 | menu, saves and settings / help |
| Alt + Enter | full screen or window | | |
| K | make camp | E near herbs | gather on foot |
| Tab | orders to your company | N | your company |
| Y | speak your sentence of power | U | choose which sentence |

**To pack the game for other people**, see [tools/release](tools/release/README.md).

## Saving

Every playthrough has a folder of its own under `saves`, so starting a new one never touches an old one. In it are an automatic save (every few minutes, when you rest and when you leave), the quick one from **F5**, and three slots that only you write to, under **Esc**, **Save or load**. If you open an older save, where you were is kept beside it. **Load Game** on the title lists everything, and can throw a playthrough into the recycle bin. Campaigns from before there were slots are listed too. The code is in `src/core/saves.gd`.

## Exploring and resting

The island has sandy coasts, reed marshes, meadows, woodlands, heather moors, rocky highlands, and snowfields. Roads keep the going quick across rough ground. Use the **Terrain** view in **M** to plan a route and check the HUD for the terrain underfoot.

Choose **Market to Highland** on the title screen to start at Stencrest market. Open **M** for the gold route through the bridge watch and up to Rohaven, or follow the compass once you leave town. Press **H** by your horse to ride. This route runs in the full campaign and has its own save. Lowland towns use plaster, timber frames, and clay tiles. Upland settlements use dry stone, slate, and steep gables. Regional construction follows the landscape, and the banners reflect who holds the settlement.

- **Trailcraft** improves when you discover settlements and sites. It reduces rough-ground slowdown.
- **Foraging** improves as you gather wild plants. Higher ranks yield more herbs per patch, and patches regrow after two game days.
- **Camping** improves by resting outside settlements on safe ground. Press **K** to rest two hours, recover health and mana, and optionally spend an herb for extra healing. Inns still offer a full recovery.

An in-game day takes ten minutes of unpaused play. Wilderness encounters are spaced further apart, and you can still advance time from the map or an inn. New worlds are about 9.6 by 7.2 km with some 165 settlements. Existing saves keep their smaller island and settlement sizes, and gain everything else: tripled garrisons and hosts, patrols, captains and daily life.

Townsfolk keep hours: farmers in the fields, fishers at the pond, shopkeepers at their counters, everyone in the square or tavern at dusk, and home to bed by about 21:30. Shops shut in the evening; taverns never do. When fighting starts, they all run for the nearest door.

## How the two halves connect

- **Ten traditions** (Blades, Great Arms, Archery, Bulwark, Pyromancy, Cryomancy, Stormcalling, Faith, Shadow, Command) are both your skills and what places teach.
- **Settlements** give a small boon plus an ability, special wares and arrows, or a troop type. **Counties** add a Doctrine and a mighty ability. **Provinces** add a Relic that joins two traditions. Rival counties in one province feud and weaken each other.
- You get boons in full; your nation's soldiers get 35%. Lose the land and all of it goes.
- Armies set their own orders. Use influence to petition the council for a target, commission a relief army, or persuade a camped commander to muster for an attack.
- Battles resolve on their own. Ride to a field clash to intervene, or choose to join a settlement assault from nearby.
- On higher difficulties your base power falls, boons grow, and enemies resist whatever their own land teaches.

## Quests

Tavern work shows on the war map in every view as a numbered gold pin, matching the list under the clock and in the journal. Press **Show and mark** beside a quest in **M**, or **Show on map** in **J**, to centre on it and set the compass. Quests to fell soldiers have no one place, so their pin is darker and suggests the nearest foe you know of. Pins off the edge of a zoomed map stay on the border.

## Beyond the war

- **Where it begins.** A new game starts in the war, or at a fair on the last day of peace. The fair leads into the first battle and the morning after, where you choose your side. The pause menu can skip to that morning.
- **Threads.** The journal (**J**) keeps what you have noticed about stories bigger than the war. Follow them, or another Freehand may settle them first.
- **The sea.** Taverns in harbour towns sell passages. Past the last island is a fog that turns ships back until you find a way through it. A workshop can send crates to the far shore, and the journal follows them to whoever opens them.
- **The Second Age.** When a war is over, the end screen offers the same world sixty years later, saved as a playthrough of its own.

## The story, and the country it happens in

This is what the third draft has added so far. None of it needs anything from you. Days come round whether you go to them or not, and a war can be won without hearing a word of it.

- **Three years, and a last night.** Things happen on their own days, and a line in the log says where. You can walk up to a scene, answer with the number keys, press **E** to hurry somebody along, and walk away in the middle. If you miss something, someone else does it. In the settings, **The three years** can be told to wait for you.
- **Ten realms.** An ordinary new game can have three, six or ten. In ten, they are unequal and mostly at peace, each fights and builds in its own way, and something is lost for everybody when one of them falls. You can be sworn to none of them. If yours is destroyed, its government moves into an inn.
- **A year of ninety-six days,** in weeks of eight, with twelve feasts. Several of them do something to a war.
- **The first watch.** When you make camp you can sit up, and tell the fire something that you did. Any town has a low fire in the open where you can do the same. What you tell it matters.
- **Three old kinds of thing.** Bracelets of vitality are for you, amulets of time are for a host, and books without end are for reading, or for a library. Each is asleep when you find it.
- **Destinies.** Four out of 22 are dealt to each world. Somebody comes and asks you about them, and it costs something to say no.
- **Smaller stories.** There are 24 in the counties, one behind a door in each capital, twelve that the war writes for itself, and some that take a minute. The journal (**J**) keeps them as questions, and crosses them out.
- **People who speak for somebody.** Sixteen of them, for guilds, orders and villages. They ask for things, and they remember. The journal has a page called *People who know me*. The war can kill people that you know.
- **Things to read,** on boards, stones, doors and in libraries. A printer's sheet comes out every fourth day and is right about one time in five.
- **Cities.** Every capital has a hill, something to walk towards, a defence of its own and houses outside the wall. Towns are built in twelve ways learned from real ones; the title page thanks them by name.
- **Kethra.** From the third spring somebody at a harbour will row you over the sea, if you know whose turn it is.
- **What places keep of you.** You will see.

## Fighting

- **Solo sieges:** in an enemy settlement, `R` turns your own band on the garrison, with no army behind you. A village needs level 5 and 4 fighters, a town level 10 and 8 and a way in: a flaw you have found, a breach, or a gate somebody leaves open. No band takes a city by itself. Surprise (night, Shadow) thins the defenders. Dying or fleeing loses the fight; winning takes the place, thinly held, and some of your fallen are found alive. Taverns hire out a band of five for two days, and from level 9 those in towns and cities offer a company of twelve for three.
- **Captains:** every host has a named commander who takes the field in your battles, earns titles from battles you never saw, and rises if they strike you down. Beat one and win the battle, then ransom them (they come back stronger with a grudge), release them (they stand aside next time) or win them over to your retinue.
- **Sleeping camps:** hosts camp at night. Walk up quietly and you can burn their stores, or attack while many are still in their tents.
- **Staves:** plain staff bolts give back 3 mana a hit, so a caster alternates bolts and spells. Intellect adds spell damage, mana, mana recovery and a little armour. Each spell leaves a thin ward that absorbs damage worth 35% of its mana, up to a fifth of your full mana. Smite passes through every foe in line.
- **Soldiers think:** blades and spears keep step so they arrive together, flankers go for bows and staves and avoid spears, spears turn on riders, shooters pick off clerics first, and wounded men are finished. Most step out from under a falling spell, and one who is struck calls idle friends. Your followers go for whoever you strike or whoever is on you, form up with shields and blades in front, and fall back once when badly hurt.
- **Good ground:** archer towers (stronger, longer shots and shelter), ley circles (spell power and mana), barricades (cover, armour, stop a charge), war standards (melee damage and stamina). They stand in every settlement and on every battlefield, and soldiers use them too.
- **Riders:** light riders everywhere; lancers, hussars, cataphracts, horse archers, mounted mages and templars from towns with barracks and counties held whole. A charge hits harder the faster it goes, and spears punish it. You can fight, shoot and cast from the saddle until a heavy blow throws you off.
- **Loadouts:** three sets of gear, ability bar and arrows, set up under `I` and `C`, swapped with `V`.

## Campaigns and sieges

Each nation fields eight hosts and ten roaming patrols. Hosts march by day and camp from 20:00 to 06:00. At dawn each commander weighs the plan again, with a strong bias toward finishing it (`LOYALTY` in `world.gd`). Patrols work the frontier and ride at enemies they spot, so armies often meet in the open.

A regular offensive takes 36 game hours to muster, followed by the march and a siege of 30 hours at a village, 54 at a town, or 78 at a city. Armies replenish and recover more slowly, so a capture takes time to follow up. The war continues during exploration, travel, and time skips.

- **Before the assault**, select the besieged settlement on the map. From nearby, spend influence to scout a friendly attack and start with a foothold, or pay gold to bring extra defenders through the blockade. Commission a relief army from the map if a host is available. Relief that arrives during the battle joins the fighting.
- **During the assault**, villages have an approach and square. Towns add a gate, and cities a market ward as well. Both sides hold up to 30 soldiers on the field and send up fresh squads as they fall, and no position can be taken in less than about a minute, so sieges run for several minutes. Hold the marked area with allied soldiers or drive attackers back from it. A force can also break and retreat from losses. Control of the current position carries over if you leave or reload.

## Supply lines and trade

Open **M → Logistics** to see caravans, nearby road posts, and field battles. Select a settlement to see its food, trade, current shipments, and the rations of armies besieging it. The campaign runs those systems even while you explore.

- **Escort supplies.** Track a friendly convoy from the map or spend influence to order one for a besieged settlement within reach of a stocked depot. Meet it on the road and pledge an escort. Stay within 58 metres at dangerous crossings, or advance up to three game hours alongside the cart. Deliveries improve a garrison's food or an army's rations and earn you gold and influence.
- **Starve a siege.** Ambush an enemy convoy from woodland, in fog, near a friendly post, or with two followers. Capture a bridge watch, ridge watch, or woodland hideout with **E** to protect friendly cargo and block enemy convoys on that road. Ridge watches also reveal nearby hosts. Road posts are temporary, and marching armies can occupy them.
- **Disrupt trade.** Villages produce a surplus. Towns and cities depend on arrivals to maintain their stocks and trade. A captured link can force caravans to detour or leave a market isolated. Short rations weaken soldiers and slow recruitment, and scarce goods cost more. You can buy grain and carry it to friendly settlements or army camps.
- **Use the ground.** Rivers cut across campaign roads, with bridges and waterfalls. Scouts and caravans travel more slowly in bad weather, and fog and woodland help conceal ambushes. Rival columns can meet in the open and fight even when no settlement is under attack.

## Code map

| Path | What it is |
|---|---|
| `src/data/` | all content tables: skills, abilities, perks, sites, doctrines, relics, troops, items, difficulties |
| `src/sim/world.gd` | world generation and the war. Pure data, no scene nodes, runs headless |
| `src/sim/captains.gd` | named commanders: titles, grudges, debts and exile |
| `src/sim/logistics.gd` | caravans, settlement stocks, rations, weather and road control |
| `src/sim/boons.gd` | what holdings are worth, always recomputed from the map |
| `src/sim/land.gd` | terrain height, the single source for mesh, units and buildings |
| `src/rpg/hero.gd` | the character; stats derived from perks, gear and land |
| `src/core/game.gd` | session, saving, and actions linking RPG and strategy |
| `src/world3d/` | terrain streaming, combat, live battles, towns and their shops, dungeons. Towers, ley circles and cover are `works` in `field.gd` |
| `src/gfx/regional_art.gd` | reusable surface textures and regional building palettes |
| `src/ui/` | HUD, map, menus |

Good knobs to turn: `DIFFS` in `src/data/db.gd`, `HOURS_PER_SEC` in `game.gd` (war speed), `ALLY_SHARE` in `boons.gd`, `SIEGE_CAP`, `SIEGE_BODIES` and `WAVE` in `live_battle.gd` (soldiers on screen, depth of the reserve, pace), `ARMIES`, `PATROLS` and `SPEED` in `world.gd`.

## Tests

From Git Bash, without opening a window:

- `./run_tests.sh` runs every check at its everyday length, in under three minutes. Use it after every change.
- `./run_tests.sh long` runs all of them at full length, with every seed and every day of war. Use it before a release and after changing the balance, the stories or the maps.
- `./run_tests.sh loaf houses` or `./run_tests.sh long loaf houses` runs only those.

It ends with a list of what failed, and with exit code 1 if anything did. A check is a function in `src/tests/tests.gd`. Where it has two lengths it asks `long` or `_few(few, all)`, so there is one copy of each. Use `_world(seed, hours)` for a world that is needed more than once: it is made once and copied.

`./run_tests.sh fates shore ages fair` are the checks for the stories, the sea, the Second Age and the opening; `./playtest.sh OUTDIR fate sea age opening` plays them.
`./bosses.sh NEW_OUTDIR` sends classes against the bosses and prints wins, length and phases. What is built and what is not is in [docs/design/PROGRESS.md](docs/design/PROGRESS.md).
`./playtest.sh OUTDIR towns melee mage bow explore input deeds soak ride cav raidend` plays the real game by script and saves screenshots.
`./playtest.sh OUTDIR saves` checks playthroughs, slots, going back to an older save, and damaged and older files.
`./playtest.sh OUTDIR journey` checks terrain coverage, foraging and camp interactions, and save/load.
`./playtest.sh OUTDIR siege` plays through siege planning, live objective control, and rejoining an assault after loading.
`./playtest.sh OUTDIR supply_road` checks a bridge post, the Logistics map, wagon interaction, escort rewards, and the crossing.
`./playtest.sh OUTDIR regional_route` checks the Stencrest shop, the route map, a mounted bridge crossing, and arrival at Rohaven.
`./playtest.sh OUTDIR visual_world visual_world-kingdom` checks the shared art and lighting in two ordinary generated campaigns, including a change of watch ownership and a mounted river crossing.
`./playtest.sh OUTDIR vista-plaza.meadow.winter` photographs named places at a chosen hour and season; the names are in `VIEWS` in `src/tests/playtest.gd`, and `vista` alone takes them all.
`./balance.sh NEW_OUTDIR` sends every class into solo sieges at the minimum level and band, four worlds each, and prints wins, time and damage taken (about four minutes).
`quests` checks the map pins, `wits` checks each piece of soldier behaviour, and `tactics-1,2,3,4` fights equal companies with and without it.
`people` follows townsfolk through a day and a battle, `newways` covers walking speeds, night camps and captains, and `hitch` looks for stutter on a long ride.
`raid-TYPE.BAND.LEVEL.MEN.CLASS` measures one solo siege, for example `raid-0.5.7.150.knight`, and `battle-TYPE.SIDE.LEVEL.BAND.CLASS` one full siege (side 0 attacks, 1 defends, 2 only watches), for example `battle-2.0.12.5.pyromancer`.
