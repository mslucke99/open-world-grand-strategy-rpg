# Audio preparation and review

[Audio review and remaining work](../../docs/production/audio-review.md) · [Production tasks](../../docs/production/sound.md) · [Credits](../../assets/audio/CREDITS.md)

Double-click `review-audio.bat` in the project root to open the listening desk. Choose among the 54 existing cues, compare current and candidate versions, and save local notes. Grass, stone and wood now cycle through three recorded takes by default. Choose Original boots to compare the synthesized sound. The desk uses a separate review level and does not start a campaign or save game preferences. Notes go to ignored `builds/audio-review/feedback.jsonl`, including the selected source and take.

For the alternate wind, waterfall and fire in the actual game, run the following from the project root.

```powershell
./play.bat -- --audio-candidates
```

Without that flag, the current recorded or synthesized sounds remain selected. Animation contact timing and environmental transition fixes apply in both cases.

Add `--field-mix` to the walking test with an output directory to capture field.wav. It places the listener in town, exercises a moving and stopped wagon fixture, plays combat and surface cues and calls three birds through the positional sound system.

For live listening runs use a renderer with the Dummy audio driver and give each run its own output directory.

```powershell
& $env:GODOT --path . --rendering-method gl_compatibility --audio-driver Dummy -- --play=caravan_mix --out=builds/road
& $env:GODOT --path . --rendering-method gl_compatibility --audio-driver Dummy -- --play=battle_mix --out=builds/assault
& $env:GODOT --path . --rendering-method gl_compatibility --audio-driver Dummy -- --play=siege_mix --out=builds/siege
```

Listen to caravan.wav from dispatch across the bridge to delivery. The seed 77 camera follows the shipment and the test advances logistics faster than normal. It checks for wheel sound during travel, food delivered and a silent wheel channel after arrival. The siege test records battle.wav during the opening 32 seconds of a seed 22 city assault. The battle summary can say UNFINISHED because this samples combat rather than waiting for victory. Require the done line and inspect logs for errors.

Add `--case=night` to battle_mix for a clear summer night and inspect the final layer levels in the log.

Use `--play=breach_mix --out=builds/breach` with the same renderer to record breach.wav. The fixture puts the knight at the closed gate in phase one of a live city assault. It stages gate and wall damage and repeats each refresh to catch duplicated collapses. Check the log for gate_hit, gate_break and wall_fall. This short test does not predict the outcome of siege_mix.

For the full assault, siege_mix follows the same bot at 2.5 times simulation speed and records the actual master output to siege.wav. It restores normal speed for three seconds after combat. The safety cutoff is 15 wall-clock minutes. Require an attackers won or defenders held summary, a non-silent peak below clipping, the siege resolved message and done siege_mix. A timeout or UNFINISHED is a failed full run.

`prepare.py` needs Python 3 and its standard library. The Python executable bundled with Blender can run it if a separate Python installation is unavailable. It accepts PCM16 masters, averages channels to mono, removes DC, optionally applies a first-order high-pass filter, and keeps the original sample rate. Loops receive an equal-power boundary overlap. One-shot effects keep twelve milliseconds before the first sample reaching ten percent of the peak and receive short start and end fades. Gain is limited by both the requested RMS level and the peak ceiling. Very dynamic material may remain quieter than the target RMS. The script reopens the export and measures its decoded samples.

```powershell
python tools/audio/prepare.py source.wav
python tools/audio/prepare.py source.wav --output loop.wav --overlap 1 --rms -26 --peak -6 --highpass 40 --report report.json
python tools/audio/prepare.py boot.wav --output step.wav --oneshot --rms -23 --peak -10 --highpass 45 --report step-report.json
```

Keep source and export paths distinct. Save the original WAV and its matching Sound continuation in the ignored working folder. Only the prepared game WAVs, import settings and provenance belong under `assets/audio/`. The [candidate manifest](../../assets/audio/candidates/manifest.json) records prompts, source and export hashes, processing settings and measured levels. It contains no credentials, temporary download links or generation identifiers.

Set WAV import compression to Disabled. `Tones` deliberately accepts mono PCM16 streams. A compressed or stereo file falls back to the previous working sound. Disable normalisation, trimming and rate changes when importing prepared exports. The candidate import settings are checked in. Do not infer successful loading from successful import alone. Check `Tones.sources`, `Tones.fallback` and `Tones.variants`.

These commands assume `GODOT` contains the path to Godot's console executable. Run from an isolated worktree with test `APPDATA` and `LOCALAPPDATA` folders, as in [the production review](../../docs/production/review.md). Put a local `.gdignore` in the ignored `builds/` folder so source masters and test captures stay outside Godot's import scan.

```powershell
& $env:GODOT --headless --path . --import
& $env:GODOT --headless --path . -- --test=compile
& $env:GODOT --headless --path . -- --test=audio_assets
& $env:GODOT --headless --path . res://tools/audio/review.tscn -- --self-check
& $env:GODOT --path . --audio-driver Dummy -- --play=audio_transitions --case=77
& $env:GODOT --path . --audio-driver Dummy -- --play=walking_audio --case=77 --out=builds/audio-checks
& $env:GODOT --path . --audio-driver Dummy -- --play=walking_audio --case=77 --out=builds/audio-checks --audio-candidates
& $env:GODOT --path . --audio-driver Dummy -- --play=sounds --out=builds/audio-checks
```

Repeat `audio_transitions` on seeds 319 and 4242. It uses real generated falls and a labelled single-drop fixture for the range comparison. It checks freezing, fixed source positions during handoff, origin shifts, muted node cleanup, the call budget and filter discovery. `walking_audio` finds a clear path through the generated map, drives actual walking, running and sprinting, and compares boot contacts to animation phase. It checks idle, zero displacement, airborne movement, riding, a bridge surface and the candidate variation selector. It writes a local mix recording when `--out` is supplied.

Always inspect logs for `SCRIPT ERROR`, `ERROR`, `BAD`, assertion failures and timeouts. Godot can return exit code zero even when a scripted check failed. Confirm both the success message and the final `done` line for rendered playtests. The review desk's self-check verifies actual candidate selection as well as stream presence.

Signal checks cannot verify timbre or unwanted content. The [S2 listening notes](../../docs/production/audio-review.md) cover all 50 cue previews and seed 77 movement recordings. Only the ambient alternatives remain optional. The fire candidate measures roughly -52 dBFS RMS against a -8 dBFS peak and needs special attention as a complete bed. FFmpeg/ffprobe loudness, codec conversion and compressed export checks remain open because those executables were unavailable on the command path. Audacity's GUI and automation have not been tested.

Checks performed on 2026-12-31 used Godot 4.8 with Compatibility rendering and the Dummy audio driver for the rendered cases. Evidence stays locally under `builds/audio-checks/` and `builds/audio-review/`.

| Check | Result |
|---|---|
| Compile | All 156 game scripts load |
| Asset checks and manifest | Twelve exports match their hashes, formats and import settings. Nine bootstep attacks are aligned to 12 ms before the measured first significant contact. Invalid resources retain their working fallback. |
| Listening desk | All 50 cues and both versions load. Candidate footsteps select the three distinct takes. Screenshot inspected. |
| Generated environment | Seeds 77, 319 and 4242 pass range, freeze, handoff, origin shift, muted cleanup, bounded calls and shelter filter checks. The maps contain 13, 22 and 27 registered waterfall drops respectively. |
| Actual movement | Current and candidate profiles pass on seed 77. Each records three walk contacts, seven run contacts and eleven sprint contacts matching the animation in the timed test, with idle, blocked, airborne and mounted suppression. Both recorded mixes have no clipped samples and peaks below -13 dBFS. |
| Existing environment tour | Both profiles pass town day and night, woodland day and night, river, coast, rain, inn threshold, carrion calls and underground checks. The largest observed master peaks are 0.16 linear for the current profile and 0.14 for the candidate profile. |
| Listening approval and production audio tools | Recorded boots selected after listening. No Audacity automation check, FFmpeg loudness measurement, headphone comparison or crowded siege audio claim is implied by these tests. |
