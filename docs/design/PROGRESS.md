# Progress on the second draft

What stands in the code, what was measured, and what was left out. The plan is in the numbered files; this one only says how far it has got.
The first playable result named for every stage in [11](11-foundations.md) exists and is checked by a test or a scripted playthrough, on two different worlds unless a line below says otherwise.

| Stage | What you can play | Checked by |
|---|---|---|
| 1 Ground floor | any number of realms, three-cornered battles, ground in tiles, a shifting origin, Kingdom-sized worlds, saves of their own | `realms` `sound` `cost`, play `threeway` `recentre` `kingdom` |
| 2 Walls that work | gates, walls that breach, ladders, ward-lanterns, siege works and terms, morale, the forlorn hope, retinue ranks | `odds` `siege`, play `walls` `siegework` `hope` |
| 3 Ground worth crossing | seasons, floods, trails, broken bridges, hamlets, marvels, people on the road | `country`, play `countryside` |
| 4 People | named households with a purse and a memory, news that travels, crime and the watch | `people`, play `townlife` |
| 5 Crowns | councils with seats, warrant, custody of a town, clauses, rebellion, rival Freehands, a peace congress | `crowns` `courts`, play `custody` |
| 6 The deeper hero | crafts, spell sentences, named things, schools and pupils, brotherhoods, scars | `deeper`, play `deeper` |
| 7 Destinies | a director and a thread board; nine stories; six bosses | `fates`, play `fate` and `./bosses.sh` |
| 8 The sea and Kethra | harbours, passages, shipwreck, a second continent with its own war, six foreign arts, one crate from a workshop to a foreign buyer, *The Far Sails* | `shore`, play `sea` `tide` |
| 9 The Second Age | the same world sixty years on; every change in a street names its cause in the first age | `ages`, play `age` |
| 10 The opening | the fair, the bell, the first battle, the morning after, two pledges, and a skip from any point outside the battle | `fair`, play `opening` |
| 11 A seat at the council | two charters for each old realm, motions with a date and a tally, a Borrowed Seal as Steward or Marshal, a deputy, orders that ride and can be refused, and the first campaign origin, *A Seat at the Breach* | `chamber` `terms` `ballot` `breach`, play `council` `breach` `menus` |

## The look of it

Built so far from [15 Visual uplift](15-visual-uplift.md) and beyond it. Nothing here changes a rule of the game.

- **Country.** Seasons that turn leaves, bare branches and lay snow. Grass and flowers underfoot that bend away from you. New trees, cliffs, sea, rivers, stars and moon.
- **Air.** Birds by country, butterflies, fireflies, falling leaves, blossom, snow, morning mist, chimney smoke, open fires.
- **Beasts.** Hens, cats, dogs, sheep, cows and goats about the towns; deer, rabbits and goats in the wild. They run from you and cannot be hunted.
- **Towns.** Flags that fly, windows lit after dark, gardens, washing, woodpiles, ivy, carts, trees, trodden streets, signposts with the right names, windmills that turn with the wind.
- **Roads.** Milestones, shrines, walls and fences, ruined towers and cottages, stone circles, statues, wishing trees, wrecks, hunting stands.
- **Places.** Army camps, barrows, caves, ruins, keeps and guild towers redrawn. Harbours have a pier you can walk on, ships and a lighthouse.
- **Under the ground.** Barrows have stone coffins, niches of skulls and hooded wardens; caverns have uneven walls, stalagmites, webs and glowing toadstools; the cellars of a ruin have the bandits' beds and stores, and holes where the day comes in. You walk round the large pieces.
- **Marvels.** The great tree, the arch, the bones and the standing stones are redrawn, and so are shrines and troll lairs.
- **Indoors.** Inns have a fire, laid tables, kegs and hams; shops have cloth, books, bottles, scales and arms on the wall.
- **War.** Timber towns stand behind sharpened logs. Siege towers, rams and stone throwers are redrawn, and roofs burn in a town under them. Arrows that miss stay in the ground. Spells, blows and falling walls throw sparks, dust and trails.
- **The fair and the roads.** Stalls with goods, bunting and tents. Wagons have a horse, a driver and wheels that turn. Watchtowers and guard camps are redrawn.
- **Spring starts green.** The snow now goes at the very end of winter; before, every new game opened in deep snow.
- **People.** Townsfolk differ in hair, beards, hats, skirts, sleeves and height. A named person always looks the same, and their age shows. Children play in the square by day. Soldiers of one kind no longer share one face.
- **Monsters.** Wolves, spiders, skeletons, wraiths and trolls are redrawn. Wolves run on four legs and lunge.
- **Squares.** Traders' stalls, a stepped banner, a stone well and a tree with a seat round it.
- **Sky.** Colour at dawn and dusk, dark storms with distant lightning and thunder, rainbows after rain, northern lights on clear winter nights.
- **Interface.** A live scene behind the title, framed panels, drawn icons for every ability, and a map with towns, woods and hills drawn on it.
- **Roads.** Drawn to their true edge, with wheel ruts, a grassy middle and puddles after rain. They bend to the town gates. This is paint only: the roads that carts and armies follow are unchanged, so for the last 40 m they still head straight for the middle of a walled town.
- **Wild country.** Heather, bracken and peat on the moor, pools and bog cotton in the marsh, weed and shells on the beach, wind-cut snow and bare stone on the heights.
- **Streets.** Paved streets with kerbs and lamps from each gate to the square, a path from most doorsteps, pennants across the streets of cities.
- **Winter.** Snow lies on roofs and walls, pools freeze, ruts show through on the roads, and bare trees have branches.
- **After a fight.** Shields, helmets and weapons stay where they fell, up to 90 at a time.
- **Loading.** A card with a piece of advice covers starting, loading and crossing the sea.
- **Woods.** Trees stand in thicker groves with saplings round them, over fallen leaves and moss. The grown ones block the way like any other tree.
- **Rock.** Cliffs show beds, blocks and runnels in place of a repeated crack pattern.
- **Halls and keeps.** Town halls have steps, a porch, tall lit windows and braziers. Keeps have an arched door, string courses and slits in the towers.
- **Night.** Street lamps and braziers light the ground round them. The light is painted on, so it costs almost nothing, but it does not fall on people.
- **Sound.** Wind, surf, insects, fires, town activity, birds, and battles have synthesized sounds. Rain and river recordings loop under the same simulation rules. Steps and hooves change with the surface. The `sounds` scenario checks location, loop seams and clipping. Subjective mix review is part of playtesting.
- **Crows.** They gather over a field where many have fallen, once the fighting is over.
- **Defences.** City walls have round towers, buttresses, splayed feet and arrow slits. Stone gates are arched, with a portcullis drawn up; timber gates have a roofed gallery. Both carry the arms of whoever holds them. Besiegers put out mantlets, stakes and baskets of earth round their engines. The wall towers are solid; the siege screens are only for show.
- **Graphics setting** in the pause menu: Light, Balanced, Rich. Balanced is the default on a built-in graphics chip.

On the AMD 860M this was built on, at 1600×900 and Balanced: 60 frames a second riding, 59 in a full battle, 47 at the lowest of 40 places looked at.

## Rivers, wildlife and tracking

- Rivers respond to rain and sky colour and show ice when the campaign makes them walkable. Riverbanks grow reeds, woodlands grow bluebells, and marshes grow yellow irises. Flower tiles refresh when the season changes.
- Herds warn their nearby companions and flee from passing armies. Nearby hosts and wagons leave readable signs. Rain and storms shorten the life of these marks, and an available company scout can help estimate a host's size. [Wildlife](wildlife-and-the-working-land.md) · [Tracking](tracks-on-the-roads.md)
- Rain and rivers use field recordings. A waterfall has a separate spatial source, shelter filters outdoor sound, and taverns have a room mix. The voice plan specifies dedicated voices for fixed NPCs, stable pool assignment for generated NPCs, and example lines tied to campaign state. [Voices and sound](19-voices-and-sound.md)
- Waterfalls follow the same channel profile as the riverbed and wading checks. Steeper water shows whitewater and spray, which moves with floods and stops on frozen rivers. Checked in rendered scenes on seeds 77, 4242 and 319, and on the Stencrest–Rohaven ride.
- Streams follow the lie of the land. They used to run in slots up to 90 m deep where the ground rose in front of them, and could double back on themselves. Now 95 of 100 places are cut less than 15 to 23 m deep, depending on the world, and the sharpest bend is 74 degrees. A little rock still shows above the water under some bridge ends. Over 24 wars with the bridges moved, villages changed hands 168.8 times (168.1 before), towns 37.0 (33.4) and cities 10.5 (10.3), and no realm fell.
- The first dungeon pass added branched layouts, optional rites, recovered grain for besieged towns and two-way cave shafts. Held ridge watches send dated reports with terrain and weather limits. [Underground routes and objectives](17-delves-with-a-purpose.md) · [Ridge watches](18-what-the-watch-saw.md)

## The council and the hill

A realm's council now votes on dated motions, and what it carries becomes an order that somebody has to ride with. Petitions work as before: they cost influence and weigh in a plan. A member brings business for nothing, one matter at a time.

- **Charters.** Valmere is ruled by the Crown's council or the Estates, Drakhan by the Iron Vote or the turning chair, Sarn by the Houses' shares or the debt settlement. The world's seed decides which. They differ in who has more than one voice, who may send a motion back, who else sends a delegate and how long a term lasts.
- **The seat.** You need a sponsor who thinks well of you, a warrant in order and a vote. The Steward sends loads from a store the council has set aside. The Marshal sends one rested host at a time to relieve a place of the realm. Your voice counts once: in person, by letter if it arrives in time, or through your deputy.
- **Orders.** An order rides at the speed of news. The keeper of the store or the captain can refuse it, and says why. If you lose the seal, an order still on the road counts only if it is read before word of that arrives.
- **Losing it.** A term ends in a vote against your own deputy, who has more to show the more often they stood in for you. You can also resign, be recalled, be suspended by the Assize or change your pledge.
- **The Last Dispatch.** A third way to begin: you are the Marshal at a beacon with one horse left, until you are not, and then you are whoever was on the horse. Test `dispatch`, plays `dispatch-SEED.seal`, `.letter`, `.flour` and `.idle`.
- **A Seat at the Breach.** You begin on a real height overlooking a real siege. The Steward is dead, taken or cut off. Mend a relief wagon and walk it in, lead two families up the drove lane, or find the missing deputy. Five townspeople then vote on what they saw. You can take the emergency seat, which has two loads and an envoy who buys two days; take a season with a public account; or give it to somebody else. The old Steward may come back for it. Each job also puts more people on the wall.
- **Left alone,** the siege and the vote settle themselves and nothing is put down to you.

## Streets, quarters and the roadside

- **Towns have plans.** Eight kinds of layout, quarters with names, houses along real streets, drawn on worker threads. People find their way round corners. [20](20-streets-and-quarters.md)
- **City work.** Somebody speaks for every quarter. Thieves, lost children, deliveries, suppers, quarrels and fires, with favours for a friend.
- **Strangers' boxes and old pages.** Leave things for people you never meet; find buried things by description alone. [21](21-strangers-boxes-and-old-pages.md)
- **Raids on towns were refitted**, because every defender now arrives: 61 of 64 test raids won, 62 of 64 before.
- Tests: `layout`, `quarters`; plays `citywork`, `pages`, `plans`, `surveys`.

## Locks and houses

- **Every building opens.** Homes, shops, workshops, warehouses, barracks, chapels, halls and keeps have rooms, floors, cellars, lamps and the people who live there, asleep at night. [24](24-locks-and-houses.md)
- **Locks are picked by hand**, pin by pin, in five grades from a latch to clockwork. A simple hand takes about 5 seconds over a latch and 28 over clockwork; a master takes 17 over clockwork.
- **What you can do depends on the place.** 28 different things, from leaving coin on a poor table to cutting the bowstrings in an enemy barracks.
- **Being seen takes time.** Light, distance, noise and which way they face all count. You can talk, pay or run before the watch comes, and a watch with lanterns walks the streets at night.
- **Stolen things are goods.** Fences buy them, merchants far away do too, and a fence has work of their own.
- **Some houses have been moved into** by squatters, smugglers, gangs, old bones or people in hiding.
- Not built: a lock that remembers who picked it, and climbing in by an upstairs window.
- Tests: `locks`, `houses`; plays `houses-SEED.CASE` with the cases `look`, `look2`, `night`, `trouble`, `lock`, `caught`, `foes`, `street`, `job` and `clear`.

## Guilds and streets

- **Two guilds want the same street in every city.** Their colours over its doors show who is winning. Whoever gets it changes how the city holds, feeds or arms itself for forty days, in every realm. [25](25-guilds-and-streets.md)
- **You can settle it** by hanging colours, fetching a pattern book out of a locked house, ordering goods for a host, or sitting both guilds down together. About five things done for one side are enough from an even start.
- **In an enemy city** you can help the guild that helps them least, or have the holder put its tools down for a fortnight.
- Left alone, all 16 streets of the test world settled themselves within 60 days.
- Over 24 test wars the guilds moved nothing that matters: 168 villages, 33 towns and 10 cities change hands in a war, against 171, 35 and 10 before.
- Test: `guilds`; plays `houses-SEED.guild` and `houses-SEED.guildfoe`.

## Your hand in the war

- **War tables** outside the hall of every county seat of ours. Orders are read off the war as it stands and say what they would change. [22](22-your-hand-in-the-war.md)
- **Cities that open themselves.** Quarters of an enemy town make promises, and enough of them turn it in a night.
- **Great works** in county seats, for whoever holds them, on every side.
- **Traitors** in our own towns, found by asking three quarters and looking closely at four people.
- **Provincial capitals.** A Warden gives one order for three counties, and counties you have worked for lend you a say in it.
- **Campaigns of your own.** Name an enemy town and a day at a provincial capital, prepare it, and up to four hosts march together, taking whatever stands in the way first.
- **The last week.** A starving town of ours queues, miscounts and votes, and you can be there for all three. Test `loaf`, play `loaf`.
- **Market days.** A weekly auction in every city fits out hosts of ours, and one of the other buyers has the enemy's money. Test `market`, play `market`.
- **Street by street.** Past the gate, a storm is fought for quarter by quarter, and what you did there before the war decides how many stand against you. Test `streetwar`, plays `streetwar-TYPE.SIDE`.
- **Who runs the lanes.** A gang in every city and county seat, after dark: break it quarter by quarter, buy bread, a gate or news from it, or take it over. Test `lanes`, play `lanes`.
- **Riders with orders.** Stop an enemy rider and keep, pass on or change what he carries; plant a letter of ours for them to find. Tests `satchel` and `feint`, play `satchel`.
- **Written orders.** One host of ours takes or holds what you say, until the condition you wrote, and then goes where you wrote.
- **Founding a village.** A hamlet of twelve houses becomes a real place on the war map, with a tradition and a building you choose.
- **Casting as armour.** Spent mana hangs about a caster as a ward that matters, and frost and storm help each other from the first day.
- **Marching together.** Ask a realm at truce with us to attack the same enemy on the day of your campaign.
- **What wants you now.** The journal lists what is really going on that you could change today, most pressing first.
- **Hamlets that grow.** Left in peace they build. Bring them people without roofs and they become a place with a fence that feeds its county seat.
- **Bread by name.** Ask for wagons to one hungry place, and ride in with them.
- **A Warden who says no.** An order that one place could not bear is refused by name, and you can give your word for it.
- **Captains who disagree.** Two plans for the same campaign, and a hollow above the enemy's town from which you can see which of them rests on something true.
- **Strikes.** A trade in one of our cities stops work and the hosts nearby feel it, until somebody finds out why.
- **Fewer messages.** Distant routine news waits for one line each morning.
- **A first letter.** A runner brings it on the first day, and one suggestion at a time follows, so that nobody has to stumble on the war tables.
- **The keys of a city.** Run one county seat: say what it works at, hear people out before its hall, and answer for it when it is besieged. Some of your answers come back then.
- **Province charters.** Hold a province's three cities, settle what each has against the next, and they swear to something that lasts.
- **Inside the ring.** In a besieged town of ours there is a hard question most days, and tunnels to find or a gate to hold by night.
- **Enemy campaigns against you.** They name one of your cities and a day, and you can undo five things they count on.
- **Captains who know you.** Suppers, favours and fights side by side win the trust of our own captains, who then listen for less, storm sooner and join your campaigns. They can die.
- **Being told.** The game says when a place held, fell or was relieved partly because of you, and the journal and map keep the list.
- Tests: `seats`, `intrigue`, `warden`, `campaigns`, `comrades`, `menace`, `ring`, `charter`, `keys`, `summons`, `digest`, `strike`, `dissent`, `refusal`, `relief`, `growth`, `calls`, `accord`, `founding`, `letters`, and `ringworth` run by hand; plays `comrade-SEED` and `wartable-SEED` with `.table`, `.raid`, `.walls`, `.rise`, `.lost`, `.mole`, `.moot`, `.plan`, `.others`.

## Measured

Measured on 27 December 2026. "Scripted" means played by a simple program with ordinary reactions, not by a person.

| What | Aim | Found |
|---|---|---|
| Land an idle player's side keeps after a year (32 wars each) | Story even, Adventurer −10%, Warlord −25% | +0.6%, −8.7%, −20.1% (each about ±3) |
| Sixteen wars with a simulated good player, over three years | winnable, not certain | won 8, lost 2, still undecided on day 288: 6 |
| When a war left alone ends | about three years | peace on days 197 to 262 in 6 of 8 worlds, none by day 288 in the other two |
| Bosses beaten, Adventurer (5 bosses, 8 classes, scripted) | about 35% at a first try | 14 of 40 |
| The same on Veteran and on Warlord | 20% and 10% | 8 of 40 and 2 of 40 |
| Solo raids at the lowest level and band allowed (scripted) | a village fair, a town hard | villages 32 of 32, towns 21 of 32 |
| The town at the fair, if you do nothing | uncertain | stands about two times in three |
| Petitioning the council (8 worlds, 5 towns each) | worth the influence | attacked 13 times without, 20 with |
| The town below the hill, if you do nothing (27 worlds, three of them wide) | any of the three endings | holds 6, opens on terms 10, falls 11 |
| The same after helping, without a fight | better, not safe | holds 14, opens on terms 1, falls 12 |
| Jobs on the hill it takes to be chosen | about two | walking the wagon in is enough alone in 3 of 12 worlds, no other single job is, and any two are enough in all 12 |
| Long wars checked for impossible states | none | none in 12 worlds |
| One hour of the simulation | | 8 to 10 ms on average, 150 ms at worst |

Known to be uneven:

- **Classes against bosses.** Stormfrost won all five of its Adventurer fights and the Captain none of theirs. The Captain leans on a company, which these fights leave out. Over 48 town raids each, alone, the Pyromancer now wins 40 (33 before) and the Tempest Scholar 39 (29 before): the mana a caster spends turns twice as much damage. Cheaper spells, separate potion timers and harder hits did nothing measurable. The Nightblade is next: 9 of 12.
- **Village raids** are too safe at the minimum level.
- The boss and raid tables are one seed and four seeds deep, so single rows mean little.
- No person has played any of this from start to finish yet.

## Left out, on purpose or for lack of time

**[16 Council seats and campaign origins](16-council-seats-and-campaign-origins.md) has its first two steps.** See [the council](#the-council-and-the-hill) above. Not built: the other five openings (the old fair, the hill and the beacon exist), the intrigue of *A Seal Divided* and *The Broken Hearing*, any office but Steward and Marshal, formal sittings for councils you do not sit in, and charters for realms other than the first three. The fair is still played as an ordinary Freehand. After a town falls, its delegates vote in exile, but an occupied ward cannot yet bargain over its supply.

- **World.** A third, daily level of simulation. The Underways. Making your own maps, and false ones. More dungeon routes and consequences. The Hallowmark at full size: the largest world is Kingdom.
- **War.** River convoys, sea battles, landings by the player, owning a ship.
- **Hero.** About sixty weaves and twenty perks to a tradition, ties of origin, afflictions, a home, courtship, an heir, skills that rust.
- **Living world.** Festivals other than the yearly fair, board and dice games as games, councils limited by what news has reached them, a central cast of three hundred.
- **Destinies.** Thirteen of the 22 stories, how stories braid together, the Deep Truth. Bosses not built: Huntsman, Regent, Nation of One, Sovereign, Tenant, Quiet.
- **Kethra.** It uses the ordinary generator and weather with its own names, powers and arts. Its houses, trees, dry ground and terraced hillsides are its own, but the terraces are only drawn: you walk up a smooth slope. Its cities still have walls. A realm keeps its ordinary kind of magic. Crates go one way, from home to Kethra.
- **The Far Sails.** Buying them time with a truce, offering them a coast, singing to them and asking their own shore why are all played by script (`tide`). Burning the slips is not.
- **The opening.** No horse race or pickpocket. The archery stall and the smith's straw man are real targets, but the loose horse and the lost purse are only places to press **E**.
- **The Second Age.** One turn of the clock. There is no third age.
