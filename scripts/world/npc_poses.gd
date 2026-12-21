class_name NpcPoses
extends RefCounted
## How people stand and move (see NpcFigure): each look's resting pose, and
## every frame's breathing, weight shift, talking gesture and idle fidget.
##
## Arms are placed by where the wrist goes (two-bone IK in NpcFigure): an arm
## pose is a wrist target, the direction the elbow points (the pole), the
## forearm's twist (positive turns the palm up on either side) and the
## hand's bend (x toward the thumb, z curls toward the palm). Targets are
## bind-pose Body-space points of a 1.78 m man, scaled to the look and held
## relative to the torso, the hips or the ground.
##
## Angles are in radians. "Side" is -1 for the left (-X) and +1 for the
## right (+X) of a figure facing -Z.

enum Anchor { TORSO, HIPS, BODY }


## Finger curl for a look's hand on `side` (0 relaxed, 1 a tight grip).
static func grip(l: Dictionary, side: float) -> float:
	if side < 0.0 and NpcLooks.has(l, "shotgun"):
		return 0.7
	match str(l["pose"]):
		"stick":
			return 1.0 if side > 0.0 else 0.25
		"pack_straps":
			return 0.9
		"clasped":
			return 0.5
		"thumbs_belt":
			return 0.45
		"hands_pockets":
			return 0.7
		"hips":
			return 0.75
		"seated":
			return 0.15 if side > 0.0 else 0.45
	return 0.12


## An arm pose for `side`: wrist target, anchor, elbow pole, forearm twist
## and hand bend, mirrored for the left. `l` and `sk` scale it to the look.
static func arm_pose(pose: String, side: float, l: Dictionary, sk: Dictionary) -> Dictionary:
	var s := side
	var belly: float = l["belly"]
	var g: float = sk["g"]
	var at := Vector3(0.2, 0.89, -0.035)
	var anchor := Anchor.TORSO
	var pole := Vector3(0.3, 0.0, 1.0)
	var twist := 0.0
	var hand := Vector3(0.0, 0.0, 0.12)
	match pose:
		"thumbs_belt":
			at = Vector3(0.15 * g, 1.075, -0.11 * g - belly)
			anchor = Anchor.HIPS
			pole = Vector3(1.0, -0.1, 0.75)
			twist = -0.55
			hand = Vector3(0.15, 0.0, 0.55)
		"hands_pockets":
			at = Vector3(0.15 * g, 1.0, -0.06 * g - belly * 0.8)
			anchor = Anchor.HIPS
			pole = Vector3(0.75, 0.0, 1.0)
			twist = -0.2
			hand = Vector3(0.0, 0.0, 0.3)
		"clasped":
			at = Vector3(0.022 if side > 0.0 else -0.03, 0.915 if side > 0.0 else 0.9, -0.14 * g - belly)
			anchor = Anchor.HIPS
			pole = Vector3(0.9, -0.3, 0.7)
			twist = -0.9
			hand = Vector3(0.2, 0.0, 0.55 if side > 0.0 else 0.3)
		"pack_straps":
			at = Vector3(0.125, 1.25, -0.15 * g - belly * 0.4)
			pole = Vector3(0.5, -1.0, 0.1)
			twist = 0.0
			hand = Vector3(0.75, 0.0, 0.2)
		"hips":
			at = Vector3(0.2 * g, 1.035, -0.015)
			anchor = Anchor.HIPS
			pole = Vector3(1.0, 0.15, 0.35)
			twist = -0.3
			hand = Vector3(0.0, 0.0, 0.7)
		"stick":
			if side > 0.0:
				at = Vector3(0.215, 0.86, -0.2)
				pole = Vector3(0.4, -0.2, 1.0)
				twist = 0.0
				hand = Vector3(-0.35, 0.0, 0.1)
			else:
				at = Vector3(0.17, 0.92, -0.08)
				pole = Vector3(0.4, 0.0, 1.0)
				hand = Vector3(0.0, 0.0, 0.25)
		"gun_cradle":
			# The forearm folded up across the body with a broken-open
			# shotgun lying in the crook of the elbow (cradled_gun).
			at = Vector3(-0.09, 1.17, -0.17 * g - belly)
			pole = Vector3(0.8, -1.0, 0.45)
			twist = -0.25
			hand = Vector3(0.1, 0.0, 0.4)
		"crossed":
			var top := side > 0.0
			at = Vector3(-0.1 if top else -0.115, 1.205 if top else 1.19, -0.155 * g - belly * 0.6 - (0.012 if top else 0.0))
			pole = Vector3(0.7, -0.9, 0.25)
			twist = -0.6
			hand = Vector3(0.0, 0.0, 0.45)
		"gesture":
			at = Vector3(0.18, 1.1, -0.27 - belly * 0.5)
			pole = Vector3(0.6, -1.0, 0.6)
			twist = 1.1
			hand = Vector3(0.0, 0.0, -0.15)
		"radio":
			at = Vector3(0.075, 1.36, -0.17 * g)
			pole = Vector3(0.5, -1.0, 0.2)
			twist = 0.2
			hand = Vector3(0.3, 0.0, 0.6)
		"watch":
			at = Vector3(0.04, 1.2, -0.3)
			pole = Vector3(0.4, -1.0, 0.3)
			twist = -1.25
			hand = Vector3(0.0, 0.0, 0.1)
		"seated_cradle":
			at = Vector3(-0.02, 1.12, -0.2 * g)
			pole = Vector3(0.6, -1.0, 0.3)
			twist = -0.3
			hand = Vector3(0.0, 0.0, 0.3)
		"seated_prop":
			at = Vector3(0.3, 0.06, 0.16)
			anchor = Anchor.BODY
			pole = Vector3(0.3, 0.0, 1.0)
			twist = -0.2
			hand = Vector3(0.0, 0.0, -1.2)
	var k: float = sk["s"]
	return {"at": Vector3(at.x * s, at.y, at.z) * k, "anchor": anchor, "pole": Vector3(pole.x * s, pole.y, pole.z),
		"twist": twist, "hand": Vector3(hand.x, 0.0, hand.z)}


## Blends two arm poses (anchors must match; the figure resolves them first).
static func blend_arm(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	return {"at": (a["at"] as Vector3).lerp(b["at"], w), "pole": (a["pole"] as Vector3).lerp(b["pole"], w),
		"twist": lerpf(a["twist"], b["twist"], w), "hand": (a["hand"] as Vector3).lerp(b["hand"], w)}


## The look's resting pose.
static func rest(l: Dictionary, sk: Dictionary) -> Dictionary:
	var pose := str(l["pose"])
	var p := {
		"hips_pos": Vector3.ZERO, "hips_rot": Vector3(0.0, 0.0, 0.0), "torso": Vector3(float(l["lean"]), 0.0, 0.0),
		"neck": Vector3(-float(l["head_fwd"]) * 3.0, 0.0, 0.0), "skull": Vector3(float(l["head_fwd"]) * 3.0 + float(l["hunch"]) * 2.5, 0.0, 0.0),
		"eyes": Vector2(0.0, -0.3 * float(l["eyes_down"])), "gesture_arm": 1,
		"foot_fwd_l": 0.03, "foot_fwd_r": -0.02,
	}
	var arms: Array[Dictionary] = []
	for side: float in [-1.0, 1.0]:
		var name := pose
		if pose == "seated":
			name = "seated_cradle" if side < 0.0 else "seated_prop"
		elif side < 0.0 and NpcLooks.has(l, "shotgun"):
			name = "gun_cradle"
		arms.append(arm_pose(name, side, l, sk))
	p["arms"] = arms
	match str(l["name"]):
		"young_man":
			p["neck"] = Vector3(0.12, 0.0, 0.05)
			p["skull"] = Vector3(-0.08, 0.0, 0.04)
		"hermit":
			p["skull"] = Vector3(0.0, 0.0, -0.06)
		"outfitter":
			p["foot_fwd_l"] = 0.0
			p["foot_fwd_r"] = 0.06
	if pose == "stick":
		p["gesture_arm"] = 0
	if NpcLooks.has(l, "shotgun"):
		# Both hands are full: June talks with her face, not her hands.
		p["gesture_arm"] = -1
	p["fidget_arms"] = _fidget_arms(l, sk)
	p["gesture"] = arm_pose("gesture", -1.0 if p["gesture_arm"] == 0 else 1.0, l, sk)
	if pose == "seated":
		var hip_y: float = sk["hip_y"]
		p["gesture_arm"] = -1
		p["hips_pos"] = Vector3(0.0, 0.125 - hip_y, 0.0)
		p["hips_rot"] = Vector3(0.25, 0.0, 0.0)
		p["torso"] = Vector3(0.32, 0.05, 0.07)
		p["neck"] = Vector3(-0.32, 0.12, 0.16)
		p["skull"] = Vector3(-0.12, 0.08, 0.1)
		p["eyes"] = Vector2(0.0, -0.1)
		p["leg"] = [Vector3(2.08, 0.25, -0.1), Vector3(1.24, -0.15, 0.12)]
		p["knee"] = [Vector3(-1.72, 0.0, 0.0), Vector3(-0.1, 0.0, 0.0)]
		p["ankle"] = [Vector3(-0.56, 0.0, 0.0), Vector3(0.0, -0.35, 0.05)]
	return p


## The arm poses a look's fidget moves into ({} where an arm stays put).
static func _fidget_arms(l: Dictionary, sk: Dictionary) -> Array[Dictionary]:
	match str(l["fidget"]):
		"cross_arms":
			return [arm_pose("crossed", -1.0, l, sk), arm_pose("crossed", 1.0, l, sk)]
		"radio":
			return [arm_pose("radio", -1.0, l, sk), {}]
		"watch", "notebook":
			return [arm_pose("watch", -1.0, l, sk), {}]
	return [{}, {}]


## One frame of motion: the rest pose plus breathing, weight shift, talking
## (`talk` 0..1) and the look's fidget (`fw` 0..1, toward `fside`). Arms come
## back as layers ([pose, weight], first one the rest) for NpcFigure to
## resolve and blend.
static func frame(l: Dictionary, pose: Dictionary, t: float, talk: float, fw: float, fside: float) -> Dictionary:
	var f := {}
	var seated := bool(l["seated"])
	var breath := sin(t * TAU / 4.3)
	var sway := sin(t * TAU / 8.5) * 0.75 + sin(t * TAU / 13.0 + 1.3) * 0.25
	var hips_pos: Vector3 = pose["hips_pos"]
	var hips_rot: Vector3 = pose["hips_rot"]
	var torso: Vector3 = pose["torso"]
	if not seated:
		hips_pos += Vector3(sway * 0.017, -absf(sway) * 0.006, 0.0)
		hips_rot += Vector3(0.0, sway * 0.03, -sway * 0.04)
		torso += Vector3(breath * 0.01, -sway * 0.02, sway * 0.03)
	else:
		torso += Vector3(breath * 0.018, 0.0, 0.0)
	f["hips_pos"] = hips_pos
	f["hips_rot"] = hips_rot
	f["shrug"] = breath * 0.003
	var arm_layers: Array = [[], []]
	var rest_arms: Array = pose["arms"]
	var fidget_arms: Array = pose["fidget_arms"]
	for i in 2:
		var base: Dictionary = (rest_arms[i] as Dictionary).duplicate()
		base["at"] = (base["at"] as Vector3) + Vector3(0.0, 0.0, sin(t * 0.9 + i * 1.7) * 0.004)
		arm_layers[i].append([base, 1.0])
		if fw > 0.0 and not (fidget_arms[i] as Dictionary).is_empty():
			arm_layers[i].append([fidget_arms[i], fw])
	var head_yaw := 0.0
	var head_pitch := 0.0
	var head_roll := sin(t * 0.47) * 0.025
	var eyes: Vector2 = pose["eyes"]
	var kind := str(l["fidget"])
	match kind:
		"cross_arms":
			head_pitch += fw * 0.06
		"radio":
			head_roll -= fw * 0.12
			head_yaw += fw * 0.25
		"watch", "notebook":
			head_pitch -= fw * 0.32
			head_yaw += fw * 0.18
			eyes += Vector2(0.1, -0.2) * fw
		"glance":
			head_yaw += fw * fside * 0.65
			head_pitch -= fw * 0.18
			eyes += Vector2(fside * 0.3, -0.12) * fw
		"twitch":
			head_roll += fw * fside * 0.16
			head_yaw += fw * fside * 0.1
			eyes += Vector2(-fside * 0.2, 0.05) * fw
		"look_around":
			head_yaw += fw * fside * 0.7
			eyes += Vector2(fside * 0.15, 0.0) * fw
		"stick":
			torso += Vector3(fw * 0.05, 0.0, fw * 0.03)
			head_pitch -= fw * 0.1
		"wince":
			torso += Vector3(fw * 0.08, 0.0, 0.0)
			head_roll += fw * 0.1
	# Talking: the jaw works in syllables and a hand moves with the words.
	var jaw := 0.0
	var nod := 0.0
	if talk > 0.0:
		var syllable := sin(t * 12.5) * 0.5 + 0.5
		var phrase := 0.45 + 0.55 * absf(sin(t * 1.9))
		jaw = talk * syllable * phrase
		nod = talk * (sin(t * 5.3) * 0.6 + sin(t * 3.1) * 0.4) * 0.035
		var gi: int = pose["gesture_arm"]
		if gi >= 0:
			var g: Dictionary = (pose["gesture"] as Dictionary).duplicate()
			var wave := sin(t * 2.4) * 0.5 + 0.5
			var side := -1.0 if gi == 0 else 1.0
			g["at"] = (g["at"] as Vector3) + Vector3(side * 0.02 * sin(t * 1.3), wave * 0.05, -wave * 0.02)
			g["hand"] = (g["hand"] as Vector3) + Vector3(0.0, 0.0, -wave * 0.25)
			arm_layers[gi].append([g, talk])
	f["torso"] = torso
	f["arms"] = arm_layers
	f["neck"] = pose["neck"]
	f["skull"] = pose["skull"]
	f["head_yaw"] = head_yaw
	f["head_pitch"] = head_pitch
	f["head_roll"] = head_roll
	f["nod"] = nod
	f["jaw"] = jaw
	f["eyes"] = eyes
	if seated:
		f["leg"] = pose["leg"]
		f["knee"] = pose["knee"]
		f["ankle"] = pose["ankle"]
	return f


## How much the lids squeeze shut for the current fidget.
static func squint(l: Dictionary, fw: float) -> float:
	return fw * 0.65 if str(l["fidget"]) == "wince" else 0.0


## Seconds until the next fidget.
static func fidget_gap(l: Dictionary, rng: RandomNumberGenerator) -> float:
	match str(l["fidget"]):
		"glance": return rng.randf_range(2.0, 4.5)
		"twitch": return rng.randf_range(1.2, 4.0)
		"cross_arms": return rng.randf_range(7.0, 12.0)
		"radio", "watch", "notebook": return rng.randf_range(9.0, 15.0)
		"wince": return rng.randf_range(3.5, 7.0)
	return rng.randf_range(5.0, 9.0)


## How long a fidget lasts.
static func fidget_length(l: Dictionary, rng: RandomNumberGenerator) -> float:
	match str(l["fidget"]):
		"glance": return rng.randf_range(1.0, 1.8)
		"twitch": return rng.randf_range(0.22, 0.32)
		"cross_arms": return rng.randf_range(6.0, 10.0)
		"radio": return 2.6
		"watch", "notebook": return 2.2
		"wince": return 1.1
		"stick": return 2.0
	return rng.randf_range(2.5, 3.5)


## June's gnarled walking stick, from her grip down to the ground, in the
## right hand's space (`hand_xf` is the hand's resting transform in Body
## space).
static func stick(l: Dictionary, sk: Dictionary, hand_xf: Transform3D) -> ArrayMesh:
	var m := NpcMesh.new(601)
	var k := float(sk["s"]) * float(l["hands"])
	var grip := hand_xf * Vector3(-0.012, -0.07 * k, -0.012)
	var ground := Vector3(grip.x + 0.02, 0.0, grip.z - 0.07)
	var inv := hand_xf.affine_inverse()
	var pts := PackedVector3Array()
	var top := grip + Vector3(0.0, 0.11, 0.01)
	for i in 7:
		var f := float(i) / 6.0
		var p := top.lerp(ground, f)
		p += Vector3(sin(f * 9.0) * 0.008, 0.0, cos(f * 7.0) * 0.006) * (1.0 - absf(f - 0.5) * 1.2)
		pts.append(inv * p)
	var wood := Color("5a4430")
	m.tube(NpcMesh.spline(pts, 2), PackedFloat32Array([0.016]), 8, func(p: Vector3, _u: float, _v: float) -> Color:
		var n := NpcMesh.noise3(p * Vector3(90, 20, 90))
		return wood.lerp(Color("2e2218"), smoothstep(0.5, 0.85, n)), true)
	m.ellipsoid(Transform3D(Basis.IDENTITY, inv * top), Vector3(0.022, 0.018, 0.022), wood.darkened(0.1), 4, 8)
	return m.commit()


## Where a cradled shotgun (PropsItems.shotgun_mesh, broken open) lies, in
## Body space, from the left arm's resting elbow joint and wrist: the hinge
## in the crook of the elbow, the stock running up along the forearm under
## the hand, the barrels hanging down and out past the elbow toward the
## ground, never at whoever June is facing.
static func cradled_gun(l: Dictionary, sk: Dictionary, elbow_xf: Transform3D, wrist: Vector3) -> Transform3D:
	var k := float(sk["s"])
	var elbow := elbow_xf.origin
	var along := (wrist - elbow).normalized()
	# The stock rises a little more steeply than the forearm: it rests on the
	# fingers, not the wrist.
	var stock := (along + Vector3(0.0, 0.08, 0.0)).normalized()
	var up := (Vector3.UP - stock * Vector3.UP.dot(stock)).normalized()
	var basis := Basis(up.cross(stock).normalized(), up, stock)
	var lift := (0.045 + 0.02 * float(l["girth"])) * k
	var hinge := elbow + along * 0.03 * k + basis.y * lift
	return Transform3D(basis, hinge)

