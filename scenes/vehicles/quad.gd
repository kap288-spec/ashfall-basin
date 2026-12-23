class_name Quad
extends CharacterBody3D
## The research project's forest quad (a utility ATV), Cal's from day 3 on.
##
## An arcade ride, steady on any ground: a ray under each wheel finds what it
## stands on (the terrain, a bridge deck, a low rock), which sets the quad's
## height, its tilt and the grade it climbs; QuadDrive turns the throttle,
## the brakes and the steering into speed and turn. The box hull ignores the
## terrain (the wheels ride that) and stops against trees, rocks, logs,
## rails, walls and animals. It won't drive into water deeper than MAX_WADE,
## or into the keep-out circles (the mine's mouth).
##
## Who rides it and when is QuadKeeper's job. The quad only takes controls
## (set_controls), so tests can drive it without input.
##
## Headlights: a toggle switch on the bars' instrument pod (lights_switch,
## flipped with a click by flip_lights_switch) turns them on and off, but
## they only shine while the engine runs (lights_on).
##
## Co-op: a second rider sits behind on the crate (back_seat). While someone
## on another game drives it, it is `remote`: no physics of its own, it
## follows where their game says it is (follow), its wheels and engine going
## by their speed and revs.

## It hit something (strength: the speed it lost, m/s), or landed hard.
signal bumped(strength: float)
## The ground jarred it (a root, a rut, a ledge), for the rider's head.
signal jarred(strength: float)
## It stopped short of deep water (&"water") or a place it can't go
## (&"keep_out").
signal refused(reason: StringName)
## The engine running, for animals to hear (see Hands.make_noise).
signal noise_made(origin: Vector3, loudness: float, sound: StringName, radius: float)
## The headlight switch was put on or off.
signal lights_switched(on: bool)

## The hull's box and how high its bottom rides above the ground. It is wider
## than any door (1.2 m) and fits between a footbridge's rails (1.5 m).
const HULL_SIZE := Vector3(1.24, 0.56, 2.04)
const CLEARANCE := 0.34
## Where the wheels touch the ground, in the quad's space (front left, front
## right, rear left, rear right).
const WHEEL_SPOTS: Array[Vector3] = [Vector3(-0.48, 0.0, -0.62), Vector3(0.48, 0.0, -0.62),
	Vector3(-0.48, 0.0, 0.62), Vector3(0.48, 0.0, 0.62)]
## A wheel's ray starts this far above where the wheel last touched, so this
## is the tallest ledge it rolls up onto, and looks this far below.
const STEP_UP := 0.4
const REACH_DOWN := 1.4
## Within this of the ground it's on it; higher, it falls.
const SNAP := 0.12
const GRAVITY := 9.8
## Deepest water it drives into, in meters.
const MAX_WADE := 0.6
## The seat, where the rider sits, and the one behind on the crate on the
## back rack (co-op).
const SEAT := Vector3(0.0, 0.88, 0.2)
const BACK_SEAT := Vector3(0.0, 1.17, 0.72)
## Co-op: how fast a remote quad closes on where its driver's game has it
## (per second), and how long it carries on at their speed between updates.
const FOLLOW_RATE := 14.0
const FOLLOW_AHEAD := 0.3
## How often animals hear the engine, how loud it is idling and flat out
## (shouting is 0.6), and how far it carries.
const NOISE_SECONDS := 0.8
const IDLE_LOUDNESS := 0.25
const FULL_LOUDNESS := 0.45
const NOISE_RADIUS := 140.0
## How fast the body settles to the ground's tilt (per second).
const TILT_RATE := 10.0
## The top speed's share on each Terrain3D texture (0 grass, 1 dirt trail,
## 2 gravel, 3 rock, 4 ash, 5 snow, 6 creek bed, 7 forest floor), and on
## bodies by their "surface" tag (a bridge deck is "wood"; untagged is 1).
const GROUND_SPEED: Array[float] = [0.8, 1.0, 0.95, 0.66, 0.82, 0.55, 0.5, 0.72]
const SURFACE_SPEED: Dictionary = {"wood": 0.6, "gravel": 0.95, "rock": 0.66}
## Lanes (see `lanes`): how far past a lane's ends and to either side of its
## middle it starts easing on, how square it must come at it, and how fast it
## turns (rad/s) and slides sideways (m/s) to line up.
const LANE_REACH := 2.5
const LANE_WIDTH := 1.5
const LANE_ANGLE_DEG := 35.0
const LANE_TURN := 1.5
const LANE_SHIFT := 1.6
## How long the headlight switch's lever takes to flip over, its click, and
## how close Cal's eyes must be to reach over and flip it on foot.
const SWITCH_SECONDS := 0.1
const SWITCH_CLICK := "sfx/metal_clink_01"
const SWITCH_CLICK_DB := -16.0
const SWITCH_REACH := 1.6

var drive := QuadDrive.new()
## Heading in radians (Godot's sense: 0 faces -Z, positive turns left).
var yaw: float = 0.0
var running: bool = false
## Someone is on it (QuadKeeper sets it).
var ridden: bool = false
## When set, it brakes to a stop whatever the throttle says.
var braking: bool = false
var water: QuadWater
## Circles it won't drive into: (x, z, radius).
var keep_out: Array[Vector3] = []
## Narrow passages it is eased onto and along when it comes at one roughly
## straight, so a rider needn't thread the needle: the footbridges, whose
## rails leave it 13 cm a side. Each is [Transform3D, half length]: the
## passage's middle, with its X axis along it.
var lanes: Array[Array] = []
## The field map's label for it.
var map_label: String = "Quad"
var seat: Marker3D
var back_seat: Marker3D
## Co-op: someone on another game drives it (see follow).
var remote: bool = false
var interactable: Interactable
## The headlight switch, for E on foot (QuadKeeper gives it its prompts).
var switch_interactable: Interactable
## Where the headlight switch is: on or off. The lights shine only while it
## is on and the engine runs (lights_on).
var lights_switch: bool = false
var engine: QuadEngineSound
## The slope along the heading in degrees (nose up positive), the ground's
## share of top speed, and the ground's normal under the wheels.
var grade: float = 0.0
var ground_factor: float = 1.0
var ground_normal: Vector3 = Vector3.UP

var _throttle: float = 0.0
var _steer: float = 0.0
var _contacts: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _up: Vector3 = Vector3.UP
var _fall: float = 0.0
var _last_vy: float = 0.0
var _side: float = 0.0
var _touching: bool = false
var _noise_in: float = 0.0
var _still_for: float = 0.0
var _refuse_in: float = 0.0
var _settling: int = 0
var _wheels: Array[Node3D] = []
var _spins: Array[Node3D] = []
var _bars: Node3D
var _model: Node3D
var _lever: Node3D
var _lever_tween: Tween
## Co-op, while remote: where the driver's game last had it and how long ago.
var _target: Transform3D
var _target_age: float = 0.0


func _ready() -> void:
	add_to_group(&"quad")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	safe_margin = 0.02
	var hull := CollisionShape3D.new()
	hull.name = "Hull"
	var box := BoxShape3D.new()
	box.size = HULL_SIZE
	hull.shape = box
	hull.position = Vector3(0.0, CLEARANCE + HULL_SIZE.y * 0.5, 0.0)
	add_child(hull)
	var model := PropsQuad.quad()
	add_child(model)
	for i in 4:
		var wheel := model.get_node("Wheel%d" % i) as Node3D
		_wheels.append(wheel)
		_spins.append(wheel.get_node("Spin") as Node3D)
	_bars = model.get_node("Bars") as Node3D
	_model = model
	_lever = model.get_node("Bars/Switch/Lever") as Node3D
	seat = Marker3D.new()
	seat.name = "Seat"
	seat.position = SEAT
	add_child(seat)
	back_seat = Marker3D.new()
	back_seat.name = "BackSeat"
	back_seat.position = BACK_SEAT
	add_child(back_seat)
	interactable = Interactable.new()
	interactable.name = "Ride"
	interactable.trigger_type = "interact"
	interactable.target_id = "quad"
	interactable.prompt = "Ride the quad"
	interactable.reach = 2.9
	interactable.aim_radius = 1.2
	interactable.position = Vector3(0.0, 0.85, 0.1)
	add_child(interactable)
	# On the switch itself, turning with the bars. Only looking right at it
	# picks it over getting on (the ride prompt has a much wider aim).
	switch_interactable = Interactable.new()
	switch_interactable.name = "LightSwitch"
	switch_interactable.trigger_type = "interact"
	switch_interactable.target_id = "quad_lights"
	switch_interactable.reach = SWITCH_REACH
	switch_interactable.aim_radius = 0.05
	model.get_node("Bars/Switch").add_child(switch_interactable)
	switch_interactable.used.connect(flip_lights_switch)
	_shadow_beams()
	Settings.changed.connect(_on_setting_changed)
	engine = QuadEngineSound.new()
	engine.name = "Engine"
	engine.position = Vector3(0.0, 0.42, -0.1)
	add_child(engine)


## Puts it parked at `at` (a point on the ground), facing `heading`; it
## settles onto the ground over the next physics frames.
func place(at: Vector3, heading: float) -> void:
	yaw = wrapf(heading, -PI, PI)
	drive.hold()
	_side = 0.0
	_fall = 0.0
	_throttle = 0.0
	_steer = 0.0
	_up = Vector3.UP
	global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	for i in 4:
		_contacts[i] = at.y
	_settling = 3
	reset_physics_interpolation()
	ignore_terrain()
	wake()


## The hull goes through the terrain (the wheels ride it).
func ignore_terrain() -> void:
	var terrain := Places.terrain
	if terrain and is_instance_valid(terrain) and terrain.collision:
		var rid := terrain.collision.get_rid()
		if rid.is_valid():
			PhysicsServer3D.body_add_collision_exception(get_rid(), rid)


## Throttle -1 (brake, then reverse) to 1, steering -1 (left) to 1 (right).
func set_controls(throttle: float, steer: float) -> void:
	_throttle = clampf(throttle, -1.0, 1.0)
	_steer = clampf(steer, -1.0, 1.0)
	if absf(_throttle) > 0.01 or absf(_steer) > 0.01:
		wake()


## Stops dead (a card or a menu came up, or Cal was moved away).
func hold() -> void:
	drive.hold()
	_side = 0.0
	velocity = Vector3.ZERO


func start_engine() -> void:
	running = true
	engine.start_engine()
	_noise_in = 0.0
	_show_lights()
	wake()


## `sputter`: it dies rough, coughing, instead of being switched off.
func stop_engine(sputter: bool = false) -> void:
	running = false
	engine.stop_engine(sputter)
	_show_lights()


# --- Headlights ------------------------------------------------------------------

## Whether the headlights shine: the switch is on and the engine runs.
func lights_on() -> bool:
	return lights_switch and running


## Flips the headlight switch over, with a click (L while riding, or E on
## the switch).
func flip_lights_switch() -> void:
	set_lights_switch(not lights_switch, true)
	AudioDirector.play_sfx_at(SWITCH_CLICK, _lever.global_position, SWITCH_CLICK_DB, 2.0)


## Puts the headlight switch on or off: `animate` flips the lever over in
## SWITCH_SECONDS, else it is just there (a load).
func set_lights_switch(on: bool, animate: bool = false) -> void:
	var changed := on != lights_switch
	lights_switch = on
	if _lever_tween:
		_lever_tween.kill()
		_lever_tween = null
	var angle := PropsQuad.lever_angle(on)
	if animate and is_inside_tree():
		# A toggle goes over center with a snap: slow, then fast.
		_lever_tween = create_tween()
		_lever_tween.tween_property(_lever, ^"rotation:x", angle, SWITCH_SECONDS) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		_lever.rotation.x = angle
	_show_lights()
	if changed:
		lights_switched.emit(on)


func _show_lights() -> void:
	PropsQuad.light_up(_model, lights_on(), running)


## The beams cast shadows (about half a millisecond a frame in the woods)
## unless effects quality is Low.
func _shadow_beams() -> void:
	PropsQuad.shadow_beams(_model, int(Settings.get_value(&"effects_quality")) >= Settings.Quality.HIGH)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == &"effects_quality":
		_shadow_beams()


func wake() -> void:
	_still_for = 0.0
	set_physics_process(true)


func speed() -> float:
	return drive.speed


## The throttle it was last given (co-op: sent to the others' games for
## the engine's sound).
func throttle_input() -> float:
	return _throttle


# --- Co-op: following another game's driver ----------------------------------------

## On: someone on another game drives it, and it follows them. Off: it is
## left where they last had it, and settles there.
func set_remote(on: bool) -> void:
	if on == remote:
		return
	remote = on
	if on:
		_target = global_transform
		_target_age = 0.0
		set_physics_process(true)
		return
	if running:
		stop_engine(false)
	place(_target.origin, Player.heading_of(_target.basis))


## Where the driver's game has it (a remote quad only): its transform,
## speed, steering, revs and throttle, whether the engine runs and the
## headlight switch.
func follow(xf: Transform3D, p_speed: float, p_steer: float, revs: float, throttle: float, engine_on: bool,
		lights: bool) -> void:
	if not remote:
		return
	_target = xf
	_target_age = 0.0
	drive.speed = p_speed
	drive.steer = p_steer
	drive.revs = revs
	_throttle = throttle
	if engine_on != running:
		if engine_on:
			start_engine()
		else:
			stop_engine(false)
	if lights != lights_switch:
		set_lights_switch(lights, true)
	set_physics_process(true)


func _follow_driver(delta: float) -> void:
	# Carries on at their speed for a moment between updates.
	if _target_age < FOLLOW_AHEAD:
		var step := minf(delta, FOLLOW_AHEAD - _target_age)
		_target.origin += -_target.basis.z.normalized() * drive.speed * step
	_target_age += delta
	var rate := 1.0 - exp(-FOLLOW_RATE * delta)
	var at := global_position.lerp(_target.origin, rate)
	if at.distance_to(_target.origin) > 6.0:
		at = _target.origin
	var turn := global_basis.get_rotation_quaternion().slerp(_target.basis.get_rotation_quaternion(), rate)
	global_transform = Transform3D(Basis(turn), at)
	yaw = Player.heading_of(global_basis)
	_animate(delta)


# --- Physics -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if remote:
		_follow_driver(delta)
		return
	_refuse_in = maxf(_refuse_in - delta, 0.0)
	_probe_ground()
	var throttle := _throttle if running and not braking else _brake_throttle()
	var turn := drive.step(throttle, _steer if running else 0.0, grade, ground_factor, delta)
	yaw = wrapf(yaw + turn * delta, -PI, PI)
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	_slide_sideways(right, delta)
	var shift := _follow_lane(delta)
	_check_ahead(forward, delta)
	var flat := forward * drive.speed + right * _side + shift
	velocity = flat + Vector3.UP * _vertical(delta)
	_tilt(delta)
	move_and_slide()
	_after_slide(forward, right, delta)
	_animate(delta)
	_make_noise(delta)
	_maybe_sleep(delta)


## Brakes toward a stop and holds there.
func _brake_throttle() -> float:
	return -signf(drive.speed) if absf(drive.speed) > 0.15 else 0.0


## Finds the ground under each wheel, the slope, the grade along the heading
## and how fast this ground lets it go.
func _probe_ground() -> void:
	var space := get_world_3d().direct_space_state
	var terrain_speed := -1.0
	var speed_sum := 0.0
	var spots: Array[Vector3] = []
	for i in 4:
		var p := global_transform * WHEEL_SPOTS[i]
		spots.append(p)
		var top := Vector3(p.x, p.y + STEP_UP, p.z)
		var hit := _ground_below(space, top, p.y - REACH_DOWN)
		_contacts[i] = float(hit[0])
		var surface: float = hit[1]
		if surface < 0.0:
			if terrain_speed < 0.0:
				terrain_speed = _texture_speed()
			surface = terrain_speed
		speed_sum += surface
	var front := (_contacts[0] + _contacts[1]) * 0.5
	var rear := (_contacts[2] + _contacts[3]) * 0.5
	var left := (_contacts[0] + _contacts[2]) * 0.5
	var right_h := (_contacts[1] + _contacts[3]) * 0.5
	# The wheels' spread on the ground (less than their spread on the quad
	# when it is tilted).
	var wheelbase := _flat_distance(spots[0] + spots[1], spots[2] + spots[3]) * 0.5
	var track := _flat_distance(spots[0] + spots[2], spots[1] + spots[3]) * 0.5
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var along := forward * wheelbase + Vector3.UP * (front - rear)
	var across := right * track + Vector3.UP * (right_h - left)
	ground_normal = across.cross(along).normalized()
	grade = rad_to_deg(atan2(front - rear, wheelbase))
	var twist := absf((_contacts[0] - _contacts[1]) - (_contacts[2] - _contacts[3]))
	var target := speed_sum * 0.25 * clampf(1.0 - twist * 1.6, 0.55, 1.0)
	ground_factor = target if _settling > 0 else lerpf(ground_factor, target, 0.08)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return maxf(Vector2(a.x - b.x, a.z - b.z).length(), 0.01)


## [height, the top speed's share there] under `top`, looking down to
## `bottom`; the share is -1 on the terrain (it goes by the texture).
## Animals, people and Cal are looked through.
func _ground_below(space: PhysicsDirectSpaceState3D, top: Vector3, bottom: float) -> Array:
	var query := PhysicsRayQueryParameters3D.create(top, Vector3(top.x, bottom, top.z))
	var exclude: Array[RID] = [get_rid()]
	for attempt in 4:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		var collider: Object = hit["collider"]
		if collider is CharacterBody3D or collider is RigidBody3D:
			exclude.append(hit["rid"])
			continue
		var share := -1.0
		if collider is StaticBody3D:
			share = float(SURFACE_SPEED.get(str(collider.get_meta(&"surface", "")), 1.0))
		return [(hit["position"] as Vector3).y, share]
	var terrain := Places.terrain
	if terrain and is_instance_valid(terrain) and terrain.data:
		return [Places.ground(top.x, top.z), -1.0]
	return [bottom, 1.0]


func _texture_speed() -> float:
	var terrain := Places.terrain
	if terrain == null or not is_instance_valid(terrain) or terrain.data == null:
		return 1.0
	var ids := terrain.data.get_texture_id(global_position)
	if is_nan(ids.x):
		return 1.0
	var id := int(ids.y) if ids.z > 0.5 else int(ids.x)
	return GROUND_SPEED[id] if id >= 0 and id < GROUND_SPEED.size() else 0.75


## On a slope too steep to hold across, it slides sideways down it.
func _slide_sideways(right: Vector3, delta: float) -> void:
	var slope := rad_to_deg(acos(clampf(ground_normal.y, -1.0, 1.0)))
	if slope > QuadDrive.MAX_CLIMB_DEG and _fall == 0.0:
		var downhill := Vector3(ground_normal.x, 0.0, ground_normal.z).normalized()
		var a := deg_to_rad(slope)
		var pull := GRAVITY * maxf(sin(a) - QuadDrive.SLIDE_GRIP * cos(a), 0.3)
		_side += downhill.dot(right) * pull * delta
	else:
		_side = move_toward(_side, 0.0, 6.0 * delta)
	_side = clampf(_side, -4.0, 4.0)


## Eases it onto a lane it comes at roughly straight and keeps it on the
## middle line: turns the heading along the lane and returns a sideways
## velocity toward the middle.
func _follow_lane(delta: float) -> Vector3:
	if absf(drive.speed) < 0.3:
		return Vector3.ZERO
	var moving := Vector3(-sin(yaw), 0.0, -cos(yaw)) * signf(drive.speed)
	for lane in lanes:
		var xf: Transform3D = lane[0]
		var half: float = lane[1]
		var local := xf.affine_inverse() * global_position
		if absf(local.x) > half + LANE_REACH or absf(local.z) > LANE_WIDTH:
			continue
		var axis := Vector3(xf.basis.x.x, 0.0, xf.basis.x.z).normalized()
		if axis.dot(moving) < 0.0:
			axis = -axis
		var off := moving.signed_angle_to(axis, Vector3.UP)
		if absf(off) > deg_to_rad(LANE_ANGLE_DEG):
			continue
		yaw = wrapf(yaw + clampf(off, -LANE_TURN * delta, LANE_TURN * delta), -PI, PI)
		var across := Vector3(xf.basis.z.x, 0.0, xf.basis.z.z).normalized()
		var pull := clampf(-local.z * 3.0, -LANE_SHIFT, LANE_SHIFT) * minf(absf(drive.speed) * 0.5, 1.0)
		return across * pull
	return Vector3.ZERO


## Stops short of deep water and the keep-out circles: the point just ahead
## of the leading bumper must not be in them (unless it is already as deep in,
## so it can always back out).
func _check_ahead(forward: Vector3, delta: float) -> void:
	if absf(drive.speed) < 0.05:
		return
	var dir := forward * signf(drive.speed)
	var reach := HULL_SIZE.z * 0.5 + absf(drive.speed) * delta + 0.15
	var ahead := global_position + dir * reach
	for circle in keep_out:
		var to_ahead := Vector2(ahead.x - circle.x, ahead.z - circle.y).length()
		var to_here := Vector2(global_position.x - circle.x, global_position.z - circle.y).length()
		if to_ahead < circle.z and to_ahead < to_here:
			_refuse(&"keep_out")
			return
	if water == null:
		return
	var here := water.depth_at(Vector3(global_position.x, _ground_y(), global_position.z))
	var space := get_world_3d().direct_space_state
	var top := Vector3(ahead.x, global_position.y + STEP_UP + 0.6, ahead.z)
	var ground: float = _ground_below(space, top, global_position.y - 3.0)[0]
	var there := water.depth_at(Vector3(ahead.x, ground, ahead.z))
	if there > MAX_WADE and there > here + 0.02:
		_refuse(&"water")


func _refuse(reason: StringName) -> void:
	var lost := drive.hit(1.0)
	if _refuse_in <= 0.0 and (lost > 0.3 or _throttle != 0.0):
		_refuse_in = 2.5
		refused.emit(reason)


func _ground_y() -> float:
	return (_contacts[0] + _contacts[1] + _contacts[2] + _contacts[3]) * 0.25


## Up or down onto the ground under the wheels, or falling.
func _vertical(delta: float) -> float:
	var target := _ground_y()
	var dy := target - global_position.y
	var vy: float
	if _settling > 0:
		_settling -= 1
		_fall = 0.0
		vy = dy / delta
	elif dy > -SNAP:
		if _fall > 3.0:
			bumped.emit(_fall * 0.6)
		_fall = 0.0
		vy = clampf(dy / delta, -6.0, 6.0)
		var change := absf(vy - _last_vy)
		if change > 1.2 and absf(drive.speed) > 1.0:
			jarred.emit(minf((change - 1.2) * 0.12, 0.6))
	else:
		_fall += GRAVITY * delta
		vy = maxf(-_fall, dy / delta)
	_last_vy = vy
	return vy


## Leans with the ground under the wheels, turned to the heading.
func _tilt(delta: float) -> void:
	if _fall == 0.0:
		var rate := 1.0 if _settling > 0 else 1.0 - exp(-TILT_RATE * delta)
		_up = _up.lerp(ground_normal, rate).normalized()
	global_basis = Basis(Quaternion(Vector3.UP, _up)) * Basis(Vector3.UP, yaw)


## Bumps into whatever the hull touched: head-on stops it, a glancing touch
## slows it and it scrapes along.
func _after_slide(forward: Vector3, right: Vector3, delta: float) -> void:
	var touching := false
	var moving := forward * drive.speed + right * _side
	if moving.length() < 0.05:
		_touching = false
		return
	var dir := moving.normalized()
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		normal.y = 0.0
		if normal.length() < 0.3:
			continue
		normal = normal.normalized()
		var square := -normal.dot(dir)
		if square < 0.05:
			continue
		touching = true
		if normal.dot(right * signf(_side)) < -0.3:
			_side = 0.0
		if square >= QuadDrive.HEAD_ON or not _touching:
			var lost := drive.hit(square)
			if lost > 0.8:
				bumped.emit(lost)
		else:
			drive.speed = move_toward(drive.speed, 0.0, square * 10.0 * delta)
	_touching = touching


## Wheels roll and steer, the handlebars turn, and each wheel follows its own
## bit of ground.
func _animate(delta: float) -> void:
	var roll := drive.speed / PropsQuad.WHEEL_R * delta
	var lock := -drive.steer * deg_to_rad(QuadDrive.MAX_STEER_DEG)
	var twist := clampf(((_contacts[0] - _contacts[1]) - (_contacts[2] - _contacts[3])) * 0.25, -0.09, 0.09)
	var signs: Array[float] = [1.0, -1.0, -1.0, 1.0]
	for i in 4:
		_spins[i].rotation.x = wrapf(_spins[i].rotation.x - roll, -PI, PI)
		_wheels[i].position.y = PropsQuad.WHEEL_R + twist * signs[i]
		if i < 2:
			_wheels[i].rotation.y = lock
	_bars.rotation.y = lock * 0.8
	engine.revs = drive.revs
	engine.throttle = absf(_throttle) if running else 0.0


func _make_noise(delta: float) -> void:
	if not running:
		return
	_noise_in -= delta
	if _noise_in > 0.0:
		return
	_noise_in = NOISE_SECONDS
	var loudness := lerpf(IDLE_LOUDNESS, FULL_LOUDNESS, drive.revs)
	noise_made.emit(global_position + Vector3.UP * 0.5, loudness, &"engine", NOISE_RADIUS)


## Parked, settled and with no one on it, it stops working out physics.
func _maybe_sleep(delta: float) -> void:
	if running or ridden or _settling > 0 or absf(drive.speed) > 0.05 or _fall > 0.0 \
			or absf(_last_vy) > 0.05 or absf(_side) > 0.05:
		_still_for = 0.0
		return
	_still_for += delta
	if _still_for > 0.6:
		velocity = Vector3.ZERO
		set_physics_process(false)
