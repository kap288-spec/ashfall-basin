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
##   scenes/zones/test_woods/{tree,rock,log}_collision.res
##   scenes/zones/shared/terrain_assets.tres     textures and instanced meshes
##   art/models/generated/burned_snag.tscn       dead tree for the burn, in the
##       realistic style (only if missing)
##
## The instanced models are the painterly ones from generate_painted_models.gd
## and generate_rocks.gd -- --painterly; ArtStyle swaps in the realistic ones
## that exist when that style is picked.
##
## Run from the repo root (after pack_terrain_textures.gd, the model
## generators and an import):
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

const MODEL_DIR := "res://art/models/painterly/"
## Detail level switch distances in meters: [LOD0 to LOD1, LOD1 to LOD2, cull].
const TREE_LODS: Array[float] = [40.0, 130.0, 650.0]
const ROCK_LODS: Array[float] = [30.0, 90.0, 400.0]
const SHRUB_LODS: Array[float] = [35.0, 120.0]
const LOG_LODS: Array[float] = [45.0, 250.0]
## Ground cover fades into the painted ground well before the fog does.
const GRASS_LODS: Array[float] = [22.0, 50.0]
const FLOWER_LODS: Array[float] = [60.0]
const FERN_LODS: Array[float] = [50.0]

## Every instanced model, in mesh asset id order: [scene in MODEL_DIR, detail
## level end distances, casts shadows]. Ground cover casts none: its shadows
## would be specks, and it is the most numerous.
const MODELS: Array = [
	["conifer_spruce_a", TREE_LODS, true],
	["conifer_spruce_b", TREE_LODS, true],
	["conifer_fir_a", TREE_LODS, true],
	["conifer_lodgepole_a", TREE_LODS, true],
	["conifer_sapling_a", TREE_LODS, true],
	["burned_snag", [650.0], true],
	["rock_boulder", ROCK_LODS, true],
	["rock_slab", ROCK_LODS, true],
	["rock_block", ROCK_LODS, true],
	["rock_tall", ROCK_LODS, true],
	["aspen_a", TREE_LODS, true],
	["aspen_b", TREE_LODS, true],
	["shrub_a", SHRUB_LODS, true],
	["shrub_b", SHRUB_LODS, true],
	["fern_a", FERN_LODS, false],
	["grass_tuft_a", GRASS_LODS, false],
	["grass_tuft_b", GRASS_LODS, false],
	["flower_fireweed", FLOWER_LODS, false],
	["flower_lupine", FLOWER_LODS, false],
	["flower_balsamroot", FLOWER_LODS, false],
	["log_a", LOG_LODS, true],
	["log_b", LOG_LODS, true],
	["stump_a", SHRUB_LODS, true],
]
## Conifers: [model, min scale, max scale, weight, trunk radius at full scale].
## The trees are real size (13 to 21 m).
const TREES: Array = [
	["conifer_spruce_a", 0.8, 1.15, 3.0, 0.3],
	["conifer_spruce_b", 0.8, 1.2, 3.0, 0.24],
	["conifer_fir_a", 0.8, 1.25, 2.5, 0.2],
	["conifer_lodgepole_a", 0.8, 1.1, 2.5, 0.24],
	["conifer_sapling_a", 0.6, 1.5, 1.5, 0.05],
]
## Aspens: [model, trunk radius at full scale]. 12 and 15 m tall.
const ASPENS: Array = [["aspen_a", 0.14], ["aspen_b", 0.17]]
## Boulders, about 2 m across at scale 1.
const ROCKS: Array[String] = ["rock_boulder", "rock_slab", "rock_block", "rock_tall"]
## Fallen logs: [model, length, thick end radius], lying along local x.
const LOGS: Array = [["log_a", 7.0, 0.32], ["log_b", 8.5, 0.38]]
const CHARRED := Color(0.2, 0.17, 0.16)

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
var clumps := FastNoiseLite.new() ## Small gaps and thickets inside the forest.
var groves := FastNoiseLite.new() ## Where aspen stands grow.
var drifts := FastNoiseLite.new() ## Wildflower and fireweed patches.
var ferns := FastNoiseLite.new()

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
	clumps.seed = 22
	clumps.frequency = 1.0 / 28.0
	clumps.fractal_octaves = 1
	groves.seed = 23
	groves.frequency = 1.0 / 85.0
	groves.fractal_octaves = 2
	drifts.seed = 24
	drifts.frequency = 1.0 / 38.0
	drifts.fractal_octaves = 2
	ferns.seed = 25
	ferns.frequency = 1.0 / 16.0
	ferns.fractal_octaves = 1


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


## Ground height between pixels, as the terrain draws it, for small objects
## that would float or sink with height_at's nearest pixel.
func ground_at(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, SIZE - 1.001)
	var fz := clampf(z + HALF, 0.0, SIZE - 1.001)
	var c := int(fx)
	var r := int(fz)
	var top := lerpf(heights[r * SIZE + c], heights[r * SIZE + c + 1], fx - c)
	var bottom := lerpf(heights[(r + 1) * SIZE + c], heights[(r + 1) * SIZE + c + 1], fx - c)
	return lerpf(top, bottom, fz - r)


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


## How much aspen grows here, 0 to 1: stands in the valley and along the
## burn's edge, where aspen comes back first after a fire.
func _aspen(x: float, z: float, h: float) -> float:
	var grove := smoothstep(0.3, 0.52, groves.get_noise_2d(x, z))
	var burn_edge := smoothstep(0.2, 0.45, _burn(x, z)) * (1.0 - smoothstep(0.5, 0.65, _burn(x, z)))
	return maxf(grove, burn_edge * 0.8) * (1.0 - smoothstep(60.0, 80.0, h))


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
	if not ResourceLoader.exists(SNAG_PATH):
		_make_snag_scene()
	for id in MODELS.size():
		var model: Array = MODELS[id]
		assets.set_mesh_asset(id, _mesh_asset(model[0], load(MODEL_DIR + model[0] + ".tscn"), model[1], model[2]))
	ResourceSaver.save(assets, ASSETS_PATH)
	assets.take_over_path(ASSETS_PATH)
	return assets


## Mesh asset whose detail levels end at each distance in `ranges`. With more
## than one level, the second level casts the shadows of the first (cheaper)
## and the last level casts none.
func _mesh_asset(asset_name: String, scene: PackedScene, ranges: Array, shadows: bool) -> Terrain3DMeshAsset:
	var ma := Terrain3DMeshAsset.new()
	ma.name = asset_name
	ma.scene_file = scene
	ma.last_lod = ranges.size() - 1
	for i in ranges.size():
		ma.set_lod_range(i, ranges[i])
	if not shadows:
		ma.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
	elif ranges.size() > 1:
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

## Placed instances by mesh asset id: transforms and colors.
var _xforms: Array[Array] = []
var _colors: Array[Array] = []
## Trunk positions in 4 m cells, so logs, stumps and rocks miss the trees.
var _trunks: Dictionary[Vector2i, Array] = {}
var _model_ids: Dictionary[String, int] = {}
## The painterly ground colors, to tint grass like the ground it grows from.
var _ground_colors: StylePreset


func _id(model_name: String) -> int:
	return _model_ids[model_name]


func _put(model_name: String, xform: Transform3D, color: Color) -> void:
	var id := _id(model_name)
	_xforms[id].append(xform)
	_colors[id].append(color)


func _add_trunk(x: float, z: float, radius: float) -> void:
	var key := Vector2i(floori(x / 4.0), floori(z / 4.0))
	if not _trunks.has(key):
		_trunks[key] = []
	_trunks[key].append(Vector3(x, z, radius))


## True when a trunk is within `clearance` of (x, z).
func _near_trunk(x: float, z: float, clearance: float) -> bool:
	var cx := floori(x / 4.0)
	var cz := floori(z / 4.0)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for t: Vector3 in _trunks.get(Vector2i(cx + dx, cz + dz), []):
				if Vector2(t.x - x, t.y - z).length() < clearance + t.z:
					return true
	return false


## A random point in grid cell (gx, gz) of size `spacing`, or an empty array
## if it is off the map or too close to the trail or the creek. Else
## [x, z, map index].
func _cell_point(gx: int, gz: int, spacing: float, trail_clear: float, creek_clear: float) -> Array:
	var x := -HALF + (gx + rng.randf()) * spacing
	var z := -HALF + (gz + rng.randf()) * spacing
	if absf(x) > HALF - 4.0 or absf(z) > HALF - 4.0:
		return []
	var idx := clampi(roundi(z) + HALF, 1, SIZE - 2) * SIZE + clampi(roundi(x) + HALF, 1, SIZE - 2)
	if trail_dist[idx] < trail_clear or creek_dist[idx] < creek_clear:
		return []
	return [x, z, idx]


func _in_trailhead(x: float, z: float, grow: float) -> bool:
	return Vector2((x - TRAILHEAD.x) / (14.0 + grow), (z - TRAILHEAD.y) / (20.0 + grow)).length() < 1.0


func _pick_tree(x: float, z: float, h: float, idx: int) -> int:
	var weights: Array[float] = []
	var total := 0.0
	for t in TREES:
		var w: float = t[3]
		match t[0]:
			"conifer_fir_a":
				w *= 1.0 + smoothstep(55.0, 90.0, h) * 2.0
			"conifer_lodgepole_a":
				w *= 1.0 + smoothstep(0.05, 0.45, _burn(x, z)) * 3.0
			"conifer_spruce_a", "conifer_spruce_b":
				w *= 1.0 + (1.0 - smoothstep(10.0, 45.0, creek_dist[idx])) * 1.5
		weights.append(w)
		total += w
	var roll := rng.randf() * total
	for i in TREES.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return 0


func _place_instances(terrain: Terrain3D) -> Array[InstanceCollisionData]:
	for i in MODELS.size():
		_model_ids[MODELS[i][0]] = i
		_xforms.append([] as Array[Transform3D])
		_colors.append([])
	_ground_colors = load("res://art/styles/painterly.tres")
	var tree_cols := InstanceCollisionData.new()
	tree_cols.shape_kind = InstanceCollisionData.ShapeKind.CYLINDER
	var rock_cols := InstanceCollisionData.new()
	rock_cols.shape_kind = InstanceCollisionData.ShapeKind.BOX
	var log_cols := InstanceCollisionData.new()
	log_cols.shape_kind = InstanceCollisionData.ShapeKind.BOX

	_place_trees(tree_cols)
	_place_rocks(rock_cols)
	_place_deadwood(tree_cols, log_cols)
	_place_ground_cover()

	var counts := []
	for i in MODELS.size():
		var xforms: Array[Transform3D] = []
		xforms.assign(_xforms[i])
		terrain.instancer.add_transforms(i, xforms, PackedColorArray(_colors[i]))
		counts.append("%s %d" % [MODELS[i][0], xforms.size()])
	print("placed: ", ", ".join(counts))
	return [tree_cols, rock_cols, log_cols]


## Conifers on a jittered grid, thinned by the forest noise into stands,
## thickets and gaps; saplings in the gaps; aspen stands; snags and young
## regrowth in the burn.
func _place_trees(cols: InstanceCollisionData) -> void:
	var spacing := 4.2
	var cells := int(SIZE / spacing)
	for gz in cells:
		for gx in cells:
			var p := _cell_point(gx, gz, spacing, 3.5, 6.0)
			if p.is_empty():
				continue
			var x: float = p[0]
			var z: float = p[1]
			var idx: int = p[2]
			var h := heights[idx]
			var slope := _slope_deg(idx % SIZE, idx / SIZE)
			if slope > 32.0 or h > TREE_LINE or _in_trailhead(x, z, 8.0):
				continue
			var yaw := rng.randf() * TAU
			var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), yaw, rng.randf_range(-0.03, 0.03)))
			var burn := _burn(x, z)
			if burn > 0.5:
				var roll := rng.randf()
				if roll < 0.3:
					var s := rng.randf_range(7.0, 14.0)
					var lean := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08)))
					_put("burned_snag", Transform3D(lean.scaled(Vector3.ONE * s), Vector3(x, h - 0.3, z)), _shade(0.8, 1.25, 0.0))
					cols.add(Vector3(x, h + 2.5, z), Vector3(0.22, 5.0, 0.0))
					_add_trunk(x, z, 0.2)
				elif roll < 0.38:
					# Lodgepole seedlings: their cones open in the heat of a fire.
					var s := rng.randf_range(0.12, 0.3)
					_put("conifer_sapling_a", Transform3D(tilt.scaled(Vector3.ONE * s), Vector3(x, ground_at(x, z) - 0.05, z)),
						_shade(0.95, 1.15, 0.06))
				continue
			var density := _forest_density(x, z, h) * lerpf(0.55, 1.25, clumps.get_noise_2d(x, z) * 0.5 + 0.5)
			var aspen := _aspen(x, z, h)
			if rng.randf() < density:
				if rng.randf() < aspen * 0.7:
					_place_aspen(cols, x, z, h, tilt, rng.randf_range(0.8, 1.2))
				else:
					var kind := _pick_tree(x, z, h, idx)
					var scale := rng.randf_range(TREES[kind][1], TREES[kind][2])
					_put(TREES[kind][0], Transform3D(tilt.scaled(Vector3.ONE * scale), Vector3(x, h - 0.4, z)),
						_shade(0.82, 1.12, 0.06))
					var radius: float = TREES[kind][4] * scale * 1.2
					if radius > 0.1:
						cols.add(Vector3(x, h + 2.5, z), Vector3(radius, 6.0, 0.0))
					_add_trunk(x, z, maxf(radius, 0.1))
			elif aspen > 0.3 and rng.randf() < aspen * 0.3:
				# Aspen stands reach out past the conifers into meadows.
				_place_aspen(cols, x, z, h, tilt, rng.randf_range(0.55, 1.1))
			elif density > 0.2 and rng.randf() < 0.22:
				# Young trees waiting in the gaps.
				var s := rng.randf_range(0.25, 0.7)
				_put("conifer_sapling_a", Transform3D(tilt.scaled(Vector3.ONE * s), Vector3(x, ground_at(x, z) - 0.1, z)),
					_shade(0.9, 1.15, 0.06))
				_add_trunk(x, z, 0.1)


func _place_aspen(cols: InstanceCollisionData, x: float, z: float, h: float, tilt: Basis, scale: float) -> void:
	var kind: Array = ASPENS[rng.randi() % ASPENS.size()]
	# One stand is one clone, so its leaves share a shade: warmer or cooler by stand.
	var clone := groves.get_noise_2d(x * 3.0 + 400.0, z * 3.0)
	var tint := Color(1.0 + clone * 0.12, 1.0, 1.0 - clone * 0.25)
	var v := rng.randf_range(0.92, 1.08)
	_put(kind[0], Transform3D(tilt.scaled(Vector3.ONE * scale), Vector3(x, h - 0.2, z)),
		Color(tint.r * v, tint.g * v, tint.b * v))
	var radius: float = kind[1] * scale * 1.3
	cols.add(Vector3(x, h + 2.5, z), Vector3(radius, 6.0, 0.0))
	_add_trunk(x, z, radius)


## Boulders: thick on the western talus, scattered elsewhere, more and mossier
## in the forest.
func _place_rocks(cols: InstanceCollisionData) -> void:
	var aabbs: Array[AABB] = []
	for r in ROCKS:
		aabbs.append(_first_mesh_aabb(load(MODEL_DIR + r + ".tscn")))
	var spacing := 10.0
	var cells := int(SIZE / spacing)
	for gz in cells:
		for gx in cells:
			var p := _cell_point(gx, gz, spacing, 3.0, 4.5)
			if p.is_empty():
				continue
			var x: float = p[0]
			var z: float = p[1]
			var idx: int = p[2]
			var slope := _slope_deg(idx % SIZE, idx / SIZE)
			var talus := x < -220.0 and slope > 18.0
			var woods := _forest_density(x, z, heights[idx]) if not talus else 0.0
			if rng.randf() > (0.45 if talus else 0.025 + woods * 0.09):
				continue
			var kind := rng.randi() % ROCKS.size()
			var scale := rng.randf_range(0.8, 2.2) if talus else rng.randf_range(0.4, 1.2)
			var aabb := aabbs[kind]
			var size := aabb.size * scale
			if not talus and _near_trunk(x, z, maxf(size.x, size.z) * 0.5 + 0.2):
				continue
			var sink := size.y * rng.randf_range(0.2, 0.4)
			var yaw := rng.randf() * TAU
			var pos := Vector3(x, heights[idx] - sink, z)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), yaw, rng.randf_range(-0.2, 0.2)))
			var color := _shade(0.85, 1.1, 0.03)
			# Alpha is how mossy: shady damp woods most, open ground a little, talus none.
			var moist := 1.0 - smoothstep(10.0, 50.0, creek_dist[idx])
			color.a = 0.0 if talus else clampf(0.25 + woods * 0.9 + moist * 0.3, 0.0, 1.0)
			_put(ROCKS[kind], Transform3D(basis.scaled(Vector3.ONE * scale), pos), color)
			var center := Basis(Vector3.UP, yaw) * (aabb.get_center() * scale)
			cols.add(pos + center, size, yaw)


## Fallen logs and stumps on the forest floor, charred black in the burn.
func _place_deadwood(trunk_cols: InstanceCollisionData, log_cols: InstanceCollisionData) -> void:
	var spacing := 8.0
	var cells := int(SIZE / spacing)
	for gz in cells:
		for gx in cells:
			var p := _cell_point(gx, gz, spacing, 4.5, 5.0)
			if p.is_empty():
				continue
			var x: float = p[0]
			var z: float = p[1]
			var idx: int = p[2]
			var h := heights[idx]
			if _slope_deg(idx % SIZE, idx / SIZE) > 16.0 or _in_trailhead(x, z, 6.0):
				continue
			var charred := _burn(x, z) > 0.5
			if rng.randf() > (0.14 if charred else _forest_density(x, z, h) * 0.17):
				continue
			var color := _shade(0.85, 1.1, 0.05)
			if charred:
				color = CHARRED * rng.randf_range(0.85, 1.2)
				color.a = 1.0
			if rng.randf() < 0.35:
				var s := rng.randf_range(0.8, 1.3)
				if _near_trunk(x, z, 0.6 * s):
					continue
				var yaw := rng.randf() * TAU
				_put("stump_a", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, ground_at(x, z) - 0.05, z)), color)
				trunk_cols.add(Vector3(x, ground_at(x, z) + 0.3, z), Vector3(0.42 * s, 1.2, 0.0))
				_add_trunk(x, z, 0.45 * s)
			else:
				_place_log(log_cols, x, z, color)


func _place_log(cols: InstanceCollisionData, x: float, z: float, color: Color) -> void:
	var kind: Array = LOGS[rng.randi() % LOGS.size()]
	var s := rng.randf_range(0.8, 1.15)
	var length: float = kind[1] * s
	var radius: float = kind[2] * s
	var yaw := rng.randf() * TAU
	var dir := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var a := Vector2(x, z) - Vector2(dir.x, dir.z) * length * 0.5
	var b := Vector2(x, z) + Vector2(dir.x, dir.z) * length * 0.5
	for k in 6:
		var q := a.lerp(b, k / 5.0)
		if _near_trunk(q.x, q.y, radius + 0.3):
			return
	var ha := ground_at(a.x, a.y)
	var hb := ground_at(b.x, b.y)
	var mid := maxf((ha + hb) * 0.5, ground_at(x, z) - 0.15)
	var pitch := atan2(hb - ha, length)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
	var center := Vector3(x, mid + radius * 0.55, z)
	_put(kind[0], Transform3D(basis.scaled(Vector3.ONE * s), center), color)
	# Boxes only turn about the vertical, so a sloping log gets three, stepped.
	for k in 3:
		var t := (k + 0.5) / 3.0 - 0.5
		var c := center + basis * Vector3(length * t, 0.0, 0.0)
		cols.add(c, Vector3(length / 3.0, radius * 1.8, radius * 1.8), yaw)
	_add_trunk(x, z, 0.0)


## Ground cover on a fine grid, by what the ground is: grass and wildflower
## drifts in the open, ferns, shrubs and a little grass under the trees,
## fireweed and green shoots in the burn, willows on the creek banks.
func _place_ground_cover() -> void:
	var spacing := 1.5
	var cells := int(SIZE / spacing)
	var grass: Color = _ground_colors.terrain_colors[Tex.GRASS]
	var grass_second: Color = _ground_colors.terrain_second_colors[Tex.GRASS]
	for gz in cells:
		for gx in cells:
			var p := _cell_point(gx, gz, spacing, 1.4, 2.6)
			if p.is_empty():
				continue
			var x: float = p[0]
			var z: float = p[1]
			var idx: int = p[2]
			var tex := _texture_at(idx % SIZE, idx / SIZE)
			var roll := rng.randf()
			var model := ""
			var color := _shade(0.9, 1.1, 0.04)
			var scale := rng.randf_range(0.85, 1.3)
			var tint := grass.lerp(grass_second, rng.randf()).lightened(rng.randf_range(0.0, 0.1))
			match tex:
				Tex.GRASS:
					if _in_trailhead(x, z, 1.0):
						continue
					var drift := drifts.get_noise_2d(x, z)
					var bloom := smoothstep(0.12, 0.4, absf(drift)) * (0.35 + _meadow(x, z) * 0.65)
					if roll < bloom * 0.4:
						model = "flower_lupine" if drift > 0.0 else "flower_balsamroot"
					elif roll < 0.62:
						model = "grass_tuft_a" if rng.randf() < 0.6 else "grass_tuft_b"
						color = tint
						scale = rng.randf_range(0.8, 1.4)
					elif roll < 0.645 and _forest_density(x, z, heights[idx]) > 0.2:
						model = "shrub_a" if rng.randf() < 0.7 else "shrub_b"
				Tex.FOREST_FLOOR:
					var moist := 1.0 - smoothstep(10.0, 60.0, creek_dist[idx])
					var fern := smoothstep(-0.25, 0.3, ferns.get_noise_2d(x, z)) * (0.45 + moist * 0.45)
					if roll < fern * 0.7:
						model = "fern_a"
						scale = rng.randf_range(1.1, 2.1)
					elif roll < fern * 0.7 + 0.06:
						model = "shrub_a" if rng.randf() < 0.7 else "shrub_b"
						scale = rng.randf_range(0.7, 1.3)
					elif roll < fern * 0.7 + 0.2:
						model = "grass_tuft_b"
						color = tint.darkened(0.15)
				Tex.ASH:
					var fireweed := smoothstep(-0.25, 0.3, drifts.get_noise_2d(x, z))
					if roll < fireweed * 0.3:
						model = "flower_fireweed"
						scale = rng.randf_range(0.8, 1.3)
					elif roll < fireweed * 0.3 + 0.12:
						model = "grass_tuft_a"
						color = tint.lerp(_ground_colors.terrain_colors[Tex.ASH], 0.3)
				Tex.GRAVEL:
					if _in_trailhead(x, z, 1.0):
						continue
					if roll < 0.25:
						model = "grass_tuft_a"
						color = tint
					elif roll < 0.32 and creek_dist[idx] > 4.0:
						model = "shrub_a"
						scale = rng.randf_range(0.8, 1.4)
				Tex.ROCK:
					if roll < 0.05:
						model = "grass_tuft_b"
						color = tint.lerp(_ground_colors.terrain_colors[Tex.ROCK], 0.3)
			if model == "":
				continue
			var yaw := rng.randf() * TAU
			_put(model, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), Vector3(x, ground_at(x, z) - 0.04, z)), color)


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
	_add_colliders("LogColliders", colliders[2], "wood", ZONE_DIR + "log_collision.res")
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
	water.add_to_group(&"water", true)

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
