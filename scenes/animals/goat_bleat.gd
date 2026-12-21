class_name GoatBleat
extends RefCounted
## A goat's bleat made in code, for as long as audio/animals/ has no goat
## recording (FarmGoat asks AnimalSounds first, so a "goat_bleat_01.ogg"
## dropped in there takes over). A buzzy, nasal "meh-eh-eh": a glottal
## buzz through goat-like formants, with the quaver of a bleat (a fast
## wobble in pitch and loudness), breath noise, and a short rise and fall.
## A few takes per voice are made on first use and reused; a kid's voice is
## higher and shorter.

const RATE := 22050
const TABLE := 512
const TAKES := 3

static var _takes: Dictionary = {false: [], true: []}


## A bleat for an adult goat or a kid (one of a few takes).
static func pick(kid: bool) -> AudioStreamWAV:
	var list: Array = _takes[kid]
	if list.size() < TAKES:
		var take := make(kid, list.size() * 7919 + (101 if kid else 3))
		list.append(take)
		return take
	return list[randi() % list.size()]


## One bleat, the same for the same `seed_value`.
static func make(kid: bool, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var f0 := rng.randf_range(520.0, 640.0) if kid else rng.randf_range(250.0, 330.0)
	var length := rng.randf_range(0.45, 0.7) if kid else rng.randf_range(0.65, 1.05)
	var quaver := rng.randf_range(9.0, 13.0)
	var formant := 1.18 if kid else 1.0
	var table := _wavetable(f0, formant)
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var noise := 0.0
	var peak := 0.0
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		# A quick rise into the bleat and a sag at its end.
		var contour := lerpf(0.86, 1.0, smoothstep(0.0, 0.12, u)) * lerpf(1.0, 0.9, smoothstep(0.55, 1.0, u))
		var wobble := sin(TAU * quaver * t)
		var f := f0 * contour * (1.0 + 0.035 * wobble)
		phase = fmod(phase + f / RATE, 1.0)
		var x := phase * TABLE
		var i0 := int(x)
		var s := lerpf(table[i0], table[(i0 + 1) % TABLE], x - i0)
		var env := smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.72, 1.0, u))
		var am := 1.0 - 0.5 * (0.5 + 0.5 * wobble) * smoothstep(0.1, 0.25, u)
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.35)
		var v := (s * am + noise * 0.06) * env
		samples[i] = v
		peak = maxf(peak, absf(v))
	var gain := 0.8 / maxf(peak, 0.001)
	for i in n:
		data.encode_s16(i * 2, clampi(int(samples[i] * gain * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## One cycle of the buzz at `f0` through the formants (scaled by `formant`):
## a nasal murmur low down, then the "eh" of the bleat.
static func _wavetable(f0: float, formant: float) -> PackedFloat32Array:
	var peaks := [Vector3(320.0, 120.0, 0.5), Vector3(780.0, 160.0, 1.0), Vector3(1750.0, 220.0, 0.7),
		Vector3(2700.0, 300.0, 0.35), Vector3(3600.0, 400.0, 0.15)]
	var table := PackedFloat32Array()
	table.resize(TABLE)
	var top := mini(int(9000.0 / f0), 40)
	var biggest := 0.0
	for k in range(1, top + 1):
		var hz := f0 * k
		var gain := 0.0
		for p: Vector3 in peaks:
			var d := (hz - p.x * formant) / p.y
			gain += p.z / (1.0 + d * d)
		gain = (0.12 + gain) / pow(k, 0.7)
		for i in TABLE:
			table[i] += gain * sin(TAU * k * i / TABLE + k * 0.7)
	for v in table:
		biggest = maxf(biggest, absf(v))
	for i in TABLE:
		table[i] /= maxf(biggest, 0.001)
	return table
