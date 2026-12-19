class_name TelemetryReceiver
extends Node
## The radio-telemetry receiver: hold it up and sweep. Each collar on the
## current channel beeps louder the more directly the antenna points at it
## and the closer it is; a mortality collar beeps twice as fast. Clicking
## takes a bearing (Notebook.add_bearing), and bearings from spots 40 m apart
## cross on the map where the collar is.

signal bearing_taken(collar: String, angle: float, strength: float)

## Meters at which a collar fades out completely.
const RANGE := 2600.0

var active: bool = false
var channel: int = 0
var camera: Camera3D
var ui: GameUI
var _beep: AudioStreamPlayer
var _timer: float = 0.0


func _ready() -> void:
	_beep = AudioStreamPlayer.new()
	_beep.stream = _make_beep()
	_beep.bus = &"SFX"
	add_child(_beep)


func collars() -> Array[Collar]:
	var list: Array[Collar] = []
	for node in get_tree().get_nodes_in_group(&"collar"):
		if node is Collar:
			list.append(node)
	list.sort_custom(func(a: Collar, b: Collar) -> bool: return a.collar_id < b.collar_id)
	return list


func current() -> Collar:
	var list := collars()
	if list.is_empty():
		return null
	return list[channel % list.size()]


func next_channel() -> void:
	channel += 1
	AudioDirector.play_sfx("sfx/radio_squelch_01", -10.0)


## Signal strength 0..1 for a collar from where Cal looks.
static func strength_for(eye: Vector3, forward: Vector3, target: Vector3) -> float:
	var to := target - eye
	to.y = 0.0
	var distance := to.length()
	var flat := Vector3(forward.x, 0.0, forward.z).normalized()
	var gain := 1.0 if distance < 1.0 else maxf(flat.dot(to / distance), 0.0)
	gain = 0.12 + 0.88 * pow(gain, 6.0)
	var reach := pow(clampf(1.0 - distance / RANGE, 0.0, 1.0), 1.4)
	return clampf(gain * reach, 0.0, 1.0)


## Compass bearing of a direction: degrees clockwise from north (-z).
static func bearing_of(forward: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(forward.x, -forward.z)), 360.0)


func _process(delta: float) -> void:
	if not active or camera == null:
		return
	var collar := current()
	if collar == null:
		ui.show_receiver("no collars", 0.0, false)
		return
	var strength := strength_for(camera.global_position, -camera.global_basis.z, collar.global_position)
	ui.show_receiver(collar.collar_id, strength, collar.mortality)
	_timer -= delta
	if _timer <= 0.0:
		_timer = 1.0 / collar.pulse_rate()
		if strength > 0.02:
			_beep.volume_db = linear_to_db(clampf(strength * 1.2, 0.02, 1.0)) - 4.0
			_beep.pitch_scale = 1.0
			_beep.play()


func set_active(on: bool) -> void:
	active = on
	if not on and ui:
		ui.hide_receiver()


func take_bearing() -> void:
	var collar := current()
	if collar == null or camera == null:
		ui.show_toast("No signal.")
		return
	var forward := -camera.global_basis.z
	var strength := strength_for(camera.global_position, forward, collar.global_position)
	if strength < 0.04:
		ui.show_toast("Too faint for a bearing. Try higher ground.")
		return
	var angle := bearing_of(forward)
	Notebook.add_bearing(camera.global_position, angle, collar.collar_id, strength)
	AudioDirector.play_sfx("sfx/pencil_write_01", -8.0)
	var word := "strong" if strength > 0.6 else ("fair" if strength > 0.25 else "weak")
	ui.show_toast("Bearing %d° on %s (%s). Marked on the map." % [roundi(angle), collar.collar_id, word])
	bearing_taken.emit(collar.collar_id, angle, strength)


static func _make_beep() -> AudioStreamWAV:
	var rate := 22050
	var samples := int(rate * 0.045)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / rate
		var env := minf(1.0, float(i) / 40.0) * minf(1.0, float(samples - i) / 120.0)
		var v := sin(TAU * 1450.0 * t) * 0.6 + sin(TAU * 2900.0 * t) * 0.15
		data.encode_s16(i * 2, int(clampf(v * env, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav
