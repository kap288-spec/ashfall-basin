class_name BuildingsCamps
extends RefCounted
## Open-air sets: Hollis's outfitter camp, Ridgeline's drill camp, the helipad
## and the trailhead. Each faces -Z with its origin on the ground at its
## center; vehicles and other props inside are child prop nodes.

const CANVAS := Color("b4a684")
const CANVAS_DARK := Color("948866")
const RAIL := Color("8a6e50")
const STEEL := Color("9a9c98")
const TRAILER := Color("dcd6c6")
const WHITE_PAINT := Color("d4d0c4")
const ORANGE := Color("b8642e")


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
	root.add_child(_flies(Vector3(8.0, 1.5, 4.8), 0.9, 40))
	root.add_child(_flies(Vector3(10.6, 0.35, 6.2), 0.5, 24))
	PropKit.cylinder(sb, Vector3(5.2, 0, 6.4), 0.3, 0.7)
	PropKit.box_span(sb, Vector3(-6.4, 0, -1.4), Vector3(-5.6, 0.85, 0.2))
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
	Rustic.woodpile(k, MeshKit.xf(Vector3(-6.0, 0, -0.6), Vector3(0, 90, 0)), 1.6, 5, 0.7)
	Rustic.chopping_block(k, Vector3(-5.0, 0, -1.6))
	_butcher_ground(k)
	_hide_frame(k, MeshKit.xf(Vector3(12.0, 0, 1.5), Vector3(0, -110, 0)), Color("b09070"))
	_hide_frame(k, MeshKit.xf(Vector3(12.6, 0, -0.6), Vector3(0, -80, 0)), Color("a88464"))
	# Muddy tire ruts where the truck pulls in, a fire-blackened ring.
	for side: float in [-0.8, 0.8]:
		var pts := PackedVector3Array()
		for i in 6:
			pts.append(Vector3(8.0 + side + i * 0.5, 0.01, -5.0 + i * 1.4))
		for i in 5:
			var a := pts[i]
			var b := pts[i + 1]
			for j in 3:
				var c := a.lerp(b, (j + 0.5) / 3.0)
				var basis := Basis.looking_at(b - a, Vector3.UP).scaled(Vector3(0.45, 1.0, 1.6))
				k.flat(Transform3D(basis, c + Vector3(0, j * 0.0005, 0)), k.splotch(0.3, 8, 0.5), Color("3a3026").darkened(k.rng.randf_range(0.0, 0.3)))
	k.flat(MeshKit.xf(Vector3(2.5, 0.008, 3.0)), k.splotch(1.3, 12, 0.3), Color("1a1612"))
	return k.commit()


## The butchering corner by the meat pole: blood soaked into the ground, a
## gut pile, a bloody bone saw and knives on a stump, antlers piled up.
static func _butcher_ground(k: MeshKit) -> void:
	for i in 9:
		var p := Vector3(k.rng.randf_range(6.6, 9.6), 0.012 + i * 0.0005, 4.8 + k.rng.randf_range(-0.5, 0.5))
		k.flat(MeshKit.xf(p), k.splotch(k.rng.randf_range(0.2, 0.5), 9, 0.45), Color("3a1410").lerp(Color("5a1e16"), k.rng.randf()))
	var gut := Vector3(10.6, 0, 6.2)
	k.flat(MeshKit.xf(gut + Vector3(0, 0.01, 0)), k.splotch(0.8, 10, 0.4), Color("2e120e"))
	for i in 7:
		var p := gut + Vector3(k.rng.randf_range(-0.4, 0.4), 0.06, k.rng.randf_range(-0.4, 0.4))
		k.blob(MeshKit.xf(p, Vector3(0, k.rng.randf() * 180.0, 0)), Vector3(0.18, 0.08, 0.12), Color("6a2a22").lerp(Color("8a5a4a"), k.rng.randf() * 0.5), 1, 0.3)
	k.tube(PackedVector3Array([gut + Vector3(0.3, 0.05, 0.1), gut + Vector3(0.6, 0.04, 0.3), gut + Vector3(0.8, 0.04, 0.05), gut + Vector3(1.0, 0.03, 0.2)]), 0.035, 6, Color("8a5a4e"), false)
	PropsCamp.add_skull(k, MeshKit.xf(gut + Vector3(-0.9, 0.1, 0.5), Vector3(80, 30, 0)), 1.2)
	var stump := Vector3(5.2, 0, 6.4)
	k.cyl(MeshKit.xf(stump), 0.3, 0.28, 0.7, 12, Rustic.wood(k, Rustic.BROWN, 0.3), true, true)
	k.flat(MeshKit.xf(stump + Vector3(0, 0.705, 0)), k.splotch(0.2, 8, 0.4), Color("3a1410"))
	k.box(MeshKit.xf(stump + Vector3(0.02, 0.72, 0), Vector3(0, 30, 0)), Vector3(0.4, 0.008, 0.06), Color("9a9c98"))
	k.cyl_between(stump + Vector3(-0.15, 0.72, -0.1), stump + Vector3(-0.3, 0.72, -0.2), 0.016, 0.016, 5, Color("2a2420"))
	k.box(MeshKit.xf(stump + Vector3(0.1, 0.715, 0.12), Vector3(0, -40, 0)), Vector3(0.22, 0.006, 0.03), Color("b8bab4"))
	k.box(MeshKit.xf(stump + Vector3(0.1, 0.715, 0.12) + Vector3(-0.12, 0, 0.1), Vector3(0, -40, 0)), Vector3(0.1, 0.02, 0.025), Color("3a2a1e"))
	for i in 4:
		PropsRemains.add_antlers(k, MeshKit.xf(Vector3(4.6 + i * 0.25, 0.08, 7.3 + (i % 2) * 0.3), Vector3(85, i * 50.0, 0), Vector3(0.8, 0.8, 0.8)), Color("b8a888").darkened(i * 0.05))


## A pole frame with a hide laced inside it, leaning back on two props.
static func _hide_frame(k: MeshKit, t: Transform3D, color: Color) -> void:
	var w := 1.5
	var h := 1.9
	var pole := Rustic.wood(k, Rustic.BROWN)
	var lean := t * MeshKit.xf(Vector3.ZERO, Vector3(-12, 0, 0))
	for x: float in [-w * 0.5, w * 0.5]:
		k.cyl_between(lean * Vector3(x, 0, 0), lean * Vector3(x, h + 0.2, 0), 0.04, 0.035, 6, pole)
		k.cyl_between(lean * Vector3(x, h * 0.75, 0), t * Vector3(x, 0, 0.9), 0.03, 0.03, 5, pole.darkened(0.1))
	for y: float in [0.15, h]:
		k.cyl_between(lean * Vector3(-w * 0.5 - 0.1, y, 0), lean * Vector3(w * 0.5 + 0.1, y, 0), 0.035, 0.03, 6, pole)
	var c := lean * MeshKit.xf(Vector3(0, h * 0.53, 0.01))
	Rustic.hide(k, c, w - 0.4, h - 0.5, color)
	k.use(MeshKit.CLOTH)
	k.flat(c * MeshKit.xf(Vector3(0, 0, -0.004), Vector3(-90, 0, 0)), k.splotch(0.5, 10, 0.3), Color("4a3626"))
	for i in 4:
		var p := Vector3(k.rng.randf_range(-0.3, 0.3), k.rng.randf_range(-0.5, 0.5), 0.008)
		k.flat(c * MeshKit.xf(p, Vector3(90, 0, 0)), k.splotch(k.rng.randf_range(0.06, 0.16), 8, 0.5), Color("6a2a20").lerp(Color("8a6a50"), k.rng.randf() * 0.5))
	k.use(MeshKit.SOLID)
	for i in 10:
		var a := TAU * i / 10.0
		var edge := Vector3(cos(a) * (w - 0.4) * 0.5, sin(a) * (h - 0.5) * 0.5 + h * 0.53, 0.01)
		var frame_p := Vector3(clampf(edge.x * 1.6, -w * 0.5, w * 0.5), clampf(edge.y + sin(a) * 0.25, 0.15, h), 0)
		k.cyl_between(lean * edge, lean * frame_p, 0.004, 0.004, 3, Color("8a7a5a"), false, false)


## A cloud of flies circling at `pos` (CPU particles: dark specks).
static func _flies(pos: Vector3, radius: float, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Flies"
	p.position = pos
	p.amount = amount
	p.lifetime = 1.6
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.orbit_velocity_min = 0.6
	p.orbit_velocity_max = 1.4
	p.tangential_accel_min = -2.0
	p.tangential_accel_max = 2.0
	p.radial_accel_min = -1.2
	p.radial_accel_max = -0.6
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var quad := QuadMesh.new()
	quad.size = Vector2(0.014, 0.014)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("0e0c0a")
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	quad.material = mat
	p.mesh = quad
	p.local_coords = true
	p.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	return p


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
	# Mud splashed up the walls, soot round the pipe, a patched tear.
	k.use(MeshKit.CLOTH)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var z := -hz + 0.5 + i * (hz * 2.0 - 1.0) / 4.0
			k.flat(t * MeshKit.xf(Vector3(side * (hx + 0.006), 0.22, z), Vector3(0, 0, side * 90.0)), k.splotch(k.rng.randf_range(0.25, 0.45), 8, 0.5), Color("5a4a36"))
	k.flat(t * MeshKit.xf(Vector3(0.55, 2.38, 1.6), Vector3(0, 0, 25)), k.splotch(0.45, 9, 0.4), Color("3a342a"))
	k.flat(t * MeshKit.xf(Vector3(-hx - 0.008, 1.0, 0.6), Vector3(0, 0, -90)), PackedVector2Array([Vector2(-0.25, -0.2), Vector2(0.25, -0.2), Vector2(0.25, 0.2), Vector2(-0.25, 0.2)]), Color("6a6a4a"))
	k.use(MeshKit.SOLID)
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
	k.blob(MeshKit.xf(Vector3(0.01, -drop - 0.86, 0.0), Vector3(0, i * 40.0, 4)), Vector3(0.19, 0.3, 0.16), Color("6a2620"), 1, 0.25)
	k.blob(MeshKit.xf(Vector3(0.05, -drop - 0.8, -0.12), Vector3(0, i * 40.0, 0)), Vector3(0.12, 0.2, 0.1), Color("4e1a14"), 0, 0.2)
	k.cyl_between(Vector3(0.02, -drop - 1.1, -0.02), Vector3(0.02, -drop - 1.22, -0.02), 0.012, 0.004, 4, Color("4e1a14"))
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
	for i in FLOOD_POLES.size():
		var pole: Array = FLOOD_POLES[i]
		var base: Vector3 = pole[0]
		PropKit.cylinder(sb, base, 0.15, 7.0)
		var spot := SpotLight3D.new()
		spot.name = "Floodlight%d" % i
		spot.light_color = Color("e8f0ff")
		spot.light_energy = 2.5
		spot.spot_range = 32.0
		spot.spot_angle = 50.0
		spot.spot_attenuation = 1.2
		spot.shadow_enabled = false
		spot.transform = MeshKit.xf(base, Vector3(0, float(pole[1]), 0)) * MeshKit.xf(Vector3(0, 6.6, 0.4), Vector3(-25, 180, 0))
		root.add_child(spot)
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
		k.cyl(MeshKit.xf(p), 0.3, 0.3, 0.9, 12, (Color("2e5a8a") if i % 3 != 1 else Color("a83a2a")).lerp(Rustic.RUST, k.rng.randf_range(0.0, 0.35)))
		k.flat(MeshKit.xf(p + Vector3(0.2, 0.012, 0.25)), k.splotch(0.35, 8, 0.4), Color("1a1a18"))
		k.band(MeshKit.xf(p + Vector3(0, 0.3, 0)), 0.305, 0.03, 12, Color("1e3a5a"))
		k.band(MeshKit.xf(p + Vector3(0, 0.6, 0)), 0.305, 0.03, 12, Color("1e3a5a"))
	k.box(MeshKit.xf(Vector3(12.8, 0.4, -7.2)), Vector3(1.4, 0.8, 0.9), Color("c8c4b0"))
	_generator(k, MeshKit.xf(Vector3(11.8, 0, 9.1)))
	_core_boxes(k, MeshKit.xf(Vector3(-1.0, 0, 6.2)))
	_company_sign(k, MeshKit.xf(Vector3(7.0, 0, -13.5)))
	# Portable toilet in the corner.
	k.box(MeshKit.xf(Vector3(14.5, 1.15, 11.5)), Vector3(1.1, 2.3, 1.1), Color("2e5a8a"))
	k.box(MeshKit.xf(Vector3(14.5, 2.32, 11.5)), Vector3(1.15, 0.06, 1.15), Color("c8c4b8"))
	k.box(MeshKit.xf(Vector3(14.5, 0.25, 10.94)), Vector3(1.1, 0.5, 0.01), Color("3a3026"))
	_drill_dressing(k)
	return k.commit()


## Floodlight poles for the drill camp: (position, yaw the lamps face).
const FLOOD_POLES := [[Vector3(-14.5, 0, -11.5), 45.0], [Vector3(14.5, 0, -11.5), -45.0], [Vector3(-1.5, 0, 11.8), 180.0]]


## The drill camp's cold additions: floodlight poles, warning plates on the
## fence, a churned mud track from the gate to the rig with puddles, pallets
## and a stack of core boxes under plastic, grime on everything.
static func _drill_dressing(k: MeshKit) -> void:
	for pole: Array in FLOOD_POLES:
		_flood_pole(k, MeshKit.xf(pole[0] as Vector3, Vector3(0, float(pole[1]), 0)))
	var plates := [[Vector3(-10.0, 1.3, -13.06), 0.0, "KEEP OUT"], [Vector3(-5.0, 1.3, -13.06), 0.0, "DANGER"], [Vector3(10.5, 1.3, -13.06), 0.0, "NO TRESPASSING"],
		[Vector3(16.06, 1.3, -4.0), 90.0, "KEEP OUT"], [Vector3(16.06, 1.3, 7.0), 90.0, "DANGER"], [Vector3(-16.06, 1.3, 0.0), -90.0, "NO TRESPASSING"],
		[Vector3(5.0, 1.3, 13.06), 180.0, "KEEP OUT"]]
	for p: Array in plates:
		_warning_plate(k, MeshKit.xf(p[0] as Vector3, Vector3(0, float(p[1]), k.rng.randf_range(-4.0, 4.0))), str(p[2]))
	# Churned mud from the gate to the rig and the office.
	for i in 40:
		var t := k.rng.randf()
		var p := Vector3(0, 0, -13.0).lerp(Vector3(4.5, 0, -0.5) if i % 2 == 0 else Vector3(-5.0, 0, 1.5), t)
		p += Vector3(k.rng.randf_range(-1.8, 1.8), 0.012 + i * 0.0003, k.rng.randf_range(-1.0, 1.0))
		k.flat(MeshKit.xf(p, Vector3(0, k.rng.randf() * 180.0, 0)), k.splotch(k.rng.randf_range(0.35, 0.8), 9, 0.4), Color("4e4232").darkened(k.rng.randf_range(0.0, 0.2)))
	for p: Vector3 in [Vector3(1.0, 0.03, -8.0), Vector3(3.2, 0.03, -3.0), Vector3(-3.0, 0.03, -1.0)]:
		k.flat(MeshKit.xf(p), k.splotch(k.rng.randf_range(0.5, 0.9), 10, 0.35), Color("1e2224"))
	# Pallets, and core boxes stacked under a torn blue tarp.
	for i in 2:
		var t := MeshKit.xf(Vector3(9.0 + i * 1.3, 0, 10.5), Vector3(0, i * 8.0, 0))
		for x: float in [-0.5, 0.0, 0.5]:
			k.box(t * MeshKit.xf(Vector3(x, 0.05, 0)), Vector3(0.09, 0.1, 1.2), Rustic.wood(k, Color("a08a6a")))
		for z: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			k.box(t * MeshKit.xf(Vector3(0, 0.12, z)), Vector3(1.2, 0.025, 0.12), Rustic.wood(k, Color("a89270")))
	var stack := MeshKit.xf(Vector3(-0.8, 0, 9.5), Vector3(0, 12, 0))
	for i in 9:
		var y := 0.06 + (i / 3) * 0.13
		k.box(stack * MeshKit.xf(Vector3(0, y, -0.5 + (i % 3) * 0.5)), Vector3(1.1, 0.12, 0.46), Color("b08a5a").darkened(k.rng.randf_range(0.0, 0.2)))
		k.text(stack * MeshKit.xf(Vector3(0.556, y, -0.5 + (i % 3) * 0.5), Vector3(0, 90, 0)), "DH-%d" % (14 + i), 0.008, Color("2a2a2a"))
	k.use(MeshKit.CLOTH)
	var tarp := Color("2e4a6a")
	k.quad_facing(stack * Vector3(-0.65, 0.48, -0.85), stack * Vector3(0.45, 0.47, -0.85), stack * Vector3(0.4, 0.46, 0.2), stack * Vector3(-0.6, 0.5, 0.3), tarp, Vector3.UP)
	k.quad_facing(stack * Vector3(-0.65, 0.48, -0.85), stack * Vector3(-0.6, 0.5, 0.3), stack * Vector3(-0.75, 0.05, 0.35), stack * Vector3(-0.8, 0.0, -0.9), tarp.darkened(0.1), stack.basis * Vector3.LEFT)
	k.quad_facing(stack * Vector3(-0.6, 0.5, 0.3), stack * Vector3(0.4, 0.46, 0.2), stack * Vector3(0.3, 0.3, 0.55), stack * Vector3(-0.5, 0.25, 0.6), tarp.darkened(0.05), stack.basis * Vector3.BACK)
	k.use(MeshKit.SOLID)


## A steel floodlight pole (7 m) with two lamp heads facing t's +Z and a
## junction box at the foot.
static func _flood_pole(k: MeshKit, t: Transform3D) -> void:
	k.cyl(t * MeshKit.xf(Vector3.ZERO), 0.11, 0.07, 7.0, 8, Color("8a8c88"))
	k.box(t * MeshKit.xf(Vector3(0, 0.1, 0)), Vector3(0.5, 0.2, 0.5), Color("7a7670"))
	k.cyl_between(t * Vector3(-0.7, 6.8, 0.1), t * Vector3(0.7, 6.8, 0.1), 0.04, 0.04, 6, Color("7a7c78"))
	for x: float in [-0.5, 0.5]:
		var head := t * MeshKit.xf(Vector3(x, 6.65, 0.3), Vector3(-25, 0, 0))
		k.box(head, Vector3(0.48, 0.36, 0.2), Color("3a3c3a"))
		k.use(MeshKit.GLOW).box(head * MeshKit.xf(Vector3(0, 0, 0.101)), Vector3(0.4, 0.28, 0.005), Color("f4f0e0"))
		k.use(MeshKit.SOLID)
		k.cyl_between(t * Vector3(x, 6.8, 0.1), head * Vector3(0, 0.1, -0.1), 0.02, 0.02, 4, Color("3a3c3a"))
	k.box(t * MeshKit.xf(Vector3(0, 1.2, 0.12)), Vector3(0.3, 0.4, 0.14), Color("6a6c68"))
	k.tube(PackedVector3Array([t * Vector3(0, 1.0, 0.12), t * Vector3(0.1, 0.02, 0.4), t * Vector3(0.6, 0.02, 2.0)]), 0.015, 4, Color("1a1a1a"), false)
	for i in 4:
		k.box(t * MeshKit.xf(Vector3(0, 0.5 + i * 1.6, 0.0)), Vector3(0.02, 0.6, 0.11), Rustic.RUST.darkened(0.2))


## A small metal warning plate wired to the fence, facing t's -Z: a red
## band over the message, dirty and a little rusted at the holes.
static func _warning_plate(k: MeshKit, t: Transform3D, message: String) -> void:
	k.box(t, Vector3(0.6, 0.42, 0.006), Color("d8d4c8"))
	k.box(t * MeshKit.xf(Vector3(0, 0.13, -0.004)), Vector3(0.58, 0.13, 0.002), Color("a82a22"))
	var face := t * MeshKit.xf(Vector3(0, 0, -0.006), Vector3(0, 180, 0))
	k.text(face * MeshKit.xf(Vector3(0, 0.13, 0)), "WARNING", 0.012, Color("ece8dc"))
	k.text(face * MeshKit.xf(Vector3(0, -0.05, 0)), message, 0.0145 if message.length() < 10 else 0.0095, Color("1e1e1e"))
	for c: Vector2 in [Vector2(-0.27, 0.18), Vector2(0.27, 0.18), Vector2(-0.27, -0.18), Vector2(0.27, -0.18)]:
		k.flat(t * MeshKit.xf(Vector3(c.x, c.y - 0.04, -0.005), Vector3(-90, 0, 0)), k.splotch(0.03, 6, 0.4), Rustic.RUST)
	k.flat(t * MeshKit.xf(Vector3(0, -0.15, -0.0052), Vector3(-90, 0, 0)), k.splotch(0.18, 8, 0.5), Color("8a7a60"))


## Ridgeline's mark: a jagged ridge line over a bar, `size` wide, on t's XY
## plane facing -Z.
static func _ridgeline_logo(k: MeshKit, t: Transform3D, size: float, color: Color) -> void:
	var pts := [Vector2(-0.5, -0.15), Vector2(-0.25, 0.2), Vector2(-0.1, 0.02), Vector2(0.12, 0.38), Vector2(0.3, 0.1), Vector2(0.5, 0.25)]
	for i in pts.size() - 1:
		var a: Vector2 = pts[i] * size
		var b: Vector2 = pts[i + 1] * size
		var mid := (a + b) * 0.5
		k.box(t * MeshKit.xf(Vector3(mid.x, mid.y, 0), Vector3(0, 0, rad_to_deg(atan2(b.y - a.y, b.x - a.x)))), Vector3(a.distance_to(b) + size * 0.05, size * 0.07, 0.004), color)
	k.box(t * MeshKit.xf(Vector3(0, -0.3 * size, 0)), Vector3(size, size * 0.06, 0.004), color)


## Chain-link fence from a to b: posts every 3 m, a top rail, wire mesh and
## three strands of barbed wire.
static func _chain_link(k: MeshKit, a: Vector2, b: Vector2) -> void:
	var p0 := Vector3(a.x, 0, a.y)
	var p1 := Vector3(b.x, 0, b.y)
	var length := p0.distance_to(p1)
	var posts := int(ceil(length / 3.0))
	var out := (p1 - p0).normalized().cross(Vector3.UP)
	if out.dot(Vector3(p0.x + p1.x, 0, p0.z + p1.z)) < 0.0:
		out = -out
	for i in posts + 1:
		var p := p0.lerp(p1, float(i) / posts)
		k.cyl(MeshKit.xf(p), 0.045, 0.045, 2.0, 6, STEEL.darkened(k.rng.randf_range(0.0, 0.15)))
		k.cyl_between(p + Vector3(0, 1.95, 0), p + Vector3(0, 2.4, 0) + out * 0.4, 0.02, 0.02, 4, STEEL.darkened(0.2))
		k.flat(MeshKit.xf(p + Vector3(0, 0.01, 0)), k.splotch(0.12, 6), Rustic.RUST.darkened(0.3))
	k.cyl_between(p0 + Vector3(0, 1.95, 0), p1 + Vector3(0, 1.95, 0), 0.025, 0.025, 6, STEEL, false)
	for f: float in [0.33, 0.66, 1.0]:
		var o := Vector3(0, 1.95 + 0.45 * f, 0) + out * 0.4 * f
		_barbed(k, p0 + o, p1 + o)
	k.use(MeshKit.FENCE)
	var dir := (p1 - p0).normalized()
	k.quad_facing(p0 + Vector3(0, 0.05, 0), p1 + Vector3(0, 0.05, 0), p1 + Vector3(0, 1.95, 0), p0 + Vector3(0, 1.95, 0),
		Color.WHITE, dir.cross(Vector3.UP))
	k.use(MeshKit.SOLID)


## A strand of barbed wire from a to b, sagging a little, with barbs.
static func _barbed(k: MeshKit, a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5 + Vector3(0, -0.03, 0)
	k.tube(PackedVector3Array([a, mid, b]), 0.004, 3, Color("4a4642"), false)
	var n := int(a.distance_to(b) / 0.4)
	for i in n:
		var t := (i + 0.5) / n
		var p := a.lerp(b, t) + Vector3(0, -0.03 * sin(PI * t), 0)
		k.box(MeshKit.xf(p, Vector3(45, 0, 45)), Vector3(0.05, 0.006, 0.006), Color("4a4642"))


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
	# Grime: rust weeping from the roof edge, mud splashed up the skirt.
	for i in 18:
		var x := k.rng.randf_range(-hx + 0.2, hx - 0.2)
		var length := k.rng.randf_range(0.15, 0.9)
		k.box(t * MeshKit.xf(Vector3(x, 3.25 - length * 0.5, -hz - 0.012)), Vector3(k.rng.randf_range(0.012, 0.035), length, 0.002), Color("a89878").darkened(k.rng.randf_range(0.0, 0.2)))
	for i in 40:
		var x := k.rng.randf_range(-hx, hx)
		var y := 0.66 + pow(k.rng.randf(), 2.0) * 0.4
		k.flat(t * MeshKit.xf(Vector3(x, y, -hz - 0.013 - i * 0.00005), Vector3(-90, 0, 0)), k.splotch(lerpf(0.09, 0.025, (y - 0.66) / 0.4), 7, 0.5), Color("6a5a44").darkened(k.rng.randf_range(0.0, 0.25)))
	k.box(t * MeshKit.xf(Vector3(-hx - 0.25, 2.6, 0.3)), Vector3(0.5, 0.6, 0.9), Color("b8b4a8"))
	for i in 5:
		k.box(t * MeshKit.xf(Vector3(-hx - 0.505, 2.45 + i * 0.07, 0.3)), Vector3(0.01, 0.02, 0.8), Color("6a6860"))
	if office:
		k.text(t * MeshKit.xf(Vector3(-1.4, 2.92, -hz - 0.02), Vector3(0, 180, 0)), "RIDGELINE", 0.06, Color("2e5a8a"))
		_ridgeline_logo(k, t * MeshKit.xf(Vector3(-3.4, 2.9, -hz - 0.02)), 0.55, Color("2e5a8a"))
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
	k.text(face * MeshKit.xf(Vector3(0.3, 2.35, 0)), "RIDGELINE MINERALS", 0.055, WHITE_PAINT)
	_ridgeline_logo(k, t * MeshKit.xf(Vector3(1.85, 2.35, -0.042)), 0.36, WHITE_PAINT)
	for i in 10:
		var length := k.rng.randf_range(0.08, 0.3)
		k.box(t * MeshKit.xf(Vector3(k.rng.randf_range(-2.3, 2.3), 1.32 + length * 0.5, -0.034)), Vector3(k.rng.randf_range(0.012, 0.03), length, 0.002), Color("9a8a6c"))
	for x: float in [-2.2, 2.2]:
		k.box(t * MeshKit.xf(Vector3(x, 2.1, -0.075)), Vector3(0.03, 0.5, 0.002), Rustic.RUST)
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
	k.cyl(MeshKit.xf(Vector3(10.5, 0, -6.0)), 0.07, 0.05, 5.0, 8, Color("a8a49a"))
	_helipad_wear(k)
	k.box(MeshKit.xf(Vector3(10.5, 0.15, -6.0)), Vector3(0.6, 0.3, 0.6), Color("8a8478"))
	return k.commit()


## The sock below its pivot on the pole: an orange and white striped cone
## streaming out along +X.
static func _windsock_mesh() -> ArrayMesh:
	var k := MeshKit.new(78)
	k.cyl(MeshKit.xf(Vector3.ZERO), 0.03, 0.03, 0.4, 6, Color("4a4a4a"))
	k.use(MeshKit.CLOTH)
	var segs := 4
	for i in segs:
		var x0 := 0.08 + i * 0.36
		var r0 := 0.26 - i * 0.035
		var r1 := 0.26 - (i + 1) * 0.035
		var t := MeshKit.xf(Vector3(x0, 0.2 - i * 0.05, 0), Vector3(0, 0, -90 - i * 4.0))
		k.cyl(t, r0, r1, 0.36, 10, (ORANGE if i % 2 == 0 else WHITE_PAINT).darkened(0.1 * i), false)
	for i in 5:
		var a := TAU * i / 5.0
		var root := Vector3(0.08 + segs * 0.36, 0.2 - segs * 0.05, 0) + Vector3(0, cos(a), sin(a)) * 0.11
		k.quad_facing(root, root + Vector3(0, 0.03, 0.03), root + Vector3(k.rng.randf_range(0.2, 0.4), -0.1, 0.05), root + Vector3(k.rng.randf_range(0.2, 0.4), -0.12, 0.0), ORANGE.darkened(0.3), Vector3(0, cos(a), sin(a)))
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
	Rustic.sign_board(k, MeshKit.xf(Vector3(0, 2.52, -0.15)), Vector2(2.2, 0.26), Color("3e4a38"), PackedStringArray(["ASHFALL BASIN"]), Color("d8ceb0"), 0.03)
	# Gable roof over the board.
	for side: float in [-1.0, 1.0]:
		k.box(MeshKit.xf(Vector3(0, 2.83, side * 0.38), Vector3(side * 28.0, 0, 0)), Vector3(3.0, 0.04, 0.9), Color("4a3e30"))
	k.box(MeshKit.xf(Vector3(0, 3.1, 0)), Vector3(3.15, 0.08, 0.12), Color("4a3a2e"))
	_kiosk_roof(k)
	_kiosk_notices(k)
	k.box(MeshKit.xf(Vector3(0, 2.38, -0.02)), Vector3(2.7, 0.12, 0.2), wood)
	# Log barrier along the back of the lot.
	for i in 3:
		var x0 := -9.0 + i * 6.2
		for x: float in [x0 + 0.5, x0 + 4.9]:
			k.cyl(MeshKit.xf(Vector3(x, 0, 6.0)), 0.22, 0.2, 0.45, 8, Color("6a5038"))
		k.cyl_between(Vector3(x0, 0.6, 6.0), Vector3(x0 + 5.4, 0.6, 6.0), 0.2, 0.18, 8, Color("7a5a3e"))
	# A bear-proof trash can.
	k.box(MeshKit.xf(Vector3(-4.1, 0.6, 1.5)), Vector3(0.9, 1.2, 0.9), Color("44544a"))
	k.box(MeshKit.xf(Vector3(-4.1, 1.22, 1.5)), Vector3(0.95, 0.05, 0.95), Color("364638"))
	for i in 6:
		k.box(MeshKit.xf(Vector3(-4.1 + k.rng.randf_range(-0.4, 0.4), 0.9 - i * 0.03, 1.04)), Vector3(k.rng.randf_range(0.02, 0.05), k.rng.randf_range(0.2, 0.6), 0.004), Rustic.RUST)
	k.flat(MeshKit.xf(Vector3(-4.1, 0.6, 1.045), Vector3(-90, 0, 0)), k.splotch(0.2, 8, 0.5), Rustic.RUST.darkened(0.2))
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


## The kiosk's notices: curled, sun-bleached paper pinned over each other,
## one torn half away, a bear warning, rust-run staples, and shotgun pellet
## pocks across the header board.
static func _kiosk_notices(k: MeshKit) -> void:
	k.use(MeshKit.CLOTH)
	var papers := [[Vector3(0.75, 1.82, -0.09), Vector2(0.42, 0.3), -4.0, Color("d8d2bc")], [Vector3(0.62, 1.42, -0.092), Vector2(0.3, 0.38), 6.0, Color("c8bc98")],
		[Vector3(0.95, 1.3, -0.094), Vector2(0.28, 0.24), -9.0, Color("b8b4a4")], [Vector3(-1.0, 1.0, -0.09), Vector2(0.24, 0.3), 3.0, Color("d0c8b0")]]
	for p: Array in papers:
		var c: Vector3 = p[0]
		var size: Vector2 = p[1]
		var t := MeshKit.xf(c, Vector3(0, 0, float(p[2])))
		var curl := Vector3(0, 0, -0.03)
		k.quad_facing(t * Vector3(-size.x * 0.5, -size.y * 0.5, 0) + curl, t * Vector3(size.x * 0.5, -size.y * 0.5, 0) + curl * 0.5,
			t * Vector3(size.x * 0.5, size.y * 0.5, 0), t * Vector3(-size.x * 0.5, size.y * 0.5, 0), p[3], Vector3.FORWARD)
		for i in 4:
			k.quad_facing(t * Vector3(-size.x * 0.4, size.y * (0.3 - i * 0.15), -0.002), t * Vector3(size.x * k.rng.randf_range(0.0, 0.4), size.y * (0.3 - i * 0.15), -0.002),
				t * Vector3(size.x * k.rng.randf_range(0.0, 0.4), size.y * (0.33 - i * 0.15), -0.002), t * Vector3(-size.x * 0.4, size.y * (0.33 - i * 0.15), -0.002), Color("6a6658"), Vector3.FORWARD)
	# A torn notice: only the top strip left under its staple.
	k.quad_facing(Vector3(-0.15, 2.05, -0.095), Vector3(0.12, 2.06, -0.095), Vector3(0.08, 1.95, -0.1), Vector3(-0.12, 1.92, -0.098), Color("e0d8c4"), Vector3.FORWARD)
	k.use(MeshKit.SOLID)
	for p: Vector3 in [Vector3(0.75, 1.96, -0.1), Vector3(0.62, 1.6, -0.1), Vector3(-1.0, 1.14, -0.1), Vector3(0.0, 2.04, -0.1)]:
		k.box(MeshKit.xf(p), Vector3(0.012, 0.004, 0.004), Rustic.RUST)
		k.box(MeshKit.xf(p + Vector3(0, -0.04, 0.003)), Vector3(0.006, 0.07, 0.002), Rustic.RUST.darkened(0.2))
	for i in 18:
		var p := Vector3(k.rng.randf_range(-0.6, 0.2), 2.52 + k.rng.randf_range(-0.08, 0.08), -0.172)
		k.flat(MeshKit.xf(p, Vector3(-90, 0, 0)), k.splotch(0.008, 5, 0.2), Color("1a1612"))
	var bear := MeshKit.xf(Vector3(-1.85, 1.35, -0.05), Vector3(0, 0, 3))
	k.cyl_between(Vector3(-1.85, 0, 0.0), Vector3(-1.85, 1.45, 0.0), 0.05, 0.045, 6, Rustic.wood(k, Rustic.BROWN))
	Rustic.sign_board(k, bear, Vector2(0.62, 0.5), Color("c8a030"), PackedStringArray(["BEAR", "COUNTRY", "STORE FOOD", "SAFELY"]), Color("2a2620"), 0.012)


## The kiosk roof re-done in mossy shakes, and moss on the posts' feet.
static func _kiosk_roof(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		var theta := deg_to_rad(28.0)
		var up_slope := Vector3(0, sin(theta), -side * cos(theta))
		var normal := Vector3(0, cos(theta), side * sin(theta))
		var basis := Basis(up_slope, normal, up_slope.cross(normal))
		var eave := Vector3(0, 3.06 - 0.8 * sin(theta), side * 0.8 * cos(theta))
		var depth := 3.1
		var origin := eave - basis.z * depth * 0.5
		Rustic.shake_plane(k, Transform3D(basis, origin), 0.85, depth, Color("6a5e4c"), 0.04, 0.06)
	for x: float in [-1.3, 1.3]:
		k.blob(MeshKit.xf(Vector3(x, 0.05, 0)), Vector3(0.22, 0.1, 0.22), Rustic.MOSS, 1, 0.3, true)


## Helipad wear: the painted H and ring cracked and flaking into the gravel,
## weeds pushing through, a rusted fuel drum and a puddle by the edge.
static func _helipad_wear(k: MeshKit) -> void:
	var gravel := Color("8a8274")
	for i in 40:
		var a := k.rng.randf() * TAU
		var r := 5.25 + k.rng.randf_range(-0.2, 0.2)
		var p := Vector3(cos(a) * r, 0.0805, sin(a) * r)
		k.flat(MeshKit.xf(p, Vector3(0, k.rng.randf() * 180.0, 0)), k.splotch(k.rng.randf_range(0.08, 0.22), 6, 0.5), gravel.darkened(k.rng.randf_range(0.0, 0.15)))
	for i in 16:
		var p := Vector3(k.rng.randf_range(-1.8, 1.8), 0.0805, k.rng.randf_range(-2.1, 2.1))
		if absf(absf(p.x) - 1.4) > 0.4 and absf(p.z) > 0.4:
			continue
		k.flat(MeshKit.xf(p, Vector3(0, k.rng.randf() * 180.0, 0)), k.splotch(k.rng.randf_range(0.06, 0.18), 6, 0.5), gravel.darkened(k.rng.randf_range(0.0, 0.15)))
	for i in 30:
		var p := Vector3(k.rng.randf_range(-7.8, 7.8), 0.06, k.rng.randf_range(-7.8, 7.8))
		if i % 3 != 0 and absf(p.x) < 7.0 and absf(p.z) < 7.0:
			p = p.normalized() * 7.6 + Vector3(0, 0.06, 0)
		for j in 5:
			var tip := p + Vector3(k.rng.randf_range(-0.12, 0.12), k.rng.randf_range(0.15, 0.4), k.rng.randf_range(-0.12, 0.12))
			k.cyl_between(p, tip, 0.012, 0.002, 3, Color("6a6a3a").lerp(Color("8a7a4a"), k.rng.randf()), false)
	var drum := Vector3(9.4, 0, 6.6)
	k.cyl(MeshKit.xf(drum), 0.3, 0.3, 0.88, 14, Rustic.RUST, true, true)
	for y: float in [0.29, 0.59]:
		k.band(MeshKit.xf(drum + Vector3(0, y, 0)), 0.305, 0.03, 14, Rustic.RUST.darkened(0.3))
	k.flat(MeshKit.xf(drum + Vector3(0.3, 0.012, 0.3)), k.splotch(0.5, 8, 0.4), Color("26241e"))
	k.flat(MeshKit.xf(Vector3(-6.4, 0.07, 5.9)), k.splotch(1.1, 10, 0.3), Color("3a3a34"))
	k.flat(MeshKit.xf(Vector3(-6.4, 0.072, 5.9)), k.splotch(0.8, 10, 0.3), Color("1a2024"))
