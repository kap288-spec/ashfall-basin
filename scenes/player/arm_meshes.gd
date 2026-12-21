class_name ArmMeshes
extends RefCounted
## The meshes of Cal's first-person arms (FirstPersonArms), built in code and
## cached: canvas field-jacket sleeves with soft creases and a buttoned cuff,
## a knit thermal cuff under it, and bare hands with a palm, knuckles, a thumb
## and four fingers in three segments each, so they can cup and grip.
##
## Each part is built for the right arm in its own joint space: it runs from
## its joint along -Z, with +Y the outside of the arm and the back of the hand
## (palm toward -Y, thumb toward -X). `side` -1 gives the left arm's part,
## mirrored across X in the mesh itself (a mirroring node would turn the
## painterly shader's faces inside out). Colors are sRGB, drawn with MeshKit's
## painterly materials like every other prop, so they suit both art styles.

## Bone lengths (m): shoulder to elbow, elbow to wrist.
const UPPER := 0.285
const FORE := 0.255
## Finger segment lengths, index to little finger, knuckle to tip.
const FINGERS: Array = [
	[0.044, 0.025, 0.021], [0.048, 0.029, 0.023], [0.045, 0.027, 0.022], [0.035, 0.02, 0.019],
]
## Finger segment radii at their base, and at the tip.
const FINGER_R: PackedFloat32Array = [0.0107, 0.0112, 0.0105, 0.0093]
const FINGER_TIP_R: PackedFloat32Array = [0.0082, 0.0086, 0.008, 0.0072]
## Where each finger's knuckle sits on the hand (x across, z along).
const KNUCKLES: PackedVector3Array = [
	Vector3(-0.029, 0.001, -0.09), Vector3(-0.0095, 0.002, -0.095),
	Vector3(0.01, 0.001, -0.092), Vector3(0.028, -0.001, -0.084),
]
## Thumb segment lengths and radii, from the root in the heel of the palm.
const THUMB: PackedFloat32Array = [0.044, 0.032, 0.027]
const THUMB_R: PackedFloat32Array = [0.0148, 0.0118, 0.0104, 0.0086]
const THUMB_ROOT := Vector3(-0.024, -0.009, -0.016)

const JACKET := Color("6f6c4e")
const JACKET_SHADE := Color("57553c")
const CUFF := Color("615f44")
const THERMAL := Color("4a4f52")
const SKIN := Color("c4936f")
const PALM := Color("d6a88a")
const NAIL := Color("e2c0ae")
const CREASE := Color("a87a5c")


## The upper sleeve, shoulder to elbow, with a rounded elbow.
static func upper_sleeve(side: float = 1.0) -> ArrayMesh:
	return _sided("arms_upper", side, func() -> ArrayMesh:
		var m := NpcMesh.new(901)
		var rows: Array[PackedVector3Array] = []
		var steps := 9
		for i in steps + 1:
			var u := float(i) / steps
			var z := lerpf(0.04, -UPPER - 0.005, u)
			var r := lerpf(0.06, 0.052, u)
			rows.append(_cloth_ring(z, r, r * 0.94, 14, u * 3.1 + 0.4, 0.07 * (1.0 - u * 0.4)))
		m.grid(rows, _cloth_color(JACKET), true, false, true, false)
		# The elbow, where the canvas bunches over the joint.
		m.ellipsoid(MeshKit.xf(Vector3(0, 0.003, -UPPER)), Vector3(0.054, 0.053, 0.056), JACKET_SHADE.lerp(JACKET, 0.6), 7, 12)
		return m.commit())


## The forearm sleeve with its cuff, the thermal underneath and the wrist.
static func forearm_sleeve(side: float = 1.0) -> ArrayMesh:
	return _sided("arms_fore", side, func() -> ArrayMesh:
		var m := NpcMesh.new(902)
		var rows: Array[PackedVector3Array] = []
		var cuff_start := -FORE + 0.085
		var steps := 10
		for i in steps + 1:
			var u := float(i) / steps
			var z := lerpf(0.02, cuff_start, u)
			# Fuller at the elbow and bunched a little above the cuff.
			var r := lerpf(0.053, 0.047, u) + 0.003 * exp(-pow((u - 0.82) * 6.0, 2.0))
			rows.append(_cloth_ring(z, r, r * 0.92, 14, u * 4.3 + 1.7, 0.06))
		m.grid(rows, _cloth_color(JACKET), true, false, false, false)
		# The cuff band, with a button tab on the outside.
		var cuff: Array[PackedVector3Array] = []
		for z: float in [cuff_start + 0.004, cuff_start - 0.012, -FORE + 0.045, -FORE + 0.04]:
			var flare := 0.0 if z > -FORE + 0.05 else -0.004
			cuff.append(_cloth_ring(z, 0.05 + flare, 0.046 + flare, 14, 0.0, 0.0))
		m.grid(cuff, _cloth_color(CUFF), true, false, false, false)
		# Its open end turned in, dark inside.
		var lip: Array[PackedVector3Array] = [
			_cloth_ring(-FORE + 0.04, 0.046, 0.042, 14, 0.0, 0.0),
			_cloth_ring(-FORE + 0.055, 0.04, 0.036, 14, 0.0, 0.0)]
		m.grid(lip, CUFF.darkened(0.45), true, false, false, false, Callable(), true)
		m.rbox(MeshKit.xf(Vector3(0.0, 0.049, -FORE + 0.06)), Vector3(0.026, 0.008, 0.034), CUFF.darkened(0.08), 0.5)
		m.ellipsoid(MeshKit.xf(Vector3(0.0, 0.054, -FORE + 0.052)), Vector3(0.0055, 0.0025, 0.0055), Color("2e2a24"), 4, 8)
		# A seam running down the inside of the sleeve.
		var seam := PackedVector3Array()
		for i in 6:
			var z := lerpf(0.0, cuff_start, float(i) / 5.0)
			seam.append(Vector3(0.0, -lerpf(0.0525, 0.044, float(i) / 5.0), z))
		m.tube(seam, PackedFloat32Array([0.0022]), 4, JACKET_SHADE, false)
		# The thermal's knit cuff, then the wrist.
		m.tube(PackedVector3Array([Vector3(0, 0, -FORE + 0.06), Vector3(0, 0, -FORE + 0.018)]),
			PackedFloat32Array([0.033, 0.031]), 14, _knit, true, false, 0.12)
		m.tube(PackedVector3Array([Vector3(0, 0, -FORE + 0.03), Vector3(0, 0, -FORE + 0.004)]),
			PackedFloat32Array([0.0265, 0.026]), 12, SKIN, false, false, 0.2)
		return m.commit())


## The hand without its fingers: palm, heel, knuckles and the back of the
## hand, from the wrist joint to the knuckles.
static func palm(side: float = 1.0) -> ArrayMesh:
	return _sided("arms_palm", side, func() -> ArrayMesh:
		var m := NpcMesh.new(903)
		# Rings along the hand: [z, width, thickness, shift toward the palm].
		var spec := [[0.014, 0.05, 0.034, 0.0], [0.0, 0.055, 0.034, 0.0], [-0.02, 0.066, 0.031, 0.002],
			[-0.045, 0.077, 0.028, 0.002], [-0.07, 0.082, 0.025, 0.001], [-0.087, 0.081, 0.022, 0.0],
			[-0.097, 0.072, 0.018, 0.001]]
		var rows: Array[PackedVector3Array] = []
		for p: Array in spec:
			rows.append(_hand_ring(float(p[0]), float(p[1]), float(p[2]), float(p[3]), 18))
		m.grid(rows, _skin_color, true, false, true, true)
		# The thumb's ball and the heel under the little finger.
		m.ellipsoid(MeshKit.xf(Vector3(-0.02, -0.011, -0.026), Vector3(0, 12, 0)), Vector3(0.019, 0.011, 0.03), _skin_color, 7, 12)
		m.ellipsoid(MeshKit.xf(Vector3(0.024, -0.009, -0.03)), Vector3(0.014, 0.009, 0.03), _skin_color, 6, 10)
		# Knuckles standing up on the back of the hand, and the tendons to them.
		for i in 4:
			var k := KNUCKLES[i]
			m.ellipsoid(MeshKit.xf(k + Vector3(0, 0.006, 0.003)), Vector3(0.0105, 0.0085, 0.011), _skin_color, 6, 10)
			m.tube(PackedVector3Array([Vector3(k.x * 0.45, 0.0128, -0.012), Vector3(k.x * 0.85, 0.0108, -0.06), k + Vector3(0, 0.008, 0.006)]),
				PackedFloat32Array([0.0018, 0.0021, 0.0016]), 5, SKIN.lightened(0.02), false)
		return m.commit())


## One finger segment (0 nearest the palm, 2 the tip with its nail).
static func phalanx(finger: int, segment: int, side: float = 1.0) -> ArrayMesh:
	return _sided("arms_finger_%d_%d" % [finger, segment], side, func() -> ArrayMesh:
		var length := float(FINGERS[finger][segment])
		var r0 := lerpf(FINGER_R[finger], FINGER_TIP_R[finger], segment / 3.0)
		var r1 := lerpf(FINGER_R[finger], FINGER_TIP_R[finger], (segment + 1) / 3.0)
		return _segment(910 + finger * 3 + segment, length, r0, r1, segment == 2))


## One thumb segment (0 the root in the heel of the palm, 2 the tip).
static func thumb_segment(segment: int, side: float = 1.0) -> ArrayMesh:
	return _sided("arms_thumb_%d" % segment, side, func() -> ArrayMesh:
		return _segment(930 + segment, THUMB[segment], THUMB_R[segment], THUMB_R[segment + 1], segment == 2))


## Water held in cupped hands: a shallow lens of it.
static func cupped_water() -> ArrayMesh:
	return PropKit.mesh("arms_water", func() -> ArrayMesh:
		var k := MeshKit.new(940)
		k.color_jitter = 0.0
		k.use(MeshKit.CLEAR)
		k.blob(MeshKit.xf(Vector3.ZERO), Vector3(0.05, 0.008, 0.045), Color(0.72, 0.8, 0.84, 0.45), 2)
		return k.commit())


# --- Shapes ---------------------------------------------------------------------

## The cached right-arm part `key` built by `build`, or its mirror image for
## the left arm (side < 0).
static func _sided(key: String, side: float, build: Callable) -> ArrayMesh:
	var right := PropKit.mesh(key, build)
	if side > 0.0:
		return right
	return PropKit.mesh(key + "_left", func() -> ArrayMesh: return _mirror(right))


## `mesh` mirrored across X: points and normals flipped, triangles rewound.
static func _mirror(mesh: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for k in verts.size():
			verts[k].x = -verts[k].x
		for k in normals.size():
			normals[k].x = -normals[k].x
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		if arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			for k in range(0, tangents.size(), 4):
				tangents[k] = -tangents[k]
				tangents[k + 3] = -tangents[k + 3]
			arrays[Mesh.ARRAY_TANGENT] = tangents
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices is PackedInt32Array:
			var idx: PackedInt32Array = indices
			for k in range(0, idx.size(), 3):
				var b := idx[k + 1]
				idx[k + 1] = idx[k + 2]
				idx[k + 2] = b
			arrays[Mesh.ARRAY_INDEX] = idx
		else:
			# Unindexed: swap the second and third corner of every triangle.
			for key: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
				var data: Variant = arrays[key]
				if data == null:
					continue
				for k in range(0, verts.size(), 3):
					var b: Variant = data[k + 1]
					data[k + 1] = data[k + 2]
					data[k + 2] = b
				arrays[key] = data
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(i))
	return out

## A segment from its joint along -Z: a rounded knuckle behind the joint
## that the segment before it runs into, so a bent finger stays whole, a
## gently waisted shaft and (for a tip) a rounded pad and a nail.
static func _segment(seed_value: int, length: float, r0: float, r1: float, tip: bool) -> ArrayMesh:
	var m := NpcMesh.new(seed_value)
	var path := PackedVector3Array([Vector3(0, 0, r0 * 0.75), Vector3(0, 0, r0 * 0.2), Vector3(0, 0, -length * 0.5),
		Vector3(0, 0, -length)])
	var radii := PackedFloat32Array([r0 * 0.72, r0 * 1.0, (r0 + r1) * 0.48, r1])
	if tip:
		path.append_array([Vector3(0, -r1 * 0.1, -length - r1 * 0.55), Vector3(0, -r1 * 0.2, -length - r1 * 0.95)])
		radii.append_array([r1 * 0.82, r1 * 0.3])
	else:
		path.append(Vector3(0, 0, -length - r1 * 0.55))
		radii.append(r1 * 0.85)
	m.tube(NpcMesh.spline(path, 2), NpcMesh.spline_radii(radii, 2), 10, _finger_color, true, false, 0.14)
	if tip:
		m.ellipsoid(MeshKit.xf(Vector3(0, r1 * 0.78, -length - r1 * 0.15), Vector3(-8, 0, 0)), Vector3(r1 * 0.72, r1 * 0.16, r1 * 1.05), NAIL, 4, 10)
	return m.commit()


## A ring of cloth around the Z axis at z: an ellipse (rx across, ry up)
## pushed in and out in soft folds whose pattern turns with `phase`.
static func _cloth_ring(z: float, rx: float, ry: float, n: int, phase: float, fold: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	ring.resize(n)
	for i in n:
		var a := TAU * float(i) / float(n)
		var f := 1.0 + fold * (0.55 * sin(a * 3.0 + phase) + 0.45 * sin(a * 5.0 - phase * 1.7)) * 0.5
		ring[i] = Vector3(cos(a) * rx * f, sin(a) * ry * f, z)
	return ring


## A ring across the hand: a rounded slab `width` wide and `thick` thick, its
## back domed and the palm flatter, shifted `drop` toward the palm.
static func _hand_ring(z: float, width: float, thick: float, drop: float, n: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	ring.resize(n)
	for i in n:
		var a := TAU * float(i) / float(n)
		var c := cos(a)
		var s := sin(a)
		var x := signf(c) * pow(absf(c), 0.55) * width * 0.5
		var y := signf(s) * pow(absf(s), 0.75 if s > 0.0 else 0.6) * thick * 0.5
		ring[i] = Vector3(x, y - drop, z)
	return ring


## Canvas: a touch lighter on top, darker in the creases underneath.
static func _cloth_color(base: Color) -> Callable:
	return func(p: Vector3, _u: float, _v: float) -> Color:
		var up := clampf(p.y / 0.05, -1.0, 1.0)
		var c := base.lightened(0.05 * maxf(up, 0.0)).darkened(0.12 * maxf(-up, 0.0))
		var n := NpcMesh.noise3(p * 60.0)
		return c.darkened(0.06 * n)


static func _knit(p: Vector3, _u: float, v: float) -> Color:
	return THERMAL.darkened(0.12 if int(floor(v * 28.0)) % 2 == 0 else 0.0).lightened(0.03 * clampf(p.y / 0.03, 0.0, 1.0))


## Skin: the back of the hand, a warmer, lighter palm.
static func _skin_color(p: Vector3, _u: float, _v: float) -> Color:
	var palm_side := smoothstep(0.002, -0.01, p.y)
	return SKIN.lerp(PALM, palm_side * 0.75).darkened(0.04 * NpcMesh.noise3(p * 90.0))


static func _finger_color(p: Vector3, _u: float, _v: float) -> Color:
	var palm_side := smoothstep(0.001, -0.006, p.y)
	return SKIN.lerp(PALM, palm_side * 0.7)
