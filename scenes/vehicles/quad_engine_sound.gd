class_name QuadEngineSound
extends AudioStreamPlayer3D
## The quad's engine, made as it plays (no recording): a single-cylinder
## four-stroke, one firing every other turn of the crank. Each firing kicks a
## decaying burst of noise and an exhaust resonance; a low hum follows the
## firing rate; a lowpass opens with the throttle; a soft clip warms it. It
## turns over on the starter and catches, idles lumpy (now and then a weak
## stroke), rises and falls with the revs, and dies with a cough or two.

enum State { OFF, CRANK, RUN, DYING }

const RATE := 16000.0
const IDLE_RPM := 1350.0
const TOP_RPM := 7400.0
const CRANK_RPM := 320.0
const CRANK_SECONDS := 0.6
const DYING_SECONDS := 1.3

## Engine speed, 0 idle to 1 flat out, and how open the throttle is (0 to 1).
var revs: float = 0.0
var throttle: float = 0.0
var synth := Synth.new()
var state: State = State.OFF
var _state_time: float = 0.0
var _playback: AudioStreamGeneratorPlayback


func _ready() -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = RATE
	generator.buffer_length = 0.15
	stream = generator
	bus = &"SFX"
	volume_db = -4.0
	unit_size = 5.0
	max_distance = 150.0
	attenuation_filter_cutoff_hz = 7000.0
	doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED


func start_engine() -> void:
	if state == State.RUN or state == State.CRANK:
		return
	state = State.CRANK
	_state_time = 0.0
	synth.sputter = false
	if not playing:
		play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback


## Switched off, or `sputter`: it dies coughing.
func stop_engine(sputter: bool = false) -> void:
	if state == State.OFF or state == State.DYING:
		return
	state = State.DYING
	_state_time = 0.0
	synth.sputter = sputter


func is_running() -> bool:
	return state == State.CRANK or state == State.RUN


func _process(delta: float) -> void:
	if state == State.OFF:
		return
	_state_time += delta
	match state:
		State.CRANK:
			synth.crank = true
			synth.target_rpm = CRANK_RPM
			synth.load = 0.0
			if _state_time >= CRANK_SECONDS:
				# It catches, with a blip of revs.
				state = State.RUN
				synth.crank = false
				synth.rpm = IDLE_RPM * 1.7
		State.RUN:
			synth.target_rpm = lerpf(IDLE_RPM, TOP_RPM, clampf(revs, 0.0, 1.0))
			synth.load = clampf(throttle, 0.0, 1.0)
		State.DYING:
			synth.target_rpm = 0.0
			synth.load = 0.0
			if _state_time >= DYING_SECONDS:
				state = State.OFF
				stop()
				synth.reset()
				return
	_fill()


func _fill() -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return
	synth.prepare()
	var buffer := PackedVector2Array()
	buffer.resize(frames)
	for i in frames:
		var s := synth.next()
		buffer[i] = Vector2(s, s)
	_playback.push_buffer(buffer)


## The sound itself, one sample at a time (kept apart so tests can run it).
class Synth:
	extends RefCounted

	var rate: float = RATE
	var rpm: float = 0.0
	var target_rpm: float = 0.0
	var load: float = 0.0
	## The starter turning it over (no firing yet, only compression puffs).
	var crank: bool = false
	## Dying rough: strokes misfire.
	var sputter: bool = false
	var _cycle: float = 0.0
	var _env: float = 0.0
	var _res: float = 0.0
	var _hum: float = 0.0
	var _starter: float = 0.0
	var _noise: float = 0.0
	var _lp1: float = 0.0
	var _lp2: float = 0.0
	var _seed: int = 12345
	var _decay: float = 0.99
	var _lp_a: float = 0.1
	var _rpm_a: float = 0.0005

	func reset() -> void:
		rpm = 0.0
		target_rpm = 0.0
		_env = 0.0
		_lp1 = 0.0
		_lp2 = 0.0

	## Works out the per-sample rates for the next block (they change slowly).
	func prepare() -> void:
		_decay = exp(-(26.0 + rpm * 0.013) / rate)
		var cutoff := 320.0 + 2400.0 * load + rpm * 0.1
		_lp_a = 1.0 - exp(-TAU * cutoff / rate)
		_rpm_a = 1.0 - exp(-(9.0 if target_rpm > rpm else 3.5) / rate)

	## A random number from -1 to 1 (a cheap generator, for speed).
	func _random() -> float:
		_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
		return float(_seed) / 1073741823.5 - 1.0

	func next() -> float:
		rpm += (target_rpm - rpm) * _rpm_a
		var fire := rpm / 120.0
		_cycle += fire / rate
		if _cycle >= 1.0:
			_cycle -= 1.0
			var kick := 0.89 + _random() * 0.11
			if crank:
				kick = 0.22
			elif rpm < 250.0:
				kick = 0.0
			elif sputter and _random() > 0.3:
				kick *= 0.25 + 0.4 * absf(_random())
			elif rpm < 1900.0 and _random() > 0.9:
				kick *= 0.4
			_env = maxf(_env, kick)
		_env *= _decay
		_res = fmod(_res + (90.0 + rpm * 0.017) / rate, 1.0)
		_noise += 0.3 * (_random() - _noise)
		var x := _env * (0.7 * sin(TAU * _res) + 0.6 * _noise)
		_hum = fmod(_hum + fire * 2.0 / rate, 1.0)
		x += 0.16 * minf(rpm / 1500.0, 1.0) * sin(TAU * _hum) * (0.6 + 0.4 * load)
		if crank:
			_starter = fmod(_starter + (110.0 + 30.0 * sin(TAU * _cycle)) / rate, 1.0)
			x += 0.12 if _starter < 0.5 else -0.12
		_lp1 += _lp_a * (x - _lp1)
		_lp2 += _lp_a * (_lp1 - _lp2)
		return tanh(_lp2 * (1.6 + load)) * 0.85
