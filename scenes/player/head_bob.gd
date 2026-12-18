class_name HeadBob
extends Node3D
## Bobs the camera in time with the player's steps and dips it on landing.
## Turned off by the "head_bob" setting.

@export var player: Player
## x = side to side, y = up and down, in meters.
@export var walk_amplitude: Vector2 = Vector2(0.025, 0.04)
@export var sprint_amplitude: Vector2 = Vector2(0.04, 0.07)
## Camera dip per m/s of landing speed.
@export var landing_dip: float = 0.03
@export var max_landing_dip: float = 0.2

var _enabled: bool = true
var _rest: Vector3
var _amount: float = 0.0
var _sprint_mix: float = 0.0
var _land_offset: float = 0.0
var _land_velocity: float = 0.0


func _ready() -> void:
	_rest = position
	_enabled = Settings.get_value(&"head_bob")
	Settings.changed.connect(_on_setting_changed)
	player.landed.connect(_on_landed)


func _process(delta: float) -> void:
	if not _enabled:
		position = _rest
		return
	var moving := 1.0 if player.ground_speed > 0.3 else 0.0
	_amount = move_toward(_amount, moving, delta * 4.0)
	_sprint_mix = move_toward(_sprint_mix, 1.0 if player.is_sprinting else 0.0, delta * 3.0)
	var amplitude := walk_amplitude.lerp(sprint_amplitude, _sprint_mix) * _amount
	var phase := player.stride_phase
	# Lowest at each footfall; sways once to each side over two steps.
	var vertical := -amplitude.y * cos(TAU * phase)
	var lateral := amplitude.x * sin(PI * phase)
	# Critically damped spring back from a landing dip.
	var stiffness := 90.0
	_land_velocity += (-stiffness * _land_offset - 2.0 * sqrt(stiffness) * _land_velocity) * delta
	_land_offset += _land_velocity * delta
	position = _rest + Vector3(lateral, vertical + _land_offset, 0.0)


func _on_landed(fall_speed: float) -> void:
	if _enabled and fall_speed > 1.5:
		_land_offset = -minf(fall_speed * landing_dip, max_landing_dip)
		_land_velocity = 0.0


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"head_bob":
		_enabled = value
