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
##   scenes/zones/basin/terrain_assets.tres  textures and instanced meshes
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
## The basin keeps its own assets (the test woods write the shared file with
## fewer models, which would break the ids appended here).
const ASSETS_PATH := ZONE_DIR + "terrain_assets.tres"
const MODEL_DIR := "res://art/models/painterly/"

## The field map Cal carries, drawn from the land (1024 px for 2048 m).
const MAP_PATH := "res://art/textures/ui/basin_map.png"

const SNOW_LINE := 300.0
const TREE_LINE := 205.0
const WATER_BELOW_BANK := 0.4
const CHANNEL_DEPTH := 1.2
## Steepest a graded trail may climb: the player walks up to 45 degrees.
const MAX_TRAIL_DEG := 30.0
## Half width of a path's flat shelf, and how far out it eases back to the land.
const BENCH_FLAT := 3.0
const BENCH_REACH := 8.0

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
	Vector2(-330, 232), Vector2(-288, 306), Vector2(-232, 346), Vector2(-150, 380), Vector2(40, 470),
	Vector2(130, 590), Vector2(170, 760), Vector2(200, 900), Vector2(215, 1040),
]
## Where the river drops over the waterfall (between these river distances
## the bed falls WATERFALL_DROP), and the gorge's ends, as river points.
const WATERFALL_AT := Vector2(-428, -288)
const WATERFALL_DROP := 14.0
const GORGE_FROM := Vector2(-430, -300)
const GORGE_TO := Vector2(-320, 245)

## Outside the door of Rook's cabin (its door faces away from the totems).
const ROOK_DOOR := Vector2(533, -604)
## In front of the drill camp's gate (the compound is fenced).
const DRILL_GATE := Vector2(-565, -621)
## How far a trail passes beside a place marked {"beside": place}, in meters.
const BESIDE := 3.0
## Trails, as place names or points. Each is a smooth path through them. An
## entry {"switchbacks": place or point, "width": w} climbs from the previous
## point to that one in zig-zag legs reaching w meters to each side, as many
## as it takes to keep the climb near SWITCHBACK_DEG. An entry {"beside": place}
## passes BESIDE meters to one side of the place (away from the river), where
## something stands on it: a trail camera, a person waiting.
const TRAILS: Array = [
	# Main trail: trailhead, June's, past the front of the cabin (Trail 1 and
	# 3 leave from its porch), up the valley to the pass.
	["trailhead", "june_gate", Vector2(30, 760), Vector2(38, 642), Vector2(54, 634), Vector2(70, 470),
		Vector2(40, 260), Vector2(10, 60), Vector2(30, -120), Vector2(80, -260), Vector2(70, -470), "pass_trail",
		Vector2(40, -770), Vector2(-25, -805), "frozen_elk", Vector2(45, -890), "pass_top", "pass_exit"],
	# West: the cabin's porch round its west side to the bluff, the gorge mouth
	# and up the gorge floor to the waterfall.
	["cabin_porch", Vector2(40, 636), Vector2(28, 633), Vector2(-90, 560), Vector2(-200, 420),
		Vector2(-226, 352), "ridge_west", {"beside": "gorge_mouth"}, Vector2(-352, 200),
		{"beside": "gorge_cam_1"}, "gorge_scat_1", {"beside": "gorge_cam_2"}, "gorge_scat_2",
		Vector2(-384, -104), Vector2(-389, -126), Vector2(-390, -150), {"beside": "gorge_cam_3"}, "waterfall"],
	# To the mine through the ravine, switchbacking up the mine's hill.
	[Vector2(-90, 560), Vector2(-300, 520), "ravine", Vector2(-505, 425),
		{"switchbacks": "mine_tailings", "width": 15.0}, "mine_entrance"],
	# East: the cabin's porch round its east side, over the burn to Lodgepole
	# Deeps, Rook's totems and round his cabin to its door.
	["cabin_porch", Vector2(40, 636), Vector2(53, 633), Vector2(200, 470), "ridge_east", "burn_edge",
		"burn_survey_1", "burn_survey_2", Vector2(500, -200), "deeps_edge", Vector2(470, -480), "rook_totems",
		Vector2(536, -596), ROOK_DOOR],
	# Rook's hidden route from his door toward the pass: along the foot of the
	# mountains, then a scramble of switchbacks up onto the pass trail.
	[ROOK_DOOR, Vector2(420, -700), "rook_route", Vector2(260, -720), Vector2(205, -692),
		{"switchbacks": Vector2(150, -668), "width": 18.0}, Vector2(100, -650), "pass_trail"],
	# Across the middle to Elk Wallow and the den lookout.
	[Vector2(10, 60), "ridge_north", "elk_wallow", Vector2(90, -380), "den_lookout"],
	# Gorge mouth to the talus, switchbacks up the boulders, then the ledge
	# under the cliffs onto the plateau, past the drill camp's gate and round
	# its fence to the lake.
	[{"beside": "gorge_mouth"}, Vector2(-480, 80), "talus_foot", Vector2(-650, -110), Vector2(-700, -200),
		{"switchbacks": "talus_top", "width": 26.0}, Vector2(-776, -405), Vector2(-750, -486),
		Vector2(-690, -510), "plateau_rim", DRILL_GATE, Vector2(-586, -627), "glass_lake"],
	# The way out of the gorge: up the side gully at gorge_climb_out and over
	# the rim to the main trail.
	[Vector2(-372, -52), "gorge_climb_out", Vector2(-292, -64), Vector2(-200, -40), Vector2(-100, 10),
		Vector2(10, 60)],
	# Up from the gorge floor to Theo's camp, on a shelf of the east wall.
	[Vector2(-384, -104), Vector2(-373, -106), Vector2(-363, -113), "theo_camp"],
	# From the main trail by the cabin through the home woods and over the
	# river to the helipad.
	[Vector2(38, 642), Vector2(75, 660), Vector2(118, 682), "helipad"],
]
## Steepest climb a run of switchbacks aims for, in degrees.
const SWITCHBACK_DEG := 19.0
## Jeep tracks: from the trailhead to Hollis's camp, and the drill road, which
## switchbacks up the face of the plateau.
const ROADS: Array = [
	["trailhead", Vector2(250, 860), Vector2(380, 640), "outfitter_camp"],
	["gorge_mouth", Vector2(-520, 160), Vector2(-560, -120), Vector2(-500, -260), Vector2(-580, -340),
		"drill_road", {"switchbacks": Vector2(-600, -525), "width": 40.0}, Vector2(-566, -612), "drill_camp"],
]
## The ledge from the top of the talus north onto the plateau, under the cliffs.
const TALUS_LEDGE: Array[Vector2] = [Vector2(-780, -335), Vector2(-748, -494)]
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
	# The wild forest (generate_wild_trees.gd and generate_wild_ground.gd).
	# Ids are positional: only ever append.
	["conifer_giant_spruce_a", [45.0, 130.0, 320.0, 800.0], true],
	["conifer_giant_spruce_b", [45.0, 130.0, 320.0, 800.0], true],
	["conifer_giant_fir_a", [45.0, 130.0, 320.0, 800.0], true],
	["conifer_spruce_c", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_spruce_d", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_fir_b", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_fir_c", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_lodgepole_b", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_lodgepole_c", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_broken_a", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_broken_b", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_leaning_a", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_lightning_a", [60.0, 160.0, 400.0, 900.0], true],
	["conifer_subalpine_a", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_subalpine_b", [40.0, 110.0, 280.0, 700.0], true],
	["larch_a", [40.0, 110.0, 280.0, 700.0], true],
	["larch_b", [40.0, 110.0, 280.0, 700.0], true],
	["conifer_sapling_b", [30.0, 70.0, 140.0, 260.0], true],
	["conifer_sapling_c", [30.0, 70.0, 140.0, 220.0], true],
	["snag_grey_a", [50.0, 150.0, 700.0], true],
	["snag_grey_b", [50.0, 150.0, 700.0], true],
	["snag_grey_c", [50.0, 150.0, 700.0], true],
	["burned_snag_b", [50.0, 150.0, 700.0], true],
	["burned_snag_c", [50.0, 150.0, 700.0], true],
	["aspen_c", [40.0, 120.0, 600.0], true],
	["aspen_d", [40.0, 120.0, 600.0], true],
	["aspen_dead_a", [40.0, 120.0, 600.0], true],
	["aspen_clawed", [40.0, 120.0, 600.0], true],
	["krummholz_a", [40.0, 160.0], true],
	["krummholz_b", [40.0, 160.0], true],
	["fern_sword_a", [24.0, 48.0], false],
	["fern_sword_b", [24.0, 48.0], false],
	["fern_bracken_a", [24.0, 48.0], false],
	["huckleberry_a", [24.0, 50.0], false],
	["devils_club_a", [28.0, 60.0], false],
	["moss_mound_a", [28.0, 55.0], false],
	["mushroom_cluster_a", [18.0], false],
	["grass_dry_tall_a", [24.0, 55.0], false],
	["grass_dry_tall_b", [24.0, 55.0], false],
	["sedge_a", [22.0, 48.0], false],
	["thistle_a", [24.0, 50.0], false],
	["dead_stalks_a", [24.0, 50.0], false],
	["branch_litter_a", [30.0], false],
	["log_mossy_a", [45.0, 130.0, 280.0], true],
	["log_mossy_b", [45.0, 130.0, 280.0], true],
	["log_charred_a", [45.0, 130.0, 280.0], true],
	["driftwood_a", [45.0, 130.0, 280.0], true],
	["root_plate_a", [55.0, 150.0, 380.0], true],
	["root_plate_b", [55.0, 150.0, 380.0], true],
	["stump_broken_tall_a", [40.0, 130.0], true],
	["stump_rotten_a", [35.0, 100.0], true],
	["stump_charred_a", [35.0, 110.0], true],
	["deadfall_a", [45.0, 120.0, 240.0], true],
	["logjam_a", [50.0, 140.0, 320.0], true],
	["boulder_mossy_a", [35.0, 100.0, 380.0], true],
	["boulder_mossy_b", [35.0, 100.0, 380.0], true],
	["boulder_lichen_a", [35.0, 100.0, 380.0], true],
	["outcrop_strata_a", [60.0, 170.0, 600.0], true],
	["outcrop_strata_b", [60.0, 170.0, 600.0], true],
	["cliff_face_a", [80.0, 240.0, 900.0], true],
	["scree_patch_a", [30.0, 60.0], false],
	["cobbles_a", [24.0, 48.0], false],
	["deer_skeleton_a", [25.0, 55.0], false],
]
## The wild forest's stands: [model, min scale, max scale, trunk radius].
## A trunk radius of 0 gets no collider (young trees).
const STANDS: Dictionary = {
	"giant": [["conifer_giant_spruce_a", 0.85, 1.15, 0.95], ["conifer_giant_spruce_b", 0.85, 1.15, 0.9],
		["conifer_giant_fir_a", 0.85, 1.1, 0.85]],
	"spruce": [["conifer_spruce_c", 0.8, 1.2, 0.34], ["conifer_spruce_d", 0.8, 1.2, 0.4]],
	"fir": [["conifer_fir_b", 0.8, 1.25, 0.26], ["conifer_fir_c", 0.8, 1.2, 0.3]],
	"lodgepole": [["conifer_lodgepole_b", 0.85, 1.15, 0.25], ["conifer_lodgepole_c", 0.85, 1.15, 0.23]],
	"broken": [["conifer_broken_a", 0.8, 1.15, 0.5], ["conifer_broken_b", 0.8, 1.15, 0.36]],
	"leaning": [["conifer_leaning_a", 0.85, 1.15, 0.34]],
	"snag": [["snag_grey_a", 0.8, 1.2, 0.46], ["snag_grey_b", 0.8, 1.2, 0.55], ["snag_grey_c", 0.8, 1.2, 0.34]],
	"subalpine": [["conifer_subalpine_a", 0.7, 1.3, 0.2], ["conifer_subalpine_b", 0.7, 1.3, 0.17]],
	"larch": [["larch_a", 0.8, 1.2, 0.27], ["larch_b", 0.8, 1.2, 0.22]],
	"young": [["conifer_sapling_b", 0.6, 1.5, 0.0], ["conifer_sapling_c", 0.6, 1.5, 0.0]],
	"burned": [["burned_snag_b", 0.8, 1.2, 0.34], ["burned_snag_c", 0.8, 1.2, 0.38]],
}
const ASPENS: Array = [["aspen_c", 0.15], ["aspen_d", 0.18], ["aspen_dead_a", 0.15]]
## Places where animals are met: kept open (no thickets, deadfall or tall
## shrubs) for this many meters, so the player can see them coming.
const SIGHTLINES: Array[String] = ["meadow_creek", "bait_site_1", "gorge_cam_3", "talus_top", "talus_foot",
	"burn_survey_2", "den", "cougar_cache", "ravine", "bait_site_2", "frozen_elk", "elk_wallow"]
const SIGHTLINE_RADIUS := 34.0
## The home woods: the research cabin sits in a small yard inside thick
## forest, which thins back into the meadow further out. The yard is round
## the cabin (the porch place less HOME_BACK meters), reaching further south
## over the porch, the trail junction and the sunny side.
const HOME_BACK := 4.0
const HOME_YARD := 15.0
const HOME_YARD_SOUTH := 22.0
## Thick forest out to HOME_WOODS meters from the cabin, thinning back to the
## meadow by HOME_WOODS_EDGE (both give or take a ragged edge).
const HOME_WOODS := 95.0
const HOME_WOODS_EDGE := 155.0
## Forest density in the home woods (the valley's thickest stands are about
## 1, the Lodgepole Deeps 1.15): HOME_WOODS_DENSITY round the yard, out to
## HOME_WOODS_CORE meters from the cabin, easing to HOME_WOODS_OUTER_DENSITY
## by HOME_WOODS. Thickest where it is seen from the cabin; lighter further
## out, where nearer trees hide it, to keep the frame time down.
const HOME_WOODS_DENSITY := 0.95
const HOME_WOODS_CORE := 45.0
const HOME_WOODS_OUTER_DENSITY := 0.75
## Trunks stay this far off the trails in the home woods (4 m elsewhere), so
## the trails read as corridors through the trees.
const HOME_TRAIL_CLEAR := 5.5
## No old giants or leaning trees within this of the yard's edge: their
## crowns would reach over the cabin.
const HOME_BIG_TREES := 10.0
## Glades left open in the home woods: [place, radius]. The creek bank where
## the bear fishes, the helipad, and the three rises Cal takes bearings from
## on day 2.
const HOME_GLADES: Array = [["meadow_creek", 22.0], ["helipad", 30.0], ["bearing_west", 10.0],
	["bearing_east", 10.0], ["bearing_north", 10.0]]
## Ground cover laid flat on the slope instead of standing upright.
const FLAT_COVER: Array[String] = ["scree_patch_a", "cobbles_a", "branch_litter_a", "moss_mound_a", "mushroom_cluster_a"]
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
## The climb-out gully's floor line: from the river up past gorge_climb_out to the rim.
var _gully: Array[Vector2] = []
## Land height at the two ends of the talus ledge, before the ledge is cut.
var _ledge_ends := Vector2.INF
## Middle of the research cabin's yard, and the home woods' glades as
## [center, radius].
var _home := Vector2.INF
var _glades: Array = []

var scene_root: Node3D


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	_build_land()
	print("heights %d ms" % (Time.get_ticks_msec() - t0))
	if "--preview" in OS.get_cmdline_user_args():
		_write_preview(OS.get_cmdline_user_args()[-1])
		quit()
		return
	if "--trails" in OS.get_cmdline_user_args():
		_report_trail_grades()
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


## Shapes the land: paths, the river's profile and the height of every pixel,
## with the river, lakes, pads and graded trails cut in.
func _build_land() -> void:
	rng.seed = 20261219
	_setup_noise()
	_home = _place("cabin_porch") + Vector2(0.0, -HOME_BACK)
	for g: Array in HOME_GLADES:
		_glades.append([_place(g[0]), float(g[1])])
	_ledge_ends = Vector2(_land(TALUS_LEDGE[0].x, TALUS_LEDGE[0].y), _land(TALUS_LEDGE[1].x, TALUS_LEDGE[1].y))
	_build_paths()
	_build_river_profile()
	_build_heights()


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
	var home := _home_woods(x, z)
	if home > 0.0:
		var thick := lerpf(HOME_WOODS_DENSITY, HOME_WOODS_OUTER_DENSITY,
			smoothstep(HOME_WOODS_CORE, HOME_WOODS, Vector2(x, z).distance_to(_home)))
		density = lerpf(density, maxf(density, thick), home)
	density *= 1.0 - smoothstep(TREE_LINE - 30.0, TREE_LINE, h) * 0.85
	density *= 1.0 - _plateau(x, z) * 0.6
	return density


## 0..1: how much of the thick home woods round the research cabin is at
## (x, z). None in the yard or the glades; it closes in over 8 m past the
## yard's edge and thins out from HOME_WOODS to HOME_WOODS_EDGE.
func _home_woods(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := p.distance_to(_home)
	if d > HOME_WOODS_EDGE + 70.0:
		return 0.0
	# A ragged edge, reaching further out where the valley's own stands are
	# thick, so the home woods run into them.
	var ragged := patches.get_noise_2d(x * 1.7 + 150.0, z * 1.7 - 90.0) * 25.0 - forest.get_noise_2d(x, z) * 70.0
	var w := (1.0 - smoothstep(HOME_WOODS, HOME_WOODS_EDGE, d + ragged)) * smoothstep(0.0, 8.0, _yard_margin(x, z))
	for g: Array in _glades:
		var r: float = g[1]
		w *= smoothstep(r * 0.75, r * 1.35, p.distance_to(g[0]))
	return w


## Meters outside the edge of the research cabin's yard (negative inside).
func _yard_margin(x: float, z: float) -> float:
	var rel := Vector2(x, z) - _home
	var d := rel.length()
	return d - lerpf(HOME_YARD, HOME_YARD_SOUTH, maxf(rel.y, 0.0) / maxf(d, 0.001))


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
	# The talus ledge: a bench cut along the foot of the western cliffs from the
	# top of the talus down onto the plateau.
	if _ledge_ends != Vector2.INF:
		var q := Vector2(x, z)
		var ab := TALUS_LEDGE[1] - TALUS_LEDGE[0]
		var t := clampf((q - TALUS_LEDGE[0]).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var off := q.distance_to(TALUS_LEDGE[0] + ab * t)
		if off < 36.0:
			var bench := lerpf(_ledge_ends.x, _ledge_ends.y, t) + detail.get_noise_2d(x, z) * 0.8
			h = lerpf(h, bench, 1.0 - smoothstep(9.0, 34.0, off))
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
	var foot := river_pts[0]
	for q in river_pts:
		if q.distance_to(_climb_out) < foot.distance_to(_climb_out):
			foot = q
	_gully = [foot, _climb_out + (_climb_out - foot).normalized() * 70.0]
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
	var beside: Array[int] = []
	for p: Variant in points:
		if p is Dictionary and p.has("beside"):
			beside.append(out.size())
			out.append(_point(p["beside"]))
		elif p is Dictionary:
			var target := _point(p["switchbacks"])
			out.append_array(_switchbacks(out[-1], target, float(p.get("width", 20.0))))
			out.append(target)
		else:
			out.append(_point(p))
	# Step aside from the marked places, to the side farther from the river.
	for i in beside:
		var dir := (out[mini(i + 1, out.size() - 1)] - out[maxi(i - 1, 0)]).normalized()
		var a := out[i] + dir.orthogonal() * BESIDE
		var b := out[i] - dir.orthogonal() * BESIDE
		out[i] = a if _river_distance(a) > _river_distance(b) else b
	return out


func _river_distance(p: Vector2) -> float:
	var best := INF
	for q in river_pts:
		best = minf(best, q.distance_squared_to(p))
	return sqrt(best)


func _point(p: Variant) -> Vector2:
	return _place(p) if p is String else p


## Points of a zig-zag climb from `a` to `b`: legs alternate to `width`
## meters either side of the straight line, joined by rounded turns, and there
## are as many as it takes for the climb (on the land before carving) to stay
## near SWITCHBACK_DEG. The legs run along the slope's contours and the turns
## step up its fall line, so every leg climbs its share.
func _switchbacks(a: Vector2, b: Vector2, width: float) -> Array[Vector2]:
	var need := absf(_land(b.x, b.y) - _land(a.x, a.y)) / tan(deg_to_rad(SWITCHBACK_DEG))
	var fall := Vector2.ZERO
	for k in 5:
		var m := a.lerp(b, (k + 0.5) / 5.0)
		fall += Vector2(_land(m.x + 20.0, m.y) - _land(m.x - 20.0, m.y), _land(m.x, m.y + 20.0) - _land(m.x, m.y - 20.0))
	var fwd := (b - a).normalized()
	# Up the fall line toward b, unless b lies too far across it.
	if fall.length() > 0.001 and absf(fall.normalized().dot(fwd)) > 0.5:
		fwd = fall.normalized() * signf(fall.dot(b - a))
	var out: Array[Vector2] = []
	for legs in range(1, 15):
		out = _zigzag(a, b, fwd, width, legs)
		var length := 0.0
		var prev := a
		for q: Vector2 in out + [b]:
			length += prev.distance_to(q)
			prev = q
		if length >= need:
			break
	return out


## Turn points for `legs` legs from `a` to `b`, the turns stepping along
## `fwd` and reaching out across it. Each turn is a half circle (entry, apex,
## exit), so the legs above and below it stay apart.
static func _zigzag(a: Vector2, b: Vector2, fwd: Vector2, width: float, legs: int) -> Array[Vector2]:
	var side := fwd.orthogonal()
	var step := a.distance_to(b) / legs
	var r := minf(7.0, step * 0.32)
	var out: Array[Vector2] = []
	for k in range(1, legs):
		var sign := 1.0 if k % 2 == 1 else -1.0
		var center := a.lerp(b, float(k) / legs) + side * sign * (width - r)
		out.append(center - fwd * r)
		out.append(center + side * sign * r)
		out.append(center + fwd * r)
	return out


## Centripetal Catmull-Rom through the points (open ends), resampled about
## every `step` m. Centripetal, so tight turns between long legs don't loop.
static func _smooth_path(points: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i in n - 1:
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p0: Vector2 = points[i - 1] if i > 0 else p1 * 2.0 - p2
		var p3: Vector2 = points[i + 2] if i + 2 < n else p2 * 2.0 - p1
		var steps := maxi(int(p1.distance_to(p2) / step), 1)
		for k in steps:
			out.append(_catmull_rom(p0, p1, p2, p3, float(k) / steps))
	out.append(points[n - 1])
	return out


## Barry and Goldman's pyramid form of the centripetal Catmull-Rom spline.
static func _catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: float) -> Vector2:
	var t1 := sqrt(maxf(p0.distance_to(p1), 0.01))
	var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 0.01))
	var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 0.01))
	var t := lerpf(t1, t2, u)
	var a1 := p0.lerp(p1, t / t1)
	var a2 := p1.lerp(p2, (t - t1) / (t2 - t1))
	var a3 := p2.lerp(p3, (t - t2) / (t3 - t2))
	var b1 := a1.lerp(a2, t / t2)
	var b2 := a2.lerp(a3, (t - t1) / (t3 - t1))
	return b1.lerp(b2, (t - t1) / (t2 - t1))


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
	_stamp_paths(trails, 14, trail_dist)
	_stamp_paths(roads, 14, road_dist)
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
			# Downstream of the gorge the shoulders fall away, so they never bury the river.
			gorge *= 1.0 - smoothstep(_gorge_s.y - 30.0, _gorge_s.y + 20.0, rs)
			# The valley floor eases down to the river outside the gorge.
			h = lerpf(h, bank, (1.0 - smoothstep(5.0, 45.0, d)) * (1.0 - gorge))
			if gorge > 0.0 and gi >= 0:
				h += 38.0 * gorge
				# A side gully at gorge_climb_out is the one way up the walls.
				# It runs on past gorge_climb_out up to the rim, a steady climb the player can walk.
				var gully := 1.0 - smoothstep(5.0, 22.0, _dist_to_segment(Vector2(x, z), _gully[0], _gully[1]))
				var steep := lerpf(2.6, 0.42, gully)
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


## Cuts a walkable shelf along every trail and road: flat across within
## BENCH_FLAT meters, easing back to the land by BENCH_REACH. The shelf's
## height is a distance-weighted blend of the paths' profiles nearby, so the
## ground inside a hairpin turn joins its two legs, and a trail its junction,
## without a step.
func _grade_paths() -> void:
	var all: Array[PackedVector2Array] = []
	all.append_array(trails)
	all.append_array(roads)
	trail_h.resize(SIZE * SIZE)
	var near := PackedFloat32Array()
	near.resize(SIZE * SIZE)
	near.fill(INF)
	var sum_w := PackedFloat32Array()
	sum_w.resize(SIZE * SIZE)
	var sum_h := sum_w.duplicate()
	var all_near := near.duplicate()
	var all_w := sum_w.duplicate()
	var all_h := sum_w.duplicate()
	var land := heights.duplicate()
	var reach := ceili(BENCH_REACH)
	# One path at a time, each reading the land as the paths before it left
	# it, so a trail meets the one it joins at the same height.
	for path in all:
		var raw := PackedFloat32Array()
		raw.resize(path.size())
		for i in path.size():
			raw[i] = ground_at(path[i].x, path[i].y)
		var grade := tan(deg_to_rad(MAX_TRAIL_DEG - 4.0))
		var grades := _turn_grades(path, grade)
		var prof := _limit_grade(_smooth_profile(_limit_grade(raw, path, grades), 30), path, grades)
		_pin_ends(prof, raw, path, grades)
		_ford(prof, raw, path, grade)
		var touched := PackedInt32Array()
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
					var dx := float(cc - HALF) - p.x
					var dz := float(rr - HALF) - p.y
					var d2 := dx * dx + dz * dz
					if d2 > BENCH_REACH * BENCH_REACH:
						continue
					if near[idx] == INF:
						touched.append(idx)
					near[idx] = minf(near[idx], d2)
					var w := 1.0 / ((d2 + 0.25) * (d2 + 0.25))
					sum_w[idx] += w
					sum_h[idx] += w * prof[i]
		# Cut this path's shelf for the paths after it to read, then fold it
		# into the blend of all of them.
		for idx in touched:
			var d2 := near[idx]
			if d2 < all_near[idx]:
				all_near[idx] = d2
				if river_dist[idx] > 3.0 or _in_gorge(river_s[idx]):
					heights[idx] = lerpf(land[idx], sum_h[idx] / sum_w[idx], 1.0 - smoothstep(BENCH_FLAT, BENCH_REACH, sqrt(d2)))
			all_w[idx] += sum_w[idx]
			all_h[idx] += sum_h[idx]
			near[idx] = INF
			sum_w[idx] = 0.0
			sum_h[idx] = 0.0
	for idx in SIZE * SIZE:
		if all_near[idx] == INF:
			continue
		trail_h[idx] = all_h[idx] / all_w[idx]
		# Bridges keep the channel under them; fords in the gorge are graded through it.
		if river_dist[idx] > 3.0 or _in_gorge(river_s[idx]):
			heights[idx] = lerpf(land[idx], trail_h[idx], 1.0 - smoothstep(BENCH_FLAT, BENCH_REACH, sqrt(all_near[idx])))


## Holds the ends of a profile to the ground they start and finish on, so a
## trail meets its place or the trail it joins level: clamps it between the
## steepest climbs `grades` allow from either end.
static func _pin_ends(prof: PackedFloat32Array, raw: PackedFloat32Array, path: PackedVector2Array, grades: PackedFloat32Array) -> void:
	var n := prof.size()
	var rise := PackedFloat32Array()
	rise.resize(n)
	for i in range(1, n):
		rise[i] = rise[i - 1] + path[i].distance_to(path[i - 1]) * minf(grades[i], grades[i - 1])
	var total := rise[n - 1]
	for i in n:
		var low := maxf(raw[0] - rise[i], raw[n - 1] - (total - rise[i]))
		var high := minf(raw[0] + rise[i], raw[n - 1] + (total - rise[i]))
		prof[i] = clampf(prof[i], low, high) if low <= high else (low + high) * 0.5


## Where a trail wades the river in the gorge (no footbridges there), brings
## its profile down to the river bed at no more than `grade`, so the banks
## become ramps instead of steps.
func _ford(prof: PackedFloat32Array, raw: PackedFloat32Array, path: PackedVector2Array, grade: float) -> void:
	var n := prof.size()
	var cap := PackedFloat32Array()
	cap.resize(n)
	cap.fill(INF)
	var any := false
	for i in n:
		var idx := clampi(roundi(path[i].y) + HALF, 0, SIZE - 1) * SIZE + clampi(roundi(path[i].x) + HALF, 0, SIZE - 1)
		if river_dist[idx] < 4.0 and _in_gorge(river_s[idx]):
			cap[i] = raw[i]
			any = true
	if not any:
		return
	for i in range(1, n):
		cap[i] = minf(cap[i], cap[i - 1] + path[i].distance_to(path[i - 1]) * grade)
	for i in range(n - 2, -1, -1):
		cap[i] = minf(cap[i], cap[i + 1] + path[i].distance_to(path[i + 1]) * grade)
	for i in n:
		prof[i] = minf(prof[i], cap[i])


func _in_gorge(s: float) -> bool:
	return s > _gorge_s.x - 40.0 and s < _gorge_s.y + 20.0


## Moving average over `window` samples to each side (about 0.5 m apart).
static func _smooth_profile(raw: PackedFloat32Array, window: int) -> PackedFloat32Array:
	var smooth := PackedFloat32Array()
	smooth.resize(raw.size())
	var sum := 0.0
	var count := 0
	for i in range(-window, raw.size() + window):
		var add := i + window
		if add < raw.size():
			sum += raw[add]
			count += 1
		var drop := i - window - 1
		if drop >= 0 and drop < raw.size():
			sum -= raw[drop]
			count -= 1
		if i >= 0 and i < raw.size():
			smooth[i] = sum / maxf(count, 1)
	return smooth


## The profile nearest `raw` that never climbs faster than `grade` along the
## path: the middle of the highest such profile below it and the lowest above
## it, so steep bits are cut in at the top and built up at the bottom.
static func _limit_grade(raw: PackedFloat32Array, path: PackedVector2Array, grades: PackedFloat32Array) -> PackedFloat32Array:
	var n := raw.size()
	var below := raw.duplicate()
	var above := raw.duplicate()
	for i in range(1, n):
		var step := path[i].distance_to(path[i - 1]) * minf(grades[i], grades[i - 1])
		below[i] = minf(below[i], below[i - 1] + step)
		above[i] = maxf(above[i], above[i - 1] - step)
	for i in range(n - 2, -1, -1):
		var step := path[i].distance_to(path[i + 1]) * minf(grades[i], grades[i + 1])
		below[i] = minf(below[i], below[i + 1] + step)
		above[i] = maxf(above[i], above[i + 1] - step)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = (below[i] + above[i]) * 0.5
	return out


## The steepest grade at each point of a path: `grade`, easing to about half
## of it through tight turns, so hairpins are near-level landings.
static func _turn_grades(path: PackedVector2Array, grade: float) -> PackedFloat32Array:
	var n := path.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var a := path[maxi(i - 6, 0)]
		var b := path[i]
		var c := path[mini(i + 6, n - 1)]
		var turn := 0.0
		if a.distance_to(b) > 0.1 and b.distance_to(c) > 0.1:
			turn = absf((b - a).angle_to(c - b))
		out[i] = grade * (1.0 - 0.55 * smoothstep(0.25, 1.0, turn))
	# Spread each landing a few meters past the turn.
	var spread := out.duplicate()
	for i in n:
		for k in range(maxi(i - 8, 0), mini(i + 9, n)):
			spread[i] = minf(spread[i], out[k])
	return spread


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
			color_img.set_pixel(col, row, _ground_tint(col, row, tex))
	return [height_img, control_img, color_img]


## The color map: a tint multiplied over the ground's colors (never above
## 1) and, in alpha, its wetness (0.5 is dry; lower is wetter, which the
## realistic style reads as roughness). Darker, cooler, wetter soil by the
## water; moss and needle-litter patches on the forest floor; straw patches
## in the grass; black ash in the Burn; worn, darker trail edges.
func _ground_tint(col: int, row: int, tex: int) -> Color:
	var x := float(col - HALF)
	var z := float(row - HALF)
	var idx := row * SIZE + col
	var t := Color(1.0, 1.0, 1.0, 0.5)
	var v := patches.get_noise_2d(x * 0.5, z * 0.5)
	t = t * Color(1.0, 1.0 - maxf(v, 0.0) * 0.05, 1.0 - absf(v) * 0.08, 1.0)
	var water := river_dist[idx]
	for lake: Array in LAKES:
		water = minf(water, Vector2(x, z).distance_to(lake[0]) - float(lake[1]))
	var wet := 1.0 - smoothstep(3.0, 16.0, water + detail.get_noise_2d(x * 4.0, z * 4.0) * 3.0)
	match tex:
		Tex.FOREST_FLOOR:
			var m := ferns.get_noise_2d(x * 1.7 + 31.0, z * 1.7)
			if m > 0.22:
				t = t * Color(0.82, 0.96, 0.76)
			elif m < -0.26:
				t = t * Color(1.0, 0.88, 0.74)
			t = t * Color(0.93, 0.93, 0.93)
		Tex.GRASS:
			var dry := drifts.get_noise_2d(x * 0.8 - 400.0, z * 0.8)
			if dry > 0.2:
				t = t * Color(1.0, 0.94, 0.8)
			elif dry < -0.3:
				t = t * Color(0.9, 0.95, 0.86)
		Tex.ASH:
			if patches.get_noise_2d(x * 3.0, z * 3.0) > 0.2:
				t = t * Color(0.58, 0.56, 0.55)
	if tex != Tex.DIRT and tex != Tex.CREEK_BED and trail_dist[idx] < 2.7 + detail.get_noise_2d(x * 5.0, z * 5.0) * 0.5:
		t = t * Color(0.86, 0.83, 0.79)
	if wet > 0.0 and tex != Tex.SNOW:
		t = t * Color(1.0, 1.0, 1.0).lerp(Color(0.7, 0.75, 0.78), wet)
		t.a = 0.5 - wet * 0.3
	return t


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
var _all_places: Array[Vector2] = [] ## Every named place outside the mine.
var _sight_places: Array[Vector2] = []
var _set_piece_spots: Array[Vector2] = []
var _metas: Dictionary[String, Dictionary] = {}
var _ravine := Vector2()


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
	if _yard_margin(x, z) < grow:
		return true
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


func _place_instances(terrain: Terrain3D) -> Array[InstanceCollisionData]:
	for i in MODELS.size():
		_model_ids[MODELS[i][0]] = i
		_xforms.append([] as Array[Transform3D])
		_colors.append([])
	_ground_colors = load("res://art/styles/painterly.tres")
	# The research cabin's clearing is its yard (see _yard_margin).
	for pad in PADS:
		if pad[0] != "cabin_porch":
			_clearings.append([_place(pad[0]), float(pad[1]) + 4.0])
	for extra in ["june_cabin", "rook_cabin", "outfitter_camp", "drill_camp", "helipad", "mine_entrance"]:
		_clearings.append([_place(extra), 18.0])
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/places.json"))["places"]
	for place_name: String in places:
		if places[place_name].get("zone", "") != "mine_interior":
			_all_places.append(_place(place_name))
	for place_name in SIGHTLINES:
		_sight_places.append(_place(place_name))
	_ravine = _place("ravine")
	var tree_cols := InstanceCollisionData.new()
	tree_cols.shape_kind = InstanceCollisionData.ShapeKind.CYLINDER
	var rock_cols := InstanceCollisionData.new()
	rock_cols.shape_kind = InstanceCollisionData.ShapeKind.BOX
	var log_cols := InstanceCollisionData.new()
	log_cols.shape_kind = InstanceCollisionData.ShapeKind.BOX
	_place_set_pieces(tree_cols)
	# Deadwood first, so the forest grows around the fallen trees.
	_place_deadwood(tree_cols, log_cols)
	_place_trees(tree_cols)
	print("trees placed")
	_place_rocks(rock_cols)
	_place_ground_cover()
	print("ground cover placed")
	_report_trail_clearance([tree_cols, rock_cols, log_cols])
	var counts := []
	for i in MODELS.size():
		var xforms: Array[Transform3D] = []
		xforms.assign(_xforms[i])
		terrain.instancer.add_transforms(i, xforms, PackedColorArray(_colors[i]))
		counts.append("%s %d" % [MODELS[i][0], xforms.size()])
	print("placed: ", ", ".join(counts))
	return [tree_cols, rock_cols, log_cols]


## Which stand a forest tree at (x, z) belongs to, by zone: giants in the
## old, wet bottoms, spruce and fir in the valley, lodgepole in the Deeps,
## grey snags in dead groves, subalpine fir and larch up high.
func _pick_stand(x: float, z: float, h: float, idx: int) -> String:
	var deeps := _deeps(x, z)
	var high := smoothstep(135.0, TREE_LINE, h)
	var wet := 1.0 - smoothstep(10.0, 70.0, river_dist[idx])
	var old := smoothstep(0.1, 0.45, groves.get_noise_2d(x * 0.7 + 900.0, z * 0.7))
	var dead := _dead_grove(x, z)
	var burn_edge := smoothstep(0.05, 0.45, _burn(x, z))
	var low := 1.0 - high
	var weights := {
		"giant": (0.03 + old * 0.2 + wet * 0.06) * low * (1.0 - deeps * 0.9),
		"spruce": 0.3 * (1.0 + wet) * (1.0 - high * 0.8) * (1.0 - deeps * 0.85),
		"fir": 0.2 * (1.0 + high * 0.6) * (1.0 - deeps * 0.7),
		"lodgepole": 0.12 + deeps * 1.4 + burn_edge * 0.5,
		"broken": 0.035 + old * 0.04 + deeps * 0.05,
		"leaning": (0.025 + wet * 0.04) * low,
		"snag": 0.05 + dead * 1.2 + deeps * 0.1 + burn_edge * 0.1,
		"subalpine": high * 0.9,
		"larch": high * 0.5 * smoothstep(0.0, 0.3, drifts.get_noise_2d(x * 0.3, z * 0.3 + 700.0)),
	}
	var total := 0.0
	for k: String in weights:
		total += weights[k]
	var roll := rng.randf() * total
	for k: String in weights:
		roll -= weights[k]
		if roll <= 0.0:
			return k
	return "spruce"


## Groves of standing dead: where most trees are grey snags.
func _dead_grove(x: float, z: float) -> float:
	return smoothstep(0.42, 0.55, groves.get_noise_2d(x * 1.3 - 600.0, z * 1.3 + 200.0))


## One of `count` variants, mostly the same across a 40 m block, so each
## block draws few distinct meshes.
func _variant(x: float, z: float, salt: int, count: int) -> int:
	if count <= 1:
		return 0
	if rng.randf() < 0.75:
		return absi(hash(Vector3i(floori(x / 40.0), floori(z / 40.0), salt))) % count
	return rng.randi() % count


func _in_sightline(x: float, z: float, grow: float = 0.0) -> bool:
	for p: Vector2 in _sight_places:
		if Vector2(x, z).distance_to(p) < SIGHTLINE_RADIUS + grow:
			return true
	return false


## True if something `reach` meters across from (x, z) stays off the trails
## and roads with room to walk past, and clear of every named place.
func _clear_of_paths(x: float, z: float, reach: float) -> bool:
	var idx := _index(x, z)
	if trail_dist[idx] < reach + 2.4 or road_dist[idx] < reach + 2.8:
		return false
	for p: Vector2 in _all_places:
		if Vector2(x, z).distance_to(p) < reach + 5.0:
			return false
	return true


func _index(x: float, z: float) -> int:
	return clampi(roundi(z) + HALF, 1, SIZE - 2) * SIZE + clampi(roundi(x) + HALF, 1, SIZE - 2)


func _model_meta(model_name: String) -> Dictionary:
	if not _metas.has(model_name):
		var node := (load(MODEL_DIR + model_name + ".tscn") as PackedScene).instantiate()
		var meta := {}
		for key in node.get_meta_list():
			meta[key] = node.get_meta(key)
		node.free()
		_metas[model_name] = meta
	return _metas[model_name]


## Places a wild model and its stored colliders (boxes into `boxes`,
## cylinders into `cylinders`).
func _put_wild(model_name: String, xform: Transform3D, yaw: float, color: Color, boxes: InstanceCollisionData,
		cylinders: InstanceCollisionData) -> void:
	_put(model_name, xform, color)
	var meta := _model_meta(model_name)
	var s := xform.basis.get_scale().x
	for b: Array in meta.get("boxes", []):
		boxes.add(xform * (b[0] as Vector3), (b[1] as Vector3) * s, yaw + float(b[2]))
	for c: Array in meta.get("cylinders", []):
		cylinders.add(xform * (c[0] as Vector3), Vector3(float(c[1]) * s, float(c[2]) * s, 0.0))


## A long model (log, root plate, deadfall) lying along its local X from
## -back to +front meters, pitched to follow the ground. Returns false and
## places nothing if it would block a trail or hit a trunk.
func _lay_long(model_name: String, x: float, z: float, yaw: float, scale: float, back: float, front: float,
		reach: float, color: Color, boxes: InstanceCollisionData, cylinders: InstanceCollisionData,
		river_clear: float = -1.0) -> bool:
	if river_clear < 0.0:
		river_clear = 3.0 + reach * scale
	var dir := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var d := Vector2(dir.x, dir.z)
	var a := Vector2(x, z) - d * back * scale
	var b := Vector2(x, z) + d * front * scale
	for k in 7:
		var q := a.lerp(b, k / 6.0)
		if not _clear_of_paths(q.x, q.y, reach * scale) or _near_trunk(q.x, q.y, reach * scale):
			return false
		var qi := _index(q.x, q.y)
		if river_dist[qi] < river_clear or lake_mask[qi] > 0 or _in_clearing(q.x, q.y, 2.0):
			return false
	var ha := ground_at(a.x, a.y)
	var hb := ground_at(b.x, b.y)
	var pitch := atan2(hb - ha, (back + front) * scale)
	var h0 := lerpf(ha, hb, back / (back + front))
	h0 = maxf(h0, ground_at(x, z) - 0.3)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
	_put_wild(model_name, Transform3D(basis.scaled(Vector3.ONE * scale), Vector3(x, h0 - 0.1, z)), yaw, color, boxes, cylinders)
	for k in 4:
		var q := a.lerp(b, (k + 0.5) / 4.0)
		_add_trunk(q.x, q.y, reach * scale * 0.5)
	return true


func _place_trees(cols: InstanceCollisionData) -> void:
	var spacing := 4.4
	var cells := int(SIZE / spacing)
	for gz in cells:
		for gx in cells:
			var p := _cell_point(gx, gz, spacing, 4.0, 7.0)
			if p.is_empty():
				continue
			var x: float = p[0]
			var z: float = p[1]
			var idx: int = p[2]
			var h := heights[idx]
			var slope := _slope_deg(idx % SIZE, idx / SIZE)
			if slope > 36.0 or h > TREE_LINE + 70.0 or _in_clearing(x, z, 0.0) or _near_trunk(x, z, 1.2):
				continue
			var home := _home_woods(x, z)
			if trail_dist[idx] < lerpf(4.0, HOME_TRAIL_CLEAR, home):
				continue
			var yaw := rng.randf() * TAU
			var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), yaw, rng.randf_range(-0.03, 0.03)))
			var burn := _burn(x, z)
			if burn > 0.5:
				_place_burned(cols, x, z, h, yaw, tilt)
				continue
			if h > TREE_LINE + 15.0:
				# Krummholz: stunted mats among the rocks above the tree line.
				if slope < 32.0 and rng.randf() < 0.07 * (1.0 - smoothstep(TREE_LINE + 40.0, TREE_LINE + 70.0, h)):
					var k := "krummholz_a" if rng.randf() < 0.5 else "krummholz_b"
					_put(k, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)),
						Vector3(x, ground_at(x, z) - 0.1, z)), _shade(0.8, 1.05, 0.04))
				continue
			var density := _forest_density(x, z, h) * lerpf(0.55, 1.25, clumps.get_noise_2d(x, z) * 0.5 + 0.5)
			# Conifers outnumber the aspen groves in the home woods.
			var aspen := _aspen(x, z, h) * (1.0 - home * 0.5)
			var sight := _in_sightline(x, z)
			if rng.randf() < density:
				if rng.randf() < aspen * 0.7:
					_place_aspen(cols, x, z, h, tilt, rng.randf_range(0.8, 1.2))
				else:
					var stand := _pick_stand(x, z, h, idx)
					if stand == "giant" and (_near_trunk(x, z, 3.0) or trail_dist[idx] < 6.0):
						stand = "spruce"
					if (stand == "giant" or stand == "leaning") and _yard_margin(x, z) < HOME_BIG_TREES:
						stand = "spruce"
					_place_conifer(cols, stand, x, z, h, yaw, tilt)
					# Thickets of young firs in the dense cores, kept off the
					# trails and out of the sightlines.
					if density > 0.85 and not sight and rng.randf() < 0.35:
						var a := rng.randf() * TAU
						var q := Vector2(x, z) + Vector2(cos(a), sin(a)) * rng.randf_range(1.6, 2.6)
						if trail_dist[_index(q.x, q.y)] > 4.0 and not _near_trunk(q.x, q.y, 0.8) and not _in_clearing(q.x, q.y, 0.0):
							_place_conifer(cols, "young", q.x, q.y, ground_at(q.x, q.y), a, Basis(Vector3.UP, a))
			elif h > TREE_LINE - 50.0 and slope < 32.0 and rng.randf() < 0.16:
				# Dark subalpine fir spires and larch scattered up to the tree line.
				_place_conifer(cols, "larch" if drifts.get_noise_2d(x * 0.3, z * 0.3 + 700.0) > 0.15 else "subalpine",
					x, z, h, yaw, tilt)
			elif aspen > 0.3 and rng.randf() < aspen * 0.3:
				_place_aspen(cols, x, z, h, tilt, rng.randf_range(0.55, 1.1))
			elif density > 0.2 and rng.randf() < (0.1 if sight else 0.24):
				_place_conifer(cols, "young", x, z, h, yaw, tilt)


func _place_conifer(cols: InstanceCollisionData, stand: String, x: float, z: float, h: float, yaw: float,
		tilt: Basis) -> void:
	var kinds: Array = STANDS[stand]
	var kind: Array = kinds[_variant(x, z, stand.hash(), kinds.size())]
	var high := smoothstep(TREE_LINE - 40.0, TREE_LINE + 20.0, h)
	var scale := rng.randf_range(kind[1], kind[2]) * lerpf(1.0, 0.6, high if stand != "subalpine" else high * 0.5)
	var color := _shade(0.84, 1.1, 0.05) * lerpf(1.0, 0.85, _deeps(x, z))
	color.a = 1.0
	var sink := 0.6 if stand == "giant" else 0.4
	_put(kind[0], Transform3D(tilt.scaled(Vector3.ONE * scale), Vector3(x, h - sink, z)), color)
	var radius: float = kind[3] * scale * (1.25 if stand == "giant" else 1.1)
	if radius > 0.0:
		cols.add(Vector3(x, h + 2.5, z), Vector3(radius, 6.0, 0.0))
	_add_trunk(x, z, maxf(radius, 0.15))


## The Burn: charred snags (the old scaled ones and the new), young
## lodgepole coming back.
func _place_burned(cols: InstanceCollisionData, x: float, z: float, h: float, yaw: float, tilt: Basis) -> void:
	var roll := rng.randf()
	if roll < 0.14:
		var s := rng.randf_range(7.0, 14.0)
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08)))
		_put("burned_snag", Transform3D(lean.scaled(Vector3.ONE * s), Vector3(x, h - 0.3, z)), _shade(0.8, 1.25, 0.0))
		cols.add(Vector3(x, h + 2.5, z), Vector3(0.22, 5.0, 0.0))
		_add_trunk(x, z, 0.2)
	elif roll < 0.3:
		var kinds: Array = STANDS["burned"]
		var kind: Array = kinds[_variant(x, z, 77, kinds.size())]
		var s := rng.randf_range(kind[1], kind[2])
		_put(kind[0], Transform3D(tilt.scaled(Vector3.ONE * s), Vector3(x, h - 0.3, z)), _shade(0.85, 1.15, 0.0))
		cols.add(Vector3(x, h + 2.5, z), Vector3(float(kind[3]) * s, 6.0, 0.0))
		_add_trunk(x, z, float(kind[3]) * s)
	elif roll < 0.4:
		_place_conifer(cols, "young", x, z, h, yaw, tilt)


func _place_aspen(cols: InstanceCollisionData, x: float, z: float, h: float, tilt: Basis, scale: float) -> void:
	var kind: Array = ASPENS[_variant(x, z, 31, ASPENS.size() - 1)]
	if rng.randf() < 0.08 + _dead_grove(x, z) * 0.5:
		kind = ASPENS[2]
	var clone := groves.get_noise_2d(x * 3.0 + 400.0, z * 3.0)
	var v := rng.randf_range(0.92, 1.08)
	_put(kind[0], Transform3D(tilt.scaled(Vector3.ONE * scale), Vector3(x, h - 0.2, z)),
		Color((1.0 + clone * 0.12) * v, v, (1.0 - clone * 0.25) * v))
	var radius: float = kind[1] * scale * 1.3
	cols.add(Vector3(x, h + 2.5, z), Vector3(radius, 6.0, 0.0))
	_add_trunk(x, z, radius)


## A spot near `near` whose distance from the nearest trail is between
## `min_trail` and `max_trail`, on gentle ground, away from water and the
## named places; searched outward in rings. Vector2.INF if none.
func _find_spot(near: Vector2, min_trail: float, max_trail: float, max_slope: float) -> Vector2:
	for ring in 40:
		for k in 16:
			var a := TAU * k / 16.0 + ring * 0.7
			var q := near + Vector2(cos(a), sin(a)) * ring * 4.0
			var idx := _index(q.x, q.y)
			if road_dist[idx] < min_trail or trail_dist[idx] < minf(min_trail, 13.0):
				continue
			var td := _trail_distance(q)
			if td < min_trail or td > max_trail:
				continue
			if river_dist[idx] < 12.0 or lake_mask[idx] > 0 or _slope_deg(idx % SIZE, idx / SIZE) > max_slope:
				continue
			if _in_clearing(q.x, q.y, 4.0) or not _clear_of_paths(q.x, q.y, 2.0):
				continue
			return q
	return Vector2.INF


## Exact distance from `p` to the nearest trail point (slow; for a few spots).
func _trail_distance(p: Vector2) -> float:
	var best := INF
	for path in trails:
		for q in path:
			best = minf(best, p.distance_squared_to(q))
	return sqrt(best)


## The eerie set pieces, placed before the forest so it grows around them:
## a ring of dead trees, the lightning-struck giant, claw-marked aspens on
## the bear trails, and deer skeletons in the grass.
func _place_set_pieces(cols: InstanceCollisionData) -> void:
	var ring := _find_spot(Vector2(-150.0, 470.0), 22.0, 34.0, 10.0)
	if ring != Vector2.INF:
		var r := 9.0
		for k in 9:
			var a := TAU * k / 9.0 + rng.randf_range(-0.12, 0.12)
			var q := ring + Vector2(cos(a), sin(a)) * r * rng.randf_range(0.92, 1.08)
			var h := ground_at(q.x, q.y)
			var kind: Array = STANDS["snag"][k % 3]
			var s := rng.randf_range(0.85, 1.1)
			var lean := Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * TAU, rng.randf_range(-0.05, 0.05)))
			_put(kind[0], Transform3D(lean.scaled(Vector3.ONE * s), Vector3(q.x, h - 0.4, q.y)), _shade(0.85, 1.0, 0.0))
			cols.add(Vector3(q.x, h + 2.5, q.y), Vector3(float(kind[3]) * s, 6.0, 0.0))
			_add_trunk(q.x, q.y, float(kind[3]) * s)
		_clearings.append([ring, r - 1.5])
		_set_piece_spots.append(ring)
		print("dead ring at ", ring)
	var giant := _find_spot(Vector2(300.0, 230.0), 10.0, 22.0, 14.0)
	if giant != Vector2.INF:
		var h := ground_at(giant.x, giant.y)
		_put("conifer_lightning_a", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(giant.x, h - 0.6, giant.y)),
			Color(0.95, 0.95, 0.95))
		cols.add(Vector3(giant.x, h + 2.5, giant.y), Vector3(1.1, 6.0, 0.0))
		_add_trunk(giant.x, giant.y, 2.0)
		_set_piece_spots.append(giant)
		print("lightning giant at ", giant)
	for near in [Vector2(40.0, -330.0), Vector2(95.0, -385.0), Vector2(120.0, -420.0), Vector2(160.0, -455.0)]:
		var q := _find_spot(near, 3.5, 7.0, 18.0)
		if q == Vector2.INF or _near_trunk(q.x, q.y, 1.0):
			continue
		var h := ground_at(q.x, q.y)
		_put("aspen_clawed", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.1)),
			Vector3(q.x, h - 0.2, q.y)), Color(0.95, 0.95, 0.92))
		cols.add(Vector3(q.x, h + 2.5, q.y), Vector3(0.24, 6.0, 0.0))
		_add_trunk(q.x, q.y, 0.3)
	for near in [Vector2(95.0, 770.0), Vector2(45.0, -265.0), Vector2(410.0, 10.0)]:
		var q := _find_spot(near, 7.0, 16.0, 12.0)
		if q == Vector2.INF:
			continue
		_put("deer_skeleton_a", Transform3D(_ground_basis(q.x, q.y, rng.randf() * TAU), Vector3(q.x, ground_at(q.x, q.y) - 0.02, q.y)),
			Color(0.95, 0.93, 0.9))
		_set_piece_spots.append(q)
		print("deer skeleton at ", q)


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
			var chance := 0.5 if talus else (0.1 if alpine else 0.03 + woods * 0.11)
			if slope > 45.0:
				chance = 0.0
			if rng.randf() > chance:
				continue
			var yaw := rng.randf() * TAU
			var moist := 1.0 - smoothstep(10.0, 50.0, river_dist[idx])
			var moss := 0.0 if talus or alpine else clampf(0.25 + woods * 0.9 + moist * 0.3, 0.0, 1.0)
			# Moss-capped boulders in the woods, lichen-crusted ones up high.
			var wild := ""
			if not talus and woods > 0.35 and rng.randf() < 0.65:
				wild = "boulder_mossy_a" if _variant(x, z, 91, 2) == 0 else "boulder_mossy_b"
			elif alpine and rng.randf() < 0.5:
				wild = "boulder_lichen_a"
			if wild != "":
				var s := rng.randf_range(0.6, 1.25)
				var reach := 1.9 * s
				if not _clear_of_paths(x, z, reach) or _near_trunk(x, z, reach):
					continue
				var c := _shade(0.88, 1.08, 0.03)
				c.a = moss * 0.5
				_put_wild(wild, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, h - 0.35 * s, z)), yaw,
					c, cols, cols)
				_add_trunk(x, z, reach * 0.8)
				continue
			var kind := rng.randi() % ROCKS.size()
			var scale := rng.randf_range(0.8, 2.4) if talus else rng.randf_range(0.4, 1.3)
			var aabb := aabbs[kind]
			var size := aabb.size * scale
			var reach := maxf(size.x, size.z) * 0.6
			if not _clear_of_paths(x, z, reach):
				continue
			if not talus and _near_trunk(x, z, reach * 0.85 + 0.2):
				continue
			var sink := size.y * rng.randf_range(0.2, 0.4)
			var pos := Vector3(x, h - sink, z)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), yaw, rng.randf_range(-0.2, 0.2)))
			var color := _shade(0.85, 1.1, 0.03)
			color.a = moss
			_put(ROCKS[kind], Transform3D(basis.scaled(Vector3.ONE * scale), pos), color)
			var center := Basis(Vector3.UP, yaw) * (aabb.get_center() * scale)
			cols.add(pos + center, size, yaw)
	_place_talus(cols, aabbs)
	_place_outcrops(cols)


## The talus fields: a dense spill of boulders under the western cliffs,
## with scree between. The trails across keep a walkable line.
func _place_talus(cols: InstanceCollisionData, aabbs: Array[AABB]) -> void:
	var spacing := 4.5
	for gz in int(560.0 / spacing):
		for gx in int(480.0 / spacing):
			var x := -1000.0 + (gx + rng.randf()) * spacing
			var z := -470.0 + (gz + rng.randf()) * spacing
			var idx := _index(x, z)
			var slope := _slope_deg(idx % SIZE, idx / SIZE)
			if slope < 12.0 or slope > 48.0 or trail_dist[idx] < 2.5 or road_dist[idx] < 3.5:
				continue
			if rng.randf() > 0.3 + smoothstep(0.0, 0.5, patches.get_noise_2d(x * 2.0, z * 2.0)) * 0.4:
				continue
			var kind := rng.randi() % ROCKS.size()
			var scale := rng.randf_range(0.5, 1.9)
			var aabb := aabbs[kind]
			var size := aabb.size * scale
			if scale > 0.9 and not _clear_of_paths(x, z, maxf(size.x, size.z) * 0.6):
				continue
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


## Layered outcrops on steep slopes and cliff faces where they are steeper
## (the gorge walls, the plateau rim, above the talus), their beds running
## along the slope.
func _place_outcrops(cols: InstanceCollisionData) -> void:
	var spacing := 12.0
	var cells := int(SIZE / spacing)
	for gz in cells:
		for gx in cells:
			var x := -HALF + (gx + rng.randf()) * spacing
			var z := -HALF + (gz + rng.randf()) * spacing
			if absf(x) > HALF - 20.0 or absf(z) > HALF - 20.0:
				continue
			var idx := _index(x, z)
			var col := idx % SIZE
			var row := idx / SIZE
			var slope := _slope_deg(col, row)
			if slope < 30.0 or river_dist[idx] < 5.0 or lake_mask[idx] > 0:
				continue
			var cliff := slope > 40.0
			if rng.randf() > (0.4 if cliff else 0.22):
				continue
			var model := "cliff_face_a" if cliff else ("outcrop_strata_a" if _variant(x, z, 57, 2) == 0 else "outcrop_strata_b")
			var s := rng.randf_range(0.7, 1.2)
			var half := (9.0 if cliff else 5.0) * s
			if not _clear_of_paths(x, z, half) or _in_clearing(x, z, half):
				continue
			var gxd := heights[row * SIZE + col + 1] - heights[row * SIZE + col - 1]
			var gzd := heights[(row + 1) * SIZE + col] - heights[(row - 1) * SIZE + col]
			var yaw := atan2(-gxd, -gzd) + rng.randf_range(-0.2, 0.2)
			# Set into the slope as a band: the top just above the ground
			# behind it, the front coming out of the ground below.
			var up := Vector2(gxd, gzd).normalized()
			var depth := (3.5 if cliff else 3.0) * s
			var h_up := ground_at(x + up.x * depth, z + up.y * depth)
			var h_down := ground_at(x - up.x * depth, z - up.y * depth)
			if h_up - h_down < depth * 0.9:
				continue # Not one steady slope (a knoll or a ledge).
			var tall := (13.0 if cliff else 5.0) * s
			var h := h_up + 0.6 * s - tall
			var c := _shade(0.88, 1.08, 0.03)
			var woods := _forest_density(x, z, heights[idx])
			c.a = clampf(woods * 0.7, 0.0, 0.6)
			_put_wild(model, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, h, z)), yaw, c, cols, cols)
			_add_trunk(x, z, half * 0.6)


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
			var slope := _slope_deg(idx % SIZE, idx / SIZE)
			if slope > 18.0 or _in_clearing(x, z, 3.0):
				continue
			var yaw := rng.randf() * TAU
			if _burn(x, z) > 0.5:
				# Fire-felled trees, crisscrossed, mostly fallen one way.
				if rng.randf() > 0.32:
					continue
				var color := _shade(0.85, 1.15, 0.0)
				var roll := rng.randf()
				if roll < 0.62:
					var fall := 0.9 + (rng.randf_range(-0.5, 0.5) if rng.randf() < 0.6 else rng.randf_range(1.2, 2.0))
					_lay_long("log_charred_a", x, z, fall, rng.randf_range(0.8, 1.2), 5.0, 5.0, 0.45, color, log_cols, trunk_cols)
				elif roll < 0.9:
					var s := rng.randf_range(0.8, 1.3)
					if _clear_of_paths(x, z, 0.6 * s) and not _near_trunk(x, z, 0.6 * s):
						_put_wild("stump_charred_a", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s),
							Vector3(x, ground_at(x, z) - 0.05, z)), yaw, color, log_cols, trunk_cols)
						_add_trunk(x, z, 0.5 * s)
				else:
					var c := CHARRED * rng.randf_range(0.85, 1.2)
					c.a = 1.0
					_place_log(log_cols, x, z, c)
				continue
			var density := _forest_density(x, z, h)
			if h > TREE_LINE - 10.0:
				# Weathered silver logs among the alpine rocks.
				if rng.randf() < 0.04 and slope < 14.0:
					_lay_long("driftwood_a", x, z, yaw, rng.randf_range(0.7, 1.0), 4.0, 4.0, 0.45,
						_shade(0.85, 1.0, 0.0), log_cols, trunk_cols)
				continue
			if rng.randf() > density * 0.26:
				continue
			var sight := _in_sightline(x, z)
			var color := _shade(0.85, 1.1, 0.05)
			var roll := rng.randf()
			if roll < 0.46:
				var model := "log_mossy_a" if rng.randf() < 0.6 else "log_mossy_b"
				var length := 5.5 if model == "log_mossy_a" else 7.0
				_lay_long(model, x, z, yaw, rng.randf_range(0.8, 1.15), length, length, 0.75, color, log_cols, trunk_cols)
			elif roll < 0.58:
				var s := rng.randf_range(0.8, 1.25)
				if _clear_of_paths(x, z, 0.8 * s) and not _near_trunk(x, z, 0.8 * s):
					_put_wild("stump_rotten_a", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s),
						Vector3(x, ground_at(x, z) - 0.05, z)), yaw, color, log_cols, trunk_cols)
					_add_trunk(x, z, 0.7 * s)
			elif roll < 0.68:
				var s := rng.randf_range(0.8, 1.2)
				if _clear_of_paths(x, z, 0.7 * s) and not _near_trunk(x, z, 0.7 * s):
					_put_wild("stump_broken_tall_a", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s),
						Vector3(x, ground_at(x, z) - 0.1, z)), yaw, color, log_cols, trunk_cols)
					_add_trunk(x, z, 0.65 * s)
			elif roll < 0.8:
				if not sight and density > 0.5:
					_lay_long("deadfall_a", x, z, yaw, rng.randf_range(0.85, 1.1), 5.0, 5.0, 1.6, color, log_cols, trunk_cols)
			elif roll < 0.86:
				if not sight and slope < 10.0:
					var model := "root_plate_a" if rng.randf() < 0.55 else "root_plate_b"
					var length := 13.0 if model == "root_plate_a" else 16.0
					_lay_long(model, x, z, yaw, rng.randf_range(0.9, 1.1), 3.0, length, 1.6, color, log_cols, trunk_cols)
	_place_water_wood(log_cols, trunk_cols)


## Driftwood on the gravel bars and lake shores, and a few logjams where
## the river bends, outside the gorge.
func _place_water_wood(log_cols: InstanceCollisionData, trunk_cols: InstanceCollisionData) -> void:
	for i in range(0, river_pts.size(), 9):
		var s_along := float(i)
		var q := river_pts[i]
		if rng.randf() > 0.22:
			continue
		var a := rng.randf() * TAU
		var p := q + Vector2(cos(a), sin(a)) * rng.randf_range(4.0, 10.0)
		var idx := _index(p.x, p.y)
		if river_dist[idx] < 3.5 or _slope_deg(idx % SIZE, idx / SIZE) > 16.0:
			continue
		var color := _shade(0.88, 1.05, 0.0)
		_lay_long("driftwood_a", p.x, p.y, rng.randf() * TAU, rng.randf_range(0.7, 1.2), 4.0, 4.0, 0.45, color, log_cols,
			trunk_cols)
	# Logjams heaped against the banks, along the current.
	for i in range(40, river_pts.size() - 40, 70):
		if _in_gorge(float(i)) or rng.randf() > 0.6:
			continue
		var q := river_pts[i]
		var along := (river_pts[i + 5] - river_pts[i - 5]).normalized()
		var side := Vector2(-along.y, along.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var p := q + side * rng.randf_range(4.5, 6.5)
		_lay_long("logjam_a", p.x, p.y, atan2(-along.y, along.x) + rng.randf_range(-0.3, 0.3), rng.randf_range(0.8, 1.0),
			4.5, 4.5, 2.0, _shade(0.88, 1.05, 0.0), log_cols, trunk_cols, 1.0)
	for lake: Array in LAKES:
		var c: Vector2 = lake[0]
		var r: float = lake[1]
		for k in int(r / 6.0):
			var a := rng.randf() * TAU
			var p := c + Vector2(cos(a), sin(a)) * (r + rng.randf_range(2.0, 6.0))
			var idx := _index(p.x, p.y)
			if lake_mask[idx] > 0 or rng.randf() > 0.5:
				continue
			_lay_long("driftwood_a", p.x, p.y, a + PI * 0.5 + rng.randf_range(-0.6, 0.6), rng.randf_range(0.7, 1.1), 4.0, 4.0,
				0.45, _shade(0.88, 1.05, 0.0), log_cols, trunk_cols)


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
		if _near_trunk(q.x, q.y, radius + 0.3) or not _clear_of_paths(q.x, q.y, radius):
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
			var wet := 1.0 - smoothstep(4.0, 26.0, river_dist[idx])
			match tex:
				Tex.GRASS:
					if _in_clearing(x, z, -6.0):
						continue
					var meadow := _meadow(x, z)
					var drift := drifts.get_noise_2d(x, z)
					# Fewer, more muted flowers than before.
					var bloom := smoothstep(0.2, 0.45, absf(drift)) * (0.2 + meadow * 0.5)
					bloom *= 1.0 - smoothstep(TREE_LINE, TREE_LINE + 40.0, h) * 0.5
					var tall := smoothstep(-0.05, 0.3, drifts.get_noise_2d(x * 0.6 + 300.0, z * 0.6)) * (0.35 + meadow * 0.65)
					if _in_sightline(x, z, -10.0):
						tall *= 0.4
					if roll < bloom * 0.18:
						model = "flower_lupine" if drift > 0.0 else "flower_balsamroot"
						color = _shade(0.75, 0.9, 0.02)
					elif roll < bloom * 0.18 + wet * 0.3:
						model = "sedge_a"
						scale = rng.randf_range(0.8, 1.3)
					elif roll < bloom * 0.18 + wet * 0.3 + tall * 0.32:
						model = "grass_dry_tall_a" if _variant(x, z, 61, 2) == 0 or h < 120.0 else "grass_dry_tall_b"
						scale = rng.randf_range(0.8, 1.25)
					elif roll < 0.5:
						model = "grass_tuft_a" if rng.randf() < 0.6 else "grass_tuft_b"
						color = tint
						scale = rng.randf_range(0.8, 1.4)
					elif roll < 0.515:
						model = "dead_stalks_a"
					elif roll < 0.525 + meadow * 0.01:
						model = "thistle_a"
					elif roll < 0.545 and _forest_density(x, z, h) > 0.2 and not _in_sightline(x, z):
						model = "shrub_a" if rng.randf() < 0.7 else "shrub_b"
						color = _shade(0.75, 0.95, 0.04)
				Tex.FOREST_FLOOR:
					var density := _forest_density(x, z, h)
					var moist := maxf(wet, 1.0 - smoothstep(10.0, 60.0, river_dist[idx]))
					var fern := smoothstep(-0.25, 0.3, ferns.get_noise_2d(x, z)) * (0.4 + moist * 0.5)
					fern *= 1.0 - _deeps(x, z) * 0.6
					var sight := _in_sightline(x, z)
					var club := (moist * 0.12 + (0.06 if Vector2(x, z).distance_to(_ravine) < 120.0 else 0.0)) * (0.0 if sight else 1.0)
					var dry := (1.0 - moist) * smoothstep(0.1, -0.3, ferns.get_noise_2d(x * 0.5 + 200.0, z * 0.5))
					var t := fern * 0.62
					if roll < t:
						model = "fern_sword_a" if _variant(x, z, 71, 2) == 0 else "fern_sword_b"
						scale = rng.randf_range(0.7, 1.15)
					elif roll < t + club:
						model = "devils_club_a"
						scale = rng.randf_range(0.8, 1.2)
					elif roll < t + club + dry * 0.14 * (0.5 if sight else 1.0):
						model = "huckleberry_a"
						scale = rng.randf_range(0.8, 1.2)
					elif roll < t + club + dry * 0.14 + (1.0 - density) * 0.08:
						model = "fern_bracken_a"
						scale = rng.randf_range(0.8, 1.3)
					elif roll < t + club + dry * 0.14 + 0.08 + density * 0.025:
						model = "moss_mound_a"
						scale = rng.randf_range(0.5, 1.0)
						color = _shade(0.85, 1.05, 0.04)
					elif roll < t + club + dry * 0.14 + 0.13 + 0.03:
						model = "branch_litter_a"
						scale = rng.randf_range(0.7, 1.2)
						color = _shade(0.8, 1.0, 0.03)
					elif roll < t + club + dry * 0.14 + 0.16 + 0.008:
						model = "mushroom_cluster_a"
					elif roll < t + club + dry * 0.14 + 0.17 + 0.1:
						model = "grass_tuft_b"
						color = tint.darkened(0.2)
				Tex.ASH:
					var fireweed := smoothstep(-0.25, 0.3, drifts.get_noise_2d(x, z))
					if roll < fireweed * 0.22:
						model = "flower_fireweed"
						scale = rng.randf_range(0.8, 1.3)
						color = _shade(0.8, 0.95, 0.03)
					elif roll < fireweed * 0.22 + 0.05:
						model = "dead_stalks_a"
						color = _shade(0.45, 0.7, 0.0)
					elif roll < fireweed * 0.22 + 0.09:
						model = "grass_dry_tall_b"
						color = _shade(0.7, 0.9, 0.0)
					elif roll < fireweed * 0.22 + 0.12:
						model = "branch_litter_a"
						color = CHARRED * rng.randf_range(0.9, 1.3)
						color.a = 1.0
					elif roll < fireweed * 0.22 + 0.2:
						model = "grass_tuft_a"
						color = tint.lerp(_ground_colors.terrain_colors[Tex.ASH], 0.3)
				Tex.GRAVEL:
					if _in_clearing(x, z, -4.0) or road_dist[idx] < 4.0:
						continue
					if river_dist[idx] < 9.0 and roll < 0.035:
						model = "cobbles_a"
						scale = rng.randf_range(0.7, 1.2)
					elif roll < 0.2:
						model = "grass_tuft_a"
						color = tint
					elif roll < 0.24 + wet * 0.1:
						model = "sedge_a"
					elif roll < 0.3 and river_dist[idx] > 4.0:
						model = "shrub_a"
						scale = rng.randf_range(0.8, 1.4)
				Tex.ROCK:
					var slope := _slope_deg(idx % SIZE, idx / SIZE)
					if roll < 0.035 and slope < 30.0:
						model = "scree_patch_a"
						scale = rng.randf_range(0.7, 1.3)
					elif roll < 0.07:
						model = "grass_tuft_b"
						color = tint.lerp(_ground_colors.terrain_colors[Tex.ROCK], 0.3)
			if model == "":
				continue
			var yaw := rng.randf() * TAU
			var basis := Basis(Vector3.UP, yaw)
			if model in FLAT_COVER:
				basis = _ground_basis(x, z, yaw)
				if model == "scree_patch_a" or model == "cobbles_a":
					color.a = 0.0 # No moss on loose stones.
			_put(model, Transform3D(basis.scaled(Vector3.ONE * scale), Vector3(x, ground_at(x, z) - 0.04, z)), color)
	_place_trail_edges()


## A basis turned by `yaw` and tilted to lie on the ground at (x, z).
func _ground_basis(x: float, z: float, yaw: float) -> Basis:
	var n := Vector3(ground_at(x - 1.0, z) - ground_at(x + 1.0, z), 2.0, ground_at(x, z - 1.0) - ground_at(x, z + 1.0)).normalized()
	return Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, yaw)


## Worn trail edges: small stones pushed to the sides of the tread.
func _place_trail_edges() -> void:
	for path in trails:
		for i in range(0, path.size() - 1, 2):
			if rng.randf() > 0.3:
				continue
			var a := path[i]
			var b := path[mini(i + 1, path.size() - 1)]
			var d := (b - a).normalized()
			var side := Vector2(-d.y, d.x) * (1.0 if rng.randf() < 0.5 else -1.0)
			var q := a + side * rng.randf_range(1.9, 2.6)
			var idx := _index(q.x, q.y)
			if trail_dist[idx] < 1.6 or river_dist[idx] < 3.0 or lake_mask[idx] > 0 or _in_clearing(q.x, q.y, -2.0):
				continue
			var c := _shade(0.8, 1.0, 0.02)
			c.a = 0.0
			_put("cobbles_a", Transform3D(_ground_basis(q.x, q.y, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.25, 0.4)),
				Vector3(q.x, ground_at(q.x, q.y) - 0.03, q.y)), c)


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


## The realistic water (scripts/tools/make_water_materials.gd writes it); the
## art style swaps in its own water material at run time.
func _water_material() -> Material:
	return load("res://art/models/materials/river_water.tres")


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
			# Wound to face up (clockwise seen from above).
			for pair in [[prev_l, 0.0, prev_v], [prev_r, 1.0, prev_v], [r, 1.0, v], [prev_l, 0.0, prev_v], [r, 1.0, v], [l, 0.0, v]]:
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
	sound.unit_size = 5.0
	sound.max_distance = 70.0
	sound.volume_db = -5.0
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
		water.set_instance_shader_parameter(&"flow", 0.0)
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


## A footbridge wherever a trail crosses the river outside the gorge: from
## the graded bank on one side to the other, ramps reaching down to the ground.
func _add_footbridges() -> void:
	var count := 0
	for path in trails:
		var i := 0
		while i < path.size():
			if _river_at(path[i]) >= 2.0 or _in_gorge(river_s[_index(path[i].x, path[i].y)]):
				i += 1
				continue
			var j0 := i
			while j0 > 0 and _river_at(path[j0]) < 3.5:
				j0 -= 1
			var j1 := i
			while j1 < path.size() - 1 and _river_at(path[j1]) < 3.5:
				j1 += 1
			i = j1 + 1
			var a := path[j0]
			var b := path[j1]
			var span := a.distance_to(b)
			if span > 25.0:
				push_warning("trail runs %.0f m along the river at %s: no bridge" % [span, a])
				continue
			var dir := Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
			# Flush with the higher bank, so stepping onto it is a step down.
			var deck := maxf(height_at(a.x, a.y), height_at(b.x, b.y)) - 0.05
			var half := span * 0.5 + 0.5
			var low := minf(height_at(a.x - dir.x * 2.6, a.y - dir.z * 2.6), height_at(b.x + dir.x * 2.6, b.y + dir.z * 2.6))
			var bridge: StaticBody3D = load("res://scenes/zones/shared/footbridge.tscn").instantiate()
			bridge.name = "Footbridge%d" % count
			bridge.set("deck_length", half * 2.0)
			var drop := maxf(deck - low + 0.15, 0.5)
			bridge.set("ramp_drop", drop)
			bridge.set("ramp_length", maxf(2.4, drop / tan(deg_to_rad(18.0))))
			var mid := (a + b) * 0.5
			bridge.transform = Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), Vector3(mid.x, deck, mid.y))
			_own(bridge, scene_root)
			count += 1
	print("footbridges: ", count)


func _river_at(p: Vector2) -> float:
	return river_dist[_index(p.x, p.y)]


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


## Prints every stretch of trail or road steeper than MAX_TRAIL_DEG once
## graded, measured over 5 m of path, so climbs the player can't walk show up
## without building the scene.
func _report_trail_grades() -> void:
	var all: Array[PackedVector2Array] = []
	all.append_array(trails)
	all.append_array(roads)
	var worst_total := 0.0
	for pi in all.size():
		var path := all[pi]
		var label := ("Trail%d" % pi) if pi < trails.size() else ("Road%d" % (pi - trails.size()))
		var worst := 0.0
		var length := 0.0
		var run_from := -1
		for i in range(10, path.size(), 2):
			var a := path[i - 10]
			var b := path[i]
			var run := a.distance_to(b)
			length += path[i - 2].distance_to(b)
			var deg := rad_to_deg(atan(absf(ground_at(b.x, b.y) - ground_at(a.x, a.y)) / maxf(run, 0.01)))
			worst = maxf(worst, deg)
			if deg > MAX_TRAIL_DEG and run_from < 0:
				run_from = i
			elif deg <= MAX_TRAIL_DEG and run_from >= 0:
				var p0 := path[run_from]
				print("  %s steep from (%.0f, %.0f, %.0f) to (%.0f, %.0f, %.0f)" % [label, p0.x, ground_at(p0.x, p0.y), p0.y,
					b.x, ground_at(b.x, b.y), b.y])
				run_from = -1
		print("%s: %.0f m, steepest %.1f deg" % [label, length, worst])
		worst_total = maxf(worst_total, worst)
	print("steepest of all: %.1f deg" % worst_total)


## Prints how close the placed colliders (trunks, rocks, logs) come to the
## center line of each trail and road: the nearest one, and how many meters
## of path have one within 1.5 m, where a walker would have to step round it.
## The trails in the home woods are summed up at the end.
func _report_trail_clearance(sets: Array[InstanceCollisionData]) -> void:
	var grid: Dictionary[Vector2i, Array] = {}
	for data in sets:
		for i in data.count():
			var p := data.positions[i]
			var key := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
			if not grid.has(key):
				grid[key] = []
			grid[key].append([data.shape_kind == InstanceCollisionData.ShapeKind.BOX, Vector2(p.x, p.z), data.sizes[i],
				data.yaws[i]])
	var all: Array[PackedVector2Array] = []
	all.append_array(trails)
	all.append_array(roads)
	var home_nearest := INF
	var home_tight := 0
	for pi in all.size():
		var path := all[pi]
		var nearest := INF
		var at := Vector2()
		var tight := 0
		for i in range(0, path.size(), 2):
			var q := path[i]
			var c := _clearance(grid, q)
			var home := q.distance_to(_home) < HOME_WOODS_EDGE
			if c < nearest:
				nearest = c
				at = q
			if home:
				home_nearest = minf(home_nearest, c)
			if c < 1.5:
				tight += 1
				if home:
					home_tight += 1
		print("%s: nearest collider %.1f m from the center line at (%.0f, %.0f); %d m with one within 1.5 m" % [
			("Trail%d" % pi) if pi < trails.size() else ("Road%d" % (pi - trails.size())), nearest, at.x, at.y, tight])
	print("home woods trails: nearest collider %.1f m from the center line; %d m with one within 1.5 m" % [home_nearest,
		home_tight])


## Distance from `q` to the nearest collider in `grid` (8 m cells of
## [is box, center, size, yaw]), 0 if inside one.
static func _clearance(grid: Dictionary[Vector2i, Array], q: Vector2) -> float:
	var best := INF
	var cx := floori(q.x / 8.0)
	var cz := floori(q.y / 8.0)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			for s: Array in grid.get(Vector2i(cx + dx, cz + dz), []):
				var rel: Vector2 = q - (s[1] as Vector2)
				var size: Vector3 = s[2]
				if s[0]:
					var local := rel.rotated(float(s[3]))
					best = minf(best, Vector2(maxf(absf(local.x) - size.x * 0.5, 0.0),
						maxf(absf(local.y) - size.z * 0.5, 0.0)).length())
				else:
					best = minf(best, maxf(rel.length() - size.x, 0.0))
	return best


## A cheap "distance along" value for dashing trails on the map.
func _trail_along(idx: int) -> float:
	var x := idx % SIZE
	var z := idx / SIZE
	return float(x + z) * 0.5
