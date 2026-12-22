class_name FlaggedPost
extends Node3D
## A wooden stake with orange flagging tape round it, marking where Cal puts
## something up from their kit (a prop spawn with "from_item"), and that
## thing once it's up: a trail camera strapped to the stake at chest height,
## its lens facing -Z (across the trail, Spawner turns it), or any other prop
## standing at the stake's foot. It only shows; Spawner and CameraStrapping
## decide when it goes up.

## Sent by put_up(): the thing is up now.
signal went_up

## The camera's middle above the ground, on the stake's -Z side.
const MOUNT_HEIGHT := 1.2
## How far in front of the camera Cal stands to strap it up.
const STAND_DISTANCE := 0.5
## How far a camera is turned from facing the trail straight on, along it.
const ANGLE_ALONG_DEG := 25.0
## A trail farther than this isn't the one the stake is beside.
const NEAREST_TRAIL := 25.0
const STRAP_SOUND := "sfx/zipper_01"

## The spawn's prop scene (PropFactory kind) that goes up here.
var scene: String = "trail_camera"
## While Cal's hands are strapping it up: the record doesn't move it.
var strapping: bool = false
## Where Cal stands to strap the camera up: on the ground in front of the
## lens, facing the stake (-Z toward it). A target for FirstPersonArms.
var stand: Marker3D
## The stake's axis at the camera's height, -Z into the stake from Cal's
## side, +X Cal's right as they face it. A target for FirstPersonArms.
var mount: Marker3D
var _stake: Node3D
var _thing: Node3D
var _tails: Node3D
var _up: bool = false
var _sway_phase: float = 0.0


## Builds the stake and the (hidden) thing for `kind`.
func setup(kind: String) -> void:
	scene = kind
	name = "FlaggedPost"
	_stake = PropsItems.flagged_stake()
	add_child(_stake)
	_tails = _stake.get_node_or_null("Tails") as Node3D
	if scene == "trail_camera":
		_thing = PropsItems.strapped_trail_camera()
		_thing.position = Vector3(0.0, MOUNT_HEIGHT, 0.0)
	else:
		_thing = PropFactory.build(scene)
		_thing.position = Vector3(0.0, 0.0, -0.7)
	_thing.name = "Thing"
	_thing.visible = false
	add_child(_thing)
	stand = _marker("Stand", Vector3(0.0, 0.0, -STAND_DISTANCE))
	mount = _marker("Mount", Vector3(0.0, MOUNT_HEIGHT, 0.0))
	_sway_phase = randf() * TAU


func _marker(marker_name: String, at: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = marker_name
	m.position = at
	m.rotation.y = PI
	add_child(m)
	return m


## Where to look at it for its prompt: the camera's middle, or the thing's.
func use_point() -> Vector3:
	if scene == "trail_camera":
		return Vector3(0.0, MOUNT_HEIGHT, -PropsItems.STAKE_RADIUS - 0.04)
	return Vector3(0.0, 0.8, -0.35)


## Turns the lens (-Z) to look along `direction` and puts the stand on the
## ground in front of it. Call it once the post is in the world.
func face(direction: Vector3) -> void:
	direction.y = 0.0
	if direction.length() < 0.001:
		direction = Vector3.FORWARD
	global_basis = Basis.looking_at(direction.normalized(), Vector3.UP)
	var at := stand.global_position
	stand.global_position = Vector3(at.x, Places.ground(at.x, at.z), at.z)


## Which way a camera on a stake at `at` looks: across the trail through
## `trail_point` (the trail's nearest point, Vector3.INF for none), turned
## ANGLE_ALONG_DEG toward `along` (the trail's direction there), as Ruth
## says: "angled across the trail, not along it". Straight north without a
## trail close by.
static func lens_direction(at: Vector3, trail_point: Vector3, along: Vector3) -> Vector3:
	if trail_point == Vector3.INF:
		return Vector3.FORWARD
	var to := Vector3(trail_point.x - at.x, 0.0, trail_point.z - at.z)
	if to.length() < 0.3 or to.length() > NEAREST_TRAIL:
		return Vector3.FORWARD
	var across := to.normalized()
	var flat := Vector3(along.x, 0.0, along.z)
	flat -= across * flat.dot(across)
	if flat.length() < 0.001:
		return across
	var angle := deg_to_rad(ANGLE_ALONG_DEG)
	return (across * cos(angle) + flat.normalized() * sin(angle)).normalized()


func is_up() -> bool:
	return _up


## The thing goes up now (Cal strapped it): shows it and sends went_up.
## `with_sound`: the strap's zip, when no hands on screen made one.
func put_up(with_sound: bool = false) -> void:
	strapping = false
	if _up:
		return
	set_up(true)
	if with_sound:
		AudioDirector.play_sfx_at(STRAP_SOUND, global_position + Vector3.UP * MOUNT_HEIGHT, -8.0, 4.0)
	went_up.emit()


## Shows the thing up or not, at once and without a word (a later day, a
## save put back).
func set_up(on: bool) -> void:
	_up = on
	if _thing:
		_thing.visible = on


func _process(delta: float) -> void:
	if _tails == null or not is_visible_in_tree():
		return
	# The tape's loose ends stir in the breeze.
	_sway_phase += delta
	var rest: Transform3D = _tails.get_meta(&"rest", Transform3D.IDENTITY)
	var swing := sin(_sway_phase * 1.7) * 0.18 + sin(_sway_phase * 4.3) * 0.05
	_tails.transform = rest * Transform3D(Basis.from_euler(Vector3(swing * 0.6 - 0.12, 0.0, swing)), Vector3.ZERO)
