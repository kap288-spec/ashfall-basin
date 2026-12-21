class_name BakedAnimalLibrary
extends RefCounted
## The baked animal models in art/models/animals/ (made by
## scripts/tools/animal_bake from the procedural-animals library): each
## <model>.glb (skinned mesh, skeleton, clips) with its <model>.json (clip
## list and loop speeds, bone names, size, pose map). Loads them once and
## shares them, with one coat and one eye material per model, between all
## animals of that model. The materials follow the art_style setting.

const FOLDER := "res://art/models/animals/"
const COAT_SHADER := "res://art/shaders/animals/animal_coat.gdshader"
const EYE_SHADER := "res://art/shaders/animals/animal_eye.gdshader"
const SHELL_SHADER := "res://art/shaders/animals/animal_fur_shell.gdshader"
## Fur layers drawn in the realistic style, and how far from the camera.
const SHELL_LAYERS := 5
const SHELL_RANGE := 8.0
## Group of the fur layer meshes, shown only in the realistic style.
const SHELL_GROUP := &"animal_fur_shells"
## Settings.ArtStyle.REALISTIC.
const REALISTIC := 0

static var _info: Dictionary = {}
static var _scenes: Dictionary = {}
static var _materials: Dictionary = {}
static var _shells: Dictionary = {}
static var _shell_meshes: Dictionary = {}
static var _watching := false


## True if `model` has a baked .glb and its sidecar.
static func has(model: String) -> bool:
	return ResourceLoader.exists(FOLDER + model + ".glb") and FileAccess.file_exists(FOLDER + model + ".json")


## The model's sidecar (see scripts/tools/animal_bake/README.md); empty if
## there is none.
static func info(model: String) -> Dictionary:
	if not _info.has(model):
		var parsed: Variant = null
		var text := FileAccess.get_file_as_string(FOLDER + model + ".json")
		if text != "":
			parsed = JSON.parse_string(text)
		_info[model] = parsed if parsed is Dictionary else {}
	return _info[model]


static func scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		_scenes[model] = load(FOLDER + model + ".glb") as PackedScene
	return _scenes[model]


## The coat material (surface 0) and eye material (surface 1) of `model`.
static func materials(model: String) -> Array[ShaderMaterial]:
	if not _materials.has(model):
		var render: Dictionary = info(model).get("render", {})
		var coat := ShaderMaterial.new()
		coat.resource_name = model + "_coat"
		coat.shader = load(COAT_SHADER)
		var mark: Array = render.get("mark_color", [0.016, 0.0105, 0.0075])
		coat.set_shader_parameter(&"mark_color", Vector3(mark[0], mark[1], mark[2]))
		coat.set_shader_parameter(&"nose_tint", float(render.get("nose_tint", 0.0)))
		var eye := ShaderMaterial.new()
		eye.resource_name = model + "_eye"
		eye.shader = load(EYE_SHADER)
		var list: Array[ShaderMaterial] = [coat, eye]
		_materials[model] = list
		_watch_style()
		_apply_style(list, _realistic())
	return _materials[model]


## Copies of `model`'s coat and eye materials for a look of its own (a farm
## goat's coat on the mountain goat's body): made once per `key`, handed to
## `setup` to change, and kept in step with the art style like the rest.
static func variant_materials(model: String, key: String, setup: Callable) -> Array[ShaderMaterial]:
	var id := model + "/" + key
	if not _materials.has(id):
		var list: Array[ShaderMaterial] = []
		for m in materials(model):
			var copy := m.duplicate() as ShaderMaterial
			copy.resource_name = m.resource_name + "_" + key
			list.append(copy)
		setup.call(list)
		_materials[id] = list
		_apply_style(list, _realistic())
	return _materials[id]


## The Settings autoload, looked up at run time (this script also runs in
## tools and tests that load before the autoloads).
static func _settings() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"Settings") if tree else null


## The first of the chained fur layer materials of `model` (each layer's
## next_pass is the next one up).
static func shell_material(model: String) -> ShaderMaterial:
	if not _shells.has(model):
		var render: Dictionary = info(model).get("render", {})
		var mark: Array = render.get("mark_color", [0.016, 0.0105, 0.0075])
		var shader: Shader = load(SHELL_SHADER)
		var first: ShaderMaterial = null
		var prev: ShaderMaterial = null
		for i in SHELL_LAYERS:
			var m := ShaderMaterial.new()
			m.resource_name = "%s_fur_%d" % [model, i]
			m.shader = shader
			m.set_shader_parameter(&"shell_h", float(i + 1) / SHELL_LAYERS)
			m.set_shader_parameter(&"mark_color", Vector3(mark[0], mark[1], mark[2]))
			m.set_shader_parameter(&"fade_far", SHELL_RANGE)
			m.set_shader_parameter(&"fade_near", SHELL_RANGE - 2.5)
			if prev:
				prev.next_pass = m
			else:
				first = m
			prev = m
		_shells[model] = first
	return _shells[model]


## The coat surface of `source` alone (no eyes), for the fur layers.
static func shell_mesh(model: String, source: ArrayMesh) -> ArrayMesh:
	if not _shell_meshes.has(model):
		var keep := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		for i in 4:
			keep |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + i * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
		var shell := ArrayMesh.new()
		shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(0), [], {},
			source.surface_get_format(0) & keep)
		_shell_meshes[model] = shell
	return _shell_meshes[model]


static func realistic() -> bool:
	return _realistic()


static func _realistic() -> bool:
	var settings := _settings()
	return settings != null and int(settings.call(&"get_value", &"art_style")) == REALISTIC


static func _apply_style(list: Array[ShaderMaterial], realistic: bool) -> void:
	for m in list:
		m.set_shader_parameter(&"realistic", realistic)


static func _watch_style() -> void:
	var settings := _settings()
	if _watching or settings == null:
		return
	_watching = true
	settings.connect(&"changed", func(key: StringName, value: Variant) -> void:
		if key == &"art_style":
			var on := int(value) == REALISTIC
			for model: String in _materials:
				_apply_style(_materials[model], on)
			var tree := Engine.get_main_loop() as SceneTree
			if tree:
				tree.call_group(SHELL_GROUP, &"set_visible", on))
