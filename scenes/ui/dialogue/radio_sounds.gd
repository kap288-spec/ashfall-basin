extends Node
## Radio static at the start of a radio line and a push-to-talk click at its
## end. Both sounds are synthesized once in code (no audio files) and play
## on the SFX bus.

const RATE := 22050

static var _static_stream: AudioStreamWAV
static var _click_stream: AudioStreamWAV

var _static_player: AudioStreamPlayer
var _click_player: AudioStreamPlayer


func _ready() -> void:
	_static_player = _make_player(-13.0)
	_click_player = _make_player(-9.0)


## A short burst of static with a squelch chirp.
func play_static() -> void:
	_static_player.stream = static_stream()
	_static_player.pitch_scale = randf_range(0.94, 1.06)
	_static_player.play()


## The little click when the speaker lets go of the talk button.
func play_click() -> void:
	_click_player.stream = click_stream()
	_click_player.play()


static func static_stream() -> AudioStreamWAV:
	if _static_stream == null:
		_static_stream = _synth_static(0.36, 1931, true)
	return _static_stream


static func click_stream() -> AudioStreamWAV:
	if _click_stream == null:
		_click_stream = _synth_static(0.09, 77, false)
	return _click_stream


func _make_player(volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	p.volume_db = volume_db
	add_child(p)
	return p


## Band-limited noise with crackle; `squelch` adds the opening chirp, and
## without it the sound is a sharp click with a short static tail.
static func _synth_static(seconds: float, seed_value: int, squelch: bool) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var low := 0.0
	var prev := 0.0
	var high := 0.0
	for i in n:
		var t := float(i) / float(n)
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.5
		high = 0.9 * (high + low - prev)
		prev = low
		var crackle := rng.randf_range(-1.0, 1.0) if rng.randf() < 0.006 else 0.0
		var s := 0.0
		if squelch:
			var env := minf(t / 0.03, 1.0) * pow(1.0 - t, 1.4)
			var chirp := sin(TAU * (1250.0 - 500.0 * t) * float(i) / RATE) * 0.22 * maxf(0.0, 1.0 - t * 6.0)
			var flutter := 0.75 + 0.25 * sin(TAU * 31.0 * float(i) / RATE)
			s = (high * 1.2 * flutter + crackle * 0.7 + chirp) * env
		else:
			var click := sin(TAU * 1900.0 * float(i) / RATE) * exp(-float(i) / (RATE * 0.004))
			var tail := high * 0.6 * minf(t * 8.0, 1.0) * pow(1.0 - t, 2.0)
			s = click * 0.9 + tail
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 24000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
