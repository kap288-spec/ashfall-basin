extends GutTest
## The art style presets are data: these checks catch a table that is the
## wrong length or a model that is missing before it shows up as a wrong
## color or an invisible tree in game.

const ASSETS_PATH := "res://scenes/zones/shared/terrain_assets.tres"
const BY_SUN_HEIGHT: Array[StringName] = [
	&"sky_top", &"sky_horizon", &"sun_color", &"sun_energy", &"ambient_color", &"ambient_energy",
	&"fog_color", &"fog_density", &"cloud_lit", &"cloud_shade", &"saturation", &"contrast",
]


func test_every_style_has_a_preset() -> void:
	for style in Settings.ArtStyle.values():
		assert_not_null(StylePreset.for_style(style), "preset for style %d" % style)


func test_tables_have_one_value_per_sun_height() -> void:
	for style in Settings.ArtStyle.values():
		var preset := StylePreset.for_style(style)
		for table in BY_SUN_HEIGHT:
			var values: Array = preset.get(table)
			if values.is_empty():
				continue # Optional tables may be left out.
			assert_eq(values.size(), DayNight.ELEVATION_KEYS.size(), "%s.%s" % [preset.resource_name, table])


func test_required_tables_are_filled() -> void:
	for style in Settings.ArtStyle.values():
		var preset := StylePreset.for_style(style)
		for table in [&"sky_top", &"sky_horizon", &"sun_color", &"sun_energy", &"ambient_energy", &"fog_color", &"fog_density"]:
			assert_false((preset.get(table) as Array).is_empty(), "%s.%s" % [preset.resource_name, table])


func test_painted_terrain_has_a_color_for_every_texture() -> void:
	for style in Settings.ArtStyle.values():
		var preset := StylePreset.for_style(style)
		if preset.terrain_shader == null:
			continue
		assert_eq(preset.terrain_colors.size(), Surface.TERRAIN_TEXTURE_SURFACES.size(), preset.resource_name)
		assert_eq(preset.terrain_second_colors.size(), preset.terrain_colors.size(), preset.resource_name)


func test_every_instanced_model_has_a_painterly_version() -> void:
	# The zone is built with the painterly models. Other styles may leave
	# some out (the realistic style has no aspens or ground cover): those
	# keep the painterly model.
	var assets: Terrain3DAssets = load(ASSETS_PATH)
	var preset := StylePreset.for_style(Settings.ArtStyle.PAINTERLY)
	for id in assets.get_mesh_count():
		var asset := assets.get_mesh_asset(id)
		assert_not_null(asset.scene_file, "%s has a scene" % asset.name)
		assert_true(ResourceLoader.exists(preset.model_dir.path_join(asset.name + ".tscn")),
			"painterly style has no %s model" % asset.name)


func test_realistic_style_has_its_own_trees_and_rocks() -> void:
	var preset := StylePreset.for_style(Settings.ArtStyle.REALISTIC)
	for model in ["conifer_spruce_a", "conifer_fir_a", "burned_snag", "rock_boulder"]:
		assert_true(ResourceLoader.exists(preset.model_dir.path_join(model + ".tscn")),
			"realistic style has no %s model" % model)


func test_palette_texture_puts_each_texture_in_its_own_column() -> void:
	var preset := StylePreset.new()
	preset.terrain_colors = [Color.RED, Color.GREEN]
	preset.terrain_second_colors = [Color.BLUE]
	var image := ArtStyle.palette_texture(preset).get_image()
	assert_eq(image.get_size(), Vector2i(2, 2))
	assert_eq(image.get_pixel(0, 0), Color.RED)
	assert_eq(image.get_pixel(1, 0), Color.GREEN)
	assert_eq(image.get_pixel(0, 1), Color.BLUE)
	assert_eq(image.get_pixel(1, 1), Color.GREEN, "no second tone falls back to the main color")


func test_painterly_is_the_default_style() -> void:
	assert_eq(Settings.DEFAULTS[&"art_style"], Settings.ArtStyle.PAINTERLY)
