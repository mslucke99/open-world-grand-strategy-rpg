class_name Tones extends RefCounted
## Recorded and synthesized sounds of the country. The synthetic version is always available.
const RATE := 22050
const LOOPS := ["wind", "rain", "river", "cascade", "surf", "crickets", "bustle", "fire", "deep", "fray", "cart"]
const FIELD_RECORDINGS := {
	"bow_draw": "res://assets/audio/field/draw.wav",
	"arrow_pass": "res://assets/audio/field/pass.wav",
	"arrow_land": "res://assets/audio/field/shaft.wav",
	"gate_hit": "res://assets/audio/field/gate_hit.wav",
	"gate_break": "res://assets/audio/field/gate_break.wav",
	"wall_fall": "res://assets/audio/field/wall_fall.wav",
	"fray": "res://assets/audio/field/fray.wav", "bustle": "res://assets/audio/field/market.wav", "cart": "res://assets/audio/field/cart.wav",
	"lark": "res://assets/audio/field/lark.wav", "thrush": "res://assets/audio/field/thrush.wav",
	"finch": "res://assets/audio/field/finch.wav", "hoof_stone": "res://assets/audio/field/hoof.wav",
	"step_snow": "res://assets/audio/field/snow.wav", "step_water": "res://assets/audio/field/splash.wav",
	"river": "res://assets/audio/flowing-water-loop.wav", "rain": "res://assets/audio/rain-loop.wav"}
const CANDIDATE_RECORDINGS := {"wind": "res://assets/audio/candidates/upland-wind-loop.wav", "cascade": "res://assets/audio/candidates/waterfall-loop.wav", "fire": "res://assets/audio/candidates/wood-fire-loop.wav"}
const BOOT_STEPS := {
	"step_grass": ["res://assets/audio/candidates/step-grass-1.wav", "res://assets/audio/candidates/step-grass-2.wav", "res://assets/audio/candidates/step-grass-3.wav"],
	"step_stone": ["res://assets/audio/candidates/step-stone-1.wav", "res://assets/audio/candidates/step-stone-2.wav", "res://assets/audio/candidates/step-stone-3.wav"],
	"step_wood": ["res://assets/audio/candidates/step-wood-1.wav", "res://assets/audio/candidates/step-wood-2.wav", "res://assets/audio/candidates/step-wood-3.wav"]}
static var made := {}        # name -> AudioStreamWAV
static var sources := {}     # name -> resource path or synthesized
static var fallback := {}    # rejected recording paths, for diagnostics
static var synthetic_steps := {} # comparison desk and fallback
static var variants := {}    # cue -> optional takes in the selected profile
static var _raw := {}
static var _task := -1

static func begin() -> void:
	if _task < 0 and made.is_empty(): _task = WorkerThreadPool.add_task(_all, false, "sounds of the country")

static func ready() -> bool:
	if not made.is_empty(): return true
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task): return false
	finish()
	return true

static func finish() -> void: # waits for the work if it is still going
	if _task < 0: return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	for k: String in _raw:
		made[k] = _wav(_raw[k], k in LOOPS)
		sources[k] = "synthesized"
	apply_recordings(FIELD_RECORDINGS)
	# Until a dedicated waterfall passes listening review, preserve the existing slowed river.
	made.cascade = made.river
	sources.cascade = sources.river
	for key: String in BOOT_STEPS: synthetic_steps[key] = made[key]
	apply_steps(BOOT_STEPS)
	if "--audio-candidates" in OS.get_cmdline_user_args(): apply_candidates()
	_raw = {}

static func apply_candidates() -> void:
	apply_recordings(CANDIDATE_RECORDINGS)

static func apply_steps(paths: Dictionary) -> void:
	for key: String in paths:
		var takes: Array[AudioStreamWAV] = []
		for path: String in paths[key]:
			var clip := recording(path, false)
			if clip != null: takes.append(clip)
		if takes.size() != 3:
			variants.erase(key)
			made[key] = synthetic_steps[key]
			sources[key] = "synthesized"
			fallback[key] = "incomplete footstep set"
			continue
		variants[key] = takes
		made[key] = takes[0]
		sources[key] = paths[key][0]
		fallback.erase(key)

static func apply_recordings(paths: Dictionary) -> void:
	for k: String in paths:
		if not made.has(k): continue
		var path: String = paths[k]
		var clip := recording(path, k in LOOPS)
		if clip == null:
			fallback[k] = path
			continue
		made[k] = clip
		sources[k] = path
		fallback.erase(k)

static func recording(path: String, loop: bool) -> AudioStreamWAV:
	if not ResourceLoader.exists(path): return null
	var loaded := ResourceLoader.load(path)
	if not loaded is AudioStreamWAV: return null
	var clip := loaded as AudioStreamWAV
	if clip.format != AudioStreamWAV.FORMAT_16_BITS or clip.stereo or clip.mix_rate <= 0 or clip.data.is_empty() or clip.data.size() % 2 != 0: return null
	# Never change a shared imported resource's loop settings.
	clip = clip.duplicate() as AudioStreamWAV
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	clip.loop_begin = 0
	clip.loop_end = clip.data.size() / 2
	return clip

static func pitch(nm: String) -> float:
	return 0.69 if nm == "cascade" and sources.get(nm) == sources.get("river") else 1.0

static func _wav(x: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(x.size() * 2)
	for i in x.size(): data.encode_s16(i * 2, int(clampf(x[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = x.size()
	return s

static func _all() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 20
	var out := {}
	out.wind = _wind(r)
	out.rain = _rain(r)
	out.river = _river(r)
	out.surf = _surf(r)
	out.crickets = _crickets(r)
	out.bustle = _bustle(r)
	out.fire = _fire(r)
	out.deep = _deep(r)
	out.fray = _fray(r)
	# [seconds, [[from, till, Hz, Hz, warble Hz, warble depth, loudness], ...]]
	out.lark = _song(1.5, [[0.0, 0.10, 3300, 4100, 0, 0, 0.5], [0.14, 0.24, 4200, 3600, 0, 0, 0.5], [0.28, 0.62, 3900, 4300, 26, 420, 0.6], [0.68, 0.78, 3200, 4400, 0, 0, 0.5], [0.84, 1.36, 4100, 3700, 19, 500, 0.5]])
	out.finch = _song(1.1, [[0.0, 0.08, 2900, 3300, 0, 0, 0.6], [0.13, 0.21, 2900, 3300, 0, 0, 0.6], [0.26, 0.34, 2900, 3300, 0, 0, 0.6], [0.40, 0.92, 3900, 2500, 13, 180, 0.6]])
	out.thrush = _song(1.3, [[0.0, 0.22, 2100, 2600, 0, 0, 0.7], [0.30, 0.50, 2700, 1900, 0, 0, 0.6], [0.60, 0.74, 2300, 2300, 34, 260, 0.6], [0.84, 1.16, 2500, 3100, 0, 0, 0.6]])
	out.cuckoo = _song(1.0, [[0.0, 0.20, 660, 650, 0, 0, 0.8], [0.36, 0.68, 525, 515, 0, 0, 0.8]])
	out.owl = _song(2.6, [[0.0, 0.48, 370, 350, 0, 0, 0.8], [1.12, 1.24, 350, 350, 0, 0, 0.4], [1.34, 2.40, 365, 325, 7, 9, 0.9]])
	out.gull = _cry(r, 1.4, [[0.0, 0.34, 1250, 820], [0.44, 0.66, 1300, 900], [0.74, 0.94, 1280, 880], [1.02, 1.20, 1200, 850]], 0.12)
	out.crow = _cry(r, 1.1, [[0.0, 0.26, 640, 500], [0.38, 0.62, 620, 480], [0.76, 0.98, 600, 470]], 0.55)
	out.bell = _ring(4.2, 233.0, [[0.5, 0.5, 0.9], [1.0, 0.8, 1.3], [1.19, 0.5, 1.8], [1.5, 0.35, 2.4], [2.0, 0.45, 2.6], [2.66, 0.2, 4.0], [4.1, 0.12, 6.0]], 0.42)
	out.anvil = _ring(0.9, 1420.0, [[1.0, 0.7, 7.0], [2.41, 0.6, 9.0], [3.87, 0.4, 13.0], [0.31, 0.5, 30.0]], 0.4)
	out.drip = _ring(0.5, 1150.0, [[1.0, 0.8, 16.0], [1.62, 0.3, 24.0]], 0.35)
	# [seconds, cutoff Hz, how fast it dies, a knock's Hz, how much knock, loudness]
	out.step_grass = _tread(r, 0.13, 1500.0, 26.0, 90.0, 0.25, 0.30)
	out.step_stone = _tread(r, 0.09, 3800.0, 62.0, 320.0, 0.45, 0.34)
	out.step_wood = _tread(r, 0.16, 1100.0, 30.0, 150.0, 0.85, 0.42)
	out.step_snow = _tread(r, 0.20, 2600.0, 15.0, 70.0, 0.05, 0.30)
	out.step_water = _tread(r, 0.30, 2100.0, 11.0, 420.0, 0.12, 0.42)
	out.hoof = _tread(r, 0.14, 700.0, 28.0, 82.0, 0.80, 0.55)
	out.hoof_stone = _tread(r, 0.12, 2900.0, 45.0, 610.0, 0.75, 0.42)
	out.cart = out.deep # low rolling noise if the recording is missing
	out.gate_hit = _tread(r, 0.47, 630.0, 12.0, 83.0, 0.68, 0.54)
	out.gate_break = _tread(r, 0.86, 2400.0, 6.0, 96.0, 0.36, 0.64)
	out.wall_fall = _tread(r, 1.4, 560.0, 3.6, 64.0, 0.18, 0.65)
	out.bow_draw = _tread(r, 0.5, 950.0, 6.0, 160.0, 0.12, 0.22)
	out.arrow_pass = _tread(r, 0.20, 2400.0, 20.0, 540.0, 0.08, 0.26)
	out.arrow_land = _tread(r, 0.18, 900.0, 32.0, 180.0, 0.55, 0.40)
	_raw = out

static func _k(hz: float) -> float: return 1.0 - exp(-TAU * hz / RATE)

## The end is laid over the beginning, so that going round again cannot be heard.
static func _seam(x: PackedFloat32Array, over: int, loud: float) -> PackedFloat32Array:
	var n := x.size() - over
	var out := x.slice(0, n)
	for i in over:
		var t := float(i) / over
		out[i] = x[i] * sqrt(t) + x[n + i] * sqrt(1.0 - t)
	var top := 0.001
	for q in out: top = maxf(top, absf(q))
	for i in n: out[i] *= loud / top
	return out

static func _wind(r: RandomNumberGenerator) -> PackedFloat32Array:
	var n := RATE * 9
	var x := PackedFloat32Array()
	x.resize(n + 8000)
	var a := 0.0
	var b := 0.0
	var c := 0.0
	for i in x.size():
		var t := float(i) / n * TAU
		var gust := 0.55 + 0.28 * sin(t * 2.0) + 0.17 * sin(t * 5.0 + 1.0)
		var q := r.randf_range(-1.0, 1.0)
		a += (q - a) * (0.035 + 0.055 * gust)
		b += (a - b) * 0.10
		c += (b - c) * 0.012 # what is too low to be anything but rumble
		x[i] = (b - c) * gust
	return _seam(x, 8000, 0.8)

static func _rain(r: RandomNumberGenerator) -> PackedFloat32Array:
	var n := RATE * 5
	var x := PackedFloat32Array()
	x.resize(n + 4000)
	var a := 0.0
	var b := 0.0
	var drop := 0.0
	var hz := 0.1
	for i in x.size():
		var q := r.randf_range(-1.0, 1.0)
		a += (q - a) * 0.55
		b += (a - b) * 0.09
		if r.randf() < 0.004:
			drop = r.randf_range(0.2, 0.9)
			hz = r.randf_range(0.25, 0.75)
		drop *= 0.992
		x[i] = (a - b) * 0.5 + sin(i * hz) * drop * 0.22
	return _seam(x, 4000, 0.7)

static func _river(r: RandomNumberGenerator) -> PackedFloat32Array:
	var n := RATE * 6
	var x := PackedFloat32Array()
	x.resize(n + 5000)
	var a := 0.0
	var b := 0.0
	var lump := 0.0
	var ph := [0.0, 0.0, 0.0]
	var hz := [0.1, 0.13, 0.17]
	var on := [0.0, 0.0, 0.0]
	for i in x.size():
		a += (r.randf_range(-1.0, 1.0) - a) * 0.22
		b += (a - b) * 0.05
		if i % 900 == 0: lump = r.randf_range(0.5, 1.0)
		var s := (a - b) * (0.6 + lump * 0.3)
		for k in 3: # bubbles: short notes that rise as they go
			if on[k] < 0.02 and r.randf() < 0.0016:
				on[k] = r.randf_range(0.3, 1.0)
				hz[k] = r.randf_range(0.10, 0.26)
			on[k] *= 0.9982
			hz[k] *= 1.00006
			ph[k] += hz[k]
			s += sin(ph[k]) * on[k] * 0.16
		x[i] = s
	return _seam(x, 5000, 0.7)

static func _surf(r: RandomNumberGenerator) -> PackedFloat32Array:
	var n := RATE * 11
	var x := PackedFloat32Array()
	x.resize(n + 8000)
	var a := 0.0
	var b := 0.0
	for i in x.size():
		var t := fmod(float(i) / n * 2.0 + (0.06 if i > n / 2 else 0.0), 1.0) # two waves: a rise, the break, a long hiss back
		var wave := smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(0.34, 1.0, t))
		a += (r.randf_range(-1.0, 1.0) - a) * (0.05 + 0.40 * wave)
		b += (a - b) * 0.02
		x[i] = (a - b) * (0.14 + 0.86 * wave * wave)
	return _seam(x, 8000, 0.8)

static func _crickets(r: RandomNumberGenerator) -> PackedFloat32Array:
	var n := RATE * 6
	var x := PackedFloat32Array()
	x.resize(n + 2000)
	for who in 5:
		var hz := r.randf_range(3900.0, 4900.0) * TAU / RATE
		var every := r.randf_range(0.55, 1.05)
		var off := r.randf()
		var loud := r.randf_range(0.25, 1.0)
		for i in x.size():
			var t := fmod(float(i) / RATE + off, every)
			if t > 0.17: continue
			x[i] += sin(i * hz) * pow(maxf(sin(t * TAU * 17.6), 0.0), 2.0) * loud * 0.2
	return _seam(x, 2000, 0.45)

static func _bustle(r: RandomNumberGenerator) -> PackedFloat32Array: # talk too far off to follow
	var n := RATE * 9
	var x := PackedFloat32Array()
	x.resize(n + 6000)
	for who in 7:
		var pitch := r.randf_range(95.0, 215.0)
		var mouth := 500.0
		var want := 500.0
		var loud := 0.0
		var aim := 0.0
		var left := 0
		var ph := 0.0
		var a := 0.0
		var b := 0.0
		var bend := 1.0
		for i in x.size():
			left -= 1
			if left <= 0: # the next syllable, or a breath
				left = int(r.randf_range(0.09, 0.26) * RATE)
				aim = 0.0 if r.randf() < 0.36 else r.randf_range(0.4, 1.0)
				want = r.randf_range(320.0, 1100.0)
				bend = r.randf_range(0.9, 1.15)
			loud += (aim - loud) * 0.0011
			mouth += (want - mouth) * 0.0014
			ph += pitch * bend / RATE
			var buzz := fposmod(ph, 1.0) * 2.0 - 1.0 + r.randf_range(-0.35, 0.35)
			var k := mouth * TAU / RATE # two poles that ring at the shape of the mouth
			b += k * (buzz - a - b * 0.55)
			a += k * b
			x[i] += b * loud * 0.2
	return _seam(x, 6000, 0.6)

static func _fire(r: RandomNumberGenerator) -> PackedFloat32Array:
	var n := RATE * 5
	var x := PackedFloat32Array()
	x.resize(n + 3000)
	var a := 0.0
	var b := 0.0
	var pop := 0.0
	for i in x.size():
		var q := r.randf_range(-1.0, 1.0)
		a += (q - a) * 0.03
		b += (a - b) * 0.004
		if r.randf() < 0.0007: pop = r.randf_range(0.15, 1.0)
		pop *= 0.985
		x[i] = (a - b) * 0.8 + q * pop * 0.5
	return _seam(x, 3000, 0.7)

static func _deep(r: RandomNumberGenerator) -> PackedFloat32Array: # air moving a long way under the ground
	var n := RATE * 10
	var x := PackedFloat32Array()
	x.resize(n + 8000)
	var a := 0.0
	var b := 0.0
	for i in x.size():
		var t := float(i) / n * TAU
		a += (r.randf_range(-1.0, 1.0) - a) * 0.02
		b += (a - b) * 0.04
		var hum := sin(float(i) / RATE * TAU * 55.0) * (0.5 + 0.5 * sin(t)) + sin(float(i) / RATE * TAU * 82.4) * (0.5 + 0.5 * sin(t * 2.0 + 2.0)) * 0.6
		x[i] = b * 1.5 + hum * 0.035
	return _seam(x, 8000, 0.7)

static func _fray(r: RandomNumberGenerator) -> PackedFloat32Array: # a great many people fighting, from some way off
	var n := RATE * 8
	var x := PackedFloat32Array()
	x.resize(n + 6000)
	var a := 0.0
	var b := 0.0
	for i in x.size():
		var t := float(i) / n * TAU
		a += (r.randf_range(-1.0, 1.0) - a) * 0.085
		b += (a - b) * 0.02
		x[i] = (a - b) * (0.42 + 0.13 * sin(t * 3.0) + 0.10 * sin(t * 7.0 + 1.0))
	for k in 58: # steel on steel, and on wood
		var at := r.randi_range(0, x.size() - 7000)
		var steel := r.randf() < 0.6
		var hz := (r.randf_range(1500.0, 3400.0) if steel else r.randf_range(130.0, 260.0)) * TAU / RATE
		var loud := r.randf_range(0.04, 0.22) * (1.0 if steel else 1.6)
		for i in 5200: x[at + i] += (sin(i * hz) + sin(i * hz * 1.47) * 0.5) * loud * exp(-i * (0.0011 if steel else 0.0022))
	return _seam(x, 6000, 0.7)

static func _song(length: float, notes: Array) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(int(length * RATE))
	for q in notes:
		var ph := 0.0
		var n := int((q[1] - q[0]) * RATE)
		for i in n:
			var t := float(i) / n
			ph += (lerpf(q[2], q[3], t) + sin(float(i) / RATE * TAU * q[4]) * q[5]) / RATE * TAU
			x[int(q[0] * RATE) + i] += (sin(ph) + sin(ph * 2.0) * 0.12) * pow(sin(PI * t), 0.6) * q[6] * 0.5
	return x

static func _cry(r: RandomNumberGenerator, length: float, notes: Array, rasp: float) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(int(length * RATE))
	for q in notes:
		var ph := 0.0
		var a := 0.0
		var n := int((q[1] - q[0]) * RATE)
		for i in n:
			var t := float(i) / n
			ph += lerpf(q[2], q[3], t) * (1.0 + r.randf_range(-rasp, rasp) * 0.5) / RATE * TAU
			var s := sin(ph) * 0.5 + sin(ph * 2.0) * 0.4 + sin(ph * 3.0) * 0.25 + r.randf_range(-rasp, rasp) * 0.5
			a += (s - a) * 0.5
			x[int(q[0] * RATE) + i] = a * pow(sin(PI * minf(t * 1.02, 1.0)), 0.5) * 0.45
	return x

static func _ring(length: float, hz: float, parts: Array, loud: float) -> PackedFloat32Array: # parts: [ratio, loudness, how fast it dies]
	var x := PackedFloat32Array()
	x.resize(int(length * RATE))
	for i in x.size():
		var t := float(i) / RATE
		var s := 0.0
		for q in parts: s += sin(t * TAU * hz * q[0]) * q[1] * exp(-t * q[2])
		x[i] = s * loud * minf(t * 700.0, 1.0) * minf((length - t) * 20.0, 1.0)
	return x

static func _tread(r: RandomNumberGenerator, length: float, cut: float, dies: float, knock: float, much: float, loud: float) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(int(length * RATE))
	var a := 0.0
	var k := _k(cut)
	var top := 0.001
	for i in x.size():
		var t := float(i) / RATE
		a += (r.randf_range(-1.0, 1.0) - a) * k
		x[i] = (a * (1.0 - much) + sin(t * TAU * knock * (1.0 - t * 1.2)) * much * 0.7) * exp(-t * dies) * minf(t * 500.0, 1.0) * minf((length - t) * 60.0, 1.0)
		top = maxf(top, absf(x[i]))
	for i in x.size(): x[i] *= loud / top
	return x
