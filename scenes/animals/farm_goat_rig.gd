class_name FarmGoatRig
extends SkeletonModifier3D
## A farm goat's shape and resting pose over the mountain goat's baked clips,
## as a skeleton modifier after the clips and the look-at layer:
##
## - long floppy ears (`lop_ears`) hang down beside the face, wherever the
##   head turns; upright ears are left as baked;
## - a kid (`kid`) has a bigger head and ears for its body;
## - `lie` (0..1) folds the legs under the body and lowers it to the ground:
##   front knees first, then the hind legs, as a goat lies down;
## - `beard` shrinks the wild goat's long beard, or takes it off;
## - open_mouth() drops the jaw for a bleat.

## The ears hang down beside the face.
var lop_ears: bool = false
var kid: bool = false
## The beard's size against the baked one (0 none).
var beard: float = 1.0
## 0 standing .. 1 lying down; FarmGoat eases it.
var lie: float = 0.0

var _root: int = -1
var _head: int = -1
var _jaw: int = -1
var _beard: int = -1
var _neck: int = -1
var _head_rest_inv: Basis = Basis.IDENTITY
var _mouth_left: float = 0.0
var _mouth_len: float = 1.0
var _ears: PackedInt32Array = []
## Where each floppy ear points, in the head's rest frame.
var _ear_dirs: Array[Vector3] = []
## [bone, direction when lying (skeleton space), front leg]
var _legs: Array = []
var _drop: float = 0.34


## Finds the bones on `sk`.
func setup(sk: Skeleton3D) -> void:
	_root = sk.find_bone("root")
	_head = sk.find_bone("head")
	_jaw = sk.find_bone("jaw")
	_beard = sk.find_bone("beard")
	_neck = sk.find_bone("neck1")
	_ears = PackedInt32Array()
	_ear_dirs.clear()
	var head_rest := sk.get_bone_global_rest(_head) if _head >= 0 else Transform3D.IDENTITY
	_head_rest_inv = head_rest.basis.inverse()
	for ear_name: String in ["earL", "earR"]:
		var b := sk.find_bone(ear_name)
		if b < 0:
			continue
		_ears.append(b)
		var side := signf(sk.get_bone_global_rest(b).origin.x)
		var hang := Vector3(side * 0.42, -1.0, 0.12).normalized()
		_ear_dirs.append(head_rest.basis.inverse() * hang)
	_legs.clear()
	for side: String in ["L", "R"]:
		var s := -1.0 if side == "L" else 1.0
		_leg(sk, "humerus" + side, Vector3(s * 0.08, -1.0, 0.25), true)
		_leg(sk, "radius" + side, Vector3(0.0, -0.25, -1.0), true)
		_leg(sk, "metacarpus" + side, Vector3(0.0, -0.05, 1.0), true)
		_leg(sk, "femur" + side, Vector3(s * 0.3, -0.55, -0.8), false)
		_leg(sk, "tibia" + side, Vector3(s * 0.1, -0.2, 1.0), false)
		_leg(sk, "metatarsus" + side, Vector3(s * 0.05, -0.05, -1.0), false)
	var pelvis := sk.find_bone("pelvis")
	if pelvis >= 0:
		# Down to the belly resting on the ground.
		_drop = sk.get_bone_global_rest(pelvis).origin.y * 0.5


## Opens the mouth and closes it again over `seconds` (a bleat).
func open_mouth(seconds: float) -> void:
	_mouth_len = maxf(seconds, 0.2)
	_mouth_left = _mouth_len


func _leg(sk: Skeleton3D, bone_name: String, dir: Vector3, front: bool) -> void:
	var b := sk.find_bone(bone_name)
	if b >= 0:
		_legs.append([b, dir.normalized(), front])


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if kid and _head >= 0:
		sk.set_bone_pose_scale(_head, Vector3.ONE * 1.14)
	if _beard >= 0 and beard < 0.999:
		sk.set_bone_pose_scale(_beard, Vector3.ONE * maxf(beard, 0.02))
	if lie > 0.001:
		_lie_down(sk)
	if lop_ears:
		_hang_ears(sk)
	if _mouth_left > 0.0 and _jaw >= 0 and _head >= 0:
		_mouth_left = maxf(_mouth_left - delta, 0.0)
		_turn_up(sk, _jaw, -sin(PI * (1.0 - _mouth_left / _mouth_len)) * 0.32)


func _hang_ears(sk: Skeleton3D) -> void:
	var head := sk.get_bone_global_pose(_head)
	for i in _ears.size():
		var want := (head.basis * _ear_dirs[i]).normalized()
		_point_bone(sk, _ears[i], want, 1.0)
		sk.set_bone_pose_scale(_ears[i], Vector3(1.2, 1.7, 1.25))


func _lie_down(sk: Skeleton3D) -> void:
	var front := clampf(lie * 1.5, 0.0, 1.0)
	var hind := clampf(lie * 1.5 - 0.5, 0.0, 1.0)
	if _root >= 0:
		var drop := _drop * (front * 0.45 + hind * 0.55)
		sk.set_bone_pose_position(_root, sk.get_bone_rest(_root).origin + Vector3.DOWN * drop)
	for leg: Array in _legs:
		_point_bone(sk, int(leg[0]), leg[1], front if leg[2] else hind)
	# The head held up while it rests.
	if _neck >= 0:
		_turn_up(sk, _neck, 0.45 * front)


## Turns bone `b` up (negative: down) by `angle` radians about the head's
## side axis.
func _turn_up(sk: Skeleton3D, b: int, angle: float) -> void:
	var head := sk.get_bone_global_pose(_head)
	var side := (head.basis.orthonormalized() * _head_rest_inv.orthonormalized() * Vector3.RIGHT).normalized()
	var g := sk.get_bone_global_pose(b)
	var parent := sk.get_bone_parent(b)
	var parent_global := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var local := parent_global.basis.inverse() * (Basis(side, angle) * g.basis)
	sk.set_bone_pose_rotation(b, local.get_rotation_quaternion())


## Turns bone `b` so its +Y axis points `weight` of the way to `dir`
## (skeleton space), keeping its twist.
func _point_bone(sk: Skeleton3D, b: int, dir: Vector3, weight: float) -> void:
	var g := sk.get_bone_global_pose(b)
	var cur := g.basis.y.normalized()
	var want := cur.slerp(dir.normalized(), clampf(weight, 0.0, 1.0))
	if want.length_squared() < 1e-6:
		return
	want = want.normalized()
	var axis := cur.cross(want)
	# Already there, or turned right round (no one way to turn).
	if cur.dot(want) > 0.99999 or axis.length_squared() < 1e-10:
		return
	var turn := Basis(axis.normalized(), cur.angle_to(want))
	var parent := sk.get_bone_parent(b)
	var parent_global := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var local := parent_global.basis.inverse() * (turn * g.basis)
	sk.set_bone_pose_rotation(b, local.get_rotation_quaternion())
