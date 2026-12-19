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
	_portal_dressing(k)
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
			var wet := clampf(1.0 - absf(cx) / 3.2, 0.0, 1.0) * clampf((5.0 - cy) / 3.0, 0.0, 1.0)
			shade = shade.darkened(wet * 0.25 + maxf(noise.get_noise_2d(cx * 2.0, cy * 0.4), 0.0) * 0.3)
			k.tri_facing(a, b, c, k.vary(shade, 0.018), Vector3.FORWARD)
			k.tri_facing(a, c, d, k.vary(shade, 0.018), Vector3.FORWARD)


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


## The adit's short tunnel: rough hacked rock (a displaced ring per slice,
## pushed back from the collider) growing darker inward, a dirt floor, and a
## black quad where the light gives up.
static func _adit(k: MeshKit) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 23
	noise.frequency = 1.3
	var slices := 10
	var ring := 12
	var rings: Array[PackedVector3Array] = []
	for s in slices + 1:
		var z := DEPTH * s / slices
		var pts := PackedVector3Array()
		for r in ring + 1:
			var u := float(r) / ring
			var base: Vector3
			var out: Vector3
			if u < 0.3:
				base = Vector3(-HALF_W, HEIGHT * u / 0.3, z)
				out = Vector3.LEFT
			elif u < 0.7:
				base = Vector3(lerpf(-HALF_W, HALF_W, (u - 0.3) / 0.4), HEIGHT, z)
				out = Vector3.UP
			else:
				base = Vector3(HALF_W, HEIGHT * (1.0 - u) / 0.3, z)
				out = Vector3.RIGHT
			var push := 0.0 if (r == 0 or r == ring or s == 0) else (noise.get_noise_3d(base.x, base.y, z) * 0.5 + 0.5) * 0.3
			pts.append(base + out * push)
		rings.append(pts)
	for s in slices:
		var dark := float(s) / slices
		for r in ring:
			var a := rings[s][r]
			var b := rings[s][r + 1]
			var c := rings[s + 1][r + 1]
			var d := rings[s + 1][r]
			var inward := -((a + c) * 0.5 - Vector3(0, HEIGHT * 0.45, (a.z + c.z) * 0.5)).normalized()
			var shade := ROCK.darkened(0.25 + dark * 0.6 + k.rng.randf_range(0.0, 0.08))
			k.tri_facing(a, b, c, shade, inward)
			k.tri_facing(a, c, d, shade, inward)
		var z0 := DEPTH * s / slices
		var z1 := DEPTH * (s + 1) / slices
		k.quad_facing(Vector3(-HALF_W, 0.0, z0), Vector3(HALF_W, 0.0, z0), Vector3(HALF_W, 0.0, z1),
			Vector3(-HALF_W, 0.0, z1), Color("4a4034").darkened(0.1 + dark * 0.6), Vector3.UP)
	k.quad_facing(Vector3(-HALF_W - 0.2, 0.0, -0.6), Vector3(HALF_W + 0.2, 0.0, -0.6), Vector3(HALF_W, 0.0, 0.0),
		Vector3(-HALF_W, 0.0, 0.0), Color("4e4438"), Vector3.UP)
	k.use(MeshKit.GLOW)
	k.quad_facing(Vector3(-HALF_W - 0.4, 0, DEPTH - 0.02), Vector3(HALF_W + 0.4, 0, DEPTH - 0.02), Vector3(HALF_W + 0.4, HEIGHT + 0.4, DEPTH - 0.02),
		Vector3(-HALF_W - 0.4, HEIGHT + 0.4, DEPTH - 0.02), Color.BLACK, Vector3.FORWARD)
	k.use(MeshKit.SOLID)


## Timber sets of rough round logs: the big portal frame and two inside,
## lagging overhead, and a barricade of boards across the opening that has
## been torn mostly away (two still hang from the left post). Roots dangle
## over the cap and water stains run down the rock below it.
static func _frame(k: MeshKit) -> void:
	for z: float in [0.0, 1.5, 2.85]:
		var c := TIMBER.darkened(z * 0.22)
		var r := 0.15 if z == 0.0 else 0.11
		for side: float in [-1.0, 1.0]:
			var x := side * (HALF_W + r - 0.04)
			Rustic.round_log(k, Vector3(x, -0.05, z), Vector3(x - side * 0.05, HEIGHT + 0.1, z + 0.02), r, Rustic.wood(k, c, 1.0), false)
		var cap_r := 0.17 if z == 0.0 else 0.11
		var sag := 0.06 if z == 0.0 else 0.0
		Rustic.round_log(k, Vector3(-HALF_W - 0.55, HEIGHT + cap_r - 0.02, z), Vector3(HALF_W + 0.55, HEIGHT + cap_r - 0.02 - sag, z), cap_r, Rustic.wood(k, c), z == 0.0)
	for i in 7:
		if i == 4:
			continue
		var x := -HALF_W + 0.18 + i * 0.36
		k.box(MeshKit.xf(Vector3(x, HEIGHT - 0.04, DEPTH * 0.5), Vector3(k.rng.randf_range(-1.0, 1.0), 0, 0)), Vector3(0.3, 0.04, DEPTH), TIMBER.darkened(0.35 + (i % 2) * 0.08))
	k.box(MeshKit.xf(Vector3(-HALF_W + 0.18 + 4 * 0.36, HEIGHT - 0.5, 1.9), Vector3(-30, 0, 0)), Vector3(0.3, 0.04, 1.4), TIMBER.darkened(0.4))
	# Barricade remains: two boards hanging off nails on the left post, one
	# across the top corner, the rest kicked to the ground.
	var post := Vector3(-HALF_W - 0.1, 0, -0.18)
	for i in 2:
		var hang := post + Vector3(0, 1.0 + i * 0.75, 0)
		var ang := deg_to_rad(64.0 + i * 14.0)
		var end := hang + Vector3(cos(ang) * 1.3, -sin(ang) * 1.3 * 0.6, -0.04 * i)
		var t := Transform3D(Basis.looking_at(end - hang, Vector3.BACK).rotated(Vector3.UP, 0.0), (hang + end) * 0.5)
		Rustic.board(k, t, Vector3(0.2, 0.03, 1.3), Color("7a6a52"))
		Rustic.nails(k, MeshKit.xf(hang + Vector3(0, 0, -0.02)), PackedVector3Array([Vector3.ZERO]))
	var top := MeshKit.xf(Vector3(0.75, HEIGHT - 0.25, -0.2), Vector3(0, 0, -32))
	Rustic.board(k, top, Vector3(1.2, 0.2, 0.03), Color("8a7a62"))
	k.text(top * MeshKit.xf(Vector3(0, 0, -0.02), Vector3(0, 180, 0)), "KEEP OUT", 0.018, Color("7a2a20"))
	for i in 3:
		Rustic.board(k, MeshKit.xf(Vector3(k.rng.randf_range(-1.6, 1.2), 0.03 + i * 0.03, k.rng.randf_range(-2.4, -1.0)), Vector3(0, k.rng.randf_range(-60, 60), 0)),
			Vector3(0.2, 0.03, k.rng.randf_range(1.0, 1.4)), Color("6a5a46"), 0.0)
	for i in 9:
		var p := Vector3(k.rng.randf_range(-2.2, 2.2), HEIGHT + 0.35 + k.rng.randf_range(0.0, 0.3), k.rng.randf_range(-0.25, 0.1))
		var drop := k.rng.randf_range(0.3, 1.0)
		k.tube(PackedVector3Array([p, p + Vector3(k.rng.randf_range(-0.1, 0.1), -drop * 0.5, -0.06), p + Vector3(k.rng.randf_range(-0.15, 0.15), -drop, -0.04)]),
			0.012, 3, Color("4a3a2a"), false, 0.003)
	for i in 6:
		var x := k.rng.randf_range(-3.5, 3.5)
		if absf(x) < HALF_W + 0.4:
			continue
		var y := k.rng.randf_range(0.6, 2.4)
		k.box(MeshKit.xf(Vector3(x, y, -0.05), Vector3(0, 0, k.rng.randf_range(-4, 4))), Vector3(k.rng.randf_range(0.1, 0.25), k.rng.randf_range(1.0, 2.0), 0.01), Color("2e2a24"))


## A bucket rusted through, an old lamp, a deer's leg bone and a scatter of
## smaller bones dragged out of the dark: something lives in there.
static func _portal_dressing(k: MeshKit) -> void:
	k.cyl(MeshKit.xf(Vector3(-1.9, 0.12, -2.6), Vector3(0, 0, 80)), 0.15, 0.13, 0.3, 10, RUST.darkened(0.2), true, true)
	k.band(MeshKit.xf(Vector3(-1.75, 0.13, -2.6), Vector3(0, 0, 80)), 0.155, 0.015, 10, RUST.darkened(0.4))
	var bone := Rustic.BONE.darkened(0.15)
	PropsRemains.add_bone(k, Vector3(0.6, 0.04, -1.2), Vector3(1.0, 0.05, -1.65), 0.03, bone)
	for i in 6:
		var p := Vector3(k.rng.randf_range(-0.9, 0.9), 0.02, k.rng.randf_range(-1.8, 1.4))
		var d := Vector3(k.rng.randf_range(-1, 1), 0, k.rng.randf_range(-1, 1)).normalized() * k.rng.randf_range(0.05, 0.12)
		PropsRemains.add_bone(k, p - d, p + d, 0.01, bone.darkened(k.rng.randf_range(0.0, 0.3)))
	k.tube(PackedVector3Array([Vector3(0.2, 0.01, 0.6), Vector3(0.1, 0.01, -0.2), Vector3(0.3, 0.01, -1.0), Vector3(0.6, 0.01, -1.5)]), 0.05, 4, Color("2a1e18"), false, 0.02)
	Rustic.cobweb(k, Vector3(HALF_W + 0.02, HEIGHT - 0.02, 1.5), Vector3(HALF_W - 0.5, HEIGHT - 0.02, 1.45), Vector3(HALF_W + 0.02, HEIGHT - 0.55, 1.4))
	Rustic.cobweb(k, Vector3(-HALF_W - 0.02, HEIGHT - 0.02, 0.15), Vector3(-HALF_W + 0.45, HEIGHT - 0.02, 0.2), Vector3(-HALF_W - 0.02, HEIGHT - 0.5, 0.2))


## A faded DANGER sign on a leaning post, facing -Z, the paint peeling.
static func _danger_sign(k: MeshKit, t: Transform3D) -> void:
	k.cyl_between(t * Vector3(0, 0, 0.05), t * Vector3(0, 1.7, 0.05), 0.06, 0.05, 7, Rustic.wood(k, TIMBER))
	var board := t * MeshKit.xf(Vector3(0, 1.4, 0))
	Rustic.sign_board(k, board, Vector2(1.0, 0.56), Color("c8bca4"), PackedStringArray(["DANGER", "UNSAFE MINE", "KEEP OUT"]), Color("6a2a20"), 0.02)
	Rustic.nails(k, board * MeshKit.xf(Vector3(0, 0, -0.02)), PackedVector3Array([Vector3(0, 0.2, 0), Vector3(0, -0.2, 0)]))
	k.box(board * MeshKit.xf(Vector3(0.38, -0.2, -0.02), Vector3(0, 0, 30)), Vector3(0.22, 0.14, 0.012), Color("2a2622"))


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
