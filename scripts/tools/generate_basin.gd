extends SceneTree
## Generates Ashfall Basin: the 2 km valley the story is played in, shaped
## around the named places in data/places.json. Nine zones (docs/design.md):
## Cabin Meadow and the trailhead in the south, Hollow River Gorge (a slot
## canyon with a waterfall) in the west, the Burn on the eastern ridge,
## Lodgepole Deeps to the north-east, the Talus Fields under the western
## cliffs, the Glass Lakes plateau to the north-west, Elk Wallow in the middle,
## the Silver Hollow Mine in the western hills and Widow's Pass in the north.
##
## Writes:
##   scenes/zones/basin/terrain_data/       Terrain3D regions and instances
##   scenes/zones/basin/terrain_material.tres
##   scenes/zones/basin/basin_generated.tscn  terrain, river, lakes, trails,
##       bridges, colliders, place markers and boundary walls
##   scenes/zones/basin/{tree,rock,log}_collision.res
##
## Run from the repo root after the model generators and an import:
##   godot --headless --path . -s scripts/tools/generate_basin.gd
##
## Coordinates: x is east, -z is north, 1 terrain pixel = 1 m.

const SIZE := 2048
const HALF := 1024
const ZONE_DIR := "res://scenes/zones/basin/"
const DATA_DIR := ZONE_DIR + "terrain_data"
const ASSETS_PATH := "res://scenes/zones/shared/terrain_assets.tres"
const MODEL_DIR := "res://art/models/painterly/"

## The field map Cal carries, drawn from the land (1024 px for 2048 m).
const MAP_PATH := "res://art/textures/ui/basin_map.png"

const SNOW_LINE := 300.0
const TREE_LINE := 205.0
const WATER_BELOW_BANK := 0.4
const CHANNEL_DEPTH := 1.2

enum Tex { GRASS, DIRT, GRAVEL, ROCK, ASH, SNOW, CREEK_BED, FOREST_FLOOR }

## [ambientCG asset, uv scale, detiling rotation, tint] per Tex, for the
## realistic style (the painterly style paints the terrain from a palette).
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
const BLEND_RADIUS := 1

## Hollow River, from the Glass Lakes outlet downstream to the south edge.
const RIVER: Array[Vector2] = [
	Vector2(-640, -720), Vector2(-560, -560), Vector2(-475, -420), Vector2(-432, -300),
	Vector2(-418, -262), Vector2(-402, -150), Vector2(-372, -20), Vector2(-382, 120),
	Vector2(-330, 232), Vector2(-260, 300), Vector2(-150, 380), Vector2(40, 470),
	Vector2(130, 590), Vector2(170, 760), Vector2(200, 900), Vector2(215, 1040),
]
## Where the river drops over the waterfall (between these river distances
## the bed falls WATERFALL_DROP), and the gorge's ends, as river points.
const WATERFALL_AT := Vector2(-428, -288)
const WATERFALL_DROP := 14.0
const GORGE_FROM := Vector2(-430, -300)
const GORGE_TO := Vector2(-320, 245)

## Trails, as place names or points. Each is a smooth path through them.
const TRAILS: Array = [
	# Main trail: trailhead, June's, the cabin, up the valley to the pass.
	["trailhead", "june_gate", Vector2(30, 760), "cabin_porch", Vector2(70, 470), Vector2(40, 260),
		Vector2(10, 60), Vector2(30, -120), Vector2(80, -260), Vector2(70, -470), "pass_trail",
		Vector2(40, -770), Vector2(-25, -805), "frozen_elk", Vector2(45, -890), "pass_top", "pass_exit"],
	# West: the cabin to the bluff, the gorge mouth and up the gorge to the waterfall.
	["cabin_porch", Vector2(-90, 560), Vector2(-200, 420), "ridge_west", "gorge_mouth", Vector2(-352, 200),
		"gorge_cam_1", "gorge_scat_1", "gorge_cam_2", "gorge_scat_2", "theo_camp", "gorge_cam_3", "waterfall"],
	# To the mine through the ravine.
	[Vector2(-90, 560), Vector2(-300, 520), "ravine", Vector2(-540, 400), "mine_tailings", "mine_entrance"],
	# East: the cabin over the burn to Lodgepole Deeps and Rook's cabin.
	["cabin_porch", Vector2(200, 470), "ridge_east", "burn_edge", "burn_survey_1", "burn_survey_2",
		Vector2(500, -200), "deeps_edge", Vector2(470, -480), "rook_totems", "rook_cabin"],
	# Rook's hidden route from his cabin toward the pass.
	["rook_cabin", Vector2(420, -700), "rook_route", Vector2(160, -880), "pass_top"],
	# Across the middle to Elk Wallow and the den lookout.
	[Vector2(10, 60), "ridge_north", "elk_wallow", Vector2(90, -380), "den_lookout"],
	# Gorge mouth to the talus and up onto the plateau.
	["gorge_mouth", Vector2(-480, 80), "talus_foot", Vector2(-680, -150), "talus_top", "plateau_rim",
		"drill_camp", "glass_lake"],
]
## Jeep tracks: from the trailhead to Hollis's camp, and the drill road.
const ROADS: Array = [
	["trailhead", Vector2(250, 860), Vector2(380, 640), "outfitter_camp"],
	["gorge_mouth", Vector2(-520, 160), Vector2(-560, -120), Vector2(-500, -260), Vector2(-690, -320),
		"drill_road", Vector2(-600, -520), "drill_camp"],
]
## Flattened building sites: [place, radius in meters].
const PADS: Array = [
	["trailhead", 16.0], ["june_cabin", 22.0], ["cabin_porch", 20.0], ["helipad", 18.0],
	["outfitter_camp", 26.0], ["rook_cabin", 16.0], ["drill_camp", 30.0], ["mine_tailings", 14.0],
	["theo_camp", 8.0], ["den", 10.0],
]
## Lakes: [center, radius, depth]. Their level is the land's at the center.
const LAKES: Array = [
	[Vector2(-680, -760), 75.0, 4.0], [Vector2(-800, -640), 38.0, 3.0], [Vector2(-560, -810), 30.0, 2.5],
	[Vector2(-40, -320), 18.0, 0.8], [Vector2(40, -270), 12.0, 0.6],
]

const MODELS: Array = [
	["conifer_spruce_a", [40.0, 130.0, 600.0], true],
	["conifer_spruce_b", [40.0, 130.0, 600.0], true],
	["conifer_fir_a", [40.0, 130.0, 600.0], true],
	["conifer_lodgepole_a", [40.0, 130.0, 600.0], true],
	["conifer_sapling_a", [40.0, 130.0, 600.0], true],
	["burned_snag", [600.0], true],
	["rock_boulder", [30.0, 90.0, 400.0], true],
	["rock_slab", [30.0, 90.0, 400.0], true],
	["rock_block", [30.0, 90.0, 400.0], true],
	["rock_tall", [30.0, 90.0, 400.0], true],
	["aspen_a", [40.0, 130.0, 600.0], true],
	["aspen_b", [40.0, 130.0, 600.0], true],
	["shrub_a", [35.0, 120.0], true],
	["shrub_b", [35.0, 120.0], true],
	["fern_a", [50.0], false],
	["grass_tuft_a", [22.0, 50.0], false],
	["grass_tuft_b", [22.0, 50.0], false],
	["flower_fireweed", [60.0], false],
	["flower_lupine", [60.0], false],
	["flower_balsamroot", [60.0], false],
	["log_a", [45.0, 250.0], true],
	["log_b", [45.0, 250.0], true],
	["stump_a", [35.0, 120.0], true],
]
const TREES: Array = [
	["conifer_spruce_a", 0.8, 1.15, 3.0, 0.3],
	["conifer_spruce_b", 0.8, 1.2, 3.0, 0.24],
	["conifer_fir_a", 0.8, 1.25, 2.5, 0.2],
	["conifer_lodgepole_a", 0.8, 1.1, 2.5, 0.24],
	["conifer_sapling_a", 0.6, 1.5, 1.5, 0.05],
]
const ASPENS: Array = [["aspen_a", 0.14], ["aspen_b", 0.17]]
const ROCKS: Array[String] = ["rock_boulder", "rock_slab", "rock_block", "rock_tall"]
const LOGS: Array = [["log_a", 7.0, 0.32], ["log_b", 8.5, 0.38]]
const CHARRED := Color(0.2, 0.17, 0.16)

var rng := RandomNumberGenerator.new()
var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var ridges := FastNoiseLite.new()
var patches := FastNoiseLite.new()
var forest := FastNoiseLite.new()
var clumps := FastNoiseLite.new()
var groves := FastNoiseLite.new()
var drifts := FastNoiseLite.new()
var ferns := FastNoiseLite.new()

var heights := PackedFloat32Array()
var river_dist := PackedFloat32Array()
var river_s := PackedFloat32Array() ## Distance along the river of the nearest river point.
var trail_dist := PackedFloat32Array()
var road_dist := PackedFloat32Array()
var lake_mask := PackedByteArray()
var river_pts := PackedVector2Array() ## Dense river points, 1 m apart.
var gorge_pts := PackedVector2Array() ## The river points inside the gorge.
var gorge_bank := PackedFloat32Array()
var trail_h := PackedFloat32Array() ## Graded height of the nearest trail or road point.
var river_bank := PackedFloat32Array() ## Bank height at each river point.
var trails: Array[PackedVector2Array] = []
var roads: Array[PackedVector2Array] = []
var lake_levels: Array[float] = []
var _gorge_s := Vector2() ## River distances where the gorge starts and ends.
var _waterfall_s := 0.0
var _climb_out := Vector2()

var scene_root: Node3D


func _initialize() -> void:
	rng.seed = 20261219
	_setup_noise()
	var t0 := Time.get_ticks_msec()
	_build_paths()
	_build_river_profile()
	print("paths %d ms" % (Time.get_ticks_msec() - t0))
	_build_heights()
	print("heights %d ms" % (Time.get_ticks_msec() - t0))
	if "--preview" in OS.get_cmdline_user_args():
		_write_preview(OS.get_cmdline_user_args()[-1])
		quit()
		return
	_write_map(MAP_PATH)
	if "--map" in OS.get_cmdline_user_args():
		quit()
		return
	await process_frame
	_build_scene()
	print("done %d ms" % (Time.get_ticks_msec() - t0))
	quit()


func _setup_noise() -> void:
	hills.seed = 31
	hills.frequency = 1.0 / 300.0
	hills.fractal_octaves = 4
	detail.seed = 32
	detail.frequency = 1.0 / 35.0
	detail.fractal_octaves = 2
	ridges.seed = 33
	ridges.frequency = 1.0 / 160.0
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 4
	patches.seed = 34
	patches.frequency = 1.0 / 70.0
	patches.fractal_octaves = 3
	forest.seed = 41
	forest.frequency = 1.0 / 140.0
	forest.fractal_octaves = 3
	clumps.seed = 42
	clumps.frequency = 1.0 / 28.0
	clumps.fractal_octaves = 1
	groves.seed = 43
	groves.frequency = 1.0 / 90.0
	groves.fractal_octaves = 2
	drifts.seed = 44
	drifts.frequency = 1.0 / 38.0
	drifts.fractal_octaves = 2
	ferns.seed = 45
	ferns.frequency = 1.0 / 16.0
	ferns.fractal_octaves = 1


static func _gauss(x: float, z: float, cx: float, cz: float, sx: float, sz: float) -> float:
	return exp(-((x - cx) * (x - cx) / (2.0 * sx * sx) + (z - cz) * (z - cz) / (2.0 * sz * sz)))


static func _place(place_name: String) -> Vector2:
	return Content.place_xz(place_name)


# --- Zones ----------------------------------------------------------------------

func _burn(x: float, z: float) -> float:
	var e := Vector2((x - 460.0) / 220.0, (z + 40.0) / 300.0).length()
	return 1.0 - smoothstep(0.85, 1.05, e + patches.get_noise_2d(x, z) * 0.25)


func _meadow(x: float, z: float) -> float:
	var cabin := Vector2((x - 60.0) / 230.0, (z - 650.0) / 300.0).length()
	var wallow := Vector2(x / 210.0, (z + 300.0) / 150.0).length()
	var e := minf(cabin, wallow) + patches.get_noise_2d(x + 500.0, z) * 0.2
	return 1.0 - smoothstep(0.8, 1.1, e)


## Lodgepole Deeps: dense, dark, all lodgepole.
func _deeps(x: float, z: float) -> float:
	var e := Vector2((x - 500.0) / 320.0, (z + 640.0) / 250.0).length()
	return 1.0 - smoothstep(0.75, 1.05, e + patches.get_noise_2d(x - 300.0, z) * 0.15)


func _plateau(x: float, z: float) -> float:
	var e := Vector2((x + 660.0) / 330.0, (z + 700.0) / 270.0).length()
	return 1.0 - smoothstep(0.75, 1.12, e)


func _aspen(x: float, z: float, h: float) -> float:
	var grove := smoothstep(0.3, 0.52, groves.get_noise_2d(x, z))
	var b := _burn(x, z)
	var burn_edge := smoothstep(0.2, 0.45, b) * (1.0 - smoothstep(0.5, 0.65, b))
	return maxf(grove, burn_edge * 0.8) * (1.0 - smoothstep(110.0, 150.0, h)) * (1.0 - _deeps(x, z))


func _forest_density(x: float, z: float, h: float) -> float:
	var density := smoothstep(-0.3, 0.3, forest.get_noise_2d(x, z))
	density = maxf(density, _deeps(x, z) * 1.15)
	density *= 1.0 - _meadow(x, z) * 0.93
	density *= 1.0 - smoothstep(TREE_LINE - 30.0, TREE_LINE, h) * 0.85
	density *= 1.0 - _plateau(x, z) * 0.6
	return density


# --- Shape of the land ------------------------------------------------------------

## Height before the river, lakes and pads are cut in.
func _land(x: float, z: float) -> float:
	var floor_h := 20.0 + 55.0 * smoothstep(1000.0, -650.0, z)
	var h := floor_h + hills.get_noise_2d(x, z) * 12.0 + detail.get_noise_2d(x, z) * 1.2
	# The mountain wall around the valley: wider on the west, where the talus,
	# the plateau and the mine lie inside it.
	var half_w := (830.0 if x < 20.0 else 700.0) + 50.0 * sin(z / 260.0)
	var u := absf(x - 20.0) - half_w
	var v := -z - 780.0
	var outside := maxf(u, v) + ridges.get_noise_2d(x * 0.7, z * 0.7) * 40.0
	var wall := smoothstep(-60.0, 200.0, outside)
	var peaks := 260.0 + ridges.get_noise_2d(x, z) * 150.0 + hills.get_noise_2d(x * 0.5, z * 0.5) * 60.0
	h += pow(wall, 1.25) * peaks
	# Widow's Pass: a smooth corridor climbing to a saddle at pass_top.
	var edge := absf(x - 10.0 + hills.get_noise_2d(z, 50.0) * 60.0)
	var corridor := 1.0 - smoothstep(100.0, 220.0, edge)
	var climb := floor_h + 228.0 * smoothstep(-440.0, -965.0, z) - 25.0 * smoothstep(-965.0, -1024.0, z)
	corridor *= smoothstep(-380.0, -520.0, z)
	h = lerpf(h, climb + detail.get_noise_2d(x, z) * 2.0, corridor)
	# The cornice: east of the saddle the ground drops away.
	h -= 70.0 * smoothstep(70.0, 120.0, x) * (1.0 - smoothstep(25.0, 80.0, absf(z + 935.0))) * (1.0 - smoothstep(170.0, 230.0, x))
	# The talus fields: a long boulder ramp up to the western cliffs.
	var talus := smoothstep(170.0, -20.0, z) * smoothstep(-560.0, -400.0, z)
	h += 170.0 * smoothstep(-540.0, -870.0, x) * talus
	# Ridges and knolls.
	h += 80.0 * _gauss(x, z, 480.0, -40.0, 170.0, 260.0)    # the burned ridge
	h += 45.0 * _gauss(x, z, 470.0, -620.0, 240.0, 170.0)   # Lodgepole Deeps' hills
	h += 16.0 * _gauss(x, z, 185.0, -485.0, 40.0, 40.0)     # the den knoll
	h += 22.0 * _gauss(x, z, -60.0, -110.0, 45.0, 45.0)     # ridge_north
	h += 26.0 * _gauss(x, z, -250.0, 300.0, 80.0, 80.0)     # ridge_west
	h += 85.0 * _gauss(x, z, -700.0, 350.0, 120.0, 120.0)   # the mine's hill
	# The Glass Lakes plateau.
	var p := _plateau(x, z)
	h = lerpf(h, maxf(h, 228.0 + hills.get_noise_2d(x * 2.0, z * 2.0) * 6.0), p)
	# Elk Wallow: a low, flat, boggy meadow.
	var w := 1.0 - smoothstep(0.55, 1.0, Vector2(x / 220.0, (z + 300.0) / 160.0).length())
	h = lerpf(h, floor_h - 6.0 + detail.get_noise_2d(x, z) * 0.6, w)
	return h


## Builds the dense river, trail and road points.
func _build_paths() -> void:
	river_pts = _smooth_path(RIVER, 1.0)
	for t in TRAILS:
		trails.append(_smooth_path(_resolve(t), 0.5))
	for r in ROADS:
		roads.append(_smooth_path(_resolve(r), 0.5))
	_gorge_s = Vector2(_river_s_near(GORGE_FROM), _river_s_near(GORGE_TO))
	_waterfall_s = _river_s_near(WATERFALL_AT)
	_climb_out = _place("gorge_climb_out")
	var s := 0.0
	for i in river_pts.size():
		if i > 0:
			s += river_pts[i].distance_to(river_pts[i - 1])
		if s >= _gorge_s.x - 30.0 and s <= _gorge_s.y + 10.0:
			gorge_pts.append(river_pts[i])


func _river_s_near(p: Vector2) -> float:
	var best := INF
	var best_s := 0.0
	var s := 0.0
	for i in river_pts.size():
		if i > 0:
			s += river_pts[i].distance_to(river_pts[i - 1])
		var d := river_pts[i].distance_to(p)
		if d < best:
			best = d
			best_s = s
	return best_s


func _resolve(points: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Variant in points:
		out.append(_place(p) if p is String else p)
	return out


## Catmull-Rom through the points (open ends), resampled every `step` m.
static func _smooth_path(points: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i in n - 1:
		var p0: Vector2 = points[maxi(i - 1, 0)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p3: Vector2 = points[mini(i + 2, n - 1)]
		var steps := maxi(int(p1.distance_to(p2) / step), 1)
		for k in steps:
			out.append(_catmull_rom(p0, p1, p2, p3, float(k) / steps))
	out.append(points[n - 1])
	return out


static func _catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## Bank height along the river: never rises downstream, with the waterfall's step.
func _build_river_profile() -> void:
	river_bank.resize(river_pts.size())
	var bank := INF
	var s := 0.0
	for i in river_pts.size():
		if i > 0:
			s += river_pts[i].distance_to(river_pts[i - 1])
		var p := river_pts[i]
		var land := _land(p.x, p.y)
		if s > _waterfall_s - 1.0 and s <= _waterfall_s + 1.0:
			bank -= WATERFALL_DROP * 0.5
		bank = minf(bank - 0.012, land - 0.5)
		river_bank[i] = bank
		if s >= _gorge_s.x - 30.0 and s <= _gorge_s.y + 10.0:
			gorge_bank.append(bank)


func water_level_at(i: int) -> float:
	return river_bank[clampi(i, 0, river_bank.size() - 1)] - WATER_BELOW_BANK


## Distance to the nearest of `points` (and that point's index) for every
## pixel, by sweeping nearest-point labels across the grid. Close to exact.
func _distance_field(points: PackedVector2Array, dist: PackedFloat32Array, nearest: PackedInt32Array) -> void:
	dist.resize(SIZE * SIZE)
	dist.fill(INF)
	nearest.resize(SIZE * SIZE)
	nearest.fill(-1)
	for i in points.size():
		var c := roundi(points[i].x) + HALF
		var r := roundi(points[i].y) + HALF
		if c < 0 or r < 0 or c >= SIZE or r >= SIZE:
			continue
		var idx := r * SIZE + c
		var d := Vector2(c - HALF, r - HALF).distance_to(points[i])
		if d < dist[idx]:
			dist[idx] = d
			nearest[idx] = i
	var forward: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
	var backward: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1)]
	for pass_index in 2:
		var offsets := forward if pass_index == 0 else backward
		var r0 := 0 if pass_index == 0 else SIZE - 1
		var r1 := SIZE if pass_index == 0 else -1
		var step := 1 if pass_index == 0 else -1
		var r := r0
		while r != r1:
			var c := r0
			while c != r1:
				var idx := r * SIZE + c
				var px := float(c - HALF)
				var pz := float(r - HALF)
				var best := dist[idx]
				var best_i := nearest[idx]
				for o in offsets:
					var cc := c + o.x
					var rr := r + o.y
					if cc < 0 or rr < 0 or cc >= SIZE or rr >= SIZE:
						continue
					var ni := nearest[rr * SIZE + cc]
					if ni < 0 or ni == best_i:
						continue
					var q := points[ni]
					var d := sqrt((q.x - px) * (q.x - px) + (q.y - pz) * (q.y - pz))
					if d < best:
						best = d
						best_i = ni
				dist[idx] = best
				nearest[idx] = best_i
				c += step
			r += step


## Distance to the nearest path point, only out to `reach` meters.
func _stamp_paths(paths: Array[PackedVector2Array], reach: int, out: PackedFloat32Array) -> void:
	out.resize(SIZE * SIZE)
	out.fill(INF)
	for path in paths:
		for p in path:
			var c := roundi(p.x) + HALF
			var r := roundi(p.y) + HALF
			for dr in range(-reach, reach + 1):
				var rr := r + dr
				if rr < 0 or rr >= SIZE:
					continue
				for dc in range(-reach, reach + 1):
					var cc := c + dc
					if cc < 0 or cc >= SIZE:
						continue
					var idx := rr * SIZE + cc
					var d := Vector2(cc - HALF, rr - HALF).distance_to(p)
					if d < out[idx]:
						out[idx] = d


func _build_heights() -> void:
	var nearest := PackedInt32Array()
	_distance_field(river_pts, river_dist, nearest)
	var gorge_dist := PackedFloat32Array()
	var gorge_nearest := PackedInt32Array()
	_distance_field(gorge_pts, gorge_dist, gorge_nearest)
	print("distance fields done")
	_stamp_paths(trails, 7, trail_dist)
	_stamp_paths(roads, 7, road_dist)
	var river_s_of := PackedFloat32Array()
	river_s_of.resize(river_pts.size())
	var s := 0.0
	for i in river_pts.size():
		if i > 0:
			s += river_pts[i].distance_to(river_pts[i - 1])
		river_s_of[i] = s
	river_s.resize(SIZE * SIZE)
	for i in LAKES.size():
		var c: Vector2 = LAKES[i][0]
		lake_levels.append(_land(c.x, c.y) - 0.3)
	lake_mask.resize(SIZE * SIZE)
	lake_mask.fill(0)
	var pads: Array = []
	for pad in PADS:
		var p := _place(pad[0])
		pads.append([p, float(pad[1]), _land(p.x, p.y)])

	heights.resize(SIZE * SIZE)
	for row in SIZE:
		var z := float(row - HALF)
		for col in SIZE:
			var x := float(col - HALF)
			var idx := row * SIZE + col
			var h := _land(x, z)
			var ni := nearest[idx]
			var d := river_dist[idx]
			var rs := river_s_of[ni] if ni >= 0 else 0.0
			river_s[idx] = rs
			var bank := river_bank[ni] if ni >= 0 else h
			var gd := gorge_dist[idx]
			var gi := gorge_nearest[idx]
			# The gorge: raised shoulders fading out toward its mouth, then the
			# slot canyon cut through them.
			var gorge := (1.0 - smoothstep(70.0, 190.0, gd)) * smoothstep(30.0, 150.0, Vector2(x, z).distance_to(GORGE_TO))
			# The valley floor eases down to the river outside the gorge.
			h = lerpf(h, bank, (1.0 - smoothstep(5.0, 45.0, d)) * (1.0 - gorge))
			if gorge > 0.0 and gi >= 0:
				h += 38.0 * gorge
				# A side gully at gorge_climb_out is the one way up the walls.
				var gully := 1.0 - smoothstep(0.0, 18.0, _dist_to_segment(Vector2(x, z), gorge_pts[gi], _climb_out))
				var steep := lerpf(2.6, 0.6, gully)
				h = lerpf(h, minf(h, gorge_bank[gi] + maxf(gd - 13.0, 0.0) * steep), smoothstep(0.0, 0.3, gorge))
			# Channel.
			h -= CHANNEL_DEPTH * (1.0 - smoothstep(1.5, 4.0, d))
			# Ravine on the way to the mine.
			# Lakes.
			for li in LAKES.size():
				var lc: Vector2 = LAKES[li][0]
				var lr: float = LAKES[li][1]
				var ld := Vector2(x, z).distance_to(lc) + patches.get_noise_2d(x * 3.0, z * 3.0) * lr * 0.15
				if ld < lr * 1.6:
					var level := lake_levels[li]
					var bottom := level - float(LAKES[li][2]) * (1.0 - pow(clampf(ld / lr, 0.0, 1.0), 2.0)) - 0.3
					h = lerpf(minf(h, bottom), h, smoothstep(lr * 0.85, lr * 1.6, ld))
					if ld < lr:
						lake_mask[idx] = li + 1
			# Building sites.
			for pad: Array in pads:
				var pd := Vector2(x, z).distance_to(pad[0])
				var pr: float = pad[1]
				if pd < pr * 2.0:
					h = lerpf(pad[2], h, smoothstep(pr * 0.7, pr * 2.0, pd))
			heights[idx] = h
		if row % 512 == 0:
			print("heights row ", row)
	_carve_ravine()
	_grade_paths()


## Cuts a walkable shelf along every trail and road: the ground within a
## few meters eases to a smoothed height profile of the path.
func _grade_paths() -> void:
	var all: Array[PackedVector2Array] = []
	all.append_array(trails)
	all.append_array(roads)
	var profiles: Array[PackedFloat32Array] = []
	for path in all:
		var raw := PackedFloat32Array()
		raw.resize(path.size())
		for i in path.size():
			raw[i] = ground_at(path[i].x, path[i].y)
		# Smooth over about 30 m (paths are sampled every 0.5 m).
		var smooth := PackedFloat32Array()
		smooth.resize(path.size())
		var window := 30
		var sum := 0.0
		var count := 0
		for i in range(-window, path.size() + window):
			var add := i + window
			if add < path.size():
				sum += raw[add]
				count += 1
			var drop := i - window - 1
			if drop >= 0 and drop < path.size():
				sum -= raw[drop]
				count -= 1
			if i >= 0 and i < path.size():
				smooth[i] = sum / maxf(count, 1)
		profiles.append(smooth)
	trail_h.resize(SIZE * SIZE)
	var best := PackedFloat32Array()
	best.resize(SIZE * SIZE)
	best.fill(INF)
	var reach := 6
	for pi in all.size():
		var path := all[pi]
		var prof := profiles[pi]
		for i in path.size():
			var p := path[i]
			var c := roundi(p.x) + HALF
			var r := roundi(p.y) + HALF
			for dr in range(-reach, reach + 1):
				var rr := r + dr
				if rr < 0 or rr >= SIZE:
					continue
				for dc in range(-reach, reach + 1):
					var cc := c + dc
					if cc < 0 or cc >= SIZE:
						continue
					var idx := rr * SIZE + cc
					var d := Vector2(cc - HALF, rr - HALF).distance_to(p)
					if d < best[idx]:
						best[idx] = d
						trail_h[idx] = prof[i]
	for idx in SIZE * SIZE:
		var d := best[idx]
		if d < float(reach) and river_dist[idx] > 4.0:
			heights[idx] = lerpf(heights[idx], trail_h[idx], 1.0 - smoothstep(2.0, float(reach), d))


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## A narrow ravine along the mine trail, between `ravine` and the tailings.
func _carve_ravine() -> void:
	var a := _place("ravine") + Vector2(70.0, 30.0)
	var b := _place("ravine") + Vector2(-80.0, -50.0)
	for row in range(int(minf(a.y, b.y)) - 40 + HALF, int(maxf(a.y, b.y)) + 40 + HALF):
		for col in range(int(minf(a.x, b.x)) - 40 + HALF, int(maxf(a.x, b.x)) + 40 + HALF):
			if row < 0 or col < 0 or row >= SIZE or col >= SIZE:
				continue
			var p := Vector2(col - HALF, row - HALF)
			var d := _dist_to_segment(p, a, b)
			if d < 30.0:
				var idx := row * SIZE + col
				heights[idx] -= 10.0 * (1.0 - smoothstep(4.0, 30.0, d))


func height_at(x: float, z: float) -> float:
	var col := clampi(roundi(x) + HALF, 0, SIZE - 1)
	var row := clampi(roundi(z) + HALF, 0, SIZE - 1)
	return heights[row * SIZE + col]


func ground_at(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, SIZE - 1.001)
	var fz := clampf(z + HALF, 0.0, SIZE - 1.001)
	var c := int(fx)
	var r := int(fz)
	var top := lerpf(heights[r * SIZE + c], heights[r * SIZE + c + 1], fx - c)
	var bottom := lerpf(heights[(r + 1) * SIZE + c], heights[(r + 1) * SIZE + c + 1], fx - c)
	return lerpf(top, bottom, fz - r)


func _slope_deg(col: int, row: int) -> float:
	var c0 := clampi(col - 1, 0, SIZE - 1)
	var c1 := clampi(col + 1, 0, SIZE - 1)
	var r0 := clampi(row - 1, 0, SIZE - 1)
	var r1 := clampi(row + 1, 0, SIZE - 1)
	var gx := (heights[row * SIZE + c1] - heights[row * SIZE + c0]) / float(c1 - c0)
	var gz := (heights[r1 * SIZE + col] - heights[r0 * SIZE + col]) / float(r1 - r0)
	return rad_to_deg(atan(sqrt(gx * gx + gz * gz)))


# --- Terrain maps -------------------------------------------------------------

func _texture_at(col: int, row: int) -> Tex:
	var x := float(col - HALF)
	var z := float(row - HALF)
	var idx := row * SIZE + col
	var h := heights[idx]
	var slope := _slope_deg(col, row)
	var d := river_dist[idx]
	if d < 3.2 or lake_mask[idx] > 0:
		return Tex.CREEK_BED
	if trail_dist[idx] < 1.1 + detail.get_noise_2d(x * 3.0, z * 3.0) * 0.3:
		return Tex.DIRT
	if road_dist[idx] < 1.8 + detail.get_noise_2d(x * 3.0, z * 3.0) * 0.3:
		return Tex.GRAVEL
	for pad in PADS:
		if pad[0] in ["trailhead", "drill_camp", "helipad", "mine_tailings"]:
			if Vector2(x, z).distance_to(_place(pad[0])) < float(pad[1]) * 0.8:
				return Tex.GRAVEL
	if slope > 38.0:
		return Tex.ROCK
	if h > SNOW_LINE + patches.get_noise_2d(x, z) * 25.0:
		return Tex.SNOW
	if slope > 30.0:
		return Tex.ROCK
	if _burn(x, z) > 0.5:
		return Tex.ASH
	if d < 9.0 and (d < 4.0 or patches.get_noise_2d(x * 2.0, z * 2.0) > 0.1):
		return Tex.GRAVEL
	if x < -560.0 and z > -460.0 and z < 80.0 and slope > 16.0:
		return Tex.ROCK # The talus fields.
	if h > TREE_LINE + 10.0 and patches.get_noise_2d(x * 1.5, z * 1.5) > 0.25:
		return Tex.ROCK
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
	print("textures classified")
	for row in SIZE:
		for col in SIZE:
			var idx := row * SIZE + col
			height_img.set_pixel(col, row, Color(heights[idx], 0.0, 0.0, 1.0))
			var tex: int = classes[idx]
			var walkable := _slope_deg(col, row) < 40.0 and tex != Tex.CREEK_BED
			var ctrl: int = _blend_bits(classes, col, row) | Terrain3DUtil.enc_nav(walkable)
			control_img.set_pixel(col, row, Color(Terrain3DUtil.as_float(ctrl), 0.0, 0.0, 1.0))
			var x := float(col - HALF)
			var z := float(row - HALF)
			var v := patches.get_noise_2d(x * 0.5, z * 0.5)
			var tint := Color(1.0 + v * 0.06, 1.0 + v * 0.03, 1.0 - v * 0.05, 0.5)
			color_img.set_pixel(col, row, tint)
	return [height_img, control_img, color_img]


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
	for id in MODELS.size():
		var model: Array = MODELS[id]
		assets.set_mesh_asset(id, _mesh_asset(model[0], load(MODEL_DIR + model[0] + ".tscn"), model[1], model[2]))
	ResourceSaver.save(assets, ASSETS_PATH)
	assets.take_over_path(ASSETS_PATH)
	return assets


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


# --- Placement ------------------------------------------------------------------

var _xforms: Array[Array] = []
var _colors: Array[Array] = []
var _trunks: Dictionary[Vector2i, Array] = {}
var _model_ids: Dictionary[String, int] = {}
var _ground_colors: StylePreset
## Places kept clear of trees and rocks (buildings, camps): [center, radius].
var _clearings: Array = []


func _put(model_name: String, xform: Transform3D, color: Color) -> void:
	var id: int = _model_ids[model_name]
	_xforms[id].append(xform)
	_colors[id].append(color)


func _add_trunk(x: float, z: float, radius: float) -> void:
	var key := Vector2i(floori(x / 4.0), floori(z / 4.0))
	if not _trunks.has(key):
		_trunks[key] = []
	_trunks[key].append(Vector3(x, z, radius))


func _near_trunk(x: float, z: float, clearance: float) -> bool:
	var cx := floori(x / 4.0)
	var cz := floori(z / 4.0)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for t: Vector3 in _trunks.get(Vector2i(cx + dx, cz + dz), []):
				if Vector2(t.x - x, t.y - z).length() < clearance + t.z:
					return true
	return false


func _in_clearing(x: float, z: float, grow: float) -> bool:
	for c: Array in _clearings:
		if Vector2(x, z).distance_to(c[0]) < float(c[1]) + grow:
			return true
	return false


## A random point in a grid cell, or [] if it is off the map or too close to
## a trail, road, river or lake. Else [x, z, map index].
func _cell_point(gx: int, gz: int, spacing: float, trail_clear: float, river_clear: float) -> Array:
	var x := -HALF + (gx + rng.randf()) * spacing
	var z := -HALF + (gz + rng.randf()) * spacing
	if absf(x) > HALF - 4.0 or absf(z) > HALF - 4.0:
		return []
	var idx := clampi(roundi(z) + HALF, 1, SIZE - 2) * SIZE + clampi(roundi(x) + HALF, 1, SIZE - 2)
	if trail_dist[idx] < trail_clear or road_dist[idx] < trail_clear + 0.8 or river_dist[idx] < river_clear:
		return []
	if lake_mask[idx] > 0:
		return []
	return [x, z, idx]


func _pick_tree(x: float, z: float, h: float, idx: int) -> int:
	var weights: Array[float] = []
	var total := 0.0
	var deeps := _deeps(x, z)
	for t in TREES:
		var w: float = t[3]
		match t[0]:
			"conifer_fir_a":
				w *= 1.0 + smoothstep(120.0, 200.0, h) * 3.0
			"conifer_lodgepole_a":
				w *= 1.0 + smoothstep(0.05, 0.45, _burn(x, z)) * 3.0 + deeps * 12.0
			"conifer_spruce_a", "conifer_spruce_b":
				w *= (1.0 + (1.0 - smoothstep(10.0, 60.0, river_dist[idx])) * 1.5) * (1.0 - deeps * 0.8)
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
	for pad in PADS:
		_clearings.append([_place(pad[0]), float(pad[1]) + 4.0])
	for extra in ["cabin_porch", "june_cabin", "rook_cabin", "outfitter_camp", "drill_camp", "helipad", "mine_entrance"]:
		_clearings.append([_place(extra), 18.0])
	var tree_cols := InstanceCollisionData.new()
	tree_cols.shape_kind = InstanceCollisionData.ShapeKind.CYLINDER
	var rock_cols := InstanceCollisionData.new()
	rock_cols.shape_kind = InstanceCollisionData.ShapeKind.BOX
	var log_cols := InstanceCollisionData.new()
	log_cols.shape_kind = InstanceCollisionData.ShapeKind.BOX
	_place_trees(tree_cols)
	print("trees placed")
	_place_rocks(rock_cols)
	_place_deadwood(tree_cols, log_cols)
	_place_ground_cover()
	print("ground cover placed")
	var counts := []
	for i in MODELS.size():
		var xforms: Array[Transform3D] = []
		xforms.assign(_xforms[i])
		terrain.instancer.add_transforms(i, xforms, PackedColorArray(_colors[i]))
		counts.append("%s %d" % [MODELS[i][0], xforms.size()])
	print("placed: ", ", ".join(counts))
	return [tree_cols, rock_cols, log_cols]


func _place_trees(cols: InstanceCollisionData) -> void:
	var spacing := 4.4
	var cells := int(SIZE / spacing)
	for gz in cells:
		for gx in cells:
			var p := _cell_point(gx, gz, spacing, 3.5, 7.0)
			if p.is_empty():
				continue
			var x: float = p[0]
			var z: float = p[1]
			var idx: int = p[2]
			var h := heights[idx]
			var slope := _slope_deg(idx % SIZE, idx / SIZE)
			if slope > 34.0 or h > TREE_LINE + 20.0 or _in_clearing(x, z, 0.0):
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
					var s := rng.randf_range(0.12, 0.3)
					_put("conifer_sapling_a", Transform3D(tilt.scaled(Vector3.ONE * s), Vector3(x, ground_at(x, z) - 0.05, z)),
						_shade(0.95, 1.15, 0.06))
				continue
			var density := _forest_density(x, z, h) * lerpf(0.55, 1.25, clumps.get_noise_2d(x, z) * 0.5 + 0.5)
			var aspen := _aspen(x, z, h)
			var high := smoothstep(TREE_LINE - 30.0, TREE_LINE + 20.0, h)
			if rng.randf() < density:
				if rng.randf() < aspen * 0.7:
					_place_aspen(cols, x, z, h, tilt, rng.randf_range(0.8, 1.2))
				else:
					var kind := _pick_tree(x, z, h, idx)
					var scale := rng.randf_range(TREES[kind][1], TREES[kind][2]) * lerpf(1.0, 0.55, high)
					_put(TREES[kind][0], Transform3D(tilt.scaled(Vector3.ONE * scale), Vector3(x, h - 0.4, z)),
						_shade(0.82, 1.12, 0.06) * lerpf(1.0, 0.85, _deeps(x, z)))
					var radius: float = TREES[kind][4] * scale * 1.2
					if radius > 0.1:
						cols.add(Vector3(x, h + 2.5, z), Vector3(radius, 6.0, 0.0))
					_add_trunk(x, z, maxf(radius, 0.1))
			elif aspen > 0.3 and rng.randf() < aspen * 0.3:
				_place_aspen(cols, x, z, h, tilt, rng.randf_range(0.55, 1.1))
			elif density > 0.2 and rng.randf() < 0.22:
				var s := rng.randf_range(0.25, 0.7)
				_put("conifer_sapling_a", Transform3D(tilt.scaled(Vector3.ONE * s), Vector3(x, ground_at(x, z) - 0.1, z)),
					_shade(0.9, 1.15, 0.06))
				_add_trunk(x, z, 0.1)


func _place_aspen(cols: InstanceCollisionData, x: float, z: float, h: float, tilt: Basis, scale: float) -> void:
	var kind: Array = ASPENS[rng.randi() % ASPENS.size()]
	var clone := groves.get_noise_2d(x * 3.0 + 400.0, z * 3.0)
	var v := rng.randf_range(0.92, 1.08)
	_put(kind[0], Transform3D(tilt.scaled(Vector3.ONE * scale), Vector3(x, h - 0.2, z)),
		Color((1.0 + clone * 0.12) * v, v, (1.0 - clone * 0.25) * v))
	var radius: float = kind[1] * scale * 1.3
	cols.add(Vector3(x, h + 2.5, z), Vector3(radius, 6.0, 0.0))
	_add_trunk(x, z, radius)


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
			if _in_clearing(x, z, 2.0):
				continue
			var slope := _slope_deg(idx % SIZE, idx / SIZE)
			var h := heights[idx]
			var talus := x < -560.0 and z > -460.0 and z < 80.0 and slope > 14.0
			var alpine := h > TREE_LINE - 10.0
			var woods := _forest_density(x, z, h) if not talus else 0.0
			var chance := 0.5 if talus else (0.08 if alpine else 0.025 + woods * 0.09)
			if slope > 45.0:
				chance = 0.0
			if rng.randf() > chance:
				continue
			var kind := rng.randi() % ROCKS.size()
			var scale := rng.randf_range(0.8, 2.4) if talus else rng.randf_range(0.4, 1.3)
			var aabb := aabbs[kind]
			var size := aabb.size * scale
			if not talus and _near_trunk(x, z, maxf(size.x, size.z) * 0.5 + 0.2):
				continue
			var sink := size.y * rng.randf_range(0.2, 0.4)
			var yaw := rng.randf() * TAU
			var pos := Vector3(x, h - sink, z)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), yaw, rng.randf_range(-0.2, 0.2)))
			var color := _shade(0.85, 1.1, 0.03)
			var moist := 1.0 - smoothstep(10.0, 50.0, river_dist[idx])
			color.a = 0.0 if talus or alpine else clampf(0.25 + woods * 0.9 + moist * 0.3, 0.0, 1.0)
			_put(ROCKS[kind], Transform3D(basis.scaled(Vector3.ONE * scale), pos), color)
			var center := Basis(Vector3.UP, yaw) * (aabb.get_center() * scale)
			cols.add(pos + center, size, yaw)
	_place_talus(cols, aabbs)


## The talus fields: a dense spill of boulders under the western cliffs.
func _place_talus(cols: InstanceCollisionData, aabbs: Array[AABB]) -> void:
	var spacing := 4.5
	for gz in int(560.0 / spacing):
		for gx in int(480.0 / spacing):
			var x := -1000.0 + (gx + rng.randf()) * spacing
			var z := -470.0 + (gz + rng.randf()) * spacing
			var idx := clampi(roundi(z) + HALF, 1, SIZE - 2) * SIZE + clampi(roundi(x) + HALF, 1, SIZE - 2)
			var slope := _slope_deg(idx % SIZE, idx / SIZE)
			if slope < 12.0 or slope > 48.0 or trail_dist[idx] < 2.5 or road_dist[idx] < 3.5:
				continue
			if rng.randf() > 0.3 + smoothstep(0.0, 0.5, patches.get_noise_2d(x * 2.0, z * 2.0)) * 0.4:
				continue
			var kind := rng.randi() % ROCKS.size()
			var scale := rng.randf_range(0.5, 1.9)
			var aabb := aabbs[kind]
			var size := aabb.size * scale
			var h := heights[idx]
			var pos := Vector3(x, h - size.y * rng.randf_range(0.15, 0.35), z)
			var yaw := rng.randf() * TAU
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), yaw, rng.randf_range(-0.3, 0.3)))
			var color := _shade(0.88, 1.12, 0.03)
			color.a = 0.0
			_put(ROCKS[kind], Transform3D(basis.scaled(Vector3.ONE * scale), pos), color)
			if scale > 0.9:
				var center := Basis(Vector3.UP, yaw) * (aabb.get_center() * scale)
				cols.add(pos + center, size, yaw)


func _place_deadwood(trunk_cols: InstanceCollisionData, log_cols: InstanceCollisionData) -> void:
	var spacing := 8.0
	var cells := int(SIZE / spacing)
	for gz in cells:
		for gx in cells:
			var p := _cell_point(gx, gz, spacing, 4.5, 6.0)
			if p.is_empty():
				continue
			var x: float = p[0]
			var z: float = p[1]
			var idx: int = p[2]
			var h := heights[idx]
			if _slope_deg(idx % SIZE, idx / SIZE) > 16.0 or _in_clearing(x, z, 3.0):
				continue
			var charred := _burn(x, z) > 0.5
			if rng.randf() > (0.14 if charred else _forest_density(x, z, h) * 0.2):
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
		var qi := clampi(roundi(q.y) + HALF, 0, SIZE - 1) * SIZE + clampi(roundi(q.x) + HALF, 0, SIZE - 1)
		if trail_dist[qi] < 2.5 or road_dist[qi] < 3.0:
			return
	var ha := ground_at(a.x, a.y)
	var hb := ground_at(b.x, b.y)
	var mid := maxf((ha + hb) * 0.5, ground_at(x, z) - 0.15)
	var pitch := atan2(hb - ha, length)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
	var center := Vector3(x, mid + radius * 0.55, z)
	_put(kind[0], Transform3D(basis.scaled(Vector3.ONE * s), center), color)
	for k in 3:
		var t := (k + 0.5) / 3.0 - 0.5
		var c := center + basis * Vector3(length * t, 0.0, 0.0)
		cols.add(c, Vector3(length / 3.0, radius * 1.8, radius * 1.8), yaw)
	_add_trunk(x, z, 0.0)


func _place_ground_cover() -> void:
	var spacing := 2.0
	var cells := int(SIZE / spacing)
	var grass: Color = _ground_colors.terrain_colors[Tex.GRASS]
	var grass_second: Color = _ground_colors.terrain_second_colors[Tex.GRASS]
	for gz in cells:
		for gx in cells:
			var p := _cell_point(gx, gz, spacing, 1.4, 3.0)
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
			var h := heights[idx]
			match tex:
				Tex.GRASS:
					if _in_clearing(x, z, -6.0):
						continue
					var drift := drifts.get_noise_2d(x, z)
					var bloom := smoothstep(0.12, 0.4, absf(drift)) * (0.35 + _meadow(x, z) * 0.65)
					bloom *= 1.0 - smoothstep(TREE_LINE, TREE_LINE + 40.0, h) * 0.5
					if roll < bloom * 0.4:
						model = "flower_lupine" if drift > 0.0 else "flower_balsamroot"
					elif roll < 0.62:
						model = "grass_tuft_a" if rng.randf() < 0.6 else "grass_tuft_b"
						color = tint
						scale = rng.randf_range(0.8, 1.4) * (1.25 if _meadow(x, z) > 0.5 and z < -100.0 else 1.0)
					elif roll < 0.645 and _forest_density(x, z, h) > 0.2:
						model = "shrub_a" if rng.randf() < 0.7 else "shrub_b"
				Tex.FOREST_FLOOR:
					var moist := 1.0 - smoothstep(10.0, 60.0, river_dist[idx])
					var fern := smoothstep(-0.25, 0.3, ferns.get_noise_2d(x, z)) * (0.45 + moist * 0.45)
					fern *= 1.0 - _deeps(x, z) * 0.6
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
					if _in_clearing(x, z, -4.0) or road_dist[idx] < 4.0:
						continue
					if roll < 0.25:
						model = "grass_tuft_a"
						color = tint
					elif roll < 0.32 and river_dist[idx] > 4.0:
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
	scene_root.name = "BasinGenerated"
	root.add_child(scene_root)

	var material := Terrain3DMaterial.new()
	material.world_background = Terrain3DMaterial.NOISE
	material.set_shader_param("world_noise_height", 30.0)
	material.set_shader_param("world_noise_offset", Vector3(0.0, 2.0, 0.0))
	material.set_shader_param("blend_sharpness", 0.75)
	material.projection_enabled = true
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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ZONE_DIR))
	ResourceSaver.save(material, ZONE_DIR + "terrain_material.tres")
	material.take_over_path(ZONE_DIR + "terrain_material.tres")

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
	_add_river()
	_add_lakes()
	_add_paths()
	_add_footbridges()
	_add_places()
	_add_boundary()
	_report_places()

	var packed := PackedScene.new()
	var err := packed.pack(scene_root)
	if err == OK:
		err = ResourceSaver.save(packed, ZONE_DIR + "basin_generated.tscn")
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


func _water_material() -> Material:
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
	return mat


func _add_river() -> void:
	var path := Path3D.new()
	path.name = "River"
	var curve := Curve3D.new()
	for i in range(0, river_pts.size(), 8):
		curve.add_point(Vector3(river_pts[i].x, water_level_at(i), river_pts[i].y))
	path.curve = curve
	_own(path, scene_root)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_width := 4.2
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_v := 0.0
	var along := 0.0
	for i in range(0, river_pts.size(), 2):
		var a := river_pts[maxi(i - 2, 0)]
		var b := river_pts[mini(i + 2, river_pts.size() - 1)]
		var tangent := (b - a).normalized()
		var normal := Vector2(tangent.y, -tangent.x)
		var p := river_pts[i]
		var y := water_level_at(i)
		var l := Vector3(p.x - normal.x * half_width, y, p.y - normal.y * half_width)
		var r := Vector3(p.x + normal.x * half_width, y, p.y + normal.y * half_width)
		var v := along / (half_width * 2.0)
		if i > 0:
			for pair in [[prev_l, 0.0, prev_v], [r, 1.0, v], [prev_r, 1.0, prev_v], [prev_l, 0.0, prev_v], [l, 0.0, v], [r, 1.0, v]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(pair[1], pair[2]))
				st.add_vertex(pair[0])
		prev_l = l
		prev_r = r
		prev_v = v
		along += 2.0
	var water := MeshInstance3D.new()
	water.name = "RiverWater"
	water.mesh = st.commit()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override = _water_material()
	_own(water, scene_root)
	water.add_to_group(&"water", true)

	var sound := AudioStreamPlayer3D.new()
	sound.name = "RiverSound"
	sound.set_script(load("res://scenes/zones/shared/path_audio_follower.gd"))
	sound.stream = load("res://audio/ambience/creek_loop.wav")
	sound.bus = &"Ambience"
	sound.autoplay = true
	sound.unit_size = 8.0
	sound.max_distance = 90.0
	sound.volume_db = 4.0
	_own(sound, path)


func _add_lakes() -> void:
	for i in LAKES.size():
		var c: Vector2 = LAKES[i][0]
		var r: float = LAKES[i][1]
		var mesh := CylinderMesh.new()
		mesh.top_radius = r * 1.15
		mesh.bottom_radius = r * 1.15
		mesh.height = 0.02
		mesh.radial_segments = 48
		mesh.rings = 1
		var water := MeshInstance3D.new()
		water.name = "Lake%d" % i
		water.mesh = mesh
		water.position = Vector3(c.x, lake_levels[i], c.y)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.material_override = _water_material()
		_own(water, scene_root)
		water.add_to_group(&"water", true)


func _add_paths() -> void:
	var holder := Node3D.new()
	holder.name = "Trails"
	_own(holder, scene_root)
	for i in trails.size():
		var path := Path3D.new()
		path.name = "Trail%d" % i
		var curve := Curve3D.new()
		for k in range(0, trails[i].size(), 8):
			var p := trails[i][k]
			curve.add_point(Vector3(p.x, height_at(p.x, p.y), p.y))
		path.curve = curve
		_own(path, holder)


## A footbridge wherever a trail crosses the river outside the gorge.
func _add_footbridges() -> void:
	var count := 0
	for path in trails:
		var was_wet := false
		for i in range(0, path.size(), 2):
			var p := path[i]
			var idx := clampi(roundi(p.y) + HALF, 0, SIZE - 1) * SIZE + clampi(roundi(p.x) + HALF, 0, SIZE - 1)
			var wet := river_dist[idx] < 2.0
			var rs := river_s[idx]
			var in_gorge := rs > _gorge_s.x - 40.0 and rs < _gorge_s.y + 20.0
			if wet and not was_wet and not in_gorge:
				var a := path[maxi(i - 6, 0)]
				var b := path[mini(i + 6, path.size() - 1)]
				var dir := Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
				var basis := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
				var bank := maxf(height_at(a.x, a.y), height_at(b.x, b.y))
				var bridge: StaticBody3D = load("res://scenes/zones/shared/footbridge.tscn").instantiate()
				bridge.name = "Footbridge%d" % count
				bridge.transform = Transform3D(basis, Vector3(p.x, bank + 0.15, p.y))
				_own(bridge, scene_root)
				count += 1
			was_wet = wet
	print("footbridges: ", count)


func _add_places() -> void:
	var holder := Node3D.new()
	holder.name = "Places"
	_own(holder, scene_root)
	var places := Content.places()
	for place_name: String in places:
		var p: Dictionary = places[place_name]
		if p.get("zone", "") == "mine_interior":
			continue
		var marker := Marker3D.new()
		marker.name = place_name
		var x := float(p["x"])
		var z := float(p["z"])
		marker.position = Vector3(x, ground_at(x, z), z)
		_own(marker, holder)
		marker.add_to_group(&"place", true)


func _report_places() -> void:
	var places := Content.places()
	for place_name: String in places:
		var p: Dictionary = places[place_name]
		if p.get("zone", "") == "mine_interior":
			continue
		var x := float(p["x"])
		var z := float(p["z"])
		var col := clampi(roundi(x) + HALF, 1, SIZE - 2)
		var row := clampi(roundi(z) + HALF, 1, SIZE - 2)
		var idx := row * SIZE + col
		var notes := []
		if _slope_deg(col, row) > 30.0:
			notes.append("steep %d" % int(_slope_deg(col, row)))
		if river_dist[idx] < 4.0:
			notes.append("in river")
		if lake_mask[idx] > 0:
			notes.append("in lake")
		print("place %-16s h %6.1f %s" % [place_name, heights[idx], " ".join(notes)])


func _add_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	_own(body, scene_root)
	var edge := float(HALF) - 2.0
	for side in [Vector3(edge, 0, 0), Vector3(-edge, 0, 0), Vector3(0, 0, edge), Vector3(0, 0, -edge)]:
		var shape := BoxShape3D.new()
		var along_x := absf(side.z) > 0.0
		shape.size = Vector3(SIZE + 8.0 if along_x else 4.0, 1600.0, 4.0 if along_x else SIZE + 8.0)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = side + side.normalized() * 2.0
		_own(col, body)


## Hillshaded map of the heights with water, trails and places, for checking
## the land's shape without building the scene.
func _write_preview(out_path: String) -> void:
	var scale := 2
	var n := SIZE / scale
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var light := Vector3(-1.0, 1.4, -1.0).normalized()
	for r in n:
		for c in n:
			var col := c * scale
			var row := r * scale
			var idx := row * SIZE + col
			var h := heights[idx]
			var c1 := mini(col + scale, SIZE - 1)
			var r1 := mini(row + scale, SIZE - 1)
			var nrm := Vector3(h - heights[row * SIZE + c1], float(scale), h - heights[r1 * SIZE + col]).normalized()
			var shade := clampf(nrm.dot(light), 0.0, 1.0)
			var t := clampf((h - 10.0) / 400.0, 0.0, 1.0)
			var base := Color(0.35, 0.55, 0.3).lerp(Color(0.75, 0.68, 0.55), t).lerp(Color.WHITE, smoothstep(0.7, 0.85, t))
			var x := float(col - HALF)
			var z := float(row - HALF)
			if _burn(x, z) > 0.5:
				base = base.lerp(Color(0.25, 0.22, 0.22), 0.6)
			var color := base * (0.35 + 0.75 * shade)
			if river_dist[idx] < 4.0 or lake_mask[idx] > 0:
				color = Color(0.2, 0.45, 0.75)
			elif trail_dist[idx] < 1.5:
				color = Color(0.9, 0.5, 0.2)
			elif road_dist[idx] < 2.0:
				color = Color(0.85, 0.8, 0.6)
			img.set_pixel(c, r, color)
	for place_name: String in Content.places():
		var p: Dictionary = Content.place(place_name)
		if p.get("zone", "") == "mine_interior":
			continue
		var pc := int((float(p["x"]) + HALF) / scale)
		var pr := int((float(p["z"]) + HALF) / scale)
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if pc + dx >= 0 and pr + dy >= 0 and pc + dx < n and pr + dy < n:
					img.set_pixel(pc + dx, pr + dy, Color(1, 0.1, 0.4))
	img.save_png(out_path)
	print("preview written to ", out_path)
	_report_preview_places()


func _report_preview_places() -> void:
	for place_name: String in Content.places():
		var p: Dictionary = Content.place(place_name)
		if p.get("zone", "") == "mine_interior":
			continue
		var col := clampi(roundi(float(p["x"])) + HALF, 1, SIZE - 2)
		var row := clampi(roundi(float(p["z"])) + HALF, 1, SIZE - 2)
		var idx := row * SIZE + col
		var notes := []
		if _slope_deg(col, row) > 28.0:
			notes.append("STEEP %d" % int(_slope_deg(col, row)))
		if river_dist[idx] < 4.0:
			notes.append("IN RIVER")
		if lake_mask[idx] > 0:
			notes.append("IN LAKE")
		print("place %-16s h %6.1f %s" % [place_name, heights[idx], " ".join(notes)])


## A hand-drawn style field map: parchment, hillshade, contour lines every
## 20 m, forest, meadows, the burn, rock and snow, water and trails.
func _write_map(path: String) -> void:
	var n := SIZE / 2
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var paper := Color("e9dcc0")
	var light := Vector3(-1.0, 1.6, -1.0).normalized()
	for r in n:
		for c in n:
			var col := c * 2
			var row := r * 2
			var idx := row * SIZE + col
			var x := float(col - HALF)
			var z := float(row - HALF)
			var h := heights[idx]
			var c1 := mini(col + 2, SIZE - 1)
			var r1 := mini(row + 2, SIZE - 1)
			var nrm := Vector3(h - heights[row * SIZE + c1], 2.0, h - heights[r1 * SIZE + col]).normalized()
			var shade := clampf(nrm.dot(light), 0.0, 1.0)
			var base := paper
			var slope := _slope_deg(col, row)
			var forest_d := _forest_density(x, z, h)
			if h > SNOW_LINE + patches.get_noise_2d(x, z) * 25.0 and slope < 40.0:
				base = Color("f4f1ea")
			elif slope > 34.0 or h > TREE_LINE + 15.0:
				base = Color("c9bfae")
			elif _burn(x, z) > 0.5:
				base = Color("9c8f84")
			elif forest_d > 0.45:
				base = Color("9fb27c").lerp(Color("7e9763"), clampf((forest_d - 0.45) * 2.0, 0.0, 1.0))
			elif _meadow(x, z) > 0.4:
				base = Color("d9dc9c")
			var color := base * (0.72 + 0.4 * shade)
			# Contours: thin lines every 20 m, bolder every 100 m.
			var band := fposmod(h, 20.0)
			var step_h := absf(h - heights[row * SIZE + c1]) + absf(h - heights[r1 * SIZE + col])
			if band < maxf(step_h * 0.6, 0.35):
				color = color.lerp(Color("8a6a46"), 0.55 if fposmod(h, 100.0) < 20.0 else 0.3)
			if river_dist[idx] < 4.5 or lake_mask[idx] > 0:
				color = Color("6d9ab8")
			elif river_dist[idx] < 6.0:
				color = color.lerp(Color("6d9ab8"), 0.5)
			elif trail_dist[idx] < 3.0 and (int(_trail_along(idx) / 3.0) % 4) < 3:
				color = Color("8c3b1e")
			elif road_dist[idx] < 2.0:
				color = Color("6b5a44")
			img.set_pixel(c, r, color)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	img.save_png(path)
	print("map written to ", path)


## A cheap "distance along" value for dashing trails on the map.
func _trail_along(idx: int) -> float:
	var x := idx % SIZE
	var z := idx / SIZE
	return float(x + z) * 0.5
