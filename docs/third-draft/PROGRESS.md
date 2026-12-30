# What is built

The third draft, piece by piece, on the branch `third-draft`. A line is only marked **done** when it is in the game, a test covers it, and the design page it came from still tells the truth.

| Piece | From | State |
|---|---|---|
| Lore of the three relics | [25](25-what-it-kept.md) | done |
| Bracelets, amulets and long books in play: eight ways to come by one, waking, pairs, watches, what an army gains, libraries, laying a glass down | [25](25-what-it-kept.md) | done. [What was decided on the way](25-what-it-kept.md#as-it-was-built) |
| First watch: who sits up, what you tell the fire, what your company tells it about you, and what it tells you back | [08](08-until-relieved.md#the-most-ordinary-question-in-the-genre), [02](02-the-night-watch.md) | done for camps. Inns and hearths come with stage 1 |
| How the land sleeps, county by county | [03](03-the-hallowmark.md#how-the-country-sleeps) | done: battles, unburied dead and running glasses wake it, watches settle it, and a land that sleeps badly gives less |
| Words in files of their own, and a picker that never repeats itself in a season | [18](18-look-sound-voice.md), [20](20-how-to-build-it.md) | done. Relics, what you tell the fire, mates and mornings use it. Older lines move over as their scenes are rebuilt |
| A new name, with old saves carried over | [README](README.md#the-name) | done |
| "I have the watch. Go to bed": the goodnight, the button on the title page, and three sentences about before | [19](19-studio-quality.md#a-reason-to-come-back) | done |
| A checker that reads every word under `content/` | [18](18-look-sound-voice.md#words) | done: months, weekdays, young words, costume words, long dashes, and speeches over 120 letters |
| A screen that empties itself. Hold Alt to look round, and places have their names written on the country | [18](18-look-sound-voice.md#on-the-screen) | done, with a setting to keep it all there. The four books are still panels |
| Destinies that come and find you: 36 scenes, three answers, what a refusal costs, one line on the screen, the compass and the map, and an ending that stops you | [26](26-callers.md) | done, for the nine destinies that are in the game |
| Carved people: heads that turn, eyebrows, eyelids, elbows, and twenty things to do with their hands | [18](18-look-sound-voice.md#people) | done. The second of the three styles was taken without asking, so that work could go on. It can still be changed |
| People and scenes as files, and a home found for each of them in any world | [20](20-how-to-build-it.md#words-people-and-places-as-files), [24](24-notes-to-grow.md#3-people-a-great-many-and-a-few) | done: sixteen people. Tests `cast_files`, `ten_worlds`, `telling` |
| Talking: answers by number, scenes you can walk out of, and nine minutes with Berta | [17](17-scenes.md#nine-minutes) | done |
| The ford before dawn, and eight bells at noon | [08](08-until-relieved.md#prologue-the-last-fair), [17](17-scenes.md) | done, up to the moment the peace breaks. The bell, the bridge and the first camp are still to come |
| Hosts made of companies from real villages | [10](10-battles-with-a-reason.md) | done. The war comes out much as it did: shares of the map close, casualties within a tenth except on one seed, where they differ by an eighth |
| Battles with a reason, pushes and lulls, and hinges | [10](10-battles-with-a-reason.md#hinges) | reasons and pushes done. Four hinges of twelve |
| The night before: company fires, ten things that happen at them, and what a promise does the next day | [10](10-battles-with-a-reason.md) | done. Play `fires` |
| The morning after: seven things, three of them at a time, until noon. And a dog | [10](10-battles-with-a-reason.md) | done. Play `morrow` |
| Eight posts on every wall, with names, keepers and grievances | [11](11-cities-that-fight-back.md) | done. Test `posts`, play `towers` |
| Ten great defences, one to a city, each with an answer | [11](11-cities-that-fight-back.md) | done. Test `greats`, plays `great-fire` and nine more |
| Bells for falling back, and a storm that fails but keeps the ditch | [11](11-cities-that-fight-back.md) | done for the lines a city has now. Test `half_storm`, play `bells` |
| Seven more questions round the model | [11](11-cities-that-fight-back.md) | done. Test `ring` |
| Things to read: 73 pieces in fourteen hands, a picture book with twelve woodcuts, stones, doors, chalk, a board in every town, and a journal that keeps what you have read | [16](16-the-library.md) | done. Test `library`, play `reading`. The log, the captain's letters and the songs with tunes come with their acts |
| The printer's sheet, every fourth day, made from the real news and right one time in five. Its corrections are true | [16](16-the-library.md#broadsides) | done |
| Who is waiting for you to come home, and what they write | [07](07-people.md#who-is-waiting-for-you) | done: the question, a home in a real village, and 14 letters. They do not turn up in person yet |

## Twenty-four hosts, measured

Sixty days of war with nobody playing, two worlds for each row, three realms. The first number is the first world, the second the other.

| Hosts | Milliseconds for a day | The worst hour | Places taken | Battles in the field |
|---|---|---|---|---|
| 16 | 248, 238 | 110, 144 | 86, 89 | 50, 64 |
| 20 | 290, 284 | 124, 164 | 110, 124 | 70, 32 |
| 24 | 281, 267 | 149, 137 | 121, 112 | 63, 64 |
| 30 | 297, 291 | 121, 212 | 106, 119 | 81, 40 |

A day lasts ten minutes, so 24 hosts cost nothing anyone could notice. They do take a third more places. **Not measured:** a siege you are standing in, with 24 hosts on the map.
