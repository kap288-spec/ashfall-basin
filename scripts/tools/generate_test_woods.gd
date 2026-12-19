extends SceneTree
## Generates the 1 km "test woods" zone for milestone 2: a small valley with a
## creek, a trail loop, a footbridge, forest, a burned ridge, a talus slope
## and a snowy peak, so every footstep surface can be tried.
##
## Writes:
##   scenes/zones/test_woods/terrain_data/      Terrain3D regions and instances
##   scenes/zones/test_woods/terrain_material.tres
##   scenes/zones/test_woods/test_woods_generated.tscn  terrain, creek, trail,
##       footbridge, colliders, spawn point and boundary walls
##   scenes/zones/test_woods/{tree,rock}_collision.res
##   scenes/zones/shared/terrain_assets.tres     textures and instanced meshes
##   art/models/generated/burned_snag.tscn       dead tree for the burn
##
## Run from the repo root (after pack_terrain_textures.gd and an import):
##   godot --headless --path . -s scripts/tools/generate_test_woods.gd
##
## Coordinates: x is east, -z is north, 1 terrain pixel = 1 m.

const SIZE := 1024
const HALF := 512
const ZONE_DIR := "res://scenes/zones/test_woods/"
const DATA_DIR := ZONE_DIR + "terrain_data"
const ASSETS_PATH := "res://scenes/zones/shared/terrain_assets.tres"
const SNAG_PATH := "res://art/models/generated/burned_snag.tscn"

const CREEK_START_Z := -280.0
const WATER_BELOW_BANK := 0.35
const CHANNEL_DEPTH := 1.0
const SNOW_LINE := 108.0
const TREE_LINE := 100.0
const TRAILHEAD := Vector2(40.0, 372.0)

## Terrain texture IDs. Surface.TERRAIN_TEXTURE_SURFACES maps them to footstep
## surfaces, so keep the two in the same order.
enum Tex { GRASS, DIRT, GRAVEL, ROCK, ASH, SNOW, CREEK_BED, FOREST_FLOOR }

## [ambientCG asset, uv scale (repeats per meter), detiling rotation, tint] per Tex.
const TEXTURE_SETS: Array = [
	["Grass003", 0.45, 0.5, Color(0.92, 0.95, 0.85)],
	["Ground071", 0.5, 0.3, Color(0.85, 0.83, 0.8)],
	["Gravel022", 0.35, 0.5, Color(0.78, 0.76, 0.72)],
	["Rock030", 0.14, 0.15, Color(0.95, 0.95, 0.95)],
	["Ground038", 0.45, 0.5, Color(0.62, 0.6, 0.58)],
	["Snow010A", 0.25, 0.5, Color(1.0, 1.0, 1.0)],
	["Gravel020", 0.6, 0.5, Color(0.85, 0.85, 0.82)],
	["Ground082S", 0.45, 0.5, Color(0.52, 0.55, 0.6)],
]
## Reach, in meters, of the soft edge between two textures.
const BLEND_RADIUS := 1

## [scene in art/models/generated/, min scale, max scale, weight, trunk radius
## at full scale]. The trees are real size (13 to 21 m), from generate_conifers.gd.
const TREES: Array = [
	["conifer_spruce_a", 0.8, 1.15, 3.0, 0.3],
	["conifer_spruce_b", 0.8, 1.2, 3.0, 0.24],
	["conifer_fir_a", 0.8, 1.25, 2.5, 0.2],
	["conifer_lodgepole_a", 0.8, 1.1, 2.5, 0.24],
	["conifer_sapling_a", 0.6, 1.5, 1.5, 0.05],
]
## Boulders from generate_rocks.gd, about 2 m across at scale 1.
const ROCKS: Array[String] = ["rock_boulder", "rock_slab", "rock_block", "rock_tall"]
## Detail level switch distances in meters: [LOD0 to LOD1, LOD1 to LOD2, cull].
const TREE_LODS: Array[float] = [40.0, 130.0, 650.0]
const ROCK_LODS: Array[float] = [30.0, 90.0, 400.0]

## Trail loop control points, starting and ending at the trailhead.
const TRAIL_POINTS: Array[Vector2] = [
	Vector2(40, 360), Vector2(55, 250), Vector2(30, 140), Vector2(-10, 40), Vector2(-46, 2),
	Vector2(-90, -20), Vector2(-200, -80), Vector2(-290, -150), Vector2(-250, -260),
	Vector2(-160, -330), Vector2(-90, -370), Vector2(20, -380), Vector2(130, -330),
	Vector2(230, -220), Vector2(280, -90), Vector2(250, 40), Vector2(170, 170), Vector2(100, 300),
]

var rng := RandomNumberGenerator.new()
var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var ridges := FastNoiseLite.new()
var patches := FastNoiseLite.new()
var forest := FastNoiseLite.new()

var heights := PackedFloat32Array()
var creek_dist := PackedFloat32Array()
var trail_dist := PackedFloat32Array()
var creek_profile := PackedFloat32Array() ## Bank height along the creek, one per z row.
var trail := PackedVector2Array() ## Dense trail points, about 0.5 m apart.

var scene_root: Node3D


func _initialize() -> void:
	rng.seed = 20260620
	_setup_noise()
	_build_trail()
	print("trail length: %d m" % int(_trail_length()))
	_build_heights()
	print("heights done")
	# Terrain3D only initializes inside a 3D world, which the root joins after
	# _initialize() returns.
	await process_frame
	_build_scene()
	quit()


# --- Shape of the land ------------------------------------------------------------

func _setup_noise() -> void:
	hills.seed = 11
	hills.frequency = 1.0 / 260.0
	hills.fractal_octaves = 4
	detail.seed = 12
	detail.frequency = 1.0 / 35.0
	detail.fractal_octaves = 2
	ridges.seed = 13
	ridges.frequency = 1.0 / 90.0
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	patches.seed = 14
	patches.frequency = 1.0 / 70.0
	patches.fractal_octaves = 3
	forest.seed = 21
	forest.frequency = 1.0 / 120.0
	forest.fractal_octaves = 3


static func creek_x(z: float) -> float:
	return -60.0 + 38.0 * sin(z / 120.0) + 14.0 * sin(z / 43.0 + 1.3)


static func creek_slope(z: float) -> float:
	return 38.0 / 120.0 * cos(z / 120.0) + 14.0 / 43.0 * cos(z / 43.0 + 1.3)


static func _gauss(x: float, z: float, cx: float, cz: float, sx: float, sz: float) -> float:
	return exp(-((x - cx) * (x - cx) / (2.0 * sx * sx) + (z - cz) * (z - cz) / (2.0 * sz * sz)))


## Height before the creek is carved.
func _base_height(x: float, z: float) -> float:
	var h := 18.0 - z * 0.018 # Valley floor tilts down to the south.
	h += hills.get_noise_2d(x, z) * 14.0
	h += detail.get_noise_2d(x, z) * 1.2
	# Rim around the valley, steeper and closer on the west for the talus slope.
	var west := clampf((-x - 200.0) / 150.0, 0.0, 1.0) * 50.0
	var r := pow(pow(absf(x), 4.0) + pow(absf(z), 4.0), 0.25)
	var rim := smoothstep(330.0 - west, 505.0, r)
	h += pow(rim, 1.6) * 95.0 + ridges.get_noise_2d(x, z) * rim * 25.0
	# Snowy peaks to the north and the burned ridge to the east.
	h += 120.0 * _gauss(x, z, -140.0, -430.0, 110.0, 110.0)
	h += 90.0 * _gauss(x, z, 180.0, -470.0, 90.0, 90.0)
	h += 28.0 * _gauss(x, z, 300.0, -100.0, 60.0, 160.0)
	return h


func _build_heights() -> void:
	# Creek bank height along the creek: never rises downstream, so the water
	# always runs downhill. Where a hill crosses its path, this cuts a gorge.
	creek_profile.resize(SIZE)
	var bank := INF
	for row in SIZE:
		var z := float(row - HALF)
		if z >= CREEK_START_Z:
			bank = minf(bank - 0.004, _base_height(creek_x(z), z))
		creek_profile[row] = bank
	var start_row := int(CREEK_START_Z) + HALF
	for row in start_row:
		creek_profile[row] = creek_profile[start_row]

	heights.resize(SIZE * SIZE)
	creek_dist.resize(SIZE * SIZE)
	var pad_h := _base_height(TRAILHEAD.x, TRAILHEAD.y)
	for row in SIZE:
		var z := float(row - HALF)
		var cx := creek_x(z)
		var stretch := sqrt(1.0 + pow(creek_slope(z), 2.0))
		var source := smoothstep(CREEK_START_Z - 40.0, CREEK_START_Z + 20.0, z)
		var channel_in := smoothstep(CREEK_START_Z, CREEK_START_Z + 30.0, z)
		for col in SIZE:
			var x := float(col - HALF)
			var idx := row * SIZE + col
			var h := _base_height(x, z)
			var d := absf(x - cx) / stretch
			creek_dist[idx] = d if z >= CREEK_START_Z - 40.0 else INF
			h = lerpf(h, creek_profile[row], (1.0 - smoothstep(5.0, 45.0, d)) * source)
			h -= CHANNEL_DEPTH * (1.0 - smoothstep(1.5, 4.0, d)) * channel_in
			# Flatten the trailhead pad.
			var pad := Vector2((x - TRAILHEAD.x) / 14.0, (z - TRAILHEAD.y) / 20.0).length()
			h = lerpf(pad_h, h, smoothstep(0.8, 1.6, pad))
			heights[idx] = h


func height_at(x: float, z: float) -> float:
	var col := clampi(roundi(x) + HALF, 0, SIZE - 1)
	var row := clampi(roundi(z) + HALF, 0, SIZE - 1)
	return heights[row * SIZE + col]


func water_level(z: float) -> float:
	return creek_profile[clampi(roundi(z) + HALF, 0, SIZE - 1)] - WATER_BELOW_BANK


func _slope_deg(col: int, row: int) -> float:
	var c0 := clampi(col - 1, 0, SIZE - 1)
	var c1 := clampi(col + 1, 0, SIZE - 1)
	var r0 := clampi(row - 1, 0, SIZE - 1)
	var r1 := clampi(row + 1, 0, SIZE - 1)
	var gx := (heights[row * SIZE + c1] - heights[row * SIZE + c0]) / float(c1 - c0)
	var gz := (heights[r1 * SIZE + col] - heights[r0 * SIZE + col]) / float(r1 - r0)
	return rad_to_deg(atan(sqrt(gx * gx + gz * gz)))


func _burn(x: float, z: float) -> float:
	var e := Vector2((x - 255.0) / 150.0, (z + 100.0) / 190.0).length()
	return 1.0 - smoothstep(0.85, 1.05, e + patches.get_noise_2d(x, z) * 0.25)


func _meadow(x: float, z: float) -> float:
	var e := Vector2((x - 40.0) / 130.0, (z - 230.0) / 150.0).length()
	return 1.0 - smoothstep(0.8, 1.1, e + patches.get_noise_2d(x + 500.0, z) * 0.2)


## Chance, 0 to 1, that a tree grows here (before trail, creek and slope rules).
func _forest_density(x: float, z: float, h: float) -> float:
	var density := smoothstep(-0.25, 0.35, forest.get_noise_2d(x, z))
	density *= 1.0 - _meadow(x, z) * 0.93
	density *= 1.0 - smoothstep(TREE_LINE - 20.0, TREE_LINE, h) * 0.8
	return density


# --- Trail -------------------------------------------------------------------------

func _build_trail() -> void:
	var pts := TRAIL_POINTS.duplicate()
	var n := pts.size()
	for i in n:
		var p0: Vector2 = pts[(i - 1 + n) % n]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n]
		var steps := int(p1.distance_to(p2) / 0.5)
		for s in steps:
			var t := float(s) / steps
			trail.append(_catmull_rom(p0, p1, p2, p3, t))
	trail_dist.resize(SIZE * SIZE)
	trail_dist.fill(INF)
	for p in trail:
		var c := roundi(p.x) + HALF
		var r := roundi(p.y) + HALF
		for dr in range(-6, 7):
			for dc in range(-6, 7):
				var cc := c + dc
				var rr := r + dr
				if cc < 0 or rr < 0 or cc >= SIZE or rr >= SIZE:
					continue
				var d := Vector2(cc - HALF, rr - HALF).distance_to(p)
				var idx := rr * SIZE + cc
				trail_dist[idx] = minf(trail_dist[idx], d)


static func _catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _trail_length() -> float:
	var total := 0.0
	for i in range(1, trail.size()):
		total += trail[i].distance_to(trail[i - 1])
	return total


# --- Terrain maps -------------------------------------------------------------

func _texture_at(col: int, row: int) -> Tex:
	var x := float(col - HALF)
	var z := float(row - HALF)
	var idx := row * SIZE + col
	var h := heights[idx]
	var slope := _slope_deg(col, row)
	var d := creek_dist[idx]
	if d < 3.0 and z > CREEK_START_Z + 5.0:
		return Tex.CREEK_BED
	if trail_dist[idx] < 1.2 + detail.get_noise_2d(x * 3.0, z * 3.0) * 0.3:
		return Tex.DIRT
	if Vector2((x - TRAILHEAD.x) / 14.0, (z - TRAILHEAD.y) / 20.0).length() < 1.0:
		return Tex.GRAVEL
	if slope > 38.0:
		return Tex.ROCK
	if h > SNOW_LINE + patches.get_noise_2d(x, z) * 8.0:
		return Tex.SNOW
	if slope > 30.0:
		return Tex.ROCK
	if _burn(x, z) > 0.5:
		return Tex.ASH
	if d < 8.5 and (d < 3.0 or patches.get_noise_2d(x * 2.0, z * 2.0) > 0.1):
		return Tex.GRAVEL
	# Needle litter under the trees, with a ragged edge.
	if _forest_density(x, z, h) + detail.get_noise_2d(x * 4.0, z * 4.0) * 0.25 > 0.6:
		return Tex.FOREST_FLOOR
	return Tex.GRASS


func _build_maps() -> Array[Image]:
	var height_img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var control_img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var color_img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var classes := PackedByteArray()
	classes.resize(SIZE * SIZE)
	for row in SIZE:
		for col in SIZE:
			classes[row * SIZE + col] = _texture_at(col, row)
	for row in SIZE:
		for col in SIZE:
			var idx := row * SIZE + col
			height_img.set_pixel(col, row, Color(heights[idx], 0.0, 0.0, 1.0))
			var tex: int = classes[idx]
			var walkable := _slope_deg(col, row) < 40.0 and tex != Tex.CREEK_BED
			var ctrl: int = _blend_bits(classes, col, row) | Terrain3DUtil.enc_nav(walkable)
			control_img.set_pixel(col, row, Color(Terrain3DUtil.as_float(ctrl), 0.0, 0.0, 1.0))
			# Gentle color variation so large areas don't look flat.
			var x := float(col - HALF)
			var z := float(row - HALF)
			var v := patches.get_noise_2d(x * 0.5, z * 0.5)
			var tint := Color(1.0 + v * 0.06, 1.0 + v * 0.03, 1.0 - v * 0.05, 0.5)
			if tex == Tex.GRASS:
				# Sunny meadows are a little drier and more golden.
				tint = tint.lerp(Color(1.06, 1.02, 0.86, 0.5), _meadow(x, z) * 0.5)
			color_img.set_pixel(col, row, tint)
	return [height_img, control_img, color_img]


## Control map texture bits for one pixel: its own texture as the base, and the
## most common other texture within BLEND_RADIUS as an overlay, so neighbors
## fade into each other instead of meeting at hard pixel steps.
func _blend_bits(classes: PackedByteArray, col: int, row: int) -> int:
	var own: int = classes[row * SIZE + col]
	var counts := PackedInt32Array()
	counts.resize(Tex.size())
	var total := 0
	for dz in range(-BLEND_RADIUS, BLEND_RADIUS + 1):
		var r := clampi(row + dz, 0, SIZE - 1)
		for dx in range(-BLEND_RADIUS, BLEND_RADIUS + 1):
			var c := clampi(col + dx, 0, SIZE - 1)
			counts[classes[r * SIZE + c]] += 1
			total += 1
	if counts[own] == total:
		return Terrain3DUtil.enc_base(own)
	var other := -1
	for t in counts.size():
		if t != own and (other < 0 or counts[t] > counts[other]):
			other = t
	# Each side of an edge mixes in at most half of the other texture, so thin
	# features such as the trail keep their own look.
	var share := float(counts[other]) / float(total)
	var blend := clampi(roundi(0.5 * smoothstep(0.0, 0.6, share) * 255.0), 0, 255)
	return Terrain3DUtil.enc_base(own) | Terrain3DUtil.enc_overlay(other) | Terrain3DUtil.enc_blend(blend)


# --- Assets ----------------------------------------------------------------------

func _build_assets() -> Terrain3DAssets:
	var assets := Terrain3DAssets.new()
	for i in TEXTURE_SETS.size():
		var set: Array = TEXTURE_SETS[i]
		var ta := Terrain3DTextureAsset.new()
		ta.name = (Tex.keys()[i] as String).to_lower()
		ta.albedo_texture = load("res://art/textures/terrain/ambientcg/%s_alb_ht.png" % set[0])
		ta.normal_texture = load("res://art/textures/terrain/ambientcg/%s_nrm_rgh.png" % set[0])
		ta.uv_scale = set[1]
		ta.detiling_rotation = set[2]
		ta.detiling_shift = 0.5
		ta.albedo_color = set[3]
		assets.set_texture_asset(i, ta)
	var id := 0
	for t in TREES:
		assets.set_mesh_asset(id, _mesh_asset(t[0], load("res://art/models/generated/%s.tscn" % t[0]), TREE_LODS))
		id += 1
	assets.set_mesh_asset(id, _mesh_asset("burned_snag", _make_snag_scene(), [650.0]))
	id += 1
	for r in ROCKS:
		assets.set_mesh_asset(id, _mesh_asset(r, load("res://art/models/generated/%s.tscn" % r), ROCK_LODS))
		id += 1
	ResourceSaver.save(assets, ASSETS_PATH)
	assets.take_over_path(ASSETS_PATH)
	return assets


## Mesh asset whose detail levels end at each distance in `ranges`. With more
## than one level, the second level casts the shadows of the first (cheaper)
## and the last level casts none.
func _mesh_asset(asset_name: String, scene: PackedScene, ranges: Array[float]) -> Terrain3DMeshAsset:
	var ma := Terrain3DMeshAsset.new()
	ma.name = asset_name
	ma.scene_file = scene
	ma.last_lod = ranges.size() - 1
	for i in ranges.size():
		ma.set("lod%d_range" % i, ranges[i])
	if ranges.size() > 1:
		ma.shadow_impostor = 1
		ma.last_shadow_lod = ranges.size() - 2
	else:
		ma.last_shadow_lod = 0
	return ma


## A charred, branchless dead tree one unit tall, for the burned ridge.
func _make_snag_scene() -> PackedScene:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("1f1c19")
	mat.roughness = 0.95
	mat.vertex_color_use_as_albedo = true
	st.set_material(mat)
	_add_cone(st, Vector3.ZERO, Vector3.UP, 1.0, 0.022, 0.004, 7)
	var srng := RandomNumberGenerator.new()
	srng.seed = 99
	for b in 6:
		var y := srng.randf_range(0.3, 0.85)
		var yaw := srng.randf() * TAU
		var dir := Vector3(cos(yaw), srng.randf_range(0.3, 0.9), sin(yaw)).normalized()
		_add_cone(st, Vector3(0, y, 0), dir, srng.randf_range(0.04, 0.1), 0.005, 0.001, 5)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "BurnedSnag"
	mi.mesh = st.commit()
	var packed := PackedScene.new()
	packed.pack(mi)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SNAG_PATH.get_base_dir()))
	ResourceSaver.save(packed, SNAG_PATH)
	mi.free()
	return load(SNAG_PATH)


func _add_cone(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, r0: float, r1: float, sides: int) -> void:
	var side := dir.cross(Vector3.FORWARD if absf(dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var other := dir.cross(side).normalized()
	var top := base + dir * length
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var o0 := side * cos(a0) + other * sin(a0)
		var o1 := side * cos(a1) + other * sin(a1)
		var b0 := base + o0 * r0
		var b1 := base + o1 * r0
		var t0 := top + o0 * r1
		var t1 := top + o1 * r1
		for v in [b0, t0, b1, b1, t0, t1]:
			st.add_vertex(v)


# --- Placement ------------------------------------------------------------------

func _pick_tree() -> int:
	var total := 0.0
	for t in TREES:
		total += t[3]
	var roll := rng.randf() * total
	for i in TREES.size():
		roll -= TREES[i][3]
		if roll <= 0.0:
			return i
	return 0


func _place_instances(terrain: Terrain3D) -> Array[InstanceCollisionData]:
	var tree_xforms: Array = []
	var tree_colors: Array[PackedColorArray] = []
	for t in TREES:
		tree_xforms.append([] as Array[Transform3D])
		tree_colors.append(PackedColorArray())
	var snag_xforms: Array[Transform3D] = []
	var snag_colors := PackedColorArray()
	var rock_xforms: Array = []
	var rock_colors: Array[PackedColorArray] = []
	for r in ROCKS:
		rock_xforms.append([] as Array[Transform3D])
		rock_colors.append(PackedColorArray())
	var tree_cols := InstanceCollisionData.new()
	tree_cols.shape_kind = InstanceCollisionData.ShapeKind.CYLINDER
	var rock_cols := InstanceCollisionData.new()
	rock_cols.shape_kind = InstanceCollisionData.ShapeKind.BOX
	var rock_aabbs: Array[AABB] = []
	for r in ROCKS:
		rock_aabbs.append(_first_mesh_aabb(load("res://art/models/generated/%s.tscn" % r)))

	# Trees and snags on a jittered grid.
	var spacing := 6.5
	var cells := int(SIZE / spacing)
	for gz in cells:
		for gx in cells:
			var x := -HALF + (gx + rng.randf()) * spacing
			var z := -HALF + (gz + rng.randf()) * spacing
			var col := clampi(roundi(x) + HALF, 1, SIZE - 2)
			var row := clampi(roundi(z) + HALF, 1, SIZE - 2)
			var idx := row * SIZE + col
			var h := heights[idx]
			var slope := _slope_deg(col, row)
			if trail_dist[idx] < 3.5 or creek_dist[idx] < 6.0 or slope > 32.0 or h > TREE_LINE:
				continue
			if Vector2((x - TRAILHEAD.x) / 22.0, (z - TRAILHEAD.y) / 28.0).length() < 1.0:
				continue
			if absf(x) > HALF - 4.0 or absf(z) > HALF - 4.0:
				continue
			var yaw := rng.randf() * TAU
			if _burn(x, z) > 0.5:
				if rng.randf() < 0.55:
					var s := rng.randf_range(7.0, 14.0)
					var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08)))
					snag_xforms.append(Transform3D(tilt.scaled(Vector3.ONE * s), Vector3(x, h - 0.3, z)))
					snag_colors.append(_shade(0.8, 1.25, 0.0))
					tree_cols.add(Vector3(x, h + 2.5, z), Vector3(0.22, 5.0, 0.0))
				continue
			if rng.randf() > _forest_density(x, z, h):
				continue
			var kind := _pick_tree()
			var scale := rng.randf_range(TREES[kind][1], TREES[kind][2])
			var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), yaw, rng.randf_range(-0.03, 0.03)))
			var xform := Transform3D(tilt.scaled(Vector3.ONE * scale), Vector3(x, h - 0.4, z))
			(tree_xforms[kind] as Array[Transform3D]).append(xform)
			tree_colors[kind].append(_shade(0.82, 1.12, 0.06))
			var radius: float = TREES[kind][4] * scale * 1.2
			if radius > 0.1:
				tree_cols.add(Vector3(x, h + 2.5, z), Vector3(radius, 6.0, 0.0))

	# Boulders: thick on the western talus, scattered elsewhere.
	var rock_spacing := 10.0
	var rcells := int(SIZE / rock_spacing)
	for gz in rcells:
		for gx in rcells:
			var x := -HALF + (gx + rng.randf()) * rock_spacing
			var z := -HALF + (gz + rng.randf()) * rock_spacing
			var col := clampi(roundi(x) + HALF, 1, SIZE - 2)
			var row := clampi(roundi(z) + HALF, 1, SIZE - 2)
			var idx := row * SIZE + col
			if trail_dist[idx] < 3.0 or creek_dist[idx] < 4.5 or absf(x) > HALF - 6.0 or absf(z) > HALF - 6.0:
				continue
			var slope := _slope_deg(col, row)
			var talus := x < -220.0 and slope > 18.0
			if rng.randf() > (0.45 if talus else 0.025):
				continue
			var kind := rng.randi() % ROCKS.size()
			var scale := rng.randf_range(0.8, 2.2) if talus else rng.randf_range(0.4, 1.3)
			var aabb := rock_aabbs[kind]
			var size := aabb.size * scale
			var sink := size.y * rng.randf_range(0.2, 0.4)
			var yaw := rng.randf() * TAU
			var pos := Vector3(x, heights[idx] - sink, z)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), yaw, rng.randf_range(-0.2, 0.2)))
			(rock_xforms[kind] as Array[Transform3D]).append(Transform3D(basis.scaled(Vector3.ONE * scale), pos))
			rock_colors[kind].append(_shade(0.85, 1.1, 0.03))
			var center := Basis(Vector3.UP, yaw) * (aabb.get_center() * scale)
			rock_cols.add(pos + center, size, yaw)

	var count := 0
	for i in TREES.size():
		terrain.instancer.add_transforms(i, tree_xforms[i], tree_colors[i])
		count += (tree_xforms[i] as Array).size()
	terrain.instancer.add_transforms(TREES.size(), snag_xforms, snag_colors)
	var rock_count := 0
	for i in ROCKS.size():
		terrain.instancer.add_transforms(TREES.size() + 1 + i, rock_xforms[i], rock_colors[i])
		rock_count += (rock_xforms[i] as Array).size()
	print("placed %d trees, %d snags, %d rocks" % [count, snag_xforms.size(), rock_count])
	return [tree_cols, rock_cols]


## A random brightness, with a small warm or cool shift, for instance colors.
func _shade(low: float, high: float, hue_shift: float) -> Color:
	var v := rng.randf_range(low, high)
	var warm := rng.randf_range(-hue_shift, hue_shift)
	return Color(v * (1.0 + warm), v, v * (1.0 - warm), 1.0)


func _first_mesh_aabb(scene: PackedScene) -> AABB:
	var node := scene.instantiate()
	var found := node.find_children("*", "MeshInstance3D", true, false)
	var aabb := (found[0] as MeshInstance3D).mesh.get_aabb() if found.size() > 0 else AABB()
	node.free()
	return aabb


# --- Scene ---------------------------------------------------------------------

func _build_scene() -> void:
	scene_root = Node3D.new()
	scene_root.name = "TestWoodsGenerated"
	root.add_child(scene_root)

	var material := Terrain3DMaterial.new()
	material.world_background = Terrain3DMaterial.NOISE
	material.set_shader_param("world_noise_height", 9.0)
	material.set_shader_param("world_noise_offset", Vector3(0.0, 0.7, 0.0))
	material.set_shader_param("blend_sharpness", 0.75)
	# Cliffs: project textures sideways on steep slopes instead of stretching them.
	material.projection_enabled = true
	# Dual scaling (a second, larger grass scale far away) hides tiling but
	# costs about 0.9 ms a frame, so it stays off; macro variation is cheap.
	# Large soft color patches, so wide areas don't look uniform.
	material.macro_variation_enabled = true
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.width = 512
	noise.height = 512
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.012
	material.set_shader_param("noise_texture", noise)
	material.set_shader_param("macro_variation1", Color(0.88, 0.9, 0.8))
	material.set_shader_param("macro_variation2", Color(0.95, 0.92, 0.88))
	ResourceSaver.save(material, ZONE_DIR + "terrain_material.tres")
	material.take_over_path(ZONE_DIR + "terrain_material.tres")

	# Point the terrain at an empty data folder before importing: Terrain3D
	# then keeps the imported data instead of reloading from disk.
	_clear_old_regions()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DATA_DIR))
	var terrain := Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.data_directory = DATA_DIR
	terrain.material = material
	terrain.assets = _build_assets()
	terrain.collision.mode = Terrain3DCollision.FULL_GAME
	_own(terrain, scene_root)
	terrain.add_to_group(&"terrain", true)

	terrain.data.import_images(_build_maps(), Vector3(-HALF, 0.0, -HALF), 0.0, 1.0)
	print("terrain imported, height range: ", terrain.data.get_height_range())
	var colliders := _place_instances(terrain)

	terrain.data.save_directory(DATA_DIR)

	_add_colliders("TreeColliders", colliders[0], "wood", ZONE_DIR + "tree_collision.res")
	_add_colliders("RockColliders", colliders[1], "rock", ZONE_DIR + "rock_collision.res")
	_add_creek()
	_add_trail_path()
	_add_footbridge()
	_add_spawn()
	_add_boundary()

	var packed := PackedScene.new()
	var err := packed.pack(scene_root)
	if err == OK:
		err = ResourceSaver.save(packed, ZONE_DIR + "test_woods_generated.tscn")
	print("saved generated scene: ", error_string(err))


func _own(node: Node, parent: Node) -> void:
	parent.add_child(node, true)
	node.owner = scene_root


func _clear_old_regions() -> void:
	var dir := DirAccess.open(DATA_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("terrain3d") and f.ends_with(".res"):
			dir.remove(f)


func _add_colliders(node_name: String, data: InstanceCollisionData, surface: String, path: String) -> void:
	ResourceSaver.save(data, path)
	data.take_over_path(path)
	var node := InstanceColliders.new()
	node.name = node_name
	node.data = data
	node.surface = surface
	_own(node, scene_root)
	print("%s: %d shapes" % [node_name, data.count()])


func _add_creek() -> void:
	var path := Path3D.new()
	path.name = "Creek"
	var curve := Curve3D.new()
	var z := CREEK_START_Z + 10.0
	while z <= HALF:
		curve.add_point(Vector3(creek_x(z), water_level(z), z))
		z += 8.0
	path.curve = curve
	_own(path, scene_root)

	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = _water_mesh()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/creek_water.gdshader")
	var noise_tex := NoiseTexture2D.new()
	noise_tex.seamless = true
	noise_tex.as_normal_map = true
	noise_tex.bump_strength = 4.0
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise_tex.noise = noise
	mat.set_shader_parameter("normal_noise", noise_tex)
	water.material_override = mat
	_own(water, scene_root)

	var sound := AudioStreamPlayer3D.new()
	sound.name = "CreekSound"
	sound.set_script(load("res://scenes/zones/shared/path_audio_follower.gd"))
	sound.stream = load("res://audio/ambience/creek_loop.wav")
	sound.bus = &"Ambience"
	sound.autoplay = true
	sound.unit_size = 6.0
	sound.max_distance = 70.0
	sound.volume_db = 2.0
	_own(sound, path)


func _water_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_width := 3.6
	var z := CREEK_START_Z + 10.0
	var along := 0.0
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_v := 0.0
	var first := true
	while z <= HALF:
		var x := creek_x(z)
		var tangent := Vector2(creek_slope(z), 1.0).normalized()
		var normal := Vector2(tangent.y, -tangent.x)
		var y := water_level(z)
		var l := Vector3(x - normal.x * half_width, y, z - normal.y * half_width)
		var r := Vector3(x + normal.x * half_width, y, z + normal.y * half_width)
		var v := along / (half_width * 2.0)
		if not first:
			for pair in [[prev_l, 0.0, prev_v], [r, 1.0, v], [prev_r, 1.0, prev_v], [prev_l, 0.0, prev_v], [l, 0.0, v], [r, 1.0, v]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(pair[1], pair[2]))
				st.add_vertex(pair[0])
		first = false
		prev_l = l
		prev_r = r
		prev_v = v
		along += 2.0
		z += 2.0
	return st.commit()


func _add_trail_path() -> void:
	var path := Path3D.new()
	path.name = "Trail"
	var curve := Curve3D.new()
	var step := 8
	for i in range(0, trail.size(), step):
		var p := trail[i]
		curve.add_point(Vector3(p.x, height_at(p.x, p.y), p.y))
	path.curve = curve
	_own(path, scene_root)


func _add_footbridge() -> void:
	# Where the trail crosses the creek.
	for i in range(1, trail.size()):
		var a := trail[i - 1]
		var b := trail[i]
		if a.y < CREEK_START_Z + 20.0:
			continue
		if signf(a.x - creek_x(a.y)) != signf(b.x - creek_x(b.y)):
			var dir := Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
			var basis := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
			var bank := creek_profile[clampi(roundi(b.y) + HALF, 0, SIZE - 1)]
			var bridge: StaticBody3D = load("res://scenes/zones/shared/footbridge.tscn").instantiate()
			bridge.name = "Footbridge"
			bridge.transform = Transform3D(basis, Vector3(b.x, bank + 0.25, b.y))
			_own(bridge, scene_root)
			print("footbridge at ", bridge.position)
			return
	push_warning("trail never crosses the creek")


func _add_spawn() -> void:
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	var p := Vector2(TRAILHEAD.x, TRAILHEAD.y - 6.0)
	spawn.position = Vector3(p.x, height_at(p.x, p.y) + 0.1, p.y)
	_own(spawn, scene_root)
	print("spawn at ", spawn.position)


func _add_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	_own(body, scene_root)
	var edge := float(HALF) - 2.0
	for side in [Vector3(edge, 0, 0), Vector3(-edge, 0, 0), Vector3(0, 0, edge), Vector3(0, 0, -edge)]:
		var shape := BoxShape3D.new()
		var along_x := absf(side.z) > 0.0
		shape.size = Vector3(SIZE + 8.0 if along_x else 4.0, 800.0, 4.0 if along_x else SIZE + 8.0)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = side + side.normalized() * 2.0
		_own(col, body)
