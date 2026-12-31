# How to prove an improvement

[Production queue](README.md) · [Art](art.md) · [Sound](sound.md) · [Voices](voices.md)

## Q1 · Capture the baseline

Use a separate worktree. Record the branch, commit, tool versions, renderer, resolution, camera, seed, hour, season, weather, settings and changed feature. Make one change between runs. Start a fresh process for each side of a comparison so cached meshes and audio do not hide differences. Keep the same settings for all versions.

From the worktree root in a disposable PowerShell session, set `$Godot` to the installed Godot 4.8 console executable. The following directs user data and pictures into a fresh ignored folder for this shell. Use a new folder for each run. Run the import a second time if adding global classes.

```powershell
$OutputDir = (New-Item -ItemType Directory -Path ("builds/production-check-" + (Get-Date -Format yyyyMMddHHmmss))).FullName
$env:APPDATA = $OutputDir
$env:LOCALAPPDATA = $OutputDir
& $Godot --headless --path . --import --log-file "$OutputDir/import.log"
& $Godot --headless --path . --log-file "$OutputDir/compile.log" -- --test=compile
& $Godot --path . --resolution 1280x720 --audio-driver Dummy --log-file "$OutputDir/vista.log" -- --play=vista "--case=inn.bridge.street@77" "--out=$OutputDir"
```

Require a successful exit, the compiled count, `done vista`, three nonempty pictures and no script, assertion, timeout or import errors. Read the logs even if the process returns zero. For other tests substitute the arguments after the standalone `--`. Use a fresh log filename and output directory. Headless runs cannot prove appearance. Remove `--audio-driver Dummy` for listening.

| Existing game arguments | Scope | What to inspect |
|---|---|---|
| `--play=regional_route` | Both drafts | Shop, exit, mounted bridge, highland arrival, weather and reload |
| `--play=vista --case=inn.bridge.street@4242` | Both | Fixed views. Repeat with 77 and 319. Use only names present in the branch's `VIEWS` table. |
| `--play=waterfall --case=77` | Both | Repeat on 319 and 4242 for bank fit, falling water and spray |
| `--play=sounds` | Both | Recorded loops, ambient levels, shelter transitions and underground conditions. Listen separately. |
| `--play=people --case=2` | Both | A city's inhabitants during an ordinary day and an alarm |
| `--play=crowd --case=2.0` | Both | City siege at ordinary limits, fixed seed 31. Compare to `2.100` as a stress case. Measure the actual visible population. |
| `--play=berta`, `--play=faces`, `--play=ford` | Third draft only, one at a time | Greeting and leaving, portraits, opening movement |
| `--play=bells`, `--play=noon --case=2` | Third draft only, separately | Retreat signals and alarm timing |

These modes exist in `src/tests/playtest.gd`. Confirm each branch's current assertions. The following additional checks are planned work. A screenshot by itself cannot prove that an interaction still works.

### First observations on seed 77

The example above ran on `second-draft-bonus` at `ca4353b` with Godot 4.8 Forward+, 1280×720 and dummy audio. All 154 scripts compiled. These are visual observations from one run, before the third draft's new parts.

| View | What to check again | Task |
|---|---|---|
| Inn | The sky shows above the rear wall. Check the normal player camera before changing any deliberate roof cutaway. The shelves repeat the same clusters of bottles. | A2, W3 |
| Bridge | Several piers visibly end in mid-air over the gorge. Reproduce with `--play=vista --case=bridge@77`. | W0 |
| Street | The lane reads clearly. Repeated shutter shapes and the sparse stall on the right are useful comparisons for regional signs and stock. | M2, W1 |

## Q2 · Validate the part before the town

1. Script a catalogue under `tools/`. For each export record source and revision, generator or manual ownership, permissions, object names, slots and overrides, bounds, pivots, triangle and surface counts, textures, animation clips and file size. Check actual exported files for missing dependencies and stale Git LFS pointers.
2. Run the [glTF Validator](https://github.com/KhronosGroup/glTF-Validator) on changed GLBs when available. Retain its JSON reports. Fix errors, triage warnings, and distinguish skipped validation from a pass. Separately test the Godot import. A valid GLB can still have an unusable pivot or a misspelled paint slot.
3. Add an isolated Godot test that loads required objects, compares scale and facing to a reference, checks normals, anchors and palette coverage including overrides, and flags unexpectedly empty meshes. Verify rigid pieces and skinned parts against their own requirements. Test a deliberately missing prop and `Parts.on = false` before building the scene. Verify the old drawing appears.
4. Render a contact sheet of front, side, rear and three-quarter views with the same floor, exposure, human scale reference and neutral light. Add a normal gameplay camera. For a rig, sample reach, stride, saddle, grip, cloak and headgear extremes. Flag large socket errors or intersections for visual review. Allow intended contact. Check the transitions in motion.

## Q3 · Play the consequences

| Start | Change | Compare |
|---|---|---|
| Inn on a working trade road | Intercept supplies, wait for stock to change, then escort relief | Goods, price, trustworthy prop changes, mood, sounds, trade and repeat visits |
| Bridge in clear weather | Rain, flood, thaw and frost where supported | Hooves on boards, water height, ford access, mist, seasonal vegetation and warning captions |
| Market at noon | Enter at night, start an alarm, then change control | Door clearance, merchant absence, light sources, readable insignia, guards and civic sounds |
| Quiet gate | Walk away mid-line, return, trigger danger and reload | Speaker identity, mouth reset, text visibility and identical choices with speech off |
| Full siege | Move through the gate, a breach and a crowded quarter | Attack timing, warning audibility, retreat signals, clipping and frame spikes |

Run the route first, then start ordinary campaigns on seeds 77, 319 and 4242. Locate an equivalent by trade, region or terrain. Record the actual place and coordinates. If a map lacks a situation, mark it absent and use another seed or a labelled fixture. Avoid assertions tied to a specific settlement ID. Compare before and after at the same campaign time. Repeat a no-intervention run and an intervention run to catch effects that play regardless of the simulation.

Use [F8, F9 and Reopen](../../tools/playtest/README.md) for unscripted discoveries. A saved moment can restore near an interrupted battle. Keep the picture and a short reproduction sequence. For future diagnostics add optional part family, fallback reason, active sound counts, line ID and dropped cue reason to the local playtest log. Keep private scripts, full synthesized text, recordings and credentials out of these new fields. No automatic uploads.

## Q4 · Protect performance

Use the same machine, power settings, display mode and build type. Warm up, then take three comparable runs per version. Keep cold load and first encounter stutters as separate measurements. Record actual people and horses visible, median and 95th percentile frame time, frames over 50 ms, rendering CPU and GPU time, draw calls, video memory, import time and package bytes. Extend the harness for missing measurements. A worst-frame sample is not a percentile.

Use Godot's [Profiler and Visual Profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/debugger_panel.html) to separate script cost from rendering. If a particular frame is unexplained, capture it locally with [RenderDoc](https://github.com/baldurk/renderdoc). Check material splits, duplicate geometry, transparent overdraw, texture sizes and shadow passes. Re-measure without capture. Compare close figures with distant ones, then remove one layer at a time.

**Proposed review trigger** — investigate a repeatable increase over 10% in 95th percentile frame time or new repeated stalls over 50 ms. This is a triage threshold, not a promise about hardware. Record the cost and visible benefit before expanding a kit. If needed, batch rigid props, share materials, simplify distant silhouettes, cap close rigs and reduce distant update frequency. Recheck collision and continuity.

## Q5 · Package and hand off

- Distinguish Blender scripts, hand-authored masters, generated game assets and local evidence. Keep bulky working files outside Godot import and package staging. Retain source and credit records. Follow chapter 27's CC0 rule for borrowed models. Review material and sound provenance individually.
- Git LFS is available locally. Before adopting it, check hosting limits, agent access and the actual build scripts. Test one large master on a disposable branch. Verify clean checkout, fetched content, offline play and both packages. The release script uses `git archive` on the third draft. Inspect the staged bytes so a pointer file never ships as a model or recording. Keep ordinary Git for small exports. Avoid a history rewrite.
- Check `tools/playtest/Build.ps1` and `tools/release/Build.ps1` on the target branch. Verify assets, manifests, credits and fallback resources in the unpacked builds. Test without authoring software, network, voice pack or developer paths. Verify diagnostics remain local. Verify release behaviour separately.
- Keep a short handoff on the workboard. Mark passed, failed and unrun checks explicitly. Preserve the test result even when the older treatment wins.

### Handoff template

```text
Task / owner / target branch / commit
Changed files and any shared hooks
Before and after cases, seed, settings and reproduction steps
What a player could see, hear or do differently
Checks passed / failed / skipped and why
Frame cost and build size change when applicable
Evidence location and credit record
Decision, unresolved issue and next task ID
```
