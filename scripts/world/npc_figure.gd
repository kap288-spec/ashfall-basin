class_name NpcFigure
extends Node3D
## A person in the basin, built from painted shapes (see NpcLooks): about
## 1.75 m tall, origin at the feet, facing -Z. They breathe, turn their head
## (and body, when needed) toward whatever face() points them at, and nod and
## gesture while set_talking(true). The "injured" look sits slumped on the
## ground, legs out toward -Z, propped on one arm.

const HIP_Y := 0.92
const SEATED_HIP_Y := 0.14
const NECK_Y := 0.58
const SHOULDER := Vector3(0.205, 0.46, 0.0)
## How far the head turns before the body follows.
const HEAD_YAW_MAX := 1.22
const BODY_TURN_AT := 0.96
const HEAD_PITCH_MAX := 0.52
## Seconds after the last face() call before the head drifts back.
const FACE_HOLD := 1.5

var look_name := "hiker"
var seated := false

var _body: Node3D
var _hips: Node3D
var _torso: Node3D
var _chest: MeshInstance3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _rest: Dictionary = {}
var _target := Vector3.ZERO
var _target_age := 99.0
var _talking := false
var _talk_blend := 0.0
var _time := 0.0
var _head_yaw := 0.0
var _head_pitch := 0.0
var _body_yaw := 0.0
var _body_yaw_goal := 0.0


func _init() -> void:
	_time = randf() * 10.0


## Builds the figure for a look (ranger, outfitter, old_woman, hermit, hiker,
## pilot, geologist, suit, young_man, injured; anything else is a hiker).
## PropFactory.build_npc() calls this.
func setup(look: String) -> void:
	for child in get_children():
		child.free()
	var l := NpcLooks.look(look)
	look_name = str(l["name"])
	seated = bool(l["seated"])
	name = "Npc_" + look_name
	_build_rig(l)
	_add_collider()
	_pose_rest(l)


## Turns the head toward a world point, and the body too when the point is
## well off to the side. Call it every frame while someone is near; the head
## drifts back to rest a moment after the calls stop.
func face(point: Vector3) -> void:
	_target = point
	_target_age = 0.0


## Starts or stops the small nods and hand gesture of someone speaking.
func set_talking(on: bool) -> void:
	_talking = on


func _process(delta: float) -> void:
	if _body == null:
		return
	_time += delta
	_target_age += delta
	_talk_blend = move_toward(_talk_blend, 1.0 if _talking else 0.0, delta * 3.0)
	_update_facing(delta)
	_breathe()
	_animate_talk()


# --- Rig ---------------------------------------------------------------------

func _build_rig(l: Dictionary) -> void:
	var key := "npc_" + look_name
	_body = _pivot(self, "Body", Vector3.ZERO)
	_body.scale = l["scale"]
	_hips = _pivot(_body, "Hips", Vector3(0, HIP_Y, 0))
	PropKit.add_mesh(_hips, PropKit.mesh(key + "_legs", func() -> ArrayMesh: return NpcLooks.legs(l)), "Legs")
	_torso = _pivot(_body, "Torso", Vector3(0, HIP_Y, 0))
	_chest = PropKit.add_mesh(_torso, PropKit.mesh(key + "_torso", func() -> ArrayMesh: return NpcLooks.torso(l)), "Chest")
	_head = _pivot(_torso, "Head", Vector3(0, NECK_Y, 0))
	PropKit.add_mesh(_head, PropKit.mesh(key + "_head", func() -> ArrayMesh: return NpcLooks.head(l)), "Face")
	var upper := PropKit.mesh(key + "_upper_arm", func() -> ArrayMesh: return NpcLooks.upper_arm(l))
	var lower := PropKit.mesh(key + "_forearm", func() -> ArrayMesh: return NpcLooks.forearm(l))
	for side: float in [-1.0, 1.0]:
		var arm := _pivot(_torso, "ArmL" if side < 0.0 else "ArmR", Vector3(side * SHOULDER.x, SHOULDER.y, SHOULDER.z))
		PropKit.add_mesh(arm, upper, "Upper")
		var fore := _pivot(arm, "Forearm", Vector3(0, -NpcLooks.UPPER_ARM, 0))
		PropKit.add_mesh(fore, lower, "Lower")
		_arms.append(arm)
		_forearms.append(fore)


func _pivot(parent: Node3D, node_name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


func _add_collider() -> void:
	var sb := StaticBody3D.new()
	sb.name = "Collider"
	add_child(sb)
	var cs := CollisionShape3D.new()
	if seated:
		var box := BoxShape3D.new()
		box.size = Vector3(0.7, 0.8, 1.3)
		cs.shape = box
		cs.position = Vector3(0, 0.4, -0.3)
	else:
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.3
		capsule.height = 1.75
		cs.shape = capsule
		cs.position = Vector3(0, 0.875, 0)
	sb.add_child(cs)


## The resting pose: arms a little out, elbows soft; or sat slumped on the
## ground for the injured.
func _pose_rest(l: Dictionary) -> void:
	var hunch: float = l["hunch"]
	_torso.rotation.x = -hunch
	_head.rotation.x = hunch * 0.8
	_arms[0].rotation = Vector3(0.05, 0.0, -0.08)
	_arms[1].rotation = Vector3(0.05, 0.0, 0.08)
	_forearms[0].rotation.x = 0.18
	_forearms[1].rotation.x = 0.18
	if seated:
		_hips.position.y = SEATED_HIP_Y
		_hips.rotation.x = deg_to_rad(84.0)
		_torso.position.y = SEATED_HIP_Y
		_torso.rotation = Vector3(0.32, 0.0, 0.06)
		_head.rotation = Vector3(-0.38, 0.15, 0.22)
		_arms[1].rotation = Vector3(-0.38, 0.0, 0.3)
		_forearms[1].rotation.x = -0.05
		_arms[0].rotation = Vector3(0.55, 0.0, 0.35)
		_forearms[0].rotation.x = 1.45
	for n: Node3D in [_torso, _head, _arms[0], _arms[1], _forearms[0], _forearms[1]]:
		_rest[n] = n.rotation
	_chest.set_meta(&"rest_scale", _chest.scale)


# --- Animation ---------------------------------------------------------------

func _update_facing(delta: float) -> void:
	var yaw_goal := 0.0
	var pitch_goal := 0.0
	if _target_age < FACE_HOLD:
		var local := _body.global_transform.affine_inverse() * _target
		var head_at := Vector3(0, (SEATED_HIP_Y if seated else HIP_Y) + NECK_Y + 0.12, 0)
		var to := local - head_at
		yaw_goal = atan2(-to.x, -to.z)
		pitch_goal = atan2(to.y, Vector2(to.x, to.z).length())
		if not seated and absf(yaw_goal) > BODY_TURN_AT:
			_body_yaw_goal = wrapf(_body_yaw + yaw_goal * 0.85, -PI, PI)
	_body_yaw = lerp_angle(_body_yaw, _body_yaw_goal, clampf(delta * 2.2, 0.0, 1.0))
	_body.rotation.y = _body_yaw
	var limit := HEAD_YAW_MAX * (0.7 if seated else 1.0)
	_head_yaw = lerpf(_head_yaw, clampf(yaw_goal, -limit, limit), clampf(delta * 4.0, 0.0, 1.0))
	_head_pitch = lerpf(_head_pitch, clampf(pitch_goal, -HEAD_PITCH_MAX, HEAD_PITCH_MAX), clampf(delta * 4.0, 0.0, 1.0))


func _breathe() -> void:
	var s := sin(_time * 1.7)
	var rest: Vector3 = _chest.get_meta(&"rest_scale", Vector3.ONE)
	_chest.scale = rest * Vector3(1.0 + s * 0.012, 1.0 + s * 0.006, 1.0 + s * 0.02)
	var torso_rest: Vector3 = _rest[_torso]
	_torso.rotation = torso_rest + Vector3(s * 0.008, 0.0, 0.0)
	for i in 2:
		var arm_rest: Vector3 = _rest[_arms[i]]
		_arms[i].rotation = arm_rest + Vector3(sin(_time * 0.9 + i) * 0.015, 0.0, (1.0 if i == 1 else -1.0) * s * 0.01)


## Head turn plus talking nods; the right hand comes up and moves while
## talking.
func _animate_talk() -> void:
	var nod := (sin(_time * 5.3) * 0.6 + sin(_time * 3.1) * 0.4) * 0.07 * _talk_blend
	var head_rest: Vector3 = _rest[_head]
	_head.rotation = head_rest + Vector3(_head_pitch + nod, _head_yaw, sin(_time * 0.5) * 0.02)
	var fore_rest: Vector3 = _rest[_forearms[1]]
	var arm_rest: Vector3 = _rest[_arms[1]]
	var wave := sin(_time * 2.4) * 0.5 + 0.5
	if not seated:
		_arms[1].rotation += Vector3(0.35 + wave * 0.12, 0.0, -0.06) * _talk_blend
		_forearms[1].rotation = fore_rest + Vector3(0.9 + wave * 0.35, 0.0, 0.0) * _talk_blend
	else:
		_arms[1].rotation = arm_rest
		_forearms[1].rotation = fore_rest
