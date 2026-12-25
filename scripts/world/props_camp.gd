class_name PropsCamp
extends RefCounted
## Camp and backcountry props: dome tent (whole and torn), campfire, food
## cache, Rook's totem and his bone wind chimes, and a fallen log to sit on.

const TENT := Color("d0703a")
const TENT_FLY := Color("b85a2e")
const TENT_DOOR := Color("7a3a22")
const POLE := Color("3a3a3c")
const STONE := Color("7c7770")
const CHAR := Color("221c1a")
const LOG := Color("6a4a32")
const WEATHERED := Color("7a6a58")
const CARVED := Color("4a3e32")
const BONE := Color("ddd2b6")
const FEATHER := Color("1d1d24")
const ROPE := Color("b8a47a")

## Dome tent profile (radius, height) before squashing to its footprint.
const DOME := [Vector2(1.0, 0.0), Vector2(0.97, 0.3), Vector2(0.84, 0.66), Vector2(0.55, 0.95), Vector2(0.0, 1.08)]
const DOME_SIDES := 8


# --- tents -------------------------------------------------------------------

## Small dome tent, about 2.1 x 1.5 m and 1.1 m tall, door facing -Z.
static func tent() -> Node3D:
	var root := PropKit.root("tent")
	PropKit.add_mesh(root, PropKit.mesh("tent", _tent_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.5, 0)), Vector3(1.4, 1.0, 1.95))
	return root


## A point on the dome: side `i` (fraction allowed) at profile index `j`.
static func _dome_point(i: float, j: int, squash: float = 1.0) -> Vector3:
	var p: Vector2 = DOME[j]
	var a := TAU * (i + 0.5) / DOME_SIDES - PI * 0.5
	return Vector3(cos(a) * p.x * 0.75, p.y * squash, sin(a) * p.x * 1.05)


static func _tent_mesh() -> ArrayMesh:
	var k := MeshKit.new(41)
	k.use(MeshKit.CLOTH)
	for i in DOME_SIDES:
		for j in DOME.size() - 1:
			var c := TENT if j < 3 else TENT_FLY
			k.quad_facing(_dome_point(i, j), _dome_point(i + 1, j), _dome_point(i + 1, j + 1),
				_dome_point(i, j + 1), k.vary(c, 0.03), _dome_point(i + 0.5, j) * Vector3(1, 0.3, 1))
	_tent_door(k)
	k.use(MeshKit.SOLID)
	_tent_poles(k, 1.0)
	_tent_guys(k)
	k.flat(MeshKit.xf(Vector3(0, 0.006, 0)), PackedVector2Array([Vector2(-0.8, -1.1), Vector2(0.8, -1.1),
		Vector2(0.8, 1.1), Vector2(-0.8, 1.1)]), Color("3e4a3a"))
	return k.commit()


## The door: a dark D-shaped panel on the facet facing -Z, and a zip line.
static func _tent_door(k: MeshKit) -> void:
	var i := 5.5
	var bottom_l := _dome_point(i - 0.32, 0) * 1.012
	var bottom_r := _dome_point(i + 0.32, 0) * 1.012
	var mid_l := _dome_point(i - 0.28, 1) * 1.012
	var mid_r := _dome_point(i + 0.28, 1) * 1.012
	var top_l := _dome_point(i - 0.2, 2) * 1.012
	var top_r := _dome_point(i + 0.2, 2) * 1.012
	var out := Vector3(0, 0.2, -1)
	k.quad_facing(bottom_l, bottom_r, mid_r, mid_l, TENT_DOOR, out)
	k.quad_facing(mid_l, mid_r, top_r, top_l, TENT_DOOR, out)
	var zip_a := (bottom_l + bottom_r) * 0.5 * 1.004
	var zip_b := (top_l + top_r) * 0.5 * 1.004
	k.quad_facing(zip_a - Vector3(0.01, 0, 0), zip_a + Vector3(0.01, 0, 0), zip_b + Vector3(0.01, 0, 0),
		zip_b - Vector3(0.01, 0, 0), Color("2a1a14"), out)


## Two crossing poles arching over the dome.
static func _tent_poles(k: MeshKit, squash: float) -> void:
	for diag: float in [1.0, -1.0]:
		var pts := PackedVector3Array()
		for s in 11:
			var u := float(s) / 10.0 * 2.0 - 1.0
			var x := u * 0.78 * diag
			var z := u * 1.08
			var r := sqrt(minf(1.0, (x / 0.78) * (x / 0.78) * 0.5 + (z / 1.08) * (z / 1.08) * 0.5))
			pts.append(Vector3(x * 1.02, (1.1 * sqrt(maxf(0.0, 1.0 - r * r)) + 0.01) * squash, z * 1.02))
		k.tube(pts, 0.012, 4, POLE)


static func _tent_guys(k: MeshKit) -> void:
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var top := Vector3(corner.x * 0.62, 0.62, corner.z * 0.8)
		var stake := Vector3(corner.x * 1.25, 0.0, corner.z * 1.6)
		k.cyl_between(top, stake, 0.004, 0.004, 3, Color("d8d0b8"), false)
		k.cyl_between(stake + Vector3(0, -0.02, 0), stake + Vector3(0, 0.12, 0), 0.01, 0.006, 4, Color("9a9a9a"))


## The same tent shredded and half collapsed, a broken pole, gear strewn
## about. About 3 x 3 m.
static func torn_tent() -> Node3D:
	var root := PropKit.root("torn_tent")
	PropKit.add_mesh(root, PropKit.mesh("torn_tent", _torn_tent_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.25, 0)), Vector3(1.5, 0.5, 2.0))
	return root


static func _torn_tent_mesh() -> ArrayMesh:
	var k := MeshKit.new(42)
	k.use(MeshKit.CLOTH)
	for i in DOME_SIDES:
		var sag := 0.35 + 0.2 * sin(i * 1.7)
		for j in DOME.size() - 1:
			if (i == 5 and j >= 1) or (i == 2 and j == 2):
				continue # torn open
			var a := _dome_point(i, j, sag) + Vector3(0, 0, 0)
			var b := _dome_point(i + 1, j, sag)
			var c := _dome_point(i + 1, j + 1, sag * 0.8)
			var d := _dome_point(i, j + 1, sag * 0.8)
			var col := TENT if j < 3 else TENT_FLY
			k.quad_facing(a, b, c, d, k.vary(col, 0.06), _dome_point(i + 0.5, j) * Vector3(1, 0.3, 1))
	# Shredded flaps hanging out of the tears.
	for f in 6:
		var i := 5.0 + k.rng.randf_range(-0.5, 0.8) if f < 4 else 2.0 + k.rng.randf_range(0, 1)
		var top := _dome_point(i, 2, 0.45)
		var dir := Vector3(top.x, 0, top.z).normalized()
		var tip := top + dir * k.rng.randf_range(0.3, 0.6) + Vector3(0, -top.y + 0.02, 0)
		var side := dir.cross(Vector3.UP) * k.rng.randf_range(0.08, 0.16)
		k.tri_facing(top - side, top + side, tip, k.vary(TENT, 0.08), dir + Vector3.UP)
	# Claw slashes on the fabric.
	for s in 3:
		var p := _dome_point(1.4 + s * 0.25, 1, 0.5) * 1.02
		var dir2 := Vector3(p.x, 0, p.z).normalized()
		var along := dir2.cross(Vector3.UP)
		k.quad_facing(p - along * 0.02, p + along * 0.02, p + along * 0.05 + Vector3(0, 0.3, 0),
			p - along * 0.01 + Vector3(0, 0.3, 0), Color("2a1a14"), dir2)
	k.use(MeshKit.SOLID)
	k.cyl_between(Vector3(-0.55, 0, -0.7), Vector3(-0.1, 0.7, -0.2), 0.012, 0.012, 4, POLE)
	k.cyl_between(Vector3(-0.1, 0.7, -0.2), Vector3(0.2, 1.0, 0.25), 0.012, 0.012, 4, POLE)
	k.cyl_between(Vector3(0.6, 0, 0.8), Vector3(0.3, 0.35, 0.2), 0.012, 0.012, 4, POLE)
	# Strewn gear: sleeping bag, pot, a shirt, stains.
	k.blob(MeshKit.xf(Vector3(0.3, 0.08, -1.25), Vector3(0, 35, 0)), Vector3(0.6, 0.08, 0.22), Color("3c6a52"), 1, 0.15)
	k.cyl(MeshKit.xf(Vector3(-0.9, 0, -0.9), Vector3(80, 20, 0)), 0.09, 0.09, 0.12, 10, Color("8a8c8e"))
	k.use(MeshKit.CLOTH).flat(MeshKit.xf(Vector3(-0.7, 0.02, 0.9)), k.splotch(0.25, 7, 0.4), Color("3a5a8a"))
	k.use(MeshKit.SOLID)
	for i in 4:
		var p := Vector3(k.rng.randf_range(-0.9, 0.6), 0.012, k.rng.randf_range(-1.6, -0.9))
		k.flat(MeshKit.xf(p), k.splotch(k.rng.randf_range(0.06, 0.15), 7), Color("4a1410"))
	return k.commit()


# --- campfire ----------------------------------------------------------------

## Stone fire ring with logs, dancing flames, rising sparks and a warm
## flickering light named "FireLight".
static func campfire() -> Node3D:
	var root := PropKit.root("campfire")
	PropKit.add_mesh(root, PropKit.mesh("campfire", _campfire_mesh))
	var sb := PropKit.body(root)
	PropKit.cylinder(sb, Vector3.ZERO, 0.72, 0.25)
	var flames: Array[Node3D] = []
	var spots := [Vector3(0, 0.08, 0), Vector3(0.1, 0.08, 0.06), Vector3(-0.09, 0.08, -0.05)]
	for i in spots.size():
		var size := 1.0 if i == 0 else 0.7
		var flame := PropKit.add_mesh(root, PropKit.mesh("flame", _flame_mesh), "Flame%d" % i,
			MeshKit.xf(spots[i], Vector3(0, i * 70.0, 0), Vector3.ONE * size), false)
		flames.append(flame)
	var light := FlickerLight.new()
	light.name = "FireLight"
	light.position = Vector3(0, 0.6, 0)
	light.light_color = Color("ff9a4a")
	light.omni_range = 10.0
	light.omni_attenuation = 1.3
	light.base_energy = 2.2
	light.light_energy = 2.2
	light.amount = 0.3
	light.shadow_enabled = true
	light.flames = flames
	root.add_child(light)
	root.add_child(_sparks())
	return root


static func _campfire_mesh() -> ArrayMesh:
	var k := MeshKit.new(43)
	k.flat(MeshKit.xf(Vector3(0, 0.01, 0)), k.splotch(0.5, 10, 0.1), Color("3a3430"))
	for i in 10:
		var a := TAU * i / 10.0 + k.rng.randf_range(-0.1, 0.1)
		var p := Vector3(cos(a), 0, sin(a)) * 0.6
		k.blob(MeshKit.xf(p, Vector3(0, rad_to_deg(-a), 0)),
			Vector3(k.rng.randf_range(0.13, 0.18), k.rng.randf_range(0.11, 0.16), k.rng.randf_range(0.1, 0.13)),
			STONE, 1, 0.15, true, -0.3)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var outer := Vector3(cos(a), 0, sin(a)) * 0.45
		k.cyl_between(outer + Vector3(0, 0.05, 0), Vector3(cos(a) * 0.05, 0.32, sin(a) * 0.05), 0.06, 0.045, 7, LOG)
		k.cyl_between(Vector3(cos(a) * 0.2, 0.2, sin(a) * 0.2), Vector3(cos(a) * 0.05, 0.32, sin(a) * 0.05), 0.047, 0.04, 7, CHAR)
	k.cyl_between(Vector3(-0.38, 0.06, 0.2), Vector3(0.36, 0.06, 0.28), 0.06, 0.055, 7, LOG.darkened(0.2))
	k.use(MeshKit.GLOW)
	for i in 7:
		var p := Vector3(k.rng.randf_range(-0.22, 0.22), 0.04, k.rng.randf_range(-0.22, 0.22))
		k.blob(MeshKit.xf(p), Vector3(0.06, 0.03, 0.05), Color("ff6a22").lerp(Color("c83a14"), k.rng.randf()), 0, 0.2)
	return k.commit()


## One flame: an outer orange teardrop around a yellow core.
static func _flame_mesh() -> ArrayMesh:
	var k := MeshKit.new(44)
	k.color_jitter = 0.0
	k.use(MeshKit.GLOW)
	k.lathe(MeshKit.xf(Vector3.ZERO), PackedVector2Array([Vector2(0, 0), Vector2(0.14, 0.05),
		Vector2(0.15, 0.14), Vector2(0.09, 0.3), Vector2(0.03, 0.46), Vector2(0, 0.55)]), 7, Color("ff7a26"), PackedColorArray(), false)
	k.lathe(MeshKit.xf(Vector3(0, 0.0, -0.03)), PackedVector2Array([Vector2(0, 0.02), Vector2(0.09, 0.06),
		Vector2(0.09, 0.14), Vector2(0.05, 0.25), Vector2(0, 0.34)]), 6, Color("ffd25a"), PackedColorArray(), false)
	return k.commit()


static var _spark_material: StandardMaterial3D


## Sparks and embers drifting up from the fire.
static func _sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparks"
	p.position = Vector3(0, 0.3, 0)
	p.amount = 14
	p.lifetime = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.18
	p.direction = Vector3.UP
	p.spread = 18.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.1
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	if _spark_material == null:
		_spark_material = StandardMaterial3D.new()
		_spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_spark_material.billboard_keep_scale = true
		_spark_material.albedo_color = Color("ffb04a")
		_spark_material.vertex_color_use_as_albedo = true
	quad.material = _spark_material
	p.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.5, 1.0))
	ramp.set_color(1, Color(1.0, 0.3, 0.1, 1.0))
	p.color_ramp = ramp
	return p


# --- food cache --------------------------------------------------------------

## A bear canister on the ground and a stuff sack hung from a branch line on
## an old snag (the sack gently sways).
static func food_cache() -> Node3D:
	var root := PropKit.root("food_cache")
	PropKit.add_mesh(root, PropKit.mesh("food_cache", _food_cache_mesh))
	var sway := Sway.new()
	sway.name = "Hang"
	sway.amplitude_deg = 3.0
	sway.speed = 0.35
	sway.position = Vector3(0.7, 4.05, 0.2)
	root.add_child(sway)
	var pivot := Node3D.new()
	pivot.name = "Sack"
	sway.add_child(pivot)
	PropKit.add_mesh(pivot, PropKit.mesh("food_sack", _food_sack_mesh))
	var sb := PropKit.body(root)
	PropKit.cylinder(sb, Vector3(-0.9, 0, 0.2), 0.16, 4.6)
	PropKit.cylinder(sb, Vector3(0.6, 0, -0.5), 0.12, 0.32)
	return root


static func _food_cache_mesh() -> ArrayMesh:
	var k := MeshKit.new(45)
	var canister := MeshKit.xf(Vector3(0.6, 0, -0.5))
	k.cyl(canister, 0.11, 0.11, 0.3, 14, Color("26282a"))
	k.cyl(canister * MeshKit.xf(Vector3(0, 0.3, 0)), 0.112, 0.105, 0.02, 14, Color("5a5c5e"))
	k.band(canister * MeshKit.xf(Vector3(0, 0.15, 0)), 0.112, 0.04, 14, Color("c8a02a"))
	# The snag and its branch, the line over it tied off on the trunk.
	k.cyl(MeshKit.xf(Vector3(-0.9, 0, 0.2)), 0.16, 0.1, 4.8, 8, Color("6e5a48"))
	k.cyl_between(Vector3(-0.85, 4.1, 0.2), Vector3(1.3, 4.25, 0.2), 0.07, 0.03, 6, Color("6e5a48"))
	k.cyl_between(Vector3(-0.9, 3.0, 0.2), Vector3(-1.5, 3.6, 0.5), 0.05, 0.02, 5, Color("5e4a3a"))
	k.tube(PackedVector3Array([Vector3(0.7, 4.17, 0.2), Vector3(0.3, 4.25, 0.21), Vector3(-0.3, 3.3, 0.36),
		Vector3(-0.72, 1.5, 0.3)]), 0.008, 4, ROPE)
	k.band(MeshKit.xf(Vector3(-0.9, 1.45, 0.2)), 0.15, 0.03, 10, ROPE)
	return k.commit()


## The hanging sack, built below its pivot at the branch.
static func _food_sack_mesh() -> ArrayMesh:
	var k := MeshKit.new(46)
	k.cyl_between(Vector3(0, 0.1, 0), Vector3(0, -1.15, 0), 0.008, 0.008, 4, ROPE, false)
	k.blob(MeshKit.xf(Vector3(0, -1.45, 0)), Vector3(0.16, 0.28, 0.16), Color("3a5a8a"), 1, 0.06)
	k.cyl(MeshKit.xf(Vector3(0, -1.2, 0)), 0.05, 0.02, 0.06, 8, Color("2e4a72"))
	k.blob(MeshKit.xf(Vector3(0.12, -1.55, -0.06)), Vector3(0.05, 0.1, 0.05), Color("4a6a9a"), 0)
	return k.commit()


# --- totem -------------------------------------------------------------------

## Rook's carved pole, about 3.2 m: carved bands and a face, stacked animal
## skulls, an elk skull with antlers on top and raven feathers on a crossbar.
static func totem() -> Node3D:
	var root := PropKit.root("totem")
	PropKit.add_mesh(root, PropKit.mesh("totem", _totem_mesh))
	var sb := PropKit.body(root)
	PropKit.cylinder(sb, Vector3.ZERO, 0.24, 3.2)
	return root


static func _totem_mesh() -> ArrayMesh:
	var k := MeshKit.new(47)
	var profile := PackedVector2Array()
	var colors := PackedColorArray()
	var y := 0.0
	var steps := [0.4, 0.08, 0.35, 0.06, 0.5, 0.08, 0.3, 0.06, 0.45, 0.08, 0.4, 0.1, 0.24]
	profile.append(Vector2(0.21, 0.0))
	colors.append(WEATHERED.darkened(0.25))
	for i in steps.size():
		var h: float = steps[i]
		var carved := i % 2 == 1
		var r := 0.15 if carved else 0.2 + k.rng.randf_range(-0.02, 0.02)
		profile.append(Vector2(r, y + 0.01))
		y += h
		profile.append(Vector2(r, y))
		colors.append(CARVED if carved else WEATHERED)
		colors.append(CARVED if carved else WEATHERED)
	profile.append(Vector2(0.0, y + 0.04))
	colors.append(WEATHERED)
	k.lathe(MeshKit.xf(Vector3.ZERO), profile, 8, WEATHERED, colors, false)
	# A carved face on the front.
	for ex: float in [-0.07, 0.07]:
		k.blob(MeshKit.xf(Vector3(ex, 1.62, -0.19)), Vector3(0.045, 0.03, 0.02), CARVED.darkened(0.4), 0)
	k.box(MeshKit.xf(Vector3(0, 1.45, -0.195)), Vector3(0.14, 0.03, 0.02), CARVED.darkened(0.4))
	k.box(MeshKit.xf(Vector3(0, 1.54, -0.21)), Vector3(0.04, 0.1, 0.04), WEATHERED.lightened(0.05))
	# Skulls nailed to the front, an elk skull on top.
	add_skull(k, MeshKit.xf(Vector3(0, 2.25, -0.24), Vector3(-80, 0, 0)), 0.7)
	add_skull(k, MeshKit.xf(Vector3(0, 0.95, -0.23), Vector3(-80, 0, 0)), 0.6)
	add_skull(k, MeshKit.xf(Vector3(0, 2.9, -0.05), Vector3(-60, 0, 0)), 1.2)
	PropsRemains.add_antlers(k, MeshKit.xf(Vector3(0, 3.0, 0.0), Vector3(0, 90, 0), Vector3(0.75, 0.75, 0.75)), Color("cbb894"))
	# Crossbar with hanging raven feathers.
	k.cyl_between(Vector3(-0.55, 2.6, 0.0), Vector3(0.55, 2.62, 0.0), 0.025, 0.02, 5, Color("5a4a3a"))
	for i in 5:
		var x := -0.45 + i * 0.22
		var len := 0.12 + (i % 2) * 0.08
		k.cyl_between(Vector3(x, 2.6, 0), Vector3(x, 2.6 - len, 0), 0.003, 0.003, 3, ROPE, false)
		k.use(MeshKit.CLOTH)
		var top := Vector3(x, 2.6 - len, 0)
		k.tri_facing(top + Vector3(-0.025, 0, 0), top + Vector3(0.025, 0, 0), top + Vector3(0.0, -0.22, 0.01), FEATHER, Vector3.FORWARD)
		k.use(MeshKit.SOLID)
	return k.commit()


## A bleached animal skull pointing along t's +Y (snout), `s` scales it.
static func add_skull(k: MeshKit, t: Transform3D, s: float) -> void:
	var st := t * Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO)
	k.blob(st, Vector3(0.09, 0.1, 0.08), BONE, 1)
	k.cyl_between(st * Vector3(0, 0.05, 0.0), st * Vector3(0, 0.26, 0.02), 0.06 * s, 0.03 * s, 6, BONE)
	for ex: float in [-0.045, 0.045]:
		k.blob(st * MeshKit.xf(Vector3(ex, 0.04, -0.05)), Vector3(0.028, 0.03, 0.02), Color("2a2420"), 0)
	k.blob(st * MeshKit.xf(Vector3(0, 0.24, -0.01)), Vector3(0.02, 0.025, 0.02), Color("3a302a"), 0)


# --- totem ring --------------------------------------------------------------

## How far the ring's totems stand from its middle.
const RING_RADIUS := 4.6
## The ring's slots, as angles round its middle (0 = +Z). The first (toward
## -Z) is left for the day's own totem, spawned on Anchor_carving.
const RING_SLOTS := 8

## Rook's ring of totems: seven carved poles round a trodden circle about
## 9 m across, each turned to face the middle, a little crooked, ringed with
## stones at the foot. The eighth slot, toward -Z, is Anchor_carving (the
## day's totem, spawned there, faces the middle as the anchor does);
## Anchor_chimes is just in from the +Z side, for the bone chimes.
static func totem_ring() -> Node3D:
	var root := PropKit.root("totem_ring")
	PropKit.add_mesh(root, PropKit.mesh("totem_ring", _totem_ring_mesh))
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	for i in range(1, RING_SLOTS):
		var angle := TAU * float(i) / RING_SLOTS + PI + rng.randf_range(-0.12, 0.12)
		var at := Vector3(sin(angle), 0.0, cos(angle)) * (RING_RADIUS + rng.randf_range(-0.35, 0.35))
		var size := rng.randf_range(0.72, 1.08)
		var turn := Vector3(rng.randf_range(-3.5, 3.5), rad_to_deg(angle) + rng.randf_range(-10.0, 10.0), rng.randf_range(-3.5, 3.5))
		PropKit.add_prop(root, "totem", MeshKit.xf(at, turn, Vector3.ONE * size))
	PropKit.marker(root, "Anchor_carving", Vector3(0, 0, -RING_RADIUS), 180.0)
	PropKit.marker(root, "Anchor_chimes", Vector3(0.6, 0, RING_RADIUS - 1.4), 180.0)
	return root


static func _totem_ring_mesh() -> ArrayMesh:
	var k := MeshKit.new(72)
	# The trodden circle, and a ring of half-sunk stones along its edge.
	k.flat(MeshKit.xf(Vector3(0, 0.012, 0)), k.splotch(RING_RADIUS + 0.5, 22, 0.22), Color("54432f"))
	for i in 30:
		var a := TAU * i / 30.0 + k.rng.randf_range(-0.05, 0.05)
		var r := RING_RADIUS + 0.9 + k.rng.randf_range(-0.15, 0.15)
		var size := k.rng.randf_range(0.09, 0.18)
		k.blob(MeshKit.xf(Vector3(sin(a) * r, 0.0, cos(a) * r), Vector3(0, k.rng.randf_range(0, 180), 0)),
			Vector3(size * 1.3, size * 0.7, size), STONE.darkened(k.rng.randf_range(0.0, 0.25)), 1, 0.25, true, 0.0)
	# Stones heaped round each pole's foot (and the carving's slot).
	for i in RING_SLOTS:
		var a := TAU * float(i) / RING_SLOTS + PI
		var foot := Vector3(sin(a), 0.0, cos(a)) * RING_RADIUS
		for j in 5:
			var off := Vector3(k.rng.randf_range(-0.45, 0.45), 0.0, k.rng.randf_range(-0.45, 0.45))
			if off.length() < 0.26:
				off = off.normalized() * 0.3 if off.length() > 0.01 else Vector3(0.3, 0, 0)
			var size := k.rng.randf_range(0.08, 0.15)
			k.blob(MeshKit.xf(foot + off), Vector3(size * 1.2, size * 0.8, size), STONE.darkened(k.rng.randf_range(0.05, 0.3)), 1, 0.25, true, 0.0)
	# In the middle: a flat stone with a few small bones laid on it.
	k.blob(MeshKit.xf(Vector3(-0.4, 0.0, -0.3), Vector3(0, 25, 0)), Vector3(0.55, 0.14, 0.4), STONE.darkened(0.1), 1, 0.12, true, 0.0)
	for i in 4:
		var c := Vector3(-0.4 + k.rng.randf_range(-0.3, 0.3), 0.15, -0.3 + k.rng.randf_range(-0.2, 0.2))
		var d := Vector3(k.rng.randf_range(-0.12, 0.12), 0.0, k.rng.randf_range(-0.12, 0.12))
		PropsRemains.add_bone(k, c - d, c + d, 0.015, BONE.darkened(0.08))
	return k.commit()


# --- wind chimes -------------------------------------------------------------

## Bones and tin cans hanging on strings from a branch frame; they swing
## gently (child "Chimes" is a Sway node).
static func wind_chimes() -> Node3D:
	var root := PropKit.root("wind_chimes")
	PropKit.add_mesh(root, PropKit.mesh("wind_chimes_frame", _chime_frame_mesh))
	var sway := Sway.new()
	sway.name = "Chimes"
	sway.amplitude_deg = 9.0
	sway.speed = 0.5
	root.add_child(sway)
	var kinds := ["bone", "can", "bone", "skull", "can", "bone", "can"]
	for i in kinds.size():
		var x := -0.75 + i * 0.25
		var length := 0.35 + float((i * 37) % 5) * 0.12
		var pivot := Node3D.new()
		pivot.name = "Chime%d" % i
		pivot.position = Vector3(x, 2.05 + x * 0.04, 0)
		sway.add_child(pivot)
		var key := "chime_%s_%d" % [kinds[i], int(length * 100)]
		var kind: String = kinds[i]
		PropKit.add_mesh(pivot, PropKit.mesh(key, func() -> ArrayMesh: return _chime_mesh(kind, length)))
	var sb := PropKit.body(root)
	PropKit.cylinder(sb, Vector3(-1.0, 0, 0), 0.07, 2.2)
	PropKit.cylinder(sb, Vector3(1.0, 0, 0), 0.07, 2.2)
	return root


static func _chime_frame_mesh() -> ArrayMesh:
	var k := MeshKit.new(48)
	var wood := Color("6a5644")
	for x: float in [-1.0, 1.0]:
		k.cyl_between(Vector3(x, -0.05, 0), Vector3(x * 0.98, 1.9, 0), 0.06, 0.045, 6, wood)
		k.cyl_between(Vector3(x * 0.98, 1.85, 0), Vector3(x * 0.85, 2.25, 0.05), 0.035, 0.02, 5, wood)
		k.cyl_between(Vector3(x * 0.98, 1.85, 0), Vector3(x * 1.12, 2.25, -0.05), 0.035, 0.02, 5, wood)
	k.cyl_between(Vector3(-1.15, 2.05, 0), Vector3(1.15, 2.1, 0), 0.04, 0.03, 6, wood.darkened(0.1))
	return k.commit()


## One chime below its pivot: a string of `length` and a bone, can or skull.
static func _chime_mesh(kind: String, length: float) -> ArrayMesh:
	var k := MeshKit.new(49 + int(length * 100))
	k.cyl_between(Vector3(0, 0.0, 0), Vector3(0, -length, 0), 0.004, 0.004, 3, ROPE, false)
	var end := Vector3(0, -length, 0)
	match kind:
		"can":
			var can := MeshKit.xf(end + Vector3(0, -0.13, 0))
			k.cyl(can, 0.045, 0.045, 0.13, 10, Color("a6aaa8"))
			k.band(can * MeshKit.xf(Vector3(0, 0.05, 0)), 0.046, 0.04, 10, Color("8a5a3a"))
		"skull":
			add_skull(k, MeshKit.xf(end + Vector3(0, -0.28, 0)), 0.55)
		_:
			PropsRemains.add_bone(k, end + Vector3(0, -0.02, 0), end + Vector3(0.02, -0.3, 0), 0.016, BONE)
	return k.commit()


# --- log seat ----------------------------------------------------------------

## A weathered fallen log to sit on, about 1.9 m long and 0.35 m high, lying
## along X with moss on top and two broken-off branch stubs.
static func log_seat() -> Node3D:
	var root := PropKit.root("log_seat")
	PropKit.add_mesh(root, PropKit.mesh("log_seat", _log_seat_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.16, 0.02)), Vector3(1.9, 0.32, 0.32))
	return root


static func _log_seat_mesh() -> ArrayMesh:
	var k := MeshKit.new(61)
	var a := Vector3(-0.95, 0.17, 0.0)
	var b := Vector3(0.95, 0.15, 0.05)
	k.cyl_between(a, b, 0.17, 0.15, 10, WEATHERED)
	# Pale end grain where it broke and was sawn.
	k.blob(MeshKit.xf(a + Vector3(-0.005, 0, 0)), Vector3(0.012, 0.15, 0.15), WEATHERED.lightened(0.3), 1)
	k.blob(MeshKit.xf(b + Vector3(0.005, 0, 0)), Vector3(0.012, 0.13, 0.13), WEATHERED.lightened(0.25), 1)
	# Branch stubs.
	k.cyl_between(Vector3(-0.35, 0.22, -0.12), Vector3(-0.42, 0.34, -0.3), 0.05, 0.03, 6, LOG)
	k.cyl_between(Vector3(0.5, 0.24, 0.1), Vector3(0.62, 0.3, 0.3), 0.04, 0.025, 6, LOG)
	# Moss along the top and a little at the foot.
	k.blob(MeshKit.xf(Vector3(0.15, 0.31, 0.02)), Vector3(0.5, 0.035, 0.1), Color("5f6b3a"), 1, 0.2)
	k.blob(MeshKit.xf(Vector3(-0.7, 0.02, 0.16)), Vector3(0.22, 0.04, 0.12), Color("56603a"), 1, 0.3, false, 0.0)
	return k.commit()
