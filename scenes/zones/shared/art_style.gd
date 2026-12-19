class_name ArtStyle
extends Node
## Applies the terrain and model half of the StylePreset picked by the
## "art_style" setting (DayNight applies the sky, light and fog half): swaps
## Terrain3D's shader for the preset's terrain shader and palette, and each
## instanced model for the preset's model with the same name.

var terrain: Terrain3D
## Mesh assets as the zone loaded them, by id.
var _original_assets: Dictionary[int, Terrain3DMeshAsset] = {}
## Water material each water surface had when the zone loaded.
var _original_water: Dictionary[GeometryInstance3D, Material] = {}
## Mesh assets made for each preset, kept for the zone's lifetime: freeing the
## meshes of a swapped-out asset while Terrain3D still draws them logs errors
## every frame.
var _assets_by_preset: Dictionary[StylePreset, Dictionary] = {}
var _style := -1


func _ready() -> void:
	terrain = get_tree().get_first_node_in_group(&"terrain") as Terrain3D
	if terrain == null:
		push_warning("ArtStyle: no Terrain3D in group 'terrain'")
		return
	for id in terrain.assets.get_mesh_count():
		_original_assets[id] = terrain.assets.get_mesh_asset(id)
	for node in get_tree().get_nodes_in_group(&"water"):
		var surface := node as GeometryInstance3D
		if surface:
			_original_water[surface] = surface.material_override
	Settings.changed.connect(func(key: StringName, value: Variant) -> void:
		if key == &"art_style":
			apply(value))
	apply(Settings.get_value(&"art_style"))


func apply(style: int) -> void:
	if style == _style:
		return
	_style = style
	var preset := StylePreset.for_style(style)
	_apply_terrain(preset)
	_apply_models(preset)
	for water in _original_water:
		water.material_override = preset.water_material if preset.water_material else _original_water[water]


func _apply_terrain(preset: StylePreset) -> void:
	terrain.cast_shadows = (RenderingServer.SHADOW_CASTING_SETTING_ON if preset.terrain_casts_shadows
		else RenderingServer.SHADOW_CASTING_SETTING_OFF)
	var material := terrain.material
	if preset.terrain_shader == null:
		material.shader_override_enabled = false
		return
	material.shader_override = preset.terrain_shader
	material.shader_override_enabled = true
	material.set_shader_param(&"palette", palette_texture(preset))
	material.set_shader_param(&"palette_size", float(preset.terrain_colors.size()))
	material.set_shader_param(&"patch_noise", preset.patch_noise)


## Two rows of terrain colors, one column per texture id: main, then second tone.
static func palette_texture(preset: StylePreset) -> ImageTexture:
	var count := preset.terrain_colors.size()
	var image := Image.create(maxi(count, 1), 2, false, Image.FORMAT_RGBA8)
	for i in count:
		image.set_pixel(i, 0, preset.terrain_colors[i])
		var second := preset.terrain_colors[i]
		if i < preset.terrain_second_colors.size():
			second = preset.terrain_second_colors[i]
		image.set_pixel(i, 1, second)
	return ImageTexture.create_from_image(image)


func _apply_models(preset: StylePreset) -> void:
	if not _assets_by_preset.has(preset):
		_assets_by_preset[preset] = _assets_for(preset)
	var assets: Dictionary = _assets_by_preset[preset]
	var changed := false
	for id in assets:
		var asset: Terrain3DMeshAsset = assets[id]
		if terrain.assets.get_mesh_asset(id) != asset:
			terrain.assets.set_mesh_asset(id, asset)
			changed = true
	if changed:
		terrain.instancer.update_mmis(true)


## The mesh asset to use for each id under `preset`: a copy of the original
## using the preset's model of the same name, or the original if it has none.
func _assets_for(preset: StylePreset) -> Dictionary:
	var result := {}
	for id in _original_assets:
		var original := _original_assets[id]
		result[id] = original
		if preset.model_dir == "":
			continue
		var path := preset.model_dir.path_join(original.name + ".tscn")
		var current := original.scene_file.resource_path if original.scene_file else ""
		if path != current and ResourceLoader.exists(path):
			var copy := original.duplicate() as Terrain3DMeshAsset
			copy.scene_file = load(path)
			result[id] = copy
	return result
