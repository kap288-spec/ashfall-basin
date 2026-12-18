extends GutTest


func test_terrain_base_texture_picks_surface() -> void:
	assert_eq(Surface.from_terrain_texture(Vector3(0, 0, 0)), Surface.Type.GRASS)
	assert_eq(Surface.from_terrain_texture(Vector3(1, 0, 0)), Surface.Type.DIRT)
	assert_eq(Surface.from_terrain_texture(Vector3(4, 0, 0)), Surface.Type.ASH)
	assert_eq(Surface.from_terrain_texture(Vector3(6, 0, 0)), Surface.Type.WATER)


func test_visible_overlay_wins_over_base() -> void:
	assert_eq(Surface.from_terrain_texture(Vector3(0, 5, 0.8)), Surface.Type.SNOW)
	assert_eq(Surface.from_terrain_texture(Vector3(0, 5, 0.2)), Surface.Type.GRASS)


func test_holes_and_unknown_ids_fall_back_to_grass() -> void:
	assert_eq(Surface.from_terrain_texture(Vector3(NAN, NAN, NAN)), Surface.Type.GRASS)
	assert_eq(Surface.from_terrain_texture(Vector3(20, 0, 0)), Surface.Type.GRASS)


func test_names_round_trip() -> void:
	for type: Surface.Type in Surface.Type.values():
		assert_eq(Surface.from_name(Surface.name_of(type)), type)
	assert_eq(Surface.from_name("lava"), Surface.Type.GRASS)


func test_every_surface_slows_or_keeps_speed() -> void:
	for type: Surface.Type in Surface.Type.values():
		assert_between(Surface.speed_multiplier(type), 0.3, 1.0)
		assert_between(Surface.stride_multiplier(type), 0.5, 1.0)
	assert_lt(Surface.speed_multiplier(Surface.Type.WATER), Surface.speed_multiplier(Surface.Type.SNOW))


func test_every_surface_has_footstep_sounds() -> void:
	for type: Surface.Type in Surface.Type.values():
		var dir := "res://audio/sfx/footsteps/%s/" % Surface.name_of(type)
		assert_gt(ResourceLoader.list_directory(dir).size(), 0, "sounds in " + dir)


func test_texture_table_matches_terrain_assets() -> void:
	var assets: Terrain3DAssets = load("res://scenes/zones/shared/terrain_assets.tres")
	assert_eq(assets.get_texture_count(), Surface.TERRAIN_TEXTURE_SURFACES.size())
