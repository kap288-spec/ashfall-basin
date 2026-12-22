class_name FirstPersonArms
extends Node3D
## Cal's arms and hands in first person, seen only while they do something
## on screen: splashing water on their face at the cabin's basin, feeding a
## log into the stove, cupping their hands to howl (ArmClips has the poses).
## Hidden the rest of the time.
##
## A clip is a list of timed poses (keys). A key can place the camera (in the
## frame of the clip's "stand" target), either hand (wrist position and turn,
## and how far the fingers curl, spread and the thumb tucks in) in camera
## space or against a target, and turn a hinged prop. Positions run along
## smooth curves through the keys and ease into the ones marked "hold"; the
## hand's turn and the fingers trail the wrist a little and the left hand
## trails the right, so nothing moves like a machine. Each arm bends to its
## wrist with two-bone IK from a shoulder that follows the body, not the
## head.
##
## While a clip plays Cal (player.busy) can't walk, look, use items or E. The
## clip moves Cal to its stand, drives the camera and hands it back exactly
## as it was. It runs on the game clock: it stops while the game is paused and
## carries on under menus, cards and dialogue.

signal started(clip: StringName)
## A named moment of the clip ("dip", "splash", "grab", "landed"...).
signal cue(name: StringName)
signal finished(clip: StringName)

## How long a hand's turn trails its wrist, the fingers trail it, and the
## left hand trails the right (seconds).
const TURN_LAG := 0.05
const FINGER_LAG := 0.09
const LEFT_LAG := 0.04
## Where the right shoulder is from the eyes, in the body's frame, and the
## way the elbow points (out and down) by default.
const SHOULDER := Vector3(0.175, -0.2, 0.075)
const POLE := Vector3(0.55, -0.85, 0.25)
## How much of a look up or down the body follows (the neck does the rest).
const TORSO_PITCH := 0.45
## The most a wrist bends away from its forearm.
const WRIST_LIMIT := deg_to_rad(78.0)
## Natural spread of the fingers (degrees, index to little finger) and how
## much more each one curls than the index.
const SPLAY: PackedFloat32Array = [5.0, 1.0, -3.0, -8.0]
const CURL_BIAS: PackedFloat32Array = [-0.04, 0.0, 0.04, 0.09]
const MIRROR := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

## The body: frozen while a clip plays, and moved to the clip's stand.
var player: Player
## What the right hand last threw, once it has landed (at the "landed" cue).
var landed: Node3D
## The camera the arms hang from (their parent).
var camera: Camera3D

var _arms: Array[Arm] = []
var _clip: Dictionary = {}
var _name: StringName = &""
var _targets: Dictionary = {}
var _tracks: Dictionary = {}
var _cues: Array = []
var _next_cue: int = 0
var _time: float = 0.0
var _length: float = 0.0
var _cam_rest: Transform3D
var _cam_start: Transform3D
var _door_rest: float = 0.0
var _held: Node3D
var _held_from: Transform3D
var _held_age: float = 0.0
## Frames of targets that have been picked up, as they were then: keys
## against them stay put instead of chasing the hand.
var _frozen: Dictionary = {}
var _flight: Dictionary = {}
var _wet: WetFace
var _drops: CPUParticles3D


## One arm's joints. The left arm is posed as a right one and mirrored
## across X joint by joint (its meshes are mirrored copies), so no node has
## a negative scale.
class Arm:
	var side := 1.0

	## Sets `node`'s pose, given in the unmirrored right-arm space.
	func put(node: Node3D, xf: Transform3D) -> void:
		if side < 0.0:
			xf = Transform3D(MIRROR * xf.basis * MIRROR, MIRROR * xf.origin)
		node.transform = xf

	func turn(node: Node3D, basis: Basis) -> void:
		node.basis = MIRROR * basis * MIRROR if side < 0.0 else basis
	var root: Node3D
	var upper: Node3D
	var fore: Node3D
	var hand: Node3D
	var grip: Node3D
	var water: MeshInstance3D
	var fingers: Array[Array] = []
	var thumb: Array[Node3D] = []


func _ready() -> void:
	name = "FirstPersonArms"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if camera == null:
		camera = get_parent() as Camera3D
	for side: float in [1.0, -1.0]:
		_arms.append(_build_arm(side))
	_wet = WetFace.new()
	add_child(_wet)
	_drops = _make_drops()
	add_child(_drops)
	visible = false


func _process(delta: float) -> void:
	if is_playing():
		advance(delta)


## True while a clip plays.
func is_playing() -> bool:
	return not _clip.is_empty()


## Plays the named clip of ArmClips with `targets` (name -> Node3D: "stand"
## and whatever the clip's keys name). Returns `finished`, to await.
func play(clip: StringName, targets: Dictionary = {}) -> Signal:
	return play_clip(clip, ArmClips.get_clip(clip), targets)


## Plays a clip given as data (see ArmClips for the format).
func play_clip(clip_name: StringName, clip: Dictionary, targets: Dictionary = {}) -> Signal:
	if is_playing():
		cancel()
	if clip.is_empty() or camera == null:
		push_warning("FirstPersonArms: can't play '%s'" % clip_name)
		_finish_later(clip_name)
		return finished
	_name = clip_name
	_clip = clip
	_targets = targets
	_time = 0.0
	_length = float(clip.get("length", 1.0))
	_tracks = _compile(clip.get("keys", []))
	_cues = clip.get("cues", [])
	_next_cue = 0
	_cam_rest = camera.transform
	_cam_start = camera.global_transform
	var door := _target(&"door")
	_door_rest = door.rotation.y if door else 0.0
	if player:
		player.busy = true
		var stand := _target(&"stand")
		if stand:
			player.velocity = Vector3.ZERO
			player.global_position = stand.global_position + Vector3(0.0, 0.02, 0.0)
			player.reset_physics_interpolation()
	visible = true
	started.emit(_name)
	_apply(0.0)
	return finished


## Stops the clip at once: the camera goes back as it was, anything in
## flight lands, anything still held is dropped from view. The cues left
## are still sent, but make no sound or splash.
func cancel() -> void:
	if not is_playing():
		return
	_fire_cues(INF, true)
	if not _flight.is_empty():
		_land()
	_finish()


## Moves the clip on by `delta` seconds (called every frame while playing).
func advance(delta: float) -> void:
	if not is_playing():
		return
	_time += delta
	_fire_cues(_time)
	_fly(delta)
	if _time >= _length:
		if not _flight.is_empty():
			_land()
		_finish()
		return
	_apply(delta)


func _finish() -> void:
	var clip := _name
	_clip = {}
	_tracks = {}
	camera.transform = _cam_rest
	var door := _target(&"door")
	if door:
		door.rotation.y = _door_rest
	if _held:
		_held.queue_free()
		_held = null
	for arm in _arms:
		if arm.water:
			arm.water.visible = false
	_targets = {}
	_frozen = {}
	visible = false
	if player:
		player.busy = false
	finished.emit(clip)


func _finish_later(clip: StringName) -> void:
	await get_tree().process_frame
	finished.emit(clip)


# --- Building the arms ----------------------------------------------------------

func _build_arm(side: float) -> Arm:
	var arm := Arm.new()
	arm.side = side
	arm.root = Node3D.new()
	arm.root.name = "ArmR" if side > 0.0 else "ArmL"
	add_child(arm.root)
	var flip := Vector3(side, 1.0, 1.0)
	arm.upper = _part(arm.root, "Upper", ArmMeshes.upper_sleeve(side))
	arm.fore = _part(arm.root, "Fore", ArmMeshes.forearm_sleeve(side))
	arm.hand = _part(arm.root, "Hand", ArmMeshes.palm(side))
	for f in 4:
		var joints: Array[Node3D] = []
		var parent := arm.hand
		for s in 3:
			var joint := _part(parent, "F%d%d" % [f, s], ArmMeshes.phalanx(f, s, side))
			joint.position = flip * (ArmMeshes.KNUCKLES[f] if s == 0 else Vector3(0, 0, -float(ArmMeshes.FINGERS[f][s - 1])))
			joints.append(joint)
			parent = joint
		arm.fingers.append(joints)
	var thumb_parent := arm.hand
	for s in 3:
		var joint := _part(thumb_parent, "T%d" % s, ArmMeshes.thumb_segment(s, side))
		joint.position = flip * (ArmMeshes.THUMB_ROOT if s == 0 else Vector3(0, 0, -ArmMeshes.THUMB[s - 1]))
		arm.thumb.append(joint)
		thumb_parent = joint
	arm.grip = Node3D.new()
	arm.grip.name = "Grip"
	arm.grip.position = flip * Vector3(0.0, -0.05, -0.065)
	arm.hand.add_child(arm.grip)
	arm.water = MeshInstance3D.new()
	arm.water.name = "Water"
	arm.water.mesh = ArmMeshes.cupped_water()
	arm.water.position = flip * Vector3(0.012, -0.004, -0.07)
	arm.water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.water.visible = false
	arm.hand.add_child(arm.water)
	return arm


func _part(parent: Node3D, part_name: String, mesh: Mesh) -> Node3D:
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


# --- Clips --------------------------------------------------------------------------

## Splits a clip's keys into one track per channel: [times, values, holds]
## (plain arrays, sorted by time as the keys are).
## A "both" hand key goes to both hands.
static func _compile(keys: Array) -> Dictionary:
	var tracks: Dictionary = {}
	for i in keys.size():
		var key: Dictionary = keys[i]
		var hold := bool(key.get("hold", false)) or i == 0 or i == keys.size() - 1
		for channel: String in ["cam", "blend", "r", "l", "both", "door"]:
			if not key.has(channel):
				continue
			var names: Array = ["r", "l"] if channel == "both" else [channel]
			for track_name: String in names:
				if not tracks.has(track_name):
					tracks[track_name] = [[], [], []]
				var value: Variant = key[channel]
				if channel == "both" and track_name == "l":
					value = _mirror_key(value)
				var track: Array = tracks[track_name]
				(track[0] as Array).append(float(key["t"]))
				(track[1] as Array).append(value)
				(track[2] as Array).append(hold)
	for track_name: String in tracks:
		var holds: Array = tracks[track_name][2]
		holds[0] = true
		holds[holds.size() - 1] = true
	return tracks


## The left hand's copy of a "both" key against a target: mirrored across
## the target's X. ("cam" keys need nothing: the left arm's camera space is
## mirrored already.)
static func _mirror_key(key: Dictionary) -> Dictionary:
	if str(key.get("in", "cam")) == "cam":
		return key
	var flip := Vector3(-1, 1, 1)
	var out := key.duplicate()
	if key.has("at"):
		out["at"] = flip * (key["at"] as Vector3)
	if key.has("aim"):
		out["aim"] = [flip * (key["aim"][0] as Vector3), flip * (key["aim"][1] as Vector3)]
	if key.has("rot"):
		var rot: Vector3 = key["rot"]
		out["rot"] = Vector3(rot.x, -rot.y, -rot.z)
	return out


func _fire_cues(until: float, quiet: bool = false) -> void:
	while _next_cue < _cues.size() and float(_cues[_next_cue][0]) <= until:
		var c: Array = _cues[_next_cue]
		_next_cue += 1
		var cue_name := StringName(str(c[1]))
		if not quiet and c.size() > 2 and str(c[2]) != "":
			AudioDirector.play_sfx(str(c[2]), float(c[3]) if c.size() > 3 else 0.0, float(c[4]) if c.size() > 4 else 1.0)
		if not quiet or cue_name in [&"grab", &"release"]:
			_on_cue(cue_name)
		cue.emit(cue_name)


## What the arms do themselves at a cue.
func _on_cue(cue_name: StringName) -> void:
	match cue_name:
		&"dip":
			_spill(_arms[0].hand.global_position, 6)
		&"scoop":
			for arm in _arms:
				arm.water.visible = true
		&"splash":
			for arm in _arms:
				arm.water.visible = false
			_wet.splash()
			_spill(camera.global_position + camera.global_basis * Vector3(0, -0.12, -0.08), 26)
		&"drip":
			_spill((_arms[0].hand.global_position + _arms[1].hand.global_position) * 0.5, 10)
		&"grab":
			_grab(_target(&"log"))
		&"release":
			_throw(_target(&"into"))


func _target(target_name: StringName) -> Node3D:
	var node: Variant = _targets.get(target_name)
	if node is Node3D and is_instance_valid(node):
		return node
	return null


## The world frame a key is placed in: a target's, or the stand's for "cam"
## keys (the camera's own frame at the start if there is no stand).
func _frame(target_name: StringName) -> Transform3D:
	if _frozen.has(target_name):
		return _frozen[target_name]
	var node := _target(target_name)
	if node:
		return node.global_transform.orthonormalized()
	return _cam_start


# --- Posing ---------------------------------------------------------------------

func _apply(delta: float) -> void:
	_apply_camera()
	var cam_xf := camera.global_transform
	var pitch := asin(clampf(-cam_xf.basis.z.y, -1.0, 1.0))
	var torso := Basis(Vector3.RIGHT, -(1.0 - TORSO_PITCH) * pitch)
	for arm in _arms:
		var lag := LEFT_LAG if arm.side < 0.0 else 0.0
		var track: Array = _tracks.get("r" if arm.side > 0.0 else "l", [])
		if track.is_empty():
			continue
		var wrist := _sample_hand(track, _time - lag, arm.side, cam_xf)
		var fingers := _sample_vec(track, _time - lag - FINGER_LAG, func(k: Dictionary) -> Vector3:
			return k.get("grip", Vector3(0.2, 0.0, 0.2)))
		var pole: Vector3 = torso * POLE
		var key_pole: Variant = _key_at(track, _time - lag).get("pole")
		if key_pole is Vector3:
			pole = key_pole
		_pose_arm(arm, wrist, fingers, torso * SHOULDER, pole)
	var door := _target(&"door")
	if door and _tracks.has("door"):
		door.rotation.y = _door_rest + deg_to_rad(_sample_float(_tracks["door"], _time))
	if _held:
		_held_age += delta
		var settle := smoothstep(0.0, 0.18, _held_age)
		_held.transform = _held_from.interpolate_with(_held_grip(), settle)


## Puts the camera where the clip has it: blended in from where it was at
## the start, and back out to where the body now has it at the end.
func _apply_camera() -> void:
	var head := camera.get_parent() as Node3D
	var natural := head.global_transform * _cam_rest if head else _cam_start
	var weight := 0.0
	if _tracks.has("blend"):
		weight = clampf(_sample_float(_tracks["blend"], _time), 0.0, 1.0)
	var authored := natural
	if _tracks.has("cam"):
		var track: Array = _tracks["cam"]
		var stand := _frame(&"stand")
		var pos := _sample_vec(track, _time, func(k: Array) -> Vector3: return k[0])
		var rot := _sample_turn(track, _time, func(k: Array) -> Basis: return _euler(k[1]))
		authored = stand * Transform3D(rot, pos)
	var from := _cam_start if _time < _length * 0.5 else natural
	var blended := Transform3D(from.basis.get_rotation_quaternion().slerp(authored.basis.get_rotation_quaternion(), weight),
		from.origin.lerp(authored.origin, weight))
	if head:
		camera.transform = head.global_transform.affine_inverse() * blended


## Two-bone IK: the elbow bends toward `pole` so the wrist reaches `wrist`
## (in the arm's own, unmirrored space); the forearm turns with the hand.
func _pose_arm(arm: Arm, wrist: Transform3D, grip: Vector3, shoulder: Vector3, pole: Vector3) -> void:
	var l1 := ArmMeshes.UPPER
	var l2 := ArmMeshes.FORE
	var d := wrist.origin - shoulder
	var over := d.length() - (l1 + l2) * 0.97
	if over > 0.0:
		# A long reach brings the shoulder forward with it.
		shoulder += d.normalized() * minf(over, 0.08)
		d = wrist.origin - shoulder
	var dist := clampf(d.length(), 0.1, l1 + l2 - 0.002)
	var dn := d.normalized()
	var perp := pole - dn * pole.dot(dn)
	if perp.length_squared() < 1e-6:
		perp = Vector3.DOWN - dn * dn.y
	perp = perp.normalized()
	var cos_a := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var elbow := shoulder + dn * l1 * cos_a + perp * l1 * sqrt(1.0 - cos_a * cos_a)
	var reached := shoulder + dn * dist
	var hand := _limit_wrist(wrist.basis, (reached - elbow).normalized())
	arm.put(arm.upper, Transform3D(_along(elbow - shoulder, perp), shoulder))
	arm.put(arm.fore, Transform3D(_along(reached - elbow, hand.y), elbow))
	arm.put(arm.hand, Transform3D(hand, reached))
	_pose_fingers(arm, grip)


## Curls the fingers (grip.x 0 flat to 1 a fist), spreads them (grip.y -1
## pressed together to 1 splayed) and tucks the thumb (grip.z 0 out to 1
## across the palm).
func _pose_fingers(arm: Arm, grip: Vector3) -> void:
	var t := _time * 1.3 + arm.side
	for f in 4:
		var curl := clampf(grip.x + CURL_BIAS[f] + 0.015 * sin(t + f * 1.9), 0.0, 1.15)
		var splay := deg_to_rad(SPLAY[f]) * clampf(1.0 + grip.y * 1.4, -0.2, 2.6)
		var joints: Array = arm.fingers[f]
		arm.turn(joints[0], Basis.from_euler(Vector3(-curl * 1.35, splay, 0.0)))
		arm.turn(joints[1], Basis(Vector3.RIGHT, -curl * 1.6))
		arm.turn(joints[2], Basis(Vector3.RIGHT, -curl * 1.05))
	var tuck := clampf(grip.z, 0.0, 1.0)
	arm.turn(arm.thumb[0], Basis.from_euler(Vector3(deg_to_rad(lerpf(-22.0, -46.0, tuck)),
		deg_to_rad(lerpf(44.0, 16.0, tuck)), deg_to_rad(lerpf(58.0, 84.0, tuck)))))
	arm.turn(arm.thumb[1], Basis(Vector3.RIGHT, -lerpf(0.12, 0.45, tuck) - grip.x * 0.25))
	arm.turn(arm.thumb[2], Basis(Vector3.RIGHT, -lerpf(0.1, 0.55, maxf(tuck, grip.x))))


## A basis whose -Z runs along `dir`, its +Y toward `up`.
static func _along(dir: Vector3, up: Vector3) -> Basis:
	var z := -dir.normalized()
	var x := up.cross(z)
	if x.length_squared() < 1e-8:
		x = Vector3.UP.cross(z) if absf(z.y) < 0.95 else Vector3.RIGHT
	x = x.normalized()
	return Basis(x, z.cross(x), z)


## Turns `hand` back toward the forearm (along `fore`) if it bends further
## than a wrist can.
static func _limit_wrist(hand: Basis, fore: Vector3) -> Basis:
	var fingers := -hand.z
	var angle := fingers.angle_to(fore)
	if angle <= WRIST_LIMIT:
		return hand
	var axis := fingers.cross(fore)
	if axis.length_squared() < 1e-8:
		return hand
	return Basis(axis.normalized(), angle - WRIST_LIMIT) * hand


## A hand's turn from where its fingers point and which way its palm faces.
static func aim(fingers: Vector3, palm: Vector3) -> Basis:
	var z := -fingers.normalized()
	var y := -(palm - palm.project(z))
	if y.length_squared() < 1e-8:
		y = Vector3.UP - Vector3.UP.project(z)
	y = y.normalized()
	return Basis(y.cross(z), y, z)


static func _euler(deg: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))


# --- Sampling ------------------------------------------------------------------

## A hand's wrist at time t in its arm's own space: the position along a
## smooth curve through the keys, the turn trailing it a little.
func _sample_hand(track: Array, t: float, side: float, cam_xf: Transform3D) -> Transform3D:
	var to_arm := func(k: Dictionary) -> Transform3D: return _hand_key(k, side, cam_xf)
	var pos := _sample_vec(track, t, func(k: Dictionary) -> Vector3: return (to_arm.call(k) as Transform3D).origin)
	var rot := _sample_turn(track, t - TURN_LAG, func(k: Dictionary) -> Basis: return (to_arm.call(k) as Transform3D).basis)
	var sway := Vector3(sin(t * 2.1 + side), sin(t * 1.7 + side * 2.0), 0.0) * 0.0025
	return Transform3D(rot, pos + sway)


## A hand key as a wrist pose in its arm's space. "cam" keys are already
## there (the left hand's mirrored, so one key serves both); keys against a
## target are placed in the world and brought into camera space.
func _hand_key(key: Dictionary, side: float, cam_xf: Transform3D) -> Transform3D:
	var turn := _euler(key.get("rot", Vector3.ZERO))
	if key.has("aim"):
		turn = aim(key["aim"][0], key["aim"][1])
	var local := Transform3D(turn, key.get("at", Vector3.ZERO))
	var space := StringName(str(key.get("in", "cam")))
	if space == &"cam":
		return local
	var xf := cam_xf.affine_inverse() * (_frame(space) * local)
	if side < 0.0:
		xf = Transform3D(MIRROR * xf.basis * MIRROR, MIRROR * xf.origin)
	return xf


## The key in effect at t (the last one at or before it).
static func _key_at(track: Array, t: float) -> Dictionary:
	var times: Array = track[0]
	var i := 0
	while i + 1 < times.size() and float(times[i + 1]) <= t:
		i += 1
	var value: Variant = (track[1] as Array)[i]
	return value if value is Dictionary else {}


## The segment of a track around t: [index of the key before, 0..1 through
## the segment, its length]. Before the first key or after the last, it
## sits on that key.
static func _segment(track: Array, t: float) -> Array:
	var times: Array = track[0]
	var n := times.size()
	if n == 1 or t <= float(times[0]):
		return [0, 0.0, 1.0]
	if t >= float(times[n - 1]):
		return [n - 2, 1.0, maxf(float(times[n - 1]) - float(times[n - 2]), 0.001)]
	var i := 0
	while float(times[i + 1]) <= t:
		i += 1
	var span := maxf(float(times[i + 1]) - float(times[i]), 0.001)
	return [i, (t - float(times[i])) / span, span]


## A vector channel at t through every key's `get_value(key)`: a cubic curve
## with tangents from the neighbouring keys, flat at "hold" keys.
static func _sample_vec(track: Array, t: float, get_value: Callable) -> Vector3:
	var values: Array = track[1]
	if values.size() == 1:
		return get_value.call(values[0])
	var seg := _segment(track, t)
	var i: int = seg[0]
	var s: float = seg[1]
	var span: float = seg[2]
	var a: Vector3 = get_value.call(values[i])
	var b: Vector3 = get_value.call(values[i + 1])
	var ma := _tangent(track, i, get_value) * span
	var mb := _tangent(track, i + 1, get_value) * span
	var s2 := s * s
	var s3 := s2 * s
	return a * (2.0 * s3 - 3.0 * s2 + 1.0) + ma * (s3 - 2.0 * s2 + s) + b * (3.0 * s2 - 2.0 * s3) + mb * (s3 - s2)


static func _tangent(track: Array, i: int, get_value: Callable) -> Vector3:
	var times: Array = track[0]
	var values: Array = track[1]
	if bool((track[2] as Array)[i]) or i == 0 or i == times.size() - 1:
		return Vector3.ZERO
	var before: Vector3 = get_value.call(values[i - 1])
	var after: Vector3 = get_value.call(values[i + 1])
	return (after - before) / maxf(float(times[i + 1]) - float(times[i - 1]), 0.001)


## A turn channel at t: eased from key to key, slowing into "hold" keys.
static func _sample_turn(track: Array, t: float, get_value: Callable) -> Basis:
	var values: Array = track[1]
	if values.size() == 1:
		return get_value.call(values[0])
	var seg := _segment(track, t)
	var i: int = seg[0]
	var w := _ease(track, i, seg[1])
	var a: Basis = get_value.call(values[i])
	var b: Basis = get_value.call(values[i + 1])
	return Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), w))


static func _sample_float(track: Array, t: float) -> float:
	return _sample_vec(track, t, func(v: float) -> Vector3: return Vector3(v, 0.0, 0.0)).x


## 0..1 through segment i at s, flat where a key is held, straight through
## where it isn't.
static func _ease(track: Array, i: int, s: float) -> float:
	var holds: Array = track[2]
	var m0 := 0.0 if bool(holds[i]) else 1.0
	var m1 := 0.0 if bool(holds[i + 1]) else 1.0
	var s2 := s * s
	var s3 := s2 * s
	return m0 * (s3 - 2.0 * s2 + s) + (3.0 * s2 - 2.0 * s3) + m1 * (s3 - s2)


# --- Held things and water ----------------------------------------------------------

## Takes `thing` into the right hand, from where it lies.
func _grab(thing: Node3D) -> void:
	if thing == null:
		return
	_held = thing
	for target_name: StringName in _targets:
		if _targets[target_name] == thing:
			_frozen[target_name] = thing.global_transform.orthonormalized()
	var grip := _arms[0].grip
	var at := thing.global_transform
	thing.get_parent().remove_child(thing)
	grip.add_child(thing)
	thing.global_transform = at
	_held_from = thing.transform
	_held_age = 0.0


## How a held log sits in the hand: across the palm, hanging from it with
## the fingers round it, where along its length the hand took it.
func _held_grip() -> Transform3D:
	var along := clampf(_held_from.origin.x, -0.09, 0.09)
	return Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, 0.25), Vector3(along, -0.02, 0.0))


## Lets go of what the right hand holds, lobbing it to land on `into`.
func _throw(into: Node3D) -> void:
	if _held == null:
		return
	var thing := _held
	_held = null
	var parent: Node = _target(&"land_in")
	if parent == null:
		parent = get_tree().current_scene if get_tree().current_scene else get_tree().root
	var at := thing.global_transform
	thing.get_parent().remove_child(thing)
	parent.add_child(thing)
	thing.global_transform = at
	var land := into.global_transform if into else at.translated(-camera.global_basis.z * 0.6)
	_flight = {"node": thing, "from": at, "to": land, "age": 0.0,
		"time": clampf(at.origin.distance_to(land.origin) * 0.9, 0.25, 0.5)}


func _fly(delta: float) -> void:
	if _flight.is_empty():
		return
	var thing: Node3D = _flight["node"]
	if not is_instance_valid(thing):
		_flight = {}
		return
	_flight["age"] = float(_flight["age"]) + delta
	var s := clampf(float(_flight["age"]) / float(_flight["time"]), 0.0, 1.0)
	var from: Transform3D = _flight["from"]
	var to: Transform3D = _flight["to"]
	var pos := from.origin.lerp(to.origin, s) + Vector3.UP * 0.1 * 4.0 * s * (1.0 - s)
	var spin := Basis(from.basis.x.normalized(), -sin(s * PI) * 0.6)
	var turn := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, s)))
	thing.global_transform = Transform3D(spin * turn, pos)
	if s >= 1.0:
		_land()


func _land() -> void:
	var thing: Node3D = _flight.get("node")
	var to: Transform3D = _flight.get("to", Transform3D.IDENTITY)
	_flight = {}
	landed = null
	if thing and is_instance_valid(thing):
		thing.global_transform = to
		landed = thing
	cue.emit(&"landed")


## A few drops of water falling from `at`.
func _spill(at: Vector3, count: int) -> void:
	_drops.global_position = at
	_drops.amount = maxi(count, 1)
	_drops.restart()
	_drops.emitting = true


func _make_drops() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Drops"
	p.one_shot = true
	p.emitting = false
	p.amount = 12
	p.lifetime = 0.9
	p.explosiveness = 0.7
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.05
	p.direction = Vector3.DOWN
	p.spread = 25.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var drop := SphereMesh.new()
	drop.radius = 0.0035
	drop.height = 0.009
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.9, 0.95, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = mat
	p.mesh = drop
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
