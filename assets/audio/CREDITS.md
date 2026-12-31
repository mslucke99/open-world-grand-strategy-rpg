# Environmental audio sources

| Game asset | Recording | Rights |
|---|---|---|
| `flowing-water-loop.wav` | Fg2, [Flowing-water-100019.ogg](https://commons.wikimedia.org/wiki/File:Flowing-water-100019.ogg) | Public domain dedication by the author |
| `rain-loop.wav` | ジダネ, [Rain.ogg](https://commons.wikimedia.org/wiki/File:Rain.ogg) | Public domain dedication by the author |

The game versions are mono PCM loops. The recordings were trimmed, crossfaded across the loop boundary, and level matched. Waterfalls layer a pitched copy of the water recording from a separate source positioned at the foot of the drop.

The optional `candidates/` directory contains original effects generated with Sound for this project. It includes upland wind, a separate waterfall, wood fire detail, and three leather bootstep takes each on grass, stone and wood. These await listening review and are selected only through the review desk or `--audio-candidates`. Current sources remain the default.

See [the candidate manifest](candidates/manifest.json) for prompts, original WAV and export hashes, processing settings and decoded measurements. Original WAVs and matching continuation files are retained in the local ignored audio work folder. Exports are mono PCM16 at 48 kHz. They were level limited and high-pass filtered. Ambient loops use a one-second boundary overlap. Bootstep exports trim leading silence to a short attack allowance and use brief start and end fades. No additional music or voiced dialogue was made for this pass.
