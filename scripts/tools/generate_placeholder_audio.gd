extends SceneTree
## Synthesizes placeholder sounds that no CC0 pack in the project covers:
## wind, creek, crickets, birdsong, owl hoots, gravel and water footsteps, and
## breathing. All are stand-ins until the audio pass (milestone 11).
##
## Run from the repo root:
##   godot --headless --path . -s scripts/tools/generate_placeholder_audio.gd

const RATE_AMBIENT := 22050
const RATE_DETAIL := 44100

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 7341
	_save(_wind(30.0), RATE_AMBIENT, "res://audio/ambience/wind_loop.wav")
	_save(_creek(20.0), RATE_AMBIENT, "res://audio/ambience/creek_loop.wav")
	_save(_crickets(24.0), RATE_DETAIL, "res://audio/ambience/crickets_loop.wav")
	for i in 6:
		_save(_bird_song(i), RATE_DETAIL, "res://audio/animals/bird_song_%02d.wav" % i)
	for i in 2:
		_save(_owl_hoot(i), RATE_AMBIENT, "res://audio/animals/owl_hoot_%02d.wav" % i)
	for i in 5:
		_save(_gravel_step(), RATE_DETAIL, "res://audio/sfx/footsteps/gravel/gravel_step_%02d.wav" % i)
		_save(_water_step(), RATE_DETAIL, "res://audio/sfx/footsteps/water/water_step_%02d.wav" % i)
	_save(_breathing(), RATE_AMBIENT, "res://audio/sfx/player/breathing_loop.wav")
	quit()


# --- Building blocks -------------------------------------------------------

func _noise() -> float:
	return rng.randf_range(-1.0, 1.0)


## Smoothed random walk in 0..1, sampled once per `step` samples.
func _smooth_random(count: int, step: int, low: float, high: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	var a := rng.randf_range(low, high)
	var b := rng.randf_range(low, high)
	for i in count:
		var k := i % step
		if k == 0:
			a = b
			b = rng.randf_range(low, high)
		var t := float(k) / float(step)
		t = t * t * (3.0 - 2.0 * t)
		out[i] = lerpf(a, b, t)
	return out


## Chamberlin state-variable band-pass filter over a buffer with a per-sample center frequency.
func _bandpass(input: PackedFloat32Array, freqs: PackedFloat32Array, rate: int, q: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(input.size())
	var low := 0.0
	var band := 0.0
	var damp := 1.0 / q
	for i in input.size():
		var f := 2.0 * sin(PI * minf(freqs[i], rate * 0.2) / rate)
		low += f * band
		var high := input[i] - low - damp * band
		band += f * high
		out[i] = band
	return out


func _lowpass(input: PackedFloat32Array, cutoff: float, rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(input.size())
	var a := 1.0 - exp(-TAU * cutoff / rate)
	var y := 0.0
	for i in input.size():
		y += a * (input[i] - y)
		out[i] = y
	return out


## Makes a seamless loop: the last `fade` samples are crossfaded into the start.
func _make_loop(buf: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var length := buf.size() - fade
	var out := buf.slice(0, length)
	for i in fade:
		var t := float(i) / float(fade)
		out[i] = buf[i] * sqrt(t) + buf[length + i] * sqrt(1.0 - t)
	return out


func _normalize(buf: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in buf:
		m = maxf(m, absf(v))
	var g := peak / m
	for i in buf.size():
		buf[i] *= g
	return buf


func _silence(seconds: float, rate: int) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(seconds * rate))
	return buf


## Adds a sine tone with an exponential decay at a start sample.
func _add_tone(buf: PackedFloat32Array, start: int, length: int, freq_from: float, freq_to: float,
		amp: float, rate: int, attack: float = 0.004) -> void:
	var phase := 0.0
	for i in length:
		var idx := start + i
		if idx < 0 or idx >= buf.size():
			continue
		var t := float(i) / float(length)
		var f := lerpf(freq_from, freq_to, t)
		phase += TAU * f / rate
		var env := minf(1.0, (float(i) / rate) / attack) * sin(PI * t)
		buf[idx] += sin(phase) * amp * env


## Fades the last 15 ms to silence so one-shots never end with a click.
func _fade_tail(buf: PackedFloat32Array, rate: int) -> PackedFloat32Array:
	var n := mini(int(0.015 * rate), buf.size())
	for i in n:
		buf[buf.size() - n + i] *= 1.0 - float(i + 1) / n
	return buf


func _save(buf: PackedFloat32Array, rate: int, path: String) -> void:
	if not path.ends_with("_loop.wav"):
		buf = _fade_tail(buf, rate)
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var err := wav.save_to_wav(path)
	print("%s  %.1fs  %s" % [path, float(buf.size()) / rate, error_string(err)])


# --- Ambience ---------------------------------------------------------------

func _wind(seconds: float) -> PackedFloat32Array:
	var rate := RATE_AMBIENT
	var fade := rate * 3
	var count := int(seconds * rate) + fade
	var brown := PackedFloat32Array()
	brown.resize(count)
	var y := 0.0
	for i in count:
		y = clampf(y + _noise() * 0.06, -1.0, 1.0) * 0.998
		brown[i] = y
	var sweep := _smooth_random(count, rate * 2, 180.0, 650.0)
	var body := _bandpass(brown, sweep, rate, 0.9)
	var gusts := _smooth_random(count, int(rate * 2.5), 0.25, 1.0)
	var whistle_freq := _smooth_random(count, rate * 3, 900.0, 1500.0)
	var white := PackedFloat32Array()
	white.resize(count)
	for i in count:
		white[i] = _noise()
	var whistle := _bandpass(white, whistle_freq, rate, 12.0)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var g := gusts[i]
		out[i] = body[i] * g + whistle[i] * 0.04 * g * g
	return _normalize(_make_loop(out, fade), 0.5)


func _creek(seconds: float) -> PackedFloat32Array:
	var rate := RATE_AMBIENT
	var fade := rate * 2
	var count := int(seconds * rate) + fade
	var white := PackedFloat32Array()
	white.resize(count)
	for i in count:
		white[i] = _noise()
	var rumble := _lowpass(white, 500.0, rate)
	var hiss_f := PackedFloat32Array()
	hiss_f.resize(count)
	hiss_f.fill(3200.0)
	var hiss := _bandpass(white, hiss_f, rate, 1.2)
	var out := PackedFloat32Array()
	out.resize(count)
	var swell := _smooth_random(count, rate, 0.7, 1.0)
	for i in count:
		out[i] = rumble[i] * 1.8 * swell[i] + hiss[i] * 0.10
	# Bubbles: short sine blips whose pitch rises as they pop.
	var bubbles := int(seconds * 55.0)
	for b in bubbles:
		var start := rng.randi_range(0, count - 1)
		var f0 := rng.randf_range(350.0, 1500.0)
		var length := int(rng.randf_range(0.012, 0.04) * rate)
		_add_tone(out, start, length, f0, f0 * rng.randf_range(1.3, 1.9), rng.randf_range(0.05, 0.18), rate, 0.002)
	return _normalize(_make_loop(out, fade), 0.5)


func _crickets(seconds: float) -> PackedFloat32Array:
	var rate := RATE_DETAIL
	var fade := rate * 2
	var count := int(seconds * rate) + fade
	var out := PackedFloat32Array()
	out.resize(count)
	# A faint dense chorus far away.
	var white := PackedFloat32Array()
	white.resize(count)
	for i in count:
		white[i] = _noise()
	var chorus_f := PackedFloat32Array()
	chorus_f.resize(count)
	chorus_f.fill(4600.0)
	var chorus := _bandpass(white, chorus_f, rate, 18.0)
	for i in count:
		var pulse := 0.5 + 0.5 * sin(TAU * 28.0 * float(i) / rate)
		out[i] = chorus[i] * 0.12 * pulse
	# A few nearer crickets, each with its own pitch and rhythm.
	for c in 5:
		var freq := rng.randf_range(4100.0, 4900.0)
		var period := rng.randf_range(0.45, 0.8)
		var pulses := rng.randi_range(3, 5)
		var amp := rng.randf_range(0.12, 0.35)
		var t := rng.randf_range(0.0, period)
		while t < float(count) / rate:
			for p in pulses:
				var start := int((t + p * 0.022) * rate)
				_add_tone(out, start, int(0.014 * rate), freq, freq * 0.99, amp, rate, 0.002)
			t += period * rng.randf_range(0.92, 1.08)
	return _normalize(_make_loop(out, fade), 0.45)


func _bird_song(kind: int) -> PackedFloat32Array:
	var rate := RATE_DETAIL
	var out := _silence(2.6, rate)
	var t := 0.05
	match kind % 6:
		0: # Falling whistled series.
			var f := rng.randf_range(4200.0, 5200.0)
			for n in rng.randi_range(5, 8):
				_add_tone(out, int(t * rate), int(0.11 * rate), f, f * 0.92, 0.5, rate)
				f *= 0.93
				t += 0.16
		1: # Two clear notes, high then low.
			var f := rng.randf_range(3600.0, 4200.0)
			_add_tone(out, int(t * rate), int(0.32 * rate), f, f * 0.98, 0.6, rate)
			_add_tone(out, int((t + 0.42) * rate), int(0.38 * rate), f * 0.84, f * 0.82, 0.6, rate)
		2: # Fast trill.
			var f := rng.randf_range(5000.0, 6000.0)
			for n in 22:
				_add_tone(out, int(t * rate), int(0.025 * rate), f, f * 0.8, 0.4, rate, 0.001)
				t += 0.04
		3: # Warbled phrase.
			for n in rng.randi_range(6, 9):
				var f := rng.randf_range(2800.0, 5200.0)
				var g := f * rng.randf_range(0.8, 1.25)
				_add_tone(out, int(t * rate), int(rng.randf_range(0.06, 0.14) * rate), f, g, 0.45, rate)
				t += rng.randf_range(0.09, 0.18)
		4: # Short chips.
			for n in rng.randi_range(3, 5):
				var f := rng.randf_range(6000.0, 7000.0)
				_add_tone(out, int(t * rate), int(0.03 * rate), f, f * 0.7, 0.5, rate, 0.001)
				t += rng.randf_range(0.18, 0.35)
		5: # Rising, questioning whistle.
			var f := rng.randf_range(2600.0, 3200.0)
			_add_tone(out, int(t * rate), int(0.5 * rate), f, f * 1.5, 0.55, rate, 0.02)
	return _normalize(out, 0.7)


func _owl_hoot(kind: int) -> PackedFloat32Array:
	var rate := RATE_AMBIENT
	var out := _silence(3.2, rate)
	var rhythm: Array = [[0.0, 0.45], [0.75, 0.16], [0.95, 0.35], [1.6, 0.5], [2.35, 0.5]]
	if kind == 1:
		rhythm = [[0.0, 0.5], [0.8, 0.5], [1.6, 0.6]]
	var base := 330.0 if kind == 0 else 290.0
	for note in rhythm:
		var start := int(float(note[0]) * rate)
		var length := int(float(note[1]) * rate)
		_add_tone(out, start, length, base * 1.02, base * 0.94, 0.7, rate, 0.06)
		_add_tone(out, start, length, base * 2.04, base * 1.88, 0.12, rate, 0.06)
	return _normalize(_lowpass(out, 1200.0, rate), 0.6)


# --- Footsteps and player ---------------------------------------------------

func _gravel_step() -> PackedFloat32Array:
	var rate := RATE_DETAIL
	var length := int(0.28 * rate)
	var out := _silence(0.3, rate)
	# Many tiny stone clicks clustered at the heel strike, thinning out.
	var grains := rng.randi_range(70, 110)
	for g in grains:
		var when := pow(rng.randf(), 2.2) * 0.2
		var start := int(when * rate)
		var glen := int(rng.randf_range(0.0008, 0.003) * rate)
		var amp := rng.randf_range(0.2, 1.0) * (1.0 - when * 3.0)
		for i in glen:
			if start + i < out.size():
				out[start + i] += _noise() * amp * (1.0 - float(i) / glen)
	var bright := PackedFloat32Array()
	bright.resize(out.size())
	bright.fill(2600.0)
	out = _bandpass(out, bright, rate, 0.7)
	# Low thump of the boot.
	var thump := _lowpass(_noise_burst(length, rate, 0.003, 0.06), 180.0, rate)
	for i in thump.size():
		out[i] += thump[i] * 3.0
	return _normalize(out, 0.8)


func _water_step() -> PackedFloat32Array:
	var rate := RATE_DETAIL
	var length := int(0.5 * rate)
	var splash := _noise_burst(length, rate, 0.01, 0.16)
	var sweep := PackedFloat32Array()
	sweep.resize(length)
	for i in length:
		sweep[i] = lerpf(2200.0, 700.0, float(i) / length)
	var out := _bandpass(splash, sweep, rate, 0.8)
	for b in rng.randi_range(8, 14):
		var start := int(rng.randf_range(0.05, 0.35) * rate)
		var f0 := rng.randf_range(500.0, 1400.0)
		_add_tone(out, start, int(rng.randf_range(0.015, 0.04) * rate), f0, f0 * 1.6, 0.25, rate, 0.002)
	var plunge := _lowpass(_noise_burst(length, rate, 0.005, 0.09), 250.0, rate)
	for i in length:
		out[i] += plunge[i] * 2.0
	return _normalize(out, 0.8)


func _noise_burst(length: int, rate: int, attack: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(length)
	for i in length:
		var t := float(i) / rate
		var env := minf(1.0, t / attack) * exp(-t / decay)
		out[i] = _noise() * env
	return out


func _breathing() -> PackedFloat32Array:
	var rate := RATE_AMBIENT
	var cycle := 0.95
	var cycles := 6
	var count := int(cycle * cycles * rate)
	var white := PackedFloat32Array()
	white.resize(count)
	for i in count:
		white[i] = _noise()
	var formant_a := PackedFloat32Array()
	formant_a.resize(count)
	formant_a.fill(750.0)
	var formant_b := PackedFloat32Array()
	formant_b.resize(count)
	formant_b.fill(1900.0)
	var a := _bandpass(white, formant_a, rate, 2.5)
	var b := _bandpass(white, formant_b, rate, 3.0)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var t := fmod(float(i) / rate, cycle) / cycle
		var env := 0.0
		if t < 0.4:
			env = sin(PI * t / 0.4) * 0.55 # Inhale: softer.
		elif t < 0.85:
			var u := (t - 0.4) / 0.45
			env = minf(1.0, u * 8.0) * pow(1.0 - u, 1.5) # Exhale: sharper attack.
		out[i] = (a[i] * 0.7 + b[i] * 0.3) * env
	return _normalize(out, 0.6)
