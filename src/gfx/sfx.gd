class_name Sfx extends RefCounted
## Core one-shot effects and their synthesized fallbacks: [length, start Hz, end Hz, noise mix, decay, volume]
const DEFS := {"thunder": [2.8, 58, 26, 0.86, 1.7, 0.95], "swing": [0.16, 500, 180, 0.9, 5, 0.25], "hit": [0.18, 160, 60, 0.6, 9, 0.7], "clang": [0.3, 1250, 1150, 0.15, 9, 0.35], "bow": [0.14, 420, 130, 0.35, 10, 0.45], "fire": [0.45, 220, 70, 0.8, 5, 0.5],
	"frost": [0.4, 1500, 700, 0.35, 7, 0.3], "storm": [0.35, 1900, 90, 0.7, 6, 0.45], "faith": [0.7, 520, 780, 0.0, 3, 0.3], "shadow": [0.4, 260, 90, 0.4, 5, 0.35], "boom": [0.8, 90, 30, 0.7, 5, 0.9],
	"command": [0.9, 220, 233, 0.03, 2, 0.4], "coin": [0.2, 1900, 2500, 0.0, 9, 0.2], "level": [0.9, 440, 880, 0.0, 2.5, 0.3], "hurt": [0.2, 200, 110, 0.5, 8, 0.5], "step": [0.07, 110, 60, 0.8, 9, 0.1],
	"pin": [0.05, 1800, 1500, 0.3, 14, 0.2], "set": [0.1, 950, 640, 0.25, 9, 0.35], "unlock": [0.28, 420, 230, 0.45, 6, 0.5], "snap": [0.12, 2400, 500, 0.7, 9, 0.45], "knock": [0.14, 170, 100, 0.5, 8, 0.65], "creak": [0.5, 215, 340, 0.3, 3, 0.18], "click": [0.05, 700, 600, 0.1, 12, 0.15]}
const STRIKES := ["res://assets/audio/field/strike1.wav", "res://assets/audio/field/strike2.wav", "res://assets/audio/field/strike3.wav"]
static var strikes: Array[AudioStreamWAV] = []
const EFFECT_RECORDINGS := {
	"swing": "res://assets/audio/field/swish.wav",
	"faith": "res://assets/audio/field/grace.wav",
	"command": "res://assets/audio/field/signal.wav",
	"level": "res://assets/audio/field/reward.wav",
	"frost": "res://assets/audio/field/icecast.wav",
	"fire": "res://assets/audio/field/flare.wav",
	"storm": "res://assets/audio/field/spark.wav",
	"clang": "res://assets/audio/field/guard.wav",
	"bow": "res://assets/audio/field/release.wav",
}
const SIGNAL_INTERVAL_MS := {"level": 950, "command": 1100}
const REMOTE_CAST_MS := {"faith": 350, "frost": 155, "storm": 170, "fire": 150}
static var effect_sources := {}
static var _signal_ready := {}
static var streams := {}
static var pool: Array[AudioStreamPlayer] = []
static var next := 0
static var _next_volley := 0
static var _next_damage := 0
static var _next_rout := 0
static var volume := 0.8
static var ambience := 0.85
static var _rng := RandomNumberGenerator.new()
static var _last_take := {}
const SETTINGS := "user://audio.cfg"

static func setup(owner: Node) -> void:
	_rng.randomize()
	effect_sources.clear()
	_last_take.clear()
	strikes.clear()
	for path: String in STRIKES:
		var strike := Tones.recording(path, false)
		if strike: strikes.append(strike)
	if strikes.size() != STRIKES.size(): strikes.clear()
	_signal_ready.clear()
	# Leave headroom when several close sounds peak on the same audio frame.
	var limited := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter: limited = true
	if not limited:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.5
		AudioServer.add_bus_effect(0, limiter)
	var saved := ConfigFile.new()
	if saved.load(SETTINGS) == OK:
		volume = clampf(saved.get_value("audio", "volume", volume), 0.0, 1.0)
		ambience = clampf(saved.get_value("audio", "ambience", ambience), 0.0, 1.0)
	var holder := Node.new()
	holder.process_mode = Node.PROCESS_MODE_ALWAYS
	owner.add_child(holder)
	for i in 20:
		var p := AudioStreamPlayer.new()
		holder.add_child(p)
		pool.append(p)
	for k in DEFS:
		if EFFECT_RECORDINGS.has(k):
			var clip := Tones.recording(EFFECT_RECORDINGS[k], false)
			if clip:
				streams[k] = clip
				effect_sources[k] = EFFECT_RECORDINGS[k]
				continue
		if k == "hit" and not strikes.is_empty():
			streams[k] = strikes[0]
			continue
		if k == "bow":
			streams[k] = _bowstring()
			continue
		if k in ["hit", "hurt", "clang"]:
			streams[k] = _impact(k)
			continue
		var d: Array = DEFS[k]
		var n := int(d[0] * 22050)
		var data := PackedByteArray()
		data.resize(n * 2)
		var ph := 0.0
		var low := 0.0
		for i in n:
			var t := float(i) / n
			ph += lerpf(d[1], d[2], t) / 22050.0 * TAU
			low = lerpf(low, _rng.randf_range(-1, 1), 0.35)
			var x = lerpf(sin(ph) * 0.7 + sin(ph * 2.0) * 0.2, low * 1.8, d[3]) * exp(-t * d[4]) * minf(t * 60.0, 1.0) * d[5]
			data.encode_s16(i * 2, int(clampf(x, -1, 1) * 32000))
		var s := AudioStreamWAV.new()
		s.format = AudioStreamWAV.FORMAT_16_BITS
		s.mix_rate = 22050
		s.data = data
		streams[k] = s

# A short noise burst recirculates along the string, losing treble each pass.
static func _bowstring() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(Tones.RATE * 0.34))
	var delay := 113
	for i in samples.size():
		if i < delay:
			samples[i] = _rng.randf_range(-0.30, 0.30) * sin(PI * i / delay)
		else:
			samples[i] = 0.473 * (samples[i - delay] + samples[i - delay + 1])
		var t := float(i) / Tones.RATE
		samples[i] += 0.035 * _rng.randf_range(-1, 1) * exp(-22.0 * t)
	return Tones._wav(samples, false)

# A padded strike, a low player damage cue and steel have distinct tails.
static func _impact(key: String) -> AudioStreamWAV:
	var steel := key == "clang"
	var hurt := key == "hurt"
	var samples := PackedFloat32Array()
	samples.resize(int(Tones.RATE * (0.58 if steel else 0.36)))
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Tones.RATE
		var noise := _rng.randf_range(-1, 1)
		low += (noise - low) * (0.055 if hurt else 0.38)
		var x := low * exp(-24.0 * t)
		if steel:
			x = noise * 0.36 * exp(-105.0 * t)
			for hz: float in [933.0, 1546.0, 2431.0, 3905.0]:
				x += 0.095 * sin(TAU * hz * t) * exp(-(8.0 + hz * 0.003) * t)
		elif hurt:
			x += 0.42 * sin(TAU * (66.0 * t - 0.55 * exp(-35.0 * t))) * exp(-16.0 * t)
		else:
			x += 0.31 * sin(TAU * 132.0 * t) * exp(-32.0 * t) + noise * 0.16 * exp(-98.0 * t)
		samples[i] = x * minf(1.0, t * 650.0) * 0.68
	return Tones._wav(samples, false)

static func save_levels() -> void:
	var saved := ConfigFile.new()
	saved.set_value("audio", "volume", volume)
	saved.set_value("audio", "ambience", ambience)
	saved.save(SETTINGS)

static func play(k: String, dist := 0.0, gain := 1.0) -> void:
	if dist > 70.0 or pool.is_empty() or volume <= 0.01 or gain <= 0.0: return
	# One cue for simultaneous rewards or orders, with independent cooldowns.
	var interval: int = SIGNAL_INTERVAL_MS.get(k, 0)
	if dist > 0.0: interval = REMOTE_CAST_MS.get(k, interval)
	if interval > 0:
		var now := Time.get_ticks_msec()
		if now < _signal_ready.get(k, 0): return
		_signal_ready[k] = now + interval
	# Simultaneous incoming attacks share a thump. Distant routs cannot
	# consume the player's damage cue.
	if k == "hurt":
		var now := Time.get_ticks_msec()
		if dist == 0.0:
			if now < _next_damage: return
			_next_damage = now + 185
			gain *= 0.68
		else:
			if now < _next_rout: return
			_next_rout = now + 270
			gain *= 0.38
	if k == "swing": gain *= 0.76
	# The player's own release has zero distance and always gets through.
	if k == "bow" and dist > 0.0:
		var now := Time.get_ticks_msec()
		if now < _next_volley: return
		_next_volley = now + _rng.randi_range(95, 185)
		gain *= 0.6
	var p := pool[next]
	next = (next + 1) % pool.size()
	var made: AudioStream = streams.get(k, Tones.made.get(k, streams.step)) # the country's own take a moment to make
	var takes: Array = strikes if k == "hit" else Tones.variants.get(k, [])
	if not takes.is_empty():
		var last: int = _last_take.get(k, -1)
		var chosen := _rng.randi_range(0, takes.size() - 2) if takes.size() > 1 and last >= 0 else _rng.randi_range(0, takes.size() - 1)
		if takes.size() > 1 and last >= 0 and chosen >= last: chosen += 1
		made = takes[chosen]
		_last_take[k] = chosen
	p.stream = made
	p.pitch_scale = _rng.randf_range(0.97, 1.03) if k.begins_with("step_") or k in ["command", "level", "faith"] else _rng.randf_range(0.92, 1.08)
	p.volume_db = linear_to_db(volume * gain) - dist * 0.42
	p.play()
