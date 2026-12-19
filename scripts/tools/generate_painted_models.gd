extends SceneTree
## Builds the painterly-style trees and burned snag: bold, simple silhouettes
## made of stacked, jagged cone tiers in flat vertex colors, lit by the
## painterly shaders. Each model keeps the name, size and detail levels of the
## realistic model it replaces, so art_style.gd can swap one for the other.
##
## Writes:
##   art/models/materials/painterly_{foliage,trunk,snag}.tres
##   art/models/painterly/conifer_<species>.tscn, burned_snag.tscn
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

var rng := RandomNumberGenerator.new()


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
	quit()


func _save(root: Node3D, model_name: String) -> void:
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	print("%s: %s" % [model_name, error_string(ResourceSaver.save(packed, OUT_DIR + model_name + ".tscn"))])


func _material(material_name: String, shader_path: String, sway: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = material_name
	mat.shader = load(shader_path)
	mat.set_shader_parameter("wind_sway", sway)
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
