extends SceneTree
## Generates game-ready Rocky Mountain conifers: a photo-scanned bark trunk
## (ambientCG Bark014) and crossed needle-branch cards arranged in whorls, with
## baked shading (darker inside and low in the crown) in the vertex colors.
## Each tree has three detail levels for Terrain3D's instancer:
##   LOD0 near (about 1,800 triangles), LOD1 mid, LOD2 far.
##
## Writes:
##   art/textures/foliage/conifer_branch.png   needle-branch card, painted here
##   art/models/materials/conifer_bark.tres, conifer_foliage.tres
##   art/models/generated/conifer_<species>.tscn
##
## Run from the repo root (after pack_terrain_textures.gd and an import):
##   godot --headless --path . -s scripts/tools/generate_conifers.gd
## then import again so the branch texture is compressed.

const BRANCH_TEXTURE := "res://art/textures/foliage/conifer_branch.png"
const BARK_ALBEDO := "res://art/textures/trees/Bark014_alb_ht.png"
const BARK_NORMAL := "res://art/textures/trees/Bark014_nrm_rgh.png"
const FOLIAGE_SHADER := "res://art/shaders/conifer_foliage.gdshader"
const MATERIAL_DIR := "res://art/models/materials/"
const OUT_DIR := "res://art/models/generated/"

## Branch card texture: twig along the middle, base at the left.
const TEX_W := 512
const TEX_H := 256
const SUPERSAMPLE := 4

## crown: "cone" (spruce, fir) or "top" (lodgepole pine, bare lower trunk).
## tint: needle color multiplier; bark_v: bark texture repeats per meter.
const SPECIES: Array[Dictionary] = [
	{"name": "spruce_a", "height": 19.0, "crown_base": 0.05, "crown_radius": 3.3, "trunk_radius": 0.3,
		"whorl": 0.4, "per_whorl": 6, "droop": 30.0, "crown": "cone", "tint": Color(0.82, 0.92, 0.95), "seed": 101},
	{"name": "spruce_b", "height": 15.0, "crown_base": 0.04, "crown_radius": 2.9, "trunk_radius": 0.24,
		"whorl": 0.38, "per_whorl": 6, "droop": 26.0, "crown": "cone", "tint": Color(0.86, 0.95, 0.92), "seed": 202},
	{"name": "fir_a", "height": 13.0, "crown_base": 0.04, "crown_radius": 1.9, "trunk_radius": 0.2,
		"whorl": 0.34, "per_whorl": 6, "droop": 14.0, "crown": "cone", "tint": Color(0.78, 0.9, 0.8), "seed": 303},
	{"name": "lodgepole_a", "height": 21.0, "crown_base": 0.5, "crown_radius": 2.0, "trunk_radius": 0.24,
		"whorl": 0.36, "per_whorl": 6, "droop": 5.0, "crown": "top", "tint": Color(1.0, 1.05, 0.82), "seed": 404},
	{"name": "sapling_a", "height": 3.4, "crown_base": 0.03, "crown_radius": 1.15, "trunk_radius": 0.05,
		"whorl": 0.26, "per_whorl": 4, "droop": 10.0, "crown": "cone", "tint": Color(0.9, 1.0, 0.85), "seed": 505},
]

## Per LOD: whorl spacing multiplier, card segments, flat and upright (cross)
## cards, card width multiplier, trunk sides. The far level keeps only upright
## cards: flat ones vanish edge-on, which made distant trees look like poles.
const LODS: Array[Dictionary] = [
	{"whorl": 1.0, "segments": 2, "flat": true, "cross": true, "width": 1.0, "sides": 8},
	{"whorl": 2.0, "segments": 1, "flat": true, "cross": true, "width": 1.25, "sides": 6},
	{"whorl": 3.0, "segments": 1, "flat": false, "cross": true, "width": 1.7, "sides": 4},
]

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/textures/foliage/"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MATERIAL_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	if not FileAccess.file_exists(BRANCH_TEXTURE) or "--repaint" in OS.get_cmdline_user_args():
		_paint_branch_texture()
		print("painted ", BRANCH_TEXTURE, " - run an import, then run this tool again")
		quit()
		return
	var bark := _bark_material()
	var foliage := _foliage_material()
	for species in SPECIES:
		var scene := _build_tree(species, bark, foliage)
		var err := ResourceSaver.save(scene, OUT_DIR + "conifer_%s.tscn" % species["name"])
		print("conifer_%s: %s" % [species["name"], error_string(err)])
	quit()


# --- Branch texture ---------------------------------------------------------------

func _paint_branch_texture() -> void:
	rng.seed = 7
	var w := TEX_W * SUPERSAMPLE
	var h := TEX_H * SUPERSAMPLE
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.1, 0.16, 0.1, 0.0))
	var s := float(SUPERSAMPLE)
	var twig := Color(0.24, 0.17, 0.11)
	# Main twig with a gentle wave, base at the left edge.
	var main: PackedVector2Array = []
	for i in 41:
		var t := i / 40.0
		main.append(Vector2(lerpf(6.0, 500.0, t), 128.0 + sin(t * 5.0) * 4.0) * s)
	# Side twigs fan forward, alternating sides, shorter toward the tip.
	var twigs: Array[PackedVector2Array] = [main]
	var along := 26.0
	var side := 1.0
	while along < 470.0:
		var t := along / 500.0
		var base := main[int(t * 40.0)]
		var length := lerpf(128.0, 26.0, t) * rng.randf_range(0.85, 1.1) * s
		var angle := deg_to_rad(rng.randf_range(44.0, 60.0)) * side
		var dir := Vector2(cos(angle), sin(angle))
		var pts: PackedVector2Array = []
		for k in 9:
			var u := k / 8.0
			# Curve slightly back toward the main direction.
			var d := dir.lerp(Vector2.RIGHT, u * 0.35).normalized()
			pts.append(base + d * length * u)
		twigs.append(pts)
		along += rng.randf_range(15.0, 22.0)
		side = -side
	# Twigs first, then needles over them.
	for pts in twigs:
		for k in range(1, pts.size()):
			var wid := lerpf(2.4, 1.0, float(k) / pts.size()) * s * (1.4 if pts == main else 1.0)
			_stroke(img, pts[k - 1], pts[k], wid, twig)
	for pts in twigs:
		var total := 0.0
		for k in range(1, pts.size()):
			total += pts[k].distance_to(pts[k - 1])
		var step := 1.9 * s
		var d := 0.0
		while d < total:
			var p := _along(pts, d)
			var ahead := _along(pts, minf(d + step, total))
			var dir := (ahead - p).normalized() if ahead != p else Vector2.RIGHT
			var tip_t := d / total
			for n in 2:
				var sgn := 1.0 if n == 0 else -1.0
				var ang := deg_to_rad(rng.randf_range(35.0, 70.0)) * sgn
				var nd := dir.rotated(ang)
				var nl := rng.randf_range(11.0, 17.0) * s * lerpf(1.0, 0.75, tip_t)
				# Older needles are darker and bluer; new growth near the tips is
				# lighter and yellower.
				var c := Color(0.13, 0.22, 0.15).lerp(Color(0.33, 0.45, 0.2), pow(tip_t, 2.0) * 0.8)
				c = c.lerp(Color(0.1, 0.17, 0.16), rng.randf() * 0.5)
				c = c * rng.randf_range(0.85, 1.15)
				c.a = 1.0
				_stroke(img, p, p + nd * nl, 1.35 * s, c)
			d += step * rng.randf_range(0.8, 1.2)
	img.resize(TEX_W, TEX_H, Image.INTERPOLATE_LANCZOS)
	# Spread needle color into the transparent area so mipmaps don't pick up a dark fringe.
	img.fix_alpha_edges()
	img.save_png(ProjectSettings.globalize_path(BRANCH_TEXTURE))
	var f := FileAccess.open(ProjectSettings.globalize_path(BRANCH_TEXTURE + ".import"), FileAccess.WRITE)
	f.store_string("""[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=true
mipmaps/generate=true
mipmaps/preserve_alpha_test_coverage=true
mipmaps/alpha_test_threshold=0.45
detect_3d/compress_to=0
""")


## Point a distance `d` along a polyline.
func _along(pts: PackedVector2Array, d: float) -> Vector2:
	for k in range(1, pts.size()):
		var seg := pts[k].distance_to(pts[k - 1])
		if d <= seg:
			return pts[k - 1].lerp(pts[k], d / maxf(seg, 0.0001))
		d -= seg
	return pts[pts.size() - 1]


## Opaque round-ended line. The supersampled image is shrunk afterwards, which
## anti-aliases the edges.
func _stroke(img: Image, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var r := width * 0.5
	var lo := Vector2i(floori(minf(a.x, b.x) - r), floori(minf(a.y, b.y) - r))
	var hi := Vector2i(ceili(maxf(a.x, b.x) + r), ceili(maxf(a.y, b.y) + r))
	lo = lo.clamp(Vector2i.ZERO, Vector2i(img.get_width() - 1, img.get_height() - 1))
	hi = hi.clamp(Vector2i.ZERO, Vector2i(img.get_width() - 1, img.get_height() - 1))
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.0001)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			if p.distance_squared_to(a + ab * t) <= r * r:
				img.set_pixel(x, y, color)


# --- Materials -----------------------------------------------------------------

func _bark_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "conifer_bark"
	mat.albedo_texture = load(BARK_ALBEDO)
	mat.normal_enabled = true
	mat.normal_texture = load(BARK_NORMAL)
	mat.roughness_texture = load(BARK_NORMAL)
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	mat.vertex_color_use_as_albedo = true
	var path := MATERIAL_DIR + "conifer_bark.tres"
	ResourceSaver.save(mat, path)
	mat.take_over_path(path)
	return mat


func _foliage_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = "conifer_foliage"
	mat.shader = load(FOLIAGE_SHADER)
	mat.set_shader_parameter("branch_texture", load(BRANCH_TEXTURE))
	var path := MATERIAL_DIR + "conifer_foliage.tres"
	ResourceSaver.save(mat, path)
	mat.take_over_path(path)
	return mat


# --- Tree meshes -----------------------------------------------------------------

func _build_tree(species: Dictionary, bark: Material, foliage: Material) -> PackedScene:
	var root := Node3D.new()
	root.name = "Conifer_%s" % species["name"]
	for lod in LODS.size():
		var mi := MeshInstance3D.new()
		mi.name = "TreeLOD%d" % lod
		mi.mesh = _tree_mesh(species, LODS[lod], bark, foliage)
		root.add_child(mi)
		mi.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


func _tree_mesh(species: Dictionary, lod: Dictionary, bark: Material, foliage: Material) -> ArrayMesh:
	# Same seed for every LOD, so the far versions keep the near one's shape.
	rng.seed = species["seed"]
	var height: float = species["height"]
	var lean := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * height * 0.006
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_trunk(trunk, species, lod["sides"], lean)
	var cards := SurfaceTool.new()
	cards.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_crown(cards, species, lod, lean)
	trunk.generate_tangents()
	cards.generate_tangents()
	var mesh := trunk.commit()
	mesh.surface_set_material(0, bark)
	cards.commit(mesh)
	mesh.surface_set_material(1, foliage)
	return mesh


## Trunk center at height y: a slight lean that grows toward the top.
func _axis(y: float, height: float, lean: Vector2) -> Vector3:
	var t := y / height
	return Vector3(lean.x * t * t, y, lean.y * t * t)


func _trunk_radius(species: Dictionary, y: float) -> float:
	var height: float = species["height"]
	var r0: float = species["trunk_radius"]
	var t := clampf(y / height, 0.0, 1.0)
	# Taper to a point, with a flared base.
	return r0 * pow(1.0 - t, 1.1) + r0 * 0.45 * exp(-maxf(y, 0.0) * 2.5) + 0.01


func _add_trunk(st: SurfaceTool, species: Dictionary, sides: int, lean: Vector2) -> void:
	var height: float = species["height"]
	var rings := maxi(3, int(height / 1.4)) if sides > 4 else 3
	var circumference := TAU * float(species["trunk_radius"])
	var u_repeats := maxf(1.0, roundf(circumference / 0.8))
	var ys: PackedFloat32Array = []
	for i in rings + 1:
		ys.append(lerpf(-0.5, height * 0.97, pow(float(i) / rings, 1.15)))
	for i in rings:
		for k in sides:
			var quad: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for corner in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var y := ys[corner[0]]
				var a := TAU * float(corner[1]) / sides
				var n := Vector3(cos(a), 0.0, sin(a))
				quad.append(_axis(y, height, lean) + n * _trunk_radius(species, y))
				normals.append(n)
				uvs.append(Vector2(float(corner[1]) / sides * u_repeats, -y * 0.9))
			# Clockwise seen from outside: Godot's front face.
			for idx in [0, 1, 2, 0, 2, 3]:
				var y := quad[idx].y
				# The bark photo is pale: darken it, more at the base and inside the crown.
				var in_crown := y > float(species["height"]) * float(species["crown_base"]) + 0.5
				var shade := lerpf(0.28, 0.45, clampf(y / 1.5, 0.0, 1.0)) * (0.7 if in_crown else 1.0)
				st.set_color(Color(shade, shade, shade))
				st.set_normal(normals[idx])
				st.set_uv(uvs[idx])
				st.add_vertex(quad[idx])


## Crown radius at height y, before per-branch randomness.
func _crown_radius(species: Dictionary, y: float) -> float:
	var height: float = species["height"]
	var base: float = height * float(species["crown_base"])
	var t := clampf((y - base) / (height - base), 0.0, 1.0)
	var r: float = species["crown_radius"]
	if species["crown"] == "top":
		return r * pow(1.0 - t, 0.75) * lerpf(0.55, 1.0, smoothstep(0.0, 0.35, t))
	return r * pow(1.0 - t, 0.9)


func _add_crown(st: SurfaceTool, species: Dictionary, lod: Dictionary, lean: Vector2) -> void:
	var height: float = species["height"]
	var spacing: float = species["whorl"] * float(lod["whorl"])
	var y: float = height * float(species["crown_base"])
	var top := height - spacing * 0.6
	var per_whorl: int = species["per_whorl"]
	var tint: Color = species["tint"]
	var offset := rng.randf() * TAU
	while y < top:
		var count := per_whorl if lod["whorl"] < 1.5 else per_whorl + 1
		offset += rng.randf_range(0.6, 1.4)
		for i in count:
			var az := offset + TAU * i / count + rng.randf_range(-0.3, 0.3)
			var length := maxf(_crown_radius(species, y) * rng.randf_range(0.82, 1.12), 0.28)
			# Far LODs stand in for several whorls each, so their branches are bigger.
			length *= lerpf(1.0, 1.12, (float(lod["whorl"]) - 1.0) / 3.0)
			_add_branch(st, species, lod, lean, y + rng.randf_range(-0.08, 0.08) * spacing, az, length, tint)
		y += spacing * rng.randf_range(0.85, 1.15)
	# Leader: a short upright tuft at the very top.
	for i in 2:
		var leader_y := top
		var az := offset + PI * 0.5 * i
		_add_card(st, species, [_axis(leader_y, height, lean), _axis(height, height, lean) + Vector3(0, 0.15, 0)],
			Vector3(cos(az), 0.0, sin(az)), minf(float(species["whorl"]) * 1.6, 0.6), lean, tint)


func _add_branch(st: SurfaceTool, species: Dictionary, lod: Dictionary, lean: Vector2, y: float,
		az: float, length: float, tint: Color) -> void:
	var height: float = species["height"]
	var t := clampf(y / height, 0.0, 1.0)
	var horizontal := Vector3(cos(az), 0.0, sin(az))
	# Low branches droop more; tips turn back up.
	var droop := deg_to_rad(float(species["droop"]) * lerpf(1.0, 0.25, t) + rng.randf_range(-6.0, 6.0))
	var start := _axis(y, height, lean) + horizontal * _trunk_radius(species, y) * 0.7
	var pts: Array[Vector3] = [start]
	var segments: int = lod["segments"]
	if segments == 1:
		var d := horizontal.rotated(horizontal.cross(Vector3.UP).normalized(), -droop * 0.7)
		pts.append(start + d * length)
	else:
		var d0 := horizontal.rotated(horizontal.cross(Vector3.UP).normalized(), -droop)
		var d1 := horizontal.rotated(horizontal.cross(Vector3.UP).normalized(), -droop + deg_to_rad(20.0))
		pts.append(start + d0 * length * 0.55)
		pts.append(pts[1] + d1 * length * 0.45)
	var width := length * 0.72 * float(lod["width"])
	var roll := rng.randf_range(-0.35, 0.35)
	var flat_side := horizontal.cross(Vector3.UP).normalized().rotated(horizontal, roll)
	if lod["flat"]:
		_add_card(st, species, pts, flat_side, width, lean, tint)
	if lod["cross"]:
		var cross_side := flat_side.rotated(horizontal, PI * 0.5 + rng.randf_range(-0.3, 0.3))
		var shorter: Array[Vector3] = []
		for p in pts:
			shorter.append(start + (p - start) * 0.8)
		_add_card(st, species, shorter, cross_side, width * (0.75 if lod["flat"] else 1.0), lean, tint)


## One card along `pts` (base to tip), `width` wide in the `side` direction.
func _add_card(st: SurfaceTool, species: Dictionary, pts: Array, side: Vector3, width: float,
		lean: Vector2, tint: Color) -> void:
	var height: float = species["height"]
	var n := pts.size()
	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var colors: Array[Color] = []
	var normals: Array[Vector3] = []
	for k in n:
		var u := float(k) / (n - 1)
		# Narrow at the trunk so cards don't poke through it.
		var half := width * 0.5 * lerpf(0.45, 1.0, minf(u * 2.0, 1.0))
		var p: Vector3 = pts[k]
		for v in [0.0, 1.0]:
			var q: Vector3 = p + side * half * (float(v) * 2.0 - 1.0)
			verts.append(q)
			uvs.append(Vector2(u, v))
			var axis := _axis(q.y, height, lean)
			var out := Vector3(q.x - axis.x, 0.0, q.z - axis.z)
			var reach := out.length() / maxf(_crown_radius(species, q.y) + 0.3, 0.3)
			# Rounded crown normals: outward and a little up.
			normals.append((out.normalized() * 0.8 + Vector3.UP * 0.45).normalized() if out.length() > 0.01 else Vector3.UP)
			# Baked light: dark deep inside the crown and low on the tree.
			var ao := lerpf(0.38, 1.0, clampf(reach, 0.0, 1.0)) * lerpf(0.72, 1.0, clampf(q.y / height, 0.0, 1.0))
			colors.append(Color(tint.r * ao, tint.g * ao, tint.b * ao))
	for k in n - 1:
		var a := k * 2
		for idx in [a, a + 1, a + 3, a, a + 3, a + 2]:
			st.set_color(colors[idx])
			st.set_normal(normals[idx])
			st.set_uv(uvs[idx])
			st.add_vertex(verts[idx])
