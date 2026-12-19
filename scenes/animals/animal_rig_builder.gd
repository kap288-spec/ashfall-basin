class_name AnimalRigBuilder
extends RefCounted
## Collects an animal model's joints, the shapes on each joint and its legs,
## then bakes them into a template that AnimalBody.from_template() turns into
## nodes. All positions are given in model space: the ground under the body's
## center is the origin, forward is -Z and up is +Y.

var joints: Array[Dictionary] = []
var legs: Array[Dictionary] = []
## Free-form numbers for the animator: rig, leg_len, trots, length, height...
var params: Dictionary = {"rig": &"quadruped"}
var _kits: Dictionary = {}
var _positions: Dictionary = {}


## Adds a joint at a model-space position under `parent` (&"" = the root).
func joint(joint_name: StringName, parent: StringName, pos: Vector3) -> void:
	joints.append({"name": joint_name, "parent": parent, "pos": pos})
	_positions[joint_name] = pos


## The shape kit for a joint, in that joint's space.
func kit(joint_name: StringName) -> AnimalMeshKit:
	if not _kits.has(joint_name):
		_kits[joint_name] = AnimalMeshKit.new(_positions.get(joint_name, Vector3.ZERO))
	return _kits[joint_name]


## Model-space position of a joint.
func pos(joint_name: StringName) -> Vector3:
	return _positions.get(joint_name, Vector3.ZERO)


## A pair of legs (front or hind). `style` keys: upper, lower (segment
## lengths), r_top, r_knee, r_foot (radii), top, low, foot_color (colors),
## foot (&"paw" or &"hoof"), foot_h (height of the foot point above ground),
## bend (+1 knee forward, -1 hock backward), thigh (radii of a muscle blob at
## the top, or Vector3.ZERO).
func leg_pair(front: bool, z: float, x: float, height: float, style: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var leg_name := StringName("leg_%s%s" % ["f" if front else "b", "l" if side < 0.0 else "r"])
		var low_name := StringName(str(leg_name) + "_low")
		var upper: float = style["upper"]
		var lower: float = style["lower"]
		var hip := Vector3(x * side, height, z)
		var knee := hip - Vector3(0.0, upper, 0.0)
		var foot := knee - Vector3(0.0, lower, 0.0)
		joint(leg_name, &"body", hip)
		joint(low_name, leg_name, knee)
		var top: Color = style["top"]
		var low: Color = style["low"]
		var foot_color: Color = style.get("foot_color", low.darkened(0.4))
		var r_top: float = style["r_top"]
		var r_knee: float = style["r_knee"]
		var r_foot: float = style["r_foot"]
		var k := kit(leg_name)
		k.limb(hip, knee, r_top, r_knee, top, top.lerp(low, 0.5))
		var thigh: Vector3 = style.get("thigh", Vector3.ZERO)
		if thigh != Vector3.ZERO:
			var thigh_center := hip + Vector3(0.0, -thigh.y * 0.45, 0.0)
			k.ellipsoid(thigh_center, thigh, top, top.lerp(low, 0.4), 1)
		var kl := kit(low_name)
		kl.limb(knee, foot, r_knee * 0.92, r_foot, top.lerp(low, 0.6), low)
		var foot_h: float = style.get("foot_h", r_foot)
		if style.get("foot", &"paw") == &"hoof":
			kl.limb(foot, foot - Vector3(0.0, foot_h * 0.9, 0.0), r_foot * 1.05, r_foot * 1.2,
				foot_color, foot_color.darkened(0.3), 6)
		else:
			kl.ellipsoid(foot + Vector3(0.0, -foot_h * 0.25, -r_foot * 0.6),
				Vector3(r_foot * 1.25, foot_h, r_foot * 1.7), foot_color, foot_color.darkened(0.25), 1)
		legs.append({
			"name": leg_name, "low": low_name, "hip": hip, "upper": upper, "lower": lower,
			"bend": float(style.get("bend", 1.0)), "front": front, "side": side,
			"foot_h": foot_h,
		})


## A neck from `base` to `head_pos`, with the head joint at its end.
func neck(base: Vector3, head_pos: Vector3, r0: float, r1: float, c0: Color, c1: Color) -> void:
	joint(&"neck", &"body", base)
	joint(&"head", &"neck", head_pos)
	kit(&"neck").limb(base, head_pos, r0, r1, c0, c1, 8)


## A lower jaw hinged at `hinge`, reaching to `tip`.
func jaw(hinge: Vector3, tip: Vector3, r0: float, r1: float, color: Color) -> void:
	joint(&"jaw", &"head", hinge)
	kit(&"jaw").limb(hinge, tip, r0, r1, color, color.darkened(0.1), 6)


## Two ears mirrored on x. `shape` &"round" (bears), &"pointed" (cats, dogs)
## or &"leaf" (broad deer and moose ears).
func ears(at: Vector3, size: Vector3, outer: Color, inner: Color, shape: StringName, splay: float = 0.3) -> void:
	for side: float in [-1.0, 1.0]:
		var ear_name := StringName("ear_l" if side < 0.0 else "ear_r")
		var base := Vector3(at.x * side, at.y, at.z)
		joint(ear_name, &"head", base)
		var k := kit(ear_name)
		if shape == &"round":
			k.ellipsoid(base + Vector3(0.0, size.y * 0.6, 0.0), size, outer, inner, 1)
		elif shape == &"leaf":
			# A broad oval ear reaching sideways and up by `splay` radians.
			var turn := Basis(Vector3(0.0, 0.0, 1.0), side * splay)
			k.ellipsoid(base + turn * Vector3(side * size.x * 0.9, 0.0, 0.0), size, outer, inner, 1, turn)
		else:
			var tip := base + Vector3(side * size.y * splay, size.y, size.z)
			k.cone(base, tip, size.x, outer, outer.lerp(inner, 0.3), 5, 0.55)


## A tail through `points` (model space); the second joint starts at
## points[split] so the tip can curl on its own.
func tail(points: PackedVector3Array, radii: PackedFloat32Array, colors: Array[Color], split: int = 0) -> void:
	joint(&"tail", &"body", points[0])
	if split <= 0 or split >= points.size() - 1:
		kit(&"tail").tube(points, radii, colors, 7)
		return
	joint(&"tail2", &"tail", points[split])
	var near_colors: Array[Color] = []
	var far_colors: Array[Color] = []
	for i in points.size():
		var c: Color = colors[mini(i, colors.size() - 1)]
		if i <= split:
			near_colors.append(c)
		if i >= split:
			far_colors.append(c)
	kit(&"tail").tube(points.slice(0, split + 1), radii.slice(0, split + 1), near_colors, 7)
	kit(&"tail2").tube(points.slice(split), radii.slice(split), far_colors, 7)


## Bakes the shapes into meshes. The result is shared by every animal of
## this model, so it must not be changed afterwards.
func finish(material: Material) -> Dictionary:
	var meshes: Dictionary = {}
	for joint_name: StringName in _kits:
		var k: AnimalMeshKit = _kits[joint_name]
		if not k.is_empty():
			meshes[joint_name] = k.commit(material)
	var local_joints: Array[Dictionary] = []
	for j in joints:
		var parent: StringName = j["parent"]
		var parent_pos: Vector3 = _positions.get(parent, Vector3.ZERO) if parent != &"" else Vector3.ZERO
		local_joints.append({"name": j["name"], "parent": parent, "pos": j["pos"] - parent_pos})
	var body_pos: Vector3 = _positions.get(&"body", Vector3.ZERO)
	var local_legs: Array[Dictionary] = []
	for leg in legs:
		var copy := leg.duplicate()
		copy["hip_body"] = (leg["hip"] as Vector3) - body_pos
		local_legs.append(copy)
	if not params.has("head_pos") and _positions.has(&"head"):
		params["head_pos"] = _positions[&"head"]
	if not params.has("body_y"):
		params["body_y"] = body_pos.y
	return {"joints": local_joints, "meshes": meshes, "legs": local_legs, "params": params,
		"body_pos": body_pos}
