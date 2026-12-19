extends SceneTree
## Builds the painterly-style trees and burned snag: bold, simple silhouettes
## made of stacked, jagged cone tiers in flat vertex colors, lit by the
## painterly shaders. Each model keeps the name, size and detail levels of the
## realistic model it replaces, so art_style.gd can swap one for the other.
##
## Also builds the forest's other plants and wood, in the same style: aspens,
## shrubs, ferns, grass tufts, three wildflowers, fallen logs and a stump.
##
## Writes:
##   art/models/materials/painterly_*.tres
##   art/models/painterly/conifer_<species>.tscn, burned_snag.tscn, aspen_*.tscn,
##   shrub_*.tscn, fern_a.tscn, grass_tuft_*.tscn, flower_*.tscn, log_*.tscn,
##   stump_a.tscn
##
## Run from the repo root:
##   godot --headless --path . -s scripts/tools/generate_painted_models.gd

const OBJECT_SHADER := "res://art/shaders/painterly/painterly_object.gdshader"
const TWO_SIDED_SHADER := "res://art/shaders/painterly/painterly_object_two_sided.gdshader"
const MATERIAL_DIR := "res://art/models/materials/"
const OUT_DIR := "res://art/models/painterly/"

## Same names and heights as generate_conifers.gd. crown_base: fraction of
## the height where the crown starts; tiers: stacked cones in the crown;
## shape: "cone" or "round" (a rounded top, for lodgepole pine).
const SPECIES: Array[Dictionary] = [
	{"name": "conifer_spruce_a", "height": 19.0, "crown_base": 0.06, "crown_radius": 3.4,
		"trunk_radius": 0.3, "tiers": 9, "shape": "cone", "color": Color("2c4636"), "seed": 101},
	{"name": "conifer_spruce_b", "height": 15.0, "crown_base": 0.05, "crown_radius": 2.9,
		"trunk_radius": 0.24, "tiers": 8, "shape": "cone", "color": Color("32503c"), "seed": 202},
	{"name": "conifer_fir_a", "height": 13.0, "crown_base": 0.05, "crown_radius": 1.9,
		"trunk_radius": 0.2, "tiers": 8, "shape": "cone", "color": Color("28433a"), "seed": 303},
	{"name": "conifer_lodgepole_a", "height": 21.0, "crown_base": 0.5, "crown_radius": 2.1,
		"trunk_radius": 0.24, "tiers": 5, "shape": "round", "color": Color("3a5538"), "seed": 404},
	{"name": "conifer_sapling_a", "height": 3.4, "crown_base": 0.04, "crown_radius": 1.15,
		"trunk_radius": 0.05, "tiers": 4, "shape": "cone", "color": Color("40603f"), "seed": 505},
]
## Per detail level: points around each tier's jagged rim, tiers kept (1 =
## all, 0.5 = every other), trunk sides.
const LODS: Array[Dictionary] = [
	{"rim": 16, "tier_step": 1, "sides": 6},
	{"rim": 10, "tier_step": 1, "sides": 5},
	{"rim": 7, "tier_step": 2, "sides": 4},
]
const TRUNK_COLOR := Color("3b2b22")
const SNAG_COLOR := Color("0f0c0b")

const ASPENS: Array[Dictionary] = [
	{"name": "aspen_a", "height": 12.0, "trunk_radius": 0.14, "blobs": 7, "seed": 601},
	{"name": "aspen_b", "height": 15.0, "trunk_radius": 0.17, "blobs": 9, "seed": 602},
]
const ASPEN_BARK := Color("dcd8c8")
const ASPEN_BASE := Color("706b60")
const ASPEN_EYE := Color("2e2a26")
const ASPEN_LEAVES := Color("62803a")
const ASPEN_LEAVES_TOP := Color("93a647")
const SHRUB_DARK := Color("31502c")
const SHRUB_LIGHT := Color("587a3c")
const BERRY := Color("a8283a")
const FERN_BASE := Color("2e4e24")
const FERN_TIP := Color("6c9a44")
const STEM_GREEN := Color("4d7438")
const BARK_BROWN := Color("5c4636")
const BARK_DARK := Color("33271e")
const MOSS := Color("5c7a38")
const CUT_WOOD := Color("a88c62")
const ROOT_EARTH := Color("4a3a2c")
const LOGS: Array[Dictionary] = [
	{"name": "log_a", "length": 7.0, "r0": 0.32, "r1": 0.2, "roots": false, "seed": 701},
	{"name": "log_b", "length": 8.5, "r0": 0.38, "r1": 0.22, "roots": true, "seed": 702},
]

var rng := RandomNumberGenerator.new()
## Unit icospheres by subdivision: [vertices, clockwise triangle indices].
var _ico_cache: Dictionary = {}
var _ico_verts := PackedVector3Array()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var foliage := _material("painterly_foliage", TWO_SIDED_SHADER, 0.3)
	var trunk := _material("painterly_trunk", OBJECT_SHADER, 0.3)
	var snag := _material("painterly_snag", OBJECT_SHADER, 0.0)
	for species in SPECIES:
		var root := Node3D.new()
		root.name = species["name"]
		for lod in LODS.size():
			var mi := MeshInstance3D.new()
			mi.name = "TreeLOD%d" % lod
			mi.mesh = _tree_mesh(species, LODS[lod], trunk, foliage)
			root.add_child(mi)
			mi.owner = root
		_save(root, species["name"])
	var snag_root := Node3D.new()
	snag_root.name = "burned_snag"
	var snag_mi := MeshInstance3D.new()
	snag_mi.name = "SnagLOD0"
	snag_mi.mesh = _snag_mesh(snag)
	snag_root.add_child(snag_mi)
	snag_mi.owner = snag_root
	_save(snag_root, "burned_snag")
	_build_plants(trunk, foliage)
	quit()


func _save(root: Node3D, model_name: String) -> void:
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	print("%s: %s" % [model_name, error_string(ResourceSaver.save(packed, OUT_DIR + model_name + ".tscn"))])


func _material(material_name: String, shader_path: String, sway: float, params: Dictionary = {}) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = material_name
	mat.shader = load(shader_path)
	mat.set_shader_parameter("wind_sway", sway)
	for key in params:
		mat.set_shader_parameter(key, params[key])
	var path := MATERIAL_DIR + material_name + ".tres"
	ResourceSaver.save(mat, path)
	mat.take_over_path(path)
	return mat


func _tree_mesh(species: Dictionary, lod: Dictionary, trunk_mat: Material, foliage_mat: Material) -> ArrayMesh:
	rng.seed = species["seed"]
	var height: float = species["height"]
	var y0: float = height * float(species["crown_base"])
	var mesh := ArrayMesh.new()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_trunk(st, height * 0.92, species["trunk_radius"], species["trunk_radius"] * 0.25,
		lod["sides"], TRUNK_COLOR, TRUNK_COLOR.darkened(0.35))
	st.set_material(trunk_mat)
	st.commit(mesh)

	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiers: int = species["tiers"]
	var span := height - y0
	var crown_center := Vector3(0.0, y0 + span * 0.4, 0.0)
	for k in range(0, tiers, lod["tier_step"]):
		var y_bottom := y0 + span * float(k) / float(tiers)
		var tier_height := span / float(tiers) * (1.7 if k < tiers - 1 else 1.0)
		var y_top := minf(y_bottom + tier_height, height)
		if k >= tiers - lod["tier_step"]:
			y_top = height
		var radius := _crown_radius(species, y_bottom - y0, span)
		_add_tier(st, species, lod["rim"], y_bottom, y_top, radius, crown_center, float(k) / tiers)
	st.set_material(foliage_mat)
	st.commit(mesh)
	return mesh


## Crown radius at `y` meters above the crown base.
func _crown_radius(species: Dictionary, y: float, span: float) -> float:
	var u := clampf(1.0 - y / span, 0.0, 1.0)
	var r: float = species["crown_radius"]
	if species["shape"] == "round":
		return r * sqrt(sin(u * PI * 0.5)) * (0.75 + 0.25 * u)
	return r * pow(u, 0.9)


## One tier: a jagged cone skirt from an apex on the trunk down to a rim of
## alternating long and short tips, closed underneath by a shallow dark cone.
func _add_tier(st: SurfaceTool, species: Dictionary, rim_points: int, y_bottom: float, y_top: float,
		radius: float, crown_center: Vector3, height_frac: float) -> void:
	var base: Color = species["color"]
	var shade := lerpf(0.8, 1.08, height_frac)
	var apex := Vector3(rng.randf_range(-0.05, 0.05) * radius, y_top, rng.randf_range(-0.05, 0.05) * radius)
	var under := Vector3(0.0, y_bottom + (y_top - y_bottom) * 0.3, 0.0)
	var turn := rng.randf() * TAU
	var rim: Array[Vector3] = []
	for j in rim_points:
		var a := turn + TAU * float(j) / float(rim_points) + rng.randf_range(-0.12, 0.12)
		var tip := j % 2 == 0
		var r := radius * (1.0 if tip else 0.7) * rng.randf_range(0.88, 1.1)
		var droop := r * (0.22 if tip else 0.08)
		rim.append(Vector3(cos(a) * r, y_bottom - droop, sin(a) * r))
	for j in rim_points:
		var p0 := rim[j]
		var p1 := rim[(j + 1) % rim_points]
		# Top surface, wound clockwise seen from outside.
		_vertex(st, apex, _crown_normal(apex, crown_center), base * Color(shade, shade, shade) * 1.05)
		_vertex(st, p1, _crown_normal(p1, crown_center), base * Color(shade, shade, shade))
		_vertex(st, p0, _crown_normal(p0, crown_center), base * Color(shade, shade, shade))
		# Dark underside.
		var dark := base * Color(0.55, 0.55, 0.6)
		_vertex(st, under, Vector3.DOWN, dark)
		_vertex(st, p0, (Vector3(p0.x, 0, p0.z).normalized() * 0.4 + Vector3.DOWN).normalized(), dark)
		_vertex(st, p1, (Vector3(p1.x, 0, p1.z).normalized() * 0.4 + Vector3.DOWN).normalized(), dark)


## Normals point out from the middle of the crown, so light falls across the
## whole tree in a few broad bands instead of tier by tier.
func _crown_normal(p: Vector3, center: Vector3) -> Vector3:
	var out := (p - center) * Vector3(1.0, 0.5, 1.0)
	return (out.normalized() + Vector3.UP * 0.35).normalized()


func _vertex(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.add_vertex(p)


## Tapered cylinder from the ground to `length`, darker at the base.
func _add_tapered_trunk(st: SurfaceTool, length: float, r0: float, r1: float, sides: int,
		top_color: Color, base_color: Color) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var b0 := d0 * r0
		var b1 := d1 * r0
		var t0 := d0 * r1 + Vector3.UP * length
		var t1 := d1 * r1 + Vector3.UP * length
		# Clockwise seen from outside, Godot's front face.
		_vertex(st, b0, d0, base_color)
		_vertex(st, t1, d1, top_color)
		_vertex(st, t0, d0, top_color)
		_vertex(st, b0, d0, base_color)
		_vertex(st, b1, d1, base_color)
		_vertex(st, t1, d1, top_color)


## The burned snag, 1 m tall (instances are scaled 7 to 14 times): a black,
## slightly crooked trunk with a broken, slanted top and a few stubs.
func _snag_mesh(mat: Material) -> ArrayMesh:
	rng.seed = 99
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var rings := 4
	var bleached := SNAG_COLOR.lerp(Color("3a322d"), 0.4)
	var prev: Array[Vector3] = []
	var prev_c := SNAG_COLOR.darkened(0.3)
	var bend := Vector2(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.02, 0.02))
	for ring in rings + 1:
		var t := float(ring) / rings
		var r := lerpf(0.024, 0.007, t)
		var center := Vector3(bend.x * sin(t * PI), t * 0.97, bend.y * sin(t * PI))
		var pts: Array[Vector3] = []
		for i in sides:
			var a := TAU * i / sides
			var p := center + Vector3(cos(a), 0, sin(a)) * r
			if ring == rings:
				p.y += cos(a) * 0.03 # Broken, slanted top.
			pts.append(p)
		var c := SNAG_COLOR.lerp(bleached, t * t)
		if ring > 0:
			for i in sides:
				var j := (i + 1) % sides
				var n0 := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
				var n1 := Vector3(cos(TAU * j / sides), 0, sin(TAU * j / sides))
				_vertex(st, prev[i], n0, prev_c)
				_vertex(st, pts[j], n1, c)
				_vertex(st, pts[i], n0, c)
				_vertex(st, prev[i], n0, prev_c)
				_vertex(st, prev[j], n1, prev_c)
				_vertex(st, pts[j], n1, c)
		prev = pts
		prev_c = c
	for b in 6:
		var y := rng.randf_range(0.35, 0.88)
		var yaw := rng.randf() * TAU
		var dir := Vector3(cos(yaw), rng.randf_range(-0.2, 0.6), sin(yaw)).normalized()
		_add_stub(st, Vector3(bend.x * sin(y * PI), y, bend.y * sin(y * PI)), dir,
			rng.randf_range(0.05, 0.13), lerpf(0.006, 0.003, y), SNAG_COLOR.lerp(bleached, y))
	st.set_material(mat)
	return st.commit()


## A thin pointed branch stub: a four-sided cone.
func _add_stub(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, radius: float, c: Color) -> void:
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := side.cross(dir).normalized()
	var tip := base + dir * length
	for i in 4:
		var a0 := TAU * i / 4.0
		var a1 := TAU * (i + 1) / 4.0
		var o0 := side * cos(a0) + other * sin(a0)
		var o1 := side * cos(a1) + other * sin(a1)
		_vertex(st, base + o0 * radius, o0, c)
		_vertex(st, tip, (o0 + o1).normalized(), c)
		_vertex(st, base + o1 * radius, o1, c)


# --- Plants, logs and stumps ------------------------------------------------------

func _build_plants(trunk: Material, foliage: Material) -> void:
	var shrub_mat := _material("painterly_shrub", TWO_SIDED_SHADER, 0.05, {"sway_height": 1.0, "wind_speed": 1.1})
	var cover_mat := _material("painterly_ground_cover", TWO_SIDED_SHADER, 0.06,
		{"sway_height": 0.6, "wind_speed": 1.6, "flip_back_normals": false})
	var wood_mat := _material("painterly_wood", OBJECT_SHADER, 0.0)

	for spec in ASPENS:
		var blobs := _aspen_blobs(spec)
		_save_lods(spec["name"], "TreeLOD", [
			_aspen_mesh(spec, blobs, 0, trunk, foliage),
			_aspen_mesh(spec, blobs, 1, trunk, foliage),
			_aspen_mesh(spec, blobs, 2, trunk, foliage)])
	_save_lods("shrub_a", "ShrubLOD", [_shrub_mesh(801, 5, 1, false, shrub_mat), _shrub_mesh(801, 5, 0, false, shrub_mat)])
	_save_lods("shrub_b", "ShrubLOD", [_shrub_mesh(802, 4, 1, true, shrub_mat), _shrub_mesh(802, 4, 0, false, shrub_mat)])
	_save_lods("fern_a", "FernLOD", [_fern_mesh(901, 9, cover_mat)])
	_save_lods("grass_tuft_a", "GrassLOD", [_grass_mesh(1001, 14, cover_mat), _grass_mesh(1001, 7, cover_mat)])
	_save_lods("grass_tuft_b", "GrassLOD", [_grass_mesh(1002, 10, cover_mat), _grass_mesh(1002, 5, cover_mat)])
	_save_lods("flower_fireweed", "FlowerLOD", [_flower_mesh("fireweed", 1101, cover_mat)])
	_save_lods("flower_lupine", "FlowerLOD", [_flower_mesh("lupine", 1102, cover_mat)])
	_save_lods("flower_balsamroot", "FlowerLOD", [_flower_mesh("balsamroot", 1103, cover_mat)])
	for spec in LOGS:
		_save_lods(spec["name"], "LogLOD", [_log_mesh(spec, 0, wood_mat), _log_mesh(spec, 1, wood_mat)])
	_save_lods("stump_a", "StumpLOD", [_stump_mesh(1201, 9, wood_mat), _stump_mesh(1201, 6, wood_mat)])


## Saves meshes as one scene with children <prefix>0, <prefix>1, ... (the
## detail levels Terrain3D reads).
func _save_lods(model_name: String, prefix: String, meshes: Array) -> void:
	var root := Node3D.new()
	root.name = model_name
	for i in meshes.size():
		var mi := MeshInstance3D.new()
		mi.name = "%s%d" % [prefix, i]
		mi.mesh = meshes[i]
		root.add_child(mi)
		mi.owner = root
	_save(root, model_name)


## Unit icosphere, cached: [vertices, triangle indices], clockwise from outside.
func _icosphere(subdivisions: int) -> Array:
	if _ico_cache.has(subdivisions):
		return _ico_cache[subdivisions]
	var t := (1.0 + sqrt(5.0)) / 2.0
	_ico_verts = PackedVector3Array([
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	])
	for i in _ico_verts.size():
		_ico_verts[i] = _ico_verts[i].normalized()
	var faces := PackedInt32Array([
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
	])
	for sub in subdivisions:
		var mids := {}
		var next := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var a := faces[f]
			var b := faces[f + 1]
			var c := faces[f + 2]
			var ab := _ico_mid(mids, a, b)
			var bc := _ico_mid(mids, b, c)
			var ca := _ico_mid(mids, c, a)
			next.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
		faces = next
	for f in range(0, faces.size(), 3):
		var tmp := faces[f + 1]
		faces[f + 1] = faces[f + 2]
		faces[f + 2] = tmp
	_ico_cache[subdivisions] = [_ico_verts.duplicate(), faces]
	return _ico_cache[subdivisions]


func _ico_mid(cache: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if cache.has(key):
		return cache[key]
	_ico_verts.append(((_ico_verts[a] + _ico_verts[b]) * 0.5).normalized())
	cache[key] = _ico_verts.size() - 1
	return _ico_verts.size() - 1


## A lumpy blob of leaves. Normals lean out from `light_center`, so a cluster
## of blobs shades as one mass; color runs from `low` to `high` with height.
func _add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, subdivisions: int,
		low: Color, high: Color, light_center: Vector3, y_low: float, y_high: float) -> void:
	var ico: Array = _icosphere(subdivisions)
	var verts: PackedVector3Array = ico[0]
	var faces: PackedInt32Array = ico[1]
	var phase := rng.randf() * 100.0
	for idx in faces:
		var v := verts[idx]
		var bump := 1.0 + 0.13 * sin(v.x * 5.1 + phase) * cos(v.z * 4.3 + phase * 0.7)
		var p := center + v * radii * bump
		var n := (v * 0.45 + (p - light_center).normalized() * 0.55).normalized()
		var c := low.lerp(high, clampf((p.y - y_low) / maxf(y_high - y_low, 0.01), 0.0, 1.0))
		if v.y < -0.35:
			c = c.darkened(0.22)
		_vertex(st, p, n, c)


## Where an aspen's leaf blobs sit: [center, radius] pairs, biggest first.
func _aspen_blobs(spec: Dictionary) -> Array:
	rng.seed = spec["seed"]
	var h: float = spec["height"]
	var count: int = spec["blobs"]
	var blobs := []
	for b in count:
		var t := float(b) / maxf(count - 1, 1)
		var a := rng.randf() * TAU
		var spread := lerpf(1.3, 0.5, t) * rng.randf_range(0.4, 1.0)
		var c := Vector3(cos(a) * spread, lerpf(h * 0.52, h * 0.93, t) + rng.randf_range(-0.4, 0.4), sin(a) * spread)
		blobs.append([c, lerpf(2.1, 1.3, t) * rng.randf_range(0.85, 1.15)])
	return blobs


## Aspen: a pale trunk with dark "eyes", a few dark branches, and a crown of
## rounded leaf masses. Detail level 1 drops two blobs, level 2 keeps every
## other one, both with coarser blobs grown to fill the gaps.
func _aspen_mesh(spec: Dictionary, blobs: Array, lod: int, bark_mat: Material, leaf_mat: Material) -> ArrayMesh:
	rng.seed = int(spec["seed"]) * 10 + lod
	var h: float = spec["height"]
	var r0: float = spec["trunk_radius"]
	var trunk_len := h * 0.9
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_trunk(st, trunk_len, r0, r0 * 0.3, [7, 5, 4][lod], ASPEN_BARK, ASPEN_BASE)
	if lod == 0:
		for i in 12:
			var y := rng.randf_range(1.2, h * 0.7)
			var a := rng.randf() * TAU
			var r := lerpf(r0, r0 * 0.3, y / trunk_len) + 0.006
			var out := Vector3(cos(a), 0.0, sin(a))
			var along := Vector3(-sin(a), 0.0, cos(a))
			var c := out * r + Vector3.UP * y
			var w := r * rng.randf_range(0.5, 1.0)
			var hh := w * 0.4
			var left := c - along * w
			var right := c + along * w
			var top := c + Vector3.UP * hh
			var bottom := c - Vector3.UP * hh
			for tri in [[left, top, right], [left, right, bottom], [left, right, top], [left, bottom, right]]:
				for q in tri:
					_vertex(st, q, out, ASPEN_EYE)
	if lod < 2:
		for i in 4:
			var y := rng.randf_range(h * 0.45, h * 0.7)
			var a := rng.randf() * TAU
			var dir := Vector3(cos(a), rng.randf_range(0.5, 1.0), sin(a)).normalized()
			_add_stub(st, Vector3.UP * y, dir, rng.randf_range(1.0, 1.8), r0 * 0.25, ASPEN_BASE.darkened(0.3))
	st.set_material(bark_mat)
	st.commit(mesh)

	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light_center := Vector3(0.0, h * 0.72, 0.0)
	for b in blobs.size():
		if lod == 1 and b >= blobs.size() - 2:
			continue
		if lod == 2 and b % 2 == 1:
			continue
		var grow: float = [1.0, 1.08, 1.2][lod]
		var c: Vector3 = blobs[b][0]
		var r: float = blobs[b][1] * grow
		_add_blob(st, c, Vector3(r, r * 0.8, r), 1 if lod == 0 else 0, ASPEN_LEAVES, ASPEN_LEAVES_TOP,
			light_center, h * 0.45, h)
	st.set_material(leaf_mat)
	st.commit(mesh)
	return mesh


## Shrub: a low cluster of leaf blobs, optionally with red berries.
func _shrub_mesh(seed_value: int, count: int, subdivisions: int, berries: bool, mat: Material) -> ArrayMesh:
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light_center := Vector3(0.0, 0.3, 0.0)
	var centers: Array[Vector3] = []
	for b in count:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 0.5)
		var r := rng.randf_range(0.42, 0.7)
		var c := Vector3(cos(a) * d, r * 0.75, sin(a) * d)
		centers.append(c)
		_add_blob(st, c, Vector3(r, r * 0.85, r), subdivisions, SHRUB_DARK, SHRUB_LIGHT, light_center, 0.0, 1.2)
	if berries:
		for i in 14:
			var c := centers[i % centers.size()]
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1)).normalized()
			_add_blob(st, c + dir * 0.5, Vector3.ONE * 0.045, 0, BERRY, BERRY.lightened(0.2), c, 0.0, 1.2)
	st.set_material(mat)
	return st.commit()


## Fern: arching fronds with alternating leaflets that shrink toward the tip.
func _fern_mesh(seed_value: int, fronds: int, mat: Material) -> ArrayMesh:
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 7
	for f in fronds:
		var a := TAU * float(f) / fronds + rng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var length := rng.randf_range(0.55, 0.9)
		var rise := rng.randf_range(0.35, 0.6)
		var n := (Vector3.UP * 0.8 + dir * 0.25).normalized()
		var spine: Array[Vector3] = []
		for i in segments + 1:
			var t := float(i) / segments
			spine.append(dir * length * t + Vector3.UP * rise * t * (1.7 - 1.4 * t))
		for i in segments:
			var t := float(i) / segments
			var p0 := spine[i]
			var p1 := spine[i + 1]
			var w := 0.13 * (1.0 - t * 0.75)
			var mid := p0.lerp(p1, 0.5)
			var base_c := FERN_BASE.lerp(FERN_TIP, t)
			var tip_c := base_c.lightened(0.12)
			for sgn in [1.0, -1.0]:
				var tip: Vector3 = mid + side * w * sgn + dir * w * 0.35 - Vector3.UP * w * 0.25
				_vertex(st, p0, n, base_c)
				_vertex(st, tip, n, tip_c)
				_vertex(st, p1, n, base_c)
	st.set_material(mat)
	return st.commit()


## Grass tuft: blades leaning outward, dark at the root and light at the tip.
## Colors are grey so each instance's color (the ground's) tints them.
func _grass_mesh(seed_value: int, blades: int, mat: Material) -> ArrayMesh:
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in blades:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var base := out * rng.randf_range(0.0, 0.14)
		var height := rng.randf_range(0.28, 0.55)
		var lean := rng.randf_range(0.15, 0.5)
		var w := rng.randf_range(0.017, 0.03)
		var mid := base + out * height * lean * 0.35 + Vector3.UP * height * 0.55
		var tip := base + out * height * lean + Vector3.UP * height
		var n := (Vector3.UP * 0.85 + out * 0.3).normalized()
		var c_base := Color(0.74, 0.74, 0.74)
		var c_mid := Color(0.93, 0.93, 0.93)
		var c_tip := Color(1.08, 1.08, 1.04)
		var b0 := base - side * w
		var b1 := base + side * w
		var m0 := mid - side * w * 0.7
		var m1 := mid + side * w * 0.7
		_vertex(st, b0, n, c_base)
		_vertex(st, m1, n, c_mid)
		_vertex(st, b1, n, c_base)
		_vertex(st, b0, n, c_base)
		_vertex(st, m0, n, c_mid)
		_vertex(st, m1, n, c_mid)
		_vertex(st, m0, n, c_mid)
		_vertex(st, tip, n, c_tip)
		_vertex(st, m1, n, c_mid)
	st.set_material(mat)
	return st.commit()


## Wildflowers: fireweed (tall pink spikes, the first plant back after a
## fire), lupine (purple spikes over star-shaped leaves) and arrowleaf
## balsamroot (yellow daisies over big arrow leaves).
func _flower_mesh(kind: String, seed_value: int, mat: Material) -> ArrayMesh:
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stems: int = {"fireweed": 4, "lupine": 5, "balsamroot": 5}[kind]
	for i in stems:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.0, 0.16)
		var height: float = {"fireweed": rng.randf_range(0.65, 1.0), "lupine": rng.randf_range(0.35, 0.55),
			"balsamroot": rng.randf_range(0.25, 0.45)}[kind]
		var lean := Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.08, 0.08))
		var top := base + Vector3.UP * height + lean
		_add_stem(st, base, top, 0.012)
		match kind:
			"fireweed":
				for f in 7:
					var t := 0.58 + 0.42 * float(f) / 6.0
					var c := Color("d4579a").lerp(Color("9c3a74"), float(f) / 6.0)
					_add_floret(st, base.lerp(top, t), 0.05 * (1.0 - 0.5 * float(f) / 6.0), c)
				for l in 4:
					var y := rng.randf_range(0.15, 0.5)
					_add_leaf(st, base.lerp(top, y), rng.randf() * TAU, 0.14, 0.025, STEM_GREEN)
			"lupine":
				for f in 8:
					var t := 0.5 + 0.5 * float(f) / 7.0
					var c := Color("6e58c4").lerp(Color("a891e8"), float(f) / 7.0)
					_add_floret(st, base.lerp(top, t), 0.035, c)
			"balsamroot":
				_add_daisy(st, top, 0.055, Color("f0bf2c"), Color("6b4a1f"))
	if kind == "lupine":
		for l in 4:
			var center := Vector3(rng.randf_range(-0.1, 0.1), 0.1, rng.randf_range(-0.1, 0.1))
			for k in 6:
				_add_leaf(st, center, TAU * k / 6.0 + rng.randf() * 0.3, 0.1, 0.02, Color("5d7f3e"))
	if kind == "balsamroot":
		for l in 5:
			_add_leaf(st, Vector3.ZERO, rng.randf() * TAU, 0.28, 0.08, Color("7f9a6a"), 0.55)
	st.set_material(mat)
	return st.commit()


## Two crossed thin quads from `a` to `b`.
func _add_stem(st: SurfaceTool, a: Vector3, b: Vector3, width: float) -> void:
	for side: Vector3 in [Vector3(width, 0, 0), Vector3(0, 0, width)]:
		var n := (Vector3.UP * 0.6 + side.normalized() * 0.4).normalized()
		_vertex(st, a - side, n, STEM_GREEN.darkened(0.2))
		_vertex(st, b + side * 0.5, n, STEM_GREEN)
		_vertex(st, a + side, n, STEM_GREEN.darkened(0.2))
		_vertex(st, a - side, n, STEM_GREEN.darkened(0.2))
		_vertex(st, b - side * 0.5, n, STEM_GREEN)
		_vertex(st, b + side * 0.5, n, STEM_GREEN)


## A small flower: two crossed diamonds.
func _add_floret(st: SurfaceTool, c: Vector3, size: float, color: Color) -> void:
	var up := Vector3.UP * size * 1.3
	for side: Vector3 in [Vector3(size, 0, 0), Vector3(0, 0, size)]:
		var n := (Vector3.UP * 0.5 + side.normalized() * 0.5).normalized()
		_vertex(st, c - side, n, color)
		_vertex(st, c + up, n, color.lightened(0.1))
		_vertex(st, c + side, n, color)
		_vertex(st, c - side, n, color)
		_vertex(st, c + side, n, color)
		_vertex(st, c - up, n, color.darkened(0.15))


## A thin pointed leaf from `base`, heading `angle` around the stem and
## rising by `rise` of its length.
func _add_leaf(st: SurfaceTool, base: Vector3, angle: float, length: float, width: float, color: Color,
		rise: float = 0.25) -> void:
	var dir := Vector3(cos(angle), rise, sin(angle)).normalized()
	var side := Vector3(-sin(angle), 0.0, cos(angle)) * width
	var tip := base + dir * length
	var mid := base + dir * length * 0.4
	var n := (Vector3.UP * 0.8 + dir * 0.2).normalized()
	_vertex(st, base, n, color.darkened(0.15))
	_vertex(st, mid + side, n, color)
	_vertex(st, tip, n, color.lightened(0.1))
	_vertex(st, base, n, color.darkened(0.15))
	_vertex(st, tip, n, color.lightened(0.1))
	_vertex(st, mid - side, n, color)


## A daisy head facing up and slightly out: a ring of petals around a center.
func _add_daisy(st: SurfaceTool, c: Vector3, radius: float, petal: Color, center: Color) -> void:
	var n := Vector3.UP
	for k in 10:
		var a0 := TAU * k / 10.0
		var a1 := a0 + TAU / 20.0
		var a2 := a0 - TAU / 20.0
		_vertex(st, c, n, petal.darkened(0.1))
		_vertex(st, c + Vector3(cos(a1), 0.0, sin(a1)) * radius * 0.45, n, petal)
		_vertex(st, c + Vector3(cos(a0), 0.08, sin(a0)) * radius, n, petal.lightened(0.1))
		_vertex(st, c, n, petal.darkened(0.1))
		_vertex(st, c + Vector3(cos(a0), 0.08, sin(a0)) * radius, n, petal.lightened(0.1))
		_vertex(st, c + Vector3(cos(a2), 0.0, sin(a2)) * radius * 0.45, n, petal)
	for k in 6:
		var a0 := TAU * k / 6.0
		var a1 := TAU * (k + 1) / 6.0
		var lift := Vector3.UP * 0.008
		_vertex(st, c + lift * 2.0, n, center)
		_vertex(st, c + lift + Vector3(cos(a1), 0.0, sin(a1)) * radius * 0.3, n, center)
		_vertex(st, c + lift + Vector3(cos(a0), 0.0, sin(a0)) * radius * 0.3, n, center)


## Ring of points around `center` across `axis`. side x other x axis winds
## the same way as the trunks, so the same triangle order faces outward.
func _ring(center: Vector3, axis: Vector3, radius: float, sides: int, jag: float = 0.0) -> Array[Vector3]:
	var side := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	side = (side - axis * side.dot(axis)).normalized()
	var other := side.cross(axis)
	var pts: Array[Vector3] = []
	for i in sides:
		var a := TAU * i / sides
		var r := radius * (1.0 + (rng.randf_range(-jag, jag) if jag > 0.0 else 0.0))
		pts.append(center + (side * cos(a) + other * sin(a)) * r)
	return pts


## Tube wall between two rings, colored by which way each vertex faces.
func _add_tube_wall(st: SurfaceTool, a: Array[Vector3], ca: Vector3, b: Array[Vector3], cb: Vector3) -> void:
	var n := a.size()
	for i in n:
		var j := (i + 1) % n
		var na0 := (a[i] - ca).normalized()
		var na1 := (a[j] - ca).normalized()
		var nb0 := (b[i] - cb).normalized()
		var nb1 := (b[j] - cb).normalized()
		_vertex(st, a[i], na0, _bark_color(na0))
		_vertex(st, b[j], nb1, _bark_color(nb1))
		_vertex(st, b[i], nb0, _bark_color(nb0))
		_vertex(st, a[i], na0, _bark_color(na0))
		_vertex(st, a[j], na1, _bark_color(na1))
		_vertex(st, b[j], nb1, _bark_color(nb1))


## Bark: mossy on top, dark underneath.
func _bark_color(normal: Vector3) -> Color:
	if normal.y > 0.55:
		return BARK_BROWN.lerp(MOSS, smoothstep(0.55, 0.85, normal.y))
	if normal.y < -0.3:
		return BARK_DARK
	return BARK_BROWN


## Flat cap over a ring. `facing_end` caps the far end of a tube, else the near end.
func _add_cap(st: SurfaceTool, ring: Array[Vector3], center: Vector3, normal: Vector3, color: Color, facing_end: bool) -> void:
	var n := ring.size()
	for i in n:
		var j := (i + 1) % n
		_vertex(st, center, normal, color.lightened(0.08))
		if facing_end:
			_vertex(st, ring[i], normal, color)
			_vertex(st, ring[j], normal, color)
		else:
			_vertex(st, ring[j], normal, color)
			_vertex(st, ring[i], normal, color)


## Fallen log lying along X, centered on the origin, with a broken thin end,
## a few branch stubs and, for some, an upturned root plate.
func _log_mesh(spec: Dictionary, lod: int, mat: Material) -> ArrayMesh:
	rng.seed = spec["seed"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length: float = spec["length"]
	var rings: int = [5, 3][lod]
	var sides: int = [9, 6][lod]
	var bend := rng.randf_range(-0.25, 0.25)
	var prev: Array[Vector3] = []
	var prev_c := Vector3.ZERO
	var first: Array[Vector3] = []
	var first_c := Vector3.ZERO
	for k in rings:
		var t := float(k) / (rings - 1)
		var c := Vector3(lerpf(-length * 0.5, length * 0.5, t), 0.0, sin(t * PI) * bend)
		var ring := _ring(c, Vector3.RIGHT, lerpf(spec["r0"], spec["r1"], t), sides, 0.06 if lod == 0 else 0.0)
		if k == 0:
			first = ring
			first_c = c
		else:
			_add_tube_wall(st, prev, prev_c, ring, c)
		prev = ring
		prev_c = c
	# Broken thin end: a jagged point.
	var tip := prev_c + Vector3(rng.randf_range(0.15, 0.4), rng.randf_range(-0.05, 0.08), 0.0)
	_add_cap(st, prev, tip, Vector3.RIGHT, CUT_WOOD.darkened(0.25), true)
	if spec["roots"]:
		_add_root_plate(st, first_c, float(spec["r0"]), sides)
	else:
		_add_cap(st, first, first_c - Vector3(0.05, 0, 0), Vector3.LEFT, CUT_WOOD, false)
	if lod == 0:
		for i in 4:
			var x := rng.randf_range(-length * 0.3, length * 0.4)
			var a := rng.randf_range(-PI * 0.2, PI * 1.2)
			var dir := Vector3(rng.randf_range(-0.2, 0.4), sin(a), cos(a)).normalized()
			var r := lerpf(spec["r0"], spec["r1"], inverse_lerp(-length * 0.5, length * 0.5, x))
			_add_stub(st, Vector3(x, 0.0, 0.0) + dir * r * 0.8, dir, rng.randf_range(0.3, 0.7), r * 0.18, BARK_DARK)
	st.set_material(mat)
	return st.commit()


## Upturned roots at the near end of a log: a jagged disc of earth and roots.
func _add_root_plate(st: SurfaceTool, center: Vector3, r0: float, sides: int) -> void:
	var outer: Array[Vector3] = []
	var points := sides * 2
	for i in points:
		var a := TAU * i / points
		var r := r0 * (3.0 if i % 2 == 0 else 2.0) * rng.randf_range(0.8, 1.15)
		outer.append(center + Vector3(-0.1, cos(a) * r, sin(a) * r))
	var face := center + Vector3(-0.25, 0.0, 0.0)
	var back := center + Vector3(0.15, 0.0, 0.0)
	for i in points:
		var j := (i + 1) % points
		# Earth face toward -X, wound clockwise seen from -X.
		_vertex(st, face, Vector3.LEFT, ROOT_EARTH.lightened(0.15))
		_vertex(st, outer[i], Vector3.LEFT, ROOT_EARTH)
		_vertex(st, outer[j], Vector3.LEFT, ROOT_EARTH)
		# Back of the plate, toward +X.
		_vertex(st, back, Vector3.RIGHT, BARK_DARK)
		_vertex(st, outer[j], Vector3.RIGHT, BARK_DARK)
		_vertex(st, outer[i], Vector3.RIGHT, BARK_DARK)


## Stump: a flared, jagged-topped short trunk, its broken top showing pale wood.
func _stump_mesh(seed_value: int, sides: int, mat: Material) -> ArrayMesh:
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_c := Vector3(0.0, -0.25, 0.0)
	var mid_c := Vector3(0.0, 0.15, 0.0)
	var top_c := Vector3(0.0, 0.55, 0.0)
	var base := _ring(base_c, Vector3.UP, 0.48, sides)
	var mid := _ring(mid_c, Vector3.UP, 0.36, sides)
	var top := _ring(top_c, Vector3.UP, 0.33, sides)
	for i in top.size():
		top[i].y += rng.randf_range(-0.12, 0.14)
	_add_tube_wall(st, base, base_c, mid, mid_c)
	_add_tube_wall(st, mid, mid_c, top, top_c)
	_add_cap(st, top, top_c + Vector3.UP * 0.02, Vector3.UP, CUT_WOOD, true)
	st.set_material(mat)
	return st.commit()
