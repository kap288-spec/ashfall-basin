class_name FarmGoatLook
extends RefCounted
## How one of June's farm goats looks, made from the mountain goat's baked
## body (BakedAnimalBody) at run time, with no art files of its own:
##
## - its own coat: colours and markings painted by the coat shader's recolor
##   (art/shaders/animals/animal_coat_recolor.gdshaderinc), short and sleek
##   where the wild goat's is long and shaggy, and no fur layers;
## - small horns, horn buds or none: a copy of the mesh with the horns
##   shrunk toward their roots;
## - upright or long floppy ears, and a kid's bigger head (FarmGoatRig);
## - a smaller, stockier build than the wild goat's.
##
## A look is a Dictionary:
##   coat      name of the coat (its materials are shared by that name)
##   main      the coat's colour (sRGB)
##   second    the markings' colour (sRGB)
##   areas     Vector4: how much of the lower legs, head and neck, back stripe
##             and belly take the markings' colour (0..1)
##   patches   Vector3: pied patches' share of the coat, size, seed
##   horns     1 keeps the wild goat's horns, 0.15 buds, 0 none (polled)
##   horn      the horns' colour (sRGB)
##   hoof      the hooves' colour (sRGB; pale as baked if missing)
##   skin      the nose and lips' colour (sRGB; pink as baked if missing)
##   beard     the beard's size against the wild goat's (0 none)
##   ears      &"erect" or &"lop"
##   kid       true for a kid
##   size      the goat's scale against the wild goat
##   stocky    how much broader and lower than the wild goat (0..1)

const MODEL := "mountain_goat"
## Coat volume of a short dairy coat (the wild goat's long coat is 0.55).
const SHORT_COAT := 0.12
## Rest-pose height (m) above which keratin is horn rather than hoof.
const HORN_ABOVE := 0.9

static var _horn_meshes: Dictionary = {}


## Dresses `body` (built by AnimalModels for MODEL) in `look` and returns
## the rig modifier that holds its ears, head and lying down.
static func apply(body: BakedAnimalBody, look: Dictionary) -> FarmGoatRig:
	var coat := str(look.get("coat", "white"))
	var mats := BakedAnimalLibrary.variant_materials(MODEL, "farm_" + coat,
		func(list: Array[ShaderMaterial]) -> void: _set_coat(list[0], look))
	body.mesh.mesh = horn_mesh(body.mesh.mesh as ArrayMesh, float(look.get("horns", 1.0)))
	for i in mini(body.mesh.mesh.get_surface_count(), mats.size()):
		body.mesh.set_surface_override_material(i, mats[i])
	body.mesh.visibility_range_end = 260.0
	var shells := body.skeleton.get_node_or_null(^"FurShells")
	if shells:
		shells.remove_from_group(BakedAnimalLibrary.SHELL_GROUP)
		shells.free()
	var model := body.get_node_or_null(^"Model") as Node3D
	if model:
		var stocky := clampf(float(look.get("stocky", 0.0)), 0.0, 1.0)
		model.scale = Vector3(1.0 + 0.16 * stocky, 1.0 - 0.07 * stocky, 1.0 - 0.03 * stocky) * body.fit
	var rig := FarmGoatRig.new()
	rig.name = "FarmGoatRig"
	rig.lop_ears = StringName(look.get("ears", &"erect")) == &"lop"
	rig.kid = bool(look.get("kid", false))
	rig.beard = float(look.get("beard", 0.0))
	body.skeleton.add_child(rig)
	rig.setup(body.skeleton)
	return rig


## The mesh with its horns shrunk to `horns` of their size (cached per size;
## 1 gives `source` back unchanged).
static func horn_mesh(source: ArrayMesh, horns: float) -> ArrayMesh:
	var key := snappedf(clampf(horns, 0.0, 1.0), 0.05)
	if key >= 0.999:
		return source
	if _horn_meshes.has(key):
		return _horn_meshes[key]
	var keep := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	for i in 4:
		keep |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + i * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	var out := ArrayMesh.new()
	out.resource_name = "%s_horns_%d" % [MODEL, roundi(key * 100.0)]
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		if s == 0:
			_shrink_horns(arrays, key)
		out.add_surface_from_arrays(source.surface_get_primitive_type(s), arrays, [], {},
			source.surface_get_format(s) & keep)
		out.surface_set_material(s, source.surface_get_material(s))
	out.custom_aabb = source.custom_aabb
	_horn_meshes[key] = out
	return out


## Pulls each horn's vertices toward its root by `k` (0 folds them into the
## root, hidden in the hair of the poll).
static func _shrink_horns(arrays: Array, k: float) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var rest: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM2] if arrays[Mesh.ARRAY_CUSTOM2] is PackedFloat32Array else PackedFloat32Array()
	var sides: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for i in verts.size():
		if roundi(uv2[i].y) == 5 and verts[i].y > HORN_ABOVE:
			sides[0 if verts[i].x < 0.0 else 1].append(i)
	for idx: PackedInt32Array in sides:
		if idx.is_empty():
			continue
		var root := _horn_root(verts, idx)
		for i in idx:
			var v := root + (verts[i] - root) * k
			if k < 0.01:
				v += Vector3.DOWN * 0.012
			verts[i] = v
			if rest.size() >= (i + 1) * 4:
				var r := Vector3(rest[i * 4], rest[i * 4 + 1], rest[i * 4 + 2])
				r = root + (r - root) * k
				rest[i * 4] = r.x
				rest[i * 4 + 1] = r.y
				rest[i * 4 + 2] = r.z
	arrays[Mesh.ARRAY_VERTEX] = verts
	if not rest.is_empty():
		arrays[Mesh.ARRAY_CUSTOM2] = rest


## Where a horn meets the skull: the middle of its lowest tenth.
static func _horn_root(verts: PackedVector3Array, idx: PackedInt32Array) -> Vector3:
	var ys := PackedFloat32Array()
	for i in idx:
		ys.append(verts[i].y)
	ys.sort()
	var cut := ys[mini(ys.size() - 1, maxi(1, ys.size() / 10))]
	var sum := Vector3.ZERO
	var n := 0
	for i in idx:
		if verts[i].y <= cut:
			sum += verts[i]
			n += 1
	return sum / maxf(n, 1)


static func _set_coat(coat: ShaderMaterial, look: Dictionary) -> void:
	var main: Color = look.get("main", Color("e8e2d4"))
	var second: Color = look.get("second", Color("1d1a18"))
	var horn: Color = look.get("horn", Color("8a7a62"))
	coat.set_shader_parameter(&"recolor", true)
	coat.set_shader_parameter(&"coat_main", _linear(main))
	coat.set_shader_parameter(&"coat_second", _linear(second))
	coat.set_shader_parameter(&"coat_areas", look.get("areas", Vector4.ZERO))
	coat.set_shader_parameter(&"coat_patches", look.get("patches", Vector3(0.0, 5.0, 0.0)))
	coat.set_shader_parameter(&"horn_tint", _tint(horn))
	if look.has("hoof"):
		coat.set_shader_parameter(&"hoof_tint", _tint(look["hoof"]))
	if look.has("skin"):
		coat.set_shader_parameter(&"skin_tint", _tint(look["skin"]))
	coat.set_shader_parameter(&"fur_volume", SHORT_COAT)
	coat.set_shader_parameter(&"hair_detail", 0.6)


## A full tint to `c` (sRGB) as the shader takes it: linear colour and amount.
static func _tint(c: Color) -> Vector4:
	var l := _linear(c)
	return Vector4(l.x, l.y, l.z, 1.0)


static func _linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)
