# Environmental audio sources

| Game asset | Recording | Rights |
|---|---|---|
| `flowing-water-loop.wav` | Fg2, [Flowing-water-100019.ogg](https://commons.wikimedia.org/wiki/File:Flowing-water-100019.ogg) | Public domain dedication by the author |
| `rain-loop.wav` | ジダネ, [Rain.ogg](https://commons.wikimedia.org/wiki/File:Rain.ogg) | Public domain dedication by the author |

The game versions are mono PCM loops. The recordings were trimmed, crossfaded across the loop boundary, and level matched. Waterfalls layer a pitched copy of the water recording from a separate source positioned at the foot of the drop.

The `candidates/` directory contains original effects generated with Sound for this project. It includes upland wind, a separate waterfall, wood fire detail, and three leather bootstep takes each on grass, stone and wood. Boots are enabled by default. The three ambient alternatives remain available in the review desk or with `--audio-candidates`.

See [the candidate manifest](candidates/manifest.json) for prompts, original WAV and export hashes, processing settings and decoded measurements. Original WAVs and matching continuation files are retained in the local ignored audio work folder. Exports are mono PCM16 at 48 kHz. They were level limited and high-pass filtered. Ambient loops use a one-second boundary overlap. Bootstep exports trim leading silence to a short attack allowance and use brief start and end fades. No additional music or voiced dialogue was made for this pass.

## Field recordings

The project generated twenty-four original effects with OpenAI Sound for these twenty-seven game exports. The private WAV and continuation masters stay outside the repository. Field exports use mono PCM16 at 48 kHz unless specified below, a 40 Hz high-pass and level limiting via tools/audio/prepare.py.

* draw.wav, pass.wav and shaft.wav are individual Sound takes of straining wood, a passing arrow and a shaft hitting a target. Peak limits are -17, -11 and -9 dBFS respectively. They use attack trimming and short edge fades.
* gate_hit.wav is a battering ram on oak. gate_break.wav and wall_fall.wav use separate breaking timber and falling masonry takes, slowed to 35 and 34 kHz respectively, with a low filtered rumble. The ram peak ceiling is -7 dBFS and the collapses use -6 dBFS.
* guard.wav and release.wav use separate Sound shield and longbow takes. The softened attacks have short synthesized resonances and filtered noise for blade scrape and feather movement. The shield peaks at most at -10 dBFS and the bow at -13 dBFS.
* icecast.wav, flare.wav and spark.wav use separate ice fracture, flame burst and electrical arc takes. Attack trimming and peak ceilings of -14, -12 and -15 dBFS respectively keep the releases brief. The fire spell and the looping hearth recording have separate sources.
* strike1.wav through strike3.wav split a leather and mail foley recording into three 1.2 second windows, then trim the attacks and limit peaks to -11 dBFS. swish.wav mirrors the air movement before the contact in a sword take, plays at 38 kHz and peaks at -15 dBFS.
* grace.wav uses a softened Sound shimmer with a low-pass filter, faded onset and three quiet fixed resonances. The peak ceiling is -16 dBFS.
* signal.wav is a single war horn. The sustained middle was shortened by 43,000 samples with a 150 ms overlap to preserve the onset and outdoor decay. The peak ceiling is -15 dBFS.
* reward.wav is a softly struck silver bell with a softened attack and low-pass filtering. The 48 kHz source plays at 33 kHz to lower the pitch. The peak ceiling is -17 dBFS.
* fray.wav is a distant battle crowd with overlapping cries and shield impacts. Two takes of 18 and 24 seconds were layered in offset sections with small speed changes. A 1.5 second crossfade closes the 43.85 second loop. The RMS target was -25 dBFS and the peak ceiling -9 dBFS.
* market.wav combines three offset or reversed layers of the outdoor market to obscure individual voices. It and cart.wav (wooden wagon wheels, axle and load) use a 650 ms loop overlap.
* lark.wav, thrush.wav and finch.wav are phrases from one woodland birds take, cut at 2.05â€“3.55, 4.2â€“5.6 and 6.3â€“7.85 seconds. The cue names indicate gameplay roles, not verified species.
* snow.wav, splash.wav and hoof.wav come from separate snow boot, puddle and cobbled hoof takes. Like the bird phrases they use attack trimming, brief edge fades and a -9 dBFS peak ceiling.
