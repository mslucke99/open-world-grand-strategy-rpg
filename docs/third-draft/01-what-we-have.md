# 01. What we have

No spoilers.

A third draft should start by being honest about the second. This one is good. It has more working parts than many games that cost money. It is also, still, a very clever box of parts, and a stranger who opened it would admire it for an hour and put it down. This chapter says what is worth keeping, what gets in the way of what, and what is not there at all.

## What it is today

An open country with 166 towns and villages, 58 hamlets and three realms at war, and now and then a fourth, when a county has had enough. It runs as a real simulation: hosts eat, roads carry, councils plan, prices move. You walk about in it as one person who may not own land. You can fight in the battles, sit in the councils, pick the locks, carry the letters, open the graves, and cross the sea to a second continent. It is about 48,000 lines of GDScript written over 171 commits. Everything you see is drawn by code. The only recordings in it are some rain and a river.

Facts about it that matter for what follows:

| | Now |
|---|---|
| People who have played it from start to finish | none |
| How it runs, on a laptop's built-in graphics | 60 frames a second riding, 59 in a full battle, 47 at the worst place measured |
| Music | none |
| Voices | none |
| Ways to play it | keyboard and mouse. About 35 fixed keys. They cannot be changed |
| Settings | graphics level, two volumes |
| Languages | English, with nothing prepared for a second |
| Typeface | the one that comes with the engine |

## What must not get broken

1. **The war is real.** Things happen on the map because of supply, distance and temper. Whatever story we tell has to ride on top of that and never fake it.
2. **You can lose, and go on.** Defeat costs time and other people, never the evening.
3. **You may not own anything.** The [Statute](../design/02-lore-and-government.md#the-statute-of-empty-hands) is the best rule in the design. It explains why you walk, and why they let you in.
4. **News has legs.** It travels at the speed of a horse and gets there wrong.
5. **People get on with it.** They work, sleep, go to market and hold a grudge.
6. **Choices are in the world.** You ride somewhere. You do not press a button on a map.
7. **It is funny,** when it is. *He would rather be elsewhere.*
8. **It runs on a laptop.**

## What is in the way

I have tried to say this as a player would, and not as one of the people who built it.

- **It all talks at once.** There are 340 places in the code, in 43 files, that put a line on the screen. Each is good. Together they are an inbox.
- **It has a great many people and nobody I know.** Every guard has a name and a trade and a bed. I could not tell you about one of them the next morning.
- **It has 22 plots and no story.** A destiny happens and then another happens. Nothing that I did in the spring is waiting for me in the autumn of the next year with its hat on.
- **The realms are three sets of rules.** It would not feel different to wake up in one or another.
- **The battles are about nothing.** They are fair, lively, and between two numbers.
- **A city is a ring with a square in the middle,** and defending it is a list of jobs. [You said so.](11-cities-that-fight-back.md)
- **Faces.** Everybody is made of blocks and is looking slightly past me.
- **I do not know what to do in the first ten minutes,** and then I know eleven things to do.

## What to do with each part

**Keep** means leave it alone. **Deepen** means the third draft builds on it. **Merge** means that two or more things become one and there is less code at the end. **Retire** means take it out of the authored world. It stays in the generated ones.

### The war

| Part | | What changes |
|---|---|---|
| Realms, wars, supply, seasons, peace | **deepen** | ten realms in place of three. [04](04-ten-realms.md) |
| Hosts | **deepen** | made of companies from real villages. [10](10-battles-with-a-reason.md#armies-are-made-of-villages) |
| Captains, rivalries, dissent | **deepen** | they are the ones who choose at the hinge when you are not there |
| Live battles, morale, formations | **deepen** | rushes and rests, a reason, a hinge |
| Sieges: the ring, the hope, street fighting, siege jobs, keys, relief, breach | **merge** | five or six separate siege systems become one model of a city that everyone reads from. [11](11-cities-that-fight-back.md#the-arithmetic) |
| Letters, satchels, dispatches, lookouts, summons | **merge** | one post. Each message has a sender, a road and a time |
| The Congress | **deepen** | a chair for everyone who has to live with it. [13](13-making-the-world.md#writing-the-peace) |

### Cities and people

| Part | | What changes |
|---|---|---|
| Guilds, brotherhoods, wardens, ward elders, orders | **merge** | one record for every power, and one page for the player. [05](05-powers-without-crowns.md) |
| Quarters, lanes, market days, strikes, intrigue, unrest | **keep** | they get faces and somebody to blame |
| Houses, locks, the watch | **keep** | the best new thing in the last round. A house says who lives there |
| Councils, seats, charters, the keys of a city | **deepen** | each [capital has a door](14-stories-between.md#in-the-capitals) only a person can open |
| Townsfolk | **deepen** | five memories, and three hundred people written by hand. [07](07-people.md) |
| Fair | **deepen** | it becomes the prologue |

### Country

| Part | | What changes |
|---|---|---|
| Map maker | **deepen** | it comes first, and [its worlds should feel alive](24-notes-to-grow.md#2-generated-worlds-that-feel-alive). Later we use it once more, by hand. [03](03-the-hallowmark.md#one-authored-world) |
| Terrain, weather, rivers, animals, tracking | **keep** | |
| Barrows, caves, ruins, delves | **deepen** | fewer. Each belongs to somebody |
| Marvels, landmarks, hidden pages | **deepen** | they turn out to be true |
| Hamlets, founding, resettlement | **deepen** | [13](13-making-the-world.md#the-people) |

### You

| Part | | What changes |
|---|---|---|
| Ten traditions, six ability slots, builds | **keep** | tune, do not add |
| Company, comrades | **deepen** | they talk to each other |
| Reputation in four parts | **keep** | with [three words](09-choices-that-come-back.md#three-words) on top |
| Contracts taken at a hall | **retire** | somebody asks you, for a reason |
| Journal and thread board | **deepen** | [it asks questions](14-stories-between.md#the-journal-asks-questions) and never gives orders |

### The big stories

| Part | | What changes |
|---|---|---|
| Destinies, drawn at random | **retire** from the authored world | [each has a place in it](15-the-old-stories.md). Generated worlds keep the draw |
| The Second Age | **deepen** | it is shaped by the ending. [22](22-other-tellings.md) |
| Kethra | **deepen** | someone else's country at last, and not ours in a hat. [21](21-kethra.md) |

If the merges are done properly there will be less to maintain after the [first stage](20-how-to-build-it.md#stage-by-stage) than there is now, and about a third as many messages.

## What the code already knew

While I was working out the story I kept finding that it was already in there. I did not plan any of these. They were written by several hands, over months, for other reasons, and I looked every one of them up.

| What the game has today | What it turned out to be good for |
|---|---|
| A year of 96 days | a night for each, and somebody to stand it |
| Place names that end in -dale, -fell, -reach, -holt, -burn, -mere, -crest, -haven, -wick and -hollow. In world 4242, 79 places out of 166 | ten people |
| Exactly nine places where *a monastery stood here first* | nine books |
| Nine *settled by veterans of a war nobody won, on land nobody wanted* | a pun I did not expect |
| Rohaven, where the first ride ends: *A mining place. The old levels run further than anyone admits* | a wall |
| Villages far inland that were *built above the only shingle where a boat can be pulled up in a gale* | the sea used to be somewhere else |
| Every marvel, twice: one in the north, one in the south | two ships |
| Three omens: *The sea is lower there, he said. It has been lower every year since his grandmother.* A widow who *sings something with a line missing*. A chart of our coast with one word on every harbour: *please* | a neighbour, leaning. A song. A captain |
| The boss Marshal Orsane, whose only weakness is the wording of an order: *Until relieved* | everything |
| An army of the dead that rises on about day 130, whatever you do | they have run out of people |
| Soldiers get 35 per cent of a boon. The books call it *the common third*. Nobody has ever said where the other two go | a hand, a hearth and a chair |

I take that as a good sign. **The third draft adds very little to this world. Mostly it says what it was about.**

## What a studio would have that we do not

It is a long list and [it has its own chapter](19-studio-quality.md). In one line each:

- somebody who has never seen the game before, sitting in front of it, saying nothing
- music
- a face
- a hit that you feel in your hands
- a beginning
- a reason to come back tomorrow
- a way to play it from a sofa, or without good eyesight, or in Portuguese
- and an end

The first one is free, and it comes before anything else in this whole plan.
