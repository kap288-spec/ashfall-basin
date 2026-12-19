extends SceneTree
## Generates boulders that match the cliffs: chipped, faceted shapes (a sphere
## cut by random planes, then roughened with noise) wrapped in the same
## photo-scanned rock texture as the terrain (ambientCG Rock030), projected
## from three sides so no UVs are needed. Vertex colors darken the buried base
## and add a faint lichen tint on top. Three detail levels for Terrain3D.
##
## Writes:
##   art/models/materials/rock_photo.tres
##   art/models/generated/rock_<shape>.tscn
##
## With --painterly it writes the painterly-style versions instead: the same
## shapes with fewer, flat-shaded facets in a flat color, lit by the painterly
## shader (art/models/materials/painterly_rock.tres, art/models/painterly/).
##
## Run from the repo root (after pack_terrain_textures.gd and an import):
##   godot --headless --path . -s scripts/tools/generate_rocks.gd [-- --painterly]

const ALBEDO := "res://art/textures/terrain/ambientcg/Rock030_alb_ht.png"
const NORMAL := "res://art/textures/terrain/ambientcg/Rock030_nrm_rgh.png"
const MATERIAL_PATH := "res://art/models/materials/rock_photo.tres"
const OUT_DIR := "res://art/models/generated/"

## scale: size multiplier per axis; cuts: planes chipped off; seed.
const SHAPES: Array[Dictionary] = [
	{"name": "boulder", "scale": Vector3(1.0, 0.8, 0.9), "cuts": 9, "seed": 11},
	{"name": "slab", "scale": Vector3(1.3, 0.45, 1.0), "cuts": 7, "seed": 22},
	{"name": "block", "scale": Vector3(1.0, 0.75, 0.8), "cuts": 6, "seed": 33},
	{"name": "tall", "scale": Vector3(0.7, 1.25, 0.65), "cuts": 8, "seed": 44},
]
## Icosphere subdivisions per detail level.
const LOD_SUBDIVISIONS: Array[int] = [3, 2, 1]
const PAINTERLY_SUBDIVISIONS: Array[int] = [2, 1, 1]
const PAINTERLY_OUT_DIR := "res://art/models/painterly/"
const PAINTERLY_MATERIAL_PATH := "res://art/models/materials/painterly_rock.tres"
const PAINTERLY_SHADER := "res://art/shaders/painterly/painterly_object.gdshader"

var rng := RandomNumberGenerator.new()
## Icosphere vertices while subdividing.
var _verts := PackedVector3Array()
var painterly := false


func _initialize() -> void:
	painterly = "--painterly" in OS.get_cmdline_user_args()
	var out_dir: String = PAINTERLY_OUT_DIR if painterly else OUT_DIR
	var subdivisions: Array[int] = PAINTERLY_SUBDIVISIONS if painterly else LOD_SUBDIVISIONS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var material: Material = _painterly_material() if painterly else _material()
	for shape in SHAPES:
		var root := Node3D.new()
		root.name = "Rock_%s" % shape["name"]
		for lod in subdivisions.size():
			var mi := MeshInstance3D.new()
			mi.name = "RockLOD%d" % lod
			mi.mesh = _rock_mesh(shape, subdivisions[lod], material)
			root.add_child(mi)
			mi.owner = root
		var packed := PackedScene.new()
		packed.pack(root)
		root.free()
		var err := ResourceSaver.save(packed, out_dir + "rock_%s.tscn" % shape["name"])
		print("rock_%s: %s" % [shape["name"], error_string(err)])
	quit()


func _material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "rock_photo"
	mat.albedo_texture = load(ALBEDO)
	mat.normal_enabled = true
	mat.normal_texture = load(NORMAL)
	mat.roughness_texture = load(NORMAL)
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.uv1_triplanar = true
	mat.uv1_triplanar_sharpness = 4.0
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	ResourceSaver.save(mat, MATERIAL_PATH)
	mat.take_over_path(MATERIAL_PATH)
	return mat


func _painterly_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = "painterly_rock"
	mat.shader = load(PAINTERLY_SHADER)
	mat.set_shader_parameter("base_color", Color("8c8377"))
	mat.set_shader_parameter("moss_strength", 1.0)
	mat.set_shader_parameter("moss_color", Color("5c7a38"))
	ResourceSaver.save(mat, PAINTERLY_MATERIAL_PATH)
	mat.take_over_path(PAINTERLY_MATERIAL_PATH)
	return mat


func _rock_mesh(shape: Dictionary, subdivisions: int, material: Material) -> ArrayMesh:
	# Same seed for every detail level, so they share one shape.
	rng.seed = shape["seed"]
	var planes: Array[Plane] = []
	for i in shape["cuts"]:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		planes.append(Plane(n, rng.randf_range(0.72, 0.92)))
	var noise := FastNoiseLite.new()
	noise.seed = shape["seed"]
	noise.frequency = 1.6
	noise.fractal_octaves = 3
	var scale: Vector3 = shape["scale"]

	var ico := _icosphere(subdivisions)
	var verts: PackedVector3Array = ico[0]
	var faces: PackedInt32Array = ico[1]
	var shaped := PackedVector3Array()
	for v in verts:
		var r := 1.0
		for p in planes:
			var facing := v.dot(p.normal)
			if facing > 0.05:
				r = minf(r, p.d / facing)
		r *= 1.0 + noise.get_noise_3dv(v * 1.0) * 0.12
		var q := v * r * scale
		# Flat base, buried in the ground.
		q.y = maxf(q.y, -0.35 * scale.y)
		shaped.append(q)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in shaped.size():
		var q := shaped[i]
		var low := clampf((q.y + 0.35 * scale.y) / (0.6 * scale.y), 0.0, 1.0)
		var shade := lerpf(0.55, 1.0, low)
		var c := Color(shade, shade, shade)
		# Faint lichen on upward faces.
		if verts[i].y > 0.5:
			c = c * Color(0.95, 1.0, 0.9).lerp(Color.WHITE, 1.0 - (verts[i].y - 0.5) * 2.0)
		st.set_color(c)
		st.add_vertex(q)
	for idx in faces:
		st.add_index(idx)
	if painterly:
		# Unshared vertices give each facet its own flat normal.
		st.deindex()
	st.generate_normals()
	st.set_material(material)
	return st.commit()


## Unit icosphere: [vertices, triangle indices], clockwise from outside.
func _icosphere(subdivisions: int) -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	_verts = PackedVector3Array([
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	])
	for i in _verts.size():
		_verts[i] = _verts[i].normalized()
	var faces := PackedInt32Array([
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
	])
	for s in subdivisions:
		var midpoints := {}
		var next := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var a := faces[f]
			var b := faces[f + 1]
			var c := faces[f + 2]
			var ab := _midpoint(midpoints, a, b)
			var bc := _midpoint(midpoints, b, c)
			var ca := _midpoint(midpoints, c, a)
			next.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
		faces = next
	# The table above winds counter-clockwise from outside; Godot's front face
	# is clockwise, so swap each triangle's last two corners.
	for f in range(0, faces.size(), 3):
		var tmp := faces[f + 1]
		faces[f + 1] = faces[f + 2]
		faces[f + 2] = tmp
	return [_verts, faces]


func _midpoint(cache: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if cache.has(key):
		return cache[key]
	_verts.append(((_verts[a] + _verts[b]) * 0.5).normalized())
	cache[key] = _verts.size() - 1
	return _verts.size() - 1
