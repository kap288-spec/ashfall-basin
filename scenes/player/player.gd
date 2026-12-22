class_name Player
extends CharacterBody3D
## First-person movement: walking, sprinting, jumping and looking around.
## Steps are counted by distance walked, so footsteps and head bob stay in time
## with the actual stride on every surface and speed.
##
## The camera rig (Neck) is top-level and follows the body's interpolated
## position every rendered frame, so movement stays smooth on high refresh
## displays while physics runs at a fixed rate. Looking turns the Neck, not the
## body.

signal stepped(foot: int)
signal landed(fall_speed: float)
signal jumped
## Something jarred Cal (the quad hitting a rock or a rut), for the head bob.
signal jolted(strength: float)

## A brisk hiking walk and a run, in m/s.
@export var walk_speed: float = 2.2
@export var sprint_speed: float = 5.4
## m/s² when speeding up on the ground: about half a second to reach a walk.
@export var acceleration: float = 6.0
## m/s² when slowing down on the ground: a walk stops within one step.
@export var deceleration: float = 10.0
@export var air_control: float = 2.5
@export var jump_velocity: float = 4.2
@export var jump_stamina_cost: float = 6.0
## Meters per step while walking and sprinting (about 2.3 and 3 steps a second).
@export var walk_stride: float = 0.95
@export var sprint_stride: float = 1.75
@export var eye_height: float = 1.62
@export var max_pitch_deg: float = 88.0
## How much walking uphill slows you, at a 100% grade.
@export var uphill_slowdown: float = 0.6

## Riding: eyes above the seat, how far Cal can look to either side of
## straight ahead and up or down, and how much of the quad's lean the view
## takes.
const SEAT_EYE := 0.7
const SEAT_LOOK_DEG := 110.0
const SEAT_PITCH_DEG := 70.0
const SEAT_LEAN := 0.6
## Seconds the view takes to swing round to face ahead after Cal sits down.
const SEAT_SETTLE := 0.5
## Where the view settles after sitting down: a little down, at the trail
## ahead and the handlebars.
const SEAT_REST_PITCH_DEG := -12.0

@onready var neck: Node3D = $Neck
@onready var head: Node3D = $Neck/Bob/Head
@onready var stamina: Stamina = $Stamina
@onready var surface_probe: SurfaceProbe = $SurfaceProbe

var is_sprinting: bool = false
## Set during a face-to-face conversation: Cal stands still (they can still
## look around) until it ends.
var hold_still: bool = false
## Set while Cal's hands are busy on screen (FirstPersonArms): no walking,
## jumping or looking around, and no items or E, until it's done.
var busy: bool = false
## Set each physics frame by RiverCurrent: how the water pushes Cal (m/s)
## and how deep Cal is wading (0 dry, 1 deep). Walking in water is already
## slowed by its surface type.
var current_push: Vector3 = Vector3.ZERO
var wading: float = 0.0
## Horizontal speed on the ground, in m/s.
var ground_speed: float = 0.0
## Counts up by one per step.
var stride_phase: float = 0.0
## The quad's seat while Cal rides it (null on foot).
var seat: Node3D
## Where Cal looks while riding, relative to straight ahead.
var _seat_look: float = 0.0
## Counts down after sitting down while the view swings round to face ahead.
var _seat_settle: float = 0.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _was_on_floor: bool = true
var _fall_speed: float = 0.0


func _ready() -> void:
	add_to_group(&"player")
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.45
	neck.top_level = true
	neck.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	neck.rotation.y = rotation.y
	rotation.y = 0.0
	_sync_neck()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity: float = Settings.get_value(&"mouse_sensitivity")
		var motion := (event as InputEventMouseMotion).relative
		_look(-motion.x * sensitivity, -motion.y * sensitivity)
	elif event is InputEventMouseButton and event.is_pressed() and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick != Vector2.ZERO:
		var speed: float = Settings.get_value(&"controller_look_speed")
		_look(-stick.x * speed * delta, -stick.y * speed * delta)
	_sync_neck()


func _physics_process(delta: float) -> void:
	if seat:
		_ride(delta)
		return
	var input := Vector2.ZERO if hold_still or busy else \
		Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var yaw_basis := Basis(Vector3.UP, neck.rotation.y)
	var direction := yaw_basis * Vector3(input.x, 0.0, input.y)
	var on_floor := is_on_floor()

	var wants_sprint := Input.is_action_pressed(&"sprint") and input.y < -0.3 and on_floor
	is_sprinting = stamina.update(delta, wants_sprint)

	var surface := surface_probe.surface
	var target_speed := (sprint_speed if is_sprinting else walk_speed) * Surface.speed_multiplier(surface)
	if on_floor and direction.length_squared() > 0.0:
		var uphill := -direction.normalized().dot(get_floor_normal())
		target_speed *= 1.0 - clampf(uphill, 0.0, 1.0) * uphill_slowdown
	var target := Vector2(direction.x, direction.z) * target_speed + Vector2(current_push.x, current_push.z)
	var horizontal := Vector2(velocity.x, velocity.z)
	var rate := air_control
	if on_floor:
		rate = acceleration if target.length() > horizontal.length() else deceleration
	horizontal = horizontal.move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y

	if on_floor:
		if not hold_still and not busy and Input.is_action_just_pressed(&"jump") and stamina.try_spend(jump_stamina_cost):
			velocity.y = jump_velocity
			jumped.emit()
	else:
		velocity.y -= _gravity * delta
		_fall_speed = maxf(_fall_speed, -velocity.y)

	move_and_slide()

	on_floor = is_on_floor()
	if on_floor and not _was_on_floor:
		landed.emit(_fall_speed)
		_fall_speed = 0.0
	_was_on_floor = on_floor
	ground_speed = Vector2(velocity.x, velocity.z).length() if on_floor else 0.0
	_advance_stride(delta, surface)


func _advance_stride(delta: float, surface: Surface.Type) -> void:
	var before := floorf(stride_phase)
	if ground_speed > 0.3:
		var sprint_mix := clampf((ground_speed - walk_speed) / (sprint_speed - walk_speed), 0.0, 1.0)
		var stride := lerpf(walk_stride, sprint_stride, sprint_mix) * Surface.stride_multiplier(surface)
		stride_phase += ground_speed * delta / stride
	else:
		# Stopping: finish the step in progress (the trailing foot comes down)
		# or settle back onto the foot that just landed.
		var target := ceilf(stride_phase) if fmod(stride_phase, 1.0) > 0.35 else floorf(stride_phase)
		stride_phase = move_toward(stride_phase, target, delta * 2.5)
	if floorf(stride_phase) > before:
		stepped.emit(int(floorf(stride_phase)) % 2)


func _look(yaw_deg: float, pitch_deg: float) -> void:
	if busy:
		return
	if Settings.get_value(&"invert_y"):
		pitch_deg = -pitch_deg
	if seat:
		var side := deg_to_rad(SEAT_LOOK_DEG)
		var tilt := deg_to_rad(SEAT_PITCH_DEG)
		_seat_look = clampf(_seat_look + deg_to_rad(yaw_deg), -side, side)
		if yaw_deg != 0.0 or pitch_deg != 0.0:
			_seat_settle = 0.0
		head.rotation.x = clampf(head.rotation.x + deg_to_rad(pitch_deg), -tilt, tilt)
		return
	neck.rotation.y += deg_to_rad(yaw_deg)
	var limit := deg_to_rad(max_pitch_deg)
	head.rotation.x = clampf(head.rotation.x + deg_to_rad(pitch_deg), -limit, limit)


func _sync_neck() -> void:
	if seat:
		_sync_to_seat()
		return
	neck.global_position = get_global_transform_interpolated().origin + Vector3.UP * eye_height


# --- Riding ------------------------------------------------------------------------

## Cal sits on `on` (the quad's seat): no walking, jumping or sprinting, no
## collisions of their own, and the view rides with the seat.
func sit(on: Node3D) -> void:
	seat = on
	is_sprinting = false
	velocity = Vector3.ZERO
	ground_speed = 0.0
	current_push = Vector3.ZERO
	$Collision.set_deferred(&"disabled", true)
	var side := deg_to_rad(SEAT_LOOK_DEG)
	_seat_look = clampf(wrapf(view_yaw() - heading_of(on.global_basis), -PI, PI), -side, side)
	_seat_settle = SEAT_SETTLE
	var tilt := deg_to_rad(SEAT_PITCH_DEG)
	head.rotation.x = clampf(head.rotation.x, -tilt, tilt)
	global_position = _seat_ground()
	reset_physics_interpolation()
	_sync_neck()


## Cal gets off and stands at `at`, looking toward `yaw`.
func stand_up(at: Vector3, yaw: float) -> void:
	seat = null
	$Collision.set_deferred(&"disabled", false)
	velocity = Vector3.ZERO
	global_position = at
	neck.rotation = Vector3(0.0, yaw, 0.0)
	_was_on_floor = true
	_fall_speed = 0.0
	reset_physics_interpolation()
	_sync_neck()


## Which way Cal looks, as a heading (radians, 0 = -Z).
func view_yaw() -> float:
	return heading_of(neck.global_basis)


## Jars Cal's head (see `jolted`).
func jolt(strength: float) -> void:
	jolted.emit(strength)


static func heading_of(b: Basis) -> float:
	var forward := -b.z
	return atan2(-forward.x, -forward.z)


## The ground under the seat: where the body goes while riding, so animals,
## places and tasks see Cal where the quad is.
func _seat_ground() -> Vector3:
	return seat.global_position - seat.global_basis.y.normalized() * (eye_height - SEAT_EYE)


func _ride(delta: float) -> void:
	var at := _seat_ground()
	velocity = (at - global_position) / delta if delta > 0.0 else Vector3.ZERO
	if velocity.length() > 30.0:
		velocity = Vector3.ZERO
	global_position = at
	ground_speed = 0.0
	is_sprinting = stamina.update(delta, false)
	_advance_stride(delta, surface_probe.surface)
	if _seat_settle > 0.0:
		# Swing the view round to face ahead, unless Cal looks somewhere first.
		var after := maxf(_seat_settle - delta, 0.0)
		_seat_look *= after / _seat_settle
		var rest := deg_to_rad(SEAT_REST_PITCH_DEG)
		head.rotation.x = rest + (head.rotation.x - rest) * after / _seat_settle
		_seat_settle = after


func _sync_to_seat() -> void:
	var xf := seat.get_global_transform_interpolated()
	var up := xf.basis.y.normalized()
	neck.global_position = xf.origin + up * SEAT_EYE
	var lean := Vector3.UP.lerp(up, SEAT_LEAN).normalized()
	neck.global_basis = Basis(Quaternion(Vector3.UP, lean)) * Basis(Vector3.UP, heading_of(xf.basis) + _seat_look)


## Facing direction on the ground, for other systems such as the debug overlay.
func facing() -> Vector3:
	return -neck.global_basis.z
