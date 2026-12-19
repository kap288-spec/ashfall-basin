class_name AnimalRecipesPredators
extends RefCounted
## Model recipes for the bears, the cougar, the wolves and the wolverine.
## Sizes in meters, model space (see AnimalRigBuilder). The silhouettes are
## what matter at 30 m: the grizzly's shoulder hump, dished face and low
## head; the black bear's straight face, tall ears and high rump; the
## cougar's long low body and long thick tail; the wolf's long legs and
## narrow deep chest.


static func grizzly(b: AnimalRigBuilder) -> void:
	var fur := Color("5f4129")
	var fur_top := Color("7e6142")
	var silver := Color("9c8562")
	var belly := Color("4a3220")
	var dark := Color("372617")
	var muzzle := Color("98785a")
	var nose := Color("1b1512")
	b.params.merge({"leg_len": 0.8, "trots": false, "rear_pitch": 1.22, "length": 2.4, "height": 1.38,
		"width": 0.9, "nod": 0.25, "lie_drop": 0.5, "head_pos": Vector3(0.0, 0.94, -1.2)}, true)
	b.joint(&"body", &"", Vector3(0.0, 0.86, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 0.88, 0.02), Vector3(0.42, 0.36, 0.78), fur_top, belly, 2, Basis.IDENTITY, 0.03)
	k.ellipsoid(Vector3(0.0, 0.85, -0.42), Vector3(0.41, 0.42, 0.42), fur_top, belly, 2)
	k.ellipsoid(Vector3(0.0, 0.9, 0.48), Vector3(0.4, 0.37, 0.4), fur_top, belly, 2)
	# The shoulder hump, silver-tipped: the grizzly's mark at any distance.
	k.ellipsoid(Vector3(0.0, 1.12, -0.4), Vector3(0.33, 0.26, 0.42), silver, fur, 2, Basis.IDENTITY, 0.04)
	k.ellipsoid(Vector3(0.0, 1.04, 0.08), Vector3(0.32, 0.17, 0.52), fur_top.lerp(silver, 0.5), fur, 1)
	var front := {"upper": 0.43, "lower": 0.38, "r_top": 0.17, "r_knee": 0.13, "r_foot": 0.11,
		"top": fur, "low": dark, "foot_color": dark, "foot": &"paw", "foot_h": 0.07, "bend": 1.0,
		"thigh": Vector3(0.18, 0.3, 0.22)}
	b.leg_pair(true, -0.58, 0.24, 0.84, front)
	var hind := front.duplicate()
	hind["thigh"] = Vector3(0.2, 0.32, 0.26)
	b.leg_pair(false, 0.55, 0.24, 0.84, hind)
	b.neck(Vector3(0.0, 0.96, -0.72), Vector3(0.0, 0.9, -1.02), 0.28, 0.22, fur_top, fur)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 0.94, -1.12), Vector3(0.2, 0.18, 0.2), fur_top, fur, 2)
	h.ellipsoid(Vector3(0.0, 0.88, -1.06), Vector3(0.26, 0.19, 0.15), fur, fur.darkened(0.2), 1)
	# Raised forehead over a lower, slightly upturned muzzle: the dished face.
	h.ellipsoid(Vector3(0.0, 1.03, -1.17), Vector3(0.14, 0.09, 0.13), fur_top, fur, 1)
	h.limb(Vector3(0.0, 0.9, -1.24), Vector3(0.0, 0.885, -1.45), 0.1, 0.075, muzzle, muzzle.lightened(0.05))
	h.ellipsoid(Vector3(0.0, 0.9, -1.47), Vector3(0.055, 0.045, 0.04), nose, nose, 1)
	for side: float in [-1.0, 1.0]:
		h.ellipsoid(Vector3(0.085 * side, 0.975, -1.27), Vector3(0.022, 0.022, 0.015), nose, nose, 0)
	b.jaw(Vector3(0.0, 0.84, -1.18), Vector3(0.0, 0.835, -1.42), 0.07, 0.05, muzzle.darkened(0.15))
	b.ears(Vector3(0.14, 1.05, -1.1), Vector3(0.06, 0.06, 0.035), fur, dark, &"round")
	b.tail(PackedVector3Array([Vector3(0.0, 0.98, 0.84), Vector3(0.0, 0.93, 0.92)]),
		PackedFloat32Array([0.06, 0.04]), [fur, fur])


static func black_bear(b: AnimalRigBuilder) -> void:
	var fur := Color("1f1c1a")
	var fur_top := Color("2f2a27")
	var belly := Color("151312")
	var muzzle := Color("9d7d5b")
	var nose := Color("121010")
	b.params.merge({"leg_len": 0.56, "trots": false, "rear_pitch": 1.15, "length": 1.75, "height": 0.98,
		"width": 0.62, "nod": 0.25, "lie_drop": 0.34, "head_pos": Vector3(0.0, 0.76, -0.86)}, true)
	b.joint(&"body", &"", Vector3(0.0, 0.62, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 0.63, 0.02), Vector3(0.3, 0.28, 0.56), fur_top, belly, 2, Basis.IDENTITY, 0.03)
	k.ellipsoid(Vector3(0.0, 0.6, -0.3), Vector3(0.28, 0.3, 0.3), fur_top, belly, 2)
	# No hump; the rump stands higher than the shoulders.
	k.ellipsoid(Vector3(0.0, 0.69, 0.36), Vector3(0.3, 0.3, 0.31), fur_top, belly, 2)
	var front := {"upper": 0.3, "lower": 0.27, "r_top": 0.12, "r_knee": 0.09, "r_foot": 0.08,
		"top": fur, "low": fur, "foot_color": belly, "foot": &"paw", "foot_h": 0.05, "bend": 1.0,
		"thigh": Vector3(0.12, 0.2, 0.15)}
	b.leg_pair(true, -0.42, 0.17, 0.6, front)
	var hind := front.duplicate()
	hind["upper"] = 0.31
	hind["thigh"] = Vector3(0.14, 0.22, 0.17)
	b.leg_pair(false, 0.4, 0.17, 0.62, hind)
	b.neck(Vector3(0.0, 0.66, -0.52), Vector3(0.0, 0.69, -0.74), 0.19, 0.15, fur_top, fur)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 0.75, -0.82), Vector3(0.15, 0.14, 0.15), fur_top, fur, 2)
	h.ellipsoid(Vector3(0.0, 0.7, -0.78), Vector3(0.18, 0.14, 0.1), fur, belly, 1)
	# A straight profile: the forehead runs down into a long tan muzzle.
	h.ellipsoid(Vector3(0.0, 0.76, -0.92), Vector3(0.1, 0.09, 0.1), fur_top, fur, 1)
	h.limb(Vector3(0.0, 0.73, -0.93), Vector3(0.0, 0.655, -1.1), 0.085, 0.055, muzzle, muzzle)
	h.ellipsoid(Vector3(0.0, 0.66, -1.11), Vector3(0.04, 0.035, 0.03), nose, nose, 1)
	for side: float in [-1.0, 1.0]:
		h.ellipsoid(Vector3(0.07 * side, 0.79, -0.93), Vector3(0.016, 0.016, 0.012), Color("4a3524"), nose, 0)
	b.jaw(Vector3(0.0, 0.67, -0.9), Vector3(0.0, 0.625, -1.05), 0.055, 0.04, muzzle.darkened(0.25))
	# Tall ears that stand clear of the head.
	b.ears(Vector3(0.1, 0.85, -0.79), Vector3(0.06, 0.075, 0.03), fur_top, belly, &"round")
	b.tail(PackedVector3Array([Vector3(0.0, 0.76, 0.66), Vector3(0.0, 0.72, 0.72)]),
		PackedFloat32Array([0.045, 0.03]), [fur, fur])


static func cougar(b: AnimalRigBuilder) -> void:
	var tawny := Color("b98d5c")
	var top := Color("a3774a")
	var belly := Color("e4d4b8")
	var white := Color("eee6d6")
	var dark := Color("2a2019")
	var nose := Color("8a5a4a")
	b.params.merge({"leg_len": 0.52, "trots": false, "rear_pitch": 0.9, "length": 2.3, "height": 0.78,
		"width": 0.4, "nod": 0.2, "lie_drop": 0.36, "head_pos": Vector3(0.0, 0.72, -0.78)}, true)
	b.joint(&"body", &"", Vector3(0.0, 0.56, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 0.56, 0.02), Vector3(0.17, 0.18, 0.56), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 0.55, -0.3), Vector3(0.17, 0.2, 0.24), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 0.59, 0.38), Vector3(0.18, 0.2, 0.23), top, belly, 2)
	var front := {"upper": 0.29, "lower": 0.24, "r_top": 0.08, "r_knee": 0.055, "r_foot": 0.055,
		"top": tawny, "low": tawny.lightened(0.1), "foot_color": tawny.lightened(0.2), "foot": &"paw",
		"foot_h": 0.04, "bend": 1.0, "thigh": Vector3(0.085, 0.16, 0.12)}
	b.leg_pair(true, -0.36, 0.12, 0.52, front)
	var hind := front.duplicate()
	hind["upper"] = 0.31
	hind["lower"] = 0.27
	hind["bend"] = -1.0
	hind["thigh"] = Vector3(0.1, 0.2, 0.15)
	b.leg_pair(false, 0.38, 0.12, 0.56, hind)
	b.neck(Vector3(0.0, 0.6, -0.48), Vector3(0.0, 0.67, -0.65), 0.12, 0.09, top, tawny)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 0.71, -0.74), Vector3(0.1, 0.095, 0.105), top, tawny, 2)
	h.limb(Vector3(0.0, 0.68, -0.8), Vector3(0.0, 0.67, -0.885), 0.065, 0.05, white, white)
	h.ellipsoid(Vector3(0.0, 0.685, -0.892), Vector3(0.022, 0.018, 0.014), nose, nose, 0)
	for side: float in [-1.0, 1.0]:
		h.ellipsoid(Vector3(0.05 * side, 0.73, -0.83), Vector3(0.018, 0.012, 0.01), Color("c9b25e"), dark, 0)
		h.ellipsoid(Vector3(0.045 * side, 0.69, -0.86), Vector3(0.02, 0.018, 0.012), dark, dark, 0)
	b.jaw(Vector3(0.0, 0.645, -0.78), Vector3(0.0, 0.64, -0.87), 0.045, 0.035, white)
	b.ears(Vector3(0.065, 0.79, -0.72), Vector3(0.035, 0.055, 0.0), dark, tawny, &"pointed", 0.25)
	# The long, thick tail: it hangs low and curls up at the dark tip.
	b.tail(PackedVector3Array([Vector3(0.0, 0.62, 0.58), Vector3(0.0, 0.45, 0.8), Vector3(0.0, 0.24, 1.0),
		Vector3(0.0, 0.15, 1.18), Vector3(0.0, 0.2, 1.36)]),
		PackedFloat32Array([0.07, 0.066, 0.064, 0.062, 0.056]),
		[tawny, tawny, tawny, tawny.darkened(0.2), dark], 2)


## Grey, black or pale coats; the pack mixes them.
static func wolf(b: AnimalRigBuilder, coat: StringName) -> void:
	var top := Color("5c564e")
	var side := Color("8c8477")
	var belly := Color("cfc6b4")
	var muzzle := Color("d8cfbe")
	var dark := Color("2a2725")
	match coat:
		&"black":
			top = Color("1e1c1b")
			side = Color("2c2927")
			belly = Color("3d3936")
			muzzle = Color("4a4541")
		&"pale":
			top = Color("a39985")
			side = Color("c2b8a4")
			belly = Color("e2dccd")
			muzzle = Color("ebe5d8")
	b.params.merge({"leg_len": 0.58, "trots": true, "length": 1.6, "height": 0.9, "width": 0.34,
		"nod": 0.3, "lie_drop": 0.42, "head_pos": Vector3(0.0, 0.75, -0.6)}, true)
	b.joint(&"body", &"", Vector3(0.0, 0.62, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 0.63, 0.0), Vector3(0.13, 0.16, 0.4), top, side, 2)
	k.ellipsoid(Vector3(0.0, 0.6, -0.24), Vector3(0.14, 0.2, 0.2), top, belly, 2)
	k.ellipsoid(Vector3(0.0, 0.63, 0.27), Vector3(0.13, 0.15, 0.17), top, side, 2)
	k.ellipsoid(Vector3(0.0, 0.7, -0.36), Vector3(0.13, 0.15, 0.12), top, side, 1)
	var front := {"upper": 0.31, "lower": 0.29, "r_top": 0.055, "r_knee": 0.038, "r_foot": 0.035,
		"top": side.darkened(0.08), "low": side.lerp(belly, 0.6), "foot_color": belly.darkened(0.1), "foot": &"paw", "foot_h": 0.035,
		"bend": 1.0, "thigh": Vector3(0.06, 0.13, 0.09)}
	b.leg_pair(true, -0.27, 0.085, 0.58, front)
	var hind := front.duplicate()
	hind["upper"] = 0.32
	hind["lower"] = 0.31
	hind["bend"] = -1.0
	hind["thigh"] = Vector3(0.075, 0.16, 0.11)
	b.leg_pair(false, 0.27, 0.085, 0.6, hind)
	b.neck(Vector3(0.0, 0.67, -0.36), Vector3(0.0, 0.72, -0.52), 0.11, 0.085, top, side)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 0.745, -0.58), Vector3(0.085, 0.085, 0.095), top, side, 2)
	h.ellipsoid(Vector3(0.0, 0.725, -0.54), Vector3(0.1, 0.08, 0.06), side, belly, 1)
	h.limb(Vector3(0.0, 0.73, -0.64), Vector3(0.0, 0.705, -0.81), 0.05, 0.028, muzzle, muzzle)
	h.ellipsoid(Vector3(0.0, 0.71, -0.82), Vector3(0.02, 0.018, 0.016), dark, dark, 0)
	for s: float in [-1.0, 1.0]:
		h.ellipsoid(Vector3(0.045 * s, 0.765, -0.65), Vector3(0.015, 0.01, 0.01), Color("c8a24a"), dark, 0)
	b.jaw(Vector3(0.0, 0.695, -0.62), Vector3(0.0, 0.685, -0.78), 0.032, 0.022, muzzle.darkened(0.1))
	b.ears(Vector3(0.05, 0.805, -0.56), Vector3(0.03, 0.085, 0.01), top, dark, &"pointed", 0.15)
	b.tail(PackedVector3Array([Vector3(0.0, 0.66, 0.42), Vector3(0.0, 0.52, 0.55), Vector3(0.0, 0.38, 0.65),
		Vector3(0.0, 0.3, 0.72)]), PackedFloat32Array([0.045, 0.068, 0.06, 0.03]), [top, side, side, dark])


static func wolverine(b: AnimalRigBuilder) -> void:
	var dark := Color("2a1f18")
	var band := Color("a37e52")
	var face := Color("5e4937")
	var claw := Color("1a1410")
	b.params.merge({"leg_len": 0.26, "trots": false, "length": 1.0, "height": 0.45, "width": 0.32,
		"nod": 0.4, "lie_drop": 0.16, "rear_pitch": 0.9, "head_pos": Vector3(0.0, 0.36, -0.42)}, true)
	b.joint(&"body", &"", Vector3(0.0, 0.3, 0.0))
	var k := b.kit(&"body")
	k.ellipsoid(Vector3(0.0, 0.31, 0.0), Vector3(0.15, 0.14, 0.3), dark, dark.darkened(0.2), 2, Basis.IDENTITY, 0.05)
	k.ellipsoid(Vector3(0.0, 0.34, 0.15), Vector3(0.15, 0.15, 0.19), dark, dark.darkened(0.2), 2)
	k.ellipsoid(Vector3(0.0, 0.29, -0.18), Vector3(0.14, 0.14, 0.15), dark, dark.darkened(0.2), 1)
	# The pale band along the flanks.
	k.ellipsoid(Vector3(0.0, 0.31, 0.05), Vector3(0.157, 0.055, 0.27), band, band.darkened(0.2), 1)
	var front := {"upper": 0.14, "lower": 0.12, "r_top": 0.06, "r_knee": 0.045, "r_foot": 0.045,
		"top": dark, "low": dark, "foot_color": claw, "foot": &"paw", "foot_h": 0.03, "bend": 1.0,
		"thigh": Vector3(0.06, 0.08, 0.07)}
	b.leg_pair(true, -0.2, 0.09, 0.26, front)
	var hind := front.duplicate()
	hind["upper"] = 0.15
	hind["lower"] = 0.13
	b.leg_pair(false, 0.2, 0.09, 0.28, hind)
	b.neck(Vector3(0.0, 0.32, -0.26), Vector3(0.0, 0.34, -0.36), 0.09, 0.08, dark, dark)
	var h := b.kit(&"head")
	h.ellipsoid(Vector3(0.0, 0.36, -0.42), Vector3(0.085, 0.075, 0.085), face, dark, 1)
	h.limb(Vector3(0.0, 0.345, -0.47), Vector3(0.0, 0.33, -0.54), 0.045, 0.03, dark, dark)
	h.ellipsoid(Vector3(0.0, 0.335, -0.545), Vector3(0.018, 0.015, 0.012), claw, claw, 0)
	b.jaw(Vector3(0.0, 0.32, -0.44), Vector3(0.0, 0.315, -0.52), 0.03, 0.02, dark)
	b.ears(Vector3(0.06, 0.41, -0.38), Vector3(0.03, 0.025, 0.015), face, dark, &"round")
	b.tail(PackedVector3Array([Vector3(0.0, 0.36, 0.3), Vector3(0.0, 0.3, 0.42), Vector3(0.0, 0.24, 0.52)]),
		PackedFloat32Array([0.055, 0.06, 0.035]), [dark, dark, dark])
