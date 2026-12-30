# The Tenth Chair: Windows playtest

Extract the ZIP into a folder you can write to, then double-click **Playtest.cmd**. The game opens to its usual menu and keeps playtest saves under **The Tenth Chair Playtest**. The first time it starts, it copies the ones you had in **Banners and Boons Playtest**, which was the game's old name, and leaves those where they are. Choose **Market to Highland** to ride from Stencrest to Rohaven, or start any campaign.

- **F8** saves a screenshot and marks a good moment.
- **F9** flags a problem. It saves a screenshot and a copy of the campaign, pauses, and asks for a line about what went wrong. **Enter** keeps the note and **Esc** goes on without one.
- The game also takes a screenshot shortly after loading a campaign, about once per active minute after that, and on defeat. Automatic captures are capped at 60 per launch.

Each launch creates its own folder under **Reports**. It contains screenshots of the game viewport, the engine log, and a time-stamped event log with game state and frame performance. F8 and F9 also work in menus. In the menus **F9** has no campaign to copy, so it keeps only the picture and your note. When sharing a report, send the session folder and describe what you expected to happen. Everything is recorded locally.

**To go back to a problem,** drag its `.save.dat` file from the report folder onto **Reopen.cmd**. Opened by itself, **Reopen.cmd** goes to the newest one. The moment plays under a save of its own, so your campaign and the kept copy stay as they were. A moment kept in a battle opens beside that battle, one kept underground opens at the entrance, and one kept in defeat opens with you on your feet.

**What the event log says about your choices:** every panel you open with the answers it offered, the answer you picked, panels you left without one, and every **E**. On leaving a village, town or city, a `left` line lists what you used there, what you were offered and passed by (`passed_by`), and what was there that you never came near (`never_near`). The last line of a session adds it all up.

The engine log includes script and renderer messages. The event log includes the campaign seed and time, approximate world position, weather, battle state, on-screen messages, campaign events and performance samples. Screenshots can show the name you give your character.
