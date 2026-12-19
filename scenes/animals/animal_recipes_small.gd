class_name AnimalRecipesSmall
extends RefCounted
## Model recipes for the raven (a bird rig with two-part wings), the
## rattlesnake (coiled on a flat rock, with a neck chain that rises and
## strikes) and the bat mesh used by the bat swarm.


static func raven(b: AnimalRigBuilder) -> void:
	var black := Color("1b1b22")
	var sheen := Color("2a2b33")
	var beak := Color("121214")
	b.params.merge({"rig": &"bird", "flap_rate": 3.0, "length": 0.62, "height": 0.3, "width": 1.35,
		"view_range": 900.0, "head_pos": Vector3(0.0, 0.21, -0.2)}, true)
	b.joint(&"body", &"", Vector3(0.0, 0.16, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 0.16, 0.02), Vector3(0.075, 0.075, 0.19), sheen, black, 1)
	k.ellipsoid(Vector3(0.0, 0.15, -0.09), Vector3(0.07, 0.075, 0.1), sheen, black, 1)
	b.joint(&"head", &"body", Vector3(0.0, 0.2, -0.16))
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 0.215, -0.2), Vector3(0.055, 0.055, 0.065), sheen, black, 1)
	h.ellipsoid(Vector3(0.0, 0.185, -0.18), Vector3(0.045, 0.045, 0.05), black, black, 0)
	h.cone(Vector3(0.0, 0.208, -0.25), Vector3(0.0, 0.19, -0.345), 0.028, beak, beak, 5, 0.8)
	b.joint(&"tail", &"body", Vector3(0.0, 0.16, 0.18))
	b.kit(&"tail").ellipsoid(Vector3(0.0, 0.155, 0.3), Vector3(0.07, 0.014, 0.13), sheen, black, 1)
	for side: float in [-1.0, 1.0]:
		var inner := StringName("wing_l" if side < 0.0 else "wing_r")
		var outer := StringName("wing_l2" if side < 0.0 else "wing_r2")
		b.joint(inner, &"body", Vector3(0.06 * side, 0.185, -0.04))
		b.kit(inner).ellipsoid(Vector3(0.21 * side, 0.185, -0.01), Vector3(0.17, 0.014, 0.1), sheen, black, 1)
		b.joint(outer, inner, Vector3(0.36 * side, 0.185, -0.01))
		var ko := b.kit(outer)
		ko.ellipsoid(Vector3(0.5 * side, 0.185, 0.02), Vector3(0.16, 0.01, 0.075), sheen, black, 1)
		for f in 4:
			var root := Vector3((0.58 + f * 0.012) * side, 0.185, -0.03 + f * 0.035)
			ko.cone(root, root + Vector3(0.12 * side, 0.0, 0.03 + f * 0.02), 0.022, black, black, 4, 0.3)
		var leg := StringName("leg_l" if side < 0.0 else "leg_r")
		b.joint(leg, &"body", Vector3(0.035 * side, 0.11, 0.0))
		var kl := b.kit(leg)
		kl.limb(Vector3(0.035 * side, 0.11, 0.0), Vector3(0.035 * side, 0.01, 0.0), 0.011, 0.008, beak, beak, 4)
		kl.limb(Vector3(0.035 * side, 0.008, 0.02), Vector3(0.035 * side, 0.008, -0.05), 0.008, 0.006, beak, beak, 4)


static func rattlesnake(b: AnimalRigBuilder) -> void:
	var rock_top := Color("8a8478")
	var rock_low := Color("57534b")
	var light := Color("b39c6c")
	var dark := Color("56462f")
	var belly := Color("d8c9a0")
	var rattle := Color("c9b48a")
	b.params.merge({"rig": &"snake", "length": 1.0, "height": 0.36, "width": 1.0,
		"head_pos": Vector3(0.0, 0.3, -0.25)}, true)
	b.joint(&"body", &"", Vector3.ZERO)
	var k := b.kit(&"body")
	# The warm flat rock it suns on.
	k.ellipsoid(Vector3(0.0, 0.07, 0.0), Vector3(0.42, 0.14, 0.36), rock_top, rock_low, 2, Basis.IDENTITY, 0.08)
	# The coil: a spiral of banded body, tail end outside.
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	var colors: Array[Color] = []
	var count := 44
	for i in count:
		var f := float(i) / (count - 1)
		var a := f * 2.3 * TAU
		var r := lerpf(0.21, 0.07, f)
		points.append(Vector3(cos(a) * r, 0.225 + f * 0.05, sin(a) * r))
		radii.append(lerpf(0.026, 0.038, minf(f * 3.0, 1.0)))
		colors.append(light if (i / 2) % 2 == 0 else dark)
	k.tube(points, radii, colors, 7, 0.8)
	var inner_end := points[count - 1]
	k.limb(inner_end, Vector3(0.0, 0.27, 0.02), 0.038, 0.036, dark, light)
	b.joint(&"tail", &"body", points[0])
	var kt := b.kit(&"tail")
	var out := (points[0] - points[1]).normalized()
	for s in 4:
		var c := points[0] + out * (0.02 + s * 0.022)
		kt.ellipsoid(c, Vector3(0.017, 0.017, 0.017) * (1.0 - s * 0.12), rattle, rattle.darkened(0.25), 0)
	b.joint(&"neck", &"body", Vector3(0.0, 0.27, 0.02))
	b.kit(&"neck").limb(Vector3(0.0, 0.27, 0.02), Vector3(0.0, 0.27, -0.1), 0.035, 0.032, light, dark)
	b.joint(&"neck2", &"neck", Vector3(0.0, 0.27, -0.1))
	b.kit(&"neck2").limb(Vector3(0.0, 0.27, -0.1), Vector3(0.0, 0.27, -0.2), 0.032, 0.026, dark, light)
	b.joint(&"head", &"neck2", Vector3(0.0, 0.27, -0.2))
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 0.278, -0.245), Vector3(0.045, 0.022, 0.055), light, belly, 1)
	h.ellipsoid(Vector3(0.0, 0.29, -0.25), Vector3(0.03, 0.012, 0.04), dark, dark, 0)
	for side: float in [-1.0, 1.0]:
		h.ellipsoid(Vector3(0.032 * side, 0.285, -0.27), Vector3(0.008, 0.008, 0.008), Color("1a1510"), Color("1a1510"), 0)
	b.jaw(Vector3(0.0, 0.268, -0.22), Vector3(0.0, 0.266, -0.29), 0.018, 0.012, belly)


## One bat with its wings spread along x, for the swarm's flap shader (which
## bends vertices up and down by their distance from the body).
static func bat_mesh(material: Material) -> ArrayMesh:
	var body := Color("3b2f27")
	var wing := Color("2a211c")
	var k := AnimalMeshKit.new()
	k.ellipsoid(Vector3.ZERO, Vector3(0.025, 0.022, 0.05), body, body.darkened(0.2), 1)
	k.ellipsoid(Vector3(0.0, 0.006, -0.05), Vector3(0.016, 0.016, 0.017), body, body, 0)
	for side: float in [-1.0, 1.0]:
		k.ellipsoid(Vector3(0.085 * side, 0.0, 0.005), Vector3(0.085, 0.005, 0.045), wing, wing, 1)
		k.cone(Vector3(0.008 * side, 0.016, -0.055), Vector3(0.012 * side, 0.04, -0.06), 0.007, body, body, 4)
	return k.commit(material)
