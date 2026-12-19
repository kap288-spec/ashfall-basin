class_name AnimalRecipesHoofed
extends RefCounted
## Model recipes for the elk (cow and bull), the bull moose, the mule deer
## and the mountain goat. Sizes in meters, model space (see AnimalRigBuilder).
## What reads at 30 m: the moose's height, humped shoulders, long drooping
## muzzle, bell and broad palmate antlers; the bull elk's swept-back antlers
## and dark neck over a pale rump; the mule deer's big ears; the goat's
## white shaggy coat, beard and short black horns.


static func elk(b: AnimalRigBuilder, bull: bool) -> void:
	var body := Color("a78562")
	var top := Color("ba996f")
	var belly := Color("6a503a")
	var neck := Color("553c29") if not bull else Color("402c1e")
	var mane := Color("3d2b1d") if not bull else Color("2c1f15")
	var legs := Color("4a3526")
	var rump := Color("dfcba2")
	var hoof := Color("242020")
	b.params.merge({"leg_len": 1.08, "trots": true, "length": 2.25, "height": 1.7 if not bull else 2.75,
		"width": 0.6, "nod": 1.0, "graze_neck": -1.15, "graze_head": -0.5, "lie_drop": 0.65,
		"flee_tail": 0.25, "head_pos": Vector3(0.0, 1.64, -1.0)}, true)
	b.joint(&"body", &"", Vector3(0.0, 1.12, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 1.13, 0.0), Vector3(0.27, 0.3, 0.72), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 1.1, -0.48), Vector3(0.26, 0.34, 0.32), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 1.14, 0.5), Vector3(0.25, 0.29, 0.3), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 1.29, -0.4), Vector3(0.17, 0.14, 0.26), top, body, 1)
	k.ellipsoid(Vector3(0.0, 1.15, 0.68), Vector3(0.21, 0.24, 0.14), rump, rump.darkened(0.15), 1)
	k.ellipsoid(Vector3(0.0, 1.06, -0.52), Vector3(0.22, 0.3, 0.26), neck, neck.darkened(0.2), 1)
	var front := {"upper": 0.5, "lower": 0.56, "r_top": 0.1, "r_knee": 0.05, "r_foot": 0.04,
		"top": body, "low": legs, "foot_color": hoof, "foot": &"hoof", "foot_h": 0.06, "bend": 1.0,
		"thigh": Vector3(0.12, 0.3, 0.16)}
	b.leg_pair(true, -0.5, 0.15, 1.08, front)
	var hind := front.duplicate()
	hind["upper"] = 0.52
	hind["bend"] = -1.0
	hind["thigh"] = Vector3(0.14, 0.34, 0.2)
	b.leg_pair(false, 0.5, 0.15, 1.1, hind)
	b.neck(Vector3(0.0, 1.25, -0.68), Vector3(0.0, 1.6, -0.92), 0.18, 0.12, neck, neck)
	b.kit(&"neck").limb(Vector3(0.0, 1.17, -0.72), Vector3(0.0, 1.5, -0.94), 0.17, 0.1, mane, mane)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 1.64, -1.0), Vector3(0.095, 0.1, 0.13), neck.lightened(0.1), neck, 2)
	h.limb(Vector3(0.0, 1.6, -1.07), Vector3(0.0, 1.48, -1.31), 0.075, 0.055, neck.lightened(0.15), neck)
	h.ellipsoid(Vector3(0.0, 1.47, -1.33), Vector3(0.05, 0.045, 0.04), hoof, hoof, 1)
	for side: float in [-1.0, 1.0]:
		h.ellipsoid(Vector3(0.08 * side, 1.67, -1.07), Vector3(0.018, 0.018, 0.014), hoof, hoof, 0)
	b.jaw(Vector3(0.0, 1.55, -1.05), Vector3(0.0, 1.45, -1.27), 0.045, 0.035, neck)
	b.ears(Vector3(0.075, 1.72, -0.98), Vector3(0.09, 0.04, 0.02), neck.lightened(0.1), neck, &"leaf", 0.55)
	b.tail(PackedVector3Array([Vector3(0.0, 1.22, 0.79), Vector3(0.0, 1.13, 0.84)]),
		PackedFloat32Array([0.04, 0.03]), [rump, rump])
	if bull:
		for side: float in [-1.0, 1.0]:
			_elk_antler(h, side)


## A bull elk's antler: a beam sweeping up and back with tines pointing forward.
static func _elk_antler(h: AnimalMeshKit, s: float) -> void:
	var base := Color("cdb791")
	var tip := Color("f0e8d6")
	var beam := PackedVector3Array([
		Vector3(0.06 * s, 1.72, -1.0), Vector3(0.17 * s, 1.95, -0.95), Vector3(0.3 * s, 2.2, -0.82),
		Vector3(0.38 * s, 2.45, -0.62), Vector3(0.37 * s, 2.62, -0.4), Vector3(0.3 * s, 2.74, -0.2),
	])
	h.tube(beam, PackedFloat32Array([0.048, 0.044, 0.038, 0.032, 0.025, 0.012]),
		[base, base, base, base.lerp(tip, 0.4), base.lerp(tip, 0.7), tip], 6)
	var tines: Array[Vector3] = [
		Vector3(0.2 * s, 1.98, -1.25), Vector3(0.3 * s, 2.08, -1.18), Vector3(0.44 * s, 2.45, -1.0),
		Vector3(0.5 * s, 2.72, -0.8), Vector3(0.45 * s, 2.86, -0.52),
	]
	for i in tines.size():
		h.cone(beam[i], tines[i], 0.03 - i * 0.003, base, tip, 5)


static func moose(b: AnimalRigBuilder, bull: bool = true) -> void:
	var body := Color("30261e")
	var top := Color("40322a")
	var belly := Color("221a15")
	var legs := Color("a0907a")
	var leg_top := Color("3a2d23")
	var muzzle := Color("4f3e30")
	var antler := Color("c2ad86")
	var antler_tip := Color("e6dbc2")
	b.params.merge({"leg_len": 1.42, "trots": true, "length": 2.8, "height": 2.35, "width": 0.75,
		"nod": 0.7, "graze_neck": -0.65, "graze_head": -0.45, "lie_drop": 0.9,
		"head_pos": Vector3(0.0, 1.84, -1.1)}, true)
	b.joint(&"body", &"", Vector3(0.0, 1.5, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 1.52, 0.02), Vector3(0.32, 0.38, 0.76), top, belly, 2, Basis.IDENTITY, 0.03)
	# Humped shoulders well above a lower rump.
	k.ellipsoid(Vector3(0.0, 1.66, -0.46), Vector3(0.31, 0.44, 0.38), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 1.44, 0.52), Vector3(0.28, 0.32, 0.32), top, belly, 2)
	b.joint(&"hackles", &"body", Vector3(0.0, 1.98, -0.44))
	b.kit(&"hackles").ellipsoid(Vector3(0.0, 2.03, -0.42), Vector3(0.06, 0.09, 0.34), belly, body, 1)
	var front := {"upper": 0.68, "lower": 0.78, "r_top": 0.13, "r_knee": 0.06, "r_foot": 0.055,
		"top": leg_top, "low": legs, "foot_color": Color("2a2420"), "foot": &"hoof", "foot_h": 0.07,
		"bend": 1.0, "thigh": Vector3(0.15, 0.4, 0.2)}
	b.leg_pair(true, -0.52, 0.19, 1.42, front)
	var hind := front.duplicate()
	hind["upper"] = 0.66
	hind["lower"] = 0.74
	hind["bend"] = -1.0
	hind["thigh"] = Vector3(0.16, 0.42, 0.22)
	b.leg_pair(false, 0.52, 0.18, 1.36, hind)
	b.neck(Vector3(0.0, 1.76, -0.76), Vector3(0.0, 1.8, -1.0), 0.23, 0.18, top, body)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 1.86, -1.08), Vector3(0.13, 0.15, 0.16), top, body, 2)
	# The long, overhanging muzzle and its bulb.
	h.limb(Vector3(0.0, 1.8, -1.16), Vector3(0.0, 1.62, -1.52), 0.12, 0.105, muzzle, muzzle)
	h.ellipsoid(Vector3(0.0, 1.585, -1.56), Vector3(0.12, 0.11, 0.1), muzzle, muzzle.darkened(0.2), 1)
	for side: float in [-1.0, 1.0]:
		h.ellipsoid(Vector3(0.1 * side, 1.9, -1.2), Vector3(0.02, 0.02, 0.016), Color("120e0c"), Color("120e0c"), 0)
	# The bell: a flap of skin and hair hanging from the throat.
	h.tube(PackedVector3Array([Vector3(0.0, 1.66, -1.12), Vector3(0.0, 1.48, -1.12), Vector3(0.0, 1.3, -1.07)]),
		PackedFloat32Array([0.07, 0.05, 0.03]), [body, body, belly], 6, 0.5)
	b.jaw(Vector3(0.0, 1.6, -1.2), Vector3(0.0, 1.54, -1.46), 0.07, 0.06, muzzle.darkened(0.1))
	b.ears(Vector3(0.12, 1.97, -1.04), Vector3(0.12, 0.05, 0.02), top, belly, &"leaf", 0.35)
	b.tail(PackedVector3Array([Vector3(0.0, 1.6, 0.8), Vector3(0.0, 1.5, 0.86)]),
		PackedFloat32Array([0.05, 0.03]), [body, body])
	if bull:
		for side: float in [-1.0, 1.0]:
			_moose_antler(h, side, antler, antler_tip)


## A broad, flat palm reaching out to the side with a fringe of short points.
static func _moose_antler(h: AnimalMeshKit, s: float, base: Color, tip: Color) -> void:
	h.limb(Vector3(0.1 * s, 1.97, -1.08), Vector3(0.36 * s, 2.03, -1.06), 0.055, 0.045, base, base)
	var turn := Basis(Vector3(0.0, 0.0, 1.0), 0.5 * s) * Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, -0.12 * s)
	var center := Vector3(0.6 * s, 2.2, -1.04)
	h.ellipsoid(center, Vector3(0.3, 0.045, 0.23), base.lightened(0.05), base.darkened(0.1), 2, turn)
	for i in 7:
		var a := deg_to_rad(lerpf(-75.0, 85.0, i / 6.0))
		var rim := center + turn * Vector3(cos(a) * 0.29 * s, 0.0, -sin(a) * 0.22)
		var out := (turn * Vector3(cos(a) * s, 0.25, -sin(a) * 0.8)).normalized()
		h.cone(rim, rim + out * (0.13 + 0.03 * sin(i * 2.1)), 0.035, base, tip, 5, 0.5)
	h.cone(Vector3(0.32 * s, 2.03, -1.1), Vector3(0.42 * s, 2.08, -1.36), 0.04, base, tip, 5, 0.6)


static func mule_deer(b: AnimalRigBuilder) -> void:
	var body := Color("8b7a64")
	var top := Color("9a8970")
	var belly := Color("d9cdb8")
	var face := Color("b5a68c")
	var forehead := Color("4a3d30")
	var rump := Color("efe9de")
	var black := Color("171513")
	b.params.merge({"leg_len": 0.76, "trots": true, "length": 1.6, "height": 1.3, "width": 0.4,
		"nod": 1.0, "graze_neck": -1.15, "graze_head": -0.5, "flee_tail": 0.9, "lie_drop": 0.45,
		"head_pos": Vector3(0.0, 1.14, -0.66)}, true)
	b.joint(&"body", &"", Vector3(0.0, 0.8, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 0.81, 0.0), Vector3(0.17, 0.2, 0.48), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 0.79, -0.3), Vector3(0.16, 0.22, 0.21), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 0.83, 0.33), Vector3(0.16, 0.19, 0.2), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 0.84, 0.47), Vector3(0.13, 0.16, 0.08), rump, rump.darkened(0.1), 1)
	var front := {"upper": 0.37, "lower": 0.41, "r_top": 0.065, "r_knee": 0.03, "r_foot": 0.026,
		"top": body, "low": body.lightened(0.1), "foot_color": black, "foot": &"hoof", "foot_h": 0.04,
		"bend": 1.0, "thigh": Vector3(0.07, 0.18, 0.1)}
	b.leg_pair(true, -0.33, 0.1, 0.76, front)
	var hind := front.duplicate()
	hind["upper"] = 0.38
	hind["lower"] = 0.42
	hind["bend"] = -1.0
	hind["thigh"] = Vector3(0.08, 0.22, 0.12)
	b.leg_pair(false, 0.33, 0.1, 0.78, hind)
	b.neck(Vector3(0.0, 0.88, -0.44), Vector3(0.0, 1.1, -0.6), 0.1, 0.075, top, body)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 1.14, -0.66), Vector3(0.07, 0.075, 0.09), face, body, 2)
	h.ellipsoid(Vector3(0.0, 1.18, -0.7), Vector3(0.05, 0.03, 0.06), forehead, forehead, 1)
	h.limb(Vector3(0.0, 1.12, -0.72), Vector3(0.0, 1.05, -0.86), 0.05, 0.035, face, face)
	h.ellipsoid(Vector3(0.0, 1.05, -0.87), Vector3(0.025, 0.022, 0.02), black, black, 0)
	b.jaw(Vector3(0.0, 1.06, -0.7), Vector3(0.0, 1.02, -0.83), 0.03, 0.022, face)
	# The big mule ears.
	b.ears(Vector3(0.06, 1.2, -0.64), Vector3(0.1, 0.055, 0.02), body, belly, &"leaf", 0.5)
	b.tail(PackedVector3Array([Vector3(0.0, 0.9, 0.5), Vector3(0.0, 0.82, 0.56), Vector3(0.0, 0.74, 0.58)]),
		PackedFloat32Array([0.035, 0.035, 0.025]), [rump, rump, black])


static func mountain_goat(b: AnimalRigBuilder) -> void:
	var white := Color("ece7da")
	var shade := Color("c6bfac")
	var black := Color("1b1918")
	b.params.merge({"leg_len": 0.64, "trots": true, "length": 1.5, "height": 1.15, "width": 0.46,
		"nod": 0.6, "graze_neck": -0.95, "graze_head": -0.4, "lie_drop": 0.4,
		"head_pos": Vector3(0.0, 0.98, -0.62)}, true)
	b.joint(&"body", &"", Vector3(0.0, 0.7, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 0.72, 0.0), Vector3(0.21, 0.25, 0.46), white, shade, 2, Basis.IDENTITY, 0.06)
	k.ellipsoid(Vector3(0.0, 0.88, -0.26), Vector3(0.19, 0.17, 0.25), white, shade, 2, Basis.IDENTITY, 0.05)
	k.ellipsoid(Vector3(0.0, 0.67, -0.28), Vector3(0.21, 0.28, 0.24), white, shade, 2)
	k.ellipsoid(Vector3(0.0, 0.72, 0.3), Vector3(0.2, 0.23, 0.21), white, shade, 2)
	# The shaggy skirt along the belly.
	k.ellipsoid(Vector3(0.0, 0.5, -0.05), Vector3(0.17, 0.09, 0.38), shade, shade.darkened(0.15), 1, Basis.IDENTITY, 0.1)
	var front := {"upper": 0.33, "lower": 0.31, "r_top": 0.09, "r_knee": 0.05, "r_foot": 0.04,
		"top": white, "low": shade, "foot_color": black, "foot": &"hoof", "foot_h": 0.04, "bend": 1.0,
		"thigh": Vector3(0.11, 0.22, 0.13)}
	b.leg_pair(true, -0.3, 0.12, 0.64, front)
	var hind := front.duplicate()
	hind["upper"] = 0.34
	hind["lower"] = 0.32
	hind["bend"] = -1.0
	hind["thigh"] = Vector3(0.11, 0.24, 0.14)
	b.leg_pair(false, 0.3, 0.12, 0.66, hind)
	b.neck(Vector3(0.0, 0.82, -0.44), Vector3(0.0, 0.94, -0.56), 0.13, 0.1, white, white)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 0.98, -0.62), Vector3(0.07, 0.08, 0.1), white, shade, 2)
	h.limb(Vector3(0.0, 0.95, -0.68), Vector3(0.0, 0.88, -0.82), 0.05, 0.035, white, white)
	h.ellipsoid(Vector3(0.0, 0.875, -0.83), Vector3(0.028, 0.025, 0.02), black, black, 0)
	h.cone(Vector3(0.0, 0.89, -0.7), Vector3(0.0, 0.7, -0.68), 0.045, white, shade, 6)
	for side: float in [-1.0, 1.0]:
		h.ellipsoid(Vector3(0.055 * side, 1.0, -0.7), Vector3(0.015, 0.015, 0.012), black, black, 0)
		h.tube(PackedVector3Array([Vector3(0.035 * side, 1.04, -0.63), Vector3(0.045 * side, 1.15, -0.6),
			Vector3(0.05 * side, 1.21, -0.52)]), PackedFloat32Array([0.022, 0.014, 0.004]), [black, black, black], 5)
	b.jaw(Vector3(0.0, 0.91, -0.66), Vector3(0.0, 0.87, -0.79), 0.03, 0.02, white)
	b.ears(Vector3(0.055, 1.02, -0.58), Vector3(0.05, 0.025, 0.012), white, shade, &"leaf", 0.1)
	b.tail(PackedVector3Array([Vector3(0.0, 0.8, 0.5), Vector3(0.0, 0.76, 0.53)]),
		PackedFloat32Array([0.035, 0.02]), [white, white])
