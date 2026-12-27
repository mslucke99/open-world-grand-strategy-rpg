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
5. **Crowns.** The Statute and Warrant, councils, diplomacy, truces, rebellions, rival Freehands, peace congress. Prove a charter, a revocable Bannerwarden seat and a vote that sends an actual relief convoy before scripting the openings.
6. **The deeper hero.** Crafts, weaves, spell sentences, named things, orders, scars.
7. **Destinies.** The director and thread board, then one of each kind to prove the shape: *The Hollow Magister, The Reavers' Tide, The Double, The Soldiers' Kingdom*. Their bosses, plus Old Toll and the Captain. Then the rest of the roster.
8. **The full Hallowmark and Kethra.** Full scale, sea travel, the second continent, *The Far Sails*.
9. **The Second Age, and polish.**
10. **The openings and tutorial.** Last, on purpose. See [16](16-council-seats-and-campaign-origins.md#campaign-integration-and-proof) and the [border fair](12-opening.md).

**Look and sound run alongside.** Finish a town gate at dusk with twenty people and a storm coming during stage 2 so that everything after it has a standard to match. The [visual uplift plan](15-visual-uplift.md#build-order-and-review) starts with the current Market to Highland route, spreads that standard to the bridge and the village, and verifies the same kits and conditions in ordinary generated campaigns.

## How we keep it honest

- **Watch a war.** Simulate 100 worlds for three years after each change and read the averages: size of the largest realm, length of wars, sieges won, rebellions, towns starved.
- **The idle player test.** The [pressure targets](README.md#1-scale-and-clock) are measured with a player who does nothing.
- **The explorer test.** Compare a traveller who keeps every discovery private with one who shares routes, brings witnesses home and trains guides. The second should be able to turn a campaign without joining a battle. Track exactly which discoveries reached which commanders.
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

## One campaign from the first experiment

**[new]** The ambition in these chapters describes what the game should eventually let people do. Keep the scale of those ideas when choosing a small place to try them.

**Market to Highland** selects a familiar world, character, spawn and waypoints. Its existing separate save slot is a convenience. The normal new game, a continued save, the opening and that menu shortcut all use the same world rules. A mechanic belongs to the places, people and conditions that make it possible. The menu choice, a settlement name, a route stage and a particular seed should never decide who can use it.

Use [The River War](13-the-river-war.md) for repeatable comparisons. Set up its forces, dates and supplies in a test save. The real ride can pass through a peaceful market. An ordinary new game can produce a far worse emergency somewhere else. Keep a second example on unfamiliar ground for every test that starts on this road.

### What the world has to remember

| Record | Keep enough to answer | Other systems that must read the same answer |
|---|---|---|
| Person, household, company and office | Who is here, who can act for whom, who has gone missing, who knows a craft? | Recruitment, shop hours, lessons, succession, testimony |
| Place and route through time | What was here, when did it change, what can cross now and at what load? | Movement on foot, pathfinding, supply, floods, historic maps, construction |
| Goods and claims | Where is the load, who owns it, who promised it and who can collect? | Inventory, wages, bids, taxes, requisition, surrender |
| Order or agreement | Who accepted which duty, under what conditions, with what authority and remedy? | Captain decisions, company jobs, treaties, trials, peace |
| Event and account | What happened, who could see it, which version reached each listener and when? | Enemy plans, witnesses, reputation, investigations, map, chronicle |
| Hearth, method and work | Who holds the word, who knows the lesson, what did they build, what sustains it? | Hero abilities, schools, wards, civic works, captured infrastructure |

**One consequence has one author.** A carter unloading at a dock transfers the cargo once. A guard counts it, a captain may believe a different count and a quest can reward a witness. The quest has no second delivery to award. Entering the scene halfway through, leaving, sleeping, reloading or watching from the next ridge must preserve the same load and the same people.

**Keep appointments across distance.** A surrender vote, a signal, a bridge collapse and a delivery can all happen on the same morning. Honour their actual times even in distant regions. Use the words on the contract to settle ties. “Before dawn” excludes the bell itself. Record the decision, its cause and who learned of it separately. On returning to a place, let the player reconstruct the morning.

### What to prove as each stage grows

Use the [ten stages](#order-of-work) above. Each row describes a playable result within that stage and a direction to take it as later systems arrive.

| Stage | First playable result | Where it can lead |
|---|---|---|
| 1. Ground floor | A third realm diverts a real load. Ride with it, then compare with a distant delivery | A continuous history from a single household to a continental mobilisation |
| 2. Walls | End the same siege through force, timely relief or the attacker's empty stores | Simultaneous battles on a wall, a river and a ridge with one retreat |
| 3. Ground | A flood cuts a route and travellers wear another into the ground | Change a watershed, sail the new course and explore the town below it |
| 4. People | A missing carter changes a family's income, the market and a witness's story | Trace a displaced neighbourhood across a generation |
| 5. Crowns | Play three nights of custody and enforce one clause after handover | Write a peace, test its law in court and change who can rule |
| 6. Hero | Teach one technique, lose its source and meet the pupil later | All ten [Great Works](14-great-works.md), their combinations and the Long Table |
| 7. Destinies | Let another investigator settle a crisis using evidence you could have found | Interlocking stories, public experiments and competing histories |
| 8. Far Shore | Follow the same cargo from a workshop over the sea to a foreign buyer | Two continents reshaping each other's climate, customs and magic |
| 9. Second Age | Return to one street sixty years later and account for the changes | Play the intervening turning points and inherit the rivals' version of your deeds |
| 10. Opening | One fair, the first battle and the morning after, with a skip that lets events resolve | Return to the fair as a guest, a fugitive, an ancestor or a public enemy |

### Tests for a living campaign

- **Change the start.** Give an ordinary generated world and a familiar route save equivalent local conditions. Compare decisions, costs and available actions. Finish the waypoints, abandon them, change pledge and return years later. The world keeps its history in each case.
- **Change the ground.** Recreate the pressure on an island with lamp oil and in a pass with fodder. Remove the ferry, kill the proposed witness or settle the debt early. A viable alternative must have a cause. A solved problem should stay solved.
- **Change the witness.** Run the same events with a late courier, a lying courier and no courier. The physical outcome initially agrees. The orders given in response should diverge only once someone has reason to act differently.
- **Change the scale.** Watch the same operation live, from far away and across a save. Compare exact commitments, deadlines, locations of unique people and goods. Compare distributions for the uncertain parts of battle.
- **Change the victor.** Lose the war as a surgeon, a trader, a captain and an outlaw. Each should still have people to seek out, leverage at the peace and a personal future worth playing.
- **Remove the player.** Let a generation pass. Find a school founded by an NPC, an invention adapted by an enemy, a treaty somebody enforced and a place changed by a decision no player witnessed. Walk back through the evidence for each.
