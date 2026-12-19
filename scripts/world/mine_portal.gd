class_name MinePortal
extends RefCounted
## The Silver Hollow Mine's entrance: a timber-framed adit (2.5 m wide, 2.6 m
## tall) in a rock face about 14 m wide and 8 m tall. The opening faces -Z;
## its short tunnel runs 3 m into +Z and ends in black. Outside lie broken
## rails, a rusted ore cart and a faded DANGER sign. The origin is on the
## ground at the middle of the opening.

const HALF_W := 1.25
const HEIGHT := 2.6
const DEPTH := 3.0
const ROCK := Color("6e665c")
const TIMBER := Color("6a5038")
const RUST := Color("8a4a2a")
const STEP := 0.5


## Builds the portal: rock face, adit, rails, cart, sign, colliders and the
## anchors Anchor_inside (1 m into the opening) and Anchor_outside (2 m out).
static func build() -> Node3D:
	var root := PropKit.root("mine_portal")
	PropKit.add_mesh(root, PropKit.mesh("mine_portal", _portal_mesh))
	_colliders(root)
	PropKit.marker(root, "Anchor_inside", Vector3(0, 0, 1.0))
	PropKit.marker(root, "Anchor_outside", Vector3(0, 0, -2.0), 180)
	return root


static func _portal_mesh() -> ArrayMesh:
	var k := MeshKit.new(81)
	_cliff(k)
	_mound(k)
	_adit(k)
	_frame(k)
	_rails(k)
	_ore_cart(k, MeshKit.xf(Vector3(2.7, 0, -4.6), Vector3(0, 24, 18)))
	_danger_sign(k, MeshKit.xf(Vector3(-2.4, 0, -1.1), Vector3(0, -12, 4)))
	_rubble(k)
	return k.commit()


## How far back (+Z) the rock face sits at (x, y): flush around the opening,
## lumpy elsewhere, curving away into the hill at the sides and top.
static func _face_depth(noise: FastNoiseLite, x: float, y: float) -> float:
	var hole := maxf(absf(x) - HALF_W - 0.3, y - HEIGHT - 0.4)
	var lump := (noise.get_noise_2d(x, y) * 0.5 + 0.5) * 0.9 * smoothstep(0.0, 1.2, hole)
	var side := maxf(absf(x) - 4.0, 0.0)
	var top := maxf(y - 5.5, 0.0)
	return lump + side * side * 0.22 + top * top * 0.35


## The rock face: a displaced grid with a hole for the opening.
static func _cliff(k: MeshKit) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.35
	var nx := int(14.0 / STEP)
	var ny := int(9.5 / STEP)
	var pts: Array[PackedVector3Array] = []
	for j in ny + 1:
		var row := PackedVector3Array()
		for i in nx + 1:
			var x := -7.0 + i * STEP
			var y := -1.5 + j * STEP
			# Ragged outline: pull the outer ring in a little.
			var edge := i == 0 or i == nx or j == ny
			var z := _face_depth(noise, x, y) + (0.6 if edge else 0.0)
			row.append(Vector3(x, y, z))
		pts.append(row)
	for j in ny:
		for i in nx:
			var cx := -7.0 + (i + 0.5) * STEP
			var cy := -1.5 + (j + 0.5) * STEP
			if absf(cx) < HALF_W + 0.25 and cy < HEIGHT + 0.4:
				continue
			var a := pts[j][i]
			var b := pts[j][i + 1]
			var c := pts[j + 1][i + 1]
			var d := pts[j + 1][i]
			# Strata: wobbly horizontal bands of three tones.
			var band := int(floor(cy * 1.1 + noise.get_noise_2d(cx * 0.6, 40.0) * 2.5)) % 3
			var shade := [ROCK, ROCK.darkened(0.1), ROCK.lightened(0.06)][absi(band)] as Color
			k.tri_facing(a, b, c, k.vary(shade, 0.05), Vector3.FORWARD)
			k.tri_facing(a, c, d, k.vary(shade, 0.05), Vector3.FORWARD)


## Big faceted boulders behind and beside the face, so it reads as the end
## of a hill rather than a wall.
static func _mound(k: MeshKit) -> void:
	k.blob(MeshKit.xf(Vector3(0, 7.2, 5.5)), Vector3(7.8, 3.6, 6.0), ROCK.darkened(0.05), 1, 0.12, true)
	for side: float in [-1.0, 1.0]:
		k.blob(MeshKit.xf(Vector3(side * 7.6, 2.2, 2.6)), Vector3(2.6, 4.2, 3.4), ROCK, 1, 0.15, true)
		k.blob(MeshKit.xf(Vector3(side * 5.6, 6.4, 2.4)), Vector3(2.4, 2.2, 2.6), ROCK.lightened(0.04), 1, 0.15, true)
		k.blob(MeshKit.xf(Vector3(side * 8.6, 0.2, -0.6)), Vector3(1.6, 1.3, 1.5), ROCK.darkened(0.08), 1, 0.2, true)
	k.blob(MeshKit.xf(Vector3(-3.4, 0.3, -0.3)), Vector3(0.9, 0.7, 0.8), ROCK.darkened(0.05), 1, 0.2, true)
	k.blob(MeshKit.xf(Vector3(4.1, 0.2, -0.4)), Vector3(1.1, 0.8, 0.9), ROCK, 1, 0.2, true)
	# Grass and moss tufts along the ledges.
	for p: Vector3 in [Vector3(-4.5, 5.7, 1.6), Vector3(3.0, 6.6, 2.2), Vector3(5.8, 4.2, 1.2), Vector3(-6.0, 3.2, 1.5)]:
		k.blob(MeshKit.xf(p), Vector3(0.9, 0.25, 0.6), Color("5e6a3a"), 1, 0.25, true)


## The adit's short tunnel: dirt floor, rock walls and ceiling growing darker
## inward, lagging boards overhead and a black quad where the light gives up.
static func _adit(k: MeshKit) -> void:
	var slices := 6
	for s in slices:
		var z0 := DEPTH * s / slices
		var z1 := DEPTH * (s + 1) / slices
		var dark := float(s) / slices
		var c0 := ROCK.darkened(0.25 + dark * 0.6)
		var floor_c := Color("4a4034").darkened(0.1 + dark * 0.6)
		for side: float in [-1.0, 1.0]:
			k.quad_facing(Vector3(side * HALF_W, 0, z0), Vector3(side * HALF_W, 0, z1), Vector3(side * HALF_W, HEIGHT, z1),
				Vector3(side * HALF_W, HEIGHT, z0), c0, Vector3(-side, 0, 0))
		k.quad_facing(Vector3(-HALF_W, HEIGHT, z0), Vector3(HALF_W, HEIGHT, z0), Vector3(HALF_W, HEIGHT, z1),
			Vector3(-HALF_W, HEIGHT, z1), c0.darkened(0.1), Vector3.DOWN)
		k.quad_facing(Vector3(-HALF_W, 0.0, z0), Vector3(HALF_W, 0.0, z0), Vector3(HALF_W, 0.0, z1),
			Vector3(-HALF_W, 0.0, z1), floor_c, Vector3.UP)
	# The floor runs a little out of the opening.
	k.quad_facing(Vector3(-HALF_W - 0.2, 0.0, -0.6), Vector3(HALF_W + 0.2, 0.0, -0.6), Vector3(HALF_W, 0.0, 0.0),
		Vector3(-HALF_W, 0.0, 0.0), Color("4e4438"), Vector3.UP)
	k.use(MeshKit.GLOW)
	k.quad_facing(Vector3(-HALF_W, 0, DEPTH - 0.02), Vector3(HALF_W, 0, DEPTH - 0.02), Vector3(HALF_W, HEIGHT, DEPTH - 0.02),
		Vector3(-HALF_W, HEIGHT, DEPTH - 0.02), Color.BLACK, Vector3.FORWARD)
	k.use(MeshKit.SOLID)


## Timber sets: the big portal frame and two sets inside, with lagging.
static func _frame(k: MeshKit) -> void:
	for z: float in [0.0, 1.5, 2.85]:
		var c := TIMBER.darkened(z * 0.22)
		var post := 0.28 if z == 0.0 else 0.2
		for side: float in [-1.0, 1.0]:
			var x := side * (HALF_W + post * 0.5 - 0.02)
			k.box(MeshKit.xf(Vector3(x, HEIGHT * 0.5 + 0.05, z), Vector3(0, 0, side * 1.5)), Vector3(post, HEIGHT + 0.2, post), k.vary(c, 0.06))
		var cap := Vector3(HALF_W * 2 + 0.9, 0.3, 0.32) if z == 0.0 else Vector3(HALF_W * 2 + 0.1, 0.2, 0.2)
		k.box(MeshKit.xf(Vector3(0, HEIGHT + cap.y * 0.5 - 0.02, z), Vector3(0, 0, 1.2 if z == 0.0 else 0.0)), cap, k.vary(c, 0.06))
	for i in 7:
		var x := -HALF_W + 0.18 + i * 0.36
		k.box(MeshKit.xf(Vector3(x, HEIGHT - 0.04, DEPTH * 0.5)), Vector3(0.3, 0.04, DEPTH), TIMBER.darkened(0.35 + (i % 2) * 0.08))
	# A crooked brace and a plank nailed across the top corner.
	k.box(MeshKit.xf(Vector3(-0.9, 2.2, -0.2), Vector3(0, 0, 38)), Vector3(0.9, 0.12, 0.05), TIMBER.lightened(0.06))


## Broken narrow-gauge track running out of the adit.
static func _rails(k: MeshKit) -> void:
	var gauge := 0.3
	for i in 14:
		var z := DEPTH - 0.3 - i * 0.68
		if i == 9 or i == 11:
			continue
		var skew := k.rng.randf_range(-8.0, 8.0) + (24.0 if i == 10 else 0.0)
		k.box(MeshKit.xf(Vector3(k.rng.randf_range(-0.05, 0.05), 0.03, z), Vector3(0, skew, 0)), Vector3(1.0, 0.07, 0.16), Color("4a3a2a"))
	for side: float in [-1.0, 1.0]:
		var x := side * gauge
		k.box_span(Transform3D.IDENTITY, Vector3(x - 0.025, 0.06, -3.4), Vector3(x + 0.025, 0.12, DEPTH - 0.1), RUST.darkened(0.1))
	# Past the break the left rail is bent up and away, the right one lies loose.
	k.box(MeshKit.along(Vector3(-gauge, 0.09, -3.4), Vector3(-0.9, 0.35, -5.6)) * MeshKit.xf(Vector3(0, 1.15, 0)),
		Vector3(0.05, 2.3, 0.06), RUST)
	k.box(MeshKit.xf(Vector3(0.7, 0.04, -6.0), Vector3(0, 28, 0)), Vector3(0.05, 0.06, 2.4), RUST.darkened(0.15))
	for i in 3:
		k.box(MeshKit.xf(Vector3(k.rng.randf_range(-0.6, 0.8), 0.04, -7.0 - i * 0.9), Vector3(0, k.rng.randf_range(-40, 40), 0)),
			Vector3(0.9, 0.07, 0.15), Color("4a3a2a").darkened(0.1))


## A rusted ore cart: tapered hopper on a frame with four flanged wheels.
static func _ore_cart(k: MeshKit, t: Transform3D) -> void:
	var hopper := PackedVector2Array([Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(0.62, 0.62), Vector2(-0.62, 0.62)])
	k.prism(t * MeshKit.xf(Vector3(0, 0.38, 0)), hopper, 1.0, RUST, RUST.darkened(0.15))
	k.box(t * MeshKit.xf(Vector3(0, 0.98, 0)), Vector3(1.3, 0.06, 1.06), RUST.darkened(0.3))
	k.box(t * MeshKit.xf(Vector3(0, 0.3, 0)), Vector3(0.8, 0.12, 1.1), Color("3a3430"))
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.36, 0.36]:
			k.cyl(t * MeshKit.xf(Vector3(x, 0.17, z), Vector3(0, 0, 90)), 0.17, 0.17, 0.08, 10, Color("3a3430"))
	for z: float in [-0.25, 0.25]:
		k.box(t * MeshKit.xf(Vector3(0, 0.68, z)), Vector3(1.12, 0.05, 1.08), RUST.darkened(0.25))
	# Rocks still in the hopper.
	k.blob(t * MeshKit.xf(Vector3(0, 0.95, 0)), Vector3(0.5, 0.16, 0.38), Color("6a625a"), 1, 0.3, true)


## A faded DANGER sign on a leaning post, facing -Z.
static func _danger_sign(k: MeshKit, t: Transform3D) -> void:
	k.box(t * MeshKit.xf(Vector3(0, 0.85, 0.05)), Vector3(0.11, 1.7, 0.11), TIMBER.darkened(0.1))
	k.box(t * MeshKit.xf(Vector3(0, 1.4, 0)), Vector3(1.0, 0.56, 0.04), Color("ddd2bc"))
	k.box(t * MeshKit.xf(Vector3(0, 1.57, -0.022)), Vector3(0.96, 0.18, 0.006), Color("b4645a"))
	var face := t * MeshKit.xf(Vector3(0, 0, -0.027), Vector3(0, 180, 0))
	k.text(face * MeshKit.xf(Vector3(0, 1.57, 0)), "DANGER", 0.026, Color("ece2cc"))
	k.text(face * MeshKit.xf(Vector3(0, 1.36, 0)), "UNSAFE MINE", 0.018, Color("4a4038"))
	k.text(face * MeshKit.xf(Vector3(0, 1.22, 0)), "KEEP OUT", 0.018, Color("4a4038"))
	# A corner of the board has rotted off and the paint is flaking.
	k.box(t * MeshKit.xf(Vector3(0.36, 1.2, -0.025), Vector3(0, 0, 30)), Vector3(0.2, 0.12, 0.01), Color("8a7a64"))


## Fallen rock and a scatter of tailings around the opening.
static func _rubble(k: MeshKit) -> void:
	for i in 16:
		var p := Vector3(k.rng.randf_range(-6.0, 6.0), 0.0, k.rng.randf_range(-6.0, -0.4))
		if absf(p.x) < 1.6 and p.z > -3.0:
			continue
		var r := k.rng.randf_range(0.12, 0.35)
		k.blob(MeshKit.xf(p, Vector3(0, k.rng.randf() * 360.0, 0)), Vector3(r * 1.3, r * 0.7, r), ROCK.darkened(k.rng.randf_range(0.0, 0.2)), 0, 0.25, true)
	k.flat(MeshKit.xf(Vector3(-4.2, 0.02, -1.0)), k.splotch(1.8, 10), Color("7a6650"))
	k.flat(MeshKit.xf(Vector3(4.6, 0.02, -2.2)), k.splotch(2.2, 10), Color("8a6a4a"))


static func _colliders(root: Node3D) -> void:
	var rock := PropKit.body(root, "Collision", "rock")
	PropKit.box_span(rock, Vector3(-4.5, -1.5, 0.05), Vector3(-HALF_W, 8.0, 6.0))
	PropKit.box_span(rock, Vector3(HALF_W, -1.5, 0.05), Vector3(4.5, 8.0, 6.0))
	PropKit.box_span(rock, Vector3(-9.0, -1.5, 1.0), Vector3(-4.5, 7.0, 6.0))
	PropKit.box_span(rock, Vector3(4.5, -1.5, 1.0), Vector3(9.0, 7.0, 6.0))
	PropKit.box_span(rock, Vector3(-HALF_W, HEIGHT, 0.05), Vector3(HALF_W, 8.0, 6.0))
	PropKit.box_span(rock, Vector3(-HALF_W, -1.0, DEPTH), Vector3(HALF_W, HEIGHT, 6.0))
	PropKit.box_span(rock, Vector3(-HALF_W - 0.3, 0, -0.16), Vector3(-HALF_W + 0.02, HEIGHT + 0.3, 0.16))
	PropKit.box_span(rock, Vector3(HALF_W - 0.02, 0, -0.16), Vector3(HALF_W + 0.3, HEIGHT + 0.3, 0.16))
	var floor_body := PropKit.body(root, "Floor", "gravel")
	PropKit.box_span(floor_body, Vector3(-HALF_W, -0.5, -0.6), Vector3(HALF_W, 0.0, DEPTH))
	var props := PropKit.body(root, "Props")
	PropKit.box(props, MeshKit.xf(Vector3(2.7, 0.5, -4.6), Vector3(0, 24, 18)), Vector3(1.2, 1.0, 1.1))
	PropKit.cylinder(props, Vector3(-2.4, 0, -1.05), 0.08, 1.7)
