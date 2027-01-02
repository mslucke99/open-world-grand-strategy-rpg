# Made of parts

[Contents](README.md) · before this: [Callers](26-callers.md) · how it should look: [Look, sound, voice](18-look-sound-voice.md)

No spoilers. **A plan from 30 December 2026. Nothing on this page has been downloaded or built.**

Today every model in the game is drawn by code when it is needed. That gives you endless houses and rather stiff people. This page goes through everything there is to look at and says where a better one should come from.

## The idea

*Your idea: make the parts once, by hand or from free packs, and let code put them together in different ways.*

It is right, and the game half does it already. A house is a plan, a way of building, some colours and a lot of small things. A person is a body, a haircut, an outfit and two dyes. The combining is good. The **parts** are the weak half.

So we keep the machine and give it better parts.

| | What it means | Good for |
|---|---|---|
| **Borrow** | take a free one, clean it up, give it our colours | things nobody looks at twice |
| **Borrow and mix** | free parts, combined by code | crowds, rooms, streets, camps |
| **Ours and mix** | parts we make in Blender, combined by code | whatever has to look like this country and no other |
| **Ours, once** | one thing, made by hand | faces with a name, things you walk towards |
| **Code** | leave it as it is | anything that must fit the ground it stands on |

## The list

### People

| What | Where from | What code changes |
|---|---|---|
| **The skeleton** everybody shares | **Borrow.** Quaternius' universal one. All the movements below fit it | height, build, stoop |
| **Bodies**: man, woman, old, child | **Ours and mix**, on the borrowed skeleton | skin, build, age |
| **Ordinary heads and hair** | **Ours and mix.** Perhaps 8 heads and 10 heads of hair to begin with | skin, hair, brows, wrinkles, eyes |
| **Everyday clothes** | **Borrow and mix.** 62 separate pieces of fantasy clothing to start from | dye, wear, which piece goes with which |
| **Hats and coats of the ten realms** | **Ours and mix.** Three outlines for each realm | the realm's colours, the wearer's rank |
| **Armour** | **Borrow and mix** | colours, dents, what they could afford |
| **Faces with a name**: the [close circle](07-people.md#the-close-circle) | **Ours, once** | age. It is a three-year story |
| **People far away** | **Code**, as now | everything |

### Movement

| What | Where from | What code changes |
|---|---|---|
| Walking, running, sitting, falling, dying | **Borrow** | speed, a limp, how tired they are |
| Fighting | **Borrow**, then somebody with a controller tunes it | timing, so that a blow lands when the rules say so |
| Farm work, carrying, fishing | **Borrow** | what is in their hands |
| Eight walks you would know somebody by | **Ours, once each** | |
| Things to do with their hands: 21 now, 40 planned | **Ours.** The free sets are full of sword swings and short of people who wring a cloth | which hand, how fast |
| Riding | **Ours**, unless a free set turns out to have it | |

### Animals and monsters

| What | Where from | What code changes |
|---|---|---|
| **Horse** | **Borrow**, then reshape. Our own saddle and harness | coat, mane, markings, whose colours it wears |
| Wolf, deer, stag, cow, bull, donkey, fox, dogs | **Borrow** | coat, size, horns |
| Sheep, goat, hen, cat, rabbit | **Code**, as now. They are small, and there are many | |
| Skeletons | **Borrow and mix** | what is left of what they were buried in |
| Spider, wraith | **Borrow** if a good one turns up, otherwise **ours** | size, colour |
| Troll | **Ours and mix.** I found no free one I was sure of, and ours has a house | what it has picked up and is wearing |
| Old Toll, Orsane, the Magister and the Tidemother | **Ours, once** | |

### Buildings

| What | Where from | What code changes |
|---|---|---|
| **Walls, roofs, floors** | **Code**, as now. They have to fit the plot, and there are [twelve ways of building](24-notes-to-grow.md#5-buildings-from-all-over-the-world) that no free pack knows | |
| **Doors, windows, shutters, chimneys, brackets, balconies, steps** | **Borrow and mix**, for the plain ones | which, how many, paint, how crooked |
| The same, for each of the twelve ways | **Ours and mix.** Four or five pieces each | paint, wear |
| Shop signs | **Ours and mix.** A board, a bracket and a picture of the trade | all three |
| City walls, gates, towers | **Code** for the wall. **Ours and mix** for battlements, gates and hinges | the line of the wall, repairs |
| What each capital has at its top | **Code** now. **Ours, once** for any that disappoint | |
| Places for [the hand-made country](03-the-hallowmark.md) | **Ours, once**, when their plans are drawn | |

### Things

This is where borrowing pays best. There are forty kinds of furniture and a few dozen small things out of doors. Most of them are boxes, and nobody minds whose barrel it is.

| What | Where from | What code changes |
|---|---|---|
| Furniture | **Borrow and mix** | wood, cloth, wear, what is on it |
| Barrels, crates, sacks, pots, bottles, books, food, tools | **Borrow and mix** | colour, how full, how they are heaped |
| Carts and wagons | **Borrow and mix** | the load, the cover, a missing wheel |
| Market stalls | **Borrow and mix** | the awning, the trade |
| Weapons and shields | **Borrow and mix**: a blade, a guard, a grip, a pommel | metal, wear, whose arms are on the shield |
| Tents, siege engines, palisades | **Code**, as now. They have to stand on slopes, and be taken apart | |
| Ships and boats | **Ours and mix**: hull, mast, sail, paint | all four |
| Flags, washing, awnings | **Code**, as now. They move | |
| [The bands, books, glasses and stones](25-what-it-kept.md) | **Ours, once each** | |

### The land

| What | Where from | What code changes |
|---|---|---|
| Hills, rivers, roads | **Code**, as now | |
| Trees | **Code** now. Try **borrow and mix** for trunks and boughs, and keep whichever looks better | season, lean, size. They must still lose their leaves |
| Flowers, grass, bushes | **Code**, as now. They already know what month it is | |
| Rocks and cliffs | **Borrow and mix.** About 25 rocks go a very long way | size, turn, moss, snow |
| Ground, plaster, timber, stone | **Borrow** plain surfaces, toned down to suit | tint, wet, wear |
| Sky, weather, water, fire | **Code**, as now | |

## How far a few parts go

Say that we have 4 bodies, 8 heads, 10 heads of hair, 12 tops, 8 bottoms and 10 hats. That is 52 parts, and **307,200** different people before anybody has chosen a colour.

The number is a flattering one. Most of those people would look silly, and a good many would look alike. What makes a crowd worth looking at is the rules for choosing:

- **A person dresses for something**: their work, their purse, the weather, the realm, the year.
- **A house belongs to somebody.** The baker has the big table.
- **One thing is wrong.** One boot has been mended, or one chair does not match.
- **No twins.** If two people in a street come out alike, one of them is dealt again.

We are good at rules. That is most of what this game is.

## One look

This is the real danger. Six free packs in one room look like six games.

1. **Everything loses its own colours** and gets ours. Each part is marked instead: *this bit is cloth, this bit is trim, this bit is wood*. Code does the painting.
2. **Same amount of detail.** One of our people has about 1,100 triangles, and about 2,100 with a carved face. The free bodies have about 13,000. That is why we would borrow the skeleton and make the bodies.
3. **The knife.** Everything goes through one Blender script that gives it our flat facets and slightly uneven edges.
4. **A page of parts.** One picture with everything on it, side by side, looked at by you. Whatever sticks out goes back.

This depends on [how people should look](18-look-sound-voice.md#people). If you would rather have the second style there, more of the free bodies and heads can be used as they are.

## How it would fit

- **The builder learns one new trick.** It can already add a box or a barrel shape to a model. It would learn to add a part from a file, with a place, a size and colours. A house is still one model at the end, so it costs no more to draw.
- **Nobody else has to change.** Sixty-odd pieces of code ask for *a barrel here*. They go on asking, and get a better barrel.
- **If a part is missing, the old one is drawn.** So we can do this one shelf at a time, and the game works on every day in between.
- **People are the hard part.** A body with a skeleton is a new kind of figure, and dyes, weapons, wounds and hand movements all have to move over to it.

## Rules for borrowing

- **Only what has been given away completely** (the licence is called CC0). Our code is on a public page, so every file in it is handed on to whoever looks. "Free to use in a game" is not enough. Mixamo's movements, for example, seem to be fine inside a finished game but not to be passed on as files.
- **From the maker's own page**, never from somebody's copy of it.
- **Write it down on the day:** what, who, from where, which licence. One list for everything, next to [the one for sound](../../assets/audio/CREDITS.md).
- **Thank them in the credits**, although nobody has to.
- **Holy things stay where they are**, [as with the houses](24-notes-to-grow.md#5-buildings-from-all-over-the-world).

## Where to look

All of these say that they are CC0. I have read about them and have not opened a single file.

| Who | What | Notes |
|---|---|---|
| [Quaternius, base characters](https://quaternius.com/packs/universalbasecharacters.html) | 6 bodies on the shared skeleton | about 13,000 triangles each |
| [Quaternius, fantasy outfits](https://quaternius.com/packs/modularcharacteroutfitsfantasy.html) | 12 outfits in 62 pieces | made for those bodies |
| [Quaternius, movements 1](https://quaternius.com/packs/universalanimationlibrary.html) and [2](https://quaternius.com/packs/universalanimationlibrary2.html) | more than 120, and more than 130 | part of each set is free, about two thirds of the second. The rest is paid for |
| [Quaternius, animals](https://quaternius.com/packs/ultimateanimatedanimals.html) | 12, each with a dozen movements | two horses, wolf, stag, deer, cow, bull, donkey, fox, two dogs, and an alpaca |
| [Quaternius, medieval village](https://quaternius.com/packs/medievalvillagemegakit.html) | 304 pieces, 176 of them in the free version | for doors and windows rather than whole houses |
| [Quaternius, fantasy props](https://quaternius.com/packs/fantasypropsmegakit.html) | more than 200 | the first shelf to try |
| [Quaternius, nature](https://opengameart.org/content/stylized-nature-megakit) | more than 110 | 27 rocks among them |
| [KayKit, skeletons](https://kaylousberg.itch.io/kaykit-skeletons) | 4, with more than 90 movements | also some weapons and bits of armour |
| [Poly Haven](https://polyhaven.com/license) | surfaces and realistic models | the surfaces are the useful part |

## In which order

1. **One shelf.** Barrels, crates, sacks, pots and a table, borrowed, recoloured, in one inn. It is cheap, it cannot break much, and it answers the big question: *can somebody else's things look like ours?*
2. **Berta**, on the borrowed skeleton, with a body and a face of our own, beside the Berta we have.
3. **Look at both,** and decide how far to go.
4. Then furniture and small things. Then townspeople. Then the horse. Then soldiers, last, because there are the most of them and they have to stay cheap.

## The first parts

The first try went the other way round: our own parts, made by [scripts that run Blender](../../tools/blender/README.md), with nothing downloaded. **[exists]**

| Made | Where you see it | Triangles (before → now) |
|---|---|---|
| Barrel, crate, sack, stool, jug | Wherever the old ones stood, in every town and house | a barrel about 200 → 844 |
| Berta: head, coat, cloak, hands, boots | On her gate, and wherever else she turns up | about 2,000 → 6,000 |

| What it showed | |
|---|---|
| Blender's shapes arrive in the game the right size, facing the right way, and keep our paint | The game names the colours, so one part can be many barrels or many people |
| Her walk, hands and eyelids needed no changes | The pieces hang on the joints that were there already |
| A capital draws at the same speed | It has 29% more triangles. Measured once, on one computer, standing still |
| A face needs smooth skin and even spacing | Hard facets, as on everybody else, made streaks across her cheeks |
| A script is good at barrels and fair at faces | A face sculpted by hand would be better than this one |

**Later the same day, a detailed set** beside the first one, for Balanced and Rich graphics; Light keeps the first. Barrels went from 844 triangles to about 1,800, Berta from about 6,000 to 23,600: a cape that takes in her shoulders, a waist, folds, a plait, and lips, brows and eyelids of her own. Both sets have soft shading worked out in Blender, which costs no triangles. **[exists]**

What it costs, detailed against plain, on one computer, standing still or in one siege:

| Where | Pictures a second | Triangles |
|---|---|---|
| The largest capital of seed 77, from above (three runs) | 37 to 42, against 44 to 45 | 3.2 million, against 2.1 |
| The second capital | 45 to 52, against 46 to 55 | 2.6 million, against 1.8 |
| A siege of a city, about 60 fighting (one run of each) | 52 to 61, against 57 to 62 | not counted |
| The slowest hundredth of frames in the first view of that siege | 26, against 34 | not counted |

### The rest of the shelves

The order above was followed, but with our own parts instead of borrowed ones. Everything here is drawn at Balanced and Rich; **Light draws it all in code, as before.** **[exists]**

| Made | What is in it | Triangles, about |
|---|---|---|
| The household | 33 things: the furniture a house plan asks for, and what stands on a table | 300 to 3,500 each |
| Everybody else | garments, limbs, heads, haircuts and hats, put together by the old rules. Berta's face serves all of them | a person 4,500 |
| The horse | head, mane, jointed legs, saddle and bridle; a war horse's cloth and steel | 8,000 |
| What people hold | swords, daggers, axes, bows, staffs, shields and books in three grades; spear, lance, club, arrow, hoe, rod | 200 to 1,300 |
| What they fight | wolf, cave spider, skeleton, wraith, troll | 4,000 to 9,000 each |

Nothing moves differently. Each set hangs on the joints that were there, so no walk, blow or gallop was rewritten.

What these five sets cost at Balanced graphics, with them and without, on one computer, the two taken in turns:

| Where | Pictures a second, with | without |
|---|---|---|
| A siege of a city, average of three views (three runs, against four) | 52 to 55 | 53 to 59 |
| The largest capital of seed 77, from above (two runs each) | 36 to 37 | 36 to 38 |
| The first large town of that world | 43 to 51 | 47 to 55 |
| The other four places | 51 to 60 | 51 to 60 |

One more siege run with the new sets stalled when the computer went to sleep, and is left out. In two of the siege runs without, the household and the monsters stayed in; neither is on a battlefield.

The capital has 4.1 million triangles against 3.2 million, yet draws at about the same speed. The siege and the large town may be a few pictures slower, but one run differs from the next by as much as that. A weaker computer has Light graphics, which draws none of these.

**Since then** the same was done out of doors and below ground: carts, stalls, tents, siege engines, the trader's ship, the small beasts, camp things, dungeon things, shrines, and the last furniture that was boxes. **[exists]**

### Trees

There are hundreds in sight, so they were measured first. Detailed trees everywhere cost 4 to 6 thousandths of a second a picture, which is too much. Detailed trees only near you cost far less, so that is what the game does: every tree within 27 metres is a detailed one. **[exists]**

| Where, at Balanced on one computer | Before the new plants | Now | Of that, what is close to you |
|---|---|---|---|
| A thick wood | 10.5 ms | 13.3 ms | 2.5 ms |
| A meadow with a few trees | 12.6 ms | 14.0 ms | 1.5 ms |

These are the graphics chip's share, measured with other programs running. A whole picture takes about 1.5 ms more, and it may take 16.7 ms to keep 60 pictures a second. In a battle the small plants are detailed only within 8 metres, because a battle has nothing to spare. In the middle of a siege that leaves about 57 pictures a second, where it was 59 before the new plants, and 73 outside a quiet town, where it was 83 (`--play=crowd --case=1.0 --look=1`). Light graphics has none of them. Repeat it with `--play=trees --look=1 --quick`.

Still drawn only in code: trees and plants further off, and the four with names at the end of long roads.

### Plants

Every kind of country has plants of its own, and most of them come up in patches and have a season: bluebells and anemones in the woods in spring, poppies and daisies in the meadows in summer, heather on the moor. There were 20 kinds and there are now about 50, trees included. **[exists]**

- **Two drawings each.** A plain one for far away and for Light graphics, a detailed one within 16 metres of you (27 for trees).
- **A little at a time.** Changing plants as you walk is spread over several pictures, so that nothing stutters.
- **More to find.** A copper beech among the beeches, a white foxglove, a snow-white hawthorn.

Still to try: a borrowed skeleton, so that people bend as well as swing, and a borrowed shelf beside ours.

## Not known yet

- Whether borrowed things can be made to match. Step 1 is there to find out.
- What two hundred people with skeletons cost to draw. The game [runs at 59 pictures a second in a full battle](01-what-we-have.md) now, so there is nothing to spare.
- Whether the free sets include riding.
- How big the game gets. Our own parts now take 15.5 MB, 14.6 of it the detailed set.
