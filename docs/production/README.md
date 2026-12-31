# Production plan for the first evening

**Start with the ride from Stencrest through Bridge Watch to Rohaven.** A player should recognise the inn by its sign, hear a loaded wagon coming up the bridge, and recognise Berta again by the way she stands even with voices turned off. The same parts, cues and rules have to work when a generated map puts the inn uphill or changes who holds the crossing.

This is a queue of proposed work. The [workboard](../WORKBOARD.md) records ownership and completion. [Visual direction](../design/15-visual-uplift.md), [voice design](../design/19-voices-and-sound.md) and the [third draft](../third-draft/README.md) explain the goals. For the latest chapters 18, 19 and 27, read the copies on `third-draft`.

## Pick one small job

1. Read `git show second-draft-bonus:docs/WORKBOARD.md` and check the target branch for work since this plan. From another branch, open any page with e.g. `git show second-draft-bonus:docs/production/voices.md`.
2. Pick one ID or a named slice of it. Claim it on the workboard with branch, files, test and the next person who needs the result. An existing claim on a file takes precedence. An unclaimed task here does not reserve any file.
3. Use the workboard's separate worktree process. Shared improvements use the shared branch workflow. Work using `Parts`, Berta, `Talk` or `content/` targets **third-draft**. Coordinate those changes with its owner and hand off a tested topic commit for that branch. Do not bring its game code into the shared draft to make a test pass.
4. Put the evidence and next step in the claim when joining. Keep local captures under ignored `builds/`. Include the reproducible case and findings in text so another agent can verify without those files. If a tool is missing, name the unrun check and take a different slice.

**Example claim** — `V1 / Berta greeting | agent + topic branch | third-draft | content/people/berta.json, line fixtures only | compare b_first, b_dead, walk-away | hand off IDs to V2`. Agree who edits shared hooks before work begins. Keep new behaviour in separate files and let one person integrate each hook.

## What already exists

- Both drafts have procedural buildings, seasonal surfaces, working water, a location-aware soundscape with two field recordings and [local playtest reports](../../tools/playtest/README.md).
- The [environmental audio review](audio-review.md) tracks all existing cue families, a local comparison desk and the first optional recording candidates. Walking contact timing and nearby source transitions have an implementation and tests. Listening approval is still open.
- On `third-draft` at `61fa40b`, Blender scripts already build five props and Berta. Read `tools/blender/README.md` there. The props join existing meshes. Berta still moves on the original joints. The other agent claimed this work, so check for newer results before touching it.
- The third draft also has a text conversation system. **Voice production is undecided.** All dialogue remains playable without speech. The proposed comparison includes modern synthesis both during production and during play.

## Work that can proceed in parallel

| First handoff | Independent work | What it unlocks |
|---|---|---|
| [Q1–Q2](review.md) | Capture existing looks and timings. Get a clean build with no art tools. | A baseline for every comparison |
| [W0](art.md) | Reproduce and ground the floating bridge piers on seed 77. Coordinate the small field hook. | A bridge worth inspecting from the bank |
| [M1](art.md) | Prepare a neutral plaster and slate sample outside the game. Coordinate with the parts owner before integration. | Wet, dry and snowy buildings in both regions |
| [S1–S2](sound.md) | Build a small library of bridge footsteps and wagon sounds with source notes. | Listening test before adding more regions |
| [V1](voices.md) | Inventory the pilot lines and missing identities without touching the conversation system. | A playable silent baseline and a script for casting |
| [A1–A2](art.md) | After checking the Blender claim, validate its existing output and complete one inn. | Reusable furniture and a test for imported art |

## Milestones and decisions

| Milestone | Work to join | What to decide by playing |
|---|---|---|
| One room and the street outside | A1–A2, M1–M2, S1–S3, Q1–Q3 | Does the room suggest who lives here and whether the trade road is open, in daylight as well as by the fire? |
| One person the player remembers | P1–P2, V1–V3, Q2 | Compare rigid and bending figures, then compare voice modes on the same figure. Choose each independently. |
| One ride | P3–P5, W1–W3, S4, V4 if useful | Can you recognise a patrol, a damaged crossing and a hungry settlement at riding speed? |
| A campaign | P6, W4, M3, S5, Q4–Q5, optional V5–V6 | Repeat on generated maps and in a crowded siege. Decide what scales, what needs cheaper distant versions and which lines deserve voices. |

Each page gives the affected files, dependencies and checks. These are production milestones within the existing story plan. No new game mode is needed.

## Tools by job

Use a prebuilt Windows package or portable release where available. Only install what the next task calls for. Keep local executable paths out of committed project settings. An agent can run a scripted export or inspect a log without access to the artist's desktop.

| When | Tool and purpose | If unavailable |
|---|---|---|
| Now | Blender and its bundled glTF exporter, Node Wrangler, Pose Library and Rigify for [A1, M1 and P1–P5](art.md) | Run Godot with committed parts or existing procedural substitutes |
| Surfaces | [Material Maker](https://rodzilla.itch.io/material-maker) for repeating materials, [Krita](https://krita.org/en/download/) for paint, signs and interface art | Start with existing procedural tiles and palette tests |
| Sound | [Audacity](https://www.audacityteam.org/) for editing by ear, [FFmpeg and ffprobe](https://ffmpeg.org/download.html) for repeatable checks and batches | Use existing recordings and synthesized sounds |
| Import checks | [Khronos glTF Validator](https://github.com/KhronosGroup/glTF-Validator) for file defects | Use Godot import and game-specific tests. Mark external validation pending |
| Performance | Godot's built-in profilers first, [RenderDoc](https://github.com/baldurk/renderdoc) for a specific frame problem | Compare recorded frame times and draw counts |
| Voice experiment only | [Rhubarb Lip Sync](https://github.com/DanielSWolf/rhubarb-lip-sync) for timing a mouth to approved audio | Keep acting with eyes, hands and posture |
| If sources become large | [Git LFS](https://git-lfs.com/) for selected large editable masters after Q5 | Keep small scripts and exported files in ordinary Git |

**No additional runtime dependency is proposed for the first pass.** Keep the present Godot terrain, animation, dialogue and sound systems. Reopen the choice of middleware only against a measured problem. No TTS vendor, paid add-on or online service has been selected.
