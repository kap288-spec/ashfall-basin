class_name AmbientLife
extends Node3D
## Small life around Cal that makes the basin feel inhabited: butterflies
## over meadows on warm days, pollen motes drifting in the sun, fireflies at
## dusk near water and meadows, ash flakes in the burn, and flocks of small
## birds crossing the sky now and then. Everything follows the camera and
## fades with time of day, weather and zone; nothing has collision.

const BURN_CENTER := Vector2(460.0, -40.0)
const BURN_RADII := Vector2(220.0, 300.0)
const MEADOWS: Array[Vector4] = [
	Vector4(60.0, 650.0, 230.0, 300.0),  # Cabin Meadow: center x, z, radii x, z
	Vector4(0.0, -300.0, 210.0, 150.0),  # Elk Wallow
]

var interior: bool = false
var weather_kind: String = "clear"
var _butterflies: GPUParticles3D
var _pollen: GPUParticles3D
var _fireflies: GPUParticles3D
var _ash: GPUParticles3D
var _flock_timer: float = 20.0


func _ready() -> void:
	_butterflies = _particles(46, 9.0, _butterfly_mesh(), Vector3(16.0, 1.4, 16.0), Vector3(0.0, 0.0, 0.0), 0.9, 2.2)
	_pollen = _particles(260, 10.0, _dot_mesh(0.018, Color(1.0, 0.96, 0.78, 0.8), false), Vector3(14.0, 4.0, 14.0), Vector3(0.0, 0.03, 0.0), 0.05, 0.25)
	_fireflies = _particles(90, 6.0, _dot_mesh(0.035, Color(0.85, 1.0, 0.45, 1.0), true), Vector3(18.0, 1.6, 18.0), Vector3(0.0, 0.0, 0.0), 0.1, 0.5)
	_ash = _particles(320, 9.0, _dot_mesh(0.03, Color(0.55, 0.52, 0.5, 0.85), false), Vector3(18.0, 6.0, 18.0), Vector3(0.25, -0.35, 0.1), 0.1, 0.4)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_position
	global_position = at
	var hour := TimeOfDay.hour
	var sun := TimeOfDay.sun_elevation_deg()
	var outdoors := not interior
	var wet := weather_kind in ["storm", "snow", "blizzard"]
	var meadow := _meadow(at.x, at.z)
	var burn := _burn(at.x, at.z)
	var warm_day := smoothstep(5.0, 18.0, sun) * (1.0 if outdoors and not wet else 0.0)
	var dusk := smoothstep(-1.0, -5.0, sun) * (1.0 - smoothstep(-12.0, -16.0, sun))
	var summer := 1.0 if GameState.day <= 9 else 0.0
	_set_level(_butterflies, warm_day * maxf(meadow, 0.25) * summer * (1.0 - burn))
	_set_level(_pollen, warm_day * (0.35 + meadow * 0.65) * summer)
	_set_level(_fireflies, dusk * (0.3 + meadow * 0.7) * summer * (1.0 if outdoors and not wet else 0.0) * (1.0 - burn))
	_set_level(_ash, burn * (1.0 if outdoors else 0.0) * (0.4 if wet else 1.0))
	_tick_flocks(delta, at, warm_day + dusk * 0.5)


func _set_level(particles: GPUParticles3D, level: float) -> void:
	particles.amount_ratio = clampf(level, 0.0, 1.0)
	particles.emitting = level > 0.02


func _meadow(x: float, z: float) -> float:
	var best := 0.0
	for m in MEADOWS:
		var e := Vector2((x - m.x) / m.z, (z - m.y) / m.w).length()
		best = maxf(best, 1.0 - smoothstep(0.7, 1.1, e))
	return best


func _burn(x: float, z: float) -> float:
	var e := Vector2((x - BURN_CENTER.x) / BURN_RADII.x, (z - BURN_CENTER.y) / BURN_RADII.y).length()
	return 1.0 - smoothstep(0.85, 1.1, e)


# --- Birds --------------------------------------------------------------------------

func _tick_flocks(delta: float, at: Vector3, activity: float) -> void:
	if interior or activity < 0.2:
		return
	_flock_timer -= delta
	if _flock_timer > 0.0:
		return
	_flock_timer = randf_range(25.0, 70.0) / activity
	_launch_flock(at)


func _launch_flock(at: Vector3) -> void:
	var flock := Node3D.new()
	get_tree().current_scene.add_child(flock)
	var angle := randf() * TAU
	var dir := Vector3(cos(angle), 0.0, sin(angle))
	var side := dir.cross(Vector3.UP)
	var start := at - dir * 160.0 + side * randf_range(-60.0, 60.0) + Vector3(0.0, randf_range(25.0, 60.0), 0.0)
	flock.global_position = start
	flock.look_at(start + dir, Vector3.UP)
	var count := randi_range(5, 14)
	var mesh := _bird_mesh()
	for i in count:
		var bird := MeshInstance3D.new()
		bird.mesh = mesh
		bird.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.position = Vector3(randf_range(-6.0, 6.0), randf_range(-2.0, 2.0), randf_range(-8.0, 8.0))
		flock.add_child(bird)
		var flap := bird.create_tween().set_loops()
		var speed := randf_range(0.09, 0.14)
		flap.tween_property(bird, "scale:x", 0.25, speed)
		flap.tween_property(bird, "scale:x", 1.0, speed)
	var tween := flock.create_tween()
	tween.tween_property(flock, "global_position", start + dir * 340.0 + Vector3(0.0, randf_range(-10.0, 20.0), 0.0), randf_range(22.0, 32.0))
	tween.tween_callback(flock.queue_free)


# --- Meshes ------------------------------------------------------------------------

func _particles(amount: int, lifetime: float, mesh: Mesh, extents: Vector3, gravity: Vector3,
		velocity_min: float, velocity_max: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.local_coords = false
	particles.preprocess = lifetime * 0.5
	particles.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 25, 60))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extents
	process.gravity = gravity
	process.direction = Vector3(1.0, 0.3, 0.0)
	process.spread = 180.0
	process.initial_velocity_min = velocity_min
	process.initial_velocity_max = velocity_max
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 1.2
	process.turbulence_noise_scale = 4.0
	process.turbulence_noise_speed_random = 0.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, 1))
	fade.add_point(0.85, Color(1, 1, 1, 1))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.emitting = false
	particles.position = Vector3(0.0, extents.y * 0.5 - 0.6, 0.0)
	add_child(particles)
	return particles


func _dot_mesh(size: float, color: Color, glow: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if glow:
		mat.emission_enabled = true
		mat.emission = Color(color.r, color.g, color.b)
		mat.emission_energy_multiplier = 4.0
	quad.material = mat
	return quad


## Two small wings that flap by squashing (a cheap butterfly).
func _butterfly_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wing := [Vector3(0, 0, 0), Vector3(0.05, 0.035, -0.02), Vector3(0.055, -0.01, 0.03)]
	for sign: float in [1.0, -1.0]:
		for v: Vector3 in wing:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(v.x * sign, v.y, v.z))
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = [Color("f2a53a"), Color("f6efe0"), Color("6f8fd6")][randi() % 3]
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mesh.surface_set_material(0, mat)
	return mesh


## A dark "m" silhouette, for birds far overhead.
func _bird_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := [
		[Vector3(0, 0, 0.1), Vector3(-0.45, 0.12, -0.05), Vector3(0, 0.03, -0.12)],
		[Vector3(0, 0, 0.1), Vector3(0, 0.03, -0.12), Vector3(0.45, 0.12, -0.05)],
	]
	for tri: Array in points:
		for v: Vector3 in tri:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color("2a2a2e")
	mesh.surface_set_material(0, mat)
	return mesh
