extends RefCounted
## The field map image and where it sits in the world. The basin generator
## (scripts/tools/generate_basin.gd) writes MAP_PATH covering world x and z
## from -HALF to +HALF meters, north (-z) up. The map screen and the minimap
## both draw it with this transform.

const MAP_PATH := "res://art/textures/ui/basin_map.png"
const HALF := 1024.0


## The map image, or null if the basin hasn't been generated yet.
static func load_texture() -> Texture2D:
	var texture: Texture2D = null
	if ResourceLoader.exists(MAP_PATH):
		texture = load(MAP_PATH) as Texture2D
	if texture == null and FileAccess.file_exists(MAP_PATH):
		var image := Image.load_from_file(MAP_PATH)
		if image != null and not image.is_empty():
			texture = ImageTexture.create_from_image(image)
	return texture


## A world x/z as a position on the map image (0..1, north at the top).
static func uv_of(world_xz: Vector2) -> Vector2:
	return (world_xz + Vector2(HALF, HALF)) / (HALF * 2.0)


## True if the map covers this world position (the mine's tunnels sit far
## outside and below it).
static func covers(world: Vector3) -> bool:
	return absf(world.x) <= HALF and absf(world.z) <= HALF and world.y > Places.MINE_ORIGIN.y + 100.0
