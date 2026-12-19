class_name PropsRemains
extends RefCounted
## Dead animals and other grim finds: bait pile, elk carcass, cougar-cached
## deer, dead wolves, the frozen elk, a skeleton and a blood trail. Gore is
## kept restrained: dark reds and browns, pale ribs, no detail.

const BONE := Color("ddd2b6")
const BONE_OLD := Color("b9aa88")
const MEAT := Color("5e2420")
const MEAT_DARK := Color("3e1a18")
const HIDE := Color("6e4a32")
const ELK := Color("a87c52")
const ELK_DARK := Color("4e3a2a")
const ELK_RUMP := Color("d8c098")
const ANTLER := Color("cbb894")
const WOLF := Color("8c8984")
const WOLF_DARK := Color("54504c")
const WOLF_BELLY := Color("bcb4a6")
const SNOW := Color("e8eef3")
const SNOW_SHADE := Color("c6d4e0")
const DIRT := Color("5c4530")
const NEEDLES := Color("9a6a3a")
const BLOOD := Color("5a1612")


# --- bait pile ---------------------------------------------------------------

## Heap of meat scraps, hide and bones, about 1.6 m across.
static func bait_pile() -> Node3D:
	var root := PropKit.root("bait_pile")
	PropKit.add_mesh(root, PropKit.mesh("bait_pile", _bait_pile_mesh))
	var sb := PropKit.body(root)
	PropKit.cylinder(sb, Vector3.ZERO, 0.65, 0.4)
	return root


static func _bait_pile_mesh() -> ArrayMesh:
	var k := MeshKit.new(31)
	k.blob(MeshKit.xf(Vector3(0, 0.0, 0)), Vector3(0.75, 0.32, 0.65), Color("4a2e22"), 2, 0.18, true, 0.0)
	var colors := [MEAT, MEAT_DARK, HIDE, Color("6e3a2c"), Color("3a2a22")]
	for i in 11:
		var a := k.rng.randf() * TAU
		var r := k.rng.randf_range(0.0, 0.55)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r * 0.85)
		p.y = 0.3 * (1.0 - r / 0.75) + 0.02
		var c: Color = colors[i % colors.size()]
		k.blob(MeshKit.xf(p, Vector3(0, k.rng.randf() * 180, 0)),
			Vector3(k.rng.randf_range(0.14, 0.24), k.rng.randf_range(0.07, 0.12), k.rng.randf_range(0.1, 0.18)), c, 1, 0.2, true)
	for i in 6:
		var a := k.rng.randf() * TAU
		var p := Vector3(cos(a) * 0.45, 0.12, sin(a) * 0.4)
		var dir := Vector3(cos(a + 1.2), k.rng.randf_range(0.1, 0.5), sin(a + 1.2)).normalized()
		add_bone(k, p - dir * 0.2, p + dir * 0.22, 0.025, BONE_OLD)
	# A strip of hide draped over the side.
	k.use(MeshKit.CLOTH).flat(MeshKit.xf(Vector3(-0.4, 0.18, 0.2), Vector3(0, 30, -25)), k.splotch(0.3, 8, 0.3), HIDE)
	return k.commit()


## A long bone with knobbed ends from `a` to `b`.
static func add_bone(k: MeshKit, a: Vector3, b: Vector3, r: float, color: Color) -> void:
	k.cyl_between(a, b, r, r * 0.85, 6, color, false)
	k.blob(MeshKit.xf(a), Vector3(r * 1.7, r * 1.5, r * 1.7), color, 0)
	k.blob(MeshKit.xf(b), Vector3(r * 1.5, r * 1.4, r * 1.5), color, 0)


# --- elk ---------------------------------------------------------------------

## Bull elk lying on its side, the ribcage opened and partly eaten. About
## 2.8 m long (head toward +X, legs toward -Z).
static func elk_carcass() -> Node3D:
	var root := PropKit.root("elk_carcass")
	PropKit.add_mesh(root, PropKit.mesh("elk_carcass", _elk_carcass_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0.1, 0.4, 0.05)), Vector3(2.4, 0.8, 1.0))
	return root


static func _elk_carcass_mesh() -> ArrayMesh:
	var k := MeshKit.new(32)
	add_lying_elk(k, Transform3D.IDENTITY, false)
	return k.commit()


## An elk on its side: body, neck and head on the ground with antlers, legs
## stretched toward -Z, an opened ribcage on top. `frozen` frosts it.
static func add_lying_elk(k: MeshKit, t: Transform3D, frozen: bool) -> void:
	var body_c := ELK.lerp(SNOW_SHADE, 0.25) if frozen else ELK
	var dark := ELK_DARK.lerp(SNOW_SHADE, 0.15) if frozen else ELK_DARK
	k.blob(t * MeshKit.xf(Vector3(0, 0.36, 0.05)), Vector3(1.0, 0.36, 0.48), body_c, 2)
	k.blob(t * MeshKit.xf(Vector3(-0.85, 0.32, 0.05)), Vector3(0.32, 0.3, 0.4), ELK_RUMP, 1)
	# Neck and head.
	k.cyl_between(t * Vector3(0.75, 0.36, 0.05), t * Vector3(1.35, 0.25, -0.08), 0.3, 0.17, 8, dark)
	var head := t * MeshKit.xf(Vector3(1.6, 0.18, -0.15), Vector3(0, 20, -8))
	k.blob(head, Vector3(0.3, 0.13, 0.12), dark.lightened(0.1), 1)
	k.blob(head * MeshKit.xf(Vector3(0.26, -0.02, 0)), Vector3(0.09, 0.08, 0.08), Color("2e2420"), 1)
	k.blob(head * MeshKit.xf(Vector3(-0.15, 0.1, -0.05), Vector3(0, 0, 35)), Vector3(0.1, 0.03, 0.05), dark, 0)
	add_antlers(k, head * MeshKit.xf(Vector3(-0.05, 0.08, 0.0)), ANTLER.lerp(SNOW, 0.3) if frozen else ANTLER)
	# Legs toward -Z, a little bent.
	var hips := [Vector3(-0.75, 0.3, -0.25), Vector3(-0.55, 0.22, -0.3), Vector3(0.55, 0.28, -0.25), Vector3(0.75, 0.2, -0.3)]
	for i in hips.size():
		var hip: Vector3 = hips[i]
		var knee := hip + Vector3(0.12 * (1 if i % 2 == 0 else -1), -0.08, -0.45)
		var foot := knee + Vector3(-0.08, -0.08, -0.5)
		foot.y = maxf(foot.y, 0.05)
		k.cyl_between(t * hip, t * knee, 0.09, 0.055, 6, dark)
		k.cyl_between(t * knee, t * foot, 0.045, 0.035, 6, dark)
		k.blob(t * MeshKit.xf(foot + Vector3(0, 0, -0.04)), Vector3(0.04, 0.05, 0.06), Color("1e1a18"), 0)
	add_open_ribs(k, t * MeshKit.xf(Vector3(0.1, 0.66, 0.0)), 0.42, 0.3)


## Elk antlers: two swept-back main beams with forward-curving tines, rising
## from the top of the skull at t (snout along t's +X).
static func add_antlers(k: MeshKit, t: Transform3D, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for i in 6:
			var s := float(i) / 5.0
			pts.append(t * Vector3(-0.15 - 0.6 * s, 0.03 + 0.75 * sin(s * 1.9), side * (0.07 + 0.32 * s)))
		k.tube(pts, 0.035, 5, color, true, 0.015)
		for j in range(1, 5):
			var base := pts[j]
			var lean := 0.3 - j * 0.04
			var tip := base + t.basis * Vector3(0.2 + j * 0.02, lean, side * 0.06 * (j % 2))
			k.cyl_between(base, tip, 0.024, 0.006, 5, color, false)


## An opened belly: a dark hollow with pale ribs arching over it.
static func add_open_ribs(k: MeshKit, t: Transform3D, half_len: float, half_width: float) -> void:
	k.blob(t * MeshKit.xf(Vector3(0, -0.05, 0)), Vector3(half_len, 0.12, half_width), MEAT_DARK, 1, 0.1, true)
	k.blob(t * MeshKit.xf(Vector3(0.1, 0.0, 0.05)), Vector3(half_len * 0.5, 0.09, half_width * 0.6), MEAT, 1, 0.15, true)
	for i in 7:
		var x := -half_len * 0.8 + i * half_len * 1.6 / 6.0
		var pts := PackedVector3Array()
		for j in 7:
			var a := PI * j / 6.0
			pts.append(t * Vector3(x + 0.03 * sin(a * 2.0), sin(a) * 0.12 - 0.04, -cos(a) * half_width * 0.95))
		k.tube(pts, 0.018, 4, BONE)


# --- deer cache --------------------------------------------------------------

## Deer carcass half-buried under dirt, needles and sticks (a cougar cache),
## a hind leg and an ear showing. About 1.8 x 1.2 m.
static func deer_cache() -> Node3D:
	var root := PropKit.root("deer_cache")
	PropKit.add_mesh(root, PropKit.mesh("deer_cache", _deer_cache_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.18, 0)), Vector3(1.6, 0.36, 1.0))
	return root


static func _deer_cache_mesh() -> ArrayMesh:
	var k := MeshKit.new(33)
	var deer := Color("8a6e52")
	# The deer under the mound, peeking out at the ends.
	k.blob(MeshKit.xf(Vector3(0.1, 0.12, 0)), Vector3(0.7, 0.24, 0.32), deer, 1)
	k.cyl_between(Vector3(-0.5, 0.2, -0.05), Vector3(-0.95, 0.42, -0.35), 0.06, 0.04, 6, deer.darkened(0.1))
	k.cyl_between(Vector3(-0.95, 0.42, -0.35), Vector3(-1.15, 0.38, -0.6), 0.035, 0.03, 6, deer.darkened(0.2))
	k.blob(MeshKit.xf(Vector3(-1.17, 0.37, -0.64)), Vector3(0.035, 0.045, 0.05), Color("1e1a18"), 0)
	k.blob(MeshKit.xf(Vector3(0.85, 0.2, 0.1), Vector3(0, 0, 30)), Vector3(0.1, 0.04, 0.05), deer.darkened(0.15), 1)
	k.blob(MeshKit.xf(Vector3(0.78, 0.08, -0.12)), Vector3(0.14, 0.08, 0.1), deer.darkened(0.05), 1)
	# The mound of scraped-up dirt and needles.
	k.blob(MeshKit.xf(Vector3(0, 0.0, 0)), Vector3(0.85, 0.3, 0.55), DIRT, 2, 0.14, true, 0.0)
	k.blob(MeshKit.xf(Vector3(-0.25, 0.08, 0.1)), Vector3(0.5, 0.24, 0.38), NEEDLES, 1, 0.2, true, -0.2)
	k.blob(MeshKit.xf(Vector3(0.3, 0.06, -0.05)), Vector3(0.45, 0.22, 0.36), Color("7a5232"), 1, 0.2, true, -0.2)
	for i in 9:
		var a := k.rng.randf() * TAU
		var c := Vector3(k.rng.randf_range(-0.6, 0.6), 0.0, k.rng.randf_range(-0.35, 0.35))
		var len := k.rng.randf_range(0.4, 0.9)
		var d := Vector3(cos(a), 0, sin(a)) * len * 0.5
		var h := 0.3 * (1.0 - absf(c.x) / 0.9) * (1.0 - absf(c.z) / 0.6) + 0.04
		k.cyl_between(c - d + Vector3(0, h * 0.6, 0), c + d + Vector3(0, h, 0), 0.018, 0.012, 5, Color("4a3626"), false)
	for i in 6:
		var p := Vector3(k.rng.randf_range(-1.1, 1.1), 0.01, k.rng.randf_range(-0.8, 0.8))
		k.flat(MeshKit.xf(p), k.splotch(k.rng.randf_range(0.15, 0.3), 7), NEEDLES.darkened(0.1))
	return k.commit()


# --- wolves ------------------------------------------------------------------

## Three dead gray wolves dumped together, about 2.2 x 1.8 m.
static func wolf_carcasses() -> Node3D:
	var root := PropKit.root("wolf_carcasses")
	PropKit.add_mesh(root, PropKit.mesh("wolf_carcasses", _wolves_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.22, 0)), Vector3(2.0, 0.44, 1.5))
	return root


static func _wolves_mesh() -> ArrayMesh:
	var k := MeshKit.new(34)
	add_wolf(k, MeshKit.xf(Vector3(-0.1, 0, 0.55), Vector3(0, 6, 0)), WOLF)
	add_wolf(k, MeshKit.xf(Vector3(0.1, 0, -0.05), Vector3(0, -4, 0)), Color("9a9284"))
	add_wolf(k, MeshKit.xf(Vector3(-0.2, 0, -0.75), Vector3(0, 172, 0)), Color("6e6b66"))
	return k.commit()


## A dead wolf lying on its side: head toward +X, legs toward -Z.
static func add_wolf(k: MeshKit, t: Transform3D, coat: Color) -> void:
	var dark := coat.darkened(0.35)
	k.blob(t * MeshKit.xf(Vector3(0, 0.17, 0.02)), Vector3(0.52, 0.17, 0.22), coat, 1)
	k.blob(t * MeshKit.xf(Vector3(0.05, 0.25, 0.12)), Vector3(0.42, 0.1, 0.14), dark, 1)
	k.blob(t * MeshKit.xf(Vector3(0.0, 0.1, -0.12)), Vector3(0.38, 0.08, 0.1), WOLF_BELLY, 1)
	k.blob(t * MeshKit.xf(Vector3(0.48, 0.17, 0.03)), Vector3(0.2, 0.17, 0.2), coat.lightened(0.05), 1)
	var head := t * MeshKit.xf(Vector3(0.72, 0.12, -0.02), Vector3(0, 0, -5))
	k.blob(head, Vector3(0.14, 0.1, 0.11), coat, 1)
	k.cyl_between(head * Vector3(0.08, -0.02, 0), head * Vector3(0.27, -0.04, 0), 0.06, 0.03, 6, coat.lightened(0.1))
	k.blob(head * MeshKit.xf(Vector3(0.27, -0.03, 0)), Vector3(0.025, 0.022, 0.025), Color("1a1818"), 0)
	for ez: float in [-0.05, 0.05]:
		k.cyl_between(head * Vector3(-0.04, 0.07, ez), head * Vector3(-0.12, 0.17, ez * 1.6), 0.045, 0.005, 4, dark, false)
	k.blob(head * MeshKit.xf(Vector3(0.08, 0.02, -0.095)), Vector3(0.018, 0.008, 0.01), Color("1a1818"), 0)
	for x: float in [-0.36, -0.3, 0.32, 0.4]:
		var hip := Vector3(x, 0.12, -0.12)
		var foot := Vector3(x + 0.08, 0.04, -0.62)
		k.cyl_between(t * hip, t * foot, 0.045, 0.025, 5, coat.darkened(0.1))
		k.blob(t * MeshKit.xf(foot + Vector3(0, 0, -0.03)), Vector3(0.03, 0.025, 0.04), dark, 0)
	k.tube(PackedVector3Array([t * Vector3(-0.48, 0.2, 0.02), t * Vector3(-0.7, 0.13, -0.04),
		t * Vector3(-0.88, 0.08, -0.1), t * Vector3(-1.0, 0.06, -0.14)]), 0.075, 6, dark, true, 0.025)


# --- frozen elk --------------------------------------------------------------

## Elk frozen and half buried in a snow drift, head and antlers up, a leg
## sticking out stiff, a dark torn patch on the flank. About 3 x 2 m.
static func snowed_elk() -> Node3D:
	var root := PropKit.root("snowed_elk")
	PropKit.add_mesh(root, PropKit.mesh("snowed_elk", _snowed_elk_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.35, 0)), Vector3(2.6, 0.7, 1.6))
	return root


static func _snowed_elk_mesh() -> ArrayMesh:
	var k := MeshKit.new(35)
	var frosty := ELK.lerp(SNOW_SHADE, 0.3)
	k.blob(MeshKit.xf(Vector3(0, 0.3, 0.05)), Vector3(1.0, 0.42, 0.45), frosty, 2)
	k.cyl_between(Vector3(0.75, 0.45, 0.0), Vector3(1.2, 0.8, -0.1), 0.26, 0.17, 8, ELK_DARK.lerp(SNOW_SHADE, 0.2))
	var head := MeshKit.xf(Vector3(1.42, 0.78, -0.13), Vector3(0, 15, -22))
	k.blob(head, Vector3(0.3, 0.13, 0.12), ELK_DARK.lerp(SNOW_SHADE, 0.25), 1)
	k.blob(head * MeshKit.xf(Vector3(0.26, -0.02, 0)), Vector3(0.09, 0.08, 0.08), Color("3a3230"), 1)
	add_antlers(k, head * MeshKit.xf(Vector3(-0.05, 0.08, 0.0)), ANTLER.lerp(SNOW, 0.35))
	k.cyl_between(Vector3(0.5, 0.35, -0.3), Vector3(0.75, 0.5, -0.95), 0.06, 0.04, 6, ELK_DARK.lerp(SNOW_SHADE, 0.2))
	k.cyl_between(Vector3(0.75, 0.5, -0.95), Vector3(0.85, 0.42, -1.3), 0.04, 0.03, 6, ELK_DARK.lerp(SNOW_SHADE, 0.2))
	add_open_ribs(k, MeshKit.xf(Vector3(-0.2, 0.68, 0.05)), 0.32, 0.24)
	# The drift: a big lumpy mound burying the lower half, snow caps on top.
	k.blob(MeshKit.xf(Vector3(-0.1, 0.0, 0.1)), Vector3(1.5, 0.42, 0.95), SNOW, 2, 0.1, true, 0.0)
	k.blob(MeshKit.xf(Vector3(-0.9, 0.0, -0.4)), Vector3(0.7, 0.3, 0.6), SNOW_SHADE.lightened(0.3), 1, 0.12, true, 0.0)
	k.blob(MeshKit.xf(Vector3(0.4, 0.62, 0.2)), Vector3(0.35, 0.07, 0.22), SNOW, 1, 0.1)
	k.blob(MeshKit.xf(Vector3(1.0, 0.65, 0.05)), Vector3(0.15, 0.05, 0.12), SNOW, 0)
	for i in 5:
		var p := Vector3(k.rng.randf_range(-1.2, 1.4), 0.01, k.rng.randf_range(-1.2, -0.7))
		k.flat(MeshKit.xf(p), k.splotch(0.08, 6), Color("6a2622"))
	return k.commit()


# --- skeleton ----------------------------------------------------------------

## An old human skeleton lying on its back in rags, head toward -Z, about
## 1.75 m long.
static func skeleton() -> Node3D:
	var root := PropKit.root("skeleton")
	PropKit.add_mesh(root, PropKit.mesh("skeleton", _skeleton_mesh))
	return root


static func _skeleton_mesh() -> ArrayMesh:
	var k := MeshKit.new(36)
	# Skull, face up.
	var skull := MeshKit.xf(Vector3(0, 0.085, -0.78))
	k.blob(skull, Vector3(0.075, 0.08, 0.1), BONE, 1)
	k.blob(skull * MeshKit.xf(Vector3(0, -0.02, -0.08)), Vector3(0.055, 0.05, 0.05), BONE.darkened(0.04), 1)
	for sx: float in [-0.03, 0.03]:
		k.blob(skull * MeshKit.xf(Vector3(sx, 0.045, -0.07)), Vector3(0.02, 0.012, 0.022), Color("2a2420"), 0)
	k.blob(skull * MeshKit.xf(Vector3(0, 0.03, -0.11)), Vector3(0.01, 0.008, 0.012), Color("2a2420"), 0)
	k.box(skull * MeshKit.xf(Vector3(0, 0.0, -0.125)), Vector3(0.06, 0.02, 0.01), BONE_OLD)
	# Spine, ribs and pelvis.
	for i in 12:
		var z := -0.66 + i * 0.055
		k.box(MeshKit.xf(Vector3(0, 0.035, z)), Vector3(0.035, 0.03, 0.04), BONE_OLD)
	for i in 6:
		var z := -0.58 + i * 0.05
		var w := 0.14 - absf(i - 2.5) * 0.01
		var pts := PackedVector3Array()
		for j in 9:
			var a := PI * j / 8.0
			pts.append(Vector3(-cos(a) * w, 0.04 + sin(a) * 0.1, z + sin(a) * 0.02))
		k.tube(pts, 0.008, 4, BONE)
	k.blob(MeshKit.xf(Vector3(0, 0.05, 0.02)), Vector3(0.14, 0.05, 0.08), BONE_OLD, 1)
	for sx: float in [-1.0, 1.0]:
		var shoulder := Vector3(sx * 0.17, 0.05, -0.6)
		var elbow := Vector3(sx * 0.22, 0.03, -0.32)
		var wrist := Vector3(sx * 0.18, 0.03, -0.08)
		add_bone(k, shoulder, elbow, 0.014, BONE)
		add_bone(k, elbow, wrist, 0.011, BONE)
		k.blob(MeshKit.xf(wrist + Vector3(0, 0, 0.05)), Vector3(0.03, 0.012, 0.05), BONE_OLD, 0)
		var hip := Vector3(sx * 0.09, 0.05, 0.08)
		var knee := Vector3(sx * 0.12, 0.05, 0.5)
		var ankle := Vector3(sx * 0.13, 0.04, 0.88)
		add_bone(k, hip, knee, 0.018, BONE)
		add_bone(k, knee, ankle, 0.015, BONE)
		k.box(MeshKit.xf(ankle + Vector3(0, 0.06, 0.08), Vector3(-10, sx * 10, 0)), Vector3(0.1, 0.12, 0.26), Color("3a2c22"))
	# Rags over the chest and legs.
	k.use(MeshKit.CLOTH)
	k.flat(MeshKit.xf(Vector3(0.02, 0.1, -0.45)), _rag(k, 0.24, 0.3), Color("6a5e4a"))
	k.flat(MeshKit.xf(Vector3(-0.1, 0.07, 0.35), Vector3(0, 0, 4)), _rag(k, 0.12, 0.35), Color("4a4438"))
	k.flat(MeshKit.xf(Vector3(0.12, 0.07, 0.42), Vector3(0, 0, -4)), _rag(k, 0.1, 0.3), Color("4a4438"))
	return k.commit()


## A torn rectangle of cloth: half-sizes `hx` by `hz`, ragged edges.
static func _rag(k: MeshKit, hx: float, hz: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := 14
	for i in n:
		var a := TAU * i / n
		var d := Vector2(cos(a), sin(a))
		var s := 1.0 / maxf(absf(d.x) / hx, absf(d.y) / hz)
		out.append(d * s * k.rng.randf_range(0.7, 1.05))
	return out


# --- blood trail -------------------------------------------------------------

static var _splat_texture: ImageTexture


## A trail of dark red splotches about 4 m long, from the origin toward -Z.
## Uses Decals so it follows uneven ground.
static func blood_trail() -> Node3D:
	var root := PropKit.root("blood_trail")
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var count := 11
	for i in count:
		var z := -4.0 * float(i) / float(count - 1)
		var size := rng.randf_range(0.18, 0.42) * (1.2 if i % 4 == 0 else 0.8)
		var decal := Decal.new()
		decal.name = "Splotch%d" % i
		decal.texture_albedo = _splat()
		decal.modulate = Color("5c0e0a").lerp(Color("3a0806"), rng.randf())
		decal.size = Vector3(size, 1.6, size * rng.randf_range(0.8, 1.5))
		decal.position = Vector3(rng.randf_range(-0.25, 0.25) + sin(z * 1.3) * 0.2, 0.0, z)
		decal.rotation.y = rng.randf() * TAU
		decal.upper_fade = 0.2
		decal.lower_fade = 0.2
		decal.normal_fade = 0.3
		root.add_child(decal)
	return root


## A soft-edged irregular splat, white on transparent, tinted by each decal.
static func _splat() -> ImageTexture:
	if _splat_texture != null:
		return _splat_texture
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.09
	for y in size:
		for x in size:
			var p := Vector2(x - size * 0.5, y - size * 0.5) / (size * 0.5)
			var r := p.length() + noise.get_noise_2d(x, y) * 0.45
			var drops := 0.0
			for d in 4:
				var c := Vector2(cos(d * 1.9), sin(d * 1.9)) * 0.78
				drops = maxf(drops, 1.0 - (p - c).length() / 0.12)
			var a := clampf((0.62 - r) * 8.0, 0.0, 1.0)
			a = maxf(a, clampf(drops * 4.0, 0.0, 1.0))
			img.set_pixel(x, y, Color(1, 1, 1, a * 0.92))
	img.generate_mipmaps()
	_splat_texture = ImageTexture.create_from_image(img)
	return _splat_texture
