class_name PropsItems
extends RefCounted
## Small hand-sized and furniture props: logbook, radio, cot, notebook, trail
## camera, collars, the paw bag, paper, crate, shell, sign and lantern, and
## June's shotgun (in her hands, NpcFigure, or leaning by her door). Built
## for PropFactory; each faces -Z with its origin on the ground (or table top)
## under its center.

const PAPER := Color("ece3c8")
const INK := Color("47506a")
const BONE := Color("e0d6bc")
const BRASS := Color("c9a24a")
const COLLAR_BELT := Color("2f2a25")
const COLLAR_BOX := Color("59625a")
const WOOD := Color("a07a4c")
const WOOD_DARK := Color("6a4a2e")


# --- logbook -----------------------------------------------------------------

## Open hardback logbook lying flat (spine along Z).
static func logbook() -> Node3D:
	var root := PropKit.root("logbook")
	PropKit.add_mesh(root, PropKit.mesh("logbook", _logbook_mesh))
	return root


static func _logbook_mesh() -> ArrayMesh:
	var k := MeshKit.new(11)
	var cover := Color("2f4f3e")
	k.box(MeshKit.xf(Vector3(-0.108, 0.004, 0)), Vector3(0.216, 0.008, 0.31), cover)
	k.box(MeshKit.xf(Vector3(0.108, 0.004, 0)), Vector3(0.216, 0.008, 0.31), cover)
	k.box(MeshKit.xf(Vector3(0, 0.006, 0)), Vector3(0.02, 0.012, 0.312), Color("8a2e26"))
	for side: float in [-1.0, 1.0]:
		var outline := PackedVector2Array([
			Vector2(0.006, 0.008), Vector2(0.204, 0.008), Vector2(0.204, 0.022),
			Vector2(0.03, 0.027), Vector2(0.006, 0.017)])
		if side < 0.0:
			for i in outline.size():
				outline[i] = Vector2(-outline[i].x, outline[i].y)
		k.prism(MeshKit.xf(Vector3.ZERO), outline, 0.29, PAPER, PAPER.darkened(0.12))
		_logbook_lines(k, side)
	k.cyl_between(Vector3(0.05, 0.034, 0.08), Vector3(0.17, 0.034, -0.02), 0.005, 0.005, 6, Color("23314a"))
	k.use(MeshKit.CLOTH).quad_facing(Vector3(-0.004, 0.024, -0.1), Vector3(0.004, 0.024, -0.1),
		Vector3(0.006, 0.002, -0.19), Vector3(-0.002, 0.002, -0.19), Color("a8322a"), Vector3.UP)
	return k.commit()


## Handwritten lines on one page: short dark strokes following the page top.
static func _logbook_lines(k: MeshKit, side: float) -> void:
	for row in 11:
		var z := -0.12 + row * 0.022
		var x0 := 0.04
		var x1 := k.rng.randf_range(0.11, 0.18)
		var y0 := _page_height(x0) + 0.0006
		var y1 := _page_height(x1) + 0.0006
		var a := Vector3(x0 * side, y0, z - 0.002)
		var b := Vector3(x1 * side, y1, z - 0.002)
		k.quad_facing(a, b, b + Vector3(0, 0, 0.004), a + Vector3(0, 0, 0.004), INK, Vector3.UP)


static func _page_height(x: float) -> float:
	return lerpf(0.027, 0.022, clampf((x - 0.03) / 0.174, 0.0, 1.0))


# --- cabin radio -------------------------------------------------------------

## Base-station VHF radio with a hand mic on a coiled cord and an antenna
## cable running off the back. About 0.4 m wide; sits on a table.
static func cabin_radio() -> Node3D:
	var root := PropKit.root("cabin_radio")
	PropKit.add_mesh(root, PropKit.mesh("cabin_radio", _radio_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.07, 0)), Vector3(0.4, 0.14, 0.3))
	return root


static func _radio_mesh() -> ArrayMesh:
	var k := MeshKit.new(12)
	var shell := Color("3a3f42")
	var panel := Color("23272a")
	k.box(MeshKit.xf(Vector3(0, 0.075, 0)), Vector3(0.36, 0.12, 0.26), shell)
	for x: float in [-0.15, 0.15]:
		for z: float in [-0.1, 0.1]:
			k.box(MeshKit.xf(Vector3(x, 0.008, z)), Vector3(0.03, 0.016, 0.03), Color("1c1c1c"))
	k.box(MeshKit.xf(Vector3(0, 0.075, -0.132)), Vector3(0.34, 0.1, 0.006), panel)
	# Speaker grille on the right.
	for i in 6:
		k.box(MeshKit.xf(Vector3(0.1, 0.05 + i * 0.011, -0.136)), Vector3(0.1, 0.004, 0.004), Color("101214"))
	# Knobs and buttons.
	for i in 3:
		var x := -0.14 + i * 0.05
		k.cyl_between(Vector3(x, 0.05, -0.135), Vector3(x, 0.05, -0.155), 0.012, 0.011, 10, Color("c8c4b8"))
	for i in 4:
		k.box(MeshKit.xf(Vector3(-0.005 + i * 0.016, 0.05, -0.137)), Vector3(0.011, 0.008, 0.006), Color("d0a040"))
	k.box(MeshKit.xf(Vector3(-0.155, 0.13, -0.05)), Vector3(0.014, 0.01, 0.14), Color("6a6e70"))
	# Hand mic hanging on a hook at the side, cord coiling to the front.
	k.box(MeshKit.xf(Vector3(0.188, 0.11, -0.06)), Vector3(0.016, 0.02, 0.02), Color("1c1c1c"))
	k.box(MeshKit.xf(Vector3(0.205, 0.07, -0.06), Vector3(0, 0, 4)), Vector3(0.035, 0.1, 0.06), Color("1e1f21"))
	k.box(MeshKit.xf(Vector3(0.222, 0.08, -0.06), Vector3(0, 0, 4)), Vector3(0.004, 0.012, 0.02), Color("b03a2e"))
	var coil := PackedVector3Array()
	for i in 40:
		var t := float(i) / 39.0
		var center := Vector3(0.2, 0.02, -0.06).lerp(Vector3(0.12, 0.03, -0.13), t)
		coil.append(center + Vector3(0.012 * cos(t * 30.0), 0.012 * sin(t * 30.0), 0.0))
	k.tube(coil, 0.003, 4, Color("141414"), false)
	# Antenna cable off the back, up toward the wall.
	k.tube(PackedVector3Array([Vector3(0.1, 0.06, 0.13), Vector3(0.12, 0.03, 0.2),
		Vector3(0.14, 0.02, 0.27), Vector3(0.15, 0.2, 0.31), Vector3(0.15, 0.6, 0.31)]),
		0.006, 6, Color("1a1a1a"))
	k.use(MeshKit.GLOW).box(MeshKit.xf(Vector3(-0.09, 0.098, -0.136)), Vector3(0.12, 0.028, 0.004), Color("9ad08a"))
	return k.commit()


# --- cot ---------------------------------------------------------------------

## Camp cot with a sleeping bag, 2 m long along Z, pillow at +Z.
static func bed() -> Node3D:
	var root := PropKit.root("bed")
	PropKit.add_mesh(root, PropKit.mesh("bed", _bed_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.25, 0)), Vector3(0.8, 0.5, 2.0))
	return root


static func _bed_mesh() -> ArrayMesh:
	var k := MeshKit.new(13)
	build_cot(k, Transform3D.IDENTITY, Color("a8442e"))
	return k.commit()


## A cot with a sleeping bag (shared with the cabins' bunks). Top of the
## sleeping bag is about 0.5 m up.
static func build_cot(k: MeshKit, t: Transform3D, bag: Color) -> void:
	var frame := Color("5e5a4c")
	for x: float in [-0.37, 0.37]:
		k.box(t * MeshKit.xf(Vector3(x, 0.4, 0)), Vector3(0.04, 0.04, 2.0), frame)
	for z: float in [-0.9, 0.0, 0.9]:
		k.cyl_between(t * Vector3(-0.36, 0.02, z - 0.08), t * Vector3(0.36, 0.4, z + 0.08), 0.015, 0.015, 5, frame)
		k.cyl_between(t * Vector3(0.36, 0.02, z - 0.08), t * Vector3(-0.36, 0.4, z + 0.08), 0.015, 0.015, 5, frame)
	k.box(t * MeshKit.xf(Vector3(0, 0.41, 0)), Vector3(0.74, 0.02, 1.96), Color("6b6a48"))
	for i in 5:
		var z := -0.78 + i * 0.27
		k.blob(t * MeshKit.xf(Vector3(0, 0.46, z)), Vector3(0.34, 0.07, 0.17), bag, 1)
	k.blob(t * MeshKit.xf(Vector3(0.02, 0.47, 0.52), Vector3(0, 0, 8)), Vector3(0.33, 0.05, 0.16), Color("d8c39a"), 1)
	k.blob(t * MeshKit.xf(Vector3(0, 0.47, 0.82)), Vector3(0.25, 0.06, 0.13), Color("e2dccb"), 1)


## A bedroll for a co-op crew member on a cabin floor: a foam pad and a
## sleeping bag, head toward +Z. Its top is about 0.13 m up.
static func bedroll() -> Node3D:
	var root := PropKit.root("bedroll")
	PropKit.add_mesh(root, PropKit.mesh("bedroll", _bedroll_mesh))
	return root


static func _bedroll_mesh() -> ArrayMesh:
	var k := MeshKit.new(29)
	k.box(MeshKit.xf(Vector3(0, 0.01, 0)), Vector3(0.62, 0.02, 1.92), Color("4f5a3c"))
	for i in 5:
		var z := -0.72 + i * 0.27
		k.blob(MeshKit.xf(Vector3(0, 0.07, z)), Vector3(0.3, 0.06, 0.17), Color("355a72"), 1)
	k.blob(MeshKit.xf(Vector3(0.02, 0.08, 0.5), Vector3(0, 0, 7)), Vector3(0.29, 0.045, 0.15), Color("c8b48a"), 1)
	k.blob(MeshKit.xf(Vector3(0, 0.075, 0.8)), Vector3(0.22, 0.05, 0.12), Color("e2dccb"), 1)
	return k.commit()


# --- notebook ----------------------------------------------------------------

## Small yellow field notebook with an elastic band.
static func notebook() -> Node3D:
	var root := PropKit.root("notebook")
	PropKit.add_mesh(root, PropKit.mesh("notebook", _notebook_mesh))
	return root


static func _notebook_mesh() -> ArrayMesh:
	var k := MeshKit.new(14)
	k.box(MeshKit.xf(Vector3(0, 0.007, 0)), Vector3(0.1, 0.014, 0.15), Color("d8ae38"))
	k.box(MeshKit.xf(Vector3(0.002, 0.007, 0)), Vector3(0.098, 0.01, 0.146), PAPER)
	k.box(MeshKit.xf(Vector3(0.035, 0.0072, 0)), Vector3(0.006, 0.0156, 0.152), Color("1e1e1e"))
	k.box(MeshKit.xf(Vector3(-0.0505, 0.007, 0)), Vector3(0.003, 0.015, 0.15), Color("8a6a22"))
	return k.commit()


# --- trail camera ------------------------------------------------------------

## Camo trail camera strapped to a short wooden post, lens facing -Z.
static func trail_camera() -> Node3D:
	var root := PropKit.root("trail_camera")
	PropKit.add_mesh(root, PropKit.mesh("trail_camera", _trail_camera_mesh))
	var sb := PropKit.body(root)
	PropKit.cylinder(sb, Vector3.ZERO, 0.07, 1.15)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.75, -0.11)), Vector3(0.13, 0.18, 0.09))
	return root


static func _trail_camera_mesh() -> ArrayMesh:
	var k := MeshKit.new(15)
	k.cyl(MeshKit.xf(Vector3.ZERO), 0.06, 0.05, 1.15, 7, Color("7a6248"), true, false)
	k.cyl(MeshKit.xf(Vector3(0, 1.15, 0)), 0.05, 0.0, 0.04, 7, Color("9a8462"), false, false)
	_trail_camera_body(k, MeshKit.xf(Vector3(0, 0.75, -0.105)))
	# Strap around camera and post.
	k.band(MeshKit.xf(Vector3(0, 0.75, -0.05), Vector3.ZERO, Vector3(1.0, 1.0, 1.65)), 0.068, 0.03, 14, Color("1e1e1a"))
	return k.commit()


## The trail camera on its own, strapped to a stake: origin on the stake's
## axis at the camera's middle, the camera on the -Z side with its lens
## facing -Z, the strap round both (FlaggedPost puts it on its stake).
static func strapped_trail_camera() -> Node3D:
	var root := PropKit.root("strapped_trail_camera")
	PropKit.add_mesh(root, PropKit.mesh("strapped_trail_camera", _strapped_trail_camera_mesh))
	return root


static func _strapped_trail_camera_mesh() -> ArrayMesh:
	var k := MeshKit.new(15)
	_trail_camera_body(k, MeshKit.xf(Vector3(0, 0, -STAKE_RADIUS - 0.04)))
	k.band(MeshKit.xf(Vector3(0, 0, -0.04), Vector3.ZERO, Vector3(1.0, 1.0, 1.32)), 0.064, 0.03, 14, Color("1e1e1a"))
	return k.commit()


## The camo camera body (12 x 17 x 8 cm) centered on `body`, lens toward -Z:
## camo patches, lens, infrared panel and sensor.
static func _trail_camera_body(k: MeshKit, body: Transform3D) -> void:
	k.box(body, Vector3(0.12, 0.17, 0.08), Color("5c5a3a"))
	var patches := [Color("6e4a2e"), Color("394a2a"), Color("8a7a50"), Color("2e3424")]
	for i in 9:
		var c: Color = patches[i % patches.size()]
		var x := k.rng.randf_range(-0.045, 0.045)
		var y := k.rng.randf_range(-0.07, 0.07)
		var side := i % 3
		if side == 0:
			k.box(body * MeshKit.xf(Vector3(x, y, -0.041)), Vector3(0.035, 0.028, 0.004), c)
		elif side == 1:
			k.box(body * MeshKit.xf(Vector3(0.061, y, x * 0.6)), Vector3(0.004, 0.03, 0.03), c)
		else:
			k.box(body * MeshKit.xf(Vector3(-0.061, y, x * 0.6)), Vector3(0.004, 0.03, 0.03), c)
	k.cyl_between(body * Vector3(0, 0.02, -0.04), body * Vector3(0, 0.02, -0.05), 0.026, 0.026, 12, Color("1a1a1a"))
	k.cyl_between(body * Vector3(0, 0.02, -0.05), body * Vector3(0, 0.02, -0.052), 0.018, 0.018, 12, Color("3a4a5e"))
	k.box(body * MeshKit.xf(Vector3(0, 0.063, -0.042)), Vector3(0.07, 0.025, 0.004), Color("2a1414"))
	k.blob(body * MeshKit.xf(Vector3(0, -0.045, -0.04)), Vector3(0.014, 0.014, 0.01), Color("d8d8d0"), 1)


# --- flagged stake -----------------------------------------------------------

## The flagged stake's pole: its radius and height.
const STAKE_RADIUS := 0.038
const STAKE_HEIGHT := 1.55
## Where the flagging tape is tied round it.
const TAPE_HEIGHT := 1.42
const FLAGGING := Color("f26b1d")


## A weathered wooden stake driven into the ground with a strip of orange
## flagging tape tied round near its top: it marks where something goes (a
## trail camera, FlaggedPost). The tape's loose ends are a separate mesh,
## "Tails", hanging from the knot so they can stir in the wind.
static func flagged_stake() -> Node3D:
	var root := PropKit.root("flagged_stake")
	PropKit.add_mesh(root, PropKit.mesh("flagged_stake", _flagged_stake_mesh))
	var tails := PropKit.add_mesh(root, PropKit.mesh("flagging_tails", _flagging_tails_mesh), "Tails",
		MeshKit.xf(Vector3(0, TAPE_HEIGHT, -STAKE_RADIUS)), false)
	tails.set_meta(&"rest", tails.transform)
	var sb := PropKit.body(root)
	PropKit.cylinder(sb, Vector3.ZERO, 0.05, STAKE_HEIGHT)
	return root


static func _flagged_stake_mesh() -> ArrayMesh:
	var k := MeshKit.new(23)
	k.cyl(MeshKit.xf(Vector3(0, -0.15, 0)), STAKE_RADIUS + 0.004, STAKE_RADIUS - 0.004, STAKE_HEIGHT + 0.15, 7,
		Color("7a6248"), false, false)
	k.cyl(MeshKit.xf(Vector3(0, STAKE_HEIGHT, 0)), STAKE_RADIUS - 0.004, 0.012, 0.035, 7, Color("9a8462"), false, false)
	# A little loose earth round its foot where it was driven in.
	k.blob(MeshKit.xf(Vector3(0, 0, 0)), Vector3(0.11, 0.03, 0.11), Color("5a4630"), 1, 0.25, true, 0.0)
	k.use(MeshKit.CLOTH)
	k.band(MeshKit.xf(Vector3(0, TAPE_HEIGHT, 0)), STAKE_RADIUS + 0.003, 0.03, 10, FLAGGING)
	k.blob(MeshKit.xf(Vector3(0, TAPE_HEIGHT, -STAKE_RADIUS - 0.006)), Vector3(0.014, 0.017, 0.01), FLAGGING.darkened(0.1), 0)
	return k.commit()


## The tape's two loose ends, hanging from the knot (the origin) and lifting
## a little away from the stake, toward -Z.
static func _flagging_tails_mesh() -> ArrayMesh:
	var k := MeshKit.new(24)
	k.use(MeshKit.CLOTH)
	for tail: Array in [[0.012, 0.3, 0.06], [-0.01, 0.24, -0.05]]:
		var side: float = tail[0]
		var length: float = tail[1]
		var drift: float = tail[2]
		var w := 0.013
		var steps := 4
		for i in steps:
			var a := float(i) / steps
			var b := float(i + 1) / steps
			var pa := Vector3(side + drift * a * a, -length * a, -0.07 * a)
			var pb := Vector3(side + drift * b * b, -length * b, -0.07 * b)
			k.quad_facing(pa + Vector3(-w, 0, 0), pa + Vector3(w, 0, 0), pb + Vector3(w, 0, 0), pb + Vector3(-w, 0, 0),
				FLAGGING.lightened(0.05 * i), Vector3(0, 0, -1))
	return k.commit()


# --- collars -----------------------------------------------------------------

## Burlap sack slumped open with radio collars spilling out toward -Z.
static func collar_sack() -> Node3D:
	var root := PropKit.root("collar_sack")
	PropKit.add_mesh(root, PropKit.mesh("collar_sack", _collar_sack_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.22, 0.05)), Vector3(0.6, 0.44, 0.55))
	return root


static func _collar_sack_mesh() -> ArrayMesh:
	var k := MeshKit.new(16)
	var burlap := Color("a88a5e")
	k.blob(MeshKit.xf(Vector3(0, 0.2, 0.08)), Vector3(0.3, 0.22, 0.26), burlap, 2, 0.08, true, -0.75)
	k.blob(MeshKit.xf(Vector3(0, 0.33, -0.1), Vector3(-35, 0, 0)), Vector3(0.22, 0.12, 0.16), burlap.darkened(0.08), 1, 0.12, true)
	k.blob(MeshKit.xf(Vector3(0, 0.37, -0.18), Vector3(-55, 0, 0)), Vector3(0.15, 0.03, 0.09), Color("2c241a"), 1)
	for i in 5:
		var y := 0.06 + i * 0.07
		k.band(MeshKit.xf(Vector3(0, y, 0.08)), 0.26 - absf(y - 0.2) * 0.4, 0.008, 12, burlap.darkened(0.2))
	add_collar(k, MeshKit.xf(Vector3(-0.12, 0.05, -0.36), Vector3(0, 30, 0)), false, Color("2f2a25"))
	add_collar(k, MeshKit.xf(Vector3(0.18, 0.05, -0.32), Vector3(8, -50, 0)), false, Color("6a4a26"))
	add_collar(k, MeshKit.xf(Vector3(0.0, 0.12, -0.22), Vector3(-40, 10, 0)), false, Color("2f2a25"))
	add_collar(k, MeshKit.xf(Vector3(0.3, 0.05, -0.05), Vector3(0, 80, 0)), false, Color("3c3a36"))
	return k.commit()


## A single VHF radio collar, its strap cleanly cut, lying on the ground.
static func cut_collar() -> Node3D:
	var root := PropKit.root("cut_collar")
	PropKit.add_mesh(root, PropKit.mesh("cut_collar", _cut_collar_mesh))
	return root


static func _cut_collar_mesh() -> ArrayMesh:
	var k := MeshKit.new(17)
	add_collar(k, MeshKit.xf(Vector3(0, 0.0, 0)), true, COLLAR_BELT)
	return k.commit()


## Adds a collar lying on its side at `t`: a belt ring, the transmitter box at
## the bottom and a whip antenna. `cut` opens the ring with clean cut ends.
static func add_collar(k: MeshKit, t: Transform3D, cut: bool, belt: Color) -> void:
	var r := 0.12
	var gap := 0.55 if cut else 0.0
	var ring := t * MeshKit.xf(Vector3(0, 0.025, 0), Vector3(0, 90.0 + rad_to_deg(gap * 0.5), 0))
	k.use(MeshKit.CLOTH).band(ring, r, 0.045, 22, belt, TAU - gap)
	k.band(ring, r - 0.006, 0.045, 22, belt.darkened(0.2), TAU - gap)
	k.use(MeshKit.SOLID)
	if cut:
		for a: float in [0.0, TAU - gap]:
			var d := Vector3(cos(a), 0, sin(a))
			k.box(ring * MeshKit.xf(d * (r - 0.003), Vector3(0, -rad_to_deg(a), 0)), Vector3(0.008, 0.045, 0.004), Color("c8b89a"))
	var box_t := t * MeshKit.xf(Vector3(0, 0.03, r + 0.02))
	k.box(box_t, Vector3(0.08, 0.06, 0.05), COLLAR_BOX)
	k.box(box_t * MeshKit.xf(Vector3(0.0, 0.0, 0.026)), Vector3(0.05, 0.03, 0.004), Color("d8b42e"))
	k.tube(PackedVector3Array([t * Vector3(0.03, 0.03, r + 0.04), t * Vector3(0.12, 0.012, r + 0.1),
		t * Vector3(0.25, 0.006, r + 0.12)]), 0.003, 4, Color("222222"))


# --- food bag ----------------------------------------------------------------

## Cal's food: a green nylon stuff sack, drawstring cinched, with a smaller
## orange sack strapped to it. About 0.45 m tall; no collider (it is carried).
static func food_bag() -> Node3D:
	var root := PropKit.root("food_bag")
	PropKit.add_mesh(root, PropKit.mesh("food_bag", _food_bag_mesh))
	return root


static func _food_bag_mesh() -> ArrayMesh:
	var k := MeshKit.new(37)
	var nylon := Color("3f5a3c")
	var orange := Color("b8612e")
	var cord := Color("1e1d1a")
	# The main sack: lumpy with tins and packets, flat on the bottom.
	k.blob(MeshKit.xf(Vector3(0, 0.19, 0)), Vector3(0.15, 0.2, 0.13), nylon, 2, 0.1, false, -0.85)
	# Gathered neck and the puckered top above the cinch.
	k.cyl(MeshKit.xf(Vector3(0, 0.36, 0)), 0.1, 0.045, 0.06, 10, nylon.darkened(0.08))
	k.blob(MeshKit.xf(Vector3(0, 0.425, 0)), Vector3(0.06, 0.04, 0.055), nylon.lightened(0.05), 1, 0.25)
	k.band(MeshKit.xf(Vector3(0, 0.395, 0)), 0.048, 0.012, 10, cord)
	# Drawstring tails and the toggle.
	k.tube(PackedVector3Array([Vector3(0.04, 0.395, 0.03), Vector3(0.08, 0.36, 0.08), Vector3(0.09, 0.3, 0.1)]), 0.006, 5, cord)
	k.tube(PackedVector3Array([Vector3(0.03, 0.395, 0.04), Vector3(0.05, 0.34, 0.1), Vector3(0.04, 0.27, 0.12)]), 0.006, 5, cord)
	k.cyl(MeshKit.xf(Vector3(0.075, 0.34, 0.09), Vector3(30, 0, 20)), 0.014, 0.014, 0.03, 6, Color("2a2a2a"))
	# A white label patch and a carry loop.
	k.box(MeshKit.xf(Vector3(0, 0.2, 0.128), Vector3(-6, 0, 0)), Vector3(0.09, 0.06, 0.006), Color("d8d2c0"))
	k.band(MeshKit.xf(Vector3(0, 0.455, 0), Vector3(90, 0, 0)), 0.03, 0.012, 8, cord.lightened(0.1), PI)
	# The smaller orange sack strapped to its side.
	k.blob(MeshKit.xf(Vector3(-0.15, 0.1, 0.02), Vector3(0, 0, 8)), Vector3(0.075, 0.1, 0.07), orange, 1, 0.12, false, -0.9)
	k.band(MeshKit.xf(Vector3(-0.15, 0.2, 0.02)), 0.035, 0.01, 8, cord)
	k.band(MeshKit.xf(Vector3(-0.05, 0.12, 0), Vector3(0, 0, 90)), 0.15, 0.018, 12, Color("2b2b2b"))
	return k.commit()


# --- paw bag -----------------------------------------------------------------

## Radii of the bread bag's body, and the height of its middle.
const BAG_SIZE := Vector3(0.25, 0.072, 0.105)
const BAG_MID_Y := 0.07
const BAG_PLASTIC := Color(0.93, 0.95, 0.97, 0.34)
const BAG_PRINT := Color("f2c12e")
const BAG_PRINT_RED := Color("c8302a")
const BAG_PRINT_BLUE := Color("2c5ca8")
const WOLF_FUR := Color("7a746c")


## A printed plastic bread bag, crumpled and twist-tied shut, with four
## severed wolf paws in a smear of blood inside. About 0.6 m long (along X),
## lying on its side: a bright printed band round its middle shows from far
## off, the clear ends show the paws. No collider. Photos look for it at its
## middle (meta "photo_point"), not 0.6 m above it.
static func paw_bag() -> Node3D:
	var root := PropKit.root("paw_bag")
	PropKit.add_mesh(root, PropKit.mesh("paw_bag", _paw_bag_mesh))
	root.set_meta(&"photo_point", Vector3(0.0, BAG_MID_Y, 0.0))
	return root


static func _paw_bag_mesh() -> ArrayMesh:
	var k := MeshKit.new(18)
	_add_paw(k, MeshKit.xf(Vector3(-0.14, 0.03, 0.04), Vector3(0, 95, 0)))
	_add_paw(k, MeshKit.xf(Vector3(-0.03, 0.03, -0.045), Vector3(0, -80, 6)))
	_add_paw(k, MeshKit.xf(Vector3(0.11, 0.032, 0.035), Vector3(0, 70, -6)))
	_add_paw(k, MeshKit.xf(Vector3(0.0, 0.08, 0.012), Vector3(18, 115, 14)))
	k.color_jitter = 0.0
	# Blood pooled along the bottom, then the crumpled bag, bunched at the
	# neck with a tail of plastic past the tie.
	k.use(MeshKit.CLEAR)
	k.blob(MeshKit.xf(Vector3(0.0, 0.012, 0.0)), Vector3(0.21, 0.016, 0.082), Color(0.42, 0.03, 0.03, 0.75), 1, 0.15)
	k.blob(MeshKit.xf(Vector3(0.0, BAG_MID_Y, 0.0)), BAG_SIZE, BAG_PLASTIC, 2, 0.07, true, -0.86)
	k.cyl_between(Vector3(0.22, 0.068, 0.0), Vector3(0.3, 0.06, 0.005), 0.06, 0.014, 9, Color(0.93, 0.95, 0.97, 0.5))
	k.blob(MeshKit.xf(Vector3(0.345, 0.06, 0.008), Vector3(0, 10, 20)), Vector3(0.05, 0.03, 0.055),
		Color(0.93, 0.95, 0.97, 0.45), 1, 0.35, true)
	# The print: a bright band round the middle, red and blue stripes either
	# side, the name across the top.
	k.use(MeshKit.SOLID)
	_bag_band(k, 0.0, 0.17, BAG_PRINT, false)
	for side: float in [-1.0, 1.0]:
		_bag_band(k, side * 0.096, 0.018, BAG_PRINT_RED, true)
		_bag_band(k, side * 0.116, 0.009, BAG_PRINT_BLUE, true)
	k.text(MeshKit.xf(Vector3(0.0, BAG_MID_Y + BAG_SIZE.y * 1.1 + 0.0015, 0.0), Vector3(-90, 180, 0)), "BREAD", 0.008, BAG_PRINT_RED)
	# The twist tie, its ends twisted up.
	var tie := Color("2e8a3a")
	k.band(Transform3D(Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD), Vector3(0.302, 0.06, 0.005)), 0.016, 0.009, 8, tie)
	k.tube(PackedVector3Array([Vector3(0.302, 0.073, 0.01), Vector3(0.308, 0.092, 0.02), Vector3(0.32, 0.1, 0.012)]), 0.0028, 4, tie)
	k.tube(PackedVector3Array([Vector3(0.302, 0.073, 0.0), Vector3(0.298, 0.094, -0.012), Vector3(0.306, 0.104, -0.02)]), 0.0028, 4, tie)
	return k.commit()


## A printed ring round the bag at `x` (from its middle), `width` wide.
## `taper` follows the bag narrowing toward its ends; the main band doesn't,
## so the name printed flat across its top sits on it.
static func _bag_band(k: MeshKit, x: float, width: float, color: Color, taper: bool) -> void:
	var shrink := sqrt(maxf(1.0 - (x / BAG_SIZE.x) * (x / BAG_SIZE.x), 0.2)) if taper else 1.0
	var basis := Basis(Vector3(0.0, BAG_SIZE.y * 1.1 * shrink, 0.0), Vector3.RIGHT, Vector3(0.0, 0.0, -BAG_SIZE.z * 1.06 * shrink))
	k.band(Transform3D(basis, Vector3(x, BAG_MID_Y, 0.0)), 1.0, width, 22, color)


## A wolf's paw cut off above the wrist, toes toward t's -Z: the foot, four
## toes with dark claws, the pads, and the cut leg, red round a white bone.
static func _add_paw(k: MeshKit, t: Transform3D) -> void:
	var dark := Color("1c1917")
	k.blob(t, Vector3(0.036, 0.024, 0.05), WOLF_FUR, 1, 0.08)
	for i in 4:
		var toe := t * MeshKit.xf(Vector3(-0.024 + i * 0.016, -0.002, -0.047 + absf(i - 1.5) * 0.008))
		k.blob(toe, Vector3(0.0105, 0.011, 0.014), WOLF_FUR.lightened(0.06), 0)
		k.cyl_between(toe * Vector3(0, -0.002, -0.011), toe * Vector3(0, -0.008, -0.026), 0.0038, 0.0005, 4, dark)
	k.blob(t * MeshKit.xf(Vector3(0.0, -0.018, -0.008)), Vector3(0.022, 0.006, 0.024), dark, 0)
	k.cyl_between(t * Vector3(0.0, 0.004, 0.028), t * Vector3(0.0, 0.014, 0.088), 0.023, 0.021, 7, WOLF_FUR.darkened(0.12))
	k.blob(t * MeshKit.xf(Vector3(0.0, 0.014, 0.089)), Vector3(0.021, 0.021, 0.005), Color("8a2620"), 1)
	k.blob(t * MeshKit.xf(Vector3(0.0, 0.015, 0.093)), Vector3(0.006, 0.006, 0.003), BONE, 0)


# --- paper -------------------------------------------------------------------

## A tri-folded letter lying on the ground, one panel lifted.
static func letter() -> Node3D:
	var root := PropKit.root("letter")
	PropKit.add_mesh(root, PropKit.mesh("letter", _letter_mesh))
	return root


static func _letter_mesh() -> ArrayMesh:
	var k := MeshKit.new(19)
	var paper := Color("e8dcbc")
	k.use(MeshKit.CLOTH)
	var w := 0.1
	var d := 0.035
	k.quad_facing(Vector3(-w, 0.004, -d), Vector3(w, 0.004, -d), Vector3(w, 0.004, d), Vector3(-w, 0.004, d), paper, Vector3.UP)
	k.quad_facing(Vector3(-w, 0.004, d), Vector3(w, 0.004, d), Vector3(w, 0.008, d + 0.07), Vector3(-w, 0.008, d + 0.07), paper.darkened(0.04), Vector3.UP)
	var lift := Vector3(0, sin(0.45) * 0.07, -cos(0.45) * 0.07)
	k.quad_facing(Vector3(-w, 0.006, -d), Vector3(w, 0.006, -d), Vector3(w, 0.006, -d) + lift, Vector3(-w, 0.006, -d) + lift, paper.lightened(0.03), Vector3.UP)
	for row in 4:
		var z := -0.02 + row * 0.012
		var x1 := k.rng.randf_range(0.0, 0.08)
		k.quad_facing(Vector3(-0.08, 0.0045, z), Vector3(x1, 0.0045, z), Vector3(x1, 0.0045, z + 0.002), Vector3(-0.08, 0.0045, z + 0.002), Color("6a6250"), Vector3.UP)
	return k.commit()


## Raven skull on a flat stone beside a rolled note tied with twine.
static func raven_skull_note() -> Node3D:
	var root := PropKit.root("raven_skull_note")
	PropKit.add_mesh(root, PropKit.mesh("raven_skull_note", _raven_skull_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.05, 0)), Vector3(0.52, 0.1, 0.38))
	return root


static func _raven_skull_mesh() -> ArrayMesh:
	var k := MeshKit.new(20)
	k.blob(MeshKit.xf(Vector3(0, 0.0, 0)), Vector3(0.28, 0.08, 0.2), Color("7e7a74"), 1, 0.12, true, 0.0)
	var skull := MeshKit.xf(Vector3(-0.04, 0.105, 0.02), Vector3(0, -25, 0))
	k.blob(skull, Vector3(0.032, 0.028, 0.036), BONE, 1)
	k.blob(skull * MeshKit.xf(Vector3(0, -0.006, -0.025)), Vector3(0.024, 0.02, 0.02), BONE.darkened(0.05), 1)
	for sx: float in [-1.0, 1.0]:
		k.blob(skull * MeshKit.xf(Vector3(sx * 0.02, 0.004, -0.022)), Vector3(0.009, 0.01, 0.01), Color("2a2420"), 0)
	k.cyl_between(skull * Vector3(0, -0.006, -0.035), skull * Vector3(0, -0.016, -0.1), 0.012, 0.002, 6, Color("2e2b2a"))
	var note := MeshKit.xf(Vector3(0.11, 0.095, -0.04), Vector3(0, 20, 90))
	k.cyl(note * MeshKit.xf(Vector3(0, -0.065, 0)), 0.014, 0.014, 0.13, 10, Color("e6dcc0"))
	k.band(note, 0.0155, 0.006, 10, Color("7a5a36"))
	return k.commit()


## The day 7 warning as it hangs on the cabin door: a raven skull nailed
## through to the planks, and under it a note nailed at the top, "GO HOME /
## BEFORE / SNOW" in pencil block letters, with fresh scratches in the wood
## round both nails. Its back is flat at z = 0 (on the door's face), its
## front toward +Z; it has no collider (the door has one). Mounted on the
## door with a spawn's "mount" (Spawner), so it swings with it.
static func raven_skull_door() -> Node3D:
	var root := PropKit.root("raven_skull_door")
	PropKit.add_mesh(root, PropKit.mesh("raven_skull_door", _raven_skull_door_mesh))
	return root


static func _raven_skull_door_mesh() -> ArrayMesh:
	var k := MeshKit.new(23)
	var iron := Color("3a3632")
	# Scratches in the wood round where the nails went in.
	for i in 7:
		var at := Vector3(k.rng.randf_range(-0.05, 0.05), k.rng.randf_range(0.1, 0.2), 0.0008)
		k.box(MeshKit.xf(at, Vector3(0, 0, k.rng.randf_range(-60, 60))), Vector3(k.rng.randf_range(0.02, 0.05), 0.0025, 0.0015), Color("a8916c"))
	# The note, a little crooked, nailed at the top.
	var paper := MeshKit.xf(Vector3(0, -0.06, 0.0015), Vector3(0, 0, 3.5))
	k.box(paper, Vector3(0.15, 0.2, 0.002), Color("e6dcc0"))
	var pencil := Color("2e2a28")
	for line: Array in [["GO HOME", 0.042], ["BEFORE", -0.002], ["SNOW", -0.046]]:
		k.text(paper * MeshKit.xf(Vector3(0, float(line[1]), 0.0013)), str(line[0]), 0.0045, pencil)
	var top := paper * Vector3(0, 0.085, 0.0)
	k.cyl_between(top, top + Vector3(0, 0, 0.006), 0.0025, 0.0025, 6, iron)
	k.cyl_between(top + Vector3(0, 0, 0.006), top + Vector3(0, 0, 0.0075), 0.006, 0.006, 8, iron)
	# The skull above it, beak down, nailed through the crown.
	# (A touch larger than life, and the bare bone of the beak, so it reads
	# from the porch.)
	var skull := MeshKit.xf(Vector3(0, 0.165, 0.032))
	k.blob(skull, Vector3(0.03, 0.029, 0.032), BONE, 1)
	k.blob(skull * MeshKit.xf(Vector3(0, -0.015, 0.015)), Vector3(0.022, 0.017, 0.02), BONE.darkened(0.05), 1)
	for sx: float in [-1.0, 1.0]:
		k.blob(skull * MeshKit.xf(Vector3(sx * 0.016, -0.002, 0.024)), Vector3(0.01, 0.011, 0.007), Color("2a2420"), 0)
	k.cyl_between(skull * Vector3(0, -0.025, 0.02), skull * Vector3(0, -0.11, 0.03), 0.011, 0.002, 6, BONE.darkened(0.18))
	var nail := skull * Vector3(0, 0.008, 0.0)
	k.cyl_between(nail - Vector3(0, 0, 0.032), nail + Vector3(0, 0, 0.036), 0.003, 0.003, 6, iron)
	k.cyl_between(nail + Vector3(0, 0, 0.036), nail + Vector3(0, 0, 0.038), 0.0075, 0.0075, 8, iron)
	return k.commit()


# --- crate -------------------------------------------------------------------

## Wooden supply crate, 1.0 x 0.6 x 0.6 m, stenciled lid and front.
static func supply_crate() -> Node3D:
	var root := PropKit.root("supply_crate")
	PropKit.add_mesh(root, PropKit.mesh("supply_crate", _crate_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.3, 0)), Vector3(1.0, 0.6, 0.6))
	return root


static func _crate_mesh() -> ArrayMesh:
	var k := MeshKit.new(21)
	var ply := Color("b48c5a")
	k.box(MeshKit.xf(Vector3(0, 0.3, 0)), Vector3(0.96, 0.56, 0.56), Color("4a3826"))
	for i in 3:
		var y := 0.03 + 0.185 * i + 0.09
		k.box(MeshKit.xf(Vector3(0, y, 0)), Vector3(0.97, 0.17, 0.57), ply)
	for i in 4:
		var x := -0.36 + i * 0.24
		k.box(MeshKit.xf(Vector3(x, 0.585, 0)), Vector3(0.225, 0.03, 0.6), ply.lightened(0.05))
	for x: float in [-0.49, 0.49]:
		for z: float in [-0.29, 0.29]:
			k.box(MeshKit.xf(Vector3(x, 0.3, z)), Vector3(0.05, 0.6, 0.05), Color("8a6a40"))
	for x: float in [-0.25, 0.25]:
		k.box(MeshKit.xf(Vector3(x, 0.3, -0.292)), Vector3(0.06, 0.58, 0.02), Color("8a6a40"))
	var stencil := Color("2a2622")
	k.text(MeshKit.xf(Vector3(0, 0.601, -0.05), Vector3(-90, 0, 0)), "RESUPPLY", 0.022, stencil)
	k.text(MeshKit.xf(Vector3(0, 0.601, 0.1), Vector3(-90, 0, 0)), "ASHFALL BASIN", 0.012, stencil)
	k.text(MeshKit.xf(Vector3(0, 0.36, -0.302), Vector3(0, 180, 0)), "FRAGILE", 0.014, Color("8a2a22"))
	k.text(MeshKit.xf(Vector3(0, 0.25, -0.302), Vector3(0, 180, 0)), "THIS SIDE UP", 0.008, stencil)
	return k.commit()


# --- rifle shell -------------------------------------------------------------

## A spent brass rifle casing lying on its side (about 6 cm).
static func rifle_shell() -> Node3D:
	var root := PropKit.root("rifle_shell")
	PropKit.add_mesh(root, PropKit.mesh("rifle_shell", _shell_mesh))
	return root


static func _shell_mesh() -> ArrayMesh:
	var k := MeshKit.new(22)
	var profile := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.006, 0.0), Vector2(0.006, 0.0015), Vector2(0.0048, 0.002),
		Vector2(0.0052, 0.004), Vector2(0.0058, 0.045), Vector2(0.0045, 0.05), Vector2(0.0036, 0.052),
		Vector2(0.0036, 0.063), Vector2(0.0028, 0.063)])
	k.lathe(MeshKit.xf(Vector3(-0.03, 0.006, 0), Vector3(0, 0, -90)), profile, 10, BRASS)
	k.cyl(MeshKit.xf(Vector3(-0.0302, 0.006, 0), Vector3(0, 0, -90)), 0.0022, 0.0022, 0.0005, 8, Color("8a7a5a"))
	return k.commit()


# --- sign --------------------------------------------------------------------

## Wooden trail sign: a post with a blank board facing -Z at eye height.
## Anchor_text marks the middle of the board's face for a Label3D.
static func sign() -> Node3D:
	var root := PropKit.root("sign")
	PropKit.add_mesh(root, PropKit.mesh("sign", _sign_mesh))
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.95, 0)), Vector3(0.13, 1.9, 0.13))
	PropKit.box(sb, MeshKit.xf(Vector3(0, 1.55, -0.09)), Vector3(0.92, 0.38, 0.05))
	PropKit.marker(root, "Anchor_text", Vector3(0, 1.55, -0.116))
	return root


static func _sign_mesh() -> ArrayMesh:
	var k := MeshKit.new(23)
	k.box(MeshKit.xf(Vector3(0, 0.95, 0)), Vector3(0.12, 1.9, 0.12), Color("6e5236"))
	k.box(MeshKit.xf(Vector3(0, 1.91, 0)), Vector3(0.14, 0.03, 0.14), Color("5a4430"))
	k.box(MeshKit.xf(Vector3(0, 1.55, -0.09)), Vector3(0.9, 0.36, 0.04), Color("7a5a38"))
	k.box(MeshKit.xf(Vector3(0, 1.55, -0.1)), Vector3(0.8, 0.27, 0.03), Color("a8865a"))
	for x: float in [-0.3, 0.3]:
		k.cyl_between(Vector3(x, 1.55, -0.116), Vector3(x, 1.55, -0.12), 0.01, 0.01, 6, Color("4a4a48"))
	return k.commit()


# --- lantern -----------------------------------------------------------------

## Camp lantern with a warm, gently flickering light named "LanternLight".
static func lantern() -> Node3D:
	var root := PropKit.root("lantern")
	PropKit.add_mesh(root, PropKit.mesh("lantern", _lantern_mesh))
	var light := FlickerLight.new()
	light.name = "LanternLight"
	light.position = Vector3(0, 0.16, 0)
	light.light_color = Color("ffb35c")
	light.omni_range = 7.0
	light.omni_attenuation = 1.3
	light.base_energy = 1.4
	light.amount = 0.06
	light.speed = 0.4
	light.light_energy = 1.4
	root.add_child(light)
	return root


static func _lantern_mesh() -> ArrayMesh:
	var k := MeshKit.new(24)
	var green := Color("3d6a4c")
	k.lathe(MeshKit.xf(Vector3.ZERO), PackedVector2Array([Vector2(0, 0), Vector2(0.075, 0.0),
		Vector2(0.08, 0.02), Vector2(0.078, 0.06), Vector2(0.05, 0.07), Vector2(0, 0.07)]), 14, green)
	k.lathe(MeshKit.xf(Vector3(0, 0.205, 0)), PackedVector2Array([Vector2(0, 0), Vector2(0.07, 0.0),
		Vector2(0.075, 0.012), Vector2(0.04, 0.045), Vector2(0.015, 0.05), Vector2(0, 0.06)]), 14, green)
	for i in 3:
		var a := TAU * i / 3.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.062
		k.cyl_between(d + Vector3(0, 0.07, 0), d + Vector3(0, 0.205, 0), 0.004, 0.004, 4, Color("2a2a2a"))
	var bail := PackedVector3Array()
	for i in 9:
		var a := PI * i / 8.0
		bail.append(Vector3(cos(a) * 0.07, 0.24 + sin(a) * 0.08, 0))
	k.tube(bail, 0.003, 4, Color("6a6a68"))
	k.use(MeshKit.GLOW).lathe(MeshKit.xf(Vector3(0, 0.07, 0)), PackedVector2Array([Vector2(0.0, 0.0),
		Vector2(0.05, 0.0), Vector2(0.058, 0.06), Vector2(0.05, 0.135), Vector2(0, 0.135)]), 14, Color("ffd890"))
	return k.commit()


# --- shotgun -----------------------------------------------------------------

## How far a broken-open shotgun's barrels drop on the hinge, in degrees.
const SHOTGUN_OPEN_DEG := 38.0
const GUN_STEEL := Color("2a2b2e")
const GUN_STEEL_WORN := Color("6e6c66")
const GUN_WOOD := Color("6e4628")
## How far in front of a wall a leaning_shotgun() stands for its muzzle to
## touch the wall.
const LEAN_REACH := 0.33


## June's shotgun leaning against a wall, butt on the floor: origin under
## the butt, the wall on +Z about LEAN_REACH away.
static func leaning_shotgun() -> Node3D:
	var root := PropKit.root("leaning_shotgun")
	# Stood on its butt plate, muzzle up, the rib tipped about 14 degrees
	# onto the wall.
	var lean := Basis(Vector3.RIGHT, deg_to_rad(90.0 + 14.0))
	var heel := lean * Vector3(0.0, 0.002, 0.482)
	var mid := lean * Vector3(0.0, -0.06, 0.48)
	PropKit.add_mesh(root, shotgun_mesh(false), "Shotgun", Transform3D(lean, Vector3(-mid.x, -heel.y, -mid.z)))
	return root


## A worn side-by-side coach gun with outside hammers: dark steel barrels and
## action, a walnut fore-end and straight stock rubbed pale at the edges.
## Origin at the hinge pin, barrels toward -Z, rib up (+Y); the butt is about
## 0.47 m behind the pin. `open`: broken open, the barrels dropped
## SHOTGUN_OPEN_DEG on the hinge and the empty chambers showing.
static func shotgun_mesh(open: bool) -> ArrayMesh:
	return PropKit.mesh("shotgun_open" if open else "shotgun", func() -> ArrayMesh:
		var k := MeshKit.new(77)
		_shotgun_stock(k)
		var drop := Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(SHOTGUN_OPEN_DEG if open else 0.0)), Vector3.ZERO)
		_shotgun_barrels(k, drop)
		return k.commit())


## The action, hammers, trigger guard and stock: everything that stays put
## when the gun breaks open (shotgun_mesh frame).
static func _shotgun_stock(k: MeshKit) -> void:
	# Action body: the knuckle round the hinge pin, the flats the barrels lie
	# on, the standing breech and the bar back to the stock.
	k.cyl(MeshKit.xf(Vector3(-0.023, 0.0, 0.0), Vector3(0, 0, -90)), 0.011, 0.011, 0.046, 10, GUN_STEEL_WORN)
	k.box_span(Transform3D.IDENTITY, Vector3(-0.023, -0.01, -0.004), Vector3(0.023, 0.006, 0.056), GUN_STEEL_WORN)
	k.box_span(Transform3D.IDENTITY, Vector3(-0.023, -0.012, 0.056), Vector3(0.023, 0.046, 0.072), GUN_STEEL)
	k.box_span(Transform3D.IDENTITY, Vector3(-0.02, -0.01, 0.072), Vector3(0.02, 0.04, 0.115), GUN_STEEL_WORN.darkened(0.25))
	# Top lever and the tang running back over the wrist.
	k.box(MeshKit.xf(Vector3(0.006, 0.05, 0.092), Vector3(0, -12, 0)), Vector3(0.012, 0.008, 0.05), GUN_STEEL)
	k.box_span(Transform3D.IDENTITY, Vector3(-0.007, 0.038, 0.11), Vector3(0.007, 0.043, 0.16), GUN_STEEL)
	# Outside hammers, one each side, eared spurs curling back.
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 0.016, 0.036, 0.094)
		k.cyl_between(base, base + Vector3(0, 0.03, -0.012), 0.006, 0.005, 6, GUN_STEEL)
		k.cyl_between(base + Vector3(0, 0.03, -0.012), base + Vector3(0, 0.038, 0.01), 0.005, 0.004, 6, GUN_STEEL_WORN)
	# Trigger guard and the two triggers.
	var guard := PackedVector3Array()
	for i in 9:
		var a := PI * i / 8.0
		guard.append(Vector3(0.0, -0.012 - sin(a) * 0.026, 0.1 + cos(a) * -0.034 + 0.034))
	k.tube(guard, 0.003, 5, GUN_STEEL, false)
	for z: float in [0.12, 0.138]:
		k.cyl_between(Vector3(0, -0.01, z), Vector3(0, -0.03, z + 0.006), 0.0028, 0.0022, 5, GUN_STEEL_WORN)
	# Straight English stock: narrow wrist, the comb dropping to the heel,
	# a dark butt plate; the edges rubbed paler.
	var side_t := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO)
	var wrist := PackedVector2Array([Vector2(0.112, 0.04), Vector2(0.2, 0.032), Vector2(0.21, -0.03),
		Vector2(0.16, -0.012), Vector2(0.112, -0.01)])
	k.prism(side_t, wrist, 0.03, GUN_WOOD, GUN_WOOD.lightened(0.12))
	var butt := PackedVector2Array([Vector2(0.195, 0.033), Vector2(0.462, 0.0), Vector2(0.468, -0.06),
		Vector2(0.462, -0.125), Vector2(0.2, -0.032)])
	k.prism(side_t, butt, 0.038, GUN_WOOD, GUN_WOOD.lightened(0.14))
	k.prism(side_t * MeshKit.xf(Vector3(0.468, 0, 0)), PackedVector2Array([Vector2(-0.004, 0.002),
		Vector2(0.008, 0.0), Vector2(0.014, -0.062), Vector2(0.008, -0.128), Vector2(-0.004, -0.126)]), 0.04, Color("1e1a16"))
	# Wear: a pale patch on the comb where a cheek rests, a scrape on the toe.
	k.box(MeshKit.xf(Vector3(0.0, 0.018, 0.3), Vector3(-7, 0, 0)), Vector3(0.039, 0.012, 0.09), GUN_WOOD.lightened(0.22))
	k.box(MeshKit.xf(Vector3(0.0, -0.118, 0.43), Vector3(14, 0, 0)), Vector3(0.039, 0.01, 0.05), GUN_WOOD.lightened(0.2))


## Two barrels side by side with a rib between them, open bores at both
## ends, the bead and the walnut fore-end, placed by `drop` (the hinge).
static func _shotgun_barrels(k: MeshKit, drop: Transform3D) -> void:
	var breech := 0.056
	var muzzle := -0.46
	for side: float in [-1.0, 1.0]:
		var axis := Vector3(side * 0.0118, 0.021, 0.0)
		k.cyl_between(drop * (axis + Vector3(0, 0, breech)), drop * (axis + Vector3(0, 0, muzzle)), 0.0125, 0.0112, 12, GUN_STEEL)
		k.cyl_between(drop * (axis + Vector3(0, 0, breech - 0.04)), drop * (axis + Vector3(0, 0, breech + 0.0005)), 0.0135, 0.0135, 12, GUN_STEEL_WORN)
		for end: float in [muzzle - 0.0008, breech + 0.0008]:
			var bore := drop * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)), axis + Vector3(0, 0, end - 0.0005))
			k.cyl(bore, 0.0085, 0.0085, 0.001, 10, Color("0c0c0e"))
	k.box_span(drop, Vector3(-0.004, 0.028, muzzle), Vector3(0.004, 0.036, breech - 0.004), GUN_STEEL.darkened(0.2))
	k.box_span(drop, Vector3(-0.004, 0.006, muzzle + 0.04), Vector3(0.004, 0.012, breech - 0.05), GUN_STEEL.darkened(0.2))
	k.blob(drop * MeshKit.xf(Vector3(0, 0.039, muzzle + 0.008)), Vector3(0.0025, 0.0025, 0.0025), Color("c8b890"), 0)
	# Splinter fore-end under the barrels, its iron latch at the front.
	var side_t := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO)
	k.prism(drop * side_t, PackedVector2Array([Vector2(-0.215, 0.012), Vector2(-0.012, 0.012), Vector2(-0.004, -0.008),
		Vector2(-0.04, -0.016), Vector2(-0.205, -0.008)]), 0.036, GUN_WOOD.darkened(0.05), GUN_WOOD.lightened(0.1))
	k.box(drop * MeshKit.xf(Vector3(0, -0.012, -0.18)), Vector3(0.012, 0.006, 0.03), GUN_STEEL_WORN)
