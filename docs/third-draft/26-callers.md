# Callers

[Contents](README.md) · before this: [What it kept](25-what-it-kept.md) · the stories themselves: [The old stories](15-the-old-stories.md)

A destiny used to be something that you might notice. You drank in the right tavern, somebody told you a thing that did not fit anywhere, and if you did that five times it had a name. Plenty of people would play for a month and never know that there had been a story going on.

So now it comes and finds you.

## Somebody walks up to you

You are on the road, and somebody is coming the other way, and they do not go past. A fishwife puts a kettle down in front of you. A clerk asks if you know him, and is glad when you say no. A gravedigger has brought his spade in case you want to inspect it.

They say what they came to say, in four or five sentences. Then they wait. **[new]**

| When | What it is | How it feels |
|---|---|---|
| **The first odd thing** | somebody has seen something, and thought of you | small, and a bit funny, and it stays with you |
| **It has a name** | somebody who has lost something by it | they are past being embarrassed |
| **It moves** | somebody with a letter, a list or a warrant | they would like to know who is in charge |
| **Near the end** | the last one, and sometimes it is the thing itself | there is no "later" on this page |

That is four scenes for each of nine destinies, thirty-six in all. Every one of them has its own person, and they have all walked some way to get here.

Some of them do not come up to you on a road. A few are at your fire when you wake. One is a note. One is a bowl that somebody has used. The [old soldiers](15-the-old-stories.md) come after dark, and make no sound at all, and beg your pardon.

## What you can say

| | What happens |
|---|---|
| **Take it up** | It is yours. They tell you what they know, which is a thread for the board. From then on there is always one more person to ask, and you always know who and where: a line on the screen, an eye over the compass, and a mark on the map |
| **Leave it to the other one** | There is [another Freehand](../design/07-destinies.md) looking into it. You send them all that you have. They work three times as fast, they do it their way, and [what it was after](25-what-it-kept.md#what-each-destiny-was-after) will be theirs. You can change your mind for as long as it is not over |
| **Not now** | They go. It costs you something, and somebody else comes with the same thing two days later |

You can say *not now* three times to each. Riding off is a way of saying it, and so is shutting the page.

After the third time nobody comes to ask any more. It rises the next morning, and it is yours whether you like it or not.

## What it costs to say no

Every refusal brings it five days nearer, and touches something of yours. It is never your life, and it is never for good. It is a way of saying that this is about you.

| Destiny | What it might touch |
|---|---|
| The Far Sails | the boats stay in. A town that lives on fish goes short |
| The Hollow Magister | something that you did, and had not told the fire yet. It did not happen now |
| The Old Host | one of your company gets up in the night and walks off, in step. They are back in five days, with cold hands |
| The Reavers | your saddlebags. They leave the gold, mostly. They take the onions |
| The Red Fever | somebody in your company is ill, and the nearest town eats dark bread |
| The Double | your pay. Somebody has collected it |
| The Oathbreaker | how close together your company sits |
| The Soldiers' Kingdom | your purse. You are given a receipt |
| The Last Statute | your good name with the bailiffs |

And once it has begun to move, it does not stand still because you do. If six days go by without a new thread, it touches something again.

## When

A first destiny finds you on the second day. The great one of your world turns up in the first week. The third waits until about the tenth day, and the last of them only comes when the war is over.

They also move much sooner than they did. The Far Sails used to be seen in month five. Now it is about week nine, and a player who keeps sending people away can have the fleet in the bay in the second week. The large and small worlds draw four stories now, in place of three.

Two callers never come within thirty hours of each other, unless the second one cannot wait. Nobody comes while you are fighting, indoors, underground, in the water or already talking to somebody.

## When it is over

It used to end with one line in the corner of the screen. Now it stops you, and says how it came out: what was done, who did it, and what it is like there afterwards. If it was after something that you can hold, it says who is holding it. **[new]**

## The board

The [thread board](../design/07-destinies.md) is at the top of the journal now, and is called *What has come looking for you*. Each story says whose it is and what to do next. Look closely at one and you can take it up, leave it to somebody else, or read why it came to you in particular.

## Where it is in the code

| | |
|---|---|
| The words | `content/destinies.json` |
| When somebody comes, what the answers do, what to do next | `src/sim/callers.gd` |
| The person who walks up to you, and the page | `src/world3d/caller.gd` |
| The stories, as before | `src/sim/fate.gd`, `src/world3d/destinies.gd` |

## Not yet

Nothing on the first list is left:

- All of [the 22](15-the-old-stories.md) have callers of their own, except for the two that are people you meet anyway.
- Callers find each other. Once two of them have been to see you about the same thing, there is an inn with both of them at one table. The mason is going to remember the clerk's wife, and the clerk is going to remember the mason's tower.
- Somebody has been running after the wrong person for eleven days. It is about a roof. Play `story-small_wrong`.
