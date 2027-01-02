# Environmental audio review

[Production queue](README.md) · [Sound tasks S1–S5](sound.md) · [Audio tool instructions](../../tools/audio/README.md)

The first pass covers the existing audio system, with walking as the first player-reported problem. The player reported a strange walking sound. Code inspection found a three-metre step timer unrelated to the leg animation and a speed threshold that could suppress slow steps. Intended velocity also allowed steps while pushing into an obstacle. The replacement trigger follows each half cycle of the current procedural walk, requires actual horizontal movement, and reduces the gain of slow steps. Boot contacts are suppressed while airborne, riding or dodging. This is the current animation's contact approximation. New imported animation clips should eventually supply their own contact events through the same sound path.

The Sound connector has responded to a history lookup and generated the trial recordings. Their WAVs and matching source continuations have been saved locally. Godot audio editing and scripted checks work. Audacity 4's executable is present. Its GUI and automation interface have not been exercised. FFmpeg and ffprobe were absent from the command path during this review. Python bundled with Blender was sufficient to prepare the WAVs. No extra connector is needed for this pass. [FFmpeg's download page](https://ffmpeg.org/download.html) links ready-made Windows builds for future conversion and loudness batches.

## Full assault with the revised combat sounds

I listened to all 420 seconds of the seed 22 siege_mix capture with the new healing, spell, weapon and signal effects. The bot played at a 2.5x simulation speed setting. In battle time, the siege lines fell at 113 seconds, the gate at 278 and the city at 310. The attackers had 786 of 1,200 troops left, the defenders 155 of 621. Ownership changed to nation 0. The stereo master peaked at -3.54 dBFS. I monitored a mono fold-down, including the final bell and decay.

The same shout was conspicuous in the early fighting. At about two and six minutes of recorded time the crickets pushed forward against the impacts. The changes below followed this capture.

* A separate staged city breach produced a ram thud, splintering boards and a longer cascade of stone. Each collapse played once even with repeated refreshes.
* The 43.85 second battle loop now layers two takes. A clear night assault sample peaked at -9.71 dBFS. Crickets remained audible between hits. Wind, rain and insects recede with the number of engaged fighters nearby.
* In the staged test the city market was audible before the assault and its target level dropped to zero on attack. A separate environment tour retained ordinary market, forge and night sounds. Inn chatter and forge strikes are also suppressed for the settlement in battle.

## Follow-up combat listening

In a seed 22 opening assault the temporary playback trace counted 17 faith cues. Two started 57 ms apart, 33 and 30 metres from the listener. They coincided with the repeated upward whistle. The new shimmer has fixed resonances and a 350 ms interval between remote casts. The player's own cue bypasses that interval. The rising sweep is still available as a fallback if the recording fails to load.

Repeated opening assault recordings now separate blade movement, contact and incoming damage. The three padded strikes rotate without immediate repeats and a missing take keeps the whole set on synthesis. The review desk cycles the strikes on replay. Fire, ice and lightning have individual recordings with independent remote cast intervals. The updated bow and shield were also checked in an isolated Godot sequence alongside the command and reward cues. The complete siege described below predates this pass.

## Command, rewards and a complete city siege

The command cue now uses one short low horn call. The level cue uses a lower-pitched silver bell, also heard on victory. The two have independent repeat limits so a reward cannot silence a command. The original synthesized versions remain available automatically if loading fails.

I listened to the entire 426.4-second siege_mix capture from the first horn through the decay of the victory bell. Seed 22 used the knight bot with a 2.5x simulation speed setting. The game reported 355 seconds of battle time, with the siege lines cleared at 124 seconds. Attackers won at the city gate as defenders dropped to 154 of 621. Attackers had 613 of 1,200 left. The city changed from owner 1 to owner 0. The recording peaked at -1.75 dBFS.

The low horn came through clearly at the opening and in quieter stretches. The bell stayed audible against close attacks and the final ring decayed cleanly. A separate rising synthetic tone and frequent sharp impacts still stand out during sustained melee. The shared faith cue used by potions is a candidate for a separate listening test. The capture did not isolate its source.

## Live caravan and battle captures

The seed 77 trade test follows one entire accelerated bridge route. The first capture buried the running gear under water and wind. Raising the close wheel level and adding surface-dependent horse contacts brought the wagon forward. The latest delivery raised destination food from 15 to 67 and the wheel channel faded to zero. The recording peaked at -11.39 dBFS. This covers a moving escort on one route, with the listener kept beside the cart.

The seed 22 siege test samples the opening of an assault with 1,200 attackers, 621 defenders and up to 60 active fighters. The original recording contained 6,734 near-full-scale PCM samples across both channels. Counting samples at absolute value 32,766 or greater includes peaks as well as possible hard clipping. These are independent live runs, so attack timing and kills vary.

A distant battle recording replaces the synthetic combat loop when available. Direct strikes, nearby fighting, player damage and fleeing soldiers have separate timing limits. A plucked string sound and spacing between distant bow releases reduce volley noise. A master limiter catches coincident peaks at -1.5 dBFS. The final assault capture peaked at -4.59 dBFS with no full-scale samples. The crowd came through between impacts, though the command and level-up tones remained prominent. The [test commands](../../tools/audio/README.md) produce fresh local WAVs for listening.

## Follow-up mix

The game now uses separate steel, damage and padded impact envelopes. The new market, snow, puddle, hoof, wheel and bird recordings are listed in [the credits](../../assets/audio/CREDITS.md). Earlier findings below describe the baseline. The desk now has 51 cues.

The seed 77 field mix captured a town at 11 am with a staged wagon and triggered effects. The rattle sat behind the impacts, steel rang briefly and water had a clear droplet tail. Snow sounded soft and compact. The birds were deliberately called close at full gain for inspection. Ordinary distant calls use lower gain. This check does not cover a siege or a full caravan journey.

## S2 listening pass

I listened to short, peak-adjusted previews of all 50 Godot cues, the nine boot takes and excerpts of the three ambient trials. These previews help compare texture. They do not represent relative game levels. I also listened to seed 77 movement captures with ambience turned down by the test. The old grass sound repeated like a sharp pop. The new contacts have a soft scuff that stays audible at a walk and clears enough space for the next impact at a sprint. Stone has a short, hard tap and wood a lower, hollow knock. Those three surfaces now use the recordings, with no immediate repeats. An incomplete set falls back to synthesis for that surface alone.

Snow and shallow water both sound like short bursts of noise. Give snow a compressing crunch and water a trailing splash. The town bustle has a conspicuous buzzing pitch, and hit, hurt and knock are difficult to tell apart. The alternate fire has isolated ticks with little body. Keep the existing fire and test the alternate as an occasional detail. The alternate wind swells heavily and the falls have a bright continuous hiss. Check both in context over a full loop before changing them.

Run `review-audio.bat` from the project folder to compare all 50 existing cues. It opens a listening desk without starting a campaign. Select a cue, press Play, and switch between the current sound and the alternate. Grass, stone and wood each have three takes which cycle on replay. Cues without alternatives explicitly report that a candidate has not been made. The volume slider belongs to the desk and leaves saved game preferences alone. Save a decision and a note locally in `builds/audio-review/feedback.jsonl`. Notes include the cue, source, take, level and decision. Nothing is uploaded.

For a campaign comparison, use `play.bat -- --audio-candidates`. That selects the alternate wind, waterfall and fire for that session. Both modes use the recorded boots. The comparison switch is intentionally temporary while listening judgments are pending.

The queue below accounts for every current family. The [workboard](../WORKBOARD.md) remains the authority for claims. Check the current third-draft work before editing a shared hook.

| Family and current cues | Finding or current treatment | Work to claim next |
|---|---|---|
| Boots on grass, stone and wood | Three recorded takes per surface with synthesized fallback. | S2 check stone and wood in a busy street and an inn, then extend to nearby NPCs with distance and voice limits. |
| Boots on snow and water, generic `step` | Synthesized defaults. The generic step is also used for actions and interactions in several files. | S2 add separate snow, mud, shallow water and equipment detail. Audit generic step calls individually so opening a container does not sound like walking. |
| `hoof`, `hoof_stone` | Synthesized, with a random cadence. Planks currently use the stone hoof cue. | S2 split wood and stone and connect gait or animation contacts. Add harness, mount and dismount sounds. Keep walking boots and horse contacts mutually exclusive. |
| Caravan wheels and load | No dedicated wheel, axle or load sounds found in the soundscape. | S2 place them on actual moving wagons. Stop on arrival and destruction. Limit distant groups. Use speed, surface and cargo to drive the sound. |
| `rain`, `river` | Two credited recordings, with synthesized fallbacks. | S3 compare at the bridge, during flood and inside shelter. Retain the useful current recordings unless listening establishes a specific defect. |
| `cascade` | Current slowed river retained. A separate 25-second waterfall candidate is available. | S3 listen along the bank, at the pool and across neighbouring falls. Approve or reject the candidate before adopting it. |
| `wind`, `surf` | Synthesized defaults. Wind has an optional upland recording. | S3 judge the wind candidate, then distinguish open ridge, canopy, sheltered lane and shore without a constant loud wash. |
| `fire`, `deep`, `drip` | Synthesized. Fire has an optional sparse crackle candidate. | S3 retain silence in homes, place room fires and cave drips, and separate hearth, campfire and furnace. Review reverb and enclosure. |
| `lark`, `finch`, `thrush`, `cuckoo`, `owl`, `gull`, `crow`, `crickets` | Synthesized, with biome, hour, season, weather and danger rules. | S1/S3 replace the most distracting calls after listening. Add a few variants and believable intervals, including quiet periods. Preserve the rules that suppress inappropriate wildlife calls. |
| `bustle`, tavern alias, `anvil`, settlement `bell` | Synthesized. Some sources reflect time and distance, with little trade or occupancy detail. | S3 ground work in actual occupied buildings and supplies. Separate inn activity and market activity. Follow scarcity, curfew and siege. Coordinate third-draft retreat bells with their owner. |
| `fray`, `command` | Synthesized crowd and signal sounds. Combat intensity uses nearby actors. | S4 make distant fighting readable, control repetition, and distinguish command meanings. Preserve intended silences in the story. |
| `swing`, `hit`, `clang`, `bow`, `hurt`, `boom` | Synthesized core effects, largely through a two-dimensional pool with distance-based gain. | S4 distinguish a miss from contact, then materials and range. Place attacks in the world and bound overlapping volleys. |
| `thunder`, spell `fire`, `frost`, `storm`, `faith`, `shadow` | Synthesized. Thunder has a distance delay. Spell fire is separate from the campfire loop despite the shared name. | S4 review the strongest tonal or noisy effects. Keep impact timing and threat warnings clear through weather and battle. |
| `coin`, `level`, `click`, `pin`, `set`, `unlock`, `snap`, `knock`, `creak` | Synthesized interface and interaction effects. | S4 distinguish interface feedback from a physical door or lock. Keep interface cues dry and give world interactions an appropriate source. |
| Overall mix and accessibility | Master and environment levels exist. Ambient calls now release when muted and have a bounded count. | S4 add effects controls, a quieter dynamic range, optional sound captions and conversation ducking. Check mono and stereo, headphones and speakers. |
| Fixed and generic NPC speech | Still a separate undecided production choice. | Follow [the voice trial](voices.md). Environmental work does not require a TTS purchase or connector. |

Godot already supports buses and effects for routing this work. [Its audio bus documentation](https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html) describes the available routing and processing. Revisit FMOD or Wwise against an authoring or performance problem demonstrated by the same inn and siege. An additional audio editor connector has no demonstrated benefit for this pass.

The first implementation adds range fades before river, waterfall and fire boundaries, a short crossfade when a placed source changes by more than 24 metres, and a maximum of sixteen ambient calls. Source positions survive origin shifts. Ambient and effects randomness now use their own generators. The shelter bus finds its low-pass filter even if another effect precedes it. Imported resources are copied before loop settings are applied, and invalid recordings keep the working fallback. Candidate loops retain 48 kHz mono PCM16 data. Tests use each stream's actual rate.

The test instructions and final results live in [tools/audio/README.md](../../tools/audio/README.md). The rendered checks use the real soundscape with muted output. They establish event and signal behavior. Full ambient loop and crowded scene listening remain open.
