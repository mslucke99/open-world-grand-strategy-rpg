# Environmental sound and audio production

[Production queue](README.md) · [Voice trial](voices.md) · [Test routes](review.md)

The first pass and the complete cue inventory are tracked in [the environmental audio review](audio-review.md). Walking was the first player-reported problem. The current pass corrects contact timing and nearby transitions, and adds a local comparison desk with optional recorded candidates. The [listening pass](audio-review.md) selected recorded boots for grass, stone and wood. Ambient alternatives remain optional.

**First listening test** — wait beside the toll house with the camera facing away from the road. Listen for a loaded wagon on earth, planks and stone. Go inside. Can you still tell when it stops? Repeat with a cut supply road and no wagon. The player should learn something true even without looking at the map.

## S1 · Create a small, traceable library

Start with `assets/audio/`, [recording credits](../../assets/audio/CREDITS.md), `src/gfx/tones.gd` and `sfx.gd`. Rain and flowing water already use recordings. The current waterfall shares the water source. Preserve these and the synthesized backups as the control.

1. **Source.** Capture original effects or select clearly documented material that can be redistributed in the public repository. Record creator, source, permission, edit history and cue ID. Keep private takes outside the repo. Store only cleared exports and public credits with game files.
2. **Audacity.** Edit by ear. Remove handling noise, leave attack and decay intact, check for recognisable speech in crowd beds and make quiet loop crossfades. Audition a minute with headphones and small speakers. Keep editable projects separate from exports.
3. **FFmpeg and ffprobe.** Plan a small batch job in `tools/audio/`. Record tool versions. Check channel count, rate, duration, format, peaks, silence, clipping and loop endpoints. Measure loudness by family with [loudnorm](https://ffmpeg.org/ffmpeg-filters.html#loudnorm). Review very short impacts against a reference group. Keep the difference between a whisper, a latch and a gate ram. Verify the final decoded file after conversion.
4. **Godot.** Retain high-quality source masters. Export mono PCM16 WAV for the existing `Tones` recording path, matching the current 22,050 Hz trial loops and disabling format-changing import compression. Check imported loop length in samples. Audition higher rates for detail. For long beds or speech compare [Ogg Vorbis and WAV](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_audio_samples.html) in an appropriate player. The current PCM loader would fall back silently on incompatible files.
5. **Handoff.** Give each cue a family, variant, source reference, surface, distance, loop points where applicable, gain, cooldown, simultaneous limit and fallback. Commit import settings alongside the asset. Run with and without that asset in a disposable test build. Report which path was actually heard.

**Pilot batch** — three variations each of boot and hoof on planks, one rolling axle, two loose-load rattles and a stop. Keep the existing dirt and stone events for comparison. Add a separate close waterfall recording as the first long loop. If tools are missing, define the cue list and measure event placement with existing sounds.

## S2 · Movement with weight

After the S1 cue list, trace `Soundscape.footing` and `_hooves`, player steps, `actor.gd` and the wagon display. Use one contact event per footfall. Keep the current cadence fallback until P3–P5 animation contacts exist. Switch by surface and gait, then layer tack or armour by equipment. Never play cadence and animation contacts together.

- Begin with earth → wood → stone → mud. Add grass, gravel, shallow water, deep snow, ice and indoor boards. A bridge above a river should sound like its deck.
- Place wheels and harness at the moving wagon. Let speed control cadence, road and load control rattle. Stop on arrival, destruction or removal. Use aggregate sounds for distant companies. A hidden army should not reveal its coordinates through an unbounded emitter.
- Verify idle, sprint, braking, mount, dismount, crossing, wet weather, an origin shift and an intercepted delivery. The same movement must work on a generated bridge. Use local sound randomness independent of campaign outcomes.

## S3 · A place that changes with the war

Extend `src/world3d/soundscape.gd`, keeping its time, weather, shelter and distance logic. Each row can be claimed separately. The first pass needs the bridge and inn.

| Family | World facts that drive it | Listening check |
|---|---|---|
| Rapids and falls | Water level, drop, riverbed distance, freezing, rock shelter | A broad wash becomes individual splashes near the pool. Walk past two falls, freeze the reach and go underground. No abrupt jumps or lingering roar. |
| Inn and homes | Occupancy, hour, shutters, doors, hearth, real work | A spoon on a bowl, a stool and an occasional latch. Leave enough quiet to notice an empty house. Step back across the threshold several times. |
| Market, mill and forge | Deliveries, active trades, scarcity, curfew, fire and siege | A hammer comes from a working smith. After a blockade, hear waiting carts and fewer transactions. Resume on actual recovery. |
| Woods and high ground | Season, canopy, exposure, storm, wildlife alarm | Compare sheltered leaves with an open ridge. A startled flock interrupts the ordinary bed. Approaching danger still needs an audible or visual warning. |
| Coast, caves and ruins | Surf, wind, enclosure, drips, fire and nearby activity | Enter a cave in a storm. Outdoor layers recede, footsteps change, dripping water stays anchored on the return trip. |

Crossfade at boundaries. Move active emitters when the world origin shifts. Cap voices by audibility and importance. Release them when leaving a streamed area. If a proposed input is absent, fall back to a neutral bed and list the missing hook.

## S4 · Combat, signals and controls

After S1–S2, connect the real swing, contact, block, miss and injury outcomes to different materials. Add bow tension and release, distant arrows, shield wood, metal glances, breached timber, loose stone, spells and retreat. Time each impact against the hit event. A miss has no contact sound. Cap repeated volleys and keep nearby threats readable through the crowd.

On `third-draft`, distinguish `bells.gd` retreat patterns from hourly settlement bells. Test the three, five and seven strokes against the actual retreat phase. Convey source and meaning in captions where the player knows them. Preserve authored silences. Avoid an all-knowing alarm when news has not arrived.

Review `Sfx` settings and current menu owners. Keep master and environment levels. Add effects and optional voice controls, a quieter dynamic range, caption size and meaningful non-speech captions. Group rain and exterior sounds under the shelter filter, leave interface cues dry, and reduce incidental chatter briefly for conversations. Restore levels on skip, interruption and reload. Test muted, mono, headphones and speakers.

## Later - original music

Defer composition until a separate creative review. Plan space for silence on the road, a separate volume control, and transitions between exploration, settlement, battle and aftermath. Check that the score leaves speech and combat signals audible.

## S5 · Decide what earns wider use

Run [Q3–Q5](review.md) with an active market, siege and quiet return. Compare cue counts, missing sounds, overlapping voices, memory, startup time and frame spikes. Log a separate listening judgment. Passing signal checks alone cannot establish whether the mix is pleasant.

Keep Godot audio buses and the existing simulation hooks. Consider an FMOD or Wwise pilot only if a specific remaining issue, such as authoring many spatial transitions, costs more than maintaining an integration. Compare the same inn and siege for editing time, performance, packaging, licensing and fallback. No middleware or speech service is needed for environmental work.
