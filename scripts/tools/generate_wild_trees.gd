extends SceneTree
## Builds the old, wild forest's trees in the painterly flat-color style:
## old-growth giants with buttressed roots, drooping skirts and lichen beards,
## more spruce, fir and lodgepole variants, broken-top, leaning and
## lightning-struck trees, grey snags, subalpine fir spires, larch,
## krummholz, young firs, scarred and claw-marked aspens and charred snags.
##
## A conifer is a trunk (flared into buttresses on old trees) with tiers of
## drooping branch fronds: open sheets drawn two-sided, their undersides
## darkened by the material's back_shade. Old man's beard hangs from the lower
## fronds and the dead lower limbs as thin pale strands. Four detail levels:
## fronds, simple fronds, jagged cone tiers, and a few stacked cones.
##
## Writes art/models/materials/painterly_wild_*.tres and
## art/models/painterly/<model>.tscn (see the lists below for the names).
##
## Run from the repo root (then an import, then generate_basin.gd):
##   godot --headless --path . -s scripts/tools/generate_wild_trees.gd

const Kit := preload("res://scripts/tools/painted_mesh_kit.gd")

const BARK := Color("4a3a30")
const BARK_OLD := Color("54433a")
const BARK_FURROW := Color("2a201b")
const SNAG_GREY := Color("8b877d")
const SNAG_DARK := Color("5b564e")
const WOOD_PALE := Color("b8a888")
const CHAR := Color("141110")
const CHAR_GREY := Color("3d3733")
const MOSS := Color("3f5c2a")
const LICHEN := Color("98a585")
const LICHEN_TIP := Color("b0b99c")
const ASPEN_BARK := Color("d6d2c2")
const ASPEN_SCAR := Color("1d1a17")
const ASPEN_LEAVES := Color("5b6838")
const ASPEN_LEAVES_TOP := Color("8a9049")

## Conifers. height and radii in meters (instances are scaled about 0.8 to
## 1.2). crown_base: fraction of the height where living branches start;
## shape: cone, spire, round or old; tiers and branches: whorls and fronds per
## whorl; droop: how far fronds hang; width: frond width for its length; gap:
## chance a frond is missing; lichen: how much beard hangs; dead: bare lower
## limbs; buttress: flare at the base; lean in degrees; spike: height fraction
## where the top dies back to a bare spike; broken: fraction where it snapped;
## scar: "lightning" for a spiral burn down the trunk.
const CONIFERS: Array[Dictionary] = [
	{"name": "conifer_giant_spruce_a", "seed": 1301, "height": 34.0, "trunk_r": 0.85, "crown_base": 0.2,
		"crown_r": 5.2, "shape": "old", "tiers": 17, "branches": 11, "droop": 1.0, "width": 0.3, "gap": 0.16,
		"color": Color("1f3529"), "lichen": 1.0, "dead": 16, "buttress": 1.0, "lean": 1.5},
	{"name": "conifer_giant_spruce_b", "seed": 1302, "height": 31.0, "trunk_r": 0.8, "crown_base": 0.16,
		"crown_r": 4.8, "shape": "old", "tiers": 16, "branches": 10, "droop": 1.15, "width": 0.3, "gap": 0.22,
		"color": Color("1c3127"), "lichen": 1.0, "dead": 14, "buttress": 0.9, "lean": 2.5, "spike": 0.86},
	{"name": "conifer_giant_fir_a", "seed": 1303, "height": 36.0, "trunk_r": 0.75, "crown_base": 0.28,
		"crown_r": 4.0, "shape": "old", "tiers": 18, "branches": 9, "droop": 0.8, "width": 0.32, "gap": 0.2,
		"color": Color("213a31"), "lichen": 0.8, "dead": 18, "buttress": 0.75, "lean": 1.0},
	{"name": "conifer_spruce_c", "seed": 1311, "height": 20.0, "trunk_r": 0.3, "crown_base": 0.06,
		"crown_r": 3.3, "shape": "cone", "tiers": 12, "branches": 9, "droop": 0.9, "width": 0.3, "gap": 0.08,
		"color": Color("24392d"), "lichen": 0.45, "dead": 5, "buttress": 0.2, "lean": 1.0},
	{"name": "conifer_spruce_d", "seed": 1312, "height": 23.0, "trunk_r": 0.36, "crown_base": 0.1,
		"crown_r": 3.6, "shape": "old", "tiers": 13, "branches": 9, "droop": 1.05, "width": 0.3, "gap": 0.14,
		"color": Color("21352a"), "lichen": 0.7, "dead": 8, "buttress": 0.35, "lean": 2.0},
	{"name": "conifer_fir_b", "seed": 1321, "height": 15.0, "trunk_r": 0.22, "crown_base": 0.05,
		"crown_r": 2.1, "shape": "spire", "tiers": 11, "branches": 8, "droop": 0.6, "width": 0.34, "gap": 0.06,
		"color": Color("253f35"), "lichen": 0.3, "dead": 3, "buttress": 0.1, "lean": 1.0},
	{"name": "conifer_fir_c", "seed": 1322, "height": 18.0, "trunk_r": 0.26, "crown_base": 0.12,
		"crown_r": 2.4, "shape": "cone", "tiers": 12, "branches": 8, "droop": 0.75, "width": 0.32, "gap": 0.12,
		"color": Color("213a30"), "lichen": 0.55, "dead": 6, "buttress": 0.15, "lean": 1.5},
	{"name": "conifer_lodgepole_b", "seed": 1331, "height": 20.0, "trunk_r": 0.22, "crown_base": 0.5,
		"crown_r": 2.6, "shape": "round", "tiers": 9, "branches": 9, "droop": 0.35, "width": 0.36, "gap": 0.15,
		"color": Color("324a31"), "lichen": 0.25, "dead": 9, "buttress": 0.0, "lean": 2.0},
	{"name": "conifer_lodgepole_c", "seed": 1332, "height": 17.0, "trunk_r": 0.2, "crown_base": 0.55,
		"crown_r": 2.3, "shape": "round", "tiers": 8, "branches": 8, "droop": 0.3, "width": 0.38, "gap": 0.2,
		"color": Color("2e452e"), "lichen": 0.15, "dead": 10, "buttress": 0.0, "lean": 3.5},
	{"name": "conifer_broken_a", "seed": 1341, "height": 24.0, "trunk_r": 0.45, "crown_base": 0.12,
		"crown_r": 3.4, "shape": "old", "tiers": 12, "branches": 9, "droop": 1.0, "width": 0.3, "gap": 0.2,
		"color": Color("20342a"), "lichen": 0.9, "dead": 10, "buttress": 0.5, "lean": 2.0, "broken": 0.62},
	{"name": "conifer_broken_b", "seed": 1342, "height": 19.0, "trunk_r": 0.32, "crown_base": 0.1,
		"crown_r": 2.6, "shape": "cone", "tiers": 10, "branches": 8, "droop": 0.8, "width": 0.3, "gap": 0.25,
		"color": Color("233a2f"), "lichen": 0.6, "dead": 6, "buttress": 0.2, "lean": 1.0, "broken": 0.55},
	{"name": "conifer_leaning_a", "seed": 1351, "height": 19.0, "trunk_r": 0.3, "crown_base": 0.18,
		"crown_r": 2.8, "shape": "cone", "tiers": 11, "branches": 8, "droop": 0.9, "width": 0.3, "gap": 0.15,
		"color": Color("23382c"), "lichen": 0.6, "dead": 6, "buttress": 0.25, "lean": 16.0},
	{"name": "conifer_lightning_a", "seed": 1361, "height": 33.0, "trunk_r": 0.85, "crown_base": 0.22,
		"crown_r": 4.6, "shape": "old", "tiers": 15, "branches": 10, "droop": 1.0, "width": 0.3, "gap": 0.35,
		"color": Color("1e3128"), "lichen": 1.0, "dead": 18, "buttress": 1.0, "lean": 1.5, "spike": 0.62,
		"scar": "lightning"},
	{"name": "conifer_subalpine_a", "seed": 1371, "height": 13.0, "trunk_r": 0.18, "crown_base": 0.02,
		"crown_r": 1.25, "shape": "spire", "tiers": 13, "branches": 8, "droop": 0.8, "width": 0.36, "gap": 0.05,
		"color": Color("1a2d26"), "lichen": 0.35, "dead": 2, "buttress": 0.1, "lean": 1.0, "skirt": 1.8},
	{"name": "conifer_subalpine_b", "seed": 1372, "height": 10.0, "trunk_r": 0.15, "crown_base": 0.02,
		"crown_r": 1.0, "shape": "spire", "tiers": 11, "branches": 7, "droop": 0.85, "width": 0.38, "gap": 0.08,
		"color": Color("1c3029"), "lichen": 0.25, "dead": 2, "buttress": 0.1, "lean": 2.0, "skirt": 1.5},
	{"name": "larch_a", "seed": 1381, "height": 18.0, "trunk_r": 0.24, "crown_base": 0.18,
		"crown_r": 2.5, "shape": "cone", "tiers": 17, "branches": 10, "droop": 0.3, "width": 0.22, "gap": 0.22,
		"color": Color("848d4c"), "lichen": 0.3, "dead": 8, "buttress": 0.1, "lean": 2.0, "airy": true},
	{"name": "larch_b", "seed": 1382, "height": 14.0, "trunk_r": 0.2, "crown_base": 0.15,
		"crown_r": 2.1, "shape": "cone", "tiers": 14, "branches": 9, "droop": 0.35, "width": 0.22, "gap": 0.25,
		"color": Color("8f9150"), "lichen": 0.2, "dead": 7, "buttress": 0.1, "lean": 3.0, "airy": true},
	{"name": "conifer_sapling_b", "seed": 1391, "height": 3.2, "trunk_r": 0.05, "crown_base": 0.03,
		"crown_r": 1.0, "shape": "cone", "tiers": 6, "branches": 7, "droop": 0.5, "width": 0.36, "gap": 0.05,
		"color": Color("2c4834"), "lichen": 0.0, "dead": 0, "buttress": 0.0, "lean": 3.0},
	{"name": "conifer_sapling_c", "seed": 1392, "height": 2.2, "trunk_r": 0.04, "crown_base": 0.02,
		"crown_r": 0.85, "shape": "cone", "tiers": 5, "branches": 6, "droop": 0.6, "width": 0.4, "gap": 0.05,
		"color": Color("2a4230"), "lichen": 0.0, "dead": 0, "buttress": 0.0, "lean": 4.0},
]

## Grey snags: dead, barkless standing trees. broken: fraction of the height
## where the top snapped (1 = whole); limbs: dead branches left on.
const SNAGS: Array[Dictionary] = [
	{"name": "snag_grey_a", "seed": 1401, "height": 24.0, "trunk_r": 0.42, "broken": 1.0, "limbs": 26, "lichen": 0.8,
		"color": SNAG_GREY, "lean": 1.5},
	{"name": "snag_grey_b", "seed": 1402, "height": 22.0, "trunk_r": 0.5, "broken": 0.58, "limbs": 14, "lichen": 0.6,
		"color": SNAG_GREY, "lean": 2.5},
	{"name": "snag_grey_c", "seed": 1403, "height": 18.0, "trunk_r": 0.3, "broken": 1.0, "limbs": 18, "lichen": 0.4,
		"color": Color("7d786e"), "lean": 9.0},
	{"name": "burned_snag_b", "seed": 1411, "height": 17.0, "trunk_r": 0.3, "broken": 0.82, "limbs": 7, "lichen": 0.0,
		"color": CHAR, "lean": 6.0, "charred": true},
	{"name": "burned_snag_c", "seed": 1412, "height": 15.0, "trunk_r": 0.34, "broken": 0.6, "limbs": 4, "lichen": 0.0,
		"color": CHAR, "lean": 2.0, "charred": true},
]

## Aspens: pale trunks with black scars. scars: how much black (lenticels,
## eyes, a blackened base); dead: bare, no leaves; claws: bear claw marks.
const ASPENS: Array[Dictionary] = [
	{"name": "aspen_c", "seed": 1501, "height": 13.0, "trunk_r": 0.15, "blobs": 7, "scars": 1.0},
	{"name": "aspen_d", "seed": 1502, "height": 16.0, "trunk_r": 0.18, "blobs": 9, "scars": 1.4},
	{"name": "aspen_dead_a", "seed": 1503, "height": 12.0, "trunk_r": 0.15, "blobs": 0, "scars": 1.6, "dead": true},
	{"name": "aspen_clawed", "seed": 1504, "height": 14.0, "trunk_r": 0.17, "blobs": 8, "scars": 1.0, "claws": 5},
]

## Krummholz: stunted, wind-flagged trees above the tree line.
const KRUMMHOLZ: Array[Dictionary] = [
	{"name": "krummholz_a", "seed": 1601, "height": 2.4, "spread": 2.2, "color": Color("1f3329")},
	{"name": "krummholz_b", "seed": 1602, "height": 1.5, "spread": 2.8, "color": Color("233a2e")},
]

var kit := Kit.new()
var rng: RandomNumberGenerator
var tree_mat: ShaderMaterial
var wood_mat: ShaderMaterial
var leaf_mat: ShaderMaterial


func _initialize() -> void:
	rng = kit.rng
	tree_mat = kit.material("painterly_wild_tree", true,
		{"wind_sway": 0.3, "sway_height": 30.0, "wind_speed": 0.55, "back_shade": 0.55})
	wood_mat = kit.material("painterly_wild_wood", true, {"back_shade": 0.6})
	leaf_mat = kit.material("painterly_wild_leaves", true,
		{"wind_sway": 0.3, "sway_height": 18.0, "wind_speed": 0.8, "back_shade": 0.7})
	for spec in CONIFERS:
		var plan := _plan_conifer(spec)
		var lods: Array = []
		for lod in 4:
			lods.append(_conifer_mesh(spec, plan, lod))
		kit.save_lods(spec["name"], "TreeLOD", lods)
	for spec in SNAGS:
		var plan := _plan_snag(spec)
		kit.save_lods(spec["name"], "SnagLOD", [_snag_mesh(spec, plan, 0), _snag_mesh(spec, plan, 1), _snag_mesh(spec, plan, 2)])
	for spec in ASPENS:
		var blobs := _aspen_blobs(spec)
		kit.save_lods(spec["name"], "TreeLOD", [_aspen_mesh(spec, blobs, 0), _aspen_mesh(spec, blobs, 1), _aspen_mesh(spec, blobs, 2)])
	for spec in KRUMMHOLZ:
		kit.save_lods(spec["name"], "TreeLOD", [_krummholz_mesh(spec, 0), _krummholz_mesh(spec, 1)])
	quit()


# --- Conifers -------------------------------------------------------------------------

## Where the trunk's center is at height `y`: a lean that bends most near the
## base (a pistol-butt curve on strongly leaning trees) and a slight crook.
func _trunk_center(plan: Dictionary, y: float) -> Vector3:
	var h: float = plan["height"]
	var lean: Vector2 = plan["lean"]
	var t := clampf(y / h, 0.0, 1.2)
	var bend := pow(t, 0.75) * h
	var crook: float = plan["crook"]
	return Vector3(lean.x * bend + sin(y * 0.37 + crook * 9.0) * crook, y, lean.y * bend + cos(y * 0.29 + crook * 5.0) * crook)


func _crown_radius(spec: Dictionary, u: float) -> float:
	var r: float = spec["crown_r"]
	match spec["shape"]:
		"round":
			return r * sqrt(sin(clampf(u, 0.0, 1.0) * PI * 0.5)) * (0.75 + 0.25 * u)
		"spire":
			return r * pow(u, 1.05)
		"old":
			return r * pow(u, 0.75) * (1.0 - 0.18 * pow(u, 4.0))
	return r * pow(u, 0.9)


## Everything random about a conifer, decided once so every detail level
## draws the same tree.
func _plan_conifer(spec: Dictionary) -> Dictionary:
	rng.seed = spec["seed"]
	var h: float = spec["height"]
	var lean_dir := rng.randf() * TAU
	var lean := tan(deg_to_rad(float(spec["lean"])))
	var plan := {
		"height": h,
		"lean": Vector2(cos(lean_dir), sin(lean_dir)) * lean,
		"crook": rng.randf_range(0.0, 0.12) * h / 20.0,
		"wind": rng.randf() * TAU,
		"lobe_turn": rng.randf() * TAU,
	}
	var top := h
	if spec.has("broken"):
		top = h * float(spec["broken"])
	var crown_top := h * float(spec.get("spike", 1.0)) if not spec.has("broken") else top
	plan["top"] = top
	plan["crown_top"] = crown_top
	var y0 := h * float(spec["crown_base"])
	var span := h - y0
	var tiers: Array = []
	var count: int = spec["tiers"]
	for k in count:
		var y := y0 + span * (float(k) + rng.randf_range(-0.25, 0.25)) / count
		if y > crown_top - 0.4:
			continue
		if spec["shape"] == "old" and k > 1 and k < count - 3 and rng.randf() < 0.12:
			continue # A gap where a whorl died: old crowns are ragged.
		var u := 1.0 - (y - y0) / span
		var radius := _crown_radius(spec, u) * rng.randf_range(0.82, 1.12)
		if spec.has("skirt") and k < 2:
			radius *= float(spec["skirt"])
		if spec.has("broken") and y > top - span * 0.12:
			radius *= 0.7
		var fronds: Array = []
		var n: int = spec["branches"]
		var turn := rng.randf() * TAU
		for b in n:
			var a := turn + TAU * float(b) / n + rng.randf_range(-0.2, 0.2)
			var windward := cos(a - float(plan["wind"]))
			var gap: float = spec["gap"]
			if rng.randf() < gap * (1.0 + maxf(windward, 0.0) * 1.5):
				continue
			var droop: float = spec["droop"] * lerpf(1.35, 0.45, 1.0 - u) * rng.randf_range(0.75, 1.2)
			fronds.append({"angle": a, "length": radius * rng.randf_range(0.78, 1.08), "droop": droop,
				"width": float(spec["width"]) * rng.randf_range(0.85, 1.15), "shade": rng.randf_range(0.9, 1.08)})
		tiers.append({"y": y, "u": u, "radius": radius, "fronds": fronds, "turn": turn, "spacing": span / count})
	plan["tiers"] = tiers
	plan["y0"] = y0
	# Dead lower limbs: bare, drooping, often bearded.
	var dead: Array = []
	for i in int(spec["dead"]):
		var y := rng.randf_range(2.0, maxf(y0 + span * 0.35, 3.0))
		var a := rng.randf() * TAU
		dead.append({"y": y, "angle": a, "length": rng.randf_range(0.8, 2.6) * float(spec["trunk_r"]) * 3.0,
			"tilt": rng.randf_range(-0.55, 0.15), "twig": rng.randf() < 0.6})
	plan["dead"] = dead
	return plan


func _trunk_radius(spec: Dictionary, plan: Dictionary, y: float) -> float:
	var r0: float = spec["trunk_r"]
	var h: float = plan["height"]
	return lerpf(r0, r0 * 0.12, clampf(y / h, 0.0, 1.0))


func _conifer_mesh(spec: Dictionary, plan: Dictionary, lod: int) -> ArrayMesh:
	rng.seed = int(spec["seed"]) * 10 + lod
	var st := Kit.begin()
	_conifer_trunk(st, spec, plan, lod)
	if lod < 2:
		_conifer_dead_limbs(st, spec, plan, lod)
	var tiers: Array = plan["tiers"]
	var h: float = plan["height"]
	var y0: float = plan["y0"]
	var crown_top: float = plan["crown_top"]
	var center := _trunk_center(plan, y0 + (crown_top - y0) * 0.4)
	var base: Color = spec["color"]
	var anchors: Array = []
	if lod == 3:
		_far_crown(st, spec, plan, center)
	else:
		for k in tiers.size():
			var tier: Dictionary = tiers[k]
			if lod == 2 and k % 2 == 1 and k != tiers.size() - 1:
				continue
			var y: float = tier["y"]
			var c := _trunk_center(plan, y)
			var height_shade := lerpf(0.72, 1.12, 1.0 - float(tier["u"]))
			if lod == 2:
				_cone_tier(st, c, tier, base * height_shade, center, crown_top, k == tiers.size() - 1)
				continue
			if not spec.get("airy", false):
				_skirt(st, c, tier, Kit.shade(base, height_shade * 0.82), center, lod, float(spec["droop"]))
			for f: Dictionary in tier["fronds"]:
				_frond(st, c, _trunk_radius(spec, plan, y), f, base * height_shade * float(f["shade"]), center, lod,
					anchors, float(tier["u"]))
		# The leader: a thin spike of foliage at the very top.
		if not spec.has("broken") and not spec.has("spike"):
			var tip := _trunk_center(plan, h)
			var below := _trunk_center(plan, h - 1.6)
			Kit.spike(st, below, tip - below, below.distance_to(tip) + 0.3, 0.22 * float(spec["crown_r"]) / 3.0,
				base * 1.1, 4)
	if lod < 2:
		_lichen(st, spec, plan, anchors, lod)
	return Kit.finish(st, tree_mat)


## Trunk rings: flared into buttress lobes at the base on old trees, bark in
## crisp vertical stripes, moss low on one side, and the top dying back to
## grey (spike), splintered (broken) or burned in a spiral (lightning).
func _conifer_trunk(st: SurfaceTool, spec: Dictionary, plan: Dictionary, lod: int) -> void:
	var h: float = plan["height"]
	var top: float = plan["top"]
	var crown_top: float = plan["crown_top"]
	var buttress: float = spec["buttress"]
	var sides: int = [11 if buttress > 0.5 else 8, 7, 5, 4][lod]
	var ys: Array[float] = [-0.8, 0.0]
	if lod < 2 and buttress > 0.0:
		ys.append_array([0.45, 1.1, 2.2])
	var step: float = [1.8, 3.0, 6.0, 12.0][lod]
	var y := ys[-1] + step
	while y < top - 0.5:
		ys.append(y)
		y += step
	ys.append(top)
	var lobes := 5 if buttress > 0.6 else 4
	var lobe_turn: float = plan["lobe_turn"]
	var rings: Array = []
	var centers: Array[Vector3] = []
	for k in ys.size():
		var yy := ys[k]
		var c := _trunk_center(plan, yy)
		var r := _trunk_radius(spec, plan, maxf(yy, 0.0))
		var pts: Array[Vector3] = []
		for i in sides:
			var a := TAU * i / sides
			var flare := 1.0
			if buttress > 0.0:
				var lobe := pow(maxf(cos(lobes * (a - lobe_turn)), 0.0), 3.0)
				flare = 1.0 + buttress * exp(-maxf(yy, 0.0) / 1.3) * (0.55 + 1.1 * lobe)
			var p := c + Vector3(cos(a), 0.0, sin(a)) * r * flare
			if k == ys.size() - 1 and spec.has("broken"):
				p.y += rng.randf_range(-0.5, 0.6) * r * 2.0 # Splintered break.
			pts.append(p)
		rings.append(pts)
		centers.append(c)
	var scar_turn := rng.randf() * TAU
	var color_at := func(i: int, k: int, n: Vector3) -> Color:
		var yy := (ys[k] + ys[k + 1]) * 0.5
		var c: Color = BARK_OLD if buttress > 0.5 else BARK
		if i % 3 == 0:
			c = c.lerp(BARK_FURROW, 0.55)
		elif i % 3 == 1:
			c = c * 1.06
		if yy > crown_top:
			c = SNAG_GREY.darkened(0.1 if i % 2 == 0 else 0.0)
		if yy < 1.6 and n.x * 0.6 + n.z * 0.8 > 0.2:
			c = c.lerp(MOSS, 0.75)
		elif yy < 0.4:
			c = c.darkened(0.25)
		if spec.get("scar", "") == "lightning":
			var a := atan2(n.z, n.x)
			var band := absf(wrapf(a - (scar_turn + yy * 0.12), -PI, PI))
			if band < 0.45:
				c = WOOD_PALE.darkened(0.15)
			elif band < 0.85:
				c = CHAR
		return c
	for k in range(1, rings.size()):
		Kit.tube_wall(st, rings[k - 1], centers[k - 1], rings[k], centers[k], k - 1, color_at)
	var last: Array[Vector3] = rings[-1]
	if spec.has("broken"):
		Kit.cap(st, last, centers[-1] + Vector3.UP * 0.1, Vector3.UP, WOOD_PALE)
		if lod < 2:
			for s in 4:
				var p := last[rng.randi() % last.size()]
				Kit.spike(st, p, (Vector3.UP * 3.0 + (p - centers[-1])).normalized(), rng.randf_range(0.5, 1.6),
					0.06 * float(spec["trunk_r"]) / 0.3, WOOD_PALE.darkened(0.1), 3)
	else:
		Kit.spike(st, centers[-1], Vector3.UP, 0.6, _trunk_radius(spec, plan, top) * 1.2, SNAG_GREY, 4)
	# Spike tops keep a few bare stubs.
	if spec.has("spike") and lod < 3:
		for s in 7:
			var sy := rng.randf_range(crown_top, top - 1.0)
			var a := rng.randf() * TAU
			Kit.spike(st, _trunk_center(plan, sy), Vector3(cos(a), rng.randf_range(-0.3, 0.4), sin(a)),
				rng.randf_range(0.8, 2.2), 0.06, SNAG_GREY.darkened(0.15), 3)
	# Surface roots running out from the buttresses.
	if buttress > 0.4 and lod < 2:
		for l in lobes:
			var a := lobe_turn + TAU * l / lobes + rng.randf_range(-0.2, 0.2)
			var d := Vector3(cos(a), 0.0, sin(a))
			var r0: float = spec["trunk_r"]
			var pts: Array[Vector3] = [d * r0 * 1.5 + Vector3.UP * 0.35, d * r0 * 2.6 + Vector3.UP * 0.12,
				d * r0 * 3.8 + d.cross(Vector3.UP) * rng.randf_range(-0.4, 0.4) - Vector3.UP * 0.05,
				d * r0 * 5.0 - Vector3.UP * 0.35]
			Kit.limb(st, pts, r0 * 0.38, r0 * 0.08, 5 if lod == 0 else 4, BARK_OLD.lerp(MOSS, 0.35))


## Bare dead limbs low on the trunk, drooping, some forked.
func _conifer_dead_limbs(st: SurfaceTool, spec: Dictionary, plan: Dictionary, lod: int) -> void:
	for d: Dictionary in plan["dead"]:
		var y: float = d["y"]
		var a: float = d["angle"]
		var dir := Vector3(cos(a), float(d["tilt"]), sin(a)).normalized()
		var base := _trunk_center(plan, y) + Vector3(cos(a), 0.0, sin(a)) * _trunk_radius(spec, plan, y) * 0.8
		var length: float = d["length"]
		var color := SNAG_DARK.lerp(SNAG_GREY, 0.3)
		Kit.spike(st, base, dir, length, 0.025 + float(spec["trunk_r"]) * 0.05, color, 4 if lod == 0 else 3)
		if d["twig"] and lod == 0:
			var mid := base + dir * length * 0.5
			Kit.spike(st, mid, (dir + Vector3(dir.z, 0.3, -dir.x)).normalized(), length * 0.45, 0.02, color, 3)


## The dense inner mass of a tier: a dark, drooping jagged cone inside the
## fronds, so the crown reads solid and the trunk doesn't show through.
func _skirt(st: SurfaceTool, c: Vector3, tier: Dictionary, color: Color, crown: Vector3, lod: int, droop: float) -> void:
	var radius: float = tier["radius"]
	var points := 12 if lod == 0 else 8
	var apex := c + Vector3.UP * maxf(radius * 0.6, float(tier["spacing"]) * 1.5)
	var turn: float = tier["turn"] + 0.3
	var rim: Array[Vector3] = []
	for j in points:
		var a := turn + TAU * j / points
		var r := radius * (0.8 if j % 2 == 0 else 0.62) * rng.randf_range(0.9, 1.08)
		rim.append(c + Vector3(cos(a) * r, -r * (0.18 + 0.22 * droop) * (1.0 if j % 2 == 0 else 0.6), sin(a) * r))
	for j in points:
		_leaf_tri(st, apex, rim[j], rim[(j + 1) % points], crown, Kit.shade(color, 1.1), color, color)


## A drooping branch frond: an arched sheet from the trunk out to a hanging,
## three-pointed tip. Level 1 uses a simple four-point sheet.
func _frond(st: SurfaceTool, c: Vector3, trunk_r: float, f: Dictionary, color: Color, crown: Vector3, lod: int,
		anchors: Array, u: float) -> void:
	var a: float = f["angle"]
	var dir := Vector3(cos(a), 0.0, sin(a))
	var perp := Vector3(-sin(a), 0.0, cos(a))
	var length: float = f["length"]
	var droop: float = f["droop"]
	var w: float = f["width"] * length
	var b := c + dir * trunk_r * 0.6
	var m := c + dir * length * 0.5 + Vector3.UP * length * (0.07 - droop * 0.16)
	var t := c + dir * length - Vector3.UP * droop * length * 0.55
	var dark := Kit.shade(color, 0.78)
	var light := Kit.shade(color, 1.13)
	if lod == 1:
		var ml := m - perp * w * 1.1
		var mr := m + perp * w * 1.1
		_leaf_tri(st, b, ml, t, crown, dark, color, light)
		_leaf_tri(st, b, t, mr, crown, dark, light, color)
	else:
		var ml := m - perp * w
		var mr := m + perp * w
		var tl := c + dir.rotated(Vector3.UP, 0.3) * length * 0.84 - Vector3.UP * droop * length * 0.44
		var tr := c + dir.rotated(Vector3.UP, -0.3) * length * 0.84 - Vector3.UP * droop * length * 0.44
		_leaf_tri(st, b, ml, m, crown, dark, color, color)
		_leaf_tri(st, b, m, mr, crown, dark, color, color)
		_leaf_tri(st, ml, tl, m, crown, color, light, color)
		_leaf_tri(st, m, tl, t, crown, color, light, light)
		_leaf_tri(st, m, t, tr, crown, color, light, light)
		_leaf_tri(st, m, tr, mr, crown, color, light, color)
	# Beards hang mostly in the lower, shadier half of the crown.
	if u > 0.3:
		anchors.append(m.lerp(t, 0.35) - Vector3.UP * 0.1)
		if u > 0.55:
			anchors.append(m.lerp(b, 0.4) - Vector3.UP * 0.1)
			anchors.append(t.lerp(m, 0.15) - Vector3.UP * 0.05)


func _leaf_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, crown: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	Kit.vtx(st, a, _crown_normal(a, crown), ca)
	Kit.vtx(st, b, _crown_normal(b, crown), cb)
	Kit.vtx(st, c, _crown_normal(c, crown), cc)


## Normals point out from the middle of the crown, so light falls across the
## whole tree in a few broad bands instead of frond by frond.
static func _crown_normal(p: Vector3, center: Vector3) -> Vector3:
	var out := (p - center) * Vector3(1.0, 0.5, 1.0)
	return (out.normalized() + Vector3.UP * 0.35).normalized()


## Detail level 2: a tier as one jagged cone skirt, its tips where the fronds are.
func _cone_tier(st: SurfaceTool, c: Vector3, tier: Dictionary, color: Color, crown: Vector3, crown_top: float,
		last: bool) -> void:
	var fronds: Array = tier["fronds"]
	var radius: float = tier["radius"]
	var apex := c + Vector3.UP * radius * (1.1 if not last else 2.0)
	if last:
		apex.y = maxf(apex.y, crown_top)
	var points := 8
	var rim: Array[Vector3] = []
	var turn: float = tier["turn"]
	for j in points:
		var a := turn + TAU * j / points
		var r := radius * (1.0 if j % 2 == 0 else 0.72)
		var droop := 0.45 if j % 2 == 0 else 0.15
		if fronds.size() < 4 and j % 3 == 0:
			r *= 0.6
		rim.append(c + Vector3(cos(a) * r, -droop * r, sin(a) * r))
	for j in points:
		_leaf_tri(st, apex, rim[j], rim[(j + 1) % points], crown, Kit.shade(color, 1.08), color, color)


## Detail level 3, seen from far away: the crown as three stacked cones.
func _far_crown(st: SurfaceTool, spec: Dictionary, plan: Dictionary, crown: Vector3) -> void:
	var y0: float = plan["y0"]
	var crown_top: float = plan["crown_top"]
	var base: Color = spec["color"]
	var span := crown_top - y0
	for k in 3:
		var yb := y0 + span * k * 0.3
		var yt := minf(yb + span * 0.45, crown_top) if k < 2 else crown_top
		var u := 1.0 - (yb - y0) / span
		var r := _crown_radius(spec, u) * 1.05
		var c := _trunk_center(plan, yb)
		var apex := _trunk_center(plan, yt)
		var rim: Array[Vector3] = []
		for j in 6:
			var a := TAU * j / 6.0 + k * 0.5
			rim.append(c + Vector3(cos(a) * r, -r * 0.3, sin(a) * r))
		var col := Kit.shade(base, lerpf(0.8, 1.05, float(k) / 2.0))
		for j in 6:
			_leaf_tri(st, apex, rim[j], rim[(j + 1) % 6], crown, Kit.shade(col, 1.08), col, col)


## Old man's beard: clumps of thin pale strands hanging from the anchors.
func _lichen(st: SurfaceTool, spec: Dictionary, plan: Dictionary, anchors: Array, lod: int) -> void:
	var amount: float = spec["lichen"]
	if amount <= 0.0:
		return
	var all := anchors.duplicate()
	# Dead limbs carry the heaviest beards.
	for d: Dictionary in plan["dead"]:
		var y: float = d["y"]
		var a: float = d["angle"]
		var dir := Vector3(cos(a), float(d["tilt"]), sin(a)).normalized()
		var base := _trunk_center(plan, y)
		for t in [0.35, 0.7]:
			all.append(base + dir * float(d["length"]) * t)
	var keep := amount * (1.0 if lod == 0 else 0.4)
	for p: Vector3 in all:
		if rng.randf() > keep:
			continue
		var strands := rng.randi_range(1, 3) if lod == 0 else 1
		for s in strands:
			var top := p + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.2, 0.2))
			_tassel(st, top, rng.randf_range(0.7, 2.0) * (1.2 if lod == 1 else 1.0), lod)


## A beard of old man's beard lichen: a narrow top fraying out into tips of
## different lengths, pale sage, catching what light there is.
func _tassel(st: SurfaceTool, top: Vector3, length: float, lod: int) -> void:
	# Front faces look away from the trunk (the material shades back faces).
	var out := Vector3(top.x, 0.0, top.z).normalized().rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
	if out == Vector3.ZERO:
		out = Vector3.RIGHT
	var side := Vector3(out.z, 0.0, -out.x)
	var n := (out * 0.8 + Vector3.UP * 0.4).normalized()
	var c := LICHEN * rng.randf_range(0.85, 1.05)
	var width := rng.randf_range(0.18, 0.32) * (1.3 if lod == 1 else 1.0)
	var sway := Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
	var tips := 4 if lod == 0 else 2
	var prev := top - side * width * 0.25
	for i in tips:
		var t := float(i) / (tips - 1) - 0.5
		var tip := top + side * width * t - Vector3.UP * length * rng.randf_range(0.45, 1.0) + sway
		var next := top + side * width * 0.25 * (float(i + 1) / tips * 2.0 - 1.0)
		Kit.vtx(st, prev, n, c)
		Kit.vtx(st, next, n, c)
		Kit.vtx(st, tip, n, LICHEN_TIP)
		prev = next


# --- Snags --------------------------------------------------------------------------

func _plan_snag(spec: Dictionary) -> Dictionary:
	rng.seed = spec["seed"]
	var h: float = spec["height"]
	var lean_dir := rng.randf() * TAU
	var plan := {
		"height": h,
		"top": h * float(spec["broken"]),
		"lean": Vector2(cos(lean_dir), sin(lean_dir)) * tan(deg_to_rad(float(spec["lean"]))),
		"crook": rng.randf_range(0.02, 0.15) * h / 20.0,
	}
	var limbs: Array = []
	var top: float = plan["top"]
	for i in int(spec["limbs"]):
		var y := rng.randf_range(2.5, top - 0.5)
		var a := rng.randf() * TAU
		var t := y / top
		limbs.append({"y": y, "angle": a, "length": rng.randf_range(0.6, 3.2) * (1.0 - t * 0.6) * float(spec["trunk_r"]) / 0.4,
			"tilt": rng.randf_range(-0.6, 0.35), "twig": rng.randf() < 0.5})
	plan["limbs"] = limbs
	return plan


## A dead standing tree: no bark (silver grey, cracked into darker stripes)
## or charred black, with bare limbs and a splintered or pointed top.
func _snag_mesh(spec: Dictionary, plan: Dictionary, lod: int) -> ArrayMesh:
	rng.seed = int(spec["seed"]) * 10 + lod
	var st := Kit.begin()
	var h: float = plan["height"]
	var top: float = plan["top"]
	var r0: float = spec["trunk_r"]
	var charred: bool = spec.get("charred", false)
	var base_c: Color = spec["color"]
	var sides: int = [8, 6, 4][lod]
	var ys: Array[float] = [-0.6, 0.0, 0.8]
	var step: float = [2.0, 3.5, 7.0][lod]
	var y := 0.8 + step
	while y < top - 0.4:
		ys.append(y)
		y += step
	ys.append(top)
	var rings: Array = []
	var centers: Array[Vector3] = []
	for k in ys.size():
		var c := _trunk_center(plan, ys[k])
		var r := lerpf(r0, r0 * 0.1, clampf(ys[k] / h, 0.0, 1.0)) * (1.0 + 0.5 * exp(-maxf(ys[k], 0.0) / 0.8))
		var pts: Array[Vector3] = []
		for i in sides:
			var a := TAU * i / sides
			var p := c + Vector3(cos(a), 0.0, sin(a)) * r
			if k == ys.size() - 1 and float(spec["broken"]) < 1.0:
				p.y += rng.randf_range(-0.6, 0.8) * r * 2.5
			pts.append(p)
		rings.append(pts)
		centers.append(c)
	var color_at := func(i: int, k: int, n: Vector3) -> Color:
		var c := base_c
		if charred:
			c = CHAR if (i + k) % 2 == 0 else CHAR.lerp(CHAR_GREY, 0.45)
			if n.y > 0.3 or (k % 4 == 1 and i % 3 == 0):
				c = CHAR_GREY
			return c
		if i % 3 == 0:
			c = c.lerp(SNAG_DARK, 0.6)
		elif (i + k) % 4 == 1:
			c = c * 1.08
		if ys[k] < 0.8:
			c = c.lerp(SNAG_DARK.darkened(0.3), 0.6)
		return c
	for k in range(1, rings.size()):
		Kit.tube_wall(st, rings[k - 1], centers[k - 1], rings[k], centers[k], k - 1, color_at)
	var last: Array[Vector3] = rings[-1]
	if float(spec["broken"]) < 1.0:
		Kit.cap(st, last, centers[-1], Vector3.UP, WOOD_PALE.darkened(0.25) if not charred else CHAR_GREY)
		for s in (3 if lod < 2 else 0):
			var p := last[rng.randi() % last.size()]
			Kit.spike(st, p, (Vector3.UP * 3.0 + (p - centers[-1])).normalized(), rng.randf_range(0.4, 1.4),
				r0 * 0.15, (WOOD_PALE.darkened(0.3) if not charred else CHAR), 3)
	else:
		Kit.spike(st, centers[-1], Vector3.UP, 1.2, r0 * 0.12, base_c, 4)
	var anchors: Array = []
	for l: Dictionary in plan["limbs"]:
		if lod == 2 and float(l["length"]) < 1.6:
			continue
		var ly: float = l["y"]
		var a: float = l["angle"]
		var dir := Vector3(cos(a), float(l["tilt"]), sin(a)).normalized()
		var base := _trunk_center(plan, ly)
		var length: float = l["length"]
		var lc := base_c.lerp(SNAG_DARK, 0.25) if not charred else CHAR
		Kit.spike(st, base, dir, length, 0.03 + r0 * 0.07 * (1.0 - ly / h), lc, 4 if lod == 0 else 3)
		if l["twig"] and lod == 0:
			Kit.spike(st, base + dir * length * 0.45, (dir + Vector3(-dir.z, 0.4, dir.x)).normalized(), length * 0.4, 0.02, lc, 3)
		anchors.append(base + dir * length * 0.5)
		anchors.append(base + dir * length * 0.8)
	if lod < 2 and float(spec["lichen"]) > 0.0:
		var keep: float = spec["lichen"] * (1.0 if lod == 0 else 0.4)
		for p: Vector3 in anchors:
			if rng.randf() > keep:
				continue
			for s in (rng.randi_range(1, 2) if lod == 0 else 1):
				_tassel(st, p + Vector3(rng.randf_range(-0.1, 0.1), 0.0, rng.randf_range(-0.1, 0.1)),
					rng.randf_range(0.6, 1.6), lod)
	return Kit.finish(st, wood_mat)


# --- Aspens ---------------------------------------------------------------------------

func _aspen_blobs(spec: Dictionary) -> Array:
	rng.seed = spec["seed"]
	var h: float = spec["height"]
	var count: int = spec["blobs"] * 2
	var blobs := []
	for b in count:
		var t := float(b) / maxf(count - 1, 1)
		var a := rng.randf() * TAU
		var spread := lerpf(1.7, 0.5, t) * rng.randf_range(0.35, 1.0)
		# From small clumps low on the trunk up to the crown, so it doesn't float.
		var c := Vector3(cos(a) * spread, lerpf(h * 0.4, h * 0.95, t) + rng.randf_range(-0.5, 0.5), sin(a) * spread)
		blobs.append([c, lerpf(0.8, 1.15, sin(t * PI)) * rng.randf_range(0.8, 1.2), rng.randf_range(0.85, 1.1)])
	return blobs


## A scarred aspen: pale bark blackened at the base, black lenticel dashes
## and branch-scar "eyes", optionally bear claw marks, and a crown of muted
## leaf masses (or bare grey limbs when dead).
func _aspen_mesh(spec: Dictionary, blobs: Array, lod: int) -> ArrayMesh:
	rng.seed = int(spec["seed"]) * 10
	var h: float = spec["height"]
	var r0: float = spec["trunk_r"]
	var dead: bool = spec.get("dead", false)
	var trunk_len := h * (0.9 if not dead else 0.8)
	var scars: float = spec["scars"]
	var mesh := ArrayMesh.new()
	var st := Kit.begin()
	var sides: int = [7, 5, 4][lod]
	var ys: Array[float] = [-0.4, 0.0, 0.6, 1.3]
	var y := 3.0
	while y < trunk_len:
		ys.append(y)
		y += [2.0, 3.5, 6.0][lod]
	ys.append(trunk_len)
	var centers: Array[Vector3] = []
	var radii: Array[float] = []
	var bend := Vector2(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04))
	for yy in ys:
		centers.append(Vector3(bend.x * yy, yy, bend.y * yy))
		radii.append(lerpf(r0, r0 * 0.3, clampf(yy / trunk_len, 0.0, 1.0)) * (1.0 + 0.25 * exp(-maxf(yy, 0.0) / 0.6)))
	var black_base := 0.9 + scars * 0.5
	var bark := ASPEN_BARK if not dead else ASPEN_BARK.lerp(SNAG_GREY, 0.35)
	Kit.tube(st, centers, radii, sides, func(i: int, k: int, _n: Vector3) -> Color:
		var yy := (ys[k] + ys[k + 1]) * 0.5
		if yy < black_base * (0.7 + 0.3 * float(i % 3) / 2.0):
			return ASPEN_SCAR.lerp(Color("3a3530"), 0.3)
		return bark * (0.97 if i % 2 == 0 else 1.02))
	if lod < 2:
		# Lenticel dashes and branch-scar eyes: dark slivers just off the bark.
		var marks := int(16 * scars) if lod == 0 else int(6 * scars)
		for i in marks:
			var my := rng.randf_range(black_base, h * 0.72)
			var a := rng.randf() * TAU
			var r := lerpf(r0, r0 * 0.3, my / trunk_len) + 0.008
			var out := Vector3(cos(a), 0.0, sin(a))
			var along := Vector3(-sin(a), 0.0, cos(a))
			var c := Vector3(bend.x * my, my, bend.y * my) + out * r
			var eye := rng.randf() < 0.4
			var w := r * (rng.randf_range(0.5, 1.0) if eye else rng.randf_range(0.6, 1.3))
			var hh := w * (0.45 if eye else 0.09)
			Kit.tri(st, c - along * w, c + Vector3.UP * hh, c + along * w, out, ASPEN_SCAR)
			Kit.tri(st, c - along * w, c + along * w, c - Vector3.UP * hh * (1.6 if eye else 1.0), out, ASPEN_SCAR)
		# Bear claw marks: sets of parallel dark gouges climbing the trunk.
		for set in int(spec.get("claws", 0)):
			var a := rng.randf() * TAU
			var sy := rng.randf_range(1.0, 3.4)
			for g in 4:
				var ga := a + (g - 1.5) * 0.16
				var y_top := sy + 0.75 + rng.randf_range(-0.08, 0.08)
				var r := r0 * 1.02 + 0.01
				var p0 := Vector3(cos(ga), 0.0, sin(ga)) * r + Vector3.UP * y_top
				var p1 := Vector3(cos(ga + 0.12), 0.0, sin(ga + 0.12)) * r + Vector3.UP * sy
				var out := Vector3(cos(ga), 0.0, sin(ga))
				var side := Vector3(-sin(ga), 0.0, cos(ga)) * 0.018
				Kit.quad(st, p0 - side, p0 + side, p1 + side * 0.4, p1 - side * 0.4, out, ASPEN_SCAR)
	# Limbs.
	var limb_count := (4 if not dead else 9) if lod < 2 else 2
	for i in limb_count:
		var ly := rng.randf_range(h * 0.36, h * 0.75)
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), rng.randf_range(0.4, 1.0), sin(a)).normalized()
		Kit.spike(st, Vector3(bend.x * ly, ly, bend.y * ly), dir, rng.randf_range(1.0, 2.2), r0 * 0.25,
			Color("4a443d") if not dead else Color("6c665d"), 4 if lod == 0 else 3)
	st.set_material(wood_mat)
	st.commit(mesh)
	if not dead and blobs.size() > 0:
		var leaves := Kit.begin()
		var light_center := Vector3(0.0, h * 0.72, 0.0)
		for b in blobs.size():
			if lod == 1 and b % 3 == 2:
				continue
			if lod == 2 and b % 2 == 1:
				continue
			var grow: float = [1.0, 1.15, 1.4][lod]
			var c: Vector3 = blobs[b][0]
			var r: float = blobs[b][1] * grow
			var v: float = blobs[b][2]
			# Small ragged, faceted clumps in a narrow, broken column.
			# Normals lifted and undersides left light: seen from below the
			# crown reads as leaves against the sky, not a dark lump.
			kit.blob(leaves, c, Vector3(r, r * 0.75, r) * 0.9, 1 if lod < 2 else 0, Kit.shade(ASPEN_LEAVES, v * 1.1),
				Kit.shade(ASPEN_LEAVES_TOP, v), light_center, h * 0.4, h, -INF, 0.3, 0.8, 0.0)
		leaves.set_material(leaf_mat)
		leaves.commit(mesh)
	return mesh


# --- Krummholz ------------------------------------------------------------------------

## A krummholz: a dense, low mat of foliage hugging the ground, with a short,
## twisted trunk and a few branches flagged out downwind.
func _krummholz_mesh(spec: Dictionary, lod: int) -> ArrayMesh:
	rng.seed = spec["seed"]
	var st := Kit.begin()
	var h: float = spec["height"]
	var spread: float = spec["spread"]
	var base: Color = spec["color"]
	var wind := Vector3(1.0, 0.0, 0.0)
	var pts: Array[Vector3] = [Vector3(0, -0.3, 0), Vector3(0.1, h * 0.35, 0.05), Vector3(0.35, h * 0.75, -0.05),
		Vector3(0.7, h, 0.0)]
	Kit.limb(st, pts, 0.12, 0.03, 5 if lod == 0 else 4, SNAG_GREY.darkened(0.25))
	var center := Vector3(0.4, h * 0.3, 0.0)
	# The mat: flattened blobs spread downwind.
	var mats := 6 if lod == 0 else 3
	for i in mats:
		var a := rng.randf_range(-1.3, 1.3)
		var d := rng.randf_range(0.1, spread * 0.6)
		var c := Vector3(cos(a), 0.0, sin(a)) * d * Vector3(1.0, 0.0, 0.7) + Vector3.UP * rng.randf_range(0.15, 0.35)
		var r := rng.randf_range(0.55, 0.95) * spread / 2.4
		kit.blob(st, c, Vector3(r * 1.3, r * 0.55, r), 1 if lod == 0 else 0, Kit.shade(base, 0.8), Kit.shade(base, 1.15),
			center, 0.0, h * 0.6, -0.05)
	# Flagged branches higher up, all streaming downwind.
	for i in (11 if lod == 0 else 4):
		var y := rng.randf_range(h * 0.3, h)
		var a := rng.randf_range(-0.6, 0.6)
		var dir := wind.rotated(Vector3.UP, a)
		var c := Vector3(0.1 + y * 0.25, y, 0.0)
		var length := rng.randf_range(0.8, 1.6) * spread / 2.4
		var perp := Vector3(-dir.z, 0.0, dir.x)
		var t := c + dir * length - Vector3.UP * 0.12
		var m := c + dir * length * 0.5 + Vector3.UP * 0.05
		_leaf_tri(st, c, m - perp * 0.3 * length, t, center, Kit.shade(base, 0.85), base, Kit.shade(base, 1.1))
		_leaf_tri(st, c, t, m + perp * 0.3 * length, center, Kit.shade(base, 0.85), Kit.shade(base, 1.1), base)
	return Kit.finish(st, tree_mat)
