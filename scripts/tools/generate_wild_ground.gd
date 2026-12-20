extends SceneTree
## Builds the wild ground in the painterly flat-color style: the understory
## (sword fern, bracken, huckleberry, devil's club, moss mounds, mushrooms,
## fallen branches), the open ground (tall dry grass, sedge, thistle, dead
## stalks), the deadwood (mossy logs with bracket fungi, upturned root plates,
## crisscrossed deadfall, broken and rotten stumps, charred logs and stumps,
## driftwood and logjams), the stone (mossy and lichen-crusted boulders,
## layered outcrops and cliff faces, scree and river cobbles) and a deer
## skeleton.
##
## Models with colliders store their shapes in the scene root's metadata
## (see PaintedMeshKit.save_lods); generate_basin.gd reads them.
##
## Writes art/models/materials/painterly_wild_{plants,deadwood,stone}.tres and
## art/models/painterly/<model>.tscn. Run from the repo root (then an import,
## then generate_basin.gd):
##   godot --headless --path . -s scripts/tools/generate_wild_ground.gd

const Kit := preload("res://scripts/tools/painted_mesh_kit.gd")

const BARK := Color("4b3c32")
const BARK_DARK := Color("2c231d")
const WOOD := Color("a08a68")
const WOOD_ROT := Color("6e5a43")
const MOSS := Color("3e5a2a")
const MOSS_LIGHT := Color("5d7a35")
const MOSS_DARK := Color("2b4020")
const FUNGUS := Color("c4b08a")
const FUNGUS_UNDER := Color("8d7a5c")
const CHAR := Color("151211")
const CHAR_GREY := Color("3d3733")
const DRIFT := Color("aca596")
const DRIFT_DARK := Color("7b766b")
const SOIL := Color("3a2c22")
const SOIL_DARK := Color("221a15")
const ROOT := Color("3f3127")
const STONE := Color("7a746a")
const STONE_DARK := Color("4f4b45")
const LICHEN_PALE := Color("9fa688")
const LICHEN_RUST := Color("8e7a45")
const BONE := Color("d2c8b0")
const BONE_DIRTY := Color("978d78")

var kit := Kit.new()
var rng: RandomNumberGenerator
var plant_mat: ShaderMaterial
var wood_mat: ShaderMaterial
var stone_mat: ShaderMaterial


func _initialize() -> void:
	rng = kit.rng
	plant_mat = kit.material("painterly_wild_plants", true,
		{"wind_sway": 0.07, "sway_height": 1.4, "wind_speed": 1.1, "flip_back_normals": false, "back_shade": 0.92})
	wood_mat = kit.material("painterly_wild_deadwood", true, {"back_shade": 0.6})
	stone_mat = kit.material("painterly_wild_stone", false,
		{"moss_strength": 1.0, "moss_color": Color(0.33, 0.45, 0.2)})
	_plants()
	_deadwood()
	_stone()
	_skeleton()
	quit()


# --- Small helpers --------------------------------------------------------------------

## A strip of quads along `spine` with half-widths `widths`, lying across
## `across`; front faces toward `up`.
func _strip(st: SurfaceTool, spine: Array[Vector3], widths: Array[float], across: Vector3, colors: Array[Color],
		up: Vector3) -> void:
	for k in range(1, spine.size()):
		var a0 := spine[k - 1] - across * widths[k - 1]
		var a1 := spine[k - 1] + across * widths[k - 1]
		var b0 := spine[k] - across * widths[k]
		var b1 := spine[k] + across * widths[k]
		var c: Color = colors[mini(k - 1, colors.size() - 1)]
		_plant_face(st, a0, b0, b1, c, up)
		if widths[k - 1] > 0.0:
			_plant_face(st, a0, b1, a1, c, up)


## A plant triangle: front toward `up`, normal tilted up so plants shade
## like the ground under them.
func _plant_face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, up: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.dot(up) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = (n.normalized() * 0.35 + Vector3.UP).normalized()
	Kit.tri(st, a, b, c, n, color)


## An arching blade or frond spine from `base` out along `dir` (horizontal)
## rising `rise` and drooping back down at the tip.
static func _arch(base: Vector3, dir: Vector3, length: float, rise: float, droop: float, segs: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for k in segs + 1:
		var t := float(k) / segs
		var out := dir * length * t * (0.35 + 0.65 * t)
		var y := rise * sin(t * PI * 0.62) - droop * t * t
		pts.append(base + out + Vector3.UP * y)
	return pts


# --- Plants -------------------------------------------------------------------------

func _plants() -> void:
	for v in 2:
		kit.save_lods("fern_sword_%s" % ["a", "b"][v], "PlantLOD", [_sword_fern(v, 0), _sword_fern(v, 1)])
	kit.save_lods("fern_bracken_a", "PlantLOD", [_bracken(0), _bracken(1)])
	kit.save_lods("huckleberry_a", "PlantLOD", [_huckleberry(0), _huckleberry(1)])
	kit.save_lods("devils_club_a", "PlantLOD", [_devils_club(0), _devils_club(1)])
	kit.save_lods("moss_mound_a", "PlantLOD", [_moss_mound(0), _moss_mound(1)])
	kit.save_lods("mushroom_cluster_a", "PlantLOD", [_mushrooms()])
	for v in 2:
		kit.save_lods("grass_dry_tall_%s" % ["a", "b"][v], "PlantLOD", [_tall_grass(v, 0), _tall_grass(v, 1)])
	kit.save_lods("sedge_a", "PlantLOD", [_sedge(0), _sedge(1)])
	kit.save_lods("thistle_a", "PlantLOD", [_thistle(0), _thistle(1)])
	kit.save_lods("dead_stalks_a", "PlantLOD", [_dead_stalks(0), _dead_stalks(1)])
	kit.save_lods("branch_litter_a", "PlantLOD", [_branch_litter()])


## Sword fern: a dark rosette of long arching fronds with toothed edges.
func _sword_fern(variant: int, lod: int) -> ArrayMesh:
	rng.seed = 2101 + variant
	var st := Kit.begin()
	var count: int = [13, 10][variant] if lod == 0 else 6
	var base_c := Color("2d4729") if variant == 0 else Color("33502c")
	for f in count:
		var a := TAU * f / count + rng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var across := Vector3(-dir.z, 0.0, dir.x)
		var length := rng.randf_range(0.75, 1.15)
		var segs := 6 if lod == 0 else 3
		var spine := _arch(Vector3.UP * 0.05, dir, length, rng.randf_range(0.45, 0.7), rng.randf_range(0.2, 0.5), segs)
		var widths: Array[float] = []
		for k in segs + 1:
			var t := float(k) / segs
			var w := 0.11 * sin(minf(t * 1.15, 1.0) * PI) + 0.01
			if lod == 0 and k % 2 == 1:
				w *= 1.35 # Toothed edge.
			widths.append(w * (1.0 - t * 0.2))
		var c := kit.jitter(base_c, 0.1)
		var colors: Array[Color] = []
		for k in segs:
			colors.append(Kit.shade(c, lerpf(0.75, 1.15, float(k) / segs)))
		_strip(st, spine, widths, across, colors, Vector3.UP)
	return Kit.finish(st, plant_mat)


## Bracken: stiff stalks holding flat, tiered triangular fronds, browning.
func _bracken(lod: int) -> ArrayMesh:
	rng.seed = 2111
	var st := Kit.begin()
	for s in (4 if lod == 0 else 2):
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.1, 0.45)
		var h := rng.randf_range(0.45, 0.8)
		var lean := Vector3(rng.randf_range(-0.15, 0.15), 0.0, rng.randf_range(-0.15, 0.15))
		var top := base + Vector3.UP * h + lean
		var brown := rng.randf()
		var c := Color("566a32").lerp(Color("8a7642"), brown * 0.7)
		if lod == 0:
			Kit.spike(st, base, top - base, h, 0.012, Color("4a4030"), 3)
		var dir := Vector3(cos(a + 1.3), 0.0, sin(a + 1.3))
		var across := Vector3(-dir.z, 0.0, dir.x)
		for tier in (3 if lod == 0 else 1):
			var y := -0.08 * tier
			var span := 0.55 - tier * 0.12
			var tc := Kit.shade(c, 1.0 - tier * 0.08)
			for side: float in [-1.0, 1.0]:
				var tip := top + across * side * span + Vector3.UP * (y - 0.12) + dir * 0.05
				var front := top + dir * (0.35 - tier * 0.08) + Vector3.UP * (y - 0.05)
				var back := top - dir * (0.3 - tier * 0.07) + Vector3.UP * y
				_plant_face(st, top + Vector3.UP * y, tip, front, Kit.shade(tc, 1.1), Vector3.UP)
				_plant_face(st, top + Vector3.UP * y, back, tip, tc, Vector3.UP)
	return Kit.finish(st, plant_mat)


## Huckleberry: a twiggy upright bush, small leaves turning red at the tips.
func _huckleberry(lod: int) -> ArrayMesh:
	rng.seed = 2121
	var st := Kit.begin()
	var twigs := 14 if lod == 0 else 6
	for i in twigs:
		var a := rng.randf() * TAU
		var dir := (Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.45)).normalized()
		var length := rng.randf_range(0.8, 1.4)
		var base := Vector3(cos(a), 0.0, sin(a)) * 0.08
		Kit.spike(st, base, dir, length, 0.015, Color("5a4632"), 3)
		var leaves := 10 if lod == 0 else 4
		for l in leaves:
			var t := rng.randf_range(0.3, 1.0)
			var p := base + dir * length * t
			var la := rng.randf() * TAU
			var ld := Vector3(cos(la), 0.15, sin(la))
			var size := rng.randf_range(0.09, 0.15) * (1.6 if lod == 1 else 1.0)
			var red := smoothstep(0.55, 1.0, t) * rng.randf()
			var c := Color("4b5d2d").lerp(Color("7a3a2a"), red * 0.8)
			var across := Vector3(-ld.z, 0.0, ld.x)
			_plant_face(st, p, p + ld * size + across * size * 0.5, p + ld * size * 2.0, c, Vector3.UP)
			_plant_face(st, p, p + ld * size * 2.0, p + ld * size - across * size * 0.5, Kit.shade(c, 0.88), Vector3.UP)
	return Kit.finish(st, plant_mat)


## Devil's club: crooked spiny canes topped by huge flat maple-like leaves
## and a red berry spike.
func _devils_club(lod: int) -> ArrayMesh:
	rng.seed = 2131
	var st := Kit.begin()
	for cane in (4 if lod == 0 else 3):
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.1, 0.5)
		var h := rng.randf_range(0.8, 1.35)
		var lean := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.15, 0.4)
		var pts: Array[Vector3] = [base, base + Vector3.UP * h * 0.4 + lean * 0.3,
			base + Vector3.UP * h * 0.75 + lean * 0.8 + Vector3(0.1, 0, -0.08), base + Vector3.UP * h + lean]
		Kit.limb(st, pts, 0.035, 0.022, 4 if lod == 0 else 3, Color("6a5a3a"))
		if lod == 0:
			for s in 10:
				var k := rng.randi_range(0, 2)
				var p := pts[k].lerp(pts[k + 1], rng.randf())
				var sa := rng.randf() * TAU
				Kit.spike(st, p, Vector3(cos(sa), rng.randf_range(-0.2, 0.5), sin(sa)), 0.07, 0.008, Color("b0a070"), 3)
		var top := pts[3]
		for leaf in (3 if lod == 0 else 2):
			var la := rng.randf() * TAU
			var center := top + Vector3(cos(la), 0.0, sin(la)) * 0.25 + Vector3.UP * rng.randf_range(-0.15, 0.05)
			var r := rng.randf_range(0.22, 0.32)
			var lobes := 7 if lod == 0 else 5
			var c := Color("6a7e36").lerp(Color("8a9640"), rng.randf() * 0.5)
			var prev := Vector3()
			for j in lobes * 2 + 1:
				var ja := la + TAU * j / (lobes * 2)
				var rr := r * (1.0 if j % 2 == 0 else 0.62)
				var p := center + Vector3(cos(ja) * rr, -rr * 0.25, sin(ja) * rr)
				if j > 0:
					_plant_face(st, center + Vector3.UP * 0.04, prev, p, Kit.shade(c, 0.92 if j % 2 == 0 else 1.05), Vector3.UP)
				prev = p
		if lod == 0 and cane < 2:
			Kit.spike(st, top, Vector3(0.1, 1.0, 0.0), 0.3, 0.05, Color("8a2a20"), 4, Color("b03a28"))
	return Kit.finish(st, plant_mat)


func _moss_mound(lod: int) -> ArrayMesh:
	rng.seed = 2141
	var st := Kit.begin()
	for i in (4 if lod == 0 else 2):
		var c := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.4, 0.4))
		var r := rng.randf_range(0.45, 0.75)
		kit.blob(st, c, Vector3(r, r * 0.4, r * 0.9), 1, MOSS_DARK.darkened(0.3), MOSS.darkened(0.15), Vector3(0, -0.4, 0),
			-0.1, 0.4, -0.05, 0.3)
	return Kit.finish(st, plant_mat)


## A cluster of pale mushrooms: thin stems, conical caps with dark gills.
func _mushrooms() -> ArrayMesh:
	rng.seed = 2151
	var st := Kit.begin()
	for m in 7:
		var p := Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))
		var h := rng.randf_range(0.05, 0.16)
		var tilt := Vector3(rng.randf_range(-0.2, 0.2), 1.0, rng.randf_range(-0.2, 0.2)).normalized()
		Kit.spike(st, p, tilt, h * 1.05, 0.012, Color("d6ccb4"), 3)
		var top := p + tilt * h
		var r := rng.randf_range(0.03, 0.07)
		var cap := Color("b9a47e").lerp(Color("d8d0bc"), rng.randf())
		var rim: Array[Vector3] = []
		for j in 6:
			var a := TAU * j / 6.0
			rim.append(top + Vector3(cos(a) * r, -r * 0.3, sin(a) * r))
		for j in 6:
			Kit.face(st, top + tilt * r * 0.7, rim[j], rim[(j + 1) % 6], cap, Vector3.UP)
			Kit.face(st, top, rim[j], rim[(j + 1) % 6], Color("4a3e32"), Vector3.DOWN)
	return Kit.finish(st, plant_mat)


## Tall dry grass: a loose clump of long straw blades over a green base.
func _tall_grass(variant: int, lod: int) -> ArrayMesh:
	rng.seed = 2161 + variant
	var st := Kit.begin()
	var blades := (26 if variant == 0 else 20) if lod == 0 else 9
	var straw := Color("a2915e") if variant == 0 else Color("8c8670")
	for b in blades:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var base := dir * rng.randf_range(0.0, 0.22)
		var h := rng.randf_range(0.6, 1.25) * (1.15 if variant == 1 else 1.0)
		var bend := rng.randf_range(0.1, 0.45)
		var across := Vector3(-dir.z, 0.0, dir.x)
		var w := rng.randf_range(0.02, 0.035) * (1.6 if lod == 1 else 1.0)
		var mid := base + dir * bend * 0.4 + Vector3.UP * h * 0.6
		var tip := base + dir * bend + Vector3.UP * h
		var c := kit.jitter(straw, 0.12)
		var low := c.lerp(Color("4f5a2e"), 0.5 * rng.randf())
		_plant_face(st, base - across * w, mid - across * w * 0.7, mid + across * w * 0.7, Kit.shade(low, 0.85), Vector3.UP + dir)
		_plant_face(st, base - across * w, mid + across * w * 0.7, base + across * w, Kit.shade(low, 0.85), Vector3.UP + dir)
		_plant_face(st, mid - across * w * 0.7, tip, mid + across * w * 0.7, c, Vector3.UP + dir)
		if variant == 0 and lod == 0 and b % 4 == 0:
			# Seed head: a narrow darker spike at the tip.
			Kit.spike(st, tip, (tip - mid).normalized(), 0.12, 0.012, Kit.shade(c, 0.75), 3)
	return Kit.finish(st, plant_mat)


func _sedge(lod: int) -> ArrayMesh:
	rng.seed = 2171
	var st := Kit.begin()
	for b in (22 if lod == 0 else 8):
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var across := Vector3(-dir.z, 0.0, dir.x)
		var h := rng.randf_range(0.4, 0.75)
		var spine := _arch(dir * 0.05, dir, rng.randf_range(0.2, 0.5), h, h * 0.4, 2)
		var w := 0.022 * (1.6 if lod == 1 else 1.0)
		var c := kit.jitter(Color("3a4b29"), 0.12)
		_strip(st, spine, [w, w * 0.7, 0.0] as Array[float], across, [Kit.shade(c, 0.85), c] as Array[Color], Vector3.UP)
	return Kit.finish(st, plant_mat)


## Thistle: a stiff stalk with spiny leaves and muted purple-grey heads.
func _thistle(lod: int) -> ArrayMesh:
	rng.seed = 2181
	var st := Kit.begin()
	for s in (2 if lod == 0 else 1):
		var base := Vector3(rng.randf_range(-0.15, 0.15), 0.0, rng.randf_range(-0.15, 0.15))
		var h := rng.randf_range(0.9, 1.3)
		var top := base + Vector3(rng.randf_range(-0.1, 0.1), h, rng.randf_range(-0.1, 0.1))
		Kit.spike(st, base, top - base, h, 0.02, Color("7a7a52"), 4 if lod == 0 else 3, Color(-1, 0, 0), 1.2)
		for l in (6 if lod == 0 else 3):
			var y := rng.randf_range(0.1, 0.7)
			var a := rng.randf() * TAU
			var dir := Vector3(cos(a), 0.0, sin(a))
			var across := Vector3(-dir.z, 0.0, dir.x)
			var p := base.lerp(top, y)
			var length := 0.35 * (1.0 - y * 0.5)
			var c := Color("6f7a52").lerp(Color("8a8f68"), rng.randf())
			for j in 3:
				var q0 := p + dir * length * j / 3.0 + Vector3.UP * 0.02 * j
				var q1 := p + dir * length * (j + 1) / 3.0 + Vector3.UP * 0.02 * (j + 1)
				_plant_face(st, q0, q0 + dir * length * 0.15 + across * 0.09, q1, c, Vector3.UP)
				_plant_face(st, q0, q1, q0 + dir * length * 0.15 - across * 0.09, Kit.shade(c, 0.9), Vector3.UP)
		for head in (3 if lod == 0 else 1):
			var hp := top + Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.1, 0.0), rng.randf_range(-0.08, 0.08))
			kit.blob(st, hp, Vector3(0.05, 0.045, 0.05), 0, Color("7e8060"), Color("8e9070"), hp, 0.0, 2.0, -INF, 0.13, 1.0, 0.0)
			Kit.spike(st, hp + Vector3.UP * 0.02, Vector3.UP, 0.07, 0.045, Color("9a7a9a"), 5, Color("b89ab4"), 1.0)
	return Kit.finish(st, plant_mat)


## Dead stalks: last year's bare grey stalks, some with spoked seed heads.
func _dead_stalks(lod: int) -> ArrayMesh:
	rng.seed = 2191
	var st := Kit.begin()
	for s in (8 if lod == 0 else 4):
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.0, 0.3)
		var h := rng.randf_range(0.7, 1.5)
		var top := base + Vector3(rng.randf_range(-0.2, 0.2), h, rng.randf_range(-0.2, 0.2))
		var c := Color("8a8070").lerp(Color("6a6256"), rng.randf())
		Kit.spike(st, base, top - base, h + 0.05, 0.014, c, 3, Color(-1, 0, 0), 1.2)
		if s % 3 == 0 and lod == 0:
			for spoke in 7:
				var sa := TAU * spoke / 7.0
				Kit.spike(st, top, Vector3(cos(sa), 0.45, sin(sa)), 0.16, 0.006, c, 3, Color(-1, 0, 0), 1.2)
	return Kit.finish(st, plant_mat)


## Fallen branches lying on the ground, about three meters across.
func _branch_litter() -> ArrayMesh:
	rng.seed = 2201
	var st := Kit.begin()
	for b in 6:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var start := Vector3(rng.randf_range(-1.2, 1.2), 0.05, rng.randf_range(-1.2, 1.2))
		var length := rng.randf_range(0.9, 2.2)
		var c := Color("4e4236").lerp(Color("7a7062"), rng.randf())
		Kit.spike(st, start, dir + Vector3.UP * 0.02, length, rng.randf_range(0.025, 0.05), c, 4)
		for t in 2:
			var p := start + dir * length * rng.randf_range(0.2, 0.7)
			var side := Vector3(-dir.z, 0.15, dir.x) * (1.0 if t == 0 else -1.0)
			Kit.spike(st, p, (dir + side).normalized(), length * 0.35, 0.015, c, 3)
	return Kit.finish(st, plant_mat)


# --- Deadwood -----------------------------------------------------------------------

func _deadwood() -> void:
	var specs := [
		["log_mossy_a", 2301, 11.0, 0.55, "moss"],
		["log_mossy_b", 2302, 14.0, 0.72, "moss"],
		["log_charred_a", 2303, 10.0, 0.42, "char"],
		["driftwood_a", 2304, 8.0, 0.4, "drift"],
	]
	for s in specs:
		var lods: Array = []
		var boxes: Array = []
		for lod in 3:
			lods.append(_log_mesh(s, lod, boxes if lod == 0 else []))
		kit.save_lods(s[0], "LogLOD", lods, {"boxes": boxes})
	for v in 2:
		var boxes: Array = []
		var lods: Array = [_root_plate(v, 0, boxes), _root_plate(v, 1, []), _root_plate(v, 2, [])]
		kit.save_lods("root_plate_%s" % ["a", "b"][v], "LogLOD", lods, {"boxes": boxes})
	var stumps := [["stump_broken_tall_a", 2321, 2.8, 0.55, "broken"], ["stump_rotten_a", 2322, 0.85, 0.62, "rotten"],
		["stump_charred_a", 2323, 1.4, 0.42, "char"]]
	for s in stumps:
		kit.save_lods(s[0], "StumpLOD", [_stump(s, 0), _stump(s, 1)],
			{"cylinders": [[Vector3(0, float(s[2]) * 0.5, 0), float(s[3]) * 1.05, float(s[2])]]})
	for spec in [["deadfall_a", 2331, "bark", 4], ["logjam_a", 2332, "drift", 7]]:
		var boxes: Array = []
		var lods: Array = [_pile(spec, 0, boxes), _pile(spec, 1, []), _pile(spec, 2, [])]
		kit.save_lods(spec[0], "LogLOD", lods, {"boxes": boxes})


## Colors of a log's side: furrowed bark (moss on top), charred black with
## grey checks, or bleached driftwood.
func _bark_color(kind: String, i: int, k: int, n: Vector3) -> Color:
	match kind:
		"char":
			if (i + k) % 3 == 0 or n.y > 0.75:
				return CHAR_GREY
			return CHAR
		"drift":
			return DRIFT if i % 3 != 0 else DRIFT_DARK
	var c := BARK if i % 3 != 0 else BARK_DARK
	# Moss in a continuous cap along the top, its edge creeping up and down
	# the sides from ring to ring.
	var edge := 0.15 + 0.3 * (0.5 + 0.5 * sin(float(k) * 2.1 + float(i) * 0.4))
	if kind == "moss" and n.y > edge:
		c = MOSS_LIGHT if n.y > 0.8 else MOSS
	elif kind == "moss" and n.y < -0.5:
		c = c.darkened(0.3)
	return c


## A log along X centered on the origin, its underside a little below y = 0
## (instances sit on the ground): a sagging, tapering tube with jagged
## broken ends, branch stubs and (when mossy) bracket fungi.
func _log_mesh(spec: Array, lod: int, boxes: Array) -> ArrayMesh:
	rng.seed = int(spec[1])
	var length: float = spec[2]
	var r0: float = spec[3]
	var kind: String = spec[4]
	var st := Kit.begin()
	var axis := _log_axis(st, kind, Vector3(-length * 0.5, r0 * 0.7, 0.0), Vector3.RIGHT, length, r0, r0 * 0.7, lod,
		kind == "drift")
	if lod < 2 and kind == "moss":
		_fungi(st, axis, r0, 5 if lod == 0 else 2)
	if boxes != null:
		_log_boxes(boxes, axis[0], axis[axis.size() - 1], r0)
	return Kit.finish(st, wood_mat)


## Draws one log from `start` along `dir` and returns its center line.
## `rootball`: a splayed root end instead of a broken one (driftwood).
func _log_axis(st: SurfaceTool, kind: String, start: Vector3, dir: Vector3, length: float, r_start: float,
		r_end: float, lod: int, rootball: bool) -> Array[Vector3]:
	dir = dir.normalized()
	var segs: int = [6, 4, 2][lod]
	var sides: int = [9, 6, 4][lod]
	var side_dir := dir.cross(Vector3.UP).normalized()
	if side_dir == Vector3.ZERO:
		side_dir = Vector3.FORWARD
	var centers: Array[Vector3] = []
	var radii: Array[float] = []
	var wiggle := rng.randf() * TAU
	for k in segs + 1:
		var t := float(k) / segs
		var sag := -sin(t * PI) * length * 0.012
		var bend := side_dir * sin(t * 2.3 + wiggle) * length * 0.012
		centers.append(start + dir * length * t + Vector3.UP * sag + bend)
		radii.append(lerpf(r_start, r_end, t) * (1.0 + 0.08 * sin(t * 9.0 + wiggle)))
	var rings := Kit.tube(st, centers, radii, sides,
		func(i: int, k: int, n: Vector3) -> Color: return _bark_color(kind, i, k, n), rng.randf() * TAU)
	var end_c := WOOD if kind == "moss" or kind == "bark" else (CHAR_GREY if kind == "char" else DRIFT)
	for e in 2:
		var ring: Array[Vector3] = rings[0] if e == 0 else rings[rings.size() - 1]
		var c: Vector3 = centers[0] if e == 0 else centers[centers.size() - 1]
		var out := -dir if e == 0 else dir
		var r: float = radii[0] if e == 0 else radii[radii.size() - 1]
		if e == 0 and rootball and lod < 2:
			# Splayed roots, bleached.
			for j in 7:
				var a := TAU * j / 7.0 + rng.randf_range(-0.2, 0.2)
				var spread := (side_dir * cos(a) + Vector3.UP * sin(a)) * 0.9 + out * 0.5
				Kit.spike(st, c + out * 0.1, spread.normalized(), r * rng.randf_range(2.0, 3.4), r * 0.28, DRIFT_DARK, 4)
		# A jagged broken end: the cap pushed out unevenly into splinters.
		var tip := c + out * r * rng.randf_range(0.3, 0.9)
		for j in ring.size():
			var p0: Vector3 = ring[j]
			var p1: Vector3 = ring[(j + 1) % ring.size()]
			var mid := (p0 + p1) * 0.5 + out * r * rng.randf_range(0.0, 0.7)
			Kit.face(st, p0, mid, tip, end_c.darkened(0.1 * float(j % 2)), out)
			Kit.face(st, mid, p1, tip, end_c, out)
	if lod < 2:
		for s in (4 if lod == 0 else 2):
			var k := rng.randi_range(1, segs - 1)
			var a := rng.randf() * TAU
			var o := side_dir * cos(a) + Vector3.UP * absf(sin(a))
			Kit.spike(st, centers[k] + o * radii[k] * 0.8, (o + dir * 0.3).normalized(), r_start * rng.randf_range(0.8, 2.2),
				r_start * 0.14, end_c.lerp(BARK_DARK, 0.4), 4)
	return centers


## Shelf fungi on a log's sides: pale half-discs, darker below.
func _fungi(st: SurfaceTool, axis: Array[Vector3], r: float, count: int) -> void:
	var dir := (axis[axis.size() - 1] - axis[0]).normalized()
	var side_dir := dir.cross(Vector3.UP).normalized()
	for f in count:
		var t := rng.randf_range(0.15, 0.85)
		var k := int(t * (axis.size() - 1))
		var c := axis[k].lerp(axis[mini(k + 1, axis.size() - 1)], t * (axis.size() - 1) - k)
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		var out := side_dir * s
		for tier in rng.randi_range(1, 3):
			var base := c + out * r * 0.92 + Vector3.UP * (r * rng.randf_range(-0.3, 0.3) - tier * 0.12) + dir * rng.randf_range(-0.3, 0.3)
			var w := rng.randf_range(0.12, 0.24)
			var prev := base - dir * w
			for j in range(1, 6):
				var a := PI * j / 5.0
				var p := base - dir * w * cos(a) + out * w * 0.8 * sin(a)
				Kit.face(st, base, prev, p, FUNGUS if j % 2 == 0 else FUNGUS.darkened(0.08), Vector3.UP)
				Kit.face(st, base - Vector3.UP * 0.03, prev - Vector3.UP * 0.02, p - Vector3.UP * 0.02, FUNGUS_UNDER, Vector3.DOWN)
				prev = p


## Box colliders along a log from `a` to `b`, in pieces so a sloped log
## stays covered.
static func _log_boxes(boxes: Array, a: Vector3, b: Vector3, r: float) -> void:
	var length := a.distance_to(b)
	var pieces := maxi(1, ceili(length / 4.0))
	var d := b - a
	var yaw := atan2(-d.z, d.x)
	for k in pieces:
		var c := a.lerp(b, (k + 0.5) / pieces)
		boxes.append([c, Vector3(length / pieces, r * 1.7, r * 1.7), yaw])


## An upturned root plate: a fallen giant's trunk lying along +X and, at its
## foot, the torn-up disc of roots and soil standing on edge, stones caught
## in it, roots sticking out all round, and the dark pit it left.
func _root_plate(variant: int, lod: int, boxes: Array) -> ArrayMesh:
	rng.seed = 2311 + variant
	var st := Kit.begin()
	var disc_r := 2.2 if variant == 0 else 2.8
	var length := 13.0 if variant == 0 else 16.0
	var trunk_r := 0.6 if variant == 0 else 0.78
	var center := Vector3(0.2, disc_r * 0.75, 0.0)
	var tilt := deg_to_rad(rng.randf_range(10.0, 20.0)) # The plate leans back over the trunk.
	var normal := Vector3(-cos(tilt), sin(tilt), 0.0) # The soil face looks back over the pit.
	var u := Vector3(0, 0, 1)
	var v := normal.cross(u).normalized()
	var points: int = [18, 12, 8][lod]
	var front: Array[Vector3] = []
	var back: Array[Vector3] = []
	for j in points:
		var a := TAU * j / points
		var r := disc_r * rng.randf_range(0.78, 1.12) * (1.0 if j % 2 == 0 else 0.9)
		var p := center + (u * cos(a) + v * sin(a)) * r
		p.y = maxf(p.y, -0.3)
		front.append(p + normal * rng.randf_range(0.1, 0.4))
		back.append(p - normal * rng.randf_range(0.35, 0.6))
	var face_c := center + normal * 0.55
	for j in points:
		var k := (j + 1) % points
		var soil := SOIL if (j * 3) % 5 != 0 else SOIL_DARK
		Kit.face(st, face_c, front[j], front[k], soil, normal)
		Kit.face(st, center - normal * 0.7, back[j], back[k], MOSS if j % 3 != 0 else MOSS_DARK, -normal)
		var rim_out := ((front[j] + front[k]) * 0.5 - center).normalized()
		Kit.face(st, front[j], back[j], back[k], ROOT, rim_out)
		Kit.face(st, front[j], back[k], front[k], ROOT.darkened(0.15), rim_out)
	if lod < 2:
		# Roots radiating out of the rim and the soil face.
		for j in (22 if lod == 0 else 10):
			var a := rng.randf() * TAU
			var o := u * cos(a) + v * sin(a)
			var base := center + o * disc_r * rng.randf_range(0.5, 0.9) + normal * 0.2
			var dir := (o * rng.randf_range(0.6, 1.0) + normal * rng.randf_range(0.0, 0.8)).normalized()
			Kit.spike(st, base, dir, rng.randf_range(0.8, 2.2), rng.randf_range(0.04, 0.12), ROOT.lerp(SOIL_DARK, rng.randf() * 0.5), 4)
		# Stones caught in the soil.
		for s in (7 if lod == 0 else 3):
			var a := rng.randf() * TAU
			var p := center + (u * cos(a) + v * sin(a)) * disc_r * rng.randf_range(0.1, 0.7) + normal * 0.45
			kit.stone(st, p, Vector3.ONE * rng.randf_range(0.15, 0.32), rng.randf() * TAU, 0, 3,
				func(n: Vector3, _c: Vector3) -> Color: return STONE if n.y > 0.0 else STONE_DARK)
	# The pit: a dark, sunken patch in front of the soil face.
	var pit_c := Vector3(-disc_r * 0.7, 0.04, 0.0)
	var pit: Array[Vector3] = []
	for j in 10:
		var a := TAU * j / 10.0
		pit.append(pit_c + Vector3(cos(a) * disc_r * 0.85 * rng.randf_range(0.8, 1.1), 0.06, sin(a) * disc_r * 1.05))
	for j in 10:
		Kit.face(st, pit_c - Vector3.UP * 0.05, pit[j], pit[(j + 1) % 10], SOIL_DARK if j % 2 == 0 else SOIL, Vector3.UP)
	boxes.append([center + Vector3(0.15, 0.0, 0.0), Vector3(1.1, disc_r * 2.0, disc_r * 2.0), 0.0])
	# The trunk, from the plate out along +X, sinking as it goes.
	var start := center + Vector3(0.4, -disc_r * 0.35, 0.0)
	var end := Vector3(length, trunk_r * 0.5, rng.randf_range(-1.0, 1.0))
	var axis := _log_axis(st, "moss", start, end - start, start.distance_to(end), trunk_r, trunk_r * 0.6, lod, false)
	if lod < 2:
		_fungi(st, axis, trunk_r, 4 if lod == 0 else 1)
	if not boxes.is_empty() and lod == 0:
		_log_boxes(boxes, axis[0] + (axis[1] - axis[0]).normalized() * 0.8, axis[axis.size() - 1], trunk_r)
	return Kit.finish(st, wood_mat)


## Stumps: a tall broken one with long splinters, a low rotten hollow one
## smothered in moss and fungi, and a black charred one.
func _stump(spec: Array, lod: int) -> ArrayMesh:
	rng.seed = int(spec[1])
	var h: float = spec[2]
	var r: float = spec[3]
	var kind: String = spec[4]
	var st := Kit.begin()
	var sides: int = 10 if lod == 0 else 6
	var ys: Array[float] = [-0.3, 0.0, 0.3, h * 0.6, h]
	var outer: Array = []
	var centers: Array[Vector3] = []
	for y in ys:
		var pts: Array[Vector3] = []
		for i in sides:
			var a := TAU * i / sides
			var flare := 1.0 + 0.45 * exp(-maxf(y, 0.0) / 0.35) * (1.0 if i % 2 == 0 else 0.5)
			var rr := r * flare * (1.0 - 0.1 * y / h)
			pts.append(Vector3(cos(a) * rr, y, sin(a) * rr))
		outer.append(pts)
		centers.append(Vector3(0, y, 0))
	# A jagged top: each side ends at its own height.
	var top: Array[Vector3] = outer[outer.size() - 1]
	for i in sides:
		var jag := rng.randf_range(-0.35, 0.1) * h
		if kind == "broken" and i % 3 == 0:
			jag = rng.randf_range(0.2, 0.7)
		elif kind == "char":
			jag = -h * 0.35 * (0.5 + 0.5 * cos(TAU * i / sides))
		top[i].y += jag
	for k in range(1, outer.size()):
		Kit.tube_wall(st, outer[k - 1], centers[k - 1], outer[k], centers[k], k - 1,
			func(i: int, kk: int, n: Vector3) -> Color:
				match kind:
					"char":
						return CHAR if (i + kk) % 3 != 0 else CHAR_GREY
					"rotten":
						return MOSS if (i + kk) % 3 != 0 or kk < 2 else WOOD_ROT
				if kk < 1 and n.x + n.z > 0.0:
					return MOSS
				return BARK if i % 3 != 0 else BARK_DARK)
	# The top: open and dark inside when rotten, pale splintered wood otherwise.
	var inner_c := Vector3(0, h * (0.35 if kind == "rotten" else 0.85), 0)
	var top_c := WOOD_ROT.darkened(0.45) if kind == "rotten" else (CHAR_GREY if kind == "char" else WOOD)
	for i in sides:
		var j := (i + 1) % sides
		Kit.face(st, inner_c, top[i], top[j], top_c if i % 2 == 0 else top_c.darkened(0.12), Vector3.UP)
	if lod == 0:
		if kind == "rotten":
			for m in 6:
				var a := rng.randf() * TAU
				var p := Vector3(cos(a) * r * 1.0, rng.randf_range(0.1, h * 0.7), sin(a) * r * 1.0)
				var out := Vector3(cos(a), 0.0, sin(a))
				var w := rng.randf_range(0.1, 0.18)
				var side := Vector3(-out.z, 0.0, out.x)
				var prev := p - side * w
				for k in range(1, 5):
					var b := PI * k / 4.0
					var q := p - side * w * cos(b) + out * w * 0.8 * sin(b)
					Kit.face(st, p, prev, q, FUNGUS, Vector3.UP)
					prev = q
			kit.blob(st, Vector3(r * 0.8, 0.05, r * 0.4), Vector3(0.6, 0.25, 0.5), 0, MOSS_DARK, MOSS_LIGHT, Vector3.ZERO, 0.0, 0.3, 0.0)
		if kind == "broken":
			for s in 4:
				var a := rng.randf() * TAU
				var p := Vector3(cos(a) * r * 0.8, h * 0.9, sin(a) * r * 0.8)
				Kit.spike(st, p, Vector3(cos(a) * 0.2, 1.0, sin(a) * 0.2), rng.randf_range(0.4, 1.0), r * 0.18, WOOD.darkened(0.1), 3)
		# Roots running into the ground.
		for k in 4:
			var a := TAU * k / 4.0 + rng.randf_range(-0.3, 0.3)
			var d := Vector3(cos(a), 0.0, sin(a))
			var pts: Array[Vector3] = [d * r * 1.1 + Vector3.UP * 0.2, d * r * 1.9 + Vector3.UP * 0.02, d * r * 2.7 - Vector3.UP * 0.2]
			Kit.limb(st, pts, r * 0.3, r * 0.1, 4, (CHAR if kind == "char" else BARK.lerp(MOSS, 0.4)))
	return Kit.finish(st, wood_mat)


## A crisscross pile of logs: deadfall in the woods ("bark"), or a jam of
## bleached logs at the water's edge ("drift").
func _pile(spec: Array, lod: int, boxes: Array) -> ArrayMesh:
	rng.seed = int(spec[1])
	var kind: String = spec[2]
	var count: int = spec[3]
	var st := Kit.begin()
	for l in count:
		var a := rng.randf_range(-0.9, 0.9) + (PI * 0.5 if l % 2 == 1 else 0.0)
		var dir := Vector3(cos(a), 0.0, -sin(a))
		var length := rng.randf_range(5.5, 9.5)
		var r := rng.randf_range(0.18, 0.32) if kind == "bark" else rng.randf_range(0.22, 0.4)
		var height := r + float(l) * (0.3 if kind == "bark" else 0.35)
		var mid := Vector3(rng.randf_range(-1.2, 1.2), height, rng.randf_range(-1.2, 1.2))
		var rise := Vector3.UP * rng.randf_range(-0.4, 0.8) * (1.0 if l > 0 else 0.0)
		var start := mid - dir * length * 0.5 - rise * 0.5
		start.y = maxf(start.y, r * 0.6)
		var end := mid + dir * length * 0.5 + rise * 0.5
		var lk := kind if not (kind == "bark" and l == 0) else "moss"
		var axis := _log_axis(st, lk, start, end - start, start.distance_to(end), r, r * 0.75, lod,
			kind == "drift" and l % 3 == 0)
		if lod == 0:
			_log_boxes(boxes, axis[0], axis[axis.size() - 1], r)
	return Kit.finish(st, wood_mat)


# --- Stone --------------------------------------------------------------------------

func _stone() -> void:
	var specs := [
		["boulder_mossy_a", 2401, Vector3(2.4, 1.6, 2.0), "moss"],
		["boulder_mossy_b", 2402, Vector3(3.6, 2.2, 2.8), "moss"],
		["boulder_lichen_a", 2403, Vector3(2.2, 1.5, 1.8), "lichen"],
	]
	for s in specs:
		var size: Vector3 = s[2]
		var lods: Array = []
		for lod in 3:
			var st := Kit.begin()
			rng.seed = int(s[1])
			kit.stone(st, Vector3(0, size.y * 0.35, 0), size * 0.5, 0.0, [2, 1, 0][lod], 4,
				_stone_colors(String(s[3]), int(s[1])), 0.1)
			lods.append(Kit.finish(st, stone_mat))
		kit.save_lods(s[0], "RockLOD", lods,
			{"boxes": [[Vector3(0, size.y * 0.3, 0), Vector3(size.x * 0.85, size.y * 0.95, size.z * 0.85), 0.0]]})
	var layered := [
		["outcrop_strata_a", 2411, Vector3(10.0, 5.0, 6.0), 4],
		["outcrop_strata_b", 2412, Vector3(7.0, 3.5, 5.0), 3],
		["cliff_face_a", 2413, Vector3(18.0, 13.0, 7.0), 8],
	]
	for s in layered:
		var size: Vector3 = s[2]
		var lods: Array = [_strata(s, 0), _strata(s, 1), _strata(s, 2)]
		kit.save_lods(s[0], "RockLOD", lods,
			{"boxes": [[Vector3(0, size.y * 0.45, 0), Vector3(size.x * 0.8, size.y * 0.9, size.z * 0.75), 0.0]]})
	kit.save_lods("scree_patch_a", "RockLOD", [_scatter(2421, 7.0, 48, 0.12, 0.4, false), _scatter(2421, 7.0, 18, 0.2, 0.4, false)])
	kit.save_lods("cobbles_a", "RockLOD", [_scatter(2422, 5.0, 36, 0.1, 0.28, true), _scatter(2422, 5.0, 14, 0.14, 0.28, true)])


## Face colors for boulders: weathered grey with a crisp moss cap and dark
## wet foot ("moss"), or crusted with pale and rust lichen ("lichen").
func _stone_colors(kind: String, seed_value: int) -> Callable:
	var spots := RandomNumberGenerator.new()
	spots.seed = seed_value
	return func(n: Vector3, c: Vector3) -> Color:
		var base := STONE.lerp(STONE_DARK, 0.5 - 0.5 * n.y)
		var r := spots.randf()
		if c.y < 0.0:
			return STONE_DARK.darkened(0.25)
		if kind == "moss":
			if n.y > 0.55 or (n.y > 0.25 and r < 0.5):
				return MOSS if r < 0.6 else MOSS_LIGHT
			if r < 0.12:
				return LICHEN_PALE
		else:
			if r < 0.18:
				return LICHEN_PALE
			if r < 0.28:
				return LICHEN_RUST
		return base * (0.95 + 0.1 * r)


## Layered rock: stacked, offset, jagged slabs in bands of warm and cool
## grey, cracked vertically, with grassy tops. Sits on its base at y = 0
## and reaches down 1.5 m below it to bed into a slope.
func _strata(spec: Array, lod: int) -> ArrayMesh:
	rng.seed = int(spec[1])
	var size: Vector3 = spec[2]
	var layers: int = spec[3]
	if lod == 2:
		layers = maxi(2, layers / 3)
	var st := Kit.begin()
	var bands: Array[Color] = [Color("6f675c"), Color("5c5852"), Color("7a6c56"), Color("66625a"), Color("564f48")]
	var points: int = [12, 9, 6][lod]
	var dip := tan(deg_to_rad(rng.randf_range(-6.0, 6.0))) # The beds tilt.
	# Layer tops, thin and thick beds mixed.
	var tops: Array[float] = []
	var total := 0.0
	for k in layers:
		total += rng.randf_range(0.5, 1.5)
		tops.append(total)
	var y := -1.5
	var base_shape: Array[float] = []
	for j in points:
		base_shape.append(rng.randf_range(0.7, 1.15))
	for k in layers:
		var top := -1.5 + (size.y + 1.5) * tops[k] / total
		var shrink := 1.0 - 0.45 * float(k) / layers * rng.randf_range(0.6, 1.3)
		var off := Vector2(rng.randf_range(-0.12, 0.12) * size.x, rng.randf_range(-0.15, 0.05) * size.z)
		var poly: Array[Vector2] = []
		for j in points:
			var a := TAU * (j + rng.randf_range(-0.2, 0.2)) / points
			var rr := base_shape[j] * rng.randf_range(0.85, 1.1)
			poly.append(Vector2(cos(a) * size.x * 0.5 * shrink * rr, sin(a) * size.z * 0.5 * shrink * rr) + off)
		var band := bands[(k * 2 + int(spec[1])) % bands.size()]
		var lift := func(p: Vector2, h: float) -> Vector3: return Vector3(p.x, h + dip * p.x, p.y)
		for j in points:
			var p0 := poly[j]
			var p1 := poly[(j + 1) % points]
			var mid := (p0 + p1) * 0.5
			var out := Vector3(p0.y - p1.y, 0.0, p1.x - p0.x)
			if out.dot(Vector3(mid.x - off.x, 0.0, mid.y - off.y)) < 0.0:
				out = -out
			var c := band * (0.88 if j % 3 == 0 else 1.0)
			if (j + k) % 4 == 1 and lod < 2:
				c = band.darkened(0.4) # A crack.
			var a0: Vector3 = lift.call(p0, y)
			var a1: Vector3 = lift.call(p1, y)
			var b0: Vector3 = lift.call(p0, top)
			var b1: Vector3 = lift.call(p1, top)
			Kit.face(st, a0, b1, b0, c, out)
			Kit.face(st, a0, a1, b1, c.darkened(0.08), out)
		var bc: Vector3 = lift.call(off, y)
		for j in points:
			Kit.face(st, bc, lift.call(poly[j], y), lift.call(poly[(j + 1) % points], y), band.darkened(0.45), Vector3.DOWN)
		var tc: Vector3 = lift.call(off, top + 0.05)
		var green := k == layers - 1 or rng.randf() < 0.3
		for j in points:
			var c := MOSS.lerp(Color("5b6538"), rng.randf()) if green and rng.randf() < 0.8 else band.lightened(0.1)
			Kit.face(st, tc, lift.call(poly[j], top), lift.call(poly[(j + 1) % points], top), c, Vector3.UP)
		y = top - 0.05
	return Kit.finish(st, stone_mat)


## A flat spill of small stones: angular scree, or rounded river cobbles.
func _scatter(seed_value: int, spread: float, count: int, min_r: float, max_r: float, rounded: bool) -> ArrayMesh:
	rng.seed = seed_value
	var st := Kit.begin()
	for i in count:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * spread * 0.5
		var r := rng.randf_range(min_r, max_r) * (1.0 - 0.4 * d / spread)
		var c := Vector3(cos(a) * d, r * 0.15, sin(a) * d)
		var tone := rng.randf()
		var base := Color("8a8478").lerp(Color("5f5a52"), tone) if rounded else Color("7a746a").lerp(Color("55514b"), tone)
		kit.stone(st, c, Vector3(r, r * (0.45 if rounded else 0.6), r * 0.85), rng.randf() * TAU, 0,
			0 if rounded else 3, func(n: Vector3, _p: Vector3) -> Color: return base * (0.85 + 0.25 * maxf(n.y, 0.0)),
			0.05)
	return Kit.finish(st, stone_mat)


# --- The deer -----------------------------------------------------------------------

## A deer skeleton lying in the grass: skull with a broken antler, a curved
## spine, arched ribs (some fallen), pelvis and scattered leg bones.
func _skeleton() -> void:
	var meshes: Array = []
	for lod in 2:
		rng.seed = 2501
		var st := Kit.begin()
		var spine: Array[Vector3] = []
		for k in 9:
			var t := float(k) / 8.0
			spine.append(Vector3(-0.8 + t * 1.6, 0.12 + sin(t * PI) * 0.06, sin(t * 2.2) * 0.12))
		Kit.limb(st, spine, 0.045, 0.03, 4, BONE)
		if lod == 0:
			for k in range(1, 8):
				Kit.spike(st, spine[k], Vector3(0.1, 1.0, 0.0), 0.09, 0.02, BONE, 3)
		# Ribs: arches up from the spine and down into the grass; a few fallen flat.
		for k in range(2, 7):
			for side: float in [-1.0, 1.0]:
				var base := spine[k]
				var fallen := rng.randf() < 0.3
				var out := Vector3(rng.randf_range(-0.05, 0.05), 0.0, side)
				var pts: Array[Vector3] = [base, base + out * 0.12 + Vector3.UP * (0.14 if not fallen else 0.0),
					base + out * 0.3 + Vector3.UP * (0.08 if not fallen else -0.05), base + out * 0.42 + Vector3(0.05, -0.1, 0.0)]
				Kit.limb(st, pts, 0.018, 0.012, 3, BONE if rng.randf() < 0.7 else BONE_DIRTY)
		# Skull and antler.
		var skull := spine[8] + Vector3(0.22, -0.02, 0.05)
		kit.blob(st, skull, Vector3(0.12, 0.08, 0.08), 1 if lod == 0 else 0, BONE_DIRTY, BONE, skull + Vector3(0, -0.2, 0), skull.y - 0.1, skull.y + 0.1)
		Kit.spike(st, skull + Vector3(0.05, -0.01, 0.0), Vector3(1.0, -0.15, 0.1), 0.22, 0.06, BONE, 4)
		kit.blob(st, skull + Vector3(-0.02, 0.03, 0.05), Vector3(0.03, 0.025, 0.03), 0, Color("1a1612"), Color("1a1612"), skull, 0.0, 1.0)
		var ant := skull + Vector3(-0.04, 0.06, -0.04)
		Kit.limb(st, [ant, ant + Vector3(-0.08, 0.2, -0.06), ant + Vector3(-0.2, 0.34, -0.02)] as Array[Vector3], 0.02, 0.01, 3, BONE_DIRTY)
		if lod == 0:
			Kit.spike(st, ant + Vector3(-0.08, 0.2, -0.06), Vector3(0.3, 1.0, -0.2), 0.14, 0.01, BONE_DIRTY, 3)
		# Pelvis.
		kit.blob(st, spine[0] + Vector3(-0.06, 0.0, 0.0), Vector3(0.1, 0.06, 0.14), 0, BONE_DIRTY, BONE, spine[0], 0.0, 0.3)
		# Leg bones, scattered.
		for b in (6 if lod == 0 else 3):
			var a := rng.randf() * TAU
			var p := Vector3(rng.randf_range(-1.1, 1.1), 0.03, rng.randf_range(-0.7, 0.7))
			Kit.limb(st, [p, p + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.25, 0.4)] as Array[Vector3], 0.022, 0.018, 3,
				BONE if b % 2 == 0 else BONE_DIRTY)
		meshes.append(Kit.finish(st, wood_mat))
	kit.save_lods("deer_skeleton_a", "BoneLOD", meshes)
