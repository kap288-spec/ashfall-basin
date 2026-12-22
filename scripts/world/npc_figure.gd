class_name NpcFigure
extends Node3D
## A person in the basin (see NpcLooks for who looks like what): sculpted,
## painted meshes from NpcBody, NpcClothes, NpcFace and NpcHair hung on a
## simple joint hierarchy, origin at the feet, facing -Z.
##
## Joints: Body (turns to face) > Hips > Leg > Knee > Ankle, and Body >
## Torso > Head (neck) > Skull > Jaw, Eye, Lid; Torso > Arm > Elbow > Hand.
## Each rigid part is its own MeshInstance3D on its joint; seams sit under
## clothing or in rounded joint caps. Meshes are cached per look.
##
## They breathe, shift their weight (legs keep their feet planted with a
## two-bone IK), blink, and look at whatever face() points them at, eyes
## first and the head after. set_talking(true) works the jaw and a hand.
## Each look has its own idle fidget (Jesse glances away, Rook's head
## twitches, Hollis folds his arms). The "injured" look sits slumped on the
## ground, one leg out, propped on an arm.

## How far the head turns (radians, either way) on the neck.
const HEAD_YAW_MAX := 1.15
## How far off to the side a target must be before the whole body turns.
const BODY_TURN_AT := 0.96
## How far the head tips up or down.
const HEAD_PITCH_MAX := 0.5
## How far the eyes turn in the head, ahead of it.
const EYE_YAW_MAX := 0.45
const EYE_PITCH_MAX := 0.32
## Seconds after the last face() call before the head drifts back.
const FACE_HOLD := 1.5

## The look this figure was built as (see NpcLooks.NAMES).
var look_name := "hiker"
## True for the look that sits on the ground (no body turning, no leg IK).
var seated := false

var _l: Dictionary = {}
var _sk: Dictionary = {}
var _body: Node3D
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _skull: Node3D
var _jaw: Node3D
var _skull_mesh: MeshInstance3D
var _eyes: Array[Node3D] = []
var _lids: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _ankles: Array[Node3D] = []
var _pose: Dictionary = {}
var _feet: Array[Vector3] = []
var _foot_yaw: Array[float] = []
var _lid_close := 0.6
var _lid_follow := 0.0

var _target := Vector3.ZERO
var _target_age := 99.0
var _talking := false
var _talk_blend := 0.0
var _time := 0.0
var _head_yaw := 0.0
var _head_pitch := 0.0
var _eye_yaw := 0.0
var _eye_pitch := 0.0
var _body_yaw := 0.0
var _body_yaw_goal := 0.0
var _blink_in := 2.0
var _blink_t := -1.0
var _saccade_in := 1.0
var _saccade := Vector2.ZERO
var _fidget_in := 4.0
var _fidget_t := -1.0
var _fidget_len := 0.0
var _fidget_side := 1.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()
	_time = _rng.randf() * 10.0
	_blink_in = _rng.randf_range(0.5, 3.0)
	_fidget_in = _rng.randf_range(2.0, 6.0)


## Builds the figure for a look (ranger, outfitter, old_woman, hermit, hiker,
## pilot, geologist, suit, young_man, injured; anything else is a hiker).
## Indoors (`outdoors` false) a long gun is out of the hands: June stands
## with just her stick, the gun propped by her door (Spawner).
## PropFactory.build_npc() calls this.
func setup(look: String, outdoors: bool = true) -> void:
	for child in get_children():
		child.free()
	_eyes.clear()
	_lids.clear()
	_arms.clear()
	_elbows.clear()
	_hands.clear()
	_legs.clear()
	_knees.clear()
	_ankles.clear()
	_l = NpcLooks.look(look)
	if not outdoors:
		(_l["extras"] as Array).erase("shotgun")
	look_name = str(_l["name"])
	seated = bool(_l["seated"])
	name = "Npc_" + look_name
	_sk = NpcBody.skeleton(_l)
	_build_rig()
	_add_collider()
	_pose = NpcPoses.rest(_l, _sk)
	_apply_rest()
	_add_held_items()
	_lid_close = 0.3 * float(_l["lid_up"]) + 0.36 * float(_l["lid_low"]) + 0.06


## Turns the head toward a world point, eyes first, and the body too when the
## point is well off to the side. Call it every frame while someone is near;
## the head drifts back to rest a moment after the calls stop.
## Where the face is, for the player's view to turn to in a conversation.
func head_position() -> Vector3:
	if _skull and _skull.is_inside_tree():
		return _skull.global_position
	return global_position + Vector3(0.0, 1.55, 0.0)


func face(point: Vector3) -> void:
	_target = point
	_target_age = 0.0


## Starts or stops the jaw and hand gesture of someone speaking.
func set_talking(on: bool) -> void:
	_talking = on


func _process(delta: float) -> void:
	if _body == null:
		return
	_time += delta
	_target_age += delta
	_talk_blend = move_toward(_talk_blend, 1.0 if _talking else 0.0, delta * 3.0)
	_update_facing(delta)
	_update_fidget(delta)
	var f := NpcPoses.frame(_l, _pose, _time, _talk_blend, _fidget_weight(), _fidget_side)
	_pose_body(f)
	_pose_head(f)
	_blink(delta)


# --- Rig ---------------------------------------------------------------------

func _build_rig() -> void:
	var sk := _sk
	_body = _joint(self, "Body", Vector3.ZERO)
	_hips = _joint(_body, "Hips", sk["hips"])
	_part(_hips, "Pelvis", "pelvis", func() -> ArrayMesh: return NpcBody.pelvis(_l, sk))
	_torso = _joint(_body, "Torso", sk["torso"])
	_part(_torso, "Chest", "torso", func() -> ArrayMesh: return NpcBody.torso(_l, sk))
	_head = _joint(_torso, "Head", sk["neck"] - sk["torso"])
	_part(_head, "Neck", "neck", func() -> ArrayMesh: return NpcFace.neck(_l, sk))
	_skull = _joint(_head, "Skull", sk["skull"] - sk["neck"])
	_skull_mesh = _part(_skull, "Face", "skull", func() -> ArrayMesh: return NpcFace.skull(_l, sk))
	var hd: float = sk["hd"]
	_jaw = _joint(_skull, "Jaw", NpcFace.jaw_pivot() * hd)
	_part(_jaw, "Lip", "jaw", func() -> ArrayMesh: return NpcFace.jaw(_l, sk))
	for side: float in [-1.0, 1.0]:
		var tag := "L" if side < 0.0 else "R"
		var n := "_l" if side < 0.0 else "_r"
		var center := NpcFace.eye_center(_l, side) * hd
		var eye := _joint(_skull, "Eye" + tag, center)
		_part(eye, "Ball", "eye" + n, func() -> ArrayMesh: return NpcFace.eyeball(_l, sk, side), false)
		_eyes.append(eye)
		var lid := _joint(_skull, "Lid" + tag, center)
		_part(lid, "Upper", "lid" + n, func() -> ArrayMesh: return NpcFace.upper_lid(_l, sk, side), false)
		_lids.append(lid)
		var arm := _joint(_torso, "Arm" + tag, sk["shoulder" + n] - sk["torso"])
		_part(arm, "Upper", "upper_arm" + n, func() -> ArrayMesh: return NpcBody.upper_arm(_l, sk, side))
		var elbow := _joint(arm, "Elbow", sk["elbow" + n] - sk["shoulder" + n])
		_part(elbow, "Lower", "forearm" + n, func() -> ArrayMesh: return NpcBody.forearm(_l, sk, side))
		var hand := _joint(elbow, "Hand", sk["wrist" + n] - sk["elbow" + n])
		var grip := NpcPoses.grip(_l, side)
		_part(hand, "Mitt", "hand%s_%d" % [n, roundi(grip * 100.0)], func() -> ArrayMesh: return NpcBody.hand(_l, sk, side, grip))
		_arms.append(arm)
		_elbows.append(elbow)
		_hands.append(hand)
		var leg := _joint(_hips, "Leg" + tag, sk["leg" + n] - sk["hips"])
		_part(leg, "Thigh", "thigh" + n, func() -> ArrayMesh: return NpcBody.thigh(_l, sk, side))
		var knee := _joint(leg, "Knee", sk["knee" + n] - sk["leg" + n])
		_part(knee, "Shin", "shin" + n, func() -> ArrayMesh: return NpcBody.shin(_l, sk, side))
		var ankle := _joint(knee, "Ankle", sk["ankle" + n] - sk["knee" + n])
		_part(ankle, "Boot", "boot" + n, func() -> ArrayMesh: return NpcBody.boot(_l, sk, side))
		_legs.append(leg)
		_knees.append(knee)
		_ankles.append(ankle)


## A joint node at `pos` in its parent's space.
func _joint(parent: Node3D, node_name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


## A part's mesh on its joint, built once per look and cached.
func _part(joint: Node3D, node_name: String, part: String, build: Callable, shadows: bool = true) -> MeshInstance3D:
	var m := PropKit.mesh("npc_%s_%s" % [look_name, part], build)
	return PropKit.add_mesh(joint, m, node_name, Transform3D.IDENTITY, shadows)


## The StaticBody3D the player bumps into: a standing capsule, or a box
## round someone sitting.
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
		var height := float(_l["height"])
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.3
		capsule.height = height
		cs.shape = capsule
		cs.position = Vector3(0, height * 0.5, 0)
	sb.add_child(cs)


## Puts every joint in the look's resting pose and remembers where the feet
## are planted.
func _apply_rest() -> void:
	_feet.clear()
	_foot_yaw.clear()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var n := "_l" if side < 0.0 else "_r"
		var ankle: Vector3 = _sk["ankle" + n]
		var stance: float = _l["stance"]
		var fwd: float = _pose.get("foot_fwd" + n, 0.0)
		_feet.append(Vector3(side * stance, ankle.y, ankle.z - fwd))
		_foot_yaw.append(float(_pose.get("foot_yaw" + n, -side * 0.14)))
	var f := NpcPoses.frame(_l, _pose, 0.0, 0.0, 0.0, 1.0)
	_pose_body(f)
	_pose_head(f)


## True while the figure has a shotgun in hand.
func holds_gun() -> bool:
	return _elbows.size() > 0 and _elbows[0].has_node("Shotgun")


## Things held in the hands that depend on the resting pose: June's stick in
## her right hand and, out of doors, her shotgun broken open in the crook of
## her left arm. Both ride on their joints, so they move with her.
func _add_held_items() -> void:
	if NpcLooks.has(_l, "stick"):
		var hand := _hands[1]
		var hand_xf := _rel_xf(hand)
		var m := PropKit.mesh("npc_%s_stick" % look_name, func() -> ArrayMesh: return NpcPoses.stick(_l, _sk, hand_xf))
		PropKit.add_mesh(hand, m, "Stick")
	if NpcLooks.has(_l, "shotgun"):
		var elbow_xf := _rel_xf(_elbows[0])
		var gun_xf := NpcPoses.cradled_gun(_l, _sk, elbow_xf, _rel_xf(_hands[0]).origin)
		PropKit.add_mesh(_elbows[0], PropsItems.shotgun_mesh(true), "Shotgun", elbow_xf.affine_inverse() * gun_xf)


## A joint's transform relative to Body (works before entering the tree).
func _rel_xf(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != _body:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


# --- Animation ---------------------------------------------------------------

## Turns the body, head and eyes toward the face() target (or back to rest),
## with small darting eye movements in between.
func _update_facing(delta: float) -> void:
	var yaw_goal := 0.0
	var pitch_goal := 0.0
	if _target_age < FACE_HOLD:
		var local := _body.global_transform.affine_inverse() * _target
		var head_at: Vector3 = (_rel_xf(_skull) * Vector3(0, 0.06, 0))
		var to := local - head_at
		yaw_goal = atan2(-to.x, -to.z)
		pitch_goal = atan2(to.y, Vector2(to.x, to.z).length())
		if not seated and absf(yaw_goal) > BODY_TURN_AT:
			_body_yaw_goal = wrapf(_body_yaw + yaw_goal * 0.85, -PI, PI)
	_body_yaw = lerp_angle(_body_yaw, _body_yaw_goal, clampf(delta * 2.2, 0.0, 1.0))
	_body.rotation.y = _body_yaw
	var limit := HEAD_YAW_MAX * (0.7 if seated else 1.0)
	# The eyes get there fast; the head follows more slowly.
	var eye_goal := Vector2(clampf(yaw_goal, -limit - EYE_YAW_MAX, limit + EYE_YAW_MAX),
		clampf(pitch_goal, -HEAD_PITCH_MAX - EYE_PITCH_MAX, HEAD_PITCH_MAX + EYE_PITCH_MAX))
	_head_yaw = lerpf(_head_yaw, clampf(yaw_goal, -limit, limit), clampf(delta * 3.2, 0.0, 1.0))
	_head_pitch = lerpf(_head_pitch, clampf(pitch_goal, -HEAD_PITCH_MAX, HEAD_PITCH_MAX), clampf(delta * 3.2, 0.0, 1.0))
	var want := eye_goal - Vector2(_head_yaw, _head_pitch)
	_eye_yaw = lerpf(_eye_yaw, clampf(want.x, -EYE_YAW_MAX, EYE_YAW_MAX), clampf(delta * 14.0, 0.0, 1.0))
	_eye_pitch = lerpf(_eye_pitch, clampf(want.y, -EYE_PITCH_MAX, EYE_PITCH_MAX), clampf(delta * 14.0, 0.0, 1.0))
	_saccade_in -= delta
	if _saccade_in <= 0.0:
		# Rook and Hollis hold a fixed stare on whoever they are facing.
		var still := str(_l["fidget"]) == "twitch" or look_name == "outfitter"
		_saccade = Vector2.ZERO if still and _target_age < FACE_HOLD else Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.06, 0.06))
		_saccade_in = _rng.randf_range(0.6, 2.4)


## Counts down to the next idle fidget and runs it.
func _update_fidget(delta: float) -> void:
	if _fidget_t >= 0.0:
		_fidget_t += delta
		if _fidget_t > _fidget_len:
			_fidget_t = -1.0
			_fidget_in = NpcPoses.fidget_gap(_l, _rng)
		return
	_fidget_in -= delta
	var busy := _talking and not str(_l["fidget"]) in ["glance", "twitch"]
	if _fidget_in <= 0.0 and not busy:
		_fidget_t = 0.0
		_fidget_len = NpcPoses.fidget_length(_l, _rng)
		_fidget_side = -1.0 if _rng.randf() < 0.5 else 1.0


## 0..1: how far into the current fidget (eased in and out).
func _fidget_weight() -> float:
	if _fidget_t < 0.0:
		return 0.0
	var ease_t := minf(0.45, _fidget_len * 0.3)
	if str(_l["fidget"]) == "twitch":
		ease_t = 0.05
	return smoothstep(0.0, ease_t, _fidget_t) * smoothstep(_fidget_len, _fidget_len - ease_t, _fidget_t)


## Poses hips, torso, arms and legs from a frame of NpcPoses.
func _pose_body(f: Dictionary) -> void:
	_hips.position = (_sk["hips"] as Vector3) + (f["hips_pos"] as Vector3)
	_hips.rotation = f["hips_rot"]
	_torso.position = (_sk["torso"] as Vector3) + (f["hips_pos"] as Vector3)
	_torso.rotation = f["torso"]
	for i in 2:
		_arms[i].position = (_sk["shoulder" + ("_l" if i == 0 else "_r")] as Vector3) - (_sk["torso"] as Vector3) + Vector3(0, f["shrug"], 0)
		var arm := {}
		for layer: Array in f["arms"][i]:
			var spec := _resolve_arm(layer[0])
			arm = spec if arm.is_empty() else NpcPoses.blend_arm(arm, spec, layer[1])
		_solve_arm(i, arm)
	if seated:
		for i in 2:
			_legs[i].rotation = f["leg"][i]
			_knees[i].rotation = f["knee"][i]
			_ankles[i].rotation = f["ankle"][i]
	else:
		for i in 2:
			_solve_leg(i)


## An arm pose with its wrist target moved into Torso space from wherever it
## is anchored.
func _resolve_arm(pose: Dictionary) -> Dictionary:
	var at: Vector3 = pose["at"]
	var local := at - (_sk["torso"] as Vector3)
	match int(pose["anchor"]):
		NpcPoses.Anchor.HIPS:
			local = _torso.transform.affine_inverse() * (_hips.transform * (at - (_sk["hips"] as Vector3)))
		NpcPoses.Anchor.BODY:
			local = _torso.transform.affine_inverse() * at
	var out := pose.duplicate()
	out["at"] = local
	return out


## Two-bone IK for an arm: the elbow bends toward the pose's pole so the
## wrist reaches its target; the forearm twists and the hand bends after.
func _solve_arm(i: int, pose: Dictionary) -> void:
	var n := "_l" if i == 0 else "_r"
	var side := -1.0 if i == 0 else 1.0
	var l1: float = (_sk["shoulder" + n] as Vector3).distance_to(_sk["elbow" + n])
	var l2: float = (_sk["elbow" + n] as Vector3).distance_to(_sk["wrist" + n])
	var shoulder := _arms[i].position
	var d: Vector3 = (pose["at"] as Vector3) - shoulder
	var dist := clampf(d.length(), 0.08, l1 + l2 - 0.001)
	var dn := d.normalized()
	var pole: Vector3 = pose["pole"]
	var perp := pole - dn * pole.dot(dn)
	if perp.length_squared() < 1e-6:
		perp = Vector3.BACK - dn * dn.z
	perp = perp.normalized()
	var cos_a := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var elbow := shoulder + dn * l1 * cos_a + perp * l1 * sqrt(1.0 - cos_a * cos_a)
	var wrist := shoulder + dn * dist
	var upper := (elbow - shoulder).normalized()
	var fore := (wrist - elbow).normalized()
	# Sink the shoulder a little as the arm swings out or forward, so the top
	# of the sleeve stays under the line of the jacket.
	var lift := clampf(upper.x * side, 0.0, 1.0) + clampf(-upper.z, 0.0, 1.0) * 0.5
	_arms[i].position += Vector3(-side * 0.012, -0.03, 0.0) * lift * float(_sk["s"])
	# The forearm bends away from the pole, toward the arm's front (-Z).
	var bend_dir := -perp - upper * (-perp).dot(upper)
	if bend_dir.length_squared() < 1e-6:
		bend_dir = Vector3.FORWARD
	var z := -bend_dir.normalized()
	var y := -upper
	_arms[i].basis = Basis(y.cross(z).normalized(), y, z)
	var bend := acos(clampf(upper.dot(fore), -1.0, 1.0))
	_elbows[i].basis = Basis(Vector3.RIGHT, bend) * Basis(Vector3.UP, -side * float(pose["twist"]))
	var hand: Vector3 = pose["hand"]
	_hands[i].basis = Basis.from_euler(Vector3(hand.x, 0.0, -side * hand.z), EULER_ORDER_XZY)


## Two-bone IK: bends hip and knee so the boot stays where it was planted.
func _solve_leg(i: int) -> void:
	var n := "_l" if i == 0 else "_r"
	var l1: float = (_sk["leg" + n] as Vector3).y - (_sk["knee" + n] as Vector3).y
	var l2: float = (_sk["knee" + n] as Vector3).y - (_sk["ankle" + n] as Vector3).y
	var hips_xf := _hips.transform
	var hip: Vector3 = hips_xf * ((_sk["leg" + n] as Vector3) - (_sk["hips"] as Vector3))
	var target := _feet[i]
	var d := target - hip
	var dist := clampf(d.length(), 0.05, l1 + l2 - 0.002)
	var dn := d.normalized()
	var yaw := _foot_yaw[i]
	var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var perp := (fwd - dn * fwd.dot(dn)).normalized()
	var cos_a := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var knee := hip + dn * l1 * cos_a + perp * l1 * sqrt(1.0 - cos_a * cos_a)
	var foot := hip + dn * dist
	var thigh_b := _aim((knee - hip).normalized(), fwd)
	var shin_b := _aim((foot - knee).normalized(), fwd)
	_legs[i].basis = hips_xf.basis.inverse() * thigh_b
	_knees[i].basis = thigh_b.inverse() * shin_b
	_ankles[i].basis = shin_b.inverse() * Basis(Vector3.UP, yaw)


## A basis whose -Y points along `down` and whose front (-Z) leans to `fwd`.
static func _aim(down: Vector3, fwd: Vector3) -> Basis:
	var y := -down
	var front := (fwd - y * fwd.dot(y)).normalized()
	var z := -front
	var x := y.cross(z).normalized()
	return Basis(x, y, z)


## Neck, skull, eyes and jaw: rest pose, the look toward the target, talking
## and fidgets.
func _pose_head(f: Dictionary) -> void:
	var yaw := _head_yaw + float(f["head_yaw"])
	var pitch := _head_pitch + float(f["head_pitch"])
	var neck_rest: Vector3 = f["neck"]
	var skull_rest: Vector3 = f["skull"]
	_head.rotation = neck_rest + Vector3(pitch * 0.35, yaw * 0.35, float(f["head_roll"]) * 0.4)
	_skull.rotation = skull_rest + Vector3(pitch * 0.65 + float(f["nod"]), yaw * 0.65, float(f["head_roll"]) * 0.6)
	var jaw_open: float = f["jaw"]
	_jaw.rotation.x = NpcFace.JAW_OPEN * jaw_open
	if _skull_mesh:
		_skull_mesh.set_blend_shape_value(0, jaw_open)
	var eye := Vector2(_eye_yaw, _eye_pitch) + _saccade + (f["eyes"] as Vector2)
	eye.x = clampf(eye.x, -EYE_YAW_MAX, EYE_YAW_MAX)
	eye.y = clampf(eye.y, -EYE_PITCH_MAX - 0.1, EYE_PITCH_MAX)
	for i in 2:
		_eyes[i].rotation = Vector3(eye.y, eye.x, 0.0)
	_lid_follow = eye.y


## Blinks now and then (sometimes twice), squints in a wince, and keeps the
## upper lids following the eyes up and down.
func _blink(delta: float) -> void:
	var amount := 0.0
	if _blink_t >= 0.0:
		_blink_t += delta
		amount = smoothstep(0.0, 0.06, _blink_t) * smoothstep(0.2, 0.08, _blink_t)
		if _blink_t > 0.2:
			_blink_t = -1.0
			var gap: float = _l["blink"]
			_blink_in = _rng.randf_range(gap * 0.4, gap * 1.4)
			if _rng.randf() < 0.15:
				_blink_in = 0.25
	else:
		_blink_in -= delta
		if _blink_in <= 0.0:
			_blink_t = 0.0
	var squint := NpcPoses.squint(_l, _fidget_weight())
	for lid in _lids:
		lid.rotation.x = minf(_lid_follow * 0.55, 0.12) - _lid_close * maxf(amount, squint)
