class_name Surface
extends RefCounted
## Ground surface types and how they change the feel of walking:
## footstep sounds, speed and stride length.

enum Type { GRASS, DIRT, GRAVEL, ROCK, ASH, SNOW, WATER, WOOD }

## Terrain3D texture ID -> surface. The order matches the textures made by
## scripts/tools/generate_terrain_textures.gd and the terrain assets resource.
const TERRAIN_TEXTURE_SURFACES: Array[Type] = [
	Type.GRASS,  # 0 grass
	Type.DIRT,   # 1 dirt trail
	Type.GRAVEL, # 2 gravel
	Type.ROCK,   # 3 rock
	Type.ASH,    # 4 ash
	Type.SNOW,   # 5 snow
	Type.WATER,  # 6 creek bed, always under water
	Type.DIRT,   # 7 forest floor (pine needles)
]

## Overlay textures start to show at about this blend value. See
## Terrain3DData.get_texture_id() in the Terrain3D docs.
const OVERLAY_VISIBLE_BLEND := 0.5

const _NAMES: Dictionary[Type, String] = {
	Type.GRASS: "grass",
	Type.DIRT: "dirt",
	Type.GRAVEL: "gravel",
	Type.ROCK: "rock",
	Type.ASH: "ash",
	Type.SNOW: "snow",
	Type.WATER: "water",
	Type.WOOD: "wood",
}

## Multiplies walk and sprint speed.
const _SPEED: Dictionary[Type, float] = {
	Type.GRASS: 1.0,
	Type.DIRT: 1.0,
	Type.GRAVEL: 0.95,
	Type.ROCK: 0.92,
	Type.ASH: 0.9,
	Type.SNOW: 0.78,
	Type.WATER: 0.6,
	Type.WOOD: 1.0,
}

## Multiplies stride length: shorter, more careful steps on bad footing.
const _STRIDE: Dictionary[Type, float] = {
	Type.GRASS: 1.0,
	Type.DIRT: 1.0,
	Type.GRAVEL: 0.95,
	Type.ROCK: 0.9,
	Type.ASH: 0.95,
	Type.SNOW: 0.85,
	Type.WATER: 0.75,
	Type.WOOD: 1.0,
}


static func name_of(type: Type) -> String:
	return _NAMES[type]


static func from_name(surface_name: String) -> Type:
	var key: Variant = _NAMES.find_key(surface_name)
	return key if key != null else Type.GRASS


static func speed_multiplier(type: Type) -> float:
	return _SPEED[type]


static func stride_multiplier(type: Type) -> float:
	return _STRIDE[type]


## Picks the surface from a Terrain3DData.get_texture_id() result:
## Vector3(base id, overlay id, blend). Holes and unknown IDs fall back to grass.
static func from_terrain_texture(texture_id: Vector3) -> Type:
	if is_nan(texture_id.x):
		return Type.GRASS
	var id := int(texture_id.y) if texture_id.z >= OVERLAY_VISIBLE_BLEND else int(texture_id.x)
	if id < 0 or id >= TERRAIN_TEXTURE_SURFACES.size():
		return Type.GRASS
	return TERRAIN_TEXTURE_SURFACES[id]
