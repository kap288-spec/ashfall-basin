class_name NpcBody
extends RefCounted
## The bind skeleton and the lofted body of a person (see NpcFigure): torso,
## hips, arms with elbows, legs with knees, mitten hands with a thumb, and
## boots with soles and laces. The visible surface of a clothed part is the
## outermost garment, so the torso mesh is the shirt and the legs are the
## trousers; NpcClothes adds the layers worn over them (jackets, vests, packs)
## and the small things on them.
##
## Bind pose: standing straight, arms hanging with palms in, facing -Z, feet
## on y = 0. Every part is modeled in that pose in Body space and stored
## relative to its joint, so NpcFigure poses the figure by rotating joints.
## Limb segments end in rounded caps centered on their joints, so elbows and
## knees stay closed at any bend.

const RING := 24
const LIMB_RING := 16


## Bind positions of every joint in Body space, plus the scale factors the
## part builders share.
static func skeleton(l: Dictionary) -> Dictionary:
	var s := float(l["height"]) / 1.78
	var female: bool = l["female"]
	var sh := float(l["shoulders"]) * (0.9 if female else 1.0)
	var hp := float(l["hips"]) * (1.06 if female else 1.0)
	var hd := float(l["head"]) * (0.95 if female else 1.0) * 1.06
	var sk := {"s": s, "sh": sh, "hp": hp, "hd": hd, "g": float(l["girth"]) * (0.9 if female else 1.0),
		"hunch": float(l["hunch"]), "female": female}
	sk["hip_y"] = 0.93 * s
	sk["waist_y"] = 1.06 * s
	sk["neck_y"] = 1.5 * s
	sk["shoulder_y"] = 1.44 * s
	sk["hips"] = Vector3(0, sk["hip_y"], 0)
	sk["torso"] = Vector3(0, sk["waist_y"], 0)
	var neck := Vector3(0, sk["neck_y"], 0.012 + hunch_z(sk, sk["neck_y"]))
	sk["neck"] = neck
	sk["skull"] = neck + Vector3(0, 0.094 * hd, -0.014)
	for side: float in [-1.0, 1.0]:
		var n := "_l" if side < 0.0 else "_r"
		var shoulder := Vector3(side * 0.172 * sh, sk["shoulder_y"], 0.004 + hunch_z(sk, sk["shoulder_y"]) * 0.85)
		sk["shoulder" + n] = shoulder
		sk["elbow" + n] = shoulder + Vector3(0, -0.31 * s, 0)
		sk["wrist" + n] = shoulder + Vector3(0, -0.565 * s, 0)
		var leg := Vector3(side * 0.088 * hp, sk["hip_y"], 0)
		sk["leg" + n] = leg
		sk["knee" + n] = leg + Vector3(0, -0.43 * s, 0)
		sk["ankle" + n] = leg + Vector3(0, -0.845 * s, 0)
	return sk


## How far forward (-Z) the upper back is pushed by a hunch, at height `y`.
static func hunch_z(sk: Dictionary, y: float) -> float:
	var t := smoothstep(float(sk["waist_y"]), float(sk["neck_y"]), y)
	return -float(sk["hunch"]) * pow(t, 1.6)


# --- Torso -------------------------------------------------------------------

## The torso's cross-sections from below the belt to the neck, in Body space.
## `extra` is added all round (garments over the shirt); `untucked` hangs the
## hem down over the belt.
static func torso_keys(l: Dictionary, sk: Dictionary, extra: float = 0.0, untucked: bool = false) -> Array[Dictionary]:
	var s: float = sk["s"]
	var sh: float = sk["sh"]
	var ch := float(l["chest"]) * (0.94 if sk["female"] else 1.0)
	var wa := float(l["waist"]) * (0.88 if sk["female"] else 1.0)
	var belly: float = l["belly"]
	var hunch: float = sk["hunch"]
	var rows := [
		# y, half width, front, back, squareness
		[1.0, 0.152 * wa, 0.094 + belly, 0.086, 2.1],
		[1.06, 0.15 * wa, 0.098 + belly, 0.084, 2.1],
		[1.14, 0.155 * lerpf(wa, ch, 0.4), 0.104 + belly * 0.85, 0.088, 2.15],
		[1.23, 0.163 * ch, 0.108 + belly * 0.35, 0.094 + hunch * 0.2, 2.25],
		[1.31, 0.172 * lerpf(ch, sh, 0.3), 0.113 * ch, 0.1 + hunch * 0.45, 2.35],
		[1.375, 0.182 * sh, 0.104 * ch, 0.104 + hunch * 0.5, 2.6],
		[1.425, 0.183 * sh, 0.088, 0.096 + hunch * 0.35, 2.6],
		[1.46, 0.152 * sh, 0.07, 0.08, 2.4],
		[1.485, 0.105 * sh, 0.058, 0.068, 2.2],
		[1.505, 0.07, 0.05, 0.058, 2.0],
	]
	if untucked:
		var hp: float = sk["hp"]
		rows[0] = [0.975, 0.162 * lerpf(hp, wa, 0.5) + 0.006, 0.098 + belly * 0.7 + 0.006, 0.098, 2.1]
		rows.insert(0, [0.935, 0.168 * hp + 0.008, 0.096 + belly * 0.5 + 0.008, 0.108, 2.1])
	var out: Array[Dictionary] = []
	for r: Array in rows:
		var y := float(r[0]) * s
		var c := Vector3(0, y, hunch_z(sk, y))
		out.append(NpcMesh.key(c, float(r[1]) + extra, float(r[2]) + extra, float(r[3]) + extra, r[4]))
	return out


## Pushes torso points out for a bust or chest and pulls the waist in a
## little at the sides.
static func torso_shape(l: Dictionary, sk: Dictionary) -> Callable:
	var s: float = sk["s"]
	var female: bool = sk["female"]
	var bust := 0.03 if female else 0.008
	var bust_y := 1.29 * s
	return func(p: Vector3, a: float, _u: float) -> Vector3:
		var front := maxf(sin(a), 0.0)
		var dx := absf(p.x) - 0.06
		var bump := bust * exp(-(dx * dx) / 0.0028 - pow(p.y - bust_y, 2.0) / 0.0035) * front
		return p + Vector3(0, 0, -bump)


## The shirt (or bare torso surface) on the Torso joint.
static func torso(l: Dictionary, sk: Dictionary) -> ArrayMesh:
	var m := NpcMesh.new(401, sk["torso"])
	# Under a jacket most of the shirt is hidden: fewer rings.
	var steps := 2 if NpcClothes.sleeved_jacket(l) else 3
	var rows := NpcMesh.loft_keys(torso_keys(l, sk, 0.0, NpcClothes.untucked(l)), steps, NpcClothes.ring_points(l),
		torso_shape(l, sk))
	m.grid(rows, NpcClothes.shirt_color(l, sk), true, str(l["shirt_style"]) == "plaid", true, true)
	NpcClothes.torso_details(m, l, sk)
	return m.commit()


## The hips' cross-sections from the crotch to just above the belt.
static func pelvis_keys(l: Dictionary, sk: Dictionary, extra: float = 0.0) -> Array[Dictionary]:
	var s: float = sk["s"]
	var hp: float = sk["hp"]
	var wa := float(l["waist"]) * (0.88 if sk["female"] else 1.0)
	var belly: float = l["belly"]
	var e := extra
	return [
		NpcMesh.key(Vector3(0, 0.815 * s, 0.004), 0.06 * hp + e, 0.05 + e, 0.06 + e),
		NpcMesh.key(Vector3(0, 0.845 * s, 0.006), 0.14 * hp + e, 0.078 + e, 0.092 + e),
		NpcMesh.key(Vector3(0, 0.9 * s, 0.008), 0.168 * hp + e, 0.09 + e, 0.108 + e),
		NpcMesh.key(Vector3(0, 0.97 * s, 0.004), 0.166 * lerpf(hp, wa, 0.4) + e, 0.094 + belly * 0.5 + e, 0.102 + e),
		NpcMesh.key(Vector3(0, 1.035 * s, 0.0), 0.158 * wa + e, 0.098 + belly + e, 0.09 + e),
		NpcMesh.key(Vector3(0, 1.075 * s, 0.0), 0.152 * wa + e, 0.096 + belly + e, 0.086 + e),
	]


## Trouser seat and hips on the Hips joint, with the belt, and a skirt or
## apron over them.
static func pelvis(l: Dictionary, sk: Dictionary) -> ArrayMesh:
	var m := NpcMesh.new(402, sk["hips"])
	var steps := 2 if str(l["jacket"]) == "coat" else 3
	m.grid(NpcMesh.loft_keys(pelvis_keys(l, sk), steps, RING), NpcClothes.pants_color(l, sk, true), true, false, true, true)
	NpcClothes.pelvis_details(m, l, sk)
	return m.commit()


# --- Limbs -------------------------------------------------------------------

## Keys for a vertical limb segment from `top` down `length`, with a profile
## of [t, half width, front, back] and a rounded cap at each end; `top_h`
## flattens the top cap (a shoulder sits low under the collarbone).
static func limb_keys(top: Vector3, length: float, profile: Array, cap_top: bool, cap_bottom: bool,
		top_h: float = 1.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p0: Array = profile[0]
	var p1: Array = profile[profile.size() - 1]
	if cap_top:
		var r0 := (float(p0[1]) + float(p0[2]) + float(p0[3])) / 3.0
		for k in [0.08, 0.55, 0.85]:
			var ang := float(k) * PI * 0.5
			out.append(NpcMesh.key(top + Vector3(0, cos(ang) * r0 * top_h, 0), float(p0[1]) * sin(ang),
				float(p0[2]) * sin(ang), float(p0[3]) * sin(ang)))
	for p: Array in profile:
		out.append(NpcMesh.key(top + Vector3(0, -float(p[0]) * length, 0), p[1], p[2], p[3]))
	if cap_bottom:
		var r1 := (float(p1[1]) + float(p1[2]) + float(p1[3])) / 3.0
		var bottom := top + Vector3(0, -float(p1[0]) * length, 0)
		for k in [0.85, 0.55, 0.08]:
			var ang := float(k) * PI * 0.5
			out.append(NpcMesh.key(bottom - Vector3(0, cos(ang) * r1, 0), float(p1[1]) * sin(ang),
				float(p1[2]) * sin(ang), float(p1[3]) * sin(ang)))
	return out


## Scales a [t, w, f, b] profile by `k` (and adds `add`).
static func _scaled(profile: Array, k: float, add: float = 0.0) -> Array:
	var out := []
	for p: Array in profile:
		out.append([p[0], float(p[1]) * k + add, float(p[2]) * k + add, float(p[3]) * k + add])
	return out


## Upper arm (sleeve) hanging from the shoulder joint.
static func upper_arm(l: Dictionary, sk: Dictionary, side: float) -> ArrayMesh:
	var n := "_l" if side < 0.0 else "_r"
	var top: Vector3 = sk["shoulder" + n]
	var m := NpcMesh.new(410 + int(side), top)
	var g: float = sk["g"]
	var length: float = top.y - float(sk["elbow" + n].y)
	var cloth := NpcClothes.sleeve_extra(l)
	var profile := _scaled([[0.0, 0.047, 0.047, 0.047], [0.16, 0.049, 0.049, 0.049], [0.5, 0.044, 0.047, 0.044],
		[0.82, 0.04, 0.041, 0.04], [1.0, 0.038, 0.037, 0.038]], g, cloth)
	# The inner side of the shoulder thins into the torso, so the top of the arm
	# does not ride up past the collar when the arm swings out.
	var tuck := func(p: Vector3, a: float, _u: float) -> Vector3:
		var inner := maxf(-cos(a) * side, 0.0)
		var k := smoothstep(top.y - 0.08, top.y + 0.01, p.y) * inner
		return Vector3(lerpf(p.x, top.x, k * 0.6), p.y - k * 0.012, p.z)
	var rows := NpcMesh.loft_keys(limb_keys(top, length, profile, true, true, 0.32), 2, LIMB_RING, tuck)
	m.grid(rows, NpcClothes.sleeve_color(l, sk, side, true), true, NpcClothes.plaid_sleeves(l) or str(l["name"]) == "ranger", true, true)
	NpcClothes.upper_arm_details(m, l, sk, side)
	return m.commit()


## Forearm hanging from the elbow: sleeve (or rolled sleeve over bare skin)
## down to the wrist.
static func forearm(l: Dictionary, sk: Dictionary, side: float) -> ArrayMesh:
	var n := "_l" if side < 0.0 else "_r"
	var top: Vector3 = sk["elbow" + n]
	var m := NpcMesh.new(420 + int(side), top)
	var g: float = sk["g"]
	var length: float = top.y - float(sk["wrist" + n].y)
	var cloth := NpcClothes.sleeve_extra(l)
	var skin := NpcFace.skin_color(l)
	var arm := _scaled([[0.0, 0.037, 0.036, 0.037], [0.22, 0.041, 0.039, 0.04], [0.6, 0.034, 0.031, 0.032],
		[0.92, 0.028, 0.022, 0.023], [1.04, 0.027, 0.021, 0.022]], g)
	var sleeve_end := NpcClothes.sleeve_end(l)
	if sleeve_end < 0.95:
		# Bare forearm below a rolled sleeve.
		var bare := []
		for p: Array in arm:
			if float(p[0]) >= sleeve_end - 0.15:
				bare.append(p)
		var hairy := func(p: Vector3, u: float, v: float) -> Color: return NpcFace.arm_skin(p, u, v, l)
		m.grid(NpcMesh.loft_keys(limb_keys(top, length, bare, false, false), 2, LIMB_RING), hairy, true, false, true, true)
	var sleeve := []
	for p: Array in _scaled(arm, 1.0, cloth):
		if float(p[0]) <= sleeve_end:
			sleeve.append(p)
	var last: Array = sleeve[sleeve.size() - 1]
	if float(last[0]) < sleeve_end:
		sleeve.append([sleeve_end, float(last[1]) + 0.003, float(last[2]) + 0.003, float(last[3]) + 0.003])
	var rows := NpcMesh.loft_keys(limb_keys(top, length, sleeve, true, false), 2, LIMB_RING)
	m.grid(rows, NpcClothes.sleeve_color(l, sk, side, false), true, NpcClothes.plaid_sleeves(l), false, true)
	NpcClothes.cuff(m, l, sk, side, top, length, sleeve_end, last)
	NpcClothes.forearm_details(m, l, sk, side, top, length)
	if sleeve_end >= 0.95:
		# A strip of wrist between the cuff and the hand.
		var wrist := [[0.9, 0.026 * g, 0.021 * g, 0.022 * g], [1.04, 0.025 * g, 0.02 * g, 0.021 * g]]
		m.grid(NpcMesh.loft_keys(limb_keys(top, length, wrist, false, false), 1, LIMB_RING), skin, true, false, true, true)
	return m.commit()


## A mitten hand with a thumb on the wrist joint, palm toward the body,
## fingers a little curled; gloved if the look wears gloves.
static func hand(l: Dictionary, sk: Dictionary, side: float, grip: float = 0.0) -> ArrayMesh:
	var n := "_l" if side < 0.0 else "_r"
	var wrist: Vector3 = sk["wrist" + n]
	var m := NpcMesh.new(430 + int(side), wrist)
	var k := float(sk["s"]) * float(l["hands"]) * (0.9 if sk["female"] else 1.0)
	var gloves: Color = l["gloves"]
	var base := NpcFace.skin_color(l) if gloves.a == 0.0 else gloves
	var inward := -side
	var curl := 0.35 + grip * 0.9
	# Rings across the hand: w is the hand's thickness (x), f/b its width (z).
	var spec := [[0.0, 0.021, 0.027, 0.026], [0.03, 0.019, 0.036, 0.033], [0.07, 0.016, 0.043, 0.04],
		[0.1, 0.015, 0.042, 0.039], [0.135, 0.013, 0.036, 0.033], [0.16, 0.009, 0.022, 0.021], [0.172, 0.004, 0.01, 0.01]]
	var keys: Array[Dictionary] = []
	for p: Array in spec:
		var t := float(p[0]) * k
		var bend := maxf(t - 0.07 * k, 0.0)
		var c := wrist + Vector3(inward * bend * bend * 9.0 * curl, -t + bend * bend * 2.5 * curl, -0.004)
		keys.append(NpcMesh.key(c, float(p[1]) * k, float(p[2]) * k, float(p[3]) * k))
	var lines := func(p: Vector3, _u: float, v: float) -> Color:
		# Finger gaps on the back and palm, a knuckle band, a darker palm.
		var a := v * TAU
		var local := p - wrist
		var c: Color = base
		if local.y < -0.08 * k:
			var z := local.z / (0.04 * k)
			for gap: float in [-0.48, 0.02, 0.5]:
				if absf(z - gap) < 0.085 and absf(cos(a)) > 0.55:
					c = c.darkened(0.22)
		if absf(local.y + 0.072 * k) < 0.007 * k and cos(a) * side > 0.4:
			c = c.darkened(0.08)
		if cos(a) * inward > 0.6 and gloves.a == 0.0:
			c = c.lightened(0.05)
		return c
	m.grid(NpcMesh.loft_keys(keys, 2, 14), lines, true, false, true, true)
	# Thumb: from the heel of the palm, forward and down, tucked toward the palm.
	var thumb := PackedVector3Array([
		wrist + Vector3(inward * 0.006, -0.022 * k, -0.02 * k),
		wrist + Vector3(inward * 0.014, -0.048 * k, -0.04 * k),
		wrist + Vector3(inward * 0.019 * (1.0 + curl * 0.4), -0.074 * k, -0.046 * k),
		wrist + Vector3(inward * 0.021 * (1.0 + curl * 0.6), -0.094 * k, -0.04 * k),
	])
	m.tube(NpcMesh.spline(thumb, 3), NpcMesh.spline_radii(PackedFloat32Array([0.014 * k, 0.012 * k, 0.0095 * k, 0.0075 * k]), 3),
		10, base.darkened(0.03), true)
	if gloves.a > 0.0:
		# Glove cuff, a little wider than the wrist, with worn dirt on the fingers.
		m.tube(PackedVector3Array([wrist + Vector3(0, 0.02, -0.002), wrist + Vector3(0, -0.012, -0.002)]),
			PackedFloat32Array([0.032 * k, 0.03 * k]), 14, gloves.darkened(0.06), true)
	NpcClothes.hand_details(m, l, sk, side, wrist, k)
	return m.commit()


## Thigh (trouser leg) from the hip joint to the knee.
static func thigh(l: Dictionary, sk: Dictionary, side: float) -> ArrayMesh:
	var n := "_l" if side < 0.0 else "_r"
	var top: Vector3 = sk["leg" + n]
	var m := NpcMesh.new(440 + int(side), top)
	var g: float = sk["g"]
	var length: float = top.y - float(sk["knee" + n].y)
	var fem := 1.06 if sk["female"] else 1.0
	var profile := _scaled([[-0.12, 0.084, 0.082, 0.088], [0.0, 0.093 * fem, 0.087, 0.093], [0.3, 0.085, 0.082, 0.08],
		[0.68, 0.071, 0.07, 0.066], [1.0, 0.061, 0.061, 0.059]], g, NpcClothes.pants_extra(l))
	var rows := NpcMesh.loft_keys(limb_keys(top, length, profile, false, true), 2, LIMB_RING + 2)
	m.grid(rows, NpcClothes.pants_color(l, sk, false, side), true, false, true, true)
	NpcClothes.thigh_details(m, l, sk, side)
	return m.commit()


## Shin (lower trouser leg) from the knee down over the boot shaft, and the
## boot shaft itself.
static func shin(l: Dictionary, sk: Dictionary, side: float) -> ArrayMesh:
	var n := "_l" if side < 0.0 else "_r"
	var top: Vector3 = sk["knee" + n]
	var m := NpcMesh.new(450 + int(side), top)
	var g: float = sk["g"]
	var length: float = top.y - float(sk["ankle" + n].y)
	var hem := NpcClothes.pants_hem(l, sk)
	var t_hem := (top.y - hem) / length
	var profile := _scaled([[0.0, 0.061, 0.061, 0.059], [0.2, 0.063, 0.059, 0.069], [0.55, 0.057, 0.054, 0.059],
		[minf(t_hem, 0.9), 0.055, 0.055, 0.057]], g, NpcClothes.pants_extra(l))
	if t_hem > 0.9:
		profile.append([t_hem, 0.056 * g + 0.004, 0.057 * g + 0.004, 0.059 * g + 0.004])
	var rows := NpcMesh.loft_keys(limb_keys(top, length, profile, true, false), 2, LIMB_RING + 2)
	m.grid(rows, NpcClothes.pants_color(l, sk, false, side), true, false, false, true)
	NpcClothes.shin_details(m, l, sk, side, top, length, t_hem)
	boot_shaft(m, l, sk, side)
	return m.commit()


## The boot shaft from the sole up the ankle, on the shin.
static func boot_shaft(m: NpcMesh, l: Dictionary, sk: Dictionary, side: float) -> void:
	var n := "_l" if side < 0.0 else "_r"
	var ankle: Vector3 = sk["ankle" + n]
	var style := str(l["boot_style"])
	var top_y := 0.2 if style in ["work", "hiking", "wrapped"] else 0.11
	if style == "wrapped":
		top_y = 0.3
	var boots: Color = l["boots"]
	var laces: Color = l["laces"]
	var keys: Array[Dictionary] = [
		NpcMesh.key(Vector3(ankle.x, 0.03, ankle.z + 0.012), 0.047, 0.049, 0.054),
		NpcMesh.key(Vector3(ankle.x, 0.08, ankle.z + 0.008), 0.045, 0.05, 0.049),
		NpcMesh.key(Vector3(ankle.x, top_y - 0.03, ankle.z + 0.004), 0.046, 0.05, 0.048),
		NpcMesh.key(Vector3(ankle.x, top_y, ankle.z + 0.004), 0.049, 0.053, 0.051),
	]
	var color := func(p: Vector3, _u: float, v: float) -> Color:
		var a := v * TAU
		var c := boots
		if style == "wrapped":
			# Hide wrappings bound with cord.
			var band := fmod(p.y * 60.0 + sin(a * 2.0) * 0.6, 3.0)
			return boots.darkened(0.3) if band < 0.45 else boots.lerp(Color("6a5a44"), 0.2 * NpcMesh.noise3(p * 60.0))
		if sin(a) > 0.82 and style != "dress":
			# Tongue and laces up the front.
			var rung := fmod(p.y * 55.0, 1.0)
			c = laces if rung < 0.35 else boots.darkened(0.12)
		if p.y > top_y - 0.014:
			c = boots.darkened(0.25)
		return c
	m.grid(NpcMesh.loft_keys(keys, 2, LIMB_RING), color, true, true, false, true)


## The foot of the boot on the ankle joint: heel to toe along -Z, a darker
## sole with a welt, laces across the instep.
static func boot(l: Dictionary, sk: Dictionary, side: float) -> ArrayMesh:
	var n := "_l" if side < 0.0 else "_r"
	var ankle: Vector3 = sk["ankle" + n]
	var m := NpcMesh.new(460 + int(side), ankle)
	var style := str(l["boot_style"])
	var k := float(sk["s"]) * (0.92 if sk["female"] else 1.0)
	var boots: Color = l["boots"]
	var sole: Color = l["sole"] if style != "dress" else Color("0e0c0c")
	var laces: Color = l["laces"]
	var x := ankle.x
	var low := 0.75 if style in ["dress"] else 1.0
	# Cross-sections in the XY plane, heel to toe: [z, top height, half width].
	var spec := [
		[0.072, 0.046, 0.018], [0.062, 0.06, 0.033], [0.04, 0.072, 0.045], [0.0, 0.08 * low, 0.048],
		[-0.06, 0.068 * low, 0.053], [-0.12, 0.054 * low, 0.057], [-0.17, 0.046, 0.054], [-0.205, 0.038, 0.045],
		[-0.224, 0.031, 0.028], [-0.232, 0.024, 0.01],
	]
	var keys: Array[Dictionary] = []
	for p: Array in spec:
		var z := ankle.z + float(p[0]) * k
		var top := float(p[1]) * k
		var cy := top * 0.45
		keys.append(NpcMesh.key(Vector3(x, cy, z), float(p[2]) * k, top - cy, cy + 0.004, 2.4))
	var shape := func(p: Vector3, a: float, _u: float) -> Vector3:
		# Flat sole, welt sticking out at the bottom edge.
		var q := p
		if q.y < 0.0:
			q.y = 0.0
		if q.y < 0.03:
			var out := Vector3(q.x - x, 0, 0)
			q += out.normalized() * 0.005 * (1.0 - q.y / 0.03) if out.length() > 0.001 else Vector3.ZERO
		return q
	var rows := NpcMesh.loft_keys(keys, 2, 18, shape, Vector3.RIGHT, Vector3.UP)
	var color := func(p: Vector3, _u: float, v: float) -> Color:
		var a := v * TAU
		if p.y < 0.016:
			return sole
		if p.y < 0.03:
			return sole.lightened(0.12) if style != "dress" else sole.lightened(0.05)
		var c := boots
		if style == "wrapped":
			var band := fmod((p.z - ankle.z) * 40.0 + p.y * 30.0, 3.0)
			return boots.darkened(0.3) if band < 0.5 else boots.lerp(Color("6a5a44"), 0.2 * NpcMesh.noise3(p * 60.0))
		var instep := p.z - ankle.z
		if sin(a) > 0.6 and absf(p.x - x) < 0.022 and instep > -0.11 and instep < 0.02 and style != "dress":
			var rung := fmod(absf(instep) * 55.0, 1.0)
			c = laces if rung < 0.35 else boots.darkened(0.14)
		elif instep < -0.15 and style != "dress":
			c = boots.darkened(0.08)
		if style == "dress" and sin(a) > 0.5:
			c = boots.lightened(0.12)
		return c
	m.grid(rows, color, true, true, true, true)
	return m.commit()
