class_name AnimalBody
extends Node3D
## An animal's model: a hierarchy of Node3D joints (body, neck, head, jaw,
## ears, tail, four legs with upper and lower segments; wings for birds; a
## neck chain for the snake) built from a template by AnimalModels, and
## animated procedurally every frame:
##
## - Gaits follow `speed`: walk, trot and gallop blend by speed relative to
##   leg length, each with its own leg phase offsets; feet are placed by a
##   two-bone IK so they plant on the ground and lift in the swing.
## - `pose` layers a posture on top: graze, feed, rear (stand up), sniff,
##   huff, swipe, crouch, pounce, sit, howl, lie, scratch, stomp, lowered,
##   bugle, hiss, flee, alert; birds fly, glide, ground, peck; the snake
##   coiled, alert, rattle, strike.
## - Idle breathing, and a head that turns toward `look_point` while `looking`.

## Ground speed in m/s; the gait follows it.
var speed: float = 0.0
## Posture layered over the gait. Setting it restarts `pose_time`.
var pose: StringName = &"stand":
	set(value):
		if value != pose:
			pose = value
			pose_time = 0.0
## Seconds since the pose was set; timed poses (swipe, pounce) use it.
var pose_time: float = 0.0
## The head turns toward this global point while `looking` is true.
var look_point: Vector3 = Vector3.ZERO
var looking: bool = false
## &"" picks the gait from speed; &"bound" moves all four legs together
## (a mule deer's stotting).
var gait_style: StringName = &""
## Breaths per second times TAU; stressed animals breathe faster.
var breath_rate: float = 1.6
## Model numbers from the template: rig, leg_len, trots, length, height...
var params: Dictionary = {}
## Joint nodes by name (StringName).
var joints: Dictionary = {}
var legs: Array[Dictionary] = []

var _rest: Dictionary = {}
var _torso: MeshInstance3D
var _time: float = 0.0
var _cycle: float = 0.0
var _speed: float = 0.0
var _cur: Dictionary = {}
var _free_targets: Dictionary = {}
var _hip_pivot := Vector3.ZERO
var _span: float = 1.0
var _rng := RandomNumberGenerator.new()


## Builds the joint nodes and mesh instances from a template made by
## AnimalRigBuilder.finish(). Meshes are shared between animals of a model.
static func from_template(template: Dictionary) -> AnimalBody:
	var b := AnimalBody.new()
	b.name = "Body"
	b.params = template["params"]
	var meshes: Dictionary = template["meshes"]
	var view_range: float = b.params.get("view_range", 450.0)
	for j: Dictionary in template["joints"]:
		var joint_name: StringName = j["name"]
		var parent_name: StringName = j["parent"]
		var node := Node3D.new()
		node.name = String(joint_name)
		node.position = j["pos"]
		var parent: Node3D = b if parent_name == &"" else b.joints[parent_name]
		parent.add_child(node)
		b.joints[joint_name] = node
		b._rest[joint_name] = j["pos"]
		if meshes.has(joint_name):
			var mi := MeshInstance3D.new()
			mi.name = "Mesh"
			mi.mesh = meshes[joint_name]
			mi.visibility_range_end = view_range
			mi.visibility_range_end_margin = 10.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			node.add_child(mi)
			if joint_name == &"body":
				b._torso = mi
	var hind_y := 0.0
	var hind_z := 0.0
	var front_z := 0.0
	for leg: Dictionary in template["legs"]:
		var l := leg.duplicate()
		l["upper_node"] = b.joints[leg["name"]]
		l["lower_node"] = b.joints[leg["low"]]
		b.legs.append(l)
		var hb: Vector3 = leg["hip_body"]
		if leg["front"]:
			front_z += hb.z * 0.5
		else:
			hind_y += hb.y * 0.5
			hind_z += hb.z * 0.5
	b._hip_pivot = Vector3(0.0, hind_y, hind_z)
	b._span = maxf(absf(hind_z - front_z), 0.1)
	b._rng.randomize()
	b._time = b._rng.randf() * 10.0
	return b


func _process(delta: float) -> void:
	animate(delta)


## Advances the animation by `delta` seconds (called every frame; tests and
## preview tools may call it directly).
func animate(delta: float) -> void:
	_time += delta
	pose_time += delta
	_speed = lerpf(_speed, speed, 1.0 - exp(-8.0 * delta))
	match params.get("rig", &"quadruped"):
		&"bird":
			_animate_bird(delta)
		&"snake":
			_animate_snake(delta)
		_:
			_animate_quadruped(delta)


## Height of the head above the ground at rest, in meters.
func head_height() -> float:
	var head_pos: Vector3 = params.get("head_pos", Vector3(0.0, 1.0, 0.0))
	return head_pos.y


# --- Quadrupeds -------------------------------------------------------------------

func _animate_quadruped(delta: float) -> void:
	var leg_len: float = params.get("leg_len", 0.8)
	var trots: bool = params.get("trots", true)
	var walk_max := leg_len * 1.7
	var gallop_from := leg_len * (5.0 if trots else 3.0)
	var g_trot := smoothstep(walk_max * 0.85, walk_max * 1.5, _speed) if trots else 0.0
	var g_gallop := smoothstep(gallop_from * 0.7, gallop_from, _speed)
	var bound := gait_style == &"bound"
	var stride := leg_len * lerpf(lerpf(1.25, 2.0, g_trot), 3.8, g_gallop)
	var duty := lerpf(lerpf(0.64, 0.5, g_trot), 0.36, g_gallop)
	var lift := leg_len * lerpf(lerpf(0.16, 0.24, g_trot), 0.34, g_gallop)
	if bound:
		stride = leg_len * 3.2
		duty = 0.3
		lift = leg_len * 0.45
	var move_w := smoothstep(0.03, 0.4, _speed)
	_cycle = fposmod(_cycle + _speed / maxf(stride, 0.05) * delta, 1.0)

	var tgt: Dictionary = {}
	var fx: Dictionary = {}
	var free: Dictionary = {}
	_pose_channels(tgt, fx)
	for key: String in ["body_pitch", "body_drop", "hip_pivot", "neck_pitch", "neck_yaw", "head_pitch",
			"head_yaw", "jaw", "ears_back", "tail_lift", "tail_curl", "hackles", "look_yaw", "look_pitch",
			"free_fl", "free_fr", "free_bl", "free_br"]:
		var rate := 14.0 if key.begins_with("free_") or key == "jaw" else 5.0
		_cur[key] = lerpf(float(_cur.get(key, 0.0)), float(tgt.get(key, 0.0)), 1.0 - exp(-rate * delta))
	_update_look(tgt)

	# Body: bob, gait pitch, pose pitch about a pivot between center and hips.
	var body: Node3D = joints[&"body"]
	var bob := 0.0
	var gait_pitch := 0.0
	if bound:
		bob = maxf(sin(TAU * _cycle), 0.0) * leg_len * 0.35 * move_w
	else:
		bob = cos(TAU * 2.0 * _cycle) * leg_len * lerpf(0.02, 0.035, g_trot) * move_w * (1.0 - g_gallop)
		bob += sin(TAU * _cycle) * leg_len * 0.06 * g_gallop * move_w
		gait_pitch = sin(TAU * (_cycle - 0.2)) * 0.07 * g_gallop * move_w
	var pitch: float = _cur["body_pitch"] + gait_pitch + float(fx.get("body_pitch", 0.0))
	var body_basis := Basis.from_euler(Vector3(pitch, 0.0, 0.0))
	var pivot := _hip_pivot * float(_cur["hip_pivot"])
	var rest_body: Vector3 = _rest[&"body"]
	body.basis = body_basis
	body.position = rest_body + Vector3(0.0, bob - float(_cur["body_drop"]), 0.0) + (pivot - body_basis * pivot)
	if _torso:
		var breath := sin(_time * breath_rate)
		_torso.scale = Vector3(1.0 + breath * 0.012, 1.0 + breath * 0.018, 1.0)

	var nod := sin(TAU * 2.0 * _cycle) * 0.05 * move_w * float(params.get("nod", 0.5)) * (1.0 - g_gallop)
	var look_yaw: float = _cur["look_yaw"]
	var look_pitch: float = _cur["look_pitch"]
	if joints.has(&"neck"):
		var neck: Node3D = joints[&"neck"]
		neck.rotation = Vector3(float(_cur["neck_pitch"]) + nod + float(fx.get("neck_pitch", 0.0)),
			float(_cur["neck_yaw"]) + float(fx.get("neck_yaw", 0.0)) + look_yaw * 0.4, 0.0)
	if joints.has(&"head"):
		var head: Node3D = joints[&"head"]
		head.rotation = Vector3(float(_cur["head_pitch"]) + float(fx.get("head_pitch", 0.0)) + look_pitch,
			float(_cur["head_yaw"]) + float(fx.get("head_yaw", 0.0)) + look_yaw * 0.6, 0.0)
	if joints.has(&"jaw"):
		var jaw: Node3D = joints[&"jaw"]
		jaw.rotation.x = -(float(_cur["jaw"]) + float(fx.get("jaw", 0.0))) * 0.7
	var ears: float = _cur["ears_back"]
	if joints.has(&"ear_l"):
		var ear_l: Node3D = joints[&"ear_l"]
		var ear_r: Node3D = joints[&"ear_r"]
		var flick := 0.15 * maxf(sin(_time * 0.7) - 0.9, 0.0) * 10.0
		ear_l.rotation = Vector3(ears * 0.9 + flick * 0.3, 0.0, ears * 0.5)
		ear_r.rotation = Vector3(ears * 0.9, 0.0, -ears * 0.5)
	if joints.has(&"tail"):
		var tail: Node3D = joints[&"tail"]
		var sway := sin(TAU * _cycle) * 0.18 * move_w + sin(_time * 0.9) * 0.06
		tail.rotation = Vector3(-float(_cur["tail_lift"]) + float(fx.get("tail_lift", 0.0)),
			sway + float(fx.get("tail_wag", 0.0)), 0.0)
		if joints.has(&"tail2"):
			var tail2: Node3D = joints[&"tail2"]
			tail2.rotation = Vector3(-float(_cur["tail_curl"]) - 0.25 + float(fx.get("tail_twitch", 0.0)),
				sway * 0.8 + float(fx.get("tail_twitch", 0.0)) * 0.6, 0.0)
	if joints.has(&"hackles"):
		var hackles: Node3D = joints[&"hackles"]
		hackles.scale = Vector3(1.0, 1.0 + float(_cur["hackles"]) * 1.3, 1.0)

	# Legs: gait foot targets on the ground, blended toward pose targets.
	_pose_free_targets(body.transform, free)
	var inv := body.transform.affine_inverse()
	for leg in legs:
		var key: String = String(leg["name"]).trim_prefix("leg_")
		var hip: Vector3 = leg["hip"]
		var foot_h: float = leg["foot_h"]
		var phase := fposmod(_cycle + _leg_offset(key, g_trot, g_gallop, bound), 1.0)
		var stance := stride * duty * move_w
		var z := 0.0
		var y := 0.0
		if phase < duty:
			z = lerpf(-0.5, 0.5, phase / duty) * stance
		else:
			var q := (phase - duty) / (1.0 - duty)
			z = lerpf(0.5, -0.5, q * q * (3.0 - 2.0 * q)) * stance
			y = sin(PI * q) * lift * move_w
		var target := Vector3(hip.x, foot_h + y, hip.z + z)
		if free.has(key):
			_free_targets[key] = free[key]
		var w: float = _cur.get("free_" + key, 0.0)
		if w > 0.001 and _free_targets.has(key):
			target = target.lerp(_free_targets[key], w)
		_solve_leg(leg, inv * target - (leg["hip_body"] as Vector3))


func _leg_offset(key: String, g_trot: float, g_gallop: float, bound: bool) -> float:
	if bound:
		return 0.0 if key.begins_with("b") else 0.08
	# Walk (lateral sequence), trot (diagonal pairs), gallop (rotary).
	var walk: float
	var trot: float
	var gallop: float
	match key:
		"bl":
			walk = 0.0; trot = 0.0; gallop = 0.0
		"fl":
			walk = 0.25; trot = 0.5; gallop = 0.55
		"br":
			walk = 0.5; trot = 0.5; gallop = 0.1
		_:
			walk = 0.75; trot = 1.0; gallop = 0.65
	return lerpf(lerpf(walk, trot, g_trot), gallop, g_gallop)


## Two-bone IK in the leg's y-z plane: `rel` is the foot target relative to
## the hip, in the body's space.
func _solve_leg(leg: Dictionary, rel: Vector3) -> void:
	var u: float = leg["upper"]
	var l: float = leg["lower"]
	var bend: float = leg["bend"]
	var d := clampf(Vector2(rel.y, rel.z).length(), absf(u - l) + 0.02, u + l - 0.002)
	var theta := atan2(-rel.z, -rel.y)
	var a := acos(clampf((u * u + d * d - l * l) / (2.0 * u * d), -1.0, 1.0))
	var c := acos(clampf((u * u + l * l - d * d) / (2.0 * u * l), -1.0, 1.0))
	var upper_node: Node3D = leg["upper_node"]
	var lower_node: Node3D = leg["lower_node"]
	upper_node.rotation.x = theta + a * bend
	lower_node.rotation.x = -(PI - c) * bend


func _update_look(tgt: Dictionary) -> void:
	if not looking or not is_inside_tree():
		return
	var local := to_local(look_point)
	var from: Vector3 = params.get("head_pos", Vector3(0.0, 1.0, -1.0))
	var d := local - from
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length())
	tgt["look_yaw"] = clampf(yaw, -1.2, 1.2)
	tgt["look_pitch"] = clampf(pitch, -0.5, 0.5)
	_cur["look_yaw"] = lerpf(float(_cur.get("look_yaw", 0.0)), float(tgt["look_yaw"]), 0.08)
	_cur["look_pitch"] = lerpf(float(_cur.get("look_pitch", 0.0)), float(tgt["look_pitch"]), 0.08)


## Posture targets (smoothed) and quick oscillations (applied directly).
func _pose_channels(tgt: Dictionary, fx: Dictionary) -> void:
	var t := pose_time
	var h: float = (_rest[&"body"] as Vector3).y
	var sniff := 0.09 * sin(_time * 11.0) * (1.0 if fmod(_time, 2.6) < 1.1 else 0.0)
	match pose:
		&"alert":
			tgt["neck_pitch"] = 0.3
			tgt["head_pitch"] = -0.05
			tgt["tail_lift"] = 0.15
		&"graze":
			tgt["neck_pitch"] = params.get("graze_neck", -1.0)
			tgt["head_pitch"] = params.get("graze_head", -0.45)
			fx["jaw"] = 0.14 * maxf(sin(_time * 8.0), 0.0)
			fx["neck_yaw"] = sin(_time * 0.55) * 0.12
		&"feed":
			tgt["neck_pitch"] = -0.62
			tgt["head_pitch"] = -0.45
			tgt["free_fl"] = 1.0
			fx["jaw"] = 0.3 * maxf(sin(_time * 5.5), 0.0)
			fx["neck_pitch"] = sin(_time * 1.4) * 0.09
			fx["neck_yaw"] = sin(_time * 0.7) * 0.15
		&"sniff":
			tgt["neck_pitch"] = 0.22
			tgt["ears_back"] = -0.2
			fx["head_pitch"] = sniff
			fx["head_yaw"] = sin(_time * 0.9) * 0.4
		&"rear":
			tgt["hip_pivot"] = 1.0
			tgt["body_pitch"] = params.get("rear_pitch", 1.15)
			tgt["neck_pitch"] = -float(params.get("rear_pitch", 1.15)) * 0.75
			tgt["head_pitch"] = -0.1
			tgt["free_fl"] = 1.0
			tgt["free_fr"] = 1.0
			fx["head_yaw"] = sin(_time * 1.2) * 0.45
			fx["head_pitch"] = sniff
		&"huff":
			tgt["neck_pitch"] = -0.35
			tgt["head_pitch"] = 0.15
			tgt["ears_back"] = 1.0
			fx["jaw"] = 0.45 if fmod(t, 1.7) < 0.12 else 0.0
			var s := fmod(t, 3.4)
			tgt["free_fr"] = 1.0 if s > 1.6 and s < 2.6 else 0.0
			fx["body_pitch"] = 0.06 * sin(clampf((s - 1.6) / 1.0, 0.0, 1.0) * PI)
		&"charge":
			tgt["neck_pitch"] = -0.3
			tgt["head_pitch"] = 0.22
			tgt["ears_back"] = 1.0
			tgt["tail_lift"] = 0.25
			tgt["hackles"] = 1.0
		&"swipe":
			tgt["hip_pivot"] = 1.0
			tgt["body_pitch"] = 0.5
			tgt["neck_pitch"] = -0.4
			tgt["ears_back"] = 1.0
			tgt["free_fr"] = 1.0
			fx["jaw"] = 0.55
		&"crouch":
			tgt["body_drop"] = h * 0.3
			tgt["neck_pitch"] = -0.3
			tgt["head_pitch"] = 0.28
			tgt["tail_lift"] = -0.2
			tgt["tail_curl"] = -0.3
			tgt["ears_back"] = 0.25
			fx["tail_twitch"] = sin(_time * 5.0) * 0.35 * (1.0 if fmod(_time, 3.0) < 1.4 else 0.2)
		&"pounce":
			tgt["body_pitch"] = 0.32 if t < 0.35 else -0.15
			tgt["ears_back"] = 1.0
			tgt["neck_pitch"] = -0.1
			tgt["free_fl"] = 1.0
			tgt["free_fr"] = 1.0
			tgt["free_bl"] = 1.0 if t > 0.2 else 0.0
			tgt["free_br"] = 1.0 if t > 0.2 else 0.0
			tgt["tail_lift"] = 0.3
			fx["jaw"] = 0.6
		&"sit", &"howl":
			var drop := h * 0.45
			tgt["hip_pivot"] = 1.0
			tgt["body_drop"] = drop
			tgt["body_pitch"] = asin(clampf(drop / _span, 0.0, 0.9))
			tgt["free_bl"] = 1.0
			tgt["free_br"] = 1.0
			tgt["tail_lift"] = -0.4
			if pose == &"howl":
				tgt["neck_pitch"] = 0.85
				tgt["head_pitch"] = 0.6
				tgt["ears_back"] = 0.5
				fx["jaw"] = 0.32 + 0.07 * sin(_time * 3.0)
		&"lie":
			tgt["body_drop"] = params.get("lie_drop", h * 0.6)
			tgt["neck_pitch"] = -0.3
			tgt["head_pitch"] = 0.15
			tgt["tail_lift"] = -0.3
			for key: String in ["free_fl", "free_fr", "free_bl", "free_br"]:
				tgt[key] = 1.0
		&"scratch":
			tgt["hip_pivot"] = 1.0
			tgt["body_pitch"] = params.get("rear_pitch", 1.15) * 0.85
			tgt["neck_pitch"] = -0.6
			tgt["head_pitch"] = -0.2
			tgt["ears_back"] = 0.4
			tgt["free_fl"] = 1.0
			tgt["free_fr"] = 1.0
			fx["jaw"] = 0.25 if fmod(t, 2.2) < 0.3 else 0.0
		&"stomp", &"lowered":
			tgt["ears_back"] = 1.0
			tgt["hackles"] = 1.0
			if pose == &"lowered":
				tgt["neck_pitch"] = -0.6
				tgt["head_pitch"] = -0.5
				fx["neck_yaw"] = sin(t * 2.6) * 0.32
			else:
				tgt["neck_pitch"] = -0.18
				tgt["head_pitch"] = 0.12
			fx["jaw"] = 0.16 if fmod(t, 2.1) < 0.25 else 0.0
			var s := fmod(t, 1.8)
			tgt["free_fr"] = 1.0 if s < 0.6 else 0.0
		&"bugle":
			tgt["neck_pitch"] = 0.5
			tgt["head_pitch"] = 0.8
			fx["jaw"] = 0.4
		&"hiss":
			tgt["body_drop"] = h * 0.18
			tgt["neck_pitch"] = -0.1
			tgt["head_pitch"] = 0.3
			tgt["ears_back"] = 1.0
			tgt["hackles"] = 1.0
			tgt["tail_lift"] = 0.6
			fx["jaw"] = 0.5 + 0.12 * sin(_time * 13.0)
		&"flee":
			tgt["tail_lift"] = params.get("flee_tail", 0.3)
			tgt["ears_back"] = 0.6
			tgt["neck_pitch"] = 0.05


## Where lifted feet go in the current pose, in root space.
func _pose_free_targets(bt: Transform3D, free: Dictionary) -> void:
	var t := pose_time
	var leg_len: float = params.get("leg_len", 0.8)
	var h: float = (_rest[&"body"] as Vector3).y
	for leg in legs:
		var key: String = String(leg["name"]).trim_prefix("leg_")
		var hip: Vector3 = leg["hip"]
		var hb: Vector3 = leg["hip_body"]
		var side: float = leg["side"]
		var front: bool = leg["front"]
		var foot_h: float = leg["foot_h"]
		match pose:
			&"feed":
				if key == "fl":
					free[key] = Vector3(hip.x, foot_h + 0.02, hip.z - leg_len * 0.45)
			&"rear":
				if front:
					free[key] = bt * (hb + Vector3(side * 0.04, -leg_len * 0.62, -leg_len * 0.35))
			&"huff", &"stomp", &"lowered":
				if key == "fr":
					var period := 3.4 if pose == &"huff" else 1.8
					var start := 1.6 if pose == &"huff" else 0.0
					var s := clampf((fmod(t, period) - start) / 0.9, 0.0, 1.0)
					var up := sin(minf(s * 1.6, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.62, 0.8, s))
					free[key] = Vector3(hip.x, foot_h + up * leg_len * 0.55, hip.z - leg_len * (0.15 + 0.25 * up))
			&"swipe":
				if key == "fr":
					var a := clampf(t / 0.55, 0.0, 1.0)
					var from := bt * (hb + Vector3(0.35, leg_len * 0.15, -leg_len * 0.1))
					var to := bt * (hb + Vector3(-0.25, -leg_len * 0.75, -leg_len * 0.9))
					free[key] = from.lerp(to, a * a * (3.0 - 2.0 * a))
			&"pounce":
				if front:
					free[key] = bt * (hb + Vector3(0.0, -leg_len * 0.3, -leg_len * 0.95))
				else:
					free[key] = bt * (hb + Vector3(0.0, -leg_len * 0.55, leg_len * 0.7))
			&"sit", &"howl":
				if not front:
					free[key] = Vector3(hip.x * 1.25, foot_h, hip.z - leg_len * 0.42)
			&"lie":
				if front:
					free[key] = Vector3(hip.x * 0.9, foot_h, hip.z - leg_len * 0.85)
				else:
					free[key] = Vector3(hip.x * 1.7, foot_h, hip.z - leg_len * 0.55)
			&"scratch":
				if front:
					var phase := t * 4.5 + (0.0 if side < 0.0 else PI)
					free[key] = Vector3(hip.x * 0.8, h * 1.35 + sin(phase) * leg_len * 0.3,
						hip.z - leg_len * 1.05 - maxf(cos(phase), 0.0) * 0.06)


# --- Birds ------------------------------------------------------------------------

func _animate_bird(delta: float) -> void:
	var t := _time
	var open := 0.0 if pose == &"ground" or pose == &"peck" or pose == &"hop" else 1.0
	_cur["open"] = lerpf(float(_cur.get("open", 1.0)), open, 1.0 - exp(-7.0 * delta))
	var o: float = _cur["open"]
	var flap := 0.0
	var rate: float = params.get("flap_rate", 4.0)
	match pose:
		&"fly":
			flap = sin(t * TAU * rate) * 0.85
		&"glide":
			flap = 0.14 + 0.05 * sin(t * 1.7)
		&"hop":
			flap = sin(t * TAU * rate * 1.5) * 0.35
	var fold := (1.0 - o) * 1.4
	for side: float in [-1.0, 1.0]:
		var inner_name := &"wing_l" if side < 0.0 else &"wing_r"
		var outer_name := &"wing_l2" if side < 0.0 else &"wing_r2"
		if not joints.has(inner_name):
			continue
		# Right wing reaches +x, left -x: folding turns each back along the
		# body, flapping raises the tip.
		var inner: Node3D = joints[inner_name]
		inner.rotation = Vector3(0.0, -fold * side, (flap * o - 0.1 * (1.0 - o)) * side)
		if joints.has(outer_name):
			var outer: Node3D = joints[outer_name]
			var lag := sin((t - 0.05) * TAU * rate) * 0.45 if pose == &"fly" else 0.05
			outer.rotation = Vector3(0.0, -(1.0 - o) * 0.6 * side, lag * o * side)
	var body: Node3D = joints[&"body"]
	var rest_body: Vector3 = _rest[&"body"]
	body.position = rest_body + Vector3(0.0, -flap * 0.03 * o, 0.0)
	body.rotation.x = 0.1 * o if pose != &"peck" else -0.25
	if joints.has(&"head"):
		var head: Node3D = joints[&"head"]
		var peck := 0.0
		if pose == &"peck":
			peck = -0.9 * maxf(sin(t * 7.0), 0.0) if fmod(t, 2.0) < 1.2 else 0.0
		head.rotation = Vector3(peck + sin(t * 0.8) * 0.1, sin(t * 0.6) * 0.5 * (1.0 - o * 0.7), 0.0)
	if joints.has(&"tail"):
		var tail: Node3D = joints[&"tail"]
		tail.rotation.x = -0.15 * o + 0.1 * sin(t * 1.3)
	for leg_name: StringName in [&"leg_l", &"leg_r"]:
		if joints.has(leg_name):
			var leg_node: Node3D = joints[leg_name]
			leg_node.rotation.x = -1.2 * o


# --- Snake ------------------------------------------------------------------------

func _animate_snake(delta: float) -> void:
	var t := _time
	var rise_target := 0.0
	var strike_target := 0.0
	var rattle := 0.0
	match pose:
		&"alert":
			rise_target = 0.65
		&"rattle":
			rise_target = 1.0
			rattle = 1.0
		&"strike":
			rise_target = 1.0
			rattle = 1.0
			strike_target = 1.0 if pose_time < 0.28 else 0.0
	_cur["rise"] = lerpf(float(_cur.get("rise", 0.0)), rise_target, 1.0 - exp(-4.0 * delta))
	_cur["strike"] = lerpf(float(_cur.get("strike", 0.0)), strike_target, 1.0 - exp(-30.0 * delta))
	var r: float = _cur["rise"]
	var e: float = _cur["strike"]
	var n1: Node3D = joints[&"neck"]
	var n2: Node3D = joints[&"neck2"]
	var head: Node3D = joints[&"head"]
	var look_yaw := 0.0
	if looking and is_inside_tree():
		var local := to_local(look_point)
		look_yaw = clampf(atan2(-local.x, -local.z), -1.5, 1.5)
	_cur["yaw"] = lerpf(float(_cur.get("yaw", 0.0)), look_yaw, 1.0 - exp(-3.0 * delta))
	var rest_n1: Vector3 = _rest[&"neck"]
	n1.position = rest_n1 + Vector3(0.0, 0.03 * e, -0.38 * e)
	n1.rotation = Vector3(lerpf(lerpf(-0.12, 1.05, r), 0.25, e), float(_cur["yaw"]) * 0.6 + sin(t * 0.7) * 0.15 * (1.0 - r), 0.0)
	n2.rotation = Vector3(lerpf(lerpf(0.1, -1.55, r), -0.2, e), float(_cur["yaw"]) * 0.4, 0.0)
	head.rotation = Vector3(lerpf(lerpf(0.02, 0.45, r), 0.0, e) + sin(t * 3.0) * 0.03, 0.0, 0.0)
	if joints.has(&"jaw"):
		var jaw: Node3D = joints[&"jaw"]
		jaw.rotation.x = -0.9 * e
	if joints.has(&"tail"):
		var tail: Node3D = joints[&"tail"]
		tail.rotation = Vector3(-0.9 * rattle, (_rng.randf() - 0.5) * 0.5 * rattle, 0.0)
	if _torso:
		var breath := sin(t * 1.1)
		_torso.scale = Vector3(1.0 + breath * 0.01, 1.0 + breath * 0.02, 1.0 + breath * 0.01)
