class_name HeadBob
extends Node3D
## Moves the camera the way a walking person's head moves, in time with the
## player's steps (Player.stride_phase counts up by one per step):
## - the head rises over the planted foot and drops into each footfall,
## - every footfall lands with a small jolt and nod that settle on a spring,
## - weight shifts and the head tilts toward the planted foot, step by step,
## - the body leans into starts and rocks back on stops,
## - sprinting widens the view a little,
## - standing still, the head sways with slow breathing, heavier when winded,
## - riding the quad, rocks and ruts jar it (Player.jolted).
## The "head_bob" setting turns all of it off.

@export var player: Player
@export var camera: Camera3D

@export_group("Steps")
## Rise over each step, in meters.
@export var walk_rise: float = 0.036
@export var sprint_rise: float = 0.055
## Side-to-side weight shift, in meters.
@export var walk_shift: float = 0.017
@export var sprint_shift: float = 0.024
## Head tilt with the weight shift, in degrees.
@export var walk_tilt: float = 0.5
@export var sprint_tilt: float = 0.8
## Forward surge as each foot pushes off, in meters.
@export var walk_surge: float = 0.01
@export var sprint_surge: float = 0.02

@export_group("Footfalls")
## Downward jolt at each footfall, in m/s.
@export var walk_jolt: float = 0.18
@export var sprint_jolt: float = 0.38
## Nod at each footfall, in degrees per second.
@export var walk_nod: float = 11.0
@export var sprint_nod: float = 24.0
## Jolt per m/s of landing speed after a fall or jump, and the most it can be.
@export var landing_jolt: float = 0.45
@export var max_landing_jolt: float = 3.0

@export_group("Body")
## Lean in degrees per m/s² of speeding up or slowing down, and the most.
@export var lean_per_accel: float = 0.28
@export var max_lean: float = 2.2
## Extra field of view at full sprint, in degrees.
@export var sprint_fov: float = 5.0
## Breathing sway at rest and when out of breath, in meters.
@export var breath_rest: float = 0.004
@export var breath_winded: float = 0.014

## Spring the jolts and nods settle on: stiffness and damping ratio.
const SPRING_STIFFNESS := 140.0
const SPRING_DAMPING := 0.55

var _enabled: bool = true
var _rest: Vector3
var _base_fov: float = 75.0
var _amount: float = 0.0
var _sprint_mix: float = 0.0
## Vertical jolt spring (meters) and nod spring (radians).
var _jolt: float = 0.0
var _jolt_velocity: float = 0.0
var _nod: float = 0.0
var _nod_velocity: float = 0.0
var _lean: Vector2 = Vector2.ZERO
var _last_local_velocity: Vector2 = Vector2.ZERO
var _breath_phase: float = 0.0


func _ready() -> void:
	_rest = position
	if camera:
		_base_fov = camera.fov
	_enabled = Settings.get_value(&"head_bob")
	Settings.changed.connect(_on_setting_changed)
	player.stepped.connect(_on_stepped)
	player.landed.connect(_on_landed)
	player.jolted.connect(_on_jolted)


## Normalized head motion for a step phase: x = side shift (alternates each
## step), y = rise (zero at each footfall, highest over the planted foot,
## averaging zero), z = forward surge.
static func gait(phase: float) -> Vector3:
	var s := fposmod(phase, 1.0)
	var rise := sin(PI * s) - 2.0 / PI
	var shift := sin(PI * phase)
	var surge := -cos(TAU * s)
	return Vector3(shift, rise, surge)


func _process(delta: float) -> void:
	if not _enabled:
		position = _rest
		rotation = Vector3.ZERO
		if camera:
			camera.fov = _base_fov
		return
	var walk_speed := maxf(player.walk_speed, 0.1)
	_amount = move_toward(_amount, clampf(player.ground_speed / walk_speed, 0.0, 1.0), delta * 3.0)
	var sprint_target := clampf((player.ground_speed - walk_speed) / maxf(player.sprint_speed - walk_speed, 0.1), 0.0, 1.0)
	_sprint_mix = move_toward(_sprint_mix, sprint_target, delta * 2.5)

	var g := gait(player.stride_phase)
	var rise := lerpf(walk_rise, sprint_rise, _sprint_mix)
	var shift := lerpf(walk_shift, sprint_shift, _sprint_mix)
	var tilt := deg_to_rad(lerpf(walk_tilt, sprint_tilt, _sprint_mix))
	var surge := lerpf(walk_surge, sprint_surge, _sprint_mix)

	_update_springs(delta)
	_update_lean(delta)
	var breath := _breath(delta)

	position = _rest + Vector3(
		g.x * shift * _amount,
		g.y * rise * _amount + _jolt + breath,
		-g.z * surge * _amount + _lean.x * 0.01)
	rotation = Vector3(
		_nod - deg_to_rad(_lean.x) + breath * 0.6,
		0.0,
		-g.x * tilt * _amount + deg_to_rad(_lean.y))
	if camera:
		camera.fov = _base_fov + sprint_fov * _sprint_mix


func _update_springs(delta: float) -> void:
	var omega := sqrt(SPRING_STIFFNESS)
	var damping := 2.0 * SPRING_DAMPING * omega
	_jolt_velocity += (-SPRING_STIFFNESS * _jolt - damping * _jolt_velocity) * delta
	_jolt += _jolt_velocity * delta
	_nod_velocity += (-SPRING_STIFFNESS * _nod - damping * _nod_velocity) * delta
	_nod += _nod_velocity * delta


## Lean forward when speeding up and back when slowing down (x), and a little
## sideways when changing direction (y), both in degrees.
func _update_lean(delta: float) -> void:
	var neck := player.neck
	var world := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var local := neck.global_basis.inverse() * world if neck else world
	var local_velocity := Vector2(-local.z, local.x)
	var accel := (local_velocity - _last_local_velocity) / maxf(delta, 0.0001)
	_last_local_velocity = local_velocity
	var target := Vector2(
		clampf(accel.x * lean_per_accel, -max_lean, max_lean),
		clampf(-accel.y * lean_per_accel * 0.5, -max_lean * 0.5, max_lean * 0.5))
	_lean = _lean.lerp(target, 1.0 - exp(-delta * 6.0))


## Slow breathing sway: about 15 breaths a minute at rest, up to 35 when winded.
func _breath(delta: float) -> float:
	var winded := clampf((0.7 - player.stamina.ratio) / 0.7, 0.0, 1.0) if player.stamina else 0.0
	_breath_phase += delta * lerpf(0.25, 0.6, winded)
	var amplitude := lerpf(breath_rest, breath_winded, winded) * lerpf(1.0, 0.4, _amount)
	return sin(TAU * _breath_phase) * amplitude


func _on_stepped(_foot: int) -> void:
	if not _enabled:
		return
	_jolt_velocity -= lerpf(walk_jolt, sprint_jolt, _sprint_mix) * maxf(_amount, 0.4)
	_nod_velocity -= deg_to_rad(lerpf(walk_nod, sprint_nod, _sprint_mix)) * maxf(_amount, 0.4)


func _on_landed(fall_speed: float) -> void:
	if _enabled and fall_speed > 1.5:
		var jolt := minf(fall_speed * landing_jolt, max_landing_jolt)
		_jolt_velocity -= jolt
		_nod_velocity -= jolt * 0.35


func _on_jolted(strength: float) -> void:
	if _enabled:
		var jolt := minf(strength, max_landing_jolt)
		_jolt_velocity -= jolt
		_nod_velocity -= jolt * 0.35


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"head_bob":
		_enabled = value
