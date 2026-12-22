class_name PropsBaitPile
extends RefCounted
## A poacher's bait pile, day 4's set piece (and day 11's second site): elk
## quarters dragged in along two drag marks and heaped on blood-soaked,
## bear-churned ground. A hindquarter on top with its leg in the air, a
## half-eaten one at the back where the bear feeds, a slab of ribs, a gut
## pile, a hide flap, fresh-cut boughs the bear has pulled half off, gnawed
## bones, stale bread and spilled dog kibble, maggots in the meat and flies
## over it (seen, never heard). The heap is about 2 m across, 5 m with what
## lies strewn round it; its front, where the bag lies, faces -Z.
##
## Anchors (Marker3D "Anchor_<name>", for the Spawner's "near" + "anchor"):
## - feed: behind the heap, facing it: where an animal feeding on it stands.
##   The grizzly's torso reaches about 1.05 m ahead of where it stands, so
##   it stands clear of the heap's collider with its muzzle in the meat.
## - bag: on the heap's front slope, tilted with it: a bag lying on the meat.
## - collar, shell: on the ground in front, clear of the heap.
##
## The root has the meta "follow_slope", so the Spawner tilts it to the
## ground under it. The ground stains are Decals, so they lie on uneven
## ground; they don't stain the heap itself, whose mesh is on render layer 2.

const HEAP := Vector3(1.05, 0.3, 0.85)
const COLLIDER_RADIUS := 0.85
const FEED_DISTANCE := 2.15
## Where the bag lies on the heap (x, z), and how it is turned.
const BAG_SPOT := Vector2(-0.32, -0.5)
const BAG_YAW := -14.0
const COLLAR_SPOT := Vector3(1.5, 0.0, -1.45)
const SHELL_SPOT := Vector3(-1.75, 0.0, -2.05)
## Render layer 2 only: the stain decals project on everything else.
const MESH_LAYERS := 2
const STAIN_MASK := 0xFFFFF & ~MESH_LAYERS

const SOIL := Color("3a2018")
const SOIL_DRY := Color("4e3424")
const NEEDLES := Color("6e4a2a")
const HIDE := Color("94683f")
const HIDE_DARK := Color("634530")
const RUMP := Color("cfb68c")
const LEG := Color("6b4e36")
const HOOF := Color("1e1a17")
const MEAT := Color("8e2a22")
const MEAT_DARK := Color("521814")
const ROT := Color("5f5b3e")
const FAT := Color("dccaa6")
const BONE := Color("e6dcc2")
const BONE_STAINED := Color("c8a48c")
const PAUNCH := Color("6f725a")
const GUT := Color("a57c72")
const GUT_DARK := Color("85584f")
const LIVER := Color("4a1618")
const LUNG := Color("bd736c")
const FLESH_SIDE := Color("b88472")
const BOUGH := Color("2f4a2a")
const BOUGH_STEM := Color("5a3e28")
const CRUST := Color("b37a3c")
const CRUMB := Color("e9dab6")
const KIBBLE := Color("6e4224")
const MAGGOT := Color("efe7cf")
const FLY := Color("141312")

static var _soak_texture: ImageTexture
static var _drag_texture: ImageTexture
static var _fly_mesh: QuadMesh
static var _fly_process: ParticleProcessMaterial


static func build() -> Node3D:
	var root := PropKit.root("bait_pile")
	var mesh := PropKit.add_mesh(root, PropKit.mesh("bait_pile", _mesh))
	mesh.layers = MESH_LAYERS
	var sb := PropKit.body(root)
	PropKit.cylinder(sb, Vector3(0.0, -0.15, 0.0), COLLIDER_RADIUS, 0.68)
	_add_stains(root)
	root.add_child(_flies())
	PropKit.marker(root, "Anchor_feed", Vector3(0.0, 0.0, FEED_DISTANCE))
	var bag := PropKit.marker(root, "Anchor_bag", Vector3.ZERO)
	bag.transform = on_slope(BAG_SPOT.x, BAG_SPOT.y, BAG_YAW)
	PropKit.marker(root, "Anchor_collar", COLLAR_SPOT, 35.0)
	PropKit.marker(root, "Anchor_shell", SHELL_SPOT, -70.0)
	root.set_meta(&"follow_slope", true)
	return root


# --- The heap's shape ---------------------------------------------------------

## Height of the dirt mound under everything at (x, z); 0 off the mound.
static func heap_height(x: float, z: float) -> float:
	var q := 1.0 - (x / HEAP.x) * (x / HEAP.x) - (z / HEAP.z) * (z / HEAP.z)
	return HEAP.y * sqrt(maxf(q, 0.0))


## The mound's surface normal at (x, z).
static func heap_normal(x: float, z: float) -> Vector3:
	var y := heap_height(x, z)
	if y <= 0.0:
		return Vector3.UP
	return Vector3(x / (HEAP.x * HEAP.x), y / (HEAP.y * HEAP.y), z / (HEAP.z * HEAP.z)).normalized()


## A spot lying on the mound at (x, z), tilted with it and turned `yaw_deg`,
## `sink` into it.
static func on_slope(x: float, z: float, yaw_deg: float, sink: float = 0.015) -> Transform3D:
	var tilt := Basis(Quaternion(Vector3.UP, heap_normal(x, z)))
	return Transform3D(tilt * Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(x, heap_height(x, z) - sink, z))


static func _on_heap(x: float, z: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, heap_height(x, z) + lift, z)


## A basis whose +X runs along `axis`, its +Y as near `up` as it can be.
static func _frame(axis: Vector3, up: Vector3 = Vector3.UP) -> Basis:
	var x := axis.normalized()
	var z := x.cross(up).normalized()
	if z.length() < 0.5:
		z = x.cross(Vector3.FORWARD).normalized()
	return Basis(x, z.cross(x).normalized(), z)


# --- The mesh -----------------------------------------------------------------

static func _mesh() -> ArrayMesh:
	var k := MeshKit.new(41)
	_add_mound(k)
	# A hindquarter thrown on top, its leg stiff in the air, a half-eaten one
	# at the back, where the bear's muzzle is, and a shoulder with its
	# foreleg out to the right.
	_add_haunch(k, _top_haunch(), Vector3(0.4, 0.65, -0.35), Vector3(0.15, 0.95, -0.2), false)
	_add_haunch(k, _back_haunch(), Vector3(0.6, -0.05, 0.3), Vector3(0.85, 0.0, 0.25), true)
	_add_shoulder(k, MeshKit.xf(Vector3(0.62, 0.3, 0.3), Vector3(0, -150, 8)))
	_add_ribs(k, MeshKit.xf(Vector3(-0.5, 0.48, 0.02), Vector3(22, -90, 0)))
	_add_guts(k)
	_add_bones(k)
	_add_bread_and_kibble(k)
	_add_maggots_and_flies(k)
	_add_boughs(k)
	k.use(MeshKit.CLOTH)
	_add_sheet(k, Vector2(-0.55, 0.55), 0.5, HIDE, 0.03)
	return k.commit()


static func _top_haunch() -> Transform3D:
	return MeshKit.xf(Vector3(0.1, 0.66, 0.1), Vector3(-6, 20, -12), Vector3.ONE * 1.12)


static func _back_haunch() -> Transform3D:
	return MeshKit.xf(Vector3(-0.08, 0.17, 0.9), Vector3(0, -12, 6))


## The mound of blood-soaked dirt, needles and scraps under it all, its foot
## broken up by lumps.
static func _add_mound(k: MeshKit) -> void:
	k.blob(MeshKit.xf(Vector3.ZERO), HEAP, SOIL, 2, 0.1, true, -0.35)
	var foot: Array[Color] = [SOIL_DRY, NEEDLES, SOIL]
	for i in 7:
		var a := TAU * i / 7.0 + k.rng.randf_range(-0.3, 0.3)
		var p := Vector3(cos(a) * HEAP.x * 0.88, 0.0, sin(a) * HEAP.z * 0.88)
		k.blob(MeshKit.xf(p, Vector3(0, rad_to_deg(-a), 0)), Vector3(0.3, 0.12, 0.2), foot[i % 3], 1, 0.2, true, -0.3)
	# Trimmings heaped up in the middle and at the back, leaving the front
	# slope (where the bag lies) bare.
	var chunks := [
		[Vector2(0.0, 0.15), Vector3(0.34, 0.2, 0.28), MEAT_DARK], [Vector2(-0.3, 0.3), Vector3(0.28, 0.16, 0.22), HIDE_DARK],
		[Vector2(0.35, 0.3), Vector3(0.3, 0.17, 0.24), MEAT], [Vector2(0.12, -0.12), Vector3(0.24, 0.13, 0.19), MEAT],
		[Vector2(0.45, -0.12), Vector3(0.2, 0.11, 0.17), FAT.lerp(MEAT, 0.45)], [Vector2(-0.25, 0.0), Vector3(0.22, 0.14, 0.2), ROT],
		[Vector2(0.15, 0.45), Vector3(0.24, 0.15, 0.2), ROT.lerp(MEAT_DARK, 0.5)], [Vector2(-0.55, -0.1), Vector3(0.2, 0.11, 0.18), MEAT_DARK],
		[Vector2(0.62, 0.05), Vector3(0.18, 0.12, 0.16), HIDE], [Vector2(-0.05, 0.4), Vector3(0.26, 0.17, 0.2), MEAT],
	]
	for chunk: Array in chunks:
		var at: Vector2 = chunk[0]
		k.blob(MeshKit.xf(_on_heap(at.x, at.y, -0.03), Vector3(0, k.rng.randf() * 180.0, 0)), chunk[1], chunk[2], 1, 0.18, true)
	# Scraps of meat and fat lying on the mound.
	for i in 11:
		var a := k.rng.randf() * TAU
		var r := k.rng.randf_range(0.15, 0.85)
		var x := cos(a) * r * HEAP.x
		var z := sin(a) * r * HEAP.z
		var c := MEAT_DARK if i % 3 == 0 else (MEAT if i % 3 == 1 else FAT)
		k.blob(MeshKit.xf(_on_heap(x, z, -0.01), Vector3(0, k.rng.randf() * 180.0, 0)),
			Vector3(k.rng.randf_range(0.08, 0.14), 0.045, k.rng.randf_range(0.06, 0.1)), c, 1, 0.25, true)


## An elk hindquarter at `t` (ham along +X, the cut face at -X, the leg from
## the +X end): hide on, the rump patch, the cut face red with a bone in it,
## and the leg to the hoof along `gaskin` then `cannon`. `eaten` tears the
## hide off the top down to red meat and a bared thighbone.
static func _add_haunch(k: MeshKit, t: Transform3D, gaskin: Vector3, cannon: Vector3, eaten: bool) -> void:
	k.blob(t, Vector3(0.38, 0.21, 0.25), HIDE, 2, 0.04)
	k.blob(t * MeshKit.xf(Vector3(0.2, 0.07, 0.0)), Vector3(0.2, 0.16, 0.2), RUMP, 1, 0.05)
	k.cyl_between(t * Vector3(0.36, 0.14, 0.0), t * Vector3(0.44, 0.17, 0.0), 0.04, 0.02, 6, HIDE_DARK)
	# The cut face: red meat, a ring of fat and the cut bone.
	k.blob(t * MeshKit.xf(Vector3(-0.35, 0.0, 0.0)), Vector3(0.04, 0.19, 0.23), MEAT_DARK, 1, 0.08)
	k.blob(t * MeshKit.xf(Vector3(-0.36, 0.0, 0.0)), Vector3(0.035, 0.15, 0.18), MEAT, 1, 0.1)
	k.blob(t * MeshKit.xf(Vector3(-0.355, 0.14, -0.06)), Vector3(0.03, 0.045, 0.09), FAT, 0)
	k.blob(t * MeshKit.xf(Vector3(-0.385, 0.03, -0.03)), Vector3(0.03, 0.05, 0.055), BONE, 1)
	# The leg: gaskin, hock, cannon, fetlock and the two-toed hoof.
	var stifle := Vector3(0.2, -0.1, 0.0)
	var hock := stifle + gaskin.normalized() * 0.42
	var fetlock := hock + cannon.normalized() * 0.4
	k.cyl_between(t * stifle, t * hock, 0.085, 0.055, 7, HIDE.lerp(LEG, 0.5))
	k.blob(t * MeshKit.xf(hock), Vector3(0.06, 0.06, 0.06), LEG, 1)
	k.cyl_between(t * hock, t * fetlock, 0.038, 0.032, 6, LEG)
	k.blob(t * MeshKit.xf(fetlock), Vector3(0.042, 0.042, 0.042), LEG, 0)
	var foot := t * (fetlock + cannon.normalized() * 0.07)
	var across := (t.basis * gaskin.cross(cannon)).normalized() * 0.022
	var hoof_t := Transform3D(_frame(t.basis * cannon), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		k.blob(hoof_t.translated(foot + across * side), Vector3(0.05, 0.026, 0.024), HOOF, 1)
	if not eaten:
		return
	# Torn open on top: the hide gone, red meat, the thighbone bared.
	k.blob(t * MeshKit.xf(Vector3(-0.02, 0.15, 0.0)), Vector3(0.3, 0.1, 0.2), MEAT, 1, 0.12, true)
	k.blob(t * MeshKit.xf(Vector3(0.06, 0.2, 0.03)), Vector3(0.16, 0.06, 0.12), MEAT_DARK, 1, 0.15, true)
	PropsRemains.add_bone(k, t * Vector3(-0.3, 0.2, 0.04), t * Vector3(0.18, 0.25, -0.03), 0.03, BONE_STAINED)
	for i in 5:
		var a := TAU * i / 5.0
		k.blob(t * MeshKit.xf(Vector3(cos(a) * 0.27, 0.13, sin(a) * 0.19), Vector3(0, rad_to_deg(-a), 25)),
			Vector3(0.07, 0.02, 0.05), HIDE_DARK, 0)


## An elk's front quarter at `t` (the shoulder along +X, cut at -X) with
## its foreleg stretched out from the +X end to the hoof.
static func _add_shoulder(k: MeshKit, t: Transform3D) -> void:
	k.blob(t, Vector3(0.32, 0.18, 0.22), HIDE, 2, 0.05)
	k.blob(t * MeshKit.xf(Vector3(0.05, 0.1, 0.0)), Vector3(0.22, 0.1, 0.17), HIDE_DARK, 1, 0.06)
	k.blob(t * MeshKit.xf(Vector3(-0.3, 0.0, 0.0)), Vector3(0.035, 0.16, 0.19), MEAT_DARK, 1, 0.08)
	k.blob(t * MeshKit.xf(Vector3(-0.32, 0.03, 0.04)), Vector3(0.03, 0.06, 0.05), BONE, 0)
	var elbow := Vector3(0.24, -0.08, 0.02)
	var knee := elbow + Vector3(0.3, -0.12, 0.05)
	var fetlock := knee + Vector3(0.36, -0.02, 0.04)
	k.cyl_between(t * elbow, t * knee, 0.07, 0.045, 7, HIDE.lerp(LEG, 0.4))
	k.blob(t * MeshKit.xf(knee), Vector3(0.05, 0.05, 0.05), LEG, 1)
	k.cyl_between(t * knee, t * fetlock, 0.035, 0.03, 6, LEG)
	k.blob(t * MeshKit.xf(fetlock), Vector3(0.04, 0.04, 0.04), LEG, 0)
	var axis := t.basis * (fetlock - knee)
	var foot := t * fetlock + axis.normalized() * 0.07
	var across := (axis.cross(Vector3.UP)).normalized() * 0.022
	for side: float in [-1.0, 1.0]:
		k.blob(Transform3D(_frame(axis), foot + across * side), Vector3(0.05, 0.026, 0.024), HOOF, 1)


## A slab of ribs off one side, the backbone along t's +X and the ribs
## curving away along +Z, with meat left between some of them.
static func _add_ribs(k: MeshKit, t: Transform3D) -> void:
	var ribs: Array[PackedVector3Array] = []
	for i in 7:
		var x := -0.33 + i * 0.11
		k.box(t * MeshKit.xf(Vector3(x, 0.0, -0.02)), Vector3(0.085, 0.075, 0.08), BONE_STAINED)
		k.box(t * MeshKit.xf(Vector3(x, 0.1, -0.05), Vector3(0, 0, -12)), Vector3(0.022, 0.16, 0.05), BONE)
		var length := 0.7 - absf(i - 3.0) * 0.05
		var pts := PackedVector3Array()
		for j in 7:
			var s := float(j) / 6.0
			pts.append(t * Vector3(x + 0.04 * s, 0.2 * sin(s * PI * 0.85) - 0.06 * s, 0.03 + s * length))
		k.tube(pts, 0.017, 5, BONE if i % 3 != 1 else BONE_STAINED)
		ribs.append(pts)
	var down := -(t.basis.y.normalized()) * 0.008
	for i in 6:
		if i == 2 or i == 4:
			continue
		var a := ribs[i]
		var b := ribs[i + 1]
		var reach := 5 if i % 2 == 0 else 3
		for j in reach:
			var c := MEAT if (i + j) % 3 == 0 else MEAT_DARK
			k.quad_facing(a[j] + down, b[j] + down, b[j + 1] + down, a[j + 1] + down, c, t.basis.y)
			k.quad_facing(a[j] - down, b[j] - down, b[j + 1] - down, a[j + 1] - down, c.darkened(0.2), -t.basis.y)


## The gut pile spilling out at the front right: the paunch, coils of gut,
## the liver and a lung.
static func _add_guts(k: MeshKit) -> void:
	k.blob(MeshKit.xf(Vector3(0.8, 0.1, -0.7), Vector3(0, 30, 8)), Vector3(0.24, 0.14, 0.19), PAUNCH, 2, 0.08)
	k.blob(MeshKit.xf(Vector3(0.98, 0.08, -0.86)), Vector3(0.11, 0.08, 0.1), PAUNCH.darkened(0.15), 1, 0.08)
	for coil in 3:
		var center := Vector3(0.5 + coil * 0.16, 0.0, -1.0 + coil * 0.05)
		var pts := PackedVector3Array()
		for i in 13:
			var a := i * 0.95 + coil * 1.7
			var r := 0.13 + 0.05 * sin(i * 1.7 + coil)
			pts.append(center + Vector3(cos(a) * r + i * 0.012, 0.04 + 0.025 * sin(i * 1.3), sin(a) * r * 0.75))
		k.tube(pts, 0.034, 6, GUT if coil != 1 else GUT_DARK)
	k.blob(MeshKit.xf(Vector3(1.05, 0.045, -0.42), Vector3(0, 60, 0)), Vector3(0.2, 0.05, 0.13), LIVER, 1, 0.1)
	k.blob(MeshKit.xf(Vector3(0.3, 0.27, -0.6), Vector3(10, -20, 0)), Vector3(0.15, 0.07, 0.11), LUNG, 1, 0.12)


## Gnawed bones strewn round the heap and two sticking out of it.
static func _add_bones(k: MeshKit) -> void:
	var long_bones := [
		[Vector3(1.4, 0.04, 0.85), Vector3(1.8, 0.05, 0.55)],
		[Vector3(-1.25, 0.04, -1.1), Vector3(-0.9, 0.05, -1.45)],
		[Vector3(1.75, 0.04, -0.55), Vector3(1.85, 0.04, -1.0)],
		[Vector3(-0.85, 0.035, 1.4), Vector3(-1.25, 0.04, 1.2)],
		[_on_heap(0.55, 0.3, 0.3), _on_heap(0.95, 0.05, 0.3)],
		[_on_heap(-0.45, 0.15, 0.25), _on_heap(-0.95, -0.15, 0.1)],
	]
	for i in long_bones.size():
		var ends: Array = long_bones[i]
		var a: Vector3 = ends[0]
		var b: Vector3 = ends[1]
		PropsRemains.add_bone(k, a, b, 0.026, BONE if i % 2 == 0 else BONE_STAINED)
		k.blob(MeshKit.xf(a), Vector3(0.036, 0.03, 0.036), MEAT_DARK, 0)
	# A shoulder blade lying flat, a few vertebrae and broken ribs.
	var blade := PackedVector2Array([Vector2(0.0, -0.17), Vector2(0.1, 0.12), Vector2(-0.09, 0.13)])
	k.prism(MeshKit.xf(Vector3(-1.85, 0.012, -0.55), Vector3(90, 40, 0)), blade, 0.016, BONE)
	k.box(MeshKit.xf(Vector3(-1.82, 0.03, -0.7), Vector3(0, 40, 0)), Vector3(0.03, 0.03, 0.18), BONE_STAINED)
	for i in 3:
		var p := Vector3(1.15 + i * 0.13, 0.035, 1.55 + i * 0.09)
		k.box(MeshKit.xf(p, Vector3(0, i * 37.0, 0)), Vector3(0.08, 0.06, 0.07), BONE_STAINED)
		k.box(MeshKit.xf(p + Vector3(0, 0.06, 0), Vector3(0, i * 37.0, 0)), Vector3(0.02, 0.09, 0.045), BONE)
	for p: Vector3 in [Vector3(1.95, 0.02, 0.05), Vector3(-0.6, 0.02, -1.6), Vector3(0.95, 0.02, 1.75)]:
		var a := k.rng.randf() * TAU
		var d := Vector3(cos(a), 0.0, sin(a))
		k.tube(PackedVector3Array([p - d * 0.17, p + Vector3(0, 0.05, 0), p + d * 0.17]), 0.014, 4, BONE)


## Bread torn up and thrown on, and dog kibble spilled where the bait was
## carried in.
static func _add_bread_and_kibble(k: MeshKit) -> void:
	var slices := [
		[_on_heap(0.2, -0.45, 0.02), 20.0], [_on_heap(0.48, -0.42, 0.01), -35.0],
		[_on_heap(-0.66, -0.28, 0.0), 70.0], [Vector3(0.12, 0.02, -1.05), 10.0],
		[Vector3(-0.42, 0.02, -1.22), -50.0], [Vector3(0.72, 0.02, -1.32), 40.0],
		[Vector3(-1.32, 0.02, -0.92), 5.0], [_on_heap(0.05, 0.25, 0.04), 60.0],
	]
	for i in slices.size():
		var spot: Array = slices[i]
		var p: Vector3 = spot[0]
		var t := MeshKit.xf(p, Vector3(k.rng.randf_range(-12, 12), spot[1], k.rng.randf_range(-12, 12)))
		if i % 3 == 2:
			# A torn heel of the loaf.
			k.blob(t * MeshKit.xf(Vector3(0, 0.025, 0)), Vector3(0.06, 0.035, 0.05), CRUST, 1, 0.1)
			k.blob(t * MeshKit.xf(Vector3(-0.045, 0.028, 0)), Vector3(0.022, 0.03, 0.042), CRUMB, 0)
		else:
			k.box(t * MeshKit.xf(Vector3(0, 0.01, 0)), Vector3(0.112, 0.016, 0.104), CRUST)
			k.box(t * MeshKit.xf(Vector3(0, 0.01, 0)), Vector3(0.1, 0.02, 0.092), CRUMB)
	var colors: Array[Color] = [KIBBLE, KIBBLE.lightened(0.12), KIBBLE.darkened(0.15)]
	for i in 42:
		var p: Vector3
		if i < 28:
			var a := k.rng.randf_range(-0.7, 0.9)
			var r := sqrt(k.rng.randf()) * 0.42
			p = Vector3(-0.85, 0.011, -1.2) + Vector3(cos(a) * r, 0.0, sin(a) * r * 0.7)
		else:
			p = _on_heap(k.rng.randf_range(-0.55, 0.45), k.rng.randf_range(-0.72, -0.35), 0.005)
		k.blob(MeshKit.xf(p, Vector3(0, k.rng.randf() * 90.0, 0)), Vector3(0.014, 0.01, 0.012), colors[i % 3], 0)


## Pale writhing masses of maggots in the open meat, strays round them, and
## flies settled on it.
static func _add_maggots_and_flies(k: MeshKit) -> void:
	var top := _top_haunch()
	var back := _back_haunch()
	# On top of open meat: the eaten haunch, the trimmings, the paunch.
	var masses: Array[Vector3] = [
		top * Vector3(-0.3, 0.2, 0.02), back * Vector3(-0.02, 0.25, 0.05), back * Vector3(0.14, 0.26, -0.06),
		_on_heap(0.35, 0.3, 0.15), _on_heap(0.12, -0.12, 0.11), _on_heap(-0.05, 0.4, 0.15),
		_on_heap(-0.25, 0.0, 0.12), Vector3(0.8, 0.24, -0.7),
	]
	for i in masses.size():
		var p := masses[i]
		var run := Vector3(cos(i * 2.1), 0.0, sin(i * 2.1))
		for j in 18:
			var along := k.rng.randf_range(-0.07, 0.07)
			var off := run * along + run.cross(Vector3.UP) * k.rng.randf_range(-0.025, 0.025) * (1.0 - absf(along) * 8.0)
			var q := p + off + Vector3(0, k.rng.randf_range(-0.01, 0.012), 0)
			k.box(MeshKit.xf(q, Vector3(k.rng.randf_range(-20, 20), k.rng.randf() * 180.0, 0)), Vector3(0.016, 0.006, 0.007), MAGGOT)
	for i in 26:
		var p := masses[i % masses.size()] + Vector3(k.rng.randf_range(-0.16, 0.16), k.rng.randf_range(0.0, 0.03), k.rng.randf_range(-0.16, 0.16))
		k.blob(MeshKit.xf(p, Vector3(0, k.rng.randf() * 180.0, 0)), Vector3(0.008, 0.005, 0.006), FLY, 0)


## Fresh-cut boughs the poacher laid over the bait: two still on the heap,
## the rest pulled off and dropped round it.
static func _add_boughs(k: MeshKit) -> void:
	_add_bough(k, Vector3(-0.95, 0.0, -0.25), Vector3(0.15, 0.0, 0.6), true)
	_add_bough(k, Vector3(0.98, 0.0, 0.42), Vector3(0.25, 0.0, -0.25), true)
	_add_bough(k, Vector3(-1.05, 0.0, -1.05), Vector3(-2.0, 0.0, -0.35), false)
	_add_bough(k, Vector3(1.35, 0.0, 0.15), Vector3(2.4, 0.0, -0.45), false)
	_add_bough(k, Vector3(0.25, 0.0, -1.4), Vector3(-0.5, 0.0, -2.2), false)


## A conifer bough from its cut end `a` to its tip `b`: a stem with tufts of
## needles both sides, laid over the heap or flat on the ground.
static func _add_bough(k: MeshKit, a: Vector3, b: Vector3, on_heap: bool) -> void:
	var stem := PackedVector3Array()
	for i in 7:
		var p := a.lerp(b, float(i) / 6.0)
		p.y = (heap_height(p.x, p.z) + 0.07 if on_heap else 0.0) + 0.035
		stem.append(p)
	k.tube(stem, 0.02, 5, BOUGH_STEM, true, 0.007)
	var along := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	var side := along.cross(Vector3.UP)
	var greens: Array[Color] = [BOUGH, BOUGH.lightened(0.12), BOUGH.darkened(0.15)]
	for i in 14:
		var s := 0.06 + i * 0.068
		var p := a.lerp(b, s)
		p.y = (heap_height(p.x, p.z) + 0.07 if on_heap else 0.0) + 0.04
		var length := (0.25 * (1.0 - 0.6 * s) + 0.06) * k.rng.randf_range(0.8, 1.1)
		for sign: float in [-1.0, 1.0]:
			var axis := (along * k.rng.randf_range(0.35, 0.6) + side * sign).normalized()
			var mid := p + axis * length * 0.5
			if on_heap:
				mid.y = maxf(heap_height(mid.x, mid.z) + 0.06, p.y - 0.06)
			else:
				mid.y = 0.035
			k.blob(Transform3D(_frame(axis), mid), Vector3(length * 0.5, 0.022, 0.03), greens[(i + int(sign) + 3) % 3], 0, 0.3, true)
	var tip := b
	tip.y = stem[6].y
	k.blob(Transform3D(_frame(along), tip), Vector3(0.09, 0.022, 0.03), BOUGH.lightened(0.05), 0, 0.3, true)


## A ragged sheet (of hide) draped over the mound round `center` (x, z) and
## down onto the ground, `lift` above them, its edges curling up.
static func _add_sheet(k: MeshKit, center: Vector2, radius: float, color: Color, lift: float) -> void:
	var segs := 14
	var rings := 4
	var edge := PackedFloat32Array()
	for s in segs:
		edge.append(radius * k.rng.randf_range(0.7, 1.15))
	var grid: Array[PackedVector3Array] = []
	for r in rings + 1:
		var f := float(r) / rings
		var ring := PackedVector3Array()
		for s in segs:
			var a := TAU * s / segs
			var x := center.x + cos(a) * edge[s] * f
			var z := center.y + sin(a) * edge[s] * f
			var curl := 0.07 * f * f * f
			ring.append(Vector3(x, heap_height(x, z) + lift + curl, z))
		grid.append(ring)
	for r in rings:
		# The outer ring curls up, showing the flesh side.
		var c := FLESH_SIDE if r == rings - 1 else color
		for s in segs:
			var s2 := (s + 1) % segs
			k.quad_facing(grid[r][s], grid[r][s2], grid[r + 1][s2], grid[r + 1][s], k.vary(c, 0.07), Vector3.UP)


# --- Stains and flies ---------------------------------------------------------

## The ground round the heap: churned-up dirt, the blood soaked into it, two
## drag marks leading in from the left and splashes round about.
static func _add_stains(root: Node3D) -> void:
	_stain(root, "Churned", _soak(), Vector3(0.1, 0.0, 0.15), Vector3(5.4, 1.4, 4.8), 15.0, Color("5e4430"))
	_stain(root, "Soak", _soak(), Vector3(-0.05, 0.0, 0.0), Vector3(3.1, 1.4, 2.7), -20.0, Color("3a0b08"))
	_stain(root, "DragA", _drag(), Vector3(-4.3, 0.0, -0.3), Vector3(6.4, 1.4, 0.34), 3.0, Color("2e1208"))
	_stain(root, "DragB", _drag(), Vector3(-4.1, 0.0, 0.25), Vector3(6.0, 1.4, 0.3), -2.0, Color("2e1208"))
	var splashes := [Vector3(1.9, 0, -1.6), Vector3(-2.3, 0, 0.9), Vector3(2.1, 0, 1.2), Vector3(-0.9, 0, -2.3), Vector3(0.6, 0, 2.6)]
	for i in splashes.size():
		var size := 0.45 + 0.12 * (i % 3)
		_stain(root, "Splash%d" % i, _soak(), splashes[i], Vector3(size, 1.2, size * 0.8), i * 70.0, Color("420e0a"))


static func _stain(root: Node3D, node_name: String, texture: Texture2D, at: Vector3, size: Vector3,
		yaw_deg: float, color: Color) -> void:
	var decal := Decal.new()
	decal.name = node_name
	decal.texture_albedo = texture
	decal.modulate = color
	decal.size = size
	decal.position = at
	decal.rotation.y = deg_to_rad(yaw_deg)
	decal.upper_fade = 0.25
	decal.lower_fade = 0.25
	decal.normal_fade = 0.35
	decal.cull_mask = STAIN_MASK
	root.add_child(decal)


## A blotchy soak: a ragged patch, darker and lighter inside, soft-edged.
static func _soak() -> ImageTexture:
	if _soak_texture != null:
		return _soak_texture
	var size := 96
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var shape := FastNoiseLite.new()
	shape.seed = 11
	shape.frequency = 0.05
	var mottle := FastNoiseLite.new()
	mottle.seed = 23
	mottle.frequency = 0.16
	for y in size:
		for x in size:
			var p := Vector2(x - size * 0.5, y - size * 0.5) / (size * 0.5)
			var r := p.length() + shape.get_noise_2d(x, y) * 0.5
			var a := clampf((0.78 - r) * 5.0, 0.0, 1.0)
			a *= 0.72 + 0.28 * mottle.get_noise_2d(x, y)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0) * 0.95))
	img.generate_mipmaps()
	_soak_texture = ImageTexture.create_from_image(img)
	return _soak_texture


## Drag marks: streaks along the texture's width, fading at both ends.
static func _drag() -> ImageTexture:
	if _drag_texture != null:
		return _drag_texture
	var w := 128
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 0.06
	for y in h:
		for x in w:
			var u := float(x) / (w - 1)
			var v := float(y) / (h - 1)
			var streak := 0.5 + 0.5 * sin(v * 26.0 + noise.get_noise_2d(x * 0.3, y) * 3.0)
			var across := 1.0 - absf(v - 0.5) * 2.0
			var ends := smoothstep(0.0, 0.22, u) * smoothstep(1.0, 0.75, u)
			var a := clampf(across * 1.6, 0.0, 1.0) * ends * (0.45 + 0.55 * streak)
			a *= 0.75 + 0.25 * noise.get_noise_2d(x, y * 4.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0) * 0.9))
	img.generate_mipmaps()
	_drag_texture = ImageTexture.create_from_image(img)
	return _drag_texture


## Flies crawling and circling over the meat: tiny dark specks wandering in
## the air above the heap. Seen only; no sound is ever made for them.
static func _flies() -> GPUParticles3D:
	if _fly_mesh == null:
		_fly_mesh = QuadMesh.new()
		_fly_mesh.size = Vector2(0.016, 0.016)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = FLY
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.disable_receive_shadows = true
		_fly_mesh.material = mat
		var p := ParticleProcessMaterial.new()
		p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.75, 0.15, 0.65)
		p.emission_shape_offset = Vector3(0.0, 0.5, 0.0)
		p.direction = Vector3.UP
		p.spread = 180.0
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 0.7
		p.gravity = Vector3.ZERO
		p.damping_min = 0.4
		p.damping_max = 0.8
		p.turbulence_enabled = true
		p.turbulence_noise_strength = 4.0
		p.turbulence_noise_scale = 0.9
		p.turbulence_noise_speed_random = 0.6
		p.turbulence_influence_min = 0.15
		p.turbulence_influence_max = 0.35
		_fly_process = p
	var flies := GPUParticles3D.new()
	flies.name = "Flies"
	flies.amount = 56
	flies.lifetime = 3.5
	flies.preprocess = 3.5
	flies.local_coords = true
	flies.process_material = _fly_process
	flies.draw_pass_1 = _fly_mesh
	flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flies.visibility_aabb = AABB(Vector3(-2.0, -0.3, -2.0), Vector3(4.0, 2.2, 4.0))
	flies.visibility_range_end = 40.0
	return flies
