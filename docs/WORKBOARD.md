# Workboard

Several agents improve the game at once on `second-draft-bonus`. This page says who has what. **Read it before starting, and claim an area before editing its files.**

## How we stay out of each other's way

1. **One working copy each.** The project folder itself stays on `second-draft-bonus` and is only used for joining finished work and for playing. Make your own copy and branch next to it:
   `git worktree add .claude/worktrees/<name> -b bonus/<name> second-draft-bonus`, then run Godot there once with `--headless --path . --import`, twice for new `class_name` files. (`.claude/` is hidden from git and from Godot.)
2. **Claim first.** Add your area, the files you expect to change and the idea in a few lines below, and commit only this page to `second-draft-bonus` straight away. Everybody sees it at once because all copies share one repository: `git show second-draft-bonus:docs/WORKBOARD.md`.
3. **Join small and often.** When a piece passes its tests: merge `second-draft-bonus` into your branch, test again, then `git merge --no-edit bonus/<name>` in the project folder. Never discard somebody else's uncommitted changes there. If git refuses, wait or tell them.
4. **Shared files** (`game.gd`, `field.gd`, `ui.gd`, `world.gd`, `tests.gd`, `playtest.gd`): put new behaviour in a new file and add only short hooks here. Add tests as new functions, not inside another agent's.
5. If your idea is close to a claimed one, take something else and come back when it is marked **joined**.

Saves need not stay compatible with anything before this branch.

## Production plans

[Start here for art, animation, sound, voices and performance](production/README.md). Claim one task ID and list the files below. The plan is shared. Check the active Blender and third-draft work before taking a related task. From another worktree use `git show second-draft-bonus:docs/production/README.md`.

## Claimed

| Who | Area | Files | State |
|---|---|---|---|
| Codex (`bonus/listening`) | S4 arrows, S2 gear and S3 interiors | field.gd and player.gd hooks, soundscape.gd, tones.gd, sfx.gd, environment_audio.gd, playtest.gd hooks, assets/audio and notes | active |
| Codex (`bonus/listening`) | S4 full siege review, gates and masonry, S3 siege ambience | ramparts.gd, tones.gd, soundscape.gd, environment_audio.gd, playtest.gd hook, assets/audio and notes | joined. Full siege heard through victory, three positional breach sounds, longer crowd loop and quieter town and night layers during combat. |
| Codex (`bonus/listening`) | S4 healing, melee and adjacent combat cues | sfx.gd, audio_review.gd, soundscape.gd, audio exports and notes | joined. Healing, three strikes, swish, spell volleys, shield and bow. |
| Codex (`bonus/listening`) | S4 command, reward and complete siege listening | sfx.gd, audio_review.gd, environment_audio.gd, playtest.gd hooks, audio exports and notes | joined. Horn and silver bell, duplicate suppression and a full city assault recording test. |
| Codex (`bonus/listening`) | S4 battle and S2 journey listening | environment_audio.gd, playtest.gd hooks, field.gd hit sound hook, soundscape.gd, sfx.gd, tones.gd, audio assets and notes | joined. Full accelerated bridge trip and opening siege captures, wheel and hoof mix, battle crowd, impact spacing and clipping checks. |
| Codex (`bonus/listening`) | S4 combat impacts then S2/S3 terrain, birds, towns and transport | tones.gd, sfx.gd, soundscape.gd, audio assets, tests and notes | joined. Combat, market, snow, splash, bird phrases, layered hooves and moving wagon audio. |
| Codex (`bonus/listening`) | S2 listen to and improve boot contacts, compare ambient recordings | `src/gfx/tones.gd`, audio tests, `tools/audio/`, audio review notes | joined. Recorded boots now default on grass, stone and wood. All 50 cues sampled, ambient comparisons still optional. |
| Claude (`bonus/towns`) | How villages, towns and cities are laid out: streets, quarters, market places, what a place lives from | `src/world3d/town.gd`, `ramparts.gd`, `yards.gd`, `src/gfx/regional_building.gd`, new `src/world3d/town_plan.gd`, `town_houses.gd` | joined |
| Claude (`bonus/towns`) | Things to do inside towns: a speaker for every quarter, thieves, fires, errands | `src/sim/quarters.gd`, `src/world3d/citywork.gd` | joined |
| Claude (`bonus/towns`) | Roadside landmarks you can use: strangers' boxes at shelters, and old pages that lead to buried things by description alone | `src/world3d/landmarks.gd`, new `src/sim/old_pages.gd`, `src/world3d/strangers.gd` | joined |
| Claude (`bonus/towns`) | How your deeds move the war: a war table in every county seat, winning a city quarter by quarter, great works, and a record of what you changed | new `src/sim/seats.gd`, `src/world3d/wartable.gd`; hooks in `game.gd`, `siege.gd`, `world.gd`, the hall panel in `ui.gd` | joined |
| Claude (`bonus/towns`) | Traitors in our own cities, and provincial capitals: a Warden with one order for three counties, and a say in it for whoever helps those counties | new `src/sim/intrigue.gd`, `src/world3d/molehunt.gd`, `src/sim/warden.gd`, `src/world3d/moot.gd`; small hooks as above | joined |
| Claude (`bonus/towns`) | Campaigns you lay yourself at a provincial capital: name an enemy city and a day, prepare it, and the hosts march together | new `src/sim/campaign.gd`; hooks in `world.gd`, `moot.gd`, `seats.gd`, the map and the journal | joined |
| Claude (`bonus/towns`) | Captains of our own hosts who come to know you: tempers, suppers, favours, loss | new `src/sim/comrades.gd`; hooks in the camp panel, `live_battle.gd`, `world.gd` | joined |
| Claude (`bonus/towns`) | Enemy campaigns against one of your cities, which you can take apart beforehand | new `src/sim/menace.gd`, `src/world3d/surveyor.gd`; small hooks in `world.gd`, `seats.gd`, `game.gd`, the map and the journal | joined |
| Claude (`bonus/towns`) | Inside a besieged town of ours: a hard question each morning, listening for tunnels, climbers at the gate by night | new `src/sim/ring.gd`, `src/world3d/ringwork.gd`; small hooks in `siege.gd`, `field.gd`, `ui.gd` | joined |
| Claude (`bonus/towns`) | Province charters: three cities with grievances against each other, settled on foot, for a lasting effect on the war | new `src/sim/charter.gd`, `src/world3d/chartering.gd`; small hooks in `world.gd`, `warden.gd`, `moot.gd`, the map and the journal | joined |
| Claude (`bonus/towns`) | The keys of a city: run one county seat yourself, hear cases before the hall, answer for it when it is besieged | new `src/sim/keys.gd`, `src/world3d/bench.gd`; small hooks in `world.gd`, `wartable.gd`, the map and the journal | joined |
| Claude (`bonus/towns`) | A letter on the first day and one suggested next step at a time, so that new players find the war tables, Wardens and captains | new `src/sim/summons.gd`, `src/world3d/runner.gd`; small hooks in `field.gd`, the journal | joined |
| Claude (`bonus/towns`) | Fewer messages: distant routine war news goes into the journal and one line each morning | `src/core/game.gd` (`_on_event`, `_riders`), new `src/core/digest.gd` | joined |
| Claude (`bonus/towns`) | Strikes in our cities that slow the hosts nearby: three people know a part of why, and you choose how it ends | new `src/sim/strike.gd`, `src/world3d/picket.gd`; small hooks in `world.gd`, `game.gd`, the map and the journal | joined |
| Claude (`bonus/towns`) | Two captains who disagree about how to take the place a campaign is aimed at, and a hollow above it from which you can see who is right | new `src/sim/dissent.gd`, `src/world3d/council.gd`; small hooks in `campaign.gd`, `world.gd`, `game.gd`, the journal and the map | joined |
| Claude (`bonus/towns`) | A Warden who refuses an order that would hurt the province, and what it takes to give your word for it | `src/sim/warden.gd`, `src/world3d/moot.gd`; small hooks in `game.gd` and the journal | joined |
| Claude (`bonus/towns`) | Bread wagons you can ask for at a war table or from a Warden, for one named hungry place, and what it means there if you ride in with them | new `src/sim/relief.gd`; small hooks in `logistics.gd`, `wartable.gd`, `moot.gd` and the journal | joined |
| Claude (`bonus/towns`) | Hamlets that grow when they are left in peace and people without roofs are brought to them, and what a grown one does for its county | `src/sim/hamlets.gd`, `src/world3d/wayside.gd` (hamlet houses only); small hooks in `game.gd` and the map | joined |
| Claude (`bonus/towns`) | Marching together: asking a realm we have a truce with to attack the same enemy on the day of your campaign | new `src/sim/accord.gd`, `src/world3d/envoy.gd`; small hooks in `campaign.gd`, `game.gd` and the journal | joined |
| Claude (`bonus/towns`) | Class balance: Pyromancer and Stormfrost alone against towns | `src/data/db.gd` (mage classes and their spells), the two lines on chilled and shocked foes in `field.gd` | joined |
| Claude (`bonus/towns`) | A hamlet of twelve houses becomes a village with a tradition you choose, and roads of its own | new `src/sim/founding.gd`; small hooks in `hamlets.gd`, `land.gd`, `game.gd` and the hamlet panel | joined |
| Claude (`bonus/towns`) | Written orders with conditions for one host of ours | new `src/sim/letter.gd`, `src/world3d/writing.gd`; small hooks in `world.gd`, the camp panel and the war table | joined |
| Claude (`bonus/towns`) | Riders with orders: stop theirs and change a line, and what they do with ours | new `src/sim/satchel.gd`, `src/world3d/courier.gd`; small hooks in `letter.gd`, `writing.gd`, `summons.gd`, `world.gd`, `field.gd` | joined |
| Claude (`bonus/towns`) | A third opening from chapter 16: The Last Dispatch | new `src/sim/dispatch.gd`, `src/world3d/beacon.gd`; small hooks in `game.gd`, `field.gd`, the start menu and `satchel.gd` | joined |
| Claude (`bonus/towns`) | Who runs the lanes: a gang in every city and county seat | new `src/sim/lanes.gd`, `src/world3d/alley.gd`; small hooks in `world.gd`, `campaign.gd`, `summons.gd`, `citywork.gd`, `field.gd`, the town panel | joined |
| Claude (`bonus/towns`) | Street by street: the quarters of a town or city fought for in a live storm, and who saves or loses them | new `src/sim/street_war.gd`, `src/world3d/street_fight.gd`; small hooks in `world.gd` (hold), `live_battle.gd`, `citywork.gd`, `field.gd`, `hud.gd` | joined |
| Claude (`bonus/towns`) | Market days: an auction in every city, where hosts are fitted out and somebody bids with the enemy's money | new `src/sim/market_day.gd`, `src/world3d/auction.gd`; small hooks in `world.gd`, `logistics.gd`, `summons.gd`, `field.gd`, the town panel | joined |
| Claude (`bonus/towns`) | The last week of a starving city: the queue, the count and the vote | new `src/sim/last_loaf.gd`, `src/world3d/breadline.gd`; small hooks in `siege.gd`, `logistics.gd`, `summons.gd`, `field.gd` | joined |
| Claude (`bonus/towns`) | Playtest recorder: notes and saved moments on F9, choices made and offers passed by | `src/core/playtest_recorder.gd`, `tools/playtest/`; two signals in `ui.gd`, one in `hud.gd`, `save_copy` in `game.gd` | joined |
| Claude (`bonus/towns`) | Every house can be entered: locks you pick by hand, residents, the night watch, things to do that depend on the place, stolen goods and a fence. Chapter 24 | new `src/sim/locks.gd`, `houses.gd`, `swag.gd`, `src/world3d/interior.gd`, `prowl.gd`, `src/ui/lockpick.gd`; `Dungeon` gets a cell size it can change; small hooks in `field.gd`, `player.gd`, `hud.gd`, `ui.gd`, `game.gd` | joined |
| Claude (`bonus/towns`) | Two guilds that want the same street in every city, their colours over its doors, and what the winner does for the war. Chapter 25. Also: people who turned their backs when spoken to | new `src/sim/guilds.gd`, `src/world3d/guildwork.gd`; small hooks in `world.gd`, `siege.gd`, `logistics.gd`, `field.gd`, `hud.gd`, the town panel; one line each in the older files that place somebody in a square | joined |
| Claude (`bonus/towns`) | Repairs after reading through the delve, tracking, watch and river work: sites that fill again, what E offers beside footprints, streams in deep slots | `src/world3d/field.gd` (`_update_poi`, `interact_spot`), `dungeon.gd`, `src/sim/watch_report.gd`, `land.gd` (`_trace_stream`), their play tests | joined |
| Codex (`bonus/delves`) | Underground routes, site objectives and consequences on the surface | `src/world3d/dungeon.gd`, `src/gfx/deeps.gd`, delve modules and small POI hooks | joined |
| Codex (`bonus/delves`) | Ridge-watch reports, sight lines and weather | `src/sim/watch_report.gd`, `news.gd`, small watch and map hooks | joined |
| Codex (`bonus/delves`) | Environmental audio and voice production planning | `src/world3d/soundscape.gd`, `src/sim/land.gd`, new design chapter | joined |
| Codex (`bonus/delves`) | Water and natural vegetation detail | water shaders, `src/world3d/meadow.gd`, small field hooks | joined |
| Codex (`bonus/delves`) | Wild animal behaviour and player observation | `src/world3d/critters.gd`, new wildlife design notes | joined |
| Codex (`bonus/delves`) | Regional wildflowers and ground cover | `src/gfx/flora.gd`, `src/world3d/meadow.gd` | joined |
| Codex (`bonus/delves`) | Ground signs left by marching hosts and caravans | new `src/world3d/tracks.gd`, small `field.gd` hooks, new tracking notes | joined |
| Codex (`bonus/delves`) | Waterfall spray and nearby water ambience | `src/world3d/waterfalls.gd`, `src/sim/land.gd`, small `field.gd` and sound hooks | joined |
| Codex (`bonus/delves`) | Environmental mix and fixed and generic NPC voice production | `src/world3d/soundscape.gd`, `src/gfx/tones.gd`, voice plan | joined |
| Codex (`bonus/delves`) | Playtest build with local diagnostics | new diagnostics node, a small boot hook, Windows packaging | joined |
| Claude (`bonus/towns`) | Writing only: the design for a third draft (history, realms and powers, a main story, city defences, choices that come back, studio quality, build order) | new `docs/third-draft/*.md`; a pointer in `README.md`, `docs/design/README.md` and `docs/design/10-inspirations.md` | joined. **It goes on growing on the branch `third-draft`;** the copy here is the first version |
| Claude (`third-draft`) | Staging: getting the game as it is ready for friends. Every test, whatever would trip up somebody who has never seen it, a package that opens with one double-click, and save slots for each playthrough | `tools/playtest/`, new `tools/release/`, new `src/core/saves.gd` and `src/core/prefs.gd`, saving in `src/core/game.gd`, the title and pause menus in `src/ui/ui.gd`, `src/world3d/town.gd` (the hall's sign), small fixes where a test or a first evening shows the need | save slots, settings and the hall sign joined; the package is next, on `third-draft` |
| Claude (`third-draft`) | **Building the third draft.** In this order: bracelets of vitality, amulets of time and books without end ([chapter 25 there](third-draft/README.md)); a new name for the game; destinies that come and find you; then the stages of `docs/third-draft/20-how-to-build-it.md`. The release waits. Small fixes to the game as it is may still go to `second-draft-bonus`, and I merge them across | new files under `src/sim/`, `src/world3d/` and `content/`; hooks in `world.gd`, `game.gd`, `field.gd`, `ui.gd`, `hero.gd`, `fate.gd`, `destinies.gd`; on that branch only | in progress |
| Claude (`third-draft`) | Models made in Blender and loaded as parts, for Balanced and Rich graphics: furniture and small things (art task A2 and more), townspeople, soldiers and the player, the horse, weapons, shields and tools, and the wolf, cave spider, skeleton, wraith and troll. Not started: carts, stalls, woodpiles and the rest out of doors, small beasts, trees, the four named bosses. [Chapter 27 of the third draft](third-draft/README.md) | `tools/blender/`, `assets/parts/`, `src/gfx/parts.gd`, `figures.gd`, `carved.gd`, `furnish.gd`, `wares.gd`, `dressing.gd`, `models.gd`, `src/world3d/interior.gd`, `cast.gd`, their tests; on that branch only | the sets listed are done, tested and pushed on `third-draft`; the rest is still to do |
| Codex (`bonus/delves`) | Writing only. [Shared production plan](production/README.md) and [voice trial](production/voices.md) | `docs/production/`, `docs/design/19-voices-and-sound.md` and this board | Plan joined. The individual jobs remain open subject to current claims. |
| Codex (`bonus/delves`) | S1, S2 player footsteps and the water, wind and fire portion of S3. [Audio review and remaining queue](production/audio-review.md) | `assets/audio/`, `src/gfx/tones.gd`, `sfx.gd`, `src/world3d/soundscape.gd`, short `player.gd` hook, new `tools/audio/` and audio tests, `docs/production/` | joined. Timing, transitions, 50-cue comparison desk and twelve optional recordings. Asset and movement checks, both mix tours and generated maps 77/319/4242 pass. Listening approval, horse and wagon work and remaining S3/S4 jobs are open. Evidence and commands in `tools/audio/README.md`. |

## Free to take

The order I would take these in is in [23](design/23-the-rest.md).

combat feel and abilities, bosses, monsters, the remaining openings in [16](design/16-council-seats-and-campaign-origins.md), the thirteen unbuilt stories in [07](design/07-destinies.md), river convoys and sea war, and menus.

## Ideas waiting

Add them here with your name, so nobody builds the same one twice.
