# 04. War

What exists already: hosts with named captains, councils, patrols, camps at night, sieges with stages, live battles that feed back to the simulation, supply lines, soldiers with some sense. This file makes walls matter, fear matter, and gives you more to do in battle than fight well.

## Sieges

**[extends]** A siege today is a timer followed by a fight for two to four positions. It becomes a contest that both sides play for days, in which the assault is the last and riskiest option.

### Defenders win by default

Chance of taking a place by assault with **equal numbers and no preparation**, and the numbers needed for an even chance:

| | Village | Town | City |
|---|---|---|---|
| Equal numbers | 30% | 10% | 2% |
| Even odds, unprepared | 1.5 to 1 | 3 to 1 | 5 to 1 |
| Even odds, well prepared | 1 to 1 | 1.3 to 1 | 1.7 to 1 |

**Going alone.** Your own company, with no army, can still take a **village**, by surprise. A **town** falls to a company only through a plot that opens it from the inside. A **city** never does, though a company can open the gate for the army outside.

These targets are tested by automated battles, as the current balance is.

### Four stages

1. **Investment.** Ring the place, cut the roads and river, choose where to camp. A gap in the ring means food gets in. The defender burns suburbs, brings in the harvest, sends riders for help.
2. **Works.** The attacker builds, digs, bombards and bribes. The defender sorties, countermines and repairs. This stage lasts days, and it is where the player has most to do.
3. **Breach.** Something gives: a wall, a gate, a lantern, a stomach, a loyalty.
4. **Assault, or terms.** Most sieges should end in **terms**, as they mostly did in history. Honourable surrender, ransom, free passage, or a date: "if no relief comes by the new moon, we open."

### What each side can use

| Attacker | Answered by |
|---|---|
| **Ladders**: quick, cheap, bloody | poles, oil, a full wall |
| **Ram**: breaks gates | hot sand, dropping stones, a gate blocked from inside |
| **Siege tower**: puts men on the wall | ditches, fire, soft ground |
| **Stone throwers**: break walls and nerve | repairs at night, sorties against crews |
| **Mines**: collapse a chosen section | water bowls to hear digging, countermines, fights in the dark |
| **Hunger**: slow and certain | stores, river gates, smugglers, throwing out the useless mouths |
| **Fouled wells, fever** | physicians, clean cisterns; both sides can catch it |
| **Treachery**: a gate opened at night | the watch, double keys, loyal citizens |
| **Weather**: ice, fog, flood | the same weather |

Walls, gates and towers become real structures with sections that can be damaged, climbed, held and rebuilt. Damage stays on the town afterwards until somebody pays for it.

**Every fortress has a flaw**, made by the world generator from its history: an old postern, a mine beneath the east wall, a commander's vanity, a river gate that sticks in autumn. Someone in the county knows it.

### Hearthwards

**[new]** This is what stops a siege being ended by a couple of spells. A hearthstone defends itself. Around every walled place its power hangs like heavy air, held in **ward-lanterns** on the walls and towers. Inside a working ward, hostile area spells are cut to a small fraction, and a caster who keeps forcing them burns their own health.

- Each lantern covers its own stretch. Put one out and that stretch opens to magic for a while.
- Lanterns can be shot, stolen, smothered by a rival tradition, bribed out, or starved, since they burn oil and prayer.
- A town's ward resists its own tradition most. A fire town laughs at fire.
- Defending mages may use the lanterns to strike out. Attacking mages have their own work: shield the ram, freeze the moat, hide a column in fog, quiet the lanterns one by one.

A powerful mage is worth as much as ever, but as the person who makes the breach possible.

### What a siege is like for you

**Attacking:** scout the flaw, escort timber, raid at night for lanterns, duel the captain who comes out to insult you, talk to the smuggler, persuade the Marshal not to storm yet, lead the hope.
**Defending:** slip in past the ring, find who is hoarding grain, stand a night on the wall listening for digging, keep two frightened captains from surrendering, ride for relief, hold one stair.

**Away from you:** each siege tracks ring, stores, works, wall, wards, and the Will and Heart inside. Commanders pick actions by their character. You arrive to whatever state it has reached. **Feeds:** trade, hunger, refugees, rebellion, renown, trails.

## Morale

**[new]** Morale exists at three levels, and each pulls on the others.

- **Nerve**, a squad in a fight, from second to second. Losses, being flanked, fire, monsters and a fallen captain lower it. Shoulder-to-shoulder ranks, a near banner, high ground, a good sergeant and you raise it.
- **Heart**, a host, from day to day. Pay, food, weather, victories, distance from home, trust in the commander.
- **Will**, a settlement, from week to week. See [rebellions](03-factions.md#rebellions).

A squad's Nerve moves through states you can read from posture and sound, with no bar needed: **eager, steady, wavering, breaking, routed**. Wavering men bunch up and look behind them. Breaking men give ground. Routed men run, throw away shields, and can be ridden down, captured or **rallied**.

- **Panic spreads** along lines of sight, and so does courage.
- **Most battles end by breaking, not dying.** Fewer men die, more are captured, and both can be bargained over later.
- **Fear is not the same for all.** Dawnsee zealots will not run from fire. Drakhan hosts fear shame more than death. Militia defending their own street are braver than any knight.
- **Your reputation arrives first.** An enemy who knows your name may break early, or fight to the last if you do not take prisoners.
- **Orders have a cost.** Drive a tired host to one more assault and Heart falls, whatever the result.

## The forlorn hope

**[new]** The *forlorn hope* was the real name for volunteers who went first into a breach. In a siege or big battle, plant your standard and call for one.

1. **Call.** Nearby squads answer according to their Nerve, your Command, and what is known about you. A hero who brought the last hope home gets veterans. One who left them to die gets nobody.
2. **Choose the job.** Each is a real thing in the battle:

| Objective | If it works |
|---|---|
| Open the gate winch | the whole army comes in |
| Hold a breach until the next wave | the assault does not stall |
| Quiet a ward-lantern | your mages can reach that quarter |
| Burn the engines or the ram | the assault loses its key |
| Fire the granary | hunger does the rest within days |
| Take the captain | his men waver at once, and he is worth a ransom |
| Seize the banner | the place's boon flickers for both sides |
| Bring out the wounded | they live, and everyone sees it |

3. **Lead.** Simple commands on one wheel: *with me, hold here, shields, loose, go now, fall back.* Volunteers act with sense by themselves **[extends the current soldier behaviour]**.
4. **Pay.** Men you take leave a hole in the line, and the battle feels it. If you fail, the place you took them from may be what breaks.
5. **Remember.** Survivors are named from then on. They may join you, tell the story in a tavern, or name a child after you.

Captains on both sides lead hopes of their own. You will sometimes be what stands in the way of one.

## Your retinue

**[extends]** Followers become people with careers. Today they have a type and a cost.

**Soldier ranks.** Rank comes from things done, not only kills.

| Rank | Reached by | Gains |
|---|---|---|
| **Green** | hired | basic orders |
| **Blooded** | surviving a real battle | steadier Nerve, a nickname |
| **Veteran** | several, or one terrible one | a chosen specialty |
| **Sworn** | a shared deed and a personal request fulfilled | a signature move, will not desert |
| **Legend** | one named act that others tell stories about | a small aura, a song, can lead without you |

**Specialties:** sergeant, standard-bearer, sapper, surgeon, scout, quartermaster, duellist, ward-breaker, horse-master, cook. A good cook raises Heart more than a good swordsman does.

**Company ranks.** The company as a whole grows: **Band** (up to 8), **Company** (20), **Banner** (45), **Free Host** (100). Each opens something: a camp with tents and a smith, wagons, a lieutenant who can take a contract without you, a reputation that enters negotiations before you do. Size stays limited by Command, and by what you can feed.

**They live with each other.** Followers have friends, grudges, debts, faiths, home towns they would rather not burn, and opinions about your orders. They ask for leave. They get wounds that change what they can do. They die for good, and the company buries them. A soldier from Greyford will help you find its flaw, or warn it.

**Away from you:** detached lieutenants run contracts through the same simulation as captains. **Feeds:** hopes, hamlets, city work, scars, crime.

## Captains

**[exists, extends]** Named commanders already win titles, hold grudges, get ransomed and change sides. They gain families, friends, houses to go home to, styles of command the player can learn to read, and duels between the lines. The emphasis moves from *what they feel about you* to *what the war made of them*: most of a captain's story happens in events you were not in. The [inspirations file](10-inspirations.md) explains why that also matters legally.

## The dead

**[new]** Every battle leaves its count on the map. Bodies unburied bring fever and wolves, and in some worlds something worse. Bury them, yours or theirs, and people notice. Fields where thousands fell become places, with ravens, relic hunters, widows, and later flowers. The journal keeps the total, in one plain line, for the whole war.

## Commanding more than yourself

Your influence on the war grows through trust, never through ownership:

1. hold a position with your company **[exists]**
2. lead a hope
3. be lent a squad, then a wing of a host
4. be named **Captain-General** for one campaign, with a plan drawn on the war table and commanders who may or may not follow it
5. command the hosts of several realms under the Common Banner

Commanders interpret orders through their own character. The war table is where grand strategy and role-playing meet: the pieces are people you have eaten with.
