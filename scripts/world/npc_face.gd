class_name NpcFace
extends RefCounted
## Heads (see NpcFigure): a sculpted skull with brow ridge, eye sockets,
## cheekbones, a jaw and chin; a nose with nostrils, ears, lips, eyes with
## whites, irises and pupils under lids that blink, eyebrows, and a neck.
## Skin is painted per vertex: warmer cheeks and nose, darker under the eyes,
## stubble shadow, age lines, pallor, dirt and sweat.
##
## Head parts are modeled in Skull space (origin at the top of the neck,
## facing -Z) at a standard size and scaled by the look's head size. The
## lower lip and beard hang on the Jaw joint; the skull mesh carries a blend
## shape that drops the chin with it, so the mouth opens without a seam.

## Head center, relative to the Skull joint.
const O := Vector3(0, 0.05, -0.01)
const RX := 0.074
const RY_UP := 0.118
const RY_DN := 0.104
const RZ_F := 0.097
const RZ_B := 0.103
const EYE_X := 0.032
const EYE_Y := 0.052
const EYE_R := 0.0122
const MOUTH_Y := -0.0135
const NOSE_TIP_Y := 0.017
## The bottom of the chin (before the look's chin and jaw shaping).
const CHIN_Y := -0.047
## How far the jaw turns down at full talk (radians, negative is open).
const JAW_OPEN := -0.11

const ROWS_DEG := [-90, -76, -66, -59, -54, -50, -46, -42.5, -39.5, -36.5, -33.5, -30.5, -27.5, -24.5, -21.5, -18.5,
	-15.5, -12.5, -9.5, -6.5, -3.5, -0.5, 2.5, 5.5, 8.5, 11.5, 15, 19, 24, 30, 37, 45, 54, 64, 76, 90]
const COLS := 44
## The nasolabial fold, from beside the nose to past the mouth corner (x, y).
const FOLD_A := Vector2(0.016, NOSE_TIP_Y - 0.004)
const FOLD_B := Vector2(0.029, MOUTH_Y - 0.006)


# --- Skin --------------------------------------------------------------------

## The look's base skin tone, with pallor and dirt.
static func skin_color(l: Dictionary) -> Color:
	var c: Color = l["skin"]
	var pale: float = l["pale"]
	if pale > 0.0:
		c = c.lerp(Color("d4ccc0"), pale * 0.35)
	return c


## Skin of a bare forearm: a little darker on the outside, with the hair of
## the arm as a soft speckle (for NpcBody's rolled sleeves).
static func arm_skin(p: Vector3, _u: float, v: float, l: Dictionary) -> Color:
	var c := skin_color(l)
	var out := cos(v * TAU) * signf(p.x)
	c = c.darkened(0.05 * maxf(out, 0.0))
	if NpcMesh.noise3(p * 220.0) > 0.7 and not bool(l["female"]):
		c = c.darkened(0.08)
	var dirt: float = l["dirt"]
	if dirt > 0.0 and NpcMesh.noise3(p * 30.0) > 0.6:
		c = c.lerp(Color("5a4a3a"), dirt * 0.35)
	return c


# --- Skull shape ---------------------------------------------------------------

## The skull surface point for angles (theta around, 0 at the front;
## phi up), unscaled, Skull space.
static func head_point(l: Dictionary, theta: float, phi: float) -> Vector3:
	var d := Vector3(cos(phi) * sin(theta), sin(phi), -cos(phi) * cos(theta))
	var p := O + Vector3(d.x * RX, d.y * (RY_UP if d.y > 0.0 else RY_DN), d.z * (RZ_F if d.z < 0.0 else RZ_B))
	if phi < 0.0:
		# A U-shaped jaw rather than an egg's point: keep the width lower down.
		p.x = O.x + sin(theta) * RX * pow(cos(phi), 0.72)
	var yr := p.y - O.y
	var female: bool = l["female"]
	var jaw: float = l["jaw"]
	var chin: float = l["chin"]
	var gaunt: float = l["gaunt"]
	# A narrower jaw below the cheekbones.
	var jaw_w := (0.74 if female else 0.8) * pow(jaw, 0.45) - gaunt * 0.04
	p.x *= lerpf(1.0, jaw_w, smoothstep(-0.015, -0.1, yr))
	# The lower face comes forward: an ellipsoid's front falls away too fast.
	var front := smoothstep(0.05, 0.75, -d.z)
	p.z -= 0.017 * front * smoothstep(0.02, -0.08, yr) * lerpf(1.0, chin, 0.5)
	# The nape tucks in above the neck; the back of the skull bulges.
	var back := smoothstep(0.0, 0.6, d.z)
	p.z -= 0.032 * back * smoothstep(-0.01, -0.1, yr)
	p.z += 0.006 * back * smoothstep(-0.02, 0.05, yr) * smoothstep(0.12, 0.04, yr)
	# Flatter sides above the ears.
	p.x *= 1.0 - 0.04 * smoothstep(0.03, 0.09, yr)
	return p + d.normalized() * _features(l, p, d)


## Radial push (m) for the face's features at a base point.
static func _features(l: Dictionary, p: Vector3, d: Vector3) -> float:
	var front := smoothstep(0.12, 0.55, -d.z)
	var side_front := smoothstep(-0.3, 0.3, -d.z)
	var x := absf(p.x)
	var y := p.y
	var gaunt: float = l["gaunt"]
	var age: float = l["age"]
	var brow := float(l["brow"]) * (0.65 if bool(l["female"]) else 1.0)
	var off := 0.0
	off += _g2(x, y, 0.03, EYE_Y + 0.022, 0.022, 0.009) * 0.0045 * brow * front
	off += _g2(x, y, 0.0, EYE_Y + 0.017, 0.012, 0.01) * 0.003 * brow * front
	off -= _g2(x, y, EYE_X, EYE_Y, 0.019, 0.0125) * (0.011 + gaunt * 0.003) * front
	off += _g2(x, y, 0.035, EYE_Y - 0.02, 0.014, 0.007) * (0.0015 + age * 0.0015) * front
	off += _g2(x, y, 0.052, EYE_Y - 0.019, 0.018, 0.012) * 0.006 * float(l["cheekbones"]) * side_front
	off -= _g2(x, y, 0.046, MOUTH_Y + 0.012, 0.017, 0.019) * (0.002 + gaunt * 0.009) * side_front
	off += _g2(x, y, 0.0, MOUTH_Y + 0.003, 0.03, 0.022) * 0.0055 * front
	off -= _g2(x, y, 0.0, MOUTH_Y, 0.024, 0.003) * 0.002 * front
	off -= _g2(x, y, 0.0, MOUTH_Y - 0.016, 0.015, 0.005) * 0.0018 * front
	off += _g2(x, y, 0.0, CHIN_Y + 0.009, 0.017, 0.011) * 0.006 * float(l["chin"]) * front
	off += _g3(Vector3(x, y, p.z), Vector3(0.056, CHIN_Y + 0.02, 0.006), 0.02) * 0.005 * float(l["jaw"])
	off -= _g3(Vector3(x, y, p.z), Vector3(0.068, 0.085, -0.04), 0.02) * (0.004 + gaunt * 0.004)
	off += _g2(x, y, 0.025, 0.11, 0.02, 0.018) * 0.0015 * front
	# Nasolabial folds, deeper with age.
	var fold := _seg_dist(Vector2(x, y), FOLD_A, FOLD_B)
	off -= exp(-fold * fold / 0.000012) * (0.0008 + age * 0.0018) * front
	return off


static func _g2(x: float, y: float, cx: float, cy: float, sx: float, sy: float) -> float:
	var dx := (x - cx) / sx
	var dy := (y - cy) / sy
	return exp(-dx * dx - dy * dy)


static func _g3(p: Vector3, c: Vector3, s: float) -> float:
	return exp(-p.distance_squared_to(c) / (s * s))


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## The normal of the plain head ellipsoid toward a point (for soft shading).
static func head_normal(p: Vector3) -> Vector3:
	var e := p - O
	var ry := RY_UP if e.y > 0.0 else RY_DN
	var rz := RZ_F if e.z < 0.0 else RZ_B
	return Vector3(e.x / (RX * RX), e.y / (ry * ry), e.z / (rz * rz)).normalized()


## The front skull surface point at (x, y), found by refining the angles.
static func surface_at(l: Dictionary, x: float, y: float) -> Vector3:
	var phi := asin(clampf((y - O.y) / RY_UP, -0.99, 0.99))
	var theta := asin(clampf(x / (RX * cos(phi)), -0.99, 0.99))
	var p := head_point(l, theta, phi)
	for i in 6:
		theta += (x - p.x) / maxf(RX * cos(phi) * cos(theta), 0.02)
		phi += (y - p.y) / maxf(RY_UP * cos(phi), 0.02)
		p = head_point(l, theta, phi)
	return p


## The hairline height at a point: where the scalp starts.
static func hairline(l: Dictionary, p: Vector3) -> float:
	var style := str(l["hair_style"])
	var front := smoothstep(-0.2, 0.7, -(p.z - O.z) / RZ_F)
	var x := absf(p.x)
	var line := lerpf(0.035, 0.117, front)
	# Temples dip in at the corners of the forehead.
	line -= _g2(x, 0.0, 0.05, 0.0, 0.02, 1.0) * 0.012 * front
	if style == "receding":
		line += front * 0.02 + _g2(x, 0.0, 0.035, 0.0, 0.018, 1.0) * 0.018 * front
	# Down the back to the nape.
	var back := smoothstep(0.2, 0.9, (p.z - O.z) / RZ_B)
	line = lerpf(line, -0.015, back)
	# Up and round the ears.
	var ear := _g2(p.z, p.y, 0.012, 0.045, 0.028, 0.06) * smoothstep(0.05, 0.07, x)
	return line + ear * 0.03


## Per-vertex skin color of the skull.
static func _skull_color(l: Dictionary) -> Callable:
	var skin := skin_color(l)
	var flush: float = l["flush"]
	var age: float = l["age"]
	var pale: float = l["pale"]
	var stubble: float = l["stubble"]
	var dirt: float = l["dirt"]
	var hair: Color = l["hair"]
	var sweat: bool = l["sweat"]
	var bald := str(l["hair_style"]) == ""
	var beard_c: Color = l["beard_color"]
	var bloody := NpcLooks.has(l, "bandage_head")
	return func(p: Vector3, _u: float, _v: float) -> Color:
		var x := absf(p.x)
		var y := p.y
		var front := smoothstep(0.1, 0.6, -(p.z - O.z) / RZ_F)
		var c := skin
		c = c.lightened(0.04 * _g2(x, y, 0.0, 0.1, 0.04, 0.025) * front)
		c = c.lerp(Color("c4544a"), flush * 0.3 * _g2(x, y, 0.045, EYE_Y - 0.028, 0.02, 0.018) * front)
		c = c.lerp(Color("b86058"), flush * 0.2 * _g2(x, y, 0.0, NOSE_TIP_Y, 0.018, 0.022) * front)
		# Shadowed lids and dark under the eyes.
		var under := _g2(x, y, EYE_X + 0.002, EYE_Y - 0.016, 0.014, 0.006) * front
		c = c.lerp(Color("6a4a5a"), under * (0.12 + age * 0.12 + pale * 0.3))
		c = c.darkened(0.08 * _g2(x, y, EYE_X, EYE_Y + 0.012, 0.016, 0.006) * front)
		# Age: crow's feet, forehead lines, the folds by the mouth.
		if age > 0.25:
			var crow := _g2(x, y, 0.055, EYE_Y, 0.008, 0.012) * front * (0.5 + 0.5 * sin(y * 900.0))
			var forehead := _g2(x, y, 0.0, 0.098, 0.04, 0.015) * front * maxf(sin(y * 520.0), 0.0)
			var fold := _seg_dist(Vector2(x, y), FOLD_A, FOLD_B)
			c = c.darkened((crow * 0.12 + forehead * 0.12 + exp(-fold * fold / 0.000015) * 0.1 * front) * age)
		# Stubble shadow on the jaw, chin and upper lip.
		var jaw_zone := smoothstep(NOSE_TIP_Y - 0.008 - x * 0.35, NOSE_TIP_Y - 0.018 - x * 0.35, y) * smoothstep(-0.2, 0.25, -(p.z - O.z) / RZ_F)
		var lip_gap := _g2(x, y, 0.0, MOUTH_Y, 0.026, 0.008)
		var shadow := stubble * jaw_zone * (1.0 - lip_gap * 0.85)
		if shadow > 0.0:
			var speck := NpcMesh.noise3(p * 260.0)
			c = c.lerp(beard_c.darkened(0.35).lerp(Color("4a5260"), 0.3), shadow * (0.38 + speck * 0.22))
		# The inside of the mouth, behind the lips; it shows when the jaw drops
		# and the skin there stretches open.
		var mouth := smoothstep(0.024, 0.016, x) * smoothstep(0.0045, 0.0015, absf(y - MOUTH_Y + 0.001)) * front
		c = c.lerp(Color("2e1414"), mouth)
		# Scalp under the hair.
		if not bald and y > hairline(l, p) - 0.004:
			c = hair.darkened(0.2)
		if dirt > 0.0:
			var n := NpcMesh.noise3(p * 45.0)
			c = c.lerp(Color("5a4a3a"), smoothstep(0.55, 0.85, n) * dirt * 0.45)
		if sweat and front > 0.3 and NpcMesh.noise3(p * 160.0) > 0.72 and y > -0.01:
			c = c.lightened(0.18)
		if bloody:
			var trickle := absf(p.x + 0.052 + sin(y * 90.0) * 0.004)
			if p.x < 0.0 and trickle < 0.006 and y < 0.12 and y > 0.0:
				c = c.lerp(Color("6a1410"), 0.85)
		return c


## Where a skull point goes when the jaw opens (the blend shape).
static func _jaw_blend(pivot: Vector3) -> Callable:
	var rot := Basis(Vector3.RIGHT, JAW_OPEN)
	return func(p: Vector3) -> Vector3:
		var w := smoothstep(MOUTH_Y + 0.002, MOUTH_Y - 0.007, p.y) * smoothstep(0.03, -0.005, p.z) \
			* smoothstep(CHIN_Y - 0.05, CHIN_Y - 0.012, p.y)
		var moved := pivot + rot * (p - pivot)
		return p.lerp(moved, w)


## The jaw hinge in Skull space (unscaled).
static func jaw_pivot() -> Vector3:
	return Vector3(0, EYE_Y - 0.03, 0.002)


## The center of an eye in Skull space (unscaled; side -1 is the left eye).
static func eye_center(l: Dictionary, side: float) -> Vector3:
	var s := surface_at(l, side * EYE_X, EYE_Y)
	return Vector3(side * EYE_X, EYE_Y, s.z + EYE_R * 0.42)


# --- Meshes ------------------------------------------------------------------

## The skull: face, nose, ears, upper lip, brows, mouth, lower lids, glasses,
## then the hair and hat (NpcHair), on the Skull joint.
static func skull(l: Dictionary, sk: Dictionary) -> ArrayMesh:
	var m := NpcMesh.new(501)
	m.scale_by = sk["hd"]
	var pivot := jaw_pivot()
	m.set_blend(_jaw_blend(pivot))
	var rows: Array[PackedVector3Array] = []
	for deg: float in ROWS_DEG:
		var phi := deg_to_rad(deg)
		var row := PackedVector3Array()
		row.resize(COLS)
		for i in COLS:
			var u := -1.0 + 2.0 * float(i) / float(COLS)
			var theta := PI * (0.42 * u + 0.58 * u * absf(u))
			row[i] = head_point(l, theta, phi)
		rows.append(row)
	m.grid(rows, _skull_color(l), true, false)
	m.set_blend(Callable())
	_mouth(m, l)
	_nose(m, l)
	_ears(m, l)
	_lower_lids(m, l)
	_brows(m, l)
	if bool(l["glasses"]):
		_glasses(m, l)
	NpcHair.add(m, l)
	return m.commit()


## Lower lip and beard on the Jaw joint (stored relative to the pivot).
static func jaw(l: Dictionary, sk: Dictionary) -> ArrayMesh:
	var m := NpcMesh.new(502, jaw_pivot())
	m.scale_by = sk["hd"]
	var lips: Color = l["lips"]
	var full := float(l["lip_full"])
	var path := _mouth_path(l, MOUTH_Y - 0.0034 * full, 0.0012)
	m.normal_bend = func(p: Vector3, n: Vector3) -> Vector3: return n.lerp(head_normal(p), 0.35).normalized()
	var radii := PackedFloat32Array()
	for i in path.size():
		var f := float(i) / float(path.size() - 1)
		radii.append(lerpf(0.0012, 0.0037 * full, pow(sin(f * PI), 0.8)))
	m.tube(path, radii, 8, func(p: Vector3, _u: float, _v: float) -> Color:
		# Lighter on the top of the lip where it catches light.
		return lips.lightened(0.06 * smoothstep(MOUTH_Y - 0.006, MOUTH_Y - 0.001, p.y)), true, false, 0.55, Vector3.FORWARD)
	m.normal_bend = Callable()
	NpcHair.beard(m, l)
	return m.commit()


## Points along the mouth at height `y` across its width, following the
## face, corners lifted by the smile.
static func _mouth_path(l: Dictionary, y: float, out: float) -> PackedVector3Array:
	var smile: float = l["smile"]
	var half := (0.021 if bool(l["female"]) else 0.023) + smile * 0.002
	var pts := PackedVector3Array()
	for i in 9:
		var f := float(i) / 8.0
		var x := lerpf(-half, half, f)
		var t := absf(x) / half
		var yy := y + smile * 0.0045 * t * t
		var s := surface_at(l, x, yy)
		pts.append(s + Vector3(0, 0, -out * (1.0 - t * t * 0.7)))
	return pts


## Upper lip, the dark line of the mouth, teeth and the mouth's inside.
static func _mouth(m: NpcMesh, l: Dictionary) -> void:
	var lips: Color = l["lips"]
	var full := float(l["lip_full"])
	var up := _mouth_path(l, MOUTH_Y + 0.0028 * full, 0.0014)
	m.normal_bend = func(p: Vector3, n: Vector3) -> Vector3: return n.lerp(head_normal(p), 0.35).normalized()
	var radii := PackedFloat32Array()
	for i in up.size():
		var f := float(i) / float(up.size() - 1)
		radii.append(lerpf(0.0011, 0.0031 * full, pow(sin(f * PI), 0.7)) * (1.0 - 0.18 * _g2(f, 0.0, 0.5, 0.0, 0.08, 1.0)))
	m.tube(up, radii, 8, lips.darkened(0.08), true, false, 0.55, Vector3.FORWARD)
	m.normal_bend = Callable()
	# The dark line where the lips meet.
	var line := _mouth_path(l, MOUTH_Y - 0.0002, 0.0022)
	m.tube(line, PackedFloat32Array([0.0006, 0.0011, 0.0013, 0.0013, 0.0013, 0.0013, 0.0013, 0.0011, 0.0006]), 5, Color("3a1a18"), true)
	# The upper teeth, behind the lips: seen only when the jaw drops.
	var c := surface_at(l, 0.0, MOUTH_Y)
	m.ellipsoid(Transform3D(Basis.IDENTITY, c + Vector3(0, 0.0012, 0.0045)), Vector3(0.0125, 0.0024, 0.0042), Color("dcd4c4"), 4, 12)


## The nose: a bridge lofted down to a rounded tip, wings round the nostrils
## and dark nostrils underneath.
static func _nose(m: NpcMesh, l: Dictionary) -> void:
	var k: float = l["nose"]
	var hook: float = l["nose_hook"]
	var skin := skin_color(l)
	var flush: float = l["flush"]
	var tip_c := skin.lerp(Color("c46a5a"), flush * 0.3)
	var root := surface_at(l, 0.0, EYE_Y + 0.002)
	var base := surface_at(l, 0.0, NOSE_TIP_Y - 0.009)
	var tip := Vector3(0, NOSE_TIP_Y, base.z - 0.021 * k)
	# Shade the bridge mostly like the face it rises from, the tip more as itself.
	m.normal_bend = func(p: Vector3, n: Vector3) -> Vector3:
		var w := lerpf(0.7, 0.3, smoothstep(EYE_Y, NOSE_TIP_Y, p.y))
		# The wings melt into the cheeks.
		w = lerpf(w, 0.65, smoothstep(0.005, 0.011, absf(p.x)))
		return n.lerp(head_normal(p), w).normalized()
	# Bridge keys from the root to the tip: w half width, f height above the
	# bridge line, b depth into the face.
	var spec := [[0.0, 0.0085, 0.0005, 0.012], [0.25, 0.0088, 0.003 + hook * 0.0015, 0.012], [0.5, 0.0094, 0.0046 + hook * 0.003, 0.013],
		[0.75, 0.0108, 0.0058 + hook * 0.002, 0.014], [0.92, 0.012, 0.0066, 0.014], [1.0, 0.011, 0.0064, 0.012]]
	var axis := (tip - root)
	var dir := axis.normalized()
	var outward := Vector3(0, 0, -1).slide(dir).normalized()
	var rows: Array[PackedVector3Array] = []
	for r: Array in spec:
		var t := float(r[0])
		var c := root.lerp(tip, t) + outward * (hook * 0.003 * sin(t * PI))
		var ring_pts := NpcMesh.ring(c, Vector3.RIGHT, outward, float(r[1]) * k, float(r[2]) * k, float(r[3]) * k, 14, 1.9)
		rows.append(ring_pts)
	# Round the tip over and tuck it back under toward the lip.
	var under := tip + outward * 0.002 + Vector3(0, -0.006, 0.006)
	rows.append(NpcMesh.ring(under, Vector3.RIGHT, (outward + Vector3(0, -0.6, 0)).normalized(), 0.009 * k, 0.005 * k, 0.008 * k, 14))
	rows.append(NpcMesh.ring(under + Vector3(0, -0.002, 0.007), Vector3.RIGHT, Vector3(0, -1, 0), 0.006 * k, 0.003, 0.004, 14))
	m.grid(rows, func(p: Vector3, u: float, _v: float) -> Color:
		return skin.lerp(tip_c, smoothstep(0.5, 1.0, u)), true, false, true, true)
	# Nostril wings and nostrils.
	for side: float in [-1.0, 1.0]:
		var wing := Vector3(side * 0.011 * k, NOSE_TIP_Y - 0.0065, tip.z + 0.0135 * k)
		m.ellipsoid(Transform3D(Basis.from_euler(Vector3(0, side * 0.35, 0)), wing), Vector3(0.005, 0.0046, 0.007) * k,
			skin.lerp(tip_c, 0.6).darkened(0.03), 5, 10)
		var hole := Vector3(side * 0.0052 * k, NOSE_TIP_Y - 0.0094, tip.z + 0.0095 * k)
		m.ellipsoid(Transform3D(Basis.from_euler(Vector3(0, side * 0.5, 0)), hole), Vector3(0.0028, 0.0013, 0.0042) * k,
			Color("2a1410"), 3, 8)
	m.normal_bend = Callable()


## Ears: a rim curling round the back, a flat shell with a darker bowl, and
## a lobe.
static func _ears(m: NpcMesh, l: Dictionary) -> void:
	var skin := skin_color(l)
	var flush: float = l["flush"]
	var ear_c := skin.lerp(Color("c46a5a"), flush * 0.25 + 0.05)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.071, EYE_Y - 0.012, 0.014)
		var basis := Basis.from_euler(Vector3(0.12, side * 0.32, side * -0.05))
		var shell := Transform3D(basis, at)
		m.ellipsoid(shell * Transform3D(Basis.IDENTITY, Vector3(side * 0.006, 0.002, 0.006)), Vector3(0.006, 0.028, 0.017),
			func(p: Vector3, _u: float, _v: float) -> Color:
				var local := shell.affine_inverse() * p
				var bowl := _g2(local.y, local.z, -0.002, 0.004, 0.012, 0.007)
				return ear_c.darkened(0.3 * bowl * smoothstep(0.0, 0.004, local.x * side)), 6, 12)
		var rim := PackedVector3Array()
		for i in 9:
			var a := lerpf(-0.5, PI + 0.6, float(i) / 8.0)
			rim.append(shell * Vector3(side * 0.008, sin(a) * 0.026 + 0.004, cos(a) * 0.016 + 0.004))
		m.tube(NpcMesh.spline(rim, 2), PackedFloat32Array([0.0042]), 6, ear_c.darkened(0.04), true)
		m.ellipsoid(shell * Transform3D(Basis.IDENTITY, Vector3(side * 0.006, -0.024, 0.002)), Vector3(0.0055, 0.0085, 0.0075),
			ear_c, 4, 8)


## The lower lids: thin shells under each eye.
static func _lower_lids(m: NpcMesh, l: Dictionary) -> void:
	var lid_low: float = l["lid_low"]
	var skin := skin_color(l)
	for side: float in [-1.0, 1.0]:
		var c := eye_center(l, side)
		var edge := -0.36 * lid_low
		_lid_shell(m, c, EYE_R + 0.0008, edge, -1.25, skin.darkened(0.05), skin.lerp(Color("a85a5a"), 0.35), false)


## A lid shell around an eye center: rows from the edge angle `a_edge`
## (above or below the eye's middle) toward `a_far`; the edge row tucks in to
## meet the eyeball.
static func _lid_shell(m: NpcMesh, center: Vector3, r: float, a_edge: float, a_far: float, c: Color, rim: Color,
		upper: bool) -> void:
	var rows: Array[PackedVector3Array] = []
	var cols := 13
	var steps := 6
	for j in steps + 1:
		var f := float(j) / float(steps)
		var row := PackedVector3Array()
		for i in cols:
			var beta := lerpf(-1.25, 1.25, float(i) / float(cols - 1))
			# Arched edge: the lid line dips toward the corners.
			var arch := beta * beta * (0.2 if upper else -0.13)
			var a := lerpf(a_edge - arch, a_far, f * f)
			var rr := r + (0.0 if j > 0 else -0.0006) + f * 0.0012
			row.append(center + Vector3(sin(beta) * cos(a), sin(a), -cos(beta) * cos(a)) * rr)
		rows.append(row)
	m.grid(rows, func(_p: Vector3, u: float, _v: float) -> Color:
		if u < 0.1:
			return rim
		if upper and u > 0.25 and u < 0.36:
			return c.darkened(0.14)
		return c, false, true)


## The upper lid of one eye, in the eye's own space (the Lid joint at the eye
## center); NpcFigure turns it down to blink.
static func upper_lid(l: Dictionary, sk: Dictionary, side: float) -> ArrayMesh:
	var m := NpcMesh.new(510 + int(side))
	m.scale_by = sk["hd"]
	var lid_up: float = l["lid_up"]
	var skin := skin_color(l)
	var lash := Color("1e1612")
	var lid_c := skin.lerp(Color("a86a62"), 0.12).darkened(0.04)
	_lid_shell(m, Vector3.ZERO, EYE_R + 0.0011, 0.3 * lid_up, 1.45, lid_c, lash, true)
	return m.commit()


## One eyeball in its own space (the Eye joint at its center, looking down
## -Z): white, a two-tone iris with a dark ring, a black pupil.
static func eyeball(l: Dictionary, sk: Dictionary, side: float) -> ArrayMesh:
	var m := NpcMesh.new(520 + int(side))
	m.scale_by = sk["hd"]
	var iris_c: Color = l["eye_color"]
	var k: float = l["iris"]
	var pale: float = l["pale"]
	var white := Color("e6ded0").lerp(Color("d8c8b8"), pale * 0.5)
	# Rings by angle from the front pole: pupil, inner iris, outer iris, dark
	# limbal ring, then the white round the back.
	var angles := [0.0, 0.15 * k, 0.29 * k, 0.4 * k, 0.45 * k, 0.6, 0.9, 1.3, 1.8, 2.4, PI]
	var rows: Array[PackedVector3Array] = []
	for a: float in angles:
		var bulge := 0.0006 if a < 0.42 * k else 0.0
		rows.append(NpcMesh.ring(Vector3(0, 0, -cos(a) * (EYE_R + bulge)), Vector3.RIGHT, Vector3.UP,
			sin(a) * (EYE_R + bulge), sin(a) * (EYE_R + bulge), sin(a) * (EYE_R + bulge), 16))
	var colors: Array[Color] = [Color("0c0a0a"), iris_c.lightened(0.18), iris_c, iris_c.darkened(0.45), white.darkened(0.04),
		white, white, white.darkened(0.08), white.darkened(0.15), white.darkened(0.2)]
	m.grid(rows, func(_p: Vector3, u: float, _v: float) -> Color:
		return colors[clampi(int(u * float(angles.size() - 1)), 0, colors.size() - 1)], true, true)
	# A painted catchlight high on the cornea.
	m.ellipsoid(Transform3D(Basis.IDENTITY, Vector3(-0.0025, 0.0032, -EYE_R - 0.0002)), Vector3(0.0012, 0.0012, 0.0004),
		Color("f8f4ec"), 2, 6)
	return m.commit()


## Eyebrows: tapered, arched strips over the brow ridge (bushier on rough
## men).
static func _brows(m: NpcMesh, l: Dictionary) -> void:
	var c: Color = l["brow_color"]
	var brow: float = l["brow"]
	var female: bool = l["female"]
	var thick := (0.0028 if female else 0.0036) * lerpf(1.0, brow, 0.7)
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 7:
			var f := float(i) / 6.0
			var x := lerpf(0.011, 0.051, f)
			var y := EYE_Y + 0.019 + sin(f * PI * 0.85) * 0.006 - f * 0.002
			if float(l["smile"]) < -0.25:
				y -= (1.0 - f) * 0.003
			pts.append(surface_at(l, side * x, y) + Vector3(0, 0, -0.0015))
			radii.append(thick * lerpf(1.15, 0.45, f * f))
		m.tube(pts, radii, 6, func(p: Vector3, _u: float, _v: float) -> Color:
			return c.lerp(c.lightened(0.25), NpcMesh.noise3(p * 400.0) * 0.5), true, false, 0.45, Vector3.FORWARD)
		if brow > 1.2:
			for j in 4:
				var a := pts[1 + j]
				m.tube(PackedVector3Array([a, a + Vector3(side * 0.006, 0.004 + j * 0.0008, -0.002)]), PackedFloat32Array([thick * 0.7, 0.0]),
					4, c.lightened(0.1), true)


## Thin wire glasses (the geologist).
static func _glasses(m: NpcMesh, l: Dictionary) -> void:
	var c := Color("2a2a2a")
	for side: float in [-1.0, 1.0]:
		var e := eye_center(l, side)
		var center := Vector3(e.x, e.y - 0.001, e.z - EYE_R - 0.009)
		var rim := PackedVector3Array()
		for i in 17:
			var a := TAU * float(i) / 16.0
			rim.append(center + Vector3(cos(a) * 0.019, sin(a) * 0.013, 0.0))
		m.tube(rim, PackedFloat32Array([0.0013]), 4, c, false)
		var hinge := center + Vector3(side * 0.019, 0.004, 0.0)
		var ear := Vector3(side * 0.072, EYE_Y + 0.0, 0.008)
		m.tube(PackedVector3Array([hinge, hinge + Vector3(side * 0.012, 0.0, 0.02), ear]), PackedFloat32Array([0.0014]), 4, c)
	var l_in := eye_center(l, -1.0) + Vector3(0.019, 0.003, -EYE_R - 0.009)
	var r_in := eye_center(l, 1.0) + Vector3(-0.019, 0.003, -EYE_R - 0.009)
	m.tube(PackedVector3Array([l_in, (l_in + r_in) * 0.5 + Vector3(0, 0.003, -0.002), r_in]), PackedFloat32Array([0.0014]), 4, c)


## The neck on the Head joint: from inside the collar up into the skull, with
## an Adam's apple on men and a shadow under the jaw.
static func neck(l: Dictionary, sk: Dictionary) -> ArrayMesh:
	var base: Vector3 = sk["neck"]
	var skull_at: Vector3 = sk["skull"]
	var m := NpcMesh.new(503, base)
	var k := float(l["neck"]) * (0.86 if bool(l["female"]) else 1.0)
	var skin := skin_color(l)
	var stubble: float = l["stubble"]
	var keys: Array[Dictionary] = [
		NpcMesh.key(base + Vector3(0, -0.07, 0.004), 0.06 * k, 0.056 * k, 0.058 * k),
		NpcMesh.key(base + Vector3(0, -0.02, 0.0), 0.054 * k, 0.05 * k, 0.054 * k),
		NpcMesh.key(base.lerp(skull_at, 0.5), 0.049 * k, 0.048 * k, 0.05 * k),
		NpcMesh.key(skull_at + Vector3(0, 0.0, 0.0), 0.05 * k, 0.05 * k, 0.052 * k),
		NpcMesh.key(skull_at + Vector3(0, 0.035, 0.01), 0.045 * k, 0.04 * k, 0.045 * k),
	]
	var male := not bool(l["female"])
	var apple_y := lerpf(base.y, skull_at.y, 0.5)
	var shape := func(p: Vector3, a: float, _u: float) -> Vector3:
		if male:
			var front := maxf(sin(a), 0.0)
			var bump := exp(-pow(p.y - apple_y, 2.0) / 0.00012) * pow(front, 6.0) * 0.007
			return p + Vector3(0, 0, -bump)
		return p
	var color := func(p: Vector3, _u: float, v: float) -> Color:
		var a := v * TAU
		var c := skin.darkened(0.04)
		var front := sin(a)
		if p.y > skull_at.y - 0.03 and front > 0.0:
			c = c.darkened(0.12 * smoothstep(skull_at.y - 0.03, skull_at.y + 0.01, p.y))
		if stubble > 0.0 and front > 0.2 and p.y > skull_at.y - 0.035:
			c = c.lerp(Color(l["beard_color"]).darkened(0.35), stubble * 0.3)
		return c
	m.grid(NpcMesh.loft_keys(keys, 2, 16, shape), color, true, false, true, true)
	return m.commit()
