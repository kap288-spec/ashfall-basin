class_name AnimalLiveModifier
extends SkeletonModifier3D
## The live layer over a baked animal's clips, as one skeleton modifier
## (one modifier keeps every skinned mesh of the skeleton on the same pose):
##
## - Looking: turns the head toward `target` while `looking`, shared out
##   along the neck bones and the head, limited to what a neck can do, and
##   eased in and out. Bones point along their +Y axis.
## - Breathing: swells the chest and belly skin bones (leaf bones that only
##   carry the skin, so nothing else scales) at `breath_rate`, deeper when
##   the animal breathes slowly, shallow and quick when it pants.

## Global point to look at while `looking`.
var target: Vector3 = Vector3.ZERO
var looking: bool = false
## Neck bones from the body to the head, then the head; each takes its
## share of the turn.
var look_bones: PackedInt32Array = []
var look_shares: PackedFloat32Array = []
var max_yaw: float = deg_to_rad(65.0)
var max_pitch: float = deg_to_rad(35.0)
## 0 keeps the head's own pitch (a lowered head stays low), 1 tips it fully.
var pitch_scale: float = 1.0
## Breaths per second times TAU (AnimalBody.breath_rate).
var breath_rate: float = 1.6
var breath_bones: PackedInt32Array = []
## Swell of each breathing bone (the chest more than the belly).
var breath_depths: PackedFloat32Array = []

var _weight: float = 0.0
var _yaw: float = 0.0
var _pitch: float = 0.0
var _phase: float = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_breathe(sk, delta)
	_look(sk, delta)


func _breathe(sk: Skeleton3D, delta: float) -> void:
	_phase = fmod(_phase + breath_rate * delta, TAU)
	var amp := 0.028 * clampf(2.2 / maxf(breath_rate, 0.5), 0.35, 1.2)
	var s := sin(_phase)
	var breath := s * s * signf(s) * 0.5 + s * 0.5
	for i in breath_bones.size():
		var a := amp * breath_depths[i] * breath
		sk.set_bone_pose_scale(breath_bones[i], Vector3(1.0 + a, 1.0, 1.0 + a))


func _look(sk: Skeleton3D, delta: float) -> void:
	if look_bones.is_empty():
		return
	_weight = move_toward(_weight, 1.0 if looking else 0.0, delta * 2.5)
	var want_yaw := 0.0
	var want_pitch := 0.0
	if looking:
		var hp := sk.get_bone_global_pose(look_bones[look_bones.size() - 1])
		var to := sk.global_transform.affine_inverse() * target - hp.origin
		var fwd := hp.basis.y.normalized()
		var flat_to := Vector2(to.x, to.z)
		var flat_fwd := Vector2(fwd.x, fwd.z)
		if flat_to.length() > 0.01 and flat_fwd.length() > 0.01:
			want_yaw = clampf(angle_difference(atan2(-flat_fwd.x, -flat_fwd.y), atan2(-flat_to.x, -flat_to.y)), -max_yaw, max_yaw)
			want_pitch = clampf(atan2(to.y, flat_to.length()) - atan2(fwd.y, flat_fwd.length()), -max_pitch, max_pitch) * pitch_scale
	var k := 1.0 - exp(-6.0 * delta)
	_yaw = lerpf(_yaw, want_yaw * _weight, k)
	_pitch = lerpf(_pitch, want_pitch * _weight, k)
	if absf(_yaw) < 1e-4 and absf(_pitch) < 1e-4:
		return
	for i in look_bones.size():
		var b := look_bones[i]
		var g := sk.get_bone_global_pose(b)
		var dir := g.basis.y
		var side := Vector3.UP.cross(Vector3(dir.x, 0.0, dir.z)).normalized()
		var turn := Basis(Vector3.UP, _yaw * look_shares[i])
		if side.length() > 0.5:
			turn = turn * Basis(side, -_pitch * look_shares[i])
		var parent := sk.get_bone_parent(b)
		var parent_global := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
		var local := parent_global.affine_inverse() * Transform3D(turn * g.basis, g.origin)
		sk.set_bone_pose_rotation(b, local.basis.get_rotation_quaternion())
