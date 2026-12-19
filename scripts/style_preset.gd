class_name StylePreset
extends Resource
## One art style: how sky, light, fog and color grading change through the
## day, and how the terrain and models look. DayNight applies the first part
## and ArtStyle the second. The "art_style" setting picks the preset.
##
## The arrays under "By sun height" have one value per entry of
## DayNight.ELEVATION_KEYS (sun 18 degrees below the horizon up to 60 above).

const PATHS: Array[String] = ["res://art/styles/realistic.tres", "res://art/styles/painterly.tres"]

@export_group("By sun height")
@export var sky_top: Array[Color] = []
@export var sky_horizon: Array[Color] = []
@export var sun_color: Array[Color] = []
@export var sun_energy: Array[float] = []
## Color of shadowed and unlit surfaces. Empty: light them from the sky instead.
@export var ambient_color: Array[Color] = []
@export var ambient_energy: Array[float] = []
@export var fog_color: Array[Color] = []
@export var fog_density: Array[float] = []
## Painted sky only: the sunlit and shaded sides of clouds.
@export var cloud_lit: Array[Color] = []
@export var cloud_shade: Array[Color] = []
## Color grading. Empty: no change.
@export var saturation: Array[float] = []
@export var contrast: Array[float] = []

@export_group("Environment")
## A ProceduralSkyMaterial, or a ShaderMaterial using painterly_sky.gdshader.
@export var sky_material: Material
@export var tonemap_mode: Environment.ToneMapper = Environment.TONE_MAPPER_FILMIC
@export var tonemap_white: float = 6.0
@export var glow_intensity: float = 0.4
@export var glow_bloom: float = 0.05
@export var glow_threshold: float = 1.0
@export var fog_sun_scatter: float = 0.25
@export var fog_sky_affect: float = 0.35
@export var fog_aerial_perspective: float = 0.55
## Depth fog: no fog nearer than fog_depth_begin, rising to fog_density (the
## most fog, 0 to 1) at fog_depth_end, so near shapes stay crisp and far
## ridges fade into flat layers. Off: exponential fog, where fog_density is
## the density per meter.
@export var depth_fog: bool = false
@export var fog_depth_begin: float = 30.0
@export var fog_depth_end: float = 1200.0
@export var fog_depth_curve: float = 1.0
## Height fog: thin fog everywhere below this height, thicker in the morning.
@export var fog_height: float = 30.0
@export var fog_height_density: float = 0.003
@export var morning_fog_height_density: float = 0.012
## Whether this style uses volumetric fog (when effects quality allows it).
@export var volumetric_fog: bool = true
## Width of the soft edge between painterly light bands (shader global).
@export var band_softness: float = 0.06
## Sun shadow biases. Banded light shows shadow acne on thin shapes more.
@export var shadow_bias: float = 0.04
@export var shadow_normal_bias: float = 2.0

@export_group("Terrain and models")
## Whether the terrain casts shadows. With banded light, small bumps casting
## shadows at a low sun draw thin stripes, so the painterly style turns it off
## (slopes facing away from the sun still darken).
@export var terrain_casts_shadows: bool = true
## Shader to replace Terrain3D's textured one; null keeps the photo textures.
@export var terrain_shader: Shader
## Terrain colors, one per Terrain3D texture id, and a second tone for the
## painted patches.
@export var terrain_colors: Array[Color] = []
@export var terrain_second_colors: Array[Color] = []
@export var patch_noise: Texture2D
## Folder of models for the instanced trees, snags, rocks and plants: each
## replaces the model of the same name. Empty keeps the models as generated.
@export_dir var model_dir: String = ""
## Material for water surfaces (nodes in the "water" group). Null keeps theirs.
@export var water_material: Material


static func for_style(style: int) -> StylePreset:
	return load(PATHS[clampi(style, 0, PATHS.size() - 1)])


func has_ambient_color() -> bool:
	return not ambient_color.is_empty()
