# 23. The rest, in order

Written on 28 December 2026. It covers what the other chapters plan and the code does not have yet, and the order I would build it in. [PROGRESS](PROGRESS.md) says what stands today. Claim a row on the [workboard](../WORKBOARD.md) before you start one.

## First: a person plays it

Nobody has played this from start to finish. Every number in PROGRESS comes from a script with ordinary reactions, and a script cannot say that it was bored, lost, or never noticed something. So the next step is a few hours with the [playtest build](../../tools/playtest/README.md), before more systems go in.

Four things to look out for, because only a person can answer them:

1. **Do you notice the ties between the hero and the war?** Go to a provincial capital and a city and see what you find without reading the help.
2. **What do you do in the first half hour**, and when do you first not know what to do next?
3. **Does the combat feel right**, on foot, mounted and in a big battle?
4. **Are there too many messages?** Many systems have been added since anybody last played, and each one talks.

What comes back decides the order of everything below.

## What the playtest build needs

**Rows 1 to 3 were built on 28 December.** How they work is in the [playtest README](../../tools/playtest/README.md).

I built and ran it on 28 December. Screenshots, F8, F9, the event log and separate saves all work. The build script failed under Windows PowerShell 5.1, which comes with Windows. That is fixed.

| | Gap | What to add | Size |
|---|---|---|---|
| 1, done | F9 marks a problem but not what it was. By evening nobody remembers | A one-line note after F9, which can be left empty, saved with the picture | small |
| 2, done | A problem cannot be opened again | Write a copy of the campaign beside the picture on F9, and a way to start from it | small |
| 3, done | The log knows where you stood, not what you did. It cannot answer question 1 above | Record each panel opened, each answer picked and each **E** pressed, and also which offers were in reach and passed by | medium |
| 4 | Script errors go to `engine.log` without a time, so they cannot be matched to a moment | Put them in the event log too, and take a picture at the first one | small |
| 5 | Samples leave out class, level, the open panel and what kind of fight it is | Add them to the context | small |
| 6 | A report is thousands of lines that only a program can read | One page at the end of a session: how long, where, what was used and never used, slowest moments, every F9 with its note and picture | medium |

Rows 4 to 6 can wait until the first reports have been read.

## Then, in this order

### 1. What the playtest finds

Broken things first, then confusing ones, then dull ones.

### 2. Cities and provincial capitals

This was asked for directly, and every piece leans on something that works already.

- **Guilds that hold streets.** *Built on 29 December, see [25](25-guilds-and-streets.md). Market days and stretchers are not tied to it yet.* Two guilds want the same quarter. Each has a hall, a colour and a price for its help. Who wins decides what the market day sells and who carries stretchers in a siege. Builds on `lanes.gd`, `quarters.gd`, `market_day.gd`.
- **Sittings you can attend.** At a provincial capital the council meets on a known day, whether or not you hold a seat. Listen, bring a witness, or carry a town's request in. Builds on `chamber.gd`, `court.gd`.
- **A Warden's own quests.** Three or four chains for each kind of capital, where the reward is a change on the map: a road, a garrison, a town that changes its mind.
- **A caught letter that says "hold"** tells the enemy where we are weak, and they act on it. Builds on `satchel.gd`.
- **Signposts** at crossroads that name what is worth the ride, and can be turned round.

*Done when* a player can spend an evening in one capital, and the war map looks different afterwards because of it.

### 3. The hero in a fight

- The Nightblade alone against towns (9 of 12), and the Captain against bosses without a company.
- Village raids are too safe at the lowest level.
- Weight, reach and stagger, tuned by hand with the notes from the playtest.

*Done when* `./balance.sh` puts every class within a few wins of the others, on more than four seeds.

### 4. Two openings with intrigue

*A Seal Divided*, then *The Broken Hearing*, as [16](16-council-seats-and-campaign-origins.md#campaign-integration-and-proof) asks. They need orders that contradict each other, a court that can be moved, and a realm that can split. *The Seat at Auction*, *The Winter Quorum* and *The Refuge on the Height* follow, once their charters give different results.

### 5. The thirteen missing stories

One of each kind first, so that every world has something new, then the rest. Bosses come with their story.

| Order | Stories | Why here |
|---|---|---|
| First | The Masked Regent (Regent), The Iron Ledger, The Empty Hands | they happen in courts and cities, and strengthen part 2 |
| Second | The Wild Hunt (Huntsman), The Prophet of Ploughs, The Bought Death | they fill the country between towns |
| Third | The Whole Crown (Sovereign), The Nation of One, The Tenant | they are large, and need the war to be settled |
| Last | The Long Quiet (Quiet), The Quarrel of Victors, The Grudge Court, The Reply | they need the others, or the end of a war |

Then the stories can braid together, and the Deep Truth can be written.

### 6. The war on water

River convoys first, because the rivers and supply lines are there. Then sea battles, landings, and a ship of your own.

### 7. A wider country

The Underways, making and faking maps, festivals and games to play at them, a home, courtship and an heir. Any of these can move up if the playtest asks for it.

### 8. The introduction and the tutorial

Last, on purpose, when what they teach has stopped changing.

## Along the way

- **Speed.** One hour of the simulation takes up to 150 ms at worst, which is a visible hitch. Spread it over frames.
- **Tests.** The full run takes about 17 minutes, and the long simulation tests run out of time when the computer is busy. Give each less to do.
- **Joining up.** `second-draft-bonus` exists on one computer only. It should be pushed, and then merged into `second-draft`, once somebody has played it.
