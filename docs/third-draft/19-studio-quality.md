# 19. Studio quality

No spoilers.

You asked how to get this close to what people expect from a studio. The uncomfortable answer is that size will not do it. We already have more country and more systems than most studios would dare. What a studio has is **finish**: somebody has stood in every spot and asked what was wrong with it.

So this chapter is about one evening of play, done properly.

## One evening

**The target.** A stranger who has never heard of the game sits down after supper. They are not asked to be patient. Three hours later they look at the clock and swear. The next day they tell somebody a story about it, and the story has a name in it.

Everything here serves that. Get one evening to that standard and the rest of the plan is worth doing. If we cannot, more content will not help.

**The evening** is the Stencrest country, from the ford at dawn to the first night's camp, and on through the first week. It is [the first slice](20-how-to-build-it.md#the-first-slice).

## The first ten minutes

| Minute | What happens | What they learn, without being told |
|---|---|---|
| 0:00 | Black. A fire. *You won't remember this. You were asleep.* | someone is telling this |
| 0:15 | [the ford](17-scenes.md#the-ford). The horse walks as soon as you press forward | how to move. That the first thing you say matters |
| 2:00 | up the lane. The bell. You can hear the fair before you see it | the camera. That sound tells you where things are |
| 3:00 | the town. A boy looks at your boots | that people see you |
| 3:30 | a loose horse, or a dropped purse, or a boy up a pole. Whichever you are nearest to | **E** |
| 5:00 | the archery stall. Three arrows for a copper | how to aim. You will need it in half an hour |
| 7:00 | somebody gives you a cushion with two pens on it | that you are important, and only for today |
| 9:00 | noon | that something is wrong with the world |
| 10:00 | you are holding the pens | that nobody is going to tell you what to do |

**No panel opens in the first ten minutes.** No name, no class, no map. You answer who you are as you go: the first person who asks your name gets it. The guard who says, "What can you do, then?" is the character screen. *Who is waiting for you?* is asked by a woman selling ribbons.

## A blow that lands

**[extends]** the combat, which has sound rules and no weight. A list to be tuned by hand and not by argument.

- **Everything stops for a twentieth of a second** when a hit lands. A heavy one, a tenth. A kill in a duel, a fifth. (There is nothing like this in the code now.)
- **You see it coming.** Every attack has a wind-up with its own shape. A third of a second at the least, longer if it hurts more.
- **You feel where it went.** Sparks for steel, dust for wood, nothing for a miss. The other person moves *from the place where you hit them*.
- **Your buttons are remembered** for a sixth of a second, so that you can press early.
- **Nobody attacks from behind the camera** without making a noise.
- **Three sounds to a blow:** the swing, the bite, and the person.
- **The end of a fight is an ending.** They sit down. They run. Someone says something. They do not fall through a list of animations and vanish.

**Done when** a person who does not play this kind of game hits a straw man ten times, for fun, without being asked to.

## A reason to come back

- **"Previously."** When you load a game, the old voice tells you where you were in three sentences, made from the last things in your journal. *You had got as far as the bridge. It was raining, and you had promised somebody a hen.* **[new]**
- **Going to bed. [new]** When you quit, there is no *Are you sure?* Whoever has the first watch at your camp looks round, and says:

> **"I have the watch. Go to bed."**

  And when you come back, the button does not say *Continue*. It says **I have the watch.** You will have heard that line two hundred times before the night when you find out what it means. It costs nothing, and I think it is the best single idea in this document.
- **Something is about to happen.** Every session should end with one thing that is due tomorrow. The simulation nearly always has one. The camp says it out loud.
- **Something to show people.** The [woodcuts](18-look-sound-voice.md#the-woodcut), with their wrong captions, save as pictures. Every player gets different ones. They will advertise the game better than we could.

## For everybody

Some of this is the law in some places, all of it is decent, and most of it makes the game better for everyone.

| | What we need |
|---|---|
| **Controls** | every key can be changed. Nothing has to be held down or hammered without a way to switch that off [\[1\]](#sources). A controller works for everything |
| **Reading** | three text sizes and a plain typeface. Contrast of at least 4.5 to 1 for normal text, and 7 to 1 in a high-contrast mode [\[2\]](#sources). No more yellow writing on grass |
| **Hearing** | subtitles with names, on from the start, and captions for sounds that matter: *[a bell, east, late]*. A mark at the edge of the screen for a noise behind you |
| **Seeing** | realms differ by shape as well as colour. A setting for less shake, less flash, no head-bob |
| **Finding your way** | *[Remind me where I was going](14-stories-between.md#the-journal-asks-questions)*, on by default. A real arrow for whoever wants one |
| **Difficulty** | separate for fighting and for the war, changed at any time, and never called easy. *I am here for the story* is a perfectly good reason to be here |
| **Hard things** | the game has war, grief and a child in it. Say so at the start, and let people skip a scene and be told what happened |
| **Time** | save anywhere, and close it anywhere |

### Thirty-five keys

Nobody can hold that in their head. A controller has sixteen buttons, so design for sixteen and the keyboard gets better too.

| | |
|---|---|
| left stick, right stick | walk, look. Click: crouch, lock on |
| the right-hand trigger and bumper | strike, heavy strike |
| the left-hand trigger and bumper | guard, and *hold for the six abilities* on the face buttons and the triggers |
| face buttons | **do** (everything that **E** does), jump, dodge, put away |
| directions | drink, horse, torch, company |
| two small buttons | the four books, the pause |

Speaking a word, giving orders, changing arrows and the loadout go into wheels.

### Hand-held

The Steam Deck is a good test for everything above. To be marked as verified, a game needs full controller support with the right pictures of buttons, text no smaller than 9 pixels with 12 recommended, and default settings that run well [\[3\]](#sources). If it is readable and steady there, it is readable and steady everywhere.

### Other languages

There is no hook for this in the code today, and every month that goes by makes it more expensive. **Move all the words into one place early**, even if we never translate a line.

- The word lists for made-up names need a version for each language.
- One pun carries the plot: [the first people's name](02-the-night-watch.md#what-haven-did-not-say). It has to be *solved* for each language and not translated. It can be done. Homer's translators have all had to do it. A translator should see that page before they agree a price.

## Fast and steady

| | Now | Aim |
|---|---|---|
| Built-in laptop graphics | 60 riding, 59 in battle, 47 at worst | 60, and never below 50 |
| Steam Deck, 800 lines | not measured | a steady 30, then 40 |
| An hour of the simulation | 8 to 10 ms, **150 at worst** | never more than 4 in one frame. Cut long jobs into slices |
| 24 hosts and not 16 | not measured | [measure before anything else](20-how-to-build-it.md#before-anything-else) |
| Start to playing | not measured | under 15 seconds, and a card worth reading |
| Crashes | none known | none in 50 hours of strangers |
| Saves | one format, a backup, a check **[exists]** | keep one real save from every version we give anyone, and open them all in the test suite **[new]** |

A stutter is a bug. It gets a row in the list like any other.

## Watching people

**No person has played this from beginning to end.** Until that changes, everything in all three drafts is an opinion, including mine.

1. **You, first.** One evening with [the playtest build](../../tools/playtest/README.md). It records what you did and what you rode past.
2. **Then five people** who will be honest, one at a time. Do not explain anything. Sit behind them. The hardest part is saying nothing.
3. **Write down three things:** where they stopped, what they said aloud, and what they asked.
4. **Ask two questions at the end:** *What happened?* and *Who do you remember?* If the answer to the second is "nobody", then we have more to do, whatever else went right.
5. **Fix three things. Get five other people.**

Five is not a small number here. The first five will all get stuck in the same place.

## The gap, honestly

| | Now | What people expect | Who can close it |
|---|---|---|---|
| **People to look at** | boxes with a face on | expression, weight, a walk | your eye first, then a sculptor for ten heads, then agents for the other three hundred |
| **Movement** | made by formula | a few hundred good animations | bought sets, and an animator for the thirty that matter |
| **Hits** | correct | satisfying | agents build it, **a person with a controller tunes it** |
| **Music** | none | forty good minutes | a composer. Nobody else |
| **Voices** | none | the great scenes | twelve actors |
| **Interface** | a prototype | invisible | agents, once somebody has drawn one screen properly |
| **Beginning** | a menu | ten minutes nobody forgets | agents build it, you judge it |
| **Story** | fragments | this | written here. Agents build it |
| **Sound** | very good for what it is | recorded | libraries, and somebody with good ears |
| **Balance** | measured by scripts | felt | people |
| **Finish** | uneven | every corner | the boring part. A list, and somebody walking round |
| **Trust** | tests, 177 of them | the same | **here we are already ahead of a good many studios** |

**What agents are good at:** systems, tests, long consistent writing, five hundred small variations, never getting tired of a list. **What they cannot do:** tell you if it is fun, if a face is moving, or if a joke is funny in the room. That is the scarce thing in this project, and it is *your* evenings. Spend them on judging and not on typing.

## Legal and honest

Only if it is ever to be shown or sold. None of this has been checked by anyone who does it for a living.

- **The name.** *[The Tenth Chair](README.md#the-name)* has not been searched, on purpose: looking for a name in public tells the public the name. Nor have the names of realms and people. Do that before anyone prints a shirt.
- **A patent to stay clear of.** Warner Bros. holds one on hierarchies of enemies that remember you (US 10,926,179). The second draft [already steers round it](../design/10-inspirations.md#a-caution-about-captains). Captains here are people with a job. Nobody gets promoted for having killed you.
- **Licences.** One file that lists every sound, font and model, where it came from and what it lets us do. The two recordings already have one. **[exists]**
- **Machine-made work.** Steam changed its form in January 2026. Tools used behind the scenes need no mention, and work made by AI that players see or hear does [\[4\]](#sources). A large part of this game's text and code was written by AI. **Say so, plainly, on the page.** People forgive that a good deal more easily than finding out.
- **Ages.** It has battle and grief in it, no gore and nothing sexual. The rating bodies have forms for that.
- **What it records.** The playtest build writes to the player's own disk and sends nothing. Keep it that way.

## What it might cost

I have two public price lists to go on and no quotes, so take these as shapes. *Everything built by us and by agents is at nought.*

| | On nothing | With a little | Like a small studio |
|---|---|---|---|
| **Music** | what a synthesizer can do. It will sound like it | one theme and ten small motifs, played by one good musician | the whole plan |
| **Voices** | text, and the first two words | the narrator, Berta and Hob | twelve people. Actors ask roughly $100 to $350 an hour [\[5\]](#sources), so perhaps $5,000 to $17,000 if each of them needs four hours |
| **Faces** | style A, by us | ten heads from a sculptor | the same, and thirty animations |
| **Languages** | English, but ready | one more | five. At $0.07 to $0.20 a word [\[6\]](#sources), 150,000 words is $10,000 to $30,000 for each |
| **Testing** | you and five friends | fifty strangers | people whose job it is |

**My advice is the middle column, and only after the first slice is good.** The single best place for the first money is one musician.

## If you ever want to show it

Let the first morning go free: the ford, the fair, noon, the first fight, the first night. It stops when somebody asks, *Who takes first watch?*

## Good enough

The slice is finished when all of these are true. Not most of them.

- [ ] Five strangers in a row played for more than two hours without being asked to
- [ ] Four of them could name two people in it a day later
- [ ] Nobody asked how to do something that the game had failed to show
- [ ] It ran at full speed on the oldest machine in the house
- [ ] It can be played from a sofa
- [ ] You could take a picture anywhere in Stencrest, at any hour, and not mind who saw it
- [ ] Somebody laughed
- [ ] Somebody went quiet
- [ ] It was just as good in three other worlds, with somebody else's river
- [ ] You wanted to keep playing it yourself

## What it must not become

- **Expensive.** Finish is mostly attention.
- **A reason to stop.** Do not polish what you may cut. One slice, all the way. Everything else stays rough until then.
- **Like everything else.** If a studio would sand off the turnips, keep the turnips.

## Sources

Checked on 29 December 2026.

1. [Game accessibility guidelines, basic](https://gameaccessibilityguidelines.com/basic/) and Microsoft's [accessibility guidelines for games](https://learn.microsoft.com/en-us/gaming/accessibility/guidelines).
2. The contrast figures are as given in Unity's [accessibility basics](https://unity.com/blog/video-game-accessibility-basics).
3. Valve, [Steam Deck compatibility](https://partner.steamgames.com/doc/steamdeck/compat).
4. Reports on the changed form: [Video Games Chronicle](https://www.videogameschronicle.com/news/valve-has-significantly-rewritten-steams-rules-for-how-developers-much-disclose-ai-use), [GamingOnLinux](https://www.gamingonlinux.com/2026/01/valve-tweak-steam-ai-disclosure-form-for-developers-to-clarify-its-for-content-consumed-by-players).
5. Backstage, [how much voice actors cost](https://www.backstage.com/magazine/article/how-much-do-voice-actors-cost-76993/). One seller's figures.
6. Allcorrect, [localization pricing](https://allcorrectgames.com/localization-pricing/). One seller's figures.
