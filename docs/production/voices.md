# Should the country speak?

[Production queue](README.md) · [Casting and line selection](../design/19-voices-and-sound.md) · [Sound production](sound.md)

**Recommendation for the first playtest** — finish the text performance, then audition a small optional pack of prepared clips. Keep the silence if it plays better. Try modern neural text-to-speech (TTS) offline alongside human takes. Spend time on live generation only if players actually miss hearing variable reports or want text read aloud.

There are two choices. **Who performs** a line can be a person or a synthetic voice. **When it is produced** can be before shipping or while the game runs. An offline TTS performance can be directed, chosen by ear and shipped exactly like a recorded performance. A player can still play the whole campaign offline.

| Option | Where it could win | Cost or failure to test |
|---|---|---|
| Text, expressions, surroundings and purposeful silence | Private reading pace, names, letters, choices and changing political details | A player looking at the gate could miss a warning. Test captions, readable holds and the journal. |
| Manually prepared clips | A few important scenes, directed reactions, an actor's timing, or individually generated and selected takes | Recording, retakes, matching later sessions and updating every language |
| Batch neural TTS during development | Auditioning a full scene quickly, recasting prototypes, approved short lines in many variants | Samey delivery, wrong emphasis and place names. Count rejected takes and review time. |
| Local neural TTS during play | Optional reading of genuinely variable, already authorised text | Installation size, startup, memory contention with a siege, cut-off lines, pronunciation and machine differences |
| Hosted TTS during play | A comparison if a local test leaves a specific need unmet | Network delay, outages, ongoing cost and sending player text elsewhere. Defer this path. |
| Professional cast later | Recurring roles and scenes where relationships or restrained delivery matter | Scheduling, direction, continuing rights and pickups after script changes. Replace clips under the same IDs. |

## V1 · A twelve-cue audition

Start as a writing and testing task on `third-draft`. Inspect `content/people/berta.json`, `src/sim/people.gd`, `src/sim/telling.gd`, `src/world3d/talk.gd`, `overheard.gd` and `src/ui/speech.gd`. Preserve the two parts of a greeting as distinct utterances. The identifiers below are proposed where the game does not yet have them.

| Cues | Context | Direction and check |
|---|---|---|
| 1–2 | Berta, `b_first`, both sentences in sequence as authored steps | Give the order by habit, catch herself, introduce herself. Keep the stumble. Test a walk-away during the second step. |
| 3–4 | Berta, `b_wet` and `b_hungry` | Underplay the joke in the rain. Let hunger come through during a blockade. Compare the same cast on separate days. |
| 5–6 | Berta, `b_siege_night` and `b_dead` | Listen to the camp beyond the wall. In the latter say only “Halt.” Keep the following stage direction silent. |
| 7–8 | `guard.gate.flood_wait` and `merchant.market.low_stock` from the [pilot script](../design/19-voices-and-sound.md) | Use different pool voices. Check that the bridge is closed or supplies low before selecting the cue. |
| 9–10 | `watch.messenger.late_report` and `breach.resident.relief_arrived` | The messenger cannot know a host's current position. The resident reacts only to an actual delivery. |
| 11–12 | Proposed paired calls for one generated driver at the bridge | “Mind the wheel.” on the approach, “That's the last sack.” after unloading the final sack. Test an intercepted wagon where the second cue must never fire. |

Use a small fixture for missing encounters. Identify which cases can be played in a real campaign and which were staged. Add a **silent control** outside the twelve cues for a changing place, price, quantity and report time. Test it again with the optional reader. Do not rewrite game events just to trigger an audition.

## V2 · One optional playback path

Depends on V1. One agent owns `Telling` and `Talk` hooks. Another can build a clip resolver against a fixture. Proposed files are `content/voice/` for public manifests, `assets/audio/voice/` for distributable clips, and `src/world3d/voice_player.gd` for playback. A sample entry for the first step follows.

```json
{
  "line_id": "berta.b_first.halt",
  "subtitle_key": "berta.b_first.halt",
  "cast_id": "fixed.berta",
  "language": "en",
  "delivery": "habit_then_apology",
  "script_revision": 1,
  "take": null,
  "asset": null,
  "mouth_cues": null,
  "approval": "text_only"
}
```

- Attach a stable utterance ID at the source step. Preserve existing conditions, including the third element of dialogue arrays. Validate unique IDs, correct speaker, reachable triggers and the selected language. Never derive identity from translated prose or array position. Store a reviewed text fingerprint with a take. A changed line goes back to text until reviewed.
- Keep the script and subtitle authoritative. Let `Talk` emit one start and one cancellation per line, including remarks. `Speech` can redraw every frame without retriggering sound. The voice player consumes only the resolved cue and speaker. It has no power to set facts, grant rewards, pick an answer or advance time.
- Always show the complete text immediately. Fit approved clips inside the existing reading window by directing shorter takes. If a scene needs more time, edit the authored pacing for every mode and recheck timed choices. Never start a choice clock while a required line is still playing. Skipping, walking off, loading, speaker loss or a scene cut cancels sound and resets the face. Drop late results by utterance token. Preserve pause and resume.
- Play nearby conversation above passing chatter. Keep critical warnings audible and captioned. Keep asides, stage directions, private thoughts, unchosen options and silent story beats out of character speech. A separate optional screen reader can read UI text. Avoid two voices reading the same line.
- Save preferences independently for performance mode, voice level, subtitle size, speaker names and captioned non-speech cues. Allow separate audio and subtitle languages. Missing language, missing file, invalid cast, rejected take or disabled pack always leaves playable text.

**Acceptance** — run the same greeting, walk-away, timed silence, interruption and reload with no pack, a good pack and a broken reference. Compare choices offered, time available, journal, relationships, supplies and final state. Test the case where the same sentence is spoken twice by different people.

## V3 · Run a listening comparison

After V1–V2 and [S1](sound.md), record a baseline with text and the same expressive animation in every version. Make one manually directed set and one offline neural set if available. A manually selected synthetic take is a useful comparison to batch output. Label it accurately if there is no human recording. Use authorized original voices. Keep draft audio local until cleared for redistribution.

1. Audition three lines per voice across greeting, fatigue and danger. Save the preferred performance as a reference with pronunciation notes for Berta Pike, Stencrest and Rohaven. For TTS retain model version, voice identifier, settings, direction and seed if supported. Preserve the accepted audio because regeneration can change delivery.
2. Match perceived levels. Compare versions without labels in alternating order at a quiet gate, in rain and under siege. Include a repeated visit and one skipped line. Keep images, timing, text and choices identical.
3. Ask what changed at the gate, what the messenger actually knew, and whether the listener recognised Berta on return. Record preference by scene, misheard words, skips, repetition fatigue, time to prepare and revise one line, disk size, and cost for the accepted takes. Use F8/F9 and [Q1](review.md) to locate trouble.
4. Keep a result per role. If text wins or impressions are split, keep the text default. If fixed roles gain character but incidental speech annoys, voice only the strongest scenes. Expand recurring barks only where players still enjoy the third hearing. A factual error, inaccessible choice or lost interruption blocks that take regardless of preference.

## V4 · Cast continuity and scope

After the trial, assign each fixed character a dedicated cast ID carried across chapters. Give persistent generated people a stable pool choice from campaign seed, person ID, language and vocal age, with regional variety. Store that choice. A promotion, change of allegiance, move or reload preserves it. Handle an understudy by resolving the actual person filling the role. Keep unnamed crowds economical with short reactions, nearby duplicate suppression and cooldowns. Test a guard who becomes a captain, two adjacent traders, a missing cast and a new seed.

Start with Berta and two other recurring people, then one market and one garrison. Consider a narrator, pivotal scenes and the wider named cast only after the pilot. Use full text for variable prices, legal terms and dates. Pair a short truthful reaction with a written report. Never splice changing numbers into an approved performance. Keep child roles text-only in this pilot.

Keep performer permissions, contracts and session notes private. Store a non-sensitive rights reference, intended uses, languages and approval state with the production record. Treat recording, synthesis, voice imitation and distribution as separate decisions. No imitation of a real person's voice without specific permission. Plan how to replace withdrawn takes, remove obsolete files and update credits. Check current distribution terms before publication.

## V5 · Optional reader and modern live TTS experiment

Only after V3 identifies a gap. [Godot system TTS](https://docs.godotengine.org/en/stable/tutorials/audio/text_to_speech.html) is an accessibility baseline with device-dependent voices. Make missing voice lists safe. Separately test one available modern local neural engine with a suitable distributable voice. Keep the experiment behind a player setting and outside the simulation.

Use a worker with a bounded queue. Cache permitted audio by language, resolved spoken text, voice, model revision and settings. Bound disk use and support clearing it. Start with the dated messenger report. Measure cold and warm first sound, worst and 95th percentile delay, CPU/GPU frame times in a siege, memory, cache size and pronunciation. Proposed target for incidental speech is a warm start within 300 ms. Drop a late line instead of blocking input. Test offline, no model, cancellation and rapid changes of speaker. A slow reader can remain on demand.

Keep network access off for the pilot. A future hosted trial needs explicit opt-in, a defined budget and a separate service that holds credentials. Use approved test text only. Keep private player names, saves and unsent choices local. Test timeout and outage before considering wider use. No provider is required to play.

## V6 · Faces for selected recordings

Depends on an approved V3 clip and the P1 face test. [Rhubarb](https://github.com/DanielSWolf/rhubarb-lip-sync) outputs timed mouth cues for 2D animation. Prototype a custom mapping to a few Blender shape keys or a simple jaw on one close figure. The current rigid parts reader drops shape keys. Use a separate face mesh or the P2 skinned path. Bind the timings to the final edited audio revision. Rebuild them after trims. Blend between shapes against playback time and return to rest on cut, silence or pause as appropriate. Leave distant crowds on gestures. Compare at normal speed with eyes and brows alone. Keep the simpler version if mouth movement distracts.
