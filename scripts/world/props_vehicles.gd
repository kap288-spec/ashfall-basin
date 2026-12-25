class_name PropsVehicles
extends RefCounted
## Vehicles: Hollis's old pickup, the trailhead SUV, Silo's small helicopter
## and the truck-mounted core drill rig. Noses point -Z.

const GLASS := Color("86aabb")
const TIRE := Color("24221f")
const HUB := Color("a8a69c")
const CHROME := Color("b6b4aa")
const UNDER := Color("2a2826")
const RUST := Color("6a3a24")


# --- pickup and SUV ----------------------------------------------------------

## Old pickup truck, about 5.3 m long, nose toward -Z.
static func truck() -> Node3D:
	var root := PropKit.root("truck")
	PropKit.add_mesh(root, PropKit.mesh("truck", _truck_mesh))
	var sb := PropKit.body(root)
	PropKit.box_span(sb, Vector3(-0.95, 0.25, -2.7), Vector3(0.95, 1.3, 2.7))
	PropKit.box_span(sb, Vector3(-0.92, 1.3, -0.85), Vector3(0.92, 1.98, 0.56))
	return root


## Boxy old 4x4 SUV for the trailhead, about 4.6 m long.
static func suv() -> Node3D:
	var root := PropKit.root("suv")
	PropKit.add_mesh(root, PropKit.mesh("suv", _suv_mesh))
	var sb := PropKit.body(root)
	PropKit.box_span(sb, Vector3(-0.92, 0.25, -2.35), Vector3(0.92, 1.95, 2.3))
	return root


static func _truck_mesh() -> ArrayMesh:
	var k := MeshKit.new(51)
	var body := Color("8e3426")
	_cab_body(k, -2.62, 0.56, body, Color("e8e2d2"), true)
	_pickup_bed(k, 0.6, 2.62, body)
	_wheels(k, [-1.65, 1.6], 0.82)
	_front_end(k, -2.62)
	k.box(MeshKit.xf(Vector3(0, 0.55, 2.7)), Vector3(1.9, 0.16, 0.12), CHROME)
	for x: float in [-0.8, 0.8]:
		k.box(MeshKit.xf(Vector3(x, 1.08, 2.63)), Vector3(0.14, 0.18, 0.03), Color("b02a22"))
	# Rust on the rocker panels.
	for side: float in [-1.0, 1.0]:
		k.flat(MeshKit.xf(Vector3(side * 0.93, 0.66, -0.4), Vector3(0, 0, side * -90)), k.splotch(0.12, 7), RUST)
		k.flat(MeshKit.xf(Vector3(side * 0.931, 0.72, 2.25), Vector3(0, 0, side * -90)), k.splotch(0.1, 7), RUST)
	_mud(k, -2.55, 2.6, [-1.65, 1.6], 0.935)
	return k.commit()


## Mud thrown up along both flanks from z0 to z1 (at |x| = half), thick low
## down and spattering higher, kept clear of the wheel arches at `wheels`.
static func _mud(k: MeshKit, z0: float, z1: float, wheels: Array, half: float) -> void:
	var mud := Color("4a3c2c")
	for side: float in [-1.0, 1.0]:
		var count := 0
		var tries := 0
		while count < 34 and tries < 200:
			tries += 1
			var z := k.rng.randf_range(z0, z1)
			var y := 0.5 + pow(k.rng.randf(), 2.0) * 0.6
			var clear := true
			for w: float in wheels:
				if Vector2(z - w, y - 0.42).length() < 0.56:
					clear = false
			if not clear:
				continue
			var r := lerpf(0.16, 0.03, (y - 0.5) / 0.6)
			k.flat(MeshKit.xf(Vector3(side * (half + 0.002 + count * 0.00005), y, z), Vector3(0, 0, side * -90)), k.splotch(r, 7, 0.5),
				mud.lerp(Color("6a5a44"), k.rng.randf() * 0.5))
			count += 1


static func _suv_mesh() -> ArrayMesh:
	var k := MeshKit.new(52)
	var body := Color("a58660")
	_cab_body(k, -2.3, 2.25, body, Color("ece6d6"), false)
	_wheels(k, [-1.45, 1.4], 0.82)
	_front_end(k, -2.3)
	k.box(MeshKit.xf(Vector3(0, 0.55, 2.32)), Vector3(1.9, 0.16, 0.12), CHROME)
	k.cyl_between(Vector3(0, 1.0, 2.26), Vector3(0, 1.0, 2.5), 0.36, 0.36, 12, TIRE)
	k.cyl_between(Vector3(0, 1.0, 2.5), Vector3(0, 1.0, 2.52), 0.18, 0.18, 10, HUB)
	for x: float in [-0.82, 0.82]:
		k.box(MeshKit.xf(Vector3(x, 1.15, 2.26)), Vector3(0.12, 0.2, 0.03), Color("b02a22"))
	k.box(MeshKit.xf(Vector3(0, 2.02, 0.6)), Vector3(1.5, 0.05, 2.4), Color("3a3836"))
	_mud(k, -2.25, 2.2, [-1.45, 1.4], 0.927)
	return k.commit()


## Hood and cab (and for an SUV the whole body) as one extruded side outline
## with wheel arches cut out, plus windows. The cab ends at `z_back`.
static func _cab_body(k: MeshKit, z_front: float, z_back: float, body: Color, roof: Color, pickup: bool) -> void:
	var w := 1.85
	var arches: Array = [-1.65] if pickup else [-1.45, 1.4]
	var outline := _arch_bottom(z_front, z_back, 0.5, arches, 0.48)
	var shield_z := -0.85 if pickup else -0.9
	var roof_z := -0.45 if pickup else -0.55
	var roof_back := z_back - 0.1
	for p: Vector2 in [Vector2(z_front, 1.15), Vector2(z_front + 0.12, 1.27), Vector2(shield_z, 1.32),
			Vector2(roof_z, 1.98), Vector2(roof_back, 1.98), Vector2(z_back, 1.94)]:
		outline.append(p)
	k.prism(MeshKit.xf(Vector3.ZERO, Vector3(0, -90, 0)), outline, w, body)
	k.box(MeshKit.xf(Vector3(0, 1.985, (roof_z + roof_back) * 0.5)), Vector3(w - 0.04, 0.02, roof_back - roof_z), roof)
	# Windshield on the slanted face.
	var out := Vector3(0, 0.55, -1).normalized() * 0.006
	var a := Vector3(0, 1.36, shield_z + 0.03)
	var b := Vector3(0, 1.93, roof_z - 0.02)
	k.quad_facing(Vector3(-0.82, a.y, a.z) + out, Vector3(0.82, a.y, a.z) + out,
		Vector3(0.8, b.y, b.z) + out, Vector3(-0.8, b.y, b.z) + out, GLASS, Vector3(0, 0.5, -1))
	# Side windows: front door window under the slanted pillar, then the rest.
	var top_z := lerpf(shield_z, roof_z, (1.9 - 1.32) / 0.66) + 0.05
	var panes: Array = [[shield_z + 0.08, -0.04, top_z]]
	if pickup:
		panes.append([0.08, z_back - 0.14, 0.08])
	else:
		panes.append([0.08, 1.0, 0.08])
		panes.append([1.1, z_back - 0.14, 1.1])
	for sx: float in [-1.0, 1.0]:
		var x := sx * (w * 0.5 + 0.004)
		for pane: Array in panes:
			var z0: float = pane[0]
			var z1: float = pane[1]
			var zt: float = pane[2]
			k.quad_facing(Vector3(x, 1.37, z0), Vector3(x, 1.37, z1), Vector3(x, 1.9, z1), Vector3(x, 1.9, zt), GLASS, Vector3(sx, 0, 0))
		k.box(MeshKit.xf(Vector3(sx * 1.0, 1.45, shield_z + 0.05)), Vector3(0.1, 0.14, 0.05), UNDER)
		k.box(MeshKit.xf(Vector3(x, 1.2, -0.3)), Vector3(0.01, 0.03, 0.16), CHROME)
	k.quad_facing(Vector3(-0.7, 1.42, z_back + 0.004), Vector3(0.7, 1.42, z_back + 0.004),
		Vector3(0.7, 1.86, z_back + 0.004), Vector3(-0.7, 1.86, z_back + 0.004), GLASS, Vector3.BACK)
	k.box(MeshKit.xf(Vector3(0, 0.42, (z_front + z_back) * 0.5)), Vector3(1.3, 0.2, z_back - z_front - 0.4), UNDER)


## Bottom edge of a side outline from z1 back to z0 at height y, with
## wheel arches of radius r around wheels centered on `arches` (axle 0.42 up).
static func _arch_bottom(z0: float, z1: float, y: float, arches: Array, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(Vector2(z1, y))
	var sorted := arches.duplicate()
	sorted.sort()
	sorted.reverse()
	var t0 := asin(clampf((y - 0.42) / r, -1.0, 1.0))
	for a: float in sorted:
		if a < z0 or a > z1:
			continue
		for i in 9:
			var t := lerpf(t0, PI - t0, i / 8.0)
			out.append(Vector2(a + cos(t) * r, 0.42 + sin(t) * r))
	out.append(Vector2(z0, y))
	return out


## Pickup bed: floor, side walls with the rear arch, front wall, tailgate.
static func _pickup_bed(k: MeshKit, z0: float, z1: float, body: Color) -> void:
	var side := MeshKit.xf(Vector3.ZERO, Vector3(0, -90, 0))
	for sx: float in [-1.0, 1.0]:
		var outline := _arch_bottom(z0, z1, 0.5, [1.6], 0.48)
		outline.append(Vector2(z0, 1.25))
		outline.append(Vector2(z1, 1.25))
		k.prism(MeshKit.xf(Vector3(sx * 0.885, 0, 0)) * side, outline, 0.08, body)
	k.box(MeshKit.xf(Vector3(0, 0.66, (z0 + z1) * 0.5)), Vector3(1.7, 0.08, z1 - z0), Color("3a3634"))
	k.box(MeshKit.xf(Vector3(0, 0.95, z0 + 0.04)), Vector3(1.7, 0.6, 0.08), body)
	k.box(MeshKit.xf(Vector3(0, 0.92, z1 - 0.04)), Vector3(1.7, 0.6, 0.08), body.darkened(0.05))
	k.box(MeshKit.xf(Vector3(0, 0.42, (z0 + z1) * 0.5)), Vector3(1.3, 0.2, z1 - z0), UNDER)


## Tires with hubcaps at the given axle positions along Z.
static func _wheels(k: MeshKit, axles: Array, half_track: float) -> void:
	for z: float in axles:
		for sx: float in [-1.0, 1.0]:
			var outer := Vector3(sx * (half_track + 0.13), 0.4, z)
			var inner := Vector3(sx * (half_track - 0.13), 0.4, z)
			k.cyl_between(inner, outer, 0.4, 0.4, 14, TIRE)
			k.cyl_between(outer, outer + Vector3(sx * 0.015, 0, 0), 0.2, 0.17, 12, HUB)


## Grille, headlights and front bumper on a body whose nose is at z_front.
static func _front_end(k: MeshKit, z_front: float) -> void:
	k.box(MeshKit.xf(Vector3(0, 0.55, z_front - 0.06)), Vector3(1.95, 0.18, 0.12), CHROME)
	k.box(MeshKit.xf(Vector3(0, 0.92, z_front - 0.005)), Vector3(1.1, 0.34, 0.02), Color("1e1e1e"))
	for i in 4:
		k.box(MeshKit.xf(Vector3(0, 0.8 + i * 0.08, z_front - 0.012)), Vector3(1.08, 0.025, 0.012), CHROME)
	for x: float in [-0.72, 0.72]:
		k.cyl_between(Vector3(x, 0.94, z_front), Vector3(x, 0.94, z_front - 0.03), 0.11, 0.11, 12, CHROME)
		k.cyl_between(Vector3(x, 0.94, z_front - 0.03), Vector3(x, 0.94, z_front - 0.035), 0.085, 0.085, 12, Color("f0e6bc"))


# --- helicopter --------------------------------------------------------------

## Small four-seat helicopter, about 9 m long plus rotor (10 m across), nose
## toward -Z. The main rotor is a child named "Rotor" that code can spin
## around Y.
static func helicopter() -> Node3D:
	var root := PropKit.root("helicopter")
	PropKit.add_mesh(root, PropKit.mesh("helicopter", _heli_mesh))
	var rotor := PropKit.add_mesh(root, PropKit.mesh("heli_rotor", _rotor_mesh), "Rotor",
		MeshKit.xf(Vector3(0, 2.86, -0.4)))
	rotor.rotation.y = deg_to_rad(20)
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 1.45, -0.9)), Vector3(1.75, 1.9, 3.2))
	PropKit.box(sb, MeshKit.xf(Vector3(0, 1.8, 3.2)), Vector3(0.5, 0.55, 5.8))
	PropKit.box(sb, MeshKit.xf(Vector3(0, 2.3, 6.2)), Vector3(0.2, 1.4, 0.9))
	for sx: float in [-1.05, 1.05]:
		PropKit.box(sb, MeshKit.xf(Vector3(sx, 0.12, -0.6)), Vector3(0.14, 0.24, 3.6))
	root.add_to_group(&"helicopter")
	return root


static func _heli_mesh() -> ArrayMesh:
	var k := MeshKit.new(53)
	var white := Color("ece6d8")
	var red := Color("b3392b")
	var color_fn := func(d: Vector3) -> Color:
		if d.y > 0.7:
			return white
		if d.z < -0.35 and d.y > -0.15:
			return GLASS
		if absf(d.x) > 0.55 and d.y > -0.05 and d.y < 0.62 and d.z > -0.45 and d.z < 0.35:
			return GLASS
		if d.y < -0.32 and d.y > -0.5:
			return red
		if d.y <= -0.5:
			return Color("4a4c50")
		return white
	_painted_blob(k, MeshKit.xf(Vector3(0, 1.45, -1.0)), Vector3(0.85, 0.95, 1.55), color_fn)
	k.blob(MeshKit.xf(Vector3(0, 2.25, 0.15)), Vector3(0.52, 0.38, 1.0), white, 1)
	k.box(MeshKit.xf(Vector3(0, 2.0, 0.6)), Vector3(0.7, 0.5, 0.9), white.darkened(0.05))
	k.cyl_between(Vector3(0, 2.55, -0.4), Vector3(0, 2.88, -0.4), 0.09, 0.07, 8, Color("5a5a5c"))
	# Tail boom, fin, stabilizer, tail rotor.
	k.cyl_between(Vector3(0, 1.8, 0.2), Vector3(0, 1.95, 6.3), 0.3, 0.1, 10, white)
	k.band(MeshKit.along(Vector3(0, 1.84, 2.0), Vector3(0, 1.85, 2.1)), 0.26, 0.3, 10, red)
	var fin := PackedVector2Array([Vector2(0, 0), Vector2(0.55, 0.0), Vector2(1.1, 1.15),
		Vector2(0.75, 1.2), Vector2(0.15, 0.25)])
	k.prism(MeshKit.xf(Vector3(0, 1.82, 5.75), Vector3(0, -90, 0)), fin, 0.07, red)
	var fin_low := PackedVector2Array([Vector2(0, 0), Vector2(0.45, 0), Vector2(0.65, -0.55), Vector2(0.45, -0.6)])
	k.prism(MeshKit.xf(Vector3(0, 1.88, 5.75), Vector3(0, -90, 0)), fin_low, 0.06, white)
	k.box(MeshKit.xf(Vector3(0, 1.92, 5.3)), Vector3(1.3, 0.05, 0.35), white)
	var hub := Vector3(-0.12, 2.35, 6.45)
	k.cyl_between(hub, hub + Vector3(-0.08, 0, 0), 0.05, 0.05, 8, Color("5a5a5c"))
	k.box(MeshKit.xf(hub + Vector3(-0.1, 0, 0), Vector3(30, 0, 0)), Vector3(0.02, 1.3, 0.1), Color("3a3a3c"))
	# Skids and struts.
	for sx: float in [-1.05, 1.05]:
		k.tube(PackedVector3Array([Vector3(sx, 0.1, 1.2), Vector3(sx, 0.08, -1.9), Vector3(sx, 0.14, -2.3),
			Vector3(sx, 0.32, -2.5)]), 0.05, 6, Color("6a6c6e"))
		for z: float in [-1.6, 0.4]:
			k.cyl_between(Vector3(sx, 0.1, z), Vector3(sx * 0.45, 0.75, z), 0.045, 0.045, 6, Color("6a6c6e"))
	k.box(MeshKit.xf(Vector3(0, 0.62, -0.6)), Vector3(1.0, 0.25, 2.2), Color("4a4c50"))
	return k.commit()


## An ellipsoid whose faces are colored by where they sit on the unit
## sphere (`color_fn(direction) -> Color`), for windows and stripes.
static func _painted_blob(k: MeshKit, t: Transform3D, radii: Vector3, color_fn: Callable) -> void:
	var ico := MeshKit.icosphere(2)
	var verts: PackedVector3Array = ico[0]
	var faces: PackedInt32Array = ico[1]
	for f in range(0, faces.size(), 3):
		var a := verts[faces[f]]
		var b := verts[faces[f + 1]]
		var c := verts[faces[f + 2]]
		var mid := ((a + b + c) / 3.0).normalized()
		var col: Color = color_fn.call(mid)
		var pa := t * (a * radii)
		var pb := t * (b * radii)
		var pc := t * (c * radii)
		var na := (t.basis * (a / radii)).normalized()
		var nb := (t.basis * (b / radii)).normalized()
		var nc := (t.basis * (c / radii)).normalized()
		k.tri_n(pa, pb, pc, na, nb, nc, col, col, col)


static func _rotor_mesh() -> ArrayMesh:
	var k := MeshKit.new(54)
	k.cyl(MeshKit.xf(Vector3(0, -0.05, 0)), 0.16, 0.12, 0.14, 8, Color("4a4a4c"))
	for sx: float in [-1.0, 1.0]:
		k.box(MeshKit.xf(Vector3(sx * 2.6, 0.02 - 0.05, 0), Vector3(sx * 2.0, 0, 0)), Vector3(5.0, 0.04, 0.26), Color("2e2e30"))
		k.box(MeshKit.xf(Vector3(sx * 4.9, -0.07, 0)), Vector3(0.3, 0.045, 0.265), Color("d8b42e"))
	return k.commit()


# --- drill rig ---------------------------------------------------------------

## Truck-mounted core drill rig with its mast raised (about 9 m), nose toward
## -Z, mast at the back.
static func drill_rig() -> Node3D:
	var root := PropKit.root("drill_rig")
	PropKit.add_mesh(root, PropKit.mesh("drill_rig", _drill_rig_mesh))
	var sb := PropKit.body(root)
	PropKit.box_span(sb, Vector3(-1.25, 0.2, -4.2), Vector3(1.25, 1.5, 4.3))
	PropKit.box_span(sb, Vector3(-1.1, 1.5, -4.2), Vector3(1.1, 3.0, -2.4))
	PropKit.box_span(sb, Vector3(-0.5, 1.5, 3.25), Vector3(0.5, 10.4, 4.25))
	return root


static func _drill_rig_mesh() -> ArrayMesh:
	var k := MeshKit.new(55)
	var cab := Color("e0a830")
	var steel := Color("3a3c3e")
	var mast := Color("d07a22")
	# Truck: cab, frame, deck, six wheels.
	k.box(MeshKit.xf(Vector3(0, 0.75, 0)), Vector3(1.2, 0.5, 8.2), UNDER)
	k.box(MeshKit.xf(Vector3(0, 1.9, -3.3)), Vector3(2.3, 1.6, 1.8), cab)
	k.box(MeshKit.xf(Vector3(0, 1.0, -3.6)), Vector3(2.3, 0.6, 1.4), cab.darkened(0.1))
	k.quad_facing(Vector3(-1.0, 2.05, -4.205), Vector3(1.0, 2.05, -4.205), Vector3(1.0, 2.6, -4.205),
		Vector3(-1.0, 2.6, -4.205), GLASS, Vector3.FORWARD)
	for sx: float in [-1.0, 1.0]:
		k.quad_facing(Vector3(sx * 1.155, 2.05, -3.9), Vector3(sx * 1.155, 2.05, -3.0), Vector3(sx * 1.155, 2.6, -3.0),
			Vector3(sx * 1.155, 2.6, -3.9), GLASS, Vector3(sx, 0, 0))
	k.box(MeshKit.xf(Vector3(0, 0.75, -4.25)), Vector3(2.4, 0.3, 0.15), steel)
	for x: float in [-0.8, 0.8]:
		k.cyl_between(Vector3(x, 1.25, -4.2), Vector3(x, 1.25, -4.23), 0.13, 0.13, 10, Color("f0e6bc"))
	_wheels(k, [-3.3], 0.95)
	_wheels(k, [1.6, 2.6], 0.95)
	k.box(MeshKit.xf(Vector3(0, 1.3, 0.9)), Vector3(2.5, 0.16, 6.8), steel)
	# Power pack with exhaust, rod rack with core rods, water tank.
	k.box(MeshKit.xf(Vector3(0, 2.0, -1.6)), Vector3(2.0, 1.3, 1.4), cab)
	k.box(MeshKit.xf(Vector3(0, 2.0, -2.305)), Vector3(1.6, 0.9, 0.02), Color("2a2a2a"))
	k.cyl_between(Vector3(0.8, 2.6, -1.9), Vector3(0.8, 3.6, -1.9), 0.07, 0.07, 8, Color("4a4a4a"))
	for z: float in [-0.4, 1.0, 2.4]:
		for sx: float in [-1.0, 1.0]:
			k.box(MeshKit.xf(Vector3(sx * 1.05, 1.75, z)), Vector3(0.08, 0.8, 0.08), steel)
	for row in 3:
		for i in 6:
			var x := 0.55 + i * 0.09
			k.cyl_between(Vector3(x, 1.45 + row * 0.1, -0.6), Vector3(x, 1.45 + row * 0.1, 2.6), 0.04, 0.04, 6, Color("7a7c78"))
	k.cyl_between(Vector3(-0.6, 1.8, -0.6), Vector3(-0.6, 1.8, 1.8), 0.45, 0.45, 12, Color("2e5a8a"))
	# Outrigger jacks at the corners.
	for sx: float in [-1.0, 1.0]:
		for z: float in [-2.2, 4.1]:
			k.box(MeshKit.xf(Vector3(sx * 1.35, 1.0, z)), Vector3(0.5, 0.14, 0.14), steel)
			k.box(MeshKit.xf(Vector3(sx * 1.55, 0.5, z)), Vector3(0.12, 1.0, 0.12), mast)
			k.box(MeshKit.xf(Vector3(sx * 1.55, 0.03, z)), Vector3(0.4, 0.06, 0.4), steel)
	_drill_mast(k, Vector3(0, 1.38, 3.75), 9.0, mast)
	return k.commit()


## Lattice mast standing on `base`: four corner posts, rungs and diagonals,
## a drill head partway up, a crown block on top and rods down the middle.
static func _drill_mast(k: MeshKit, base: Vector3, height: float, color: Color) -> void:
	var h := 0.36
	var corners := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	for c: Vector3 in corners:
		k.cyl_between(base + c, base + c + Vector3(0, height, 0), 0.05, 0.05, 6, color)
	var level := 0.0
	var step := 0.9
	while level < height - 0.1:
		for i in 4:
			var a: Vector3 = corners[i]
			var b: Vector3 = corners[(i + 1) % 4]
			k.cyl_between(base + a + Vector3(0, level, 0), base + b + Vector3(0, level, 0), 0.025, 0.025, 4, color, false)
			k.cyl_between(base + a + Vector3(0, level, 0), base + b + Vector3(0, level + step, 0), 0.02, 0.02, 4, color.darkened(0.15), false)
		level += step
	k.box(MeshKit.xf(base + Vector3(0, height + 0.15, 0)), Vector3(0.95, 0.3, 0.95), color.darkened(0.2))
	k.cyl_between(base + Vector3(-0.2, height + 0.35, 0), base + Vector3(0.2, height + 0.35, 0), 0.22, 0.22, 10, Color("4a4a4a"))
	k.box(MeshKit.xf(base + Vector3(0, 3.4, -0.5)), Vector3(0.75, 0.9, 0.55), Color("3a3c3e"))
	k.cyl_between(base + Vector3(0, 3.4, -0.85), base + Vector3(0, 3.4, -0.78), 0.2, 0.2, 10, Color("c8302a"))
	k.cyl_between(base + Vector3(0, -1.4, -0.55), base + Vector3(0, 7.0, -0.55), 0.045, 0.045, 6, Color("8a8c88"))
	k.box(MeshKit.xf(base + Vector3(0, 0.15, -0.55)), Vector3(0.6, 0.3, 0.5), Color("3a3c3e"))
	k.cyl_between(base + Vector3(0, 0.1, -1.2), base + Vector3(0, 3.0, -0.4), 0.08, 0.06, 8, Color("9a9c98"))
