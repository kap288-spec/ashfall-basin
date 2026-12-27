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
## Weather on top of the time of day (see set_weather): 0..1 cloud cover that
## dims the sun and greys the sky, a fog multiplier and a 0..1 smoke haze.
var overcast: float = 0.0
var fog_boost: float = 1.0
var haze: float = 0.0
var snowing: float = 0.0
## Inside the mine: no sun, moon or sky light.
var interior: bool = false
## 0..1: the fog closes in while an animal threatens the player.
var dread_fog: float = 0.0
var _environment: Environment
var _weather_tween: Tween

const HAZE_COLOR := Color("c98a52")
const STORM_SKY := Color("6f7780")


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
	if not is_inside_tree():
		return  # Between scenes (quitting to the menu): nothing to light.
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
	_apply_weather(elevation)


## Changes the weather over `seconds`: clear, haze (August smoke), storm,
## snow or blizzard.
func set_weather(kind: String, seconds: float = 0.0) -> void:
	var target: Dictionary = {"overcast": 0.0, "fog_boost": 1.0, "haze": 0.0, "snowing": 0.0}
	match kind:
		"haze":
			target = {"overcast": 0.15, "fog_boost": 4.0, "haze": 1.0, "snowing": 0.0}
		"storm":
			target = {"overcast": 0.85, "fog_boost": 3.0, "haze": 0.0, "snowing": 0.0}
		"snow":
			target = {"overcast": 0.7, "fog_boost": 4.0, "haze": 0.0, "snowing": 0.5}
		"blizzard":
			target = {"overcast": 0.92, "fog_boost": 14.0, "haze": 0.0, "snowing": 1.0}
	if _weather_tween:
		_weather_tween.kill()
	if seconds <= 0.0:
		for key: String in target:
			set(key, target[key])
		_on_time_changed(TimeOfDay.hour)
		return
	_weather_tween = create_tween().set_parallel()
	for key: String in target:
		_weather_tween.tween_property(self, key, target[key], seconds)
	_weather_tween.chain().tween_callback(func() -> void: _on_time_changed(TimeOfDay.hour))


## The mine's fog: depth fog from begin to end (painterly), or this
## density (realistic's exponential fog). It fades the headlamp's beam out
## down the tunnel before the beam's own end (Hands.MINE_LAMP_RANGE).
const MINE_FOG_BEGIN := 2.0
const MINE_FOG_END := 30.0
const MINE_FOG_DENSITY := 0.06

## Inside the mine the only light is the player's headlamp.
func set_interior(on: bool) -> void:
	interior = on
	_on_time_changed(TimeOfDay.hour)


func _apply_weather(elevation: float) -> void:
	if interior:
		sun.visible = false
		moon.visible = false
		_environment.ambient_light_energy = 0.04
		_environment.fog_light_color = Color(0.02, 0.02, 0.025)
		# The tunnels sit far below the valley's ground fog (MINE_ORIGIN),
		# which would bury them: only the dark of the tunnel itself, the
		# headlamp's beam fading out down it over some 25 m.
		_environment.fog_height_density = 0.0
		if _environment.fog_mode == Environment.FOG_MODE_DEPTH:
			_environment.fog_depth_begin = MINE_FOG_BEGIN
			_environment.fog_depth_end = MINE_FOG_END
			_environment.fog_density = 0.92
		else:
			_environment.fog_density = MINE_FOG_DENSITY
		_environment.volumetric_fog_density = 0.0
		RenderingServer.global_shader_parameter_set(&"water_sky_color", _environment.fog_light_color)
		return
	var day := smoothstep(-6.0, 6.0, elevation)
	sun.light_energy *= 1.0 - overcast * 0.8
	sun.shadow_enabled = sun.shadow_enabled and overcast < 0.8
	var thickening := fog_boost * (1.0 + dread_fog * 1.5)
	_environment.fog_density *= thickening
	if preset != null and _environment.fog_mode == Environment.FOG_MODE_DEPTH:
		# Depth fog ignores density beyond 1, so thicker fog means a nearer end.
		var reach := 1.0 / sqrt(maxf(thickening, 1.0))
		_environment.fog_depth_begin = preset.fog_depth_begin * reach
		_environment.fog_depth_end = preset.fog_depth_end * reach
		_environment.fog_density = minf(_environment.fog_density, 0.985)
	var grey := STORM_SKY.darkened(1.0 - day * 0.85)
	_environment.fog_light_color = _environment.fog_light_color.lerp(grey, overcast * 0.7)
	_environment.fog_light_color = _environment.fog_light_color.lerp(HAZE_COLOR * lerpf(0.2, 1.0, day), haze * 0.75)
	_environment.ambient_light_energy *= 1.0 + overcast * 0.2
	# Water reflects the horizon, which the fog colour follows.
	RenderingServer.global_shader_parameter_set(&"water_sky_color", _environment.fog_light_color)
	var sky_material := _environment.sky.sky_material
	if sky_material is ShaderMaterial and (overcast > 0.0 or haze > 0.0):
		var painted := sky_material as ShaderMaterial
		var top: Color = painted.get_shader_parameter(&"top_color")
		var horizon: Color = painted.get_shader_parameter(&"horizon_color")
		painted.set_shader_parameter(&"top_color", top.lerp(grey, overcast * 0.85).lerp(HAZE_COLOR * lerpf(0.3, 0.9, day), haze * 0.45))
		painted.set_shader_parameter(&"horizon_color", horizon.lerp(grey.lightened(0.15), overcast * 0.85).lerp(HAZE_COLOR * lerpf(0.3, 1.0, day), haze * 0.7))
		painted.set_shader_parameter(&"cloud_lit_color", (painted.get_shader_parameter(&"cloud_lit_color") as Color).lerp(grey.lightened(0.25), overcast))
	elif sky_material is ProceduralSkyMaterial and overcast > 0.0:
		var procedural := sky_material as ProceduralSkyMaterial
		procedural.sky_top_color = procedural.sky_top_color.lerp(grey, overcast * 0.85)
		procedural.sky_horizon_color = procedural.sky_horizon_color.lerp(grey.lightened(0.15), overcast * 0.85)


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
