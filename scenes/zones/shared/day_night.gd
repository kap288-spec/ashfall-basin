class_name DayNight
extends Node3D
## Moves the sun and moon with TimeOfDay, and colors the sky, light, fog and
## color grading to match, from the StylePreset picked by the "art_style"
## setting. Colors are keyed by the sun's height above the horizon, so dawn
## and dusk look right on any date. Thick ground fog settles in the valley
## around dawn. The "effects_quality" setting turns volumetric fog (High and
## Ultra, if the style uses it) and ambient occlusion (Ultra) on or off.

## Sun elevation in degrees for each column of the StylePreset tables.
const ELEVATION_KEYS: Array[float] = [-18.0, -6.0, -2.0, 3.0, 10.0, 25.0, 60.0]

const MOON_COLOR := Color("9fb3d9")
const MOON_ENERGY := 0.14

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var moon: DirectionalLight3D = $Moon

var preset: StylePreset
var _environment: Environment


func _ready() -> void:
	_environment = world_environment.environment
	TimeOfDay.time_changed.connect(_on_time_changed)
	Settings.changed.connect(_on_setting_changed)
	_apply_style(Settings.get_value(&"art_style"))


## Piecewise-linear lookup into one of the tables above.
static func sample(values: Array, elevation: float) -> Variant:
	if elevation <= ELEVATION_KEYS[0]:
		return values[0]
	for i in range(1, ELEVATION_KEYS.size()):
		if elevation <= ELEVATION_KEYS[i]:
			var t := inverse_lerp(ELEVATION_KEYS[i - 1], ELEVATION_KEYS[i], elevation)
			var a: Variant = values[i - 1]
			var b: Variant = values[i]
			if a is Color:
				return (a as Color).lerp(b, t)
			return lerpf(a, b, t)
	return values[values.size() - 1]


func _on_time_changed(hour: float) -> void:
	var sun_dir := TimeOfDay.sun_direction()
	var elevation := rad_to_deg(asin(sun_dir.y))
	_point_light(sun, sun_dir)
	sun.light_color = sample(preset.sun_color, elevation)
	sun.light_energy = sample(preset.sun_energy, elevation)
	sun.visible = elevation > -3.0
	sun.shadow_enabled = elevation > -1.0

	var moon_dir := TimeOfDay.sun_direction_at(hour + 12.0, -TimeOfDay.declination_deg)
	_point_light(moon, moon_dir)
	var night := 1.0 - smoothstep(-8.0, -2.0, elevation)
	moon.light_energy = MOON_ENERGY * night * smoothstep(-0.05, 0.1, moon_dir.y)
	moon.visible = moon.light_energy > 0.001
	moon.shadow_enabled = moon.visible and not sun.shadow_enabled
	moon.light_color = MOON_COLOR

	var top: Color = sample(preset.sky_top, elevation)
	var horizon: Color = sample(preset.sky_horizon, elevation)
	var sky_material := _environment.sky.sky_material
	if sky_material is ProceduralSkyMaterial:
		var procedural := sky_material as ProceduralSkyMaterial
		procedural.sky_top_color = top
		procedural.sky_horizon_color = horizon
		procedural.ground_horizon_color = horizon.darkened(0.25)
		procedural.ground_bottom_color = top.darkened(0.6)
	elif sky_material is ShaderMaterial:
		var painted := sky_material as ShaderMaterial
		painted.set_shader_parameter(&"top_color", top)
		painted.set_shader_parameter(&"horizon_color", horizon)
		painted.set_shader_parameter(&"ground_color", sample(preset.fog_color, elevation))
		painted.set_shader_parameter(&"sun_color", sun.light_color)
		painted.set_shader_parameter(&"cloud_lit_color", sample(preset.cloud_lit, elevation))
		painted.set_shader_parameter(&"cloud_shade_color", sample(preset.cloud_shade, elevation))
	_environment.ambient_light_energy = sample(preset.ambient_energy, elevation)
	if preset.has_ambient_color():
		_environment.ambient_light_color = sample(preset.ambient_color, elevation)
	if not preset.saturation.is_empty():
		_environment.adjustment_saturation = sample(preset.saturation, elevation)
	if not preset.contrast.is_empty():
		_environment.adjustment_contrast = sample(preset.contrast, elevation)

	# Ground fog pools in the valley around dawn and burns off by mid-morning.
	var morning := smoothstep(3.5, 5.5, hour) * (1.0 - smoothstep(8.0, 10.0, hour))
	_environment.fog_light_color = sample(preset.fog_color, elevation)
	_environment.fog_density = sample(preset.fog_density, elevation)
	_environment.fog_height_density = lerpf(preset.fog_height_density, preset.morning_fog_height_density, morning)
	_environment.volumetric_fog_density = lerpf(0.004, 0.012, morning)
	_environment.volumetric_fog_albedo = _environment.fog_light_color.lightened(0.2)


func _point_light(light: DirectionalLight3D, toward: Vector3) -> void:
	# Lights shine along their -Z axis, away from the sun.
	var up := Vector3.UP if absf(toward.y) < 0.99 else Vector3.FORWARD
	light.global_basis = Basis.looking_at(-toward, up)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"effects_quality":
		_apply_effects_quality(value)
	elif key == &"art_style":
		_apply_style(value)


func _apply_style(style: int) -> void:
	preset = StylePreset.for_style(style)
	var env := _environment
	env.sky.sky_material = preset.sky_material
	if preset.has_ambient_color():
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		# Nothing lights or reflects from the sky's cubemap now, but Godot
		# still renders it, every frame at full size if the sky shader moves
		# with TIME: keep it tiny and updated a little each frame instead.
		env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
		env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.tonemap_mode = preset.tonemap_mode
	env.tonemap_white = preset.tonemap_white
	env.glow_intensity = preset.glow_intensity
	env.glow_bloom = preset.glow_bloom
	env.glow_hdr_threshold = preset.glow_threshold
	env.fog_sun_scatter = preset.fog_sun_scatter
	env.fog_sky_affect = preset.fog_sky_affect
	env.fog_aerial_perspective = preset.fog_aerial_perspective
	env.fog_height = preset.fog_height
	env.fog_mode = Environment.FOG_MODE_DEPTH if preset.depth_fog else Environment.FOG_MODE_EXPONENTIAL
	env.fog_depth_begin = preset.fog_depth_begin
	env.fog_depth_end = preset.fog_depth_end
	env.fog_depth_curve = preset.fog_depth_curve
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.0
	RenderingServer.global_shader_parameter_set(&"paint_band_softness", preset.band_softness)
	sun.shadow_bias = preset.shadow_bias
	sun.shadow_normal_bias = preset.shadow_normal_bias
	_apply_effects_quality(Settings.get_value(&"effects_quality"))
	_on_time_changed(TimeOfDay.hour)


func _apply_effects_quality(quality: int) -> void:
	_environment.volumetric_fog_enabled = preset.volumetric_fog and quality >= Settings.Quality.HIGH
	_environment.ssao_enabled = quality >= Settings.Quality.ULTRA
