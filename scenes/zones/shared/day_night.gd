class_name DayNight
extends Node3D
## Moves the sun and moon with TimeOfDay, and colors the sky, light and fog to
## match. Colors are keyed by the sun's height above the horizon, so dawn and
## dusk look right on any date. Thick ground fog settles in the valley around
## dawn. The "effects_quality" setting turns volumetric fog (High and Ultra)
## and ambient occlusion (Ultra) on or off.

## Sun elevation in degrees for each column of the tables below.
const ELEVATION_KEYS: Array[float] = [-18.0, -6.0, -2.0, 3.0, 10.0, 25.0, 60.0]
const SKY_TOP: Array[Color] = [
	Color("070b17"), Color("18203d"), Color("2f3763"), Color("4e6aa6"), Color("5486c9"), Color("4a87d3"), Color("3f7fd4")]
const SKY_HORIZON: Array[Color] = [
	Color("0c1120"), Color("3d3452"), Color("b8684a"), Color("eea25e"), Color("e6caa2"), Color("bcd4e6"), Color("a9cce8")]
const SUN_COLOR: Array[Color] = [
	Color("ff6a2a"), Color("ff6a2a"), Color("ff7a3d"), Color("ffad66"), Color("ffdcae"), Color("fff1dc"), Color("fff6e8")]
const SUN_ENERGY: Array[float] = [0.0, 0.0, 0.0, 0.7, 1.05, 1.3, 1.4]
const AMBIENT_ENERGY: Array[float] = [0.12, 0.22, 0.35, 0.55, 0.7, 0.8, 0.85]
const FOG_COLOR: Array[Color] = [
	Color("0a0e1a"), Color("2b2a3d"), Color("7a5d5a"), Color("c99a78"), Color("c9c4b8"), Color("b4c6d3"), Color("aac3d6")]
const FOG_DENSITY: Array[float] = [0.0035, 0.004, 0.004, 0.0036, 0.003, 0.0025, 0.0023]

const MOON_COLOR := Color("9fb3d9")
const MOON_ENERGY := 0.14

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var moon: DirectionalLight3D = $Moon

var _environment: Environment
var _sky: ProceduralSkyMaterial


func _ready() -> void:
	_environment = world_environment.environment
	_sky = _environment.sky.sky_material as ProceduralSkyMaterial
	TimeOfDay.time_changed.connect(_on_time_changed)
	Settings.changed.connect(_on_setting_changed)
	_apply_effects_quality(Settings.get_value(&"effects_quality"))
	_on_time_changed(TimeOfDay.hour)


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
	sun.light_color = sample(SUN_COLOR, elevation)
	sun.light_energy = sample(SUN_ENERGY, elevation)
	sun.visible = elevation > -3.0
	sun.shadow_enabled = elevation > -1.0

	var moon_dir := TimeOfDay.sun_direction_at(hour + 12.0, -TimeOfDay.declination_deg)
	_point_light(moon, moon_dir)
	var night := 1.0 - smoothstep(-8.0, -2.0, elevation)
	moon.light_energy = MOON_ENERGY * night * smoothstep(-0.05, 0.1, moon_dir.y)
	moon.visible = moon.light_energy > 0.001
	moon.shadow_enabled = moon.visible and not sun.shadow_enabled
	moon.light_color = MOON_COLOR

	_sky.sky_top_color = sample(SKY_TOP, elevation)
	_sky.sky_horizon_color = sample(SKY_HORIZON, elevation)
	_sky.ground_horizon_color = _sky.sky_horizon_color.darkened(0.25)
	_sky.ground_bottom_color = _sky.sky_top_color.darkened(0.6)
	_environment.ambient_light_energy = sample(AMBIENT_ENERGY, elevation)

	# Ground fog pools in the valley around dawn and burns off by mid-morning.
	var morning := smoothstep(3.5, 5.5, hour) * (1.0 - smoothstep(8.0, 10.0, hour))
	_environment.fog_light_color = sample(FOG_COLOR, elevation)
	_environment.fog_density = sample(FOG_DENSITY, elevation)
	_environment.fog_height_density = lerpf(0.003, 0.012, morning)
	_environment.volumetric_fog_density = lerpf(0.004, 0.012, morning)
	_environment.volumetric_fog_albedo = _environment.fog_light_color.lightened(0.2)


func _point_light(light: DirectionalLight3D, toward: Vector3) -> void:
	# Lights shine along their -Z axis, away from the sun.
	var up := Vector3.UP if absf(toward.y) < 0.99 else Vector3.FORWARD
	light.global_basis = Basis.looking_at(-toward, up)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"effects_quality":
		_apply_effects_quality(value)


func _apply_effects_quality(quality: int) -> void:
	_environment.volumetric_fog_enabled = quality >= Settings.Quality.HIGH
	_environment.ssao_enabled = quality >= Settings.Quality.ULTRA
