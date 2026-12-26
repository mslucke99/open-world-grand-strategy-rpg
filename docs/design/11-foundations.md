# 11. Foundations and build order

The other files describe the destination. This one lists what the code has to learn to get there, in what order it makes sense to build, and which decisions are still yours.

## What the first draft gives us

About 11,000 lines of GDScript with a clean split that should be kept: the war is plain data that runs without graphics, and the 3D world reads it. Around that are automated play tests, a balance runner and seeded worlds. That split is what makes the rest of this plan possible, because every system can be simulated for years in seconds and checked.

## What has to change underneath

| Today | Problem | Direction |
|---|---|---|
| Two nations are assumed: home is decided by map half, capitals and hosts are placed by distance from the centre, names come in pairs, the winner check expects one other nation | blocks everything in [03](03-factions.md) | realms as a list of any length; geography decided by the generator |
| Live battles have side 0 and side 1 | allies, rebels and third parties cannot meet | sides become groups with a table of who is hostile to whom |
| The whole height map is built at the start | 44 times the area will not fit or load in time | tiles generated on demand and cached, with a coarse map for the far view |
| Positions are ordinary floats | beyond a few kilometres from the origin, movement and rendering start to shake | shift the origin with the player and store world positions as tile plus offset. Godot can be [built with double precision](https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html), but that means custom engine builds, so it is the fallback |
| Armies and battles are found by searching lists; roads compare every pair of settlements | slow with 1,300 places and dozens of hosts | lookup by id, a spatial grid, neighbours only |
| Everything is simulated at one level of detail | thousands of people, trails and rumours | three levels: near you by the second, your region by the hour, the rest by the day, with the same results on average |
| GDScript only | heavy generation and crowds may be too slow | measure first; move only proven hot spots to compute shaders or a native extension |
| Content in one data file | hundreds of perks, spells and people | data files with a checker that catches broken references |
| Saves are one block | large, long games | versioned, per region, written in the background |

**Existing saves.** The first draft kept old saves working, which was right for it. The second draft changes the ground itself. I recommend keeping the first draft playable as a tagged version, and starting a new save format with no conversion.

**Target.** 60 frames per second in a siege with 200 soldiers near you, on the computer this is being made on. We have never measured frame rate during a battle, so that measurement comes first.

## Order of work

Each stage ends in something you can play, and none depends on a later one.

1. **Ground floor.** Any number of realms, group hostility, tiles and origin shift, faster lookups, three levels of simulation, new saves. Prove it on a Kingdom-sized world with three realms.
2. **Walls that work.** Siege stages, damageable walls, hearthwards, morale, the forlorn hope, retinue ranks. Tune until the [defender's odds](04-war.md#defenders-win-by-default) are met.
3. **Ground worth crossing.** The new generator, seasons, trails, hamlets, marvels, better dungeons.
4. **People.** Named townsfolk, news, city work, crime and the watch.
5. **Crowns.** The Statute and Warrant, councils, diplomacy, truces, rebellions, rival Freehands, peace congress.
6. **The deeper hero.** Crafts, weaves, spell sentences, named things, orders, scars.
7. **Destinies.** The director and thread board, then one of each kind to prove the shape: *The Hollow Magister, The Reavers' Tide, The Double, The Soldiers' Kingdom*. Their bosses, plus Old Toll and the Captain. Then the rest of the roster.
8. **The full Hallowmark and Kethra.** Full scale, sea travel, the second continent, *The Far Sails*.
9. **The Second Age, and polish.**
10. **The opening and the tutorial.** Last, on purpose. See [12](12-opening.md).

**Look and sound run alongside.** One small scene, a town gate at dusk with twenty people and a storm coming, is taken to final quality during stage 2 so that everything after it has a standard to match.

## How we keep it honest

- **Watch a war.** Simulate 100 worlds for three years after each change and read the averages: size of the largest realm, length of wars, sieges won, rebellions, towns starved.
- **The idle player test.** The [pressure targets](README.md#1-scale-and-clock) are measured with a player who does nothing.
- **The explorer test.** A scripted player who only explores should be entertained, and should be losing the war.
- **Boss bots** as described in [08](08-bosses.md#rules-every-boss-follows).
- **Orphan test.** Each class must have a home in every world.
- **"Why is this here?"** Random places are sampled and must be able to answer.

## The biggest risks

| Risk | Answer |
|---|---|
| Too many systems, all shallow | a system ships only when it feeds two others. Otherwise it waits |
| A large world that feels empty | density rules, and a smaller world by default until the big one earns it |
| Generated stories feel generated | hand-written destiny scenes around generated people, never the other way round |
| Too much to learn | systems appear when first needed, and the opening teaches only four things |
| Sieges become chores | terms, delegation and skipping; one good job per visit |
| It is too big to finish | every stage leaves a complete game |

## Decisions that are yours

My recommendation is what the plan assumes. Changing any of these early is cheap.

1. **Default world size.** Recommended: Kingdom. The Hallowmark is for second campaigns.
2. **Never owning land**, with breaking the Statute as a late path. This shapes everything.
3. **News delay** on by default from Adventurer upward.
4. **Followers die for good** from Adventurer upward.
5. **Authored animation and characters**, ending the rule that everything is made in code.
6. **Old saves** stay with the first draft.
7. **The names.** Hallowmark, Kethra, Freehand and the rest are proposals and have not been checked against existing titles.
