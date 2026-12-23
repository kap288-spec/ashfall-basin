class_name CrewAvatar
extends NpcFigure
## Another player in a co-op game, as everyone else sees them: Cal (the
## host, look "cal") or one of the field crew ("crew_1" to "crew_3"), with
## their name over their head. It follows the poses their game sends
## (CoopSession): it glides to where they are, faces where they look, and
## walks or runs in step with their speed. Lying in a bunk it lies down;
## riding, it sits. It has no collider, so players never snag on each other.

## Seconds over which a new position is eased in (poses come about 15 times
## a second).
const FOLLOW := 0.09
## Meters per step at a walk and at a run, and how high a foot lifts.
const WALK_STRIDE := 0.95
const RUN_STRIDE := 1.7
const FOOT_LIFT := 0.13
## How far the arms swing (radians) at full stride.
const ARM_SWING := 0.42
## The name is shown within this many meters.
const NAME_RANGE := 70.0
## Riding: how far below the seat their feet's point is (a seated player's
## eyes are Player.SEAT_EYE over it, standing ones 1.62 over the ground),
## and where their boots rest, in the body's space (on the footrests).
const SEAT_DROP := 1.62 - Player.SEAT_EYE
const RIDING_FEET := Vector3(0.27, 0.32, -0.3)

var peer: int = 0
var player_name: String = ""
## What the last pose said.
var velocity: Vector3 = Vector3.ZERO
var look_pitch: float = 0.0
var riding: bool = false
var asleep: bool = false
var down: bool = false
## Riding: the quad seat they're on in this game (CoopSession sets it every
## frame), so they move exactly with it instead of easing after it.
var on_seat: Node3D

var _goal: Vector3 = Vector3.ZERO
var _goal_yaw: float = 0.0
var _have_pose: bool = false
var _phase: float = 0.0
var _walk: float = 0.0
var _rest_feet: Array[Vector3] = []
var _name_label: Label3D


static func look_for_slot(slot: int) -> String:
	return "cal" if slot <= 0 else "crew_%d" % clampi(slot, 1, 3)


## Builds the figure for a player in `slot` with their name over them.
func setup_player(peer_id: int, slot: int, shown_name: String) -> void:
	peer = peer_id
	player_name = shown_name
	setup(look_for_slot(slot))
	name = "Crew_%d" % peer_id
	var collider := get_node_or_null(^"Collider")
	if collider:
		collider.free()
	_rest_feet = _feet.duplicate()
	visible = false # Until its first pose comes in.
	_name_label = Label3D.new()
	_name_label.name = "Name"
	_name_label.text = shown_name
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.fixed_size = true
	_name_label.pixel_size = 0.0011
	_name_label.font_size = 26
	_name_label.outline_size = 8
	_name_label.modulate = Color(1.0, 0.96, 0.88)
	_name_label.outline_modulate = Color(0.05, 0.05, 0.05, 0.8)
	_name_label.position = Vector3(0.0, float(_l["height"]) + 0.32, 0.0)
	add_child(_name_label)
	add_to_group(&"crew_avatar")


## Takes a pose from their game: where they stand (feet), which way they
## face and look, how fast they move and what they're doing.
func apply_pose(at: Vector3, yaw: float, pitch: float, moving: Vector3, flags: int) -> void:
	_goal = at
	_goal_yaw = yaw
	look_pitch = pitch
	velocity = moving
	riding = flags & 1 != 0
	asleep = flags & 2 != 0
	down = flags & 4 != 0
	if not _have_pose:
		_have_pose = true
		global_position = at
		rotation.y = yaw
	visible = true


## Where their eyes are, for animals and the minimap.
func eye_position() -> Vector3:
	return global_position + Vector3(0.0, 1.6, 0.0)


## The way they face on the ground (unit, Y up = 0).
func facing() -> Vector3:
	return -global_basis.z


func _process(delta: float) -> void:
	if _body == null or not _have_pose:
		return
	var follow := 1.0 - exp(-delta / FOLLOW)
	var seated := on_seat != null and is_instance_valid(on_seat)
	if seated:
		global_position = on_seat.global_position - Vector3.UP * SEAT_DROP
		rotation.y = Player.heading_of(on_seat.global_basis)
	else:
		global_position = global_position.lerp(_goal, follow)
		rotation.y = lerp_angle(rotation.y, _goal_yaw, follow)
	var speed := Vector2(velocity.x, velocity.z).length()
	var moving := 0.0 if riding or seated or asleep or down else clampf(speed / 0.8, 0.0, 1.0)
	_walk = move_toward(_walk, moving, delta * 4.0)
	var stride := lerpf(WALK_STRIDE, RUN_STRIDE, clampf((speed - 2.2) / 3.2, 0.0, 1.0))
	_phase = fmod(_phase + speed / stride * PI * delta, TAU)
	_step_feet(stride)
	if riding or seated:
		for i in mini(_feet.size(), 2):
			_feet[i] = Vector3(RIDING_FEET.x * signf(_rest_feet[i].x), RIDING_FEET.y, RIDING_FEET.z)
	# Look where they look: a point ahead at their view's pitch.
	var ahead := Vector3(-sin(_goal_yaw), 0.0, -cos(_goal_yaw)) if seated else -global_basis.z
	face(eye_position() + (ahead * cos(look_pitch) + Vector3.UP * sin(look_pitch)) * 6.0)
	super._process(delta)
	_swing_arms()
	if asleep or down:
		# On their back, head behind, the body's middle over where they are.
		_body.rotation.x = PI * 0.5
		_body.position = Vector3(0.0, 0.2, -0.85)
	else:
		_body.rotation.x = 0.0
		_body.position = Vector3(0.0, -absf(sin(_phase)) * 0.035 * _walk, 0.0)
	_update_name()


## Moves the planted feet through a stride: each foot slides back on the
## ground and swings forward through the air, opposite the other.
func _step_feet(stride: float) -> void:
	if _rest_feet.size() != 2:
		return
	for i in 2:
		var t := _phase + (PI if i == 1 else 0.0)
		var reach := -cos(t) * stride * 0.32 * _walk
		var lift := maxf(sin(t), 0.0) * FOOT_LIFT * _walk
		_feet[i] = _rest_feet[i] + Vector3(0.0, lift, -reach)


## Swings each arm against its leg.
func _swing_arms() -> void:
	for i in mini(_arms.size(), 2):
		var t := _phase + (0.0 if i == 1 else PI)
		var swing := -cos(t) * ARM_SWING * _walk
		_arms[i].basis = Basis(Vector3.RIGHT, swing) * _arms[i].basis


func _update_name() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _name_label == null:
		return
	var d := camera.global_position.distance_to(global_position)
	_name_label.visible = d < NAME_RANGE
	_name_label.modulate.a = clampf((NAME_RANGE - d) / 15.0, 0.0, 1.0)
