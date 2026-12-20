class_name RiverSpray
extends Node3D
## Splashes of white water jumping off the river: droplets thrown up from the
## surface along the stretch nearest Cal, more where the river drops faster.
## Follows Cal along the river's centre line (the basin's World/River path)
## and goes quiet when Cal is far from it.

## How far from the river (metres) the spray still shows.
const REACH := 45.0
## Length and width of the stretch that splashes, in metres.
const STRETCH := 36.0
const WIDTH := 5.0

var river: Path3D
var player: Node3D
var _drops: GPUParticles3D


func _ready() -> void:
	_drops = GPUParticles3D.new()
	_drops.name = "Drops"
	_drops.amount = 260
	_drops.lifetime = 0.9
	_drops.preprocess = 1.0
	_drops.visibility_aabb = AABB(Vector3(-WIDTH, -1.0, -STRETCH * 0.5), Vector3(WIDTH * 2.0, 3.0, STRETCH))
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.process_material = _motion()
	_drops.draw_pass_1 = _droplet()
	add_child(_drops)
	_drops.emitting = false


func _physics_process(_delta: float) -> void:
	if river == null or player == null:
		return
	var curve := river.curve
	var local := river.to_local(player.global_position)
	var offset := curve.get_closest_offset(local)
	var at := curve.sample_baked(offset)
	var near := Vector2(local.x - at.x, local.z - at.z).length() < REACH
	_drops.emitting = near
	if not near:
		return
	var ahead := curve.sample_baked(minf(offset + 4.0, curve.get_baked_length()))
	var down := Vector3(ahead.x - at.x, 0.0, ahead.z - at.z)
	if down.length() < 0.01:
		return
	global_position = river.to_global(at)
	global_basis = Basis.looking_at(river.global_basis * down.normalized(), Vector3.UP)
	# Steeper stretches throw up more water.
	var drop := maxf(at.y - ahead.y, 0.0) / down.length()
	_drops.amount_ratio = lerpf(0.55, 1.0, clampf(drop / 0.06, 0.0, 1.0))


func _motion() -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(WIDTH * 0.6, 0.05, STRETCH * 0.5)
	# Thrown up and a little downstream (the emitter's -Z), then falling back.
	m.direction = Vector3(0.0, 1.0, -0.35)
	m.spread = 28.0
	m.initial_velocity_min = 0.8
	m.initial_velocity_max = 2.6
	m.gravity = Vector3(0.0, -9.8, 0.0)
	m.scale_min = 0.5
	m.scale_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.15, Color(1, 1, 1, 0.9))
	fade.add_point(0.7, Color(1, 1, 1, 0.6))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	m.color_ramp = ramp
	return m


func _droplet() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.07, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.86, 0.9, 0.88)
	mat.roughness = 0.3
	quad.material = mat
	return quad
