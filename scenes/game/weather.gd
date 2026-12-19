class_name Weather
extends Node3D
## Rain and snow that fall around the camera, for the storm, snow and
## blizzard weather. Haze and clear have no particles (DayNight does the fog).

var kind: String = "clear"
var hidden_indoors: bool = false
var _rain: GPUParticles3D
var _snow: GPUParticles3D


func _ready() -> void:
	_rain = _make(Vector3(0.0, -22.0, 0.0), 1600, 1.1, _rain_mesh(), Vector3(18.0, 2.0, 18.0))
	_snow = _make(Vector3(0.0, -2.2, 0.0), 2600, 6.0, _snow_mesh(), Vector3(22.0, 4.0, 22.0))
	set_kind("clear")


func set_kind(p_kind: String) -> void:
	kind = p_kind
	_apply()


func set_indoors(on: bool) -> void:
	hidden_indoors = on
	_apply()


func _apply() -> void:
	_rain.emitting = kind == "storm" and not hidden_indoors
	_snow.emitting = (kind == "snow" or kind == "blizzard") and not hidden_indoors
	var snow_mat := _snow.process_material as ParticleProcessMaterial
	if kind == "blizzard":
		_snow.amount_ratio = 1.0
		snow_mat.gravity = Vector3(9.0, -3.5, 3.0)
	else:
		_snow.amount_ratio = 0.35
		snow_mat.gravity = Vector3(0.6, -1.6, 0.3)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_position = camera.global_position + Vector3(0.0, 9.0, 0.0)


func _make(gravity: Vector3, amount: int, lifetime: float, mesh: Mesh, extents: Vector3) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 60, 80))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extents
	process.gravity = gravity
	process.direction = Vector3(0, -1, 0)
	process.initial_velocity_min = 0.5
	process.initial_velocity_max = 1.5
	process.turbulence_enabled = gravity.y > -5.0
	process.turbulence_noise_strength = 0.6
	process.turbulence_noise_scale = 3.0
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.emitting = false
	add_child(particles)
	return particles


func _rain_mesh() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.015, 0.7)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.8, 0.88, 0.35)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	quad.material = mat
	return quad


func _snow_mesh() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	return quad
