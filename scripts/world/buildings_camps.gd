class_name BuildingsCamps
extends RefCounted
## Open-air sets: Hollis's outfitter camp, Ridgeline's drill camp, the helipad
## and the trailhead. Each faces -Z with its origin on the ground at its
## center; vehicles and other props inside are child prop nodes.

const CANVAS := Color("d8cba6")
const CANVAS_DARK := Color("b8a882")
const RAIL := Color("8a6e50")
const STEEL := Color("9a9c98")
const TRAILER := Color("dcd6c6")
const WHITE_PAINT := Color("ece8dc")
const ORANGE := Color("e0702a")


# --- outfitter camp ----------------------------------------------------------

## Hollis Pike's camp: a big canvas wall tent with a stovepipe, a meat pole
## with game bags, his pickup, a small rail corral, a camp table with a
## lantern, coolers and a campfire. About 26 x 20 m.
static func outfitter_camp() -> Node3D:
	var root := PropKit.root("outfitter_camp")
	PropKit.add_mesh(root, PropKit.mesh("outfitter_camp", _outfitter_mesh))
	var sb := PropKit.body(root)
	PropKit.box_span(sb, Vector3(-5.2, 0, 0.5), Vector3(-0.8, 3.0, 5.5))
	PropKit.box_span(sb, Vector3(1.2, 0, -1.5), Vector3(2.8, 0.8, -0.5))
	PropKit.box_span(sb, Vector3(3.2, 0, -1.7), Vector3(4.0, 0.5, -0.2))
	for z: float in [4.0, 5.6]:
		PropKit.cylinder(sb, Vector3(6.0, 0, z), 0.12, 2.7)
		PropKit.cylinder(sb, Vector3(10.0, 0, z), 0.12, 2.7)
	_corral_colliders(sb)
	_meat_pole_quarters(root)
	PropKit.add_prop(root, "truck", MeshKit.xf(Vector3(8.0, 0, -5.0), Vector3(0, 160, 0)))
	PropKit.add_prop(root, "campfire", MeshKit.xf(Vector3(2.5, 0, 3.0)))
	PropKit.add_prop(root, "lantern", MeshKit.xf(Vector3(1.6, 0.8, -1.0)))
	PropKit.marker(root, "Anchor_tent", Vector3(-3.0, 0, -0.6))
	PropKit.marker(root, "Anchor_truck", MeshKit.xf(Vector3(8.0, 0, -5.0), Vector3(0, 160, 0)) * Vector3(-1.8, 0, -0.6), 70)
	PropKit.marker(root, "Anchor_table", Vector3(2.0, 0, -2.2), 180)
	return root


static func _outfitter_mesh() -> ArrayMesh:
	var k := MeshKit.new(71)
	_wall_tent(k, MeshKit.xf(Vector3(-3.0, 0, 3.0)))
	_meat_pole(k, Vector3(6.0, 0, 4.8), Vector3(10.0, 0, 4.8))
	_corral(k)
	# Camp table with benches, coolers, a coffee pot, a woodpile.
	BuildingsCabins.table(k, Vector3(2.0, 0, -1.0), Vector3(1.6, 0.78, 0.9), Color("8a6a44"))
	for z: float in [-1.75, -0.25]:
		k.box(MeshKit.xf(Vector3(2.0, 0.42, z)), Vector3(1.5, 0.05, 0.3), Color("7a5a3a"))
		for x: float in [1.4, 2.6]:
			k.box(MeshKit.xf(Vector3(x, 0.2, z)), Vector3(0.05, 0.4, 0.25), Color("6a4a30"))
	k.cyl(MeshKit.xf(Vector3(2.4, 0.78, -0.8)), 0.08, 0.06, 0.2, 10, Color("3a5a7a"))
	k.cyl(MeshKit.xf(Vector3(2.15, 0.78, -1.2)), 0.04, 0.04, 0.1, 8, Color("e8e0cc"))
	_cooler(k, MeshKit.xf(Vector3(3.6, 0, -1.4), Vector3(0, 10, 0)), Color("ece8dc"))
	_cooler(k, MeshKit.xf(Vector3(3.5, 0, -0.55), Vector3(0, -15, 0)), Color("3a6a9a"))
	for i in 8:
		var y := 0.12 + (i / 4) * 0.22
		k.cyl_between(Vector3(-6.4, y, -1.0 + (i % 4) * 0.25), Vector3(-5.6, y, -1.0 + (i % 4) * 0.25), 0.1, 0.1, 7, k.vary(Color("7a5434"), 0.1))
	k.cyl(MeshKit.xf(Vector3(-5.0, 0, -1.6)), 0.28, 0.26, 0.45, 9, Color("7a5a3a"))
	return k.commit()


## A big canvas wall tent (4.3 x 5 m) on t, door flaps tied open on -Z, a
## stovepipe through the roof.
static func _wall_tent(k: MeshKit, t: Transform3D) -> void:
	var hx := 2.15
	var hz := 2.5
	var wall := 1.55
	var ridge := 3.0
	k.use(MeshKit.CLOTH)
	# Side walls and roof.
	for side: float in [-1.0, 1.0]:
		k.quad_facing(t * Vector3(side * hx, 0, -hz), t * Vector3(side * hx, 0, hz), t * Vector3(side * hx, wall, hz),
			t * Vector3(side * hx, wall, -hz), CANVAS, t.basis * Vector3(side, 0, 0))
		k.quad_facing(t * Vector3(side * (hx + 0.15), wall - 0.05, -hz - 0.15), t * Vector3(side * (hx + 0.15), wall - 0.05, hz + 0.15),
			t * Vector3(0, ridge, hz + 0.15), t * Vector3(0, ridge, -hz - 0.15), CANVAS_DARK, t.basis * Vector3(side, 1.2, 0))
	# Back wall and the front around the door.
	var back := PackedVector2Array([Vector2(-hx, 0), Vector2(hx, 0), Vector2(hx, wall), Vector2(0, ridge), Vector2(-hx, wall)])
	k.flat(t * MeshKit.xf(Vector3(0, 0, hz), Vector3(90, 0, 0)), back, CANVAS)
	var front_l := PackedVector2Array([Vector2(-hx, 0), Vector2(-0.6, 0), Vector2(-0.4, ridge - 0.45), Vector2(0, ridge), Vector2(-hx, wall)])
	var front_r := PackedVector2Array([Vector2(0.6, 0), Vector2(hx, 0), Vector2(hx, wall), Vector2(0, ridge), Vector2(0.4, ridge - 0.45)])
	k.flat(t * MeshKit.xf(Vector3(0, 0, -hz), Vector3(90, 0, 0)), front_l, CANVAS)
	k.flat(t * MeshKit.xf(Vector3(0, 0, -hz), Vector3(90, 0, 0)), front_r, CANVAS)
	# Rolled door flaps and the dark inside.
	k.use(MeshKit.SOLID)
	for side: float in [-1.0, 1.0]:
		k.cyl_between(t * Vector3(side * 0.75, 0.3, -hz - 0.05), t * Vector3(side * 0.6, 2.4, -hz - 0.05), 0.09, 0.07, 7, CANVAS_DARK)
	k.box(t * MeshKit.xf(Vector3(0, 1.2, -hz + 0.6)), Vector3(hx * 2 - 0.2, 2.4, 0.05), Color("3a3228"))
	# Frame poles, guy ropes and stakes.
	k.cyl_between(t * Vector3(0, 0, -hz - 0.02), t * Vector3(0, ridge + 0.1, -hz - 0.02), 0.04, 0.04, 6, Color("7a6a54"))
	k.cyl_between(t * Vector3(0, ridge + 0.05, -hz - 0.3), t * Vector3(0, ridge + 0.05, hz + 0.3), 0.04, 0.04, 6, Color("7a6a54"))
	for side: float in [-1.0, 1.0]:
		for z: float in [-hz, -0.8, 0.8, hz]:
			var eave := t * Vector3(side * (hx + 0.15), wall - 0.05, z)
			var stake := t * Vector3(side * (hx + 1.3), 0, z)
			k.cyl_between(eave, stake, 0.006, 0.006, 3, Color("d8d0b8"), false)
			k.cyl_between(stake, stake + Vector3(0, 0.15, 0), 0.02, 0.012, 4, Color("6a5a48"))
	# Stovepipe with a spark arrestor.
	var pipe := t * Vector3(1.0, 2.0, 1.6)
	k.cyl_between(pipe, pipe + Vector3(0, 2.0, 0), 0.08, 0.08, 8, Color("4a4846"))
	k.cyl(MeshKit.xf(pipe + Vector3(0, 2.0, 0)), 0.12, 0.12, 0.25, 8, Color("2e2c2a"))
	k.cyl(MeshKit.xf(pipe + Vector3(0, 0.9, 0)), 0.3, 0.3, 0.02, 10, Color("6a6864"))


## Two tripods with a crossbar for hanging game.
static func _meat_pole(k: MeshKit, a: Vector3, b: Vector3) -> void:
	var wood := Color("7a6248")
	var top := 2.6
	for end: Vector3 in [a, b]:
		for i in 3:
			var ang := TAU * i / 3.0
			k.cyl_between(end + Vector3(cos(ang), 0, sin(ang)) * 0.8, end + Vector3(0, top + 0.2, 0), 0.06, 0.045, 6, wood)
	k.cyl_between(a + Vector3(0, top, 0), b + Vector3(0, top, 0), 0.07, 0.06, 7, wood.darkened(0.1))


## Quarters in white game bags hanging from the meat pole, swaying a little.
static func _meat_pole_quarters(root: Node3D) -> void:
	var sway := Sway.new()
	sway.name = "MeatPole"
	sway.amplitude_deg = 2.5
	sway.speed = 0.3
	root.add_child(sway)
	for i in 3:
		var pivot := Node3D.new()
		pivot.name = "Quarter%d" % i
		pivot.position = Vector3(7.0 + i * 1.0, 2.6, 4.8)
		sway.add_child(pivot)
		PropKit.add_mesh(pivot, PropKit.mesh("game_bag_%d" % i, func() -> ArrayMesh: return _game_bag_mesh(i)))


static func _game_bag_mesh(i: int) -> ArrayMesh:
	var k := MeshKit.new(72 + i)
	var drop := 0.3 + i * 0.12
	k.cyl_between(Vector3(0, 0.05, 0), Vector3(0, -drop, 0), 0.01, 0.01, 4, Color("b8a47a"), false)
	k.blob(MeshKit.xf(Vector3(0, -drop - 0.55, 0), Vector3(0, i * 40.0, 4)), Vector3(0.22, 0.58, 0.18), Color("e6e0cc"), 1, 0.06)
	k.blob(MeshKit.xf(Vector3(0.05, -drop - 0.8, -0.12), Vector3(0, i * 40.0, 0)), Vector3(0.1, 0.16, 0.08), Color("8a3a30"), 0, 0.2)
	k.cyl(MeshKit.xf(Vector3(0, -drop - 0.06, 0)), 0.05, 0.02, 0.08, 6, Color("d8d0bc"))
	return k.commit()


static func _cooler(k: MeshKit, t: Transform3D, color: Color) -> void:
	k.box(t * MeshKit.xf(Vector3(0, 0.2, 0)), Vector3(0.7, 0.4, 0.42), color)
	k.box(t * MeshKit.xf(Vector3(0, 0.43, 0)), Vector3(0.72, 0.06, 0.44), color.darkened(0.1))
	for sx: float in [-0.36, 0.36]:
		k.box(t * MeshKit.xf(Vector3(sx, 0.3, 0)), Vector3(0.03, 0.04, 0.16), Color("2a2a2a"))


const CORRAL_MIN := Vector2(-14.0, -7.0)
const CORRAL_MAX := Vector2(-7.5, 2.5)


## A small three-rail corral with a gap for a gate, hay and a trough.
static func _corral(k: MeshKit) -> void:
	var c := [Vector2(CORRAL_MIN.x, CORRAL_MIN.y), Vector2(CORRAL_MAX.x, CORRAL_MIN.y),
		Vector2(CORRAL_MAX.x, CORRAL_MAX.y), Vector2(CORRAL_MIN.x, CORRAL_MAX.y)]
	for i in 4:
		var a: Vector2 = c[i]
		var b: Vector2 = c[(i + 1) % 4]
		if i == 1:
			_rail_fence(k, a, Vector2(a.x, -3.2))
			_rail_fence(k, Vector2(a.x, -1.2), b)
		else:
			_rail_fence(k, a, b)
	k.box(MeshKit.xf(Vector3(-12.5, 0.3, 1.2)), Vector3(1.1, 0.6, 0.6), Color("d4b45a"))
	k.box(MeshKit.xf(Vector3(-12.5, 0.85, 1.2), Vector3(0, 12, 0)), Vector3(1.1, 0.5, 0.6), Color("c8a84e"))
	k.box(MeshKit.xf(Vector3(-9.0, 0.3, -6.3)), Vector3(1.6, 0.5, 0.6), Color("6a6c6a"))
	k.box(MeshKit.xf(Vector3(-9.0, 0.53, -6.3)), Vector3(1.5, 0.02, 0.5), Color("5a7a8a"))
	# A saddle on a rack outside the corral.
	k.box(MeshKit.xf(Vector3(-6.8, 0.9, -5.0)), Vector3(0.12, 0.12, 1.4), RAIL)
	for z: float in [-5.6, -4.4]:
		k.cyl_between(Vector3(-6.8, 0, z), Vector3(-6.8, 0.9, z), 0.05, 0.05, 6, RAIL)
	k.blob(MeshKit.xf(Vector3(-6.8, 1.02, -5.0)), Vector3(0.32, 0.14, 0.38), Color("7a4a2a"), 1)


## A three-rail fence from a to b (x, z) with posts every 2.5 m.
static func _rail_fence(k: MeshKit, a: Vector2, b: Vector2) -> void:
	var p0 := Vector3(a.x, 0, a.y)
	var p1 := Vector3(b.x, 0, b.y)
	var length := p0.distance_to(p1)
	var posts := int(ceil(length / 2.5))
	for i in posts + 1:
		var p := p0.lerp(p1, float(i) / posts)
		k.cyl(MeshKit.xf(p), 0.08, 0.07, 1.5, 6, RAIL.darkened(0.1))
	for y: float in [0.45, 0.85, 1.25]:
		k.cyl_between(p0 + Vector3(0, y, 0), p1 + Vector3(0, y, 0), 0.05, 0.05, 6, k.vary(RAIL, 0.08), false)


static func _corral_colliders(sb: StaticBody3D) -> void:
	var t := 0.15
	PropKit.box_span(sb, Vector3(CORRAL_MIN.x, 0, CORRAL_MIN.y - t), Vector3(CORRAL_MAX.x, 1.4, CORRAL_MIN.y + t))
	PropKit.box_span(sb, Vector3(CORRAL_MIN.x, 0, CORRAL_MAX.y - t), Vector3(CORRAL_MAX.x, 1.4, CORRAL_MAX.y + t))
	PropKit.box_span(sb, Vector3(CORRAL_MIN.x - t, 0, CORRAL_MIN.y), Vector3(CORRAL_MIN.x + t, 1.4, CORRAL_MAX.y))
	PropKit.box_span(sb, Vector3(CORRAL_MAX.x - t, 0, CORRAL_MIN.y), Vector3(CORRAL_MAX.x + t, 1.4, -3.2))
	PropKit.box_span(sb, Vector3(CORRAL_MAX.x - t, 0, -1.2), Vector3(CORRAL_MAX.x + t, 1.4, CORRAL_MAX.y))


# --- drill camp --------------------------------------------------------------

## Ridgeline Minerals' drill camp: a chain-link compound (32 x 26 m) with its
## gate open on -Z, two work trailers, the drill rig, fuel drums, a generator,
## core boxes and a company sign by the gate.
static func drill_camp() -> Node3D:
	var root := PropKit.root("drill_camp")
	PropKit.add_mesh(root, PropKit.mesh("drill_camp", _drill_camp_mesh))
	var sb := PropKit.body(root)
	_fence_colliders(sb)
	PropKit.box_span(sb, Vector3(-12.2, 0, 2.6), Vector3(-3.8, 3.3, 5.4))
	PropKit.box_span(sb, Vector3(-12.2, 0, 8.6), Vector3(-3.8, 3.3, 11.4))
	PropKit.box_span(sb, Vector3(10.3, 0, -9.6), Vector3(13.6, 1.1, -6.6))
	PropKit.box_span(sb, Vector3(10.6, 0, 8.4), Vector3(13.0, 1.3, 9.8))
	PropKit.box_span(sb, Vector3(-2.2, 0, 5.4), Vector3(0.2, 0.9, 7.0))
	PropKit.box_span(sb, Vector3(4.6, 0, -13.7), Vector3(9.4, 2.7, -13.3))
	PropKit.add_prop(root, "drill_rig", MeshKit.xf(Vector3(6.0, 0, 1.0), Vector3(0, 90, 0)))
	PropKit.marker(root, "Anchor_office", Vector3(-8.0, 0, 1.4), 180)
	PropKit.marker(root, "Anchor_gate", Vector3(0, 0, -13.0))
	PropKit.marker(root, "Anchor_rig", Vector3(6.0, 0, -1.6), 180)
	return root


const FENCE_MIN := Vector2(-16.0, -13.0)
const FENCE_MAX := Vector2(16.0, 13.0)
const DRILL_GATE_HALF := 3.0


static func _drill_camp_mesh() -> ArrayMesh:
	var k := MeshKit.new(75)
	var c := [Vector2(FENCE_MIN.x, FENCE_MIN.y), Vector2(FENCE_MAX.x, FENCE_MIN.y),
		Vector2(FENCE_MAX.x, FENCE_MAX.y), Vector2(FENCE_MIN.x, FENCE_MAX.y)]
	for i in 4:
		var a: Vector2 = c[i]
		var b: Vector2 = c[(i + 1) % 4]
		if i == 0:
			_chain_link(k, a, Vector2(-DRILL_GATE_HALF, a.y))
			_chain_link(k, Vector2(DRILL_GATE_HALF, a.y), b)
		else:
			_chain_link(k, a, b)
	for side: float in [-1.0, 1.0]:
		var hinge := Vector3(side * DRILL_GATE_HALF, 0, FENCE_MIN.y)
		var leaf := MeshKit.xf(hinge, Vector3(0, side * 70.0, 0))
		_gate_leaf(k, leaf, -side * DRILL_GATE_HALF)
	_work_trailer(k, MeshKit.xf(Vector3(-8.0, 0, 4.0)), true)
	_work_trailer(k, MeshKit.xf(Vector3(-8.0, 0, 10.0)), false)
	for i in 7:
		var p := Vector3(11.0 + (i % 3) * 0.7, 0, -9.0 + (i / 3) * 0.75)
		k.cyl(MeshKit.xf(p), 0.3, 0.3, 0.9, 12, Color("2e5a8a") if i % 3 != 1 else Color("a83a2a"))
		k.band(MeshKit.xf(p + Vector3(0, 0.3, 0)), 0.305, 0.03, 12, Color("1e3a5a"))
		k.band(MeshKit.xf(p + Vector3(0, 0.6, 0)), 0.305, 0.03, 12, Color("1e3a5a"))
	k.box(MeshKit.xf(Vector3(12.8, 0.4, -7.2)), Vector3(1.4, 0.8, 0.9), Color("c8c4b0"))
	_generator(k, MeshKit.xf(Vector3(11.8, 0, 9.1)))
	_core_boxes(k, MeshKit.xf(Vector3(-1.0, 0, 6.2)))
	_company_sign(k, MeshKit.xf(Vector3(7.0, 0, -13.5)))
	# Portable toilet in the corner.
	k.box(MeshKit.xf(Vector3(14.5, 1.15, 11.5)), Vector3(1.1, 2.3, 1.1), Color("3a6aa8"))
	k.box(MeshKit.xf(Vector3(14.5, 2.32, 11.5)), Vector3(1.15, 0.06, 1.15), Color("e8e4dc"))
	return k.commit()


## Chain-link fence from a to b: posts every 3 m, a top rail, wire mesh and
## three strands of barbed wire.
static func _chain_link(k: MeshKit, a: Vector2, b: Vector2) -> void:
	var p0 := Vector3(a.x, 0, a.y)
	var p1 := Vector3(b.x, 0, b.y)
	var length := p0.distance_to(p1)
	var posts := int(ceil(length / 3.0))
	for i in posts + 1:
		var p := p0.lerp(p1, float(i) / posts)
		k.cyl(MeshKit.xf(p), 0.045, 0.045, 2.2, 6, STEEL)
	k.cyl_between(p0 + Vector3(0, 1.95, 0), p1 + Vector3(0, 1.95, 0), 0.025, 0.025, 6, STEEL, false)
	for y: float in [2.05, 2.12, 2.19]:
		k.cyl_between(p0 + Vector3(0, y, 0), p1 + Vector3(0, y, 0), 0.006, 0.006, 3, Color("4a4a4a"), false)
	k.use(MeshKit.FENCE)
	var dir := (p1 - p0).normalized()
	k.quad_facing(p0 + Vector3(0, 0.05, 0), p1 + Vector3(0, 0.05, 0), p1 + Vector3(0, 1.95, 0), p0 + Vector3(0, 1.95, 0),
		Color.WHITE, dir.cross(Vector3.UP))
	k.use(MeshKit.SOLID)


## A chain-link gate leaf hinged at t's origin reaching `width` along x.
static func _gate_leaf(k: MeshKit, t: Transform3D, width: float) -> void:
	var a := t * Vector3(0, 0, 0)
	var b := t * Vector3(width, 0, 0)
	for y: float in [0.1, 1.9]:
		k.cyl_between(a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.025, 0.025, 6, STEEL, false)
	k.cyl_between(b + Vector3(0, 0.1, 0), b + Vector3(0, 1.9, 0), 0.025, 0.025, 6, STEEL, false)
	k.use(MeshKit.FENCE)
	k.quad_facing(a + Vector3(0, 0.1, 0), b + Vector3(0, 0.1, 0), b + Vector3(0, 1.9, 0), a + Vector3(0, 1.9, 0),
		Color.WHITE, t.basis * Vector3.BACK)
	k.use(MeshKit.SOLID)


static func _fence_colliders(sb: StaticBody3D) -> void:
	var t := 0.08
	var h := 2.2
	PropKit.box_span(sb, Vector3(FENCE_MIN.x, 0, FENCE_MIN.y - t), Vector3(-DRILL_GATE_HALF, h, FENCE_MIN.y + t))
	PropKit.box_span(sb, Vector3(DRILL_GATE_HALF, 0, FENCE_MIN.y - t), Vector3(FENCE_MAX.x, h, FENCE_MIN.y + t))
	PropKit.box_span(sb, Vector3(FENCE_MIN.x, 0, FENCE_MAX.y - t), Vector3(FENCE_MAX.x, h, FENCE_MAX.y + t))
	PropKit.box_span(sb, Vector3(FENCE_MIN.x - t, 0, FENCE_MIN.y), Vector3(FENCE_MIN.x + t, h, FENCE_MAX.y))
	PropKit.box_span(sb, Vector3(FENCE_MAX.x - t, 0, FENCE_MIN.y), Vector3(FENCE_MAX.x + t, h, FENCE_MAX.y))
	for side: float in [-1.0, 1.0]:
		var hinge := Vector3(side * DRILL_GATE_HALF, 0, FENCE_MIN.y)
		PropKit.box(sb, MeshKit.xf(hinge, Vector3(0, side * 70.0, 0)) * MeshKit.xf(Vector3(-side * DRILL_GATE_HALF * 0.5, 1.0, 0)),
			Vector3(DRILL_GATE_HALF, 2.0, 0.08))


## A skid-mounted work trailer, 8 x 2.6 m, door and steps on its -Z side.
static func _work_trailer(k: MeshKit, t: Transform3D, office: bool) -> void:
	var hx := 4.0
	var hz := 1.3
	for x: float in [-3.2, 0.0, 3.2]:
		for z: float in [-0.9, 0.9]:
			k.box(t * MeshKit.xf(Vector3(x, 0.25, z)), Vector3(0.4, 0.5, 0.4), Color("6a6660"))
	k.box(t * MeshKit.xf(Vector3(0, 0.55, 0)), Vector3(hx * 2, 0.15, hz * 2), Color("3a3836"))
	k.box(t * MeshKit.xf(Vector3(0, 1.95, 0)), Vector3(hx * 2, 2.65, hz * 2), TRAILER)
	k.box(t * MeshKit.xf(Vector3(0, 3.3, 0)), Vector3(hx * 2 + 0.1, 0.08, hz * 2 + 0.1), Color("b8b4a8"))
	for i in 9:
		k.box(t * MeshKit.xf(Vector3(0, 0.85 + i * 0.28, -hz - 0.005)), Vector3(hx * 2, 0.02, 0.01), TRAILER.darkened(0.12))
	k.box(t * MeshKit.xf(Vector3(0, 1.0, -hz - 0.01)), Vector3(hx * 2, 0.12, 0.01), Color("2e5a8a"))
	# Door, steps and rail.
	k.box(t * MeshKit.xf(Vector3(1.5, 1.65, -hz - 0.02)), Vector3(0.9, 2.0, 0.04), Color("a8a49a"))
	k.cyl_between(t * Vector3(1.85, 1.6, -hz - 0.05), t * Vector3(1.85, 1.6, -hz - 0.1), 0.03, 0.03, 6, Color("3a3a3a"))
	for i in 3:
		k.box(t * MeshKit.xf(Vector3(1.5, 0.15 + i * 0.18, -hz - 0.35 - (2 - i) * 0.25)), Vector3(1.1, 0.06, 0.3), Color("6a6c6a"))
	k.cyl_between(t * Vector3(2.1, 0.0, -hz - 1.0), t * Vector3(2.1, 1.4, -hz - 0.3), 0.025, 0.025, 6, STEEL)
	# Windows with blinds.
	for x: float in [-2.6, -0.6]:
		k.box(t * MeshKit.xf(Vector3(x, 2.1, -hz - 0.01)), Vector3(1.2, 0.8, 0.02), Color("6a8a9a"))
		for i in 4:
			k.box(t * MeshKit.xf(Vector3(x, 1.8 + i * 0.18, -hz - 0.02)), Vector3(1.16, 0.03, 0.01), Color("d8d4c8"))
	if office:
		k.text(t * MeshKit.xf(Vector3(-1.6, 2.92, -hz - 0.02), Vector3(0, 180, 0)), "RIDGELINE MINERALS", 0.05, Color("2e5a8a"))
		k.box(t * MeshKit.xf(Vector3(hx + 0.4, 0.5, 0.4)), Vector3(0.6, 1.0, 0.6), Color("c8c4b0"))


static func _generator(k: MeshKit, t: Transform3D) -> void:
	k.box(t * MeshKit.xf(Vector3(0, 0.08, 0)), Vector3(2.4, 0.16, 1.4), Color("3a3836"))
	k.box(t * MeshKit.xf(Vector3(0, 0.65, 0)), Vector3(2.2, 1.0, 1.2), Color("e0a830"))
	k.box(t * MeshKit.xf(Vector3(-0.6, 0.65, -0.61)), Vector3(0.6, 0.6, 0.02), Color("2a2a2a"))
	k.box(t * MeshKit.xf(Vector3(0.6, 0.75, -0.61)), Vector3(0.5, 0.35, 0.02), Color("d8d4c8"))
	k.cyl_between(t * Vector3(0.8, 1.15, 0.3), t * Vector3(0.8, 1.7, 0.3), 0.05, 0.05, 8, Color("4a4a4a"))
	k.tube(PackedVector3Array([t * Vector3(-1.1, 0.3, 0.2), t * Vector3(-2.0, 0.02, 0.5), t * Vector3(-6.0, 0.02, 1.0),
		t * Vector3(-9.0, 0.02, -2.0)]), 0.02, 4, Color("1a1a1a"), false)


static func _core_boxes(k: MeshKit, t: Transform3D) -> void:
	for i in 6:
		var y := 0.06 + (i / 2) * 0.12
		var x := -0.6 + (i % 2) * 1.2
		k.box(t * MeshKit.xf(Vector3(x, y + 0.04, 0), Vector3(0, (i % 3) * 3.0, 0)), Vector3(1.1, 0.1, 0.45), Color("c09a64"))
		for j in 4:
			k.cyl_between(t * Vector3(x - 0.5, y + 0.09, -0.15 + j * 0.1), t * Vector3(x + 0.5, y + 0.09, -0.15 + j * 0.1),
				0.022, 0.022, 6, Color("8a8478").lerp(Color("a07a5a"), (j % 2) * 0.6), false)


## The company sign by the gate: a board on two posts, facing -Z.
static func _company_sign(k: MeshKit, t: Transform3D) -> void:
	for x: float in [-2.2, 2.2]:
		k.box(t * MeshKit.xf(Vector3(x, 1.3, 0.05)), Vector3(0.14, 2.6, 0.14), Color("6e5a44"))
	k.box(t * MeshKit.xf(Vector3(0, 1.9, 0)), Vector3(4.8, 1.2, 0.06), WHITE_PAINT)
	k.box(t * MeshKit.xf(Vector3(0, 2.35, -0.035)), Vector3(4.8, 0.3, 0.01), Color("2e5a8a"))
	var face := t * MeshKit.xf(Vector3(0, 0, -0.046), Vector3(0, 180, 0))
	k.text(face * MeshKit.xf(Vector3(0, 2.35, 0)), "RIDGELINE MINERALS", 0.055, WHITE_PAINT)
	k.text(face * MeshKit.xf(Vector3(0, 1.95, 0)), "EXPLORATION SITE", 0.05, Color("2e2e2e"))
	k.text(face * MeshKit.xf(Vector3(0, 1.6, 0)), "AUTHORIZED PERSONNEL ONLY", 0.035, Color("b03a2a"))


# --- helipad -----------------------------------------------------------------

## Gravel helipad, 16 x 16 m: a painted H in a ring, orange-and-white edge
## markers, and a windsock on a pole.
static func helipad() -> Node3D:
	var root := PropKit.root("helipad")
	PropKit.add_mesh(root, PropKit.mesh("helipad", _helipad_mesh))
	var pad := PropKit.body(root, "Pad", "gravel")
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([
		Vector3(-8, 0.06, -8), Vector3(8, 0.06, -8), Vector3(8, 0.06, 8), Vector3(-8, 0.06, 8),
		Vector3(-9, -0.4, -9), Vector3(9, -0.4, -9), Vector3(9, -0.4, 9), Vector3(-9, -0.4, 9)])
	var cs := CollisionShape3D.new()
	cs.shape = shape
	pad.add_child(cs)
	var pole := PropKit.body(root, "Windsock")
	PropKit.cylinder(pole, Vector3(10.5, 0, -6.0), 0.1, 5.0)
	var sway := Sway.new()
	sway.name = "Sock"
	sway.amplitude_deg = 8.0
	sway.speed = 0.25
	sway.position = Vector3(10.5, 4.75, -6.0)
	root.add_child(sway)
	var pivot := Node3D.new()
	pivot.name = "SockPivot"
	sway.add_child(pivot)
	PropKit.add_mesh(pivot, PropKit.mesh("windsock", _windsock_mesh))
	PropKit.marker(root, "Anchor_pad", Vector3(0, 0.06, 0))
	return root


static func _helipad_mesh() -> ArrayMesh:
	var k := MeshKit.new(77)
	var gravel := Color("9a9284")
	var top := PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	k.flat(MeshKit.xf(Vector3(0, 0.06, 0)), top, gravel)
	for i in 4:
		var a := TAU * i / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		k.quad_facing(out * 8.0 + side * 8.0 + Vector3(0, 0.06, 0), out * 8.0 - side * 8.0 + Vector3(0, 0.06, 0),
			out * 9.0 - side * 9.0 + Vector3(0, -0.4, 0), out * 9.0 + side * 9.0 + Vector3(0, -0.4, 0), gravel.darkened(0.1), out + Vector3.UP)
	for i in 30:
		var p := Vector3(k.rng.randf_range(-7.5, 7.5), 0.065, k.rng.randf_range(-7.5, 7.5))
		k.flat(MeshKit.xf(p), k.splotch(k.rng.randf_range(0.3, 0.9), 7), gravel.darkened(0.08) if i % 2 == 0 else gravel.lightened(0.06))
	# The ring and the H.
	k.color_jitter = 0.0
	var ring := 24
	for i in ring:
		var a0 := TAU * i / ring
		var a1 := TAU * (i + 1) / ring
		var y := 0.075
		k.quad_facing(Vector3(cos(a0) * 5.0, y, sin(a0) * 5.0), Vector3(cos(a1) * 5.0, y, sin(a1) * 5.0),
			Vector3(cos(a1) * 5.5, y, sin(a1) * 5.5), Vector3(cos(a0) * 5.5, y, sin(a0) * 5.5), WHITE_PAINT, Vector3.UP)
	k.box(MeshKit.xf(Vector3(-1.4, 0.07, 0)), Vector3(0.7, 0.02, 4.2), WHITE_PAINT)
	k.box(MeshKit.xf(Vector3(1.4, 0.07, 0)), Vector3(0.7, 0.02, 4.2), WHITE_PAINT)
	k.box(MeshKit.xf(Vector3(0, 0.07, 0)), Vector3(2.2, 0.02, 0.7), WHITE_PAINT)
	k.color_jitter = 0.04
	# Edge markers: painted tires at the corners and halfway along each side.
	for x: float in [-8.0, 0.0, 8.0]:
		for z: float in [-8.0, 0.0, 8.0]:
			if x == 0.0 and z == 0.0:
				continue
			var p := Vector3(x, 0.0, z)
			k.cyl(MeshKit.xf(p), 0.38, 0.38, 0.22, 12, ORANGE if (int(x + z) / 8) % 2 == 0 else WHITE_PAINT)
			k.cyl(MeshKit.xf(p + Vector3(0, 0.221, 0)), 0.2, 0.2, 0.005, 10, Color("2a2826"))
	# Windsock pole.
	k.cyl(MeshKit.xf(Vector3(10.5, 0, -6.0)), 0.07, 0.05, 5.0, 8, Color("d8d4c8"))
	k.box(MeshKit.xf(Vector3(10.5, 0.15, -6.0)), Vector3(0.6, 0.3, 0.6), Color("8a8478"))
	return k.commit()


## The sock below its pivot on the pole: an orange and white striped cone
## streaming out along +X.
static func _windsock_mesh() -> ArrayMesh:
	var k := MeshKit.new(78)
	k.cyl(MeshKit.xf(Vector3.ZERO), 0.03, 0.03, 0.4, 6, Color("4a4a4a"))
	k.use(MeshKit.CLOTH)
	var segs := 5
	for i in segs:
		var x0 := 0.08 + i * 0.36
		var r0 := 0.26 - i * 0.035
		var r1 := 0.26 - (i + 1) * 0.035
		var t := MeshKit.xf(Vector3(x0, 0.2 - i * 0.05, 0), Vector3(0, 0, -90 - i * 4.0))
		k.cyl(t, r0, r1, 0.36, 10, ORANGE if i % 2 == 0 else WHITE_PAINT, false)
	return k.commit()


# --- trailhead ---------------------------------------------------------------

## The trailhead: a roofed kiosk with a map board facing -Z, an old SUV
## parked beside it and a log barrier along the lot's back edge.
static func trailhead() -> Node3D:
	var root := PropKit.root("trailhead")
	PropKit.add_mesh(root, PropKit.mesh("trailhead", _trailhead_mesh))
	var sb := PropKit.body(root)
	PropKit.box_span(sb, Vector3(-1.4, 0, -0.15), Vector3(1.4, 2.4, 0.25))
	for i in 3:
		PropKit.box_span(sb, Vector3(-9.0 + i * 6.2, 0, 5.6), Vector3(-3.6 + i * 6.2, 0.75, 6.4))
	PropKit.box_span(sb, Vector3(-4.6, 0, 1.0), Vector3(-3.6, 1.3, 2.0))
	var suv := PropsVehicles.suv()
	suv.transform = MeshKit.xf(Vector3(5.5, 0, 2.0), Vector3(0, 80, 0))
	root.add_child(suv)
	PropKit.marker(root, "Anchor_kiosk", Vector3(0, 0, -1.3), 180)
	return root


static func _trailhead_mesh() -> ArrayMesh:
	var k := MeshKit.new(79)
	var wood := Color("6e5236")
	for x: float in [-1.3, 1.3]:
		k.box(MeshKit.xf(Vector3(x, 1.35, 0)), Vector3(0.16, 2.7, 0.16), wood)
	k.box(MeshKit.xf(Vector3(0, 1.55, -0.02)), Vector3(2.5, 1.5, 0.08), Color("5a4230"))
	k.box(MeshKit.xf(Vector3(0, 1.55, -0.07)), Vector3(2.3, 1.3, 0.02), Color("e6dcbc"))
	_map_board(k, MeshKit.xf(Vector3(-0.35, 1.55, -0.085)))
	k.box(MeshKit.xf(Vector3(0.75, 1.75, -0.085)), Vector3(0.6, 0.4, 0.01), Color("f4f0e4"))
	k.box(MeshKit.xf(Vector3(0.75, 1.25, -0.085)), Vector3(0.55, 0.35, 0.01), Color("d8b24a"))
	k.text(MeshKit.xf(Vector3(0, 2.36, -0.1), Vector3(0, 180, 0)), "ASHFALL BASIN", 0.045, Color("f0e6c8"))
	# Gable roof over the board.
	for side: float in [-1.0, 1.0]:
		k.box(MeshKit.xf(Vector3(0, 2.85, side * 0.38), Vector3(side * 28.0, 0, 0)), Vector3(3.0, 0.06, 0.9), Color("5a4a3a"))
	k.box(MeshKit.xf(Vector3(0, 3.06, 0)), Vector3(3.05, 0.08, 0.12), Color("4a3a2e"))
	k.box(MeshKit.xf(Vector3(0, 2.38, -0.02)), Vector3(2.7, 0.12, 0.2), wood)
	# Log barrier along the back of the lot.
	for i in 3:
		var x0 := -9.0 + i * 6.2
		for x: float in [x0 + 0.5, x0 + 4.9]:
			k.cyl(MeshKit.xf(Vector3(x, 0, 6.0)), 0.22, 0.2, 0.45, 8, Color("6a5038"))
		k.cyl_between(Vector3(x0, 0.6, 6.0), Vector3(x0 + 5.4, 0.6, 6.0), 0.2, 0.18, 8, Color("7a5a3e"))
	# A bear-proof trash can.
	k.box(MeshKit.xf(Vector3(-4.1, 0.6, 1.5)), Vector3(0.9, 1.2, 0.9), Color("4e6a4a"))
	k.box(MeshKit.xf(Vector3(-4.1, 1.22, 1.5)), Vector3(0.95, 0.05, 0.95), Color("3e5a3a"))
	return k.commit()


## A painted trail map: meadow, forest, burn, lakes, a river and the trail.
static func _map_board(k: MeshKit, t: Transform3D) -> void:
	k.box(t, Vector3(1.4, 1.1, 0.01), Color("c8d4a8"))
	var patches := [[Vector3(-0.3, 0.2, 0), Vector2(0.5, 0.4), Color("5a8a4a")], [Vector3(0.35, 0.25, 0), Vector2(0.45, 0.35), Color("3a3634")],
		[Vector3(-0.35, -0.3, 0), Vector2(0.4, 0.3), Color("4a7a44")], [Vector3(0.3, -0.25, 0), Vector2(0.35, 0.3), Color("a8b8c0")],
		[Vector3(0.05, 0.42, 0), Vector2(0.6, 0.15), Color("e8eef2")]]
	for p: Array in patches:
		var pos: Vector3 = p[0]
		var size: Vector2 = p[1]
		k.box(t * MeshKit.xf(pos + Vector3(0, 0, -0.006)), Vector3(size.x, size.y, 0.004), p[2])
	var river := PackedVector3Array()
	for i in 9:
		river.append(t * Vector3(-0.65 + i * 0.16, -0.4 + i * 0.09 + sin(i) * 0.06, -0.012))
	k.tube(river, 0.01, 3, Color("3a6aa8"), false)
	var trail := PackedVector3Array()
	for i in 9:
		trail.append(t * Vector3(0.0 + sin(i * 0.9) * 0.12, -0.5 + i * 0.12, -0.014))
	k.tube(trail, 0.007, 3, Color("b03a2a"), false)
	k.blob(t * MeshKit.xf(Vector3(0.0, -0.5, -0.02)), Vector3(0.03, 0.03, 0.01), Color("e0302a"), 0)
