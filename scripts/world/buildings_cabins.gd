class_name BuildingsCabins
extends RefCounted
## The three cabins: the research cabin (Cal's field station, door facing
## +Z), June's homestead with its garden, and Rook's plank shack (both facing
## -Z). Interiors are walkable and furnished. Cabin floors are raised a little
## above the origin on stone footings, with skirts reaching below ground so a
## gentle slope under the building never shows a gap.

const STONE := Color("8a8276")
const STONE_DARK := Color("4e4a44")
const GLASS := Color("9cc0cc")
const FRAME := Color("e2d8c0")
const PLANK := Color("8a6a48")
const IRON := Color("2e2c2a")
const END_GRAIN := Color("c8a070")


## Shape and colors of a log cabin. Built with the door on +Z.
class CabinSpec:
	var key := "cabin"
	var hx := 4.0
	var hz := 3.25
	var floor_y := 0.35
	var wall_h := 2.5
	var rise := 2.2
	var log_color := Color("6e5038")
	var roof_color := Color("7a4434")
	var roof_under := Color("7a6248")
	var floor_color := Color("7a5a3e")
	var door_half := 0.6
	var door_h := 2.15
	var porch_half := 2.5
	var porch_depth := 1.95
	var chimney_z := 0.8
	var shakes := false
	## Windows: [wall, center, half width] with wall 0 = +Z, 1 = -Z, 2 = +X, 3 = -X.
	var windows: Array = []
	## Index of a window with a pane knocked out (-1: none).
	var broken_window := -1
	var trim_color := Color("a89e88")
	## Curtain color inside the windows (alpha 0: none).
	var curtains := Color(0, 0, 0, 0)
	## How far the roof sags between the gables (m).
	var sag := 0.05


# --- research cabin ----------------------------------------------------------

## Cal's field station: an 8 x 6.5 m log cabin with a rusting red tin roof, porch and
## door on +Z, stone chimney on the east wall, radio table on the west wall,
## desk on the north wall, bunk in the north-east corner, wood stove, shelves,
## and a bear-proof food locker outside by the porch. The interior light is an
## OmniLight3D named "CabinLight".
static func research_cabin() -> Node3D:
	var spec := _research_spec()
	var root := PropKit.root("research_cabin")
	PropKit.add_mesh(root, PropKit.mesh("research_cabin", _research_mesh))
	_cabin_colliders(root, spec)
	var f := spec.floor_y
	var sb := PropKit.body(root, "Furniture")
	PropKit.box_span(sb, Vector3(-3.7, f, -1.25), Vector3(-3.0, f + 0.8, 0.25))
	PropKit.box_span(sb, Vector3(-1.25, f, -2.95), Vector3(0.45, f + 0.8, -2.3))
	PropKit.box_span(sb, Vector3(2.85, f, -2.95), Vector3(3.7, f + 1.95, -0.95))
	PropKit.box_span(sb, Vector3(2.75, f, 0.45), Vector3(3.45, f + 0.85, 1.15))
	PropKit.box_span(sb, Vector3(-3.7, f, 1.0), Vector3(-3.3, f + 2.1, 2.6))
	PropKit.box_span(sb, Vector3(1.3, f, 2.4), Vector3(2.7, f + 0.9, 2.95))
	PropKit.box_span(sb, Vector3(-1.75, f, 2.75), Vector3(-0.55, f + 2.1, 2.95))
	var yard := PropKit.body(root, "Yard")
	PropKit.box_span(yard, Vector3(-5.05, 0, -2.45), Vector3(-4.5, 1.2, 1.25))
	PropKit.cylinder(yard, Vector3(-6.3, 0, 1.6), 0.28, 0.5)
	PropKit.cylinder(yard, Vector3(4.62, 0, -2.6), 0.3, 0.85)
	PropKit.cylinder(yard, Vector3(-1.5, 0, -6.4), 0.3, 8.5)
	var locker := PropKit.body(root, "FoodLocker")
	PropKit.box_span(locker, Vector3(4.7, -0.3, 3.6), Vector3(5.9, 0.95, 4.35))
	PropKit.marker(root, "Anchor_radio", Vector3(-3.32, f + 0.78, -0.5), -90)
	PropKit.marker(root, "Anchor_desk", Vector3(-0.45, f + 0.78, -2.62))
	PropKit.marker(root, "Anchor_bed", Vector3(3.27, f, -1.95))
	PropKit.marker(root, "Anchor_wall", Vector3(-2.6, f + 0.6, -2.86), 180)
	PropKit.marker(root, "Anchor_door", Vector3(0, f, spec.hz - 0.15), 180)
	PropKit.marker(root, "Anchor_locker", Vector3(5.3, 0, 4.0), 180)
	PropKit.marker(root, "Anchor_spawn", Vector3(0.6, f, -1.0), 180)
	PropKit.marker(root, "Anchor_porch", Vector3(0, f, spec.hz + 1.0), 180)
	var light := PropKit.omni(root, "CabinLight", Vector3(0, f + 2.0, -0.3), Color("ffc88a"), 1.6, 9.0, true)
	light.omni_attenuation = 0.9
	return root


static func _research_spec() -> CabinSpec:
	var s := CabinSpec.new()
	s.key = "research"
	s.floor_y = 0.55
	s.sag = 0.04
	s.windows = [[0, -2.4, 0.5], [0, 2.4, 0.5], [1, 1.5, 0.45], [2, -0.2, 0.45], [3, -0.5, 0.45]]
	return s


static func _research_mesh() -> ArrayMesh:
	var s := _research_spec()
	var k := MeshKit.new(61)
	_log_cabin(k, s)
	var f := s.floor_y
	_door_leaf(k, MeshKit.xf(Vector3(-0.6, f, s.hz - 0.3), Vector3(0, -95, 0)), 1.2, s.door_h)
	_porch(k, s)
	_porch_steps(k, s)
	# Radio table on the west wall with the radio and a chair.
	table(k, Vector3(-3.35, f, -0.5), Vector3(0.7, 0.76, 1.5), Color("7a5a3a"))
	_add_radio(k, MeshKit.xf(Vector3(-3.32, f + 0.78, -0.5), Vector3(0, -90, 0)))
	_chair(k, MeshKit.xf(Vector3(-2.55, f, -0.4), Vector3(0, -80, 0)))
	k.box(MeshKit.xf(Vector3(-3.6, f + 1.25, 0.05)), Vector3(0.05, 0.35, 0.28), Color("e8e0c8"))
	# Desk on the north wall: papers, a mug, a lamp, a map above.
	table(k, Vector3(-0.4, f, -2.62), Vector3(1.6, 0.76, 0.65), Color("8a6a44"))
	_chair(k, MeshKit.xf(Vector3(-0.4, f, -1.85), Vector3(0, 180, 0)))
	k.box(MeshKit.xf(Vector3(0.15, f + 0.775, -2.7), Vector3(0, 12, 0)), Vector3(0.3, 0.01, 0.22), Color("ece4cc"))
	k.cyl(MeshKit.xf(Vector3(-1.0, f + 0.77, -2.75)), 0.045, 0.045, 0.1, 10, Color("3a6a8a"))
	k.cyl(MeshKit.xf(Vector3(0.25, f + 0.77, -2.85)), 0.08, 0.06, 0.03, 10, Color("2e2e2e"))
	k.cyl_between(Vector3(0.25, f + 0.8, -2.85), Vector3(0.25, f + 1.15, -2.8), 0.012, 0.012, 6, Color("2e2e2e"))
	k.cyl(MeshKit.xf(Vector3(0.25, f + 1.05, -2.72), Vector3(-30, 0, 0)), 0.11, 0.04, 0.12, 10, Color("3e6a4a"))
	_wall_map(k, MeshKit.xf(Vector3(-0.4, f + 1.65, -2.93)))
	# The loose board under a little ledge, low on the north wall.
	k.box(MeshKit.xf(Vector3(-2.6, f + 0.55, -2.86)), Vector3(0.42, 0.04, 0.16), PLANK.darkened(0.15))
	k.box(MeshKit.xf(Vector3(-2.6, f + 0.75, -2.9), Vector3(0, 0, 4)), Vector3(0.36, 0.36, 0.03), Color("1e1a16"))
	k.box(MeshKit.xf(Vector3(-2.38, f + 0.62, -2.84), Vector3(8, 0, -14)), Vector3(0.14, 0.46, 0.03), PLANK.lightened(0.05))
	# Bunk bed in the north-east corner.
	_bunk(k, MeshKit.xf(Vector3(3.27, f, -1.95)))
	# Wood stove, stovepipe to the chimney, firewood.
	_stove(k, MeshKit.xf(Vector3(3.1, f, 0.8), Vector3(0, -90, 0)), s)
	for i in 6:
		var y := f + 0.08 + (i / 3) * 0.15
		var z := 1.55 + (i % 3) * 0.16
		k.cyl_between(Vector3(3.0, y, z), Vector3(3.6, y, z), 0.07, 0.07, 6, Color("7a5434"))
	# Shelves on the west wall by the door.
	_shelves(k, MeshKit.xf(Vector3(-3.5, f, 1.8), Vector3(0, 90, 0)), 1.6, 2.1)
	# Counter with a wash basin under the front window, coat hooks, a rug.
	table(k, Vector3(2.0, f, 2.67), Vector3(1.4, 0.88, 0.55), Color("7a5a3a"))
	k.cyl(MeshKit.xf(Vector3(1.75, f + 0.88, 2.65)), 0.2, 0.24, 0.12, 12, Color("8a9096"))
	k.cyl(MeshKit.xf(Vector3(2.4, f + 0.88, 2.7)), 0.1, 0.1, 0.3, 10, Color("3a5a8a"))
	k.box(MeshKit.xf(Vector3(1.0, f + 1.7, 2.93)), Vector3(0.7, 0.06, 0.06), PLANK.darkened(0.2))
	k.blob(MeshKit.xf(Vector3(0.85, f + 1.35, 2.85)), Vector3(0.18, 0.38, 0.07), Color("c8642e"), 1)
	_rug(k, MeshKit.xf(Vector3(0.4, f + 0.005, 0.1)), 1.3, 0.9, Color("8a3a2a"), Color("d8b46a"))
	_hanging_lamp(k, Vector3(0, f + 2.15, -0.3), s.floor_y + s.wall_h)
	_food_locker(k, MeshKit.xf(Vector3(5.3, 0, 4.0), Vector3(0, 180, 0)))
	_research_outside(k, s)
	_research_clutter(k, s)
	return k.commit()


## Outside the research cabin: a woodpile under the west eave, an axe in the
## chopping block, a rain barrel, the radio mast with its guy wires and
## feed line, tools on the porch, antlers over the door and a peeling sign.
static func _research_outside(k: MeshKit, s: CabinSpec) -> void:
	var f := s.floor_y
	Rustic.woodpile(k, MeshKit.xf(Vector3(-4.78, 0, -0.6), Vector3(0, 90, 0)), 3.6, 8)
	Rustic.chopping_block(k, Vector3(-6.3, 0, 1.6))
	Rustic.rain_barrel(k, Vector3(4.62, 0, -2.6))
	_radio_mast(k, Vector3(-1.5, 0, -6.4), s)
	Rustic.lean_tool(k, "shovel", Vector3(-1.35, f, s.hz + 0.28), Vector3(-1.25, f + 1.4, s.hz + 0.03))
	Rustic.lean_tool(k, "snowshoe", Vector3(1.2, f + 0.05, s.hz + 0.2), Vector3(1.25, f + 1.05, s.hz + 0.03))
	Rustic.lean_tool(k, "snowshoe", Vector3(1.55, f + 0.05, s.hz + 0.2), Vector3(1.6, f + 1.05, s.hz + 0.03))
	PropsRemains.add_antlers(k, MeshKit.xf(Vector3(0, f + s.door_h + 0.17, s.hz + 0.05), Vector3(0, 90, 0), Vector3(0.5, 0.5, 0.5)), Color("c8b894"))
	var beam_y := f + s.wall_h - 0.55 - 0.08
	Rustic.sign_board(k, MeshKit.xf(Vector3(0, beam_y - 0.32, s.hz + s.porch_depth - 0.02), Vector3(0, 180, 2)), Vector2(1.5, 0.36),
		Color("c8bca0"), PackedStringArray(["FIELD STATION"]), Color("3a4a3e"), 0.035)
	for sx: float in [-0.6, 0.6]:
		k.cyl_between(Vector3(sx, beam_y - 0.14, s.hz + s.porch_depth - 0.04), Vector3(sx, beam_y - 0.06, s.hz + s.porch_depth - 0.08), 0.006, 0.006, 3, Rustic.IRON, false)
	# A thermometer on the porch post, a boot scraper by the steps.
	k.box(MeshKit.xf(Vector3(s.porch_half - 0.1, f + 1.5, s.hz + s.porch_depth - 0.2)), Vector3(0.06, 0.3, 0.02), Color("d8d0bc"))
	k.box(MeshKit.xf(Vector3(1.0, 0.1, s.hz + s.porch_depth + 1.1)), Vector3(0.4, 0.2, 0.02), Rustic.RUST)


## A guyed steel mast of `height` with a yagi on top, coax running to the
## cabin's west wall by the radio.
static func _radio_mast(k: MeshKit, base: Vector3, s: CabinSpec) -> void:
	var height := 8.5
	var top := base + Vector3(0, height, 0)
	k.cyl_between(base, top, 0.045, 0.035, 8, Color("8a8c88"))
	for y: float in [2.5, 5.0, 7.5]:
		k.cyl(MeshKit.xf(base + Vector3(0, y, 0)), 0.06, 0.06, 0.06, 8, Color("6a6c68"))
	k.box(MeshKit.xf(base + Vector3(0, 0.15, 0)), Vector3(0.5, 0.3, 0.5), Color("7a7670"))
	# Yagi: boom along X with elements across it.
	var boom_y := height - 0.2
	k.cyl_between(base + Vector3(-1.2, boom_y, 0), base + Vector3(1.0, boom_y, 0), 0.02, 0.02, 6, Color("9a9c98"))
	for i in 6:
		var x := -1.1 + i * 0.4
		var half := 0.55 - i * 0.04
		k.cyl_between(base + Vector3(x, boom_y, -half), base + Vector3(x, boom_y, half), 0.007, 0.007, 4, Color("b0b2ae"), false)
	k.cyl_between(top, top + Vector3(0, 0.9, 0), 0.01, 0.004, 4, Color("9a9c98"))
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		var stake := base + Vector3(cos(a), 0, sin(a)) * 3.6
		k.cyl_between(base + Vector3(0, 6.2, 0), stake + Vector3(0, 0.1, 0), 0.005, 0.005, 3, Color("4a4a48"), false)
		k.cyl_between(stake - Vector3(0, 0.1, 0), stake + Vector3(0, 0.25, 0), 0.03, 0.02, 4, Rustic.RUST)
	var corner := Vector3(-s.hx - 0.05, s.floor_y + 2.3, -s.hz - 0.05)
	k.tube(PackedVector3Array([top + Vector3(0, -0.3, 0.05), base + Vector3(0.05, 2.6, 0.05), corner + Vector3(0.4, -0.3, -1.2),
		corner, Vector3(-s.hx - 0.02, s.floor_y + 1.9, -1.4), Vector3(-s.hx + 0.1, s.floor_y + 1.7, -0.55)]), 0.012, 4, Color("1a1a1a"), false)


## Inside the research cabin: the corkboard of photos and string, a second
## map and a calendar on the west wall, the empty gun rack, pots on the
## stove, a kerosene lamp and books on the desk, boots by the door, cobwebs.
static func _research_clutter(k: MeshKit, s: CabinSpec) -> void:
	var f := s.floor_y
	var north := -s.hz + LOG_R * 2.0 + 0.02
	_corkboard(k, MeshKit.xf(Vector3(-2.55, f + 1.62, north)))
	_wall_map(k, MeshKit.xf(Vector3(-s.hx + LOG_R * 2.0 + 0.02, f + 1.5, -2.05), Vector3(0, 90, 0), Vector3(0.7, 0.9, 1)))
	_calendar(k, MeshKit.xf(Vector3(-s.hx + LOG_R * 2.0 + 0.02, f + 1.45, 0.7), Vector3(0, 90, 0)))
	_gun_rack(k, MeshKit.xf(Vector3(-1.3, f + 1.35, s.hz - LOG_R * 2.0 - 0.02), Vector3(0, 180, 0)))
	# Pots on the stove, a pan on the wall.
	k.cyl(MeshKit.xf(Vector3(2.98, f + 0.79, 0.62)), 0.13, 0.12, 0.15, 12, Color("1e1c1a"))
	k.cyl(MeshKit.xf(Vector3(2.98, f + 0.94, 0.62)), 0.135, 0.03, 0.03, 12, Color("2a2826"))
	k.cyl_between(Vector3(2.85, f + 0.92, 0.62), Vector3(2.72, f + 0.95, 0.62), 0.012, 0.012, 4, Color("1e1c1a"))
	k.cyl(MeshKit.xf(Vector3(3.73 - 0.03, f + 1.35, 1.55), Vector3(0, 0, 90)), 0.13, 0.13, 0.03, 12, Color("1e1c1a"))
	k.cyl_between(Vector3(3.68, f + 1.5, 1.55), Vector3(3.68, f + 1.82, 1.55), 0.015, 0.015, 4, Color("1e1c1a"))
	_kerosene_lamp(k, Vector3(-1.05, f + 0.77, -2.5))
	_book_stack(k, MeshKit.xf(Vector3(0.2, f + 0.77, -2.45), Vector3(0, 20, 0)), 4)
	_book_stack(k, MeshKit.xf(Vector3(-3.4, f + 0.77, 0.05), Vector3(0, -5, 0)), 3)
	k.cyl(MeshKit.xf(Vector3(-0.55, f + 0.79, -2.4), Vector3(0, 0, 90)), 0.035, 0.035, 0.11, 8, Color("2a2a2a"))
	k.cyl(MeshKit.xf(Vector3(-0.55, f + 0.79, -2.32), Vector3(0, 0, 90)), 0.035, 0.035, 0.11, 8, Color("2a2a2a"))
	# Boots by the door, a crate and a jerry can under the counter.
	for x: float in [0.85, 1.05]:
		k.box(MeshKit.xf(Vector3(x, f + 0.1, 2.62)), Vector3(0.11, 0.2, 0.14), Color("4a3626"))
		k.box(MeshKit.xf(Vector3(x, f + 0.05, 2.5)), Vector3(0.11, 0.1, 0.14), Color("4a3626"))
	k.box(MeshKit.xf(Vector3(1.6, f + 0.2, 2.6), Vector3(0, 8, 0)), Vector3(0.5, 0.4, 0.4), Color("8a7050"))
	k.box(MeshKit.xf(Vector3(2.45, f + 0.25, 2.65)), Vector3(0.18, 0.5, 0.34), Color("5a6a3a"))
	var ceiling := f + s.wall_h - 0.05
	Rustic.cobweb(k, Vector3(3.7, ceiling, -2.95), Vector3(3.1, ceiling + 0.05, -2.95), Vector3(3.7, ceiling - 0.5, -2.4))
	Rustic.cobweb(k, Vector3(-3.7, ceiling, 2.95), Vector3(-3.1, ceiling + 0.05, 2.95), Vector3(-3.7, ceiling - 0.4, 2.45))
	Rustic.cobweb(k, Vector3(-3.7, f + 0.05, -2.95), Vector3(-3.3, f + 0.02, -2.95), Vector3(-3.7, f + 0.4, -2.95))


## A corkboard (facing +Z at t) pinned with photos and notes, red string
## running between the pins.
static func _corkboard(k: MeshKit, t: Transform3D) -> void:
	k.box(t, Vector3(0.95, 0.68, 0.025), Color("5a4630"))
	k.box(t * MeshKit.xf(Vector3(0, 0, 0.014)), Vector3(0.88, 0.61, 0.006), Color("a8845a"))
	var pins := PackedVector3Array()
	for i in 8:
		var p := Vector3(-0.34 + (i % 4) * 0.22 + k.rng.randf_range(-0.03, 0.03), 0.14 - (i / 4) * 0.3 + k.rng.randf_range(-0.03, 0.03), 0.02)
		var rot := Vector3(0, 0, k.rng.randf_range(-8.0, 8.0))
		if i % 3 == 1:
			k.box(t * MeshKit.xf(p, rot), Vector3(0.15, 0.1, 0.003), Color("e8e2d0"))
			for j in 3:
				k.box(t * MeshKit.xf(p + Vector3(0, 0.025 - j * 0.022, 0.002), rot), Vector3(0.11, 0.006, 0.002), Color("4a4a58"))
		else:
			k.box(t * MeshKit.xf(p, rot), Vector3(0.12, 0.15, 0.003), Color("ece8dc"))
			k.box(t * MeshKit.xf(p + Vector3(0, 0.01, 0.002), rot), Vector3(0.1, 0.1, 0.002),
				Color("3a4434").lerp(Color("6a5a48"), k.rng.randf()).darkened(k.rng.randf_range(0.0, 0.3)))
		var pin := p + Vector3(0, 0.06, 0.008)
		k.blob(t * MeshKit.xf(pin), Vector3(0.008, 0.008, 0.008), Color("b02a22"), 0)
		pins.append(pin)
	for pair: Vector2i in [Vector2i(0, 5), Vector2i(5, 2), Vector2i(2, 7), Vector2i(1, 6), Vector2i(6, 3), Vector2i(0, 6)]:
		k.cyl_between(t * pins[pair.x], t * pins[pair.y], 0.0025, 0.0025, 3, Color("c02a22"), false, false)


## A wall calendar (facing +Z at t) with the days crossed off.
static func _calendar(k: MeshKit, t: Transform3D) -> void:
	k.box(t * MeshKit.xf(Vector3(0, 0.14, 0)), Vector3(0.3, 0.2, 0.004), Color("7a8a6a"))
	k.box(t * MeshKit.xf(Vector3(0, -0.07, 0)), Vector3(0.3, 0.22, 0.004), Color("ece6d6"))
	for i in 28:
		var p := Vector3(-0.12 + (i % 7) * 0.04, -0.0 - (i / 7) * 0.045, 0.004)
		k.box(t * MeshKit.xf(p), Vector3(0.032, 0.036, 0.001), Color("dcd4c0"))
		if i < 12:
			k.box(t * MeshKit.xf(p + Vector3(0, 0, 0.001), Vector3(0, 0, 45)), Vector3(0.04, 0.004, 0.001), Color("8a2a22"))
			k.box(t * MeshKit.xf(p + Vector3(0, 0, 0.001), Vector3(0, 0, -45)), Vector3(0.04, 0.004, 0.001), Color("8a2a22"))


## An empty two-gun rack (facing +Z at t): pale shadows where the rifles hung.
static func _gun_rack(k: MeshKit, t: Transform3D) -> void:
	var c := Color("5a4028")
	for x: float in [-0.42, 0.42]:
		k.box(t * MeshKit.xf(Vector3(x, 0, 0.03)), Vector3(0.08, 0.5, 0.05), c)
		for y: float in [-0.08, 0.12]:
			k.box(t * MeshKit.xf(Vector3(x, y, 0.07)), Vector3(0.08, 0.035, 0.06), c.darkened(0.1))
	for y: float in [-0.08, 0.12]:
		k.box(t * MeshKit.xf(Vector3(0, y + 0.06, 0.004)), Vector3(0.95, 0.045, 0.002), Color("8a6a48"))
	k.box(t * MeshKit.xf(Vector3(0.05, -0.38, 0.06)), Vector3(0.5, 0.025, 0.14), c)
	k.box(t * MeshKit.xf(Vector3(-0.1, -0.33, 0.07)), Vector3(0.12, 0.07, 0.08), Color("b8452e"))


## A kerosene lamp: brass base, glass font and chimney, a low flame.
static func _kerosene_lamp(k: MeshKit, at: Vector3) -> void:
	k.cyl(MeshKit.xf(at), 0.07, 0.05, 0.03, 10, Color("8a6a2e"))
	k.lathe(MeshKit.xf(at + Vector3(0, 0.03, 0)), PackedVector2Array([Vector2(0.03, 0), Vector2(0.07, 0.04), Vector2(0.06, 0.08), Vector2(0.025, 0.1)]), 10, Color("9a8a4a"))
	k.cyl(MeshKit.xf(at + Vector3(0, 0.13, 0)), 0.03, 0.03, 0.03, 8, Color("8a6a2e"))
	k.use(MeshKit.GLOW).blob(MeshKit.xf(at + Vector3(0, 0.175, 0)), Vector3(0.008, 0.02, 0.008), Color("ffcf7a"), 0)
	k.use(MeshKit.CLEAR)
	k.lathe(MeshKit.xf(at + Vector3(0, 0.15, 0)), PackedVector2Array([Vector2(0.03, 0), Vector2(0.045, 0.05), Vector2(0.025, 0.14)]), 10, Color(0.9, 0.86, 0.7, 0.3))
	k.use(MeshKit.SOLID)


## A stack of `n` books on t.
static func _book_stack(k: MeshKit, t: Transform3D, n: int) -> void:
	var y := 0.0
	var colors := [Color("6a2a22"), Color("2e4a3a"), Color("3a3a5a"), Color("8a7a5a"), Color("5a3a2a")]
	for i in n:
		var h := k.rng.randf_range(0.025, 0.05)
		var c: Color = colors[k.rng.randi() % colors.size()]
		k.box(t * MeshKit.xf(Vector3(0, y + h * 0.5, 0), Vector3(0, k.rng.randf_range(-12, 12), 0)), Vector3(0.24, h, 0.17), c.darkened(k.rng.randf_range(0.0, 0.2)))
		k.box(t * MeshKit.xf(Vector3(0.005, y + h * 0.5, 0), Vector3(0, 0, 0)), Vector3(0.22, h - 0.008, 0.172), Color("d8ceb4"))
		y += h


static func _add_radio(k: MeshKit, t: Transform3D) -> void:
	var shell := Color("3a3f42")
	k.box(t * MeshKit.xf(Vector3(0, 0.075, 0)), Vector3(0.36, 0.12, 0.26), shell)
	k.box(t * MeshKit.xf(Vector3(0, 0.075, -0.132)), Vector3(0.34, 0.1, 0.006), Color("23272a"))
	for i in 3:
		k.cyl_between(t * Vector3(-0.14 + i * 0.05, 0.05, -0.135), t * Vector3(-0.14 + i * 0.05, 0.05, -0.155), 0.012, 0.011, 10, Color("c8c4b8"))
	for i in 6:
		k.box(t * MeshKit.xf(Vector3(0.1, 0.05 + i * 0.011, -0.136)), Vector3(0.1, 0.004, 0.004), Color("101214"))
	k.box(t * MeshKit.xf(Vector3(0.205, 0.07, -0.06), Vector3(0, 0, 4)), Vector3(0.035, 0.1, 0.06), Color("1e1f21"))
	k.tube(PackedVector3Array([t * Vector3(0.1, 0.06, 0.13), t * Vector3(0.14, 0.02, 0.27), t * Vector3(0.15, 0.3, 0.33),
		t * Vector3(0.15, 1.6, 0.34)]), 0.008, 6, Color("1a1a1a"))
	k.use(MeshKit.GLOW).box(t * MeshKit.xf(Vector3(-0.09, 0.098, -0.136)), Vector3(0.12, 0.028, 0.004), Color("9ad08a"))
	k.use(MeshKit.SOLID)


# --- June's cabin ------------------------------------------------------------

## June's old homestead: a 7 x 6 m cabin of dark weathered logs under a mossy
## shake roof, porch with two chairs, smoke from the chimney, and a fenced
## vegetable garden with a gate beside it. Faces -Z.
static func june_cabin() -> Node3D:
	var spec := _june_spec()
	var root := PropKit.root("june_cabin")
	PropKit.add_mesh(root, PropKit.mesh("june_cabin", _june_mesh))
	_cabin_colliders(root, spec)
	var f := spec.floor_y
	var sb := PropKit.body(root, "Furniture")
	PropKit.box_span(sb, Vector3(-3.2, f, -2.7), Vector3(-1.7, f + 0.7, -0.6))
	PropKit.box_span(sb, Vector3(0.2, f, -1.2), Vector3(1.4, f + 0.8, -0.3))
	PropKit.box_span(sb, Vector3(2.5, f, -0.2), Vector3(3.2, f + 0.85, 0.6))
	PropKit.box_span(sb, Vector3(-3.2, f, 1.2), Vector3(-2.85, f + 2.0, 2.6))
	_garden_colliders(root)
	var yard := PropKit.body(root, "Yard")
	PropKit.box_span(yard, Vector3(-4.42, 0, -2.25), Vector3(-3.85, 1.1, 1.25))
	PropKit.cylinder(yard, Vector3(-5.4, 0, -2.2), 0.28, 0.5)
	PropKit.cylinder(yard, Vector3(4.0, 0, -2.45), 0.3, 0.85)
	PropKit.cylinder(yard, Vector3(-7.6, 0, 6.2), 0.08, 2.0)
	PropKit.marker(root, "Anchor_bed", Vector3(-2.45, f, -1.65))
	PropKit.marker(root, "Anchor_porch", Vector3(0, f, spec.hz + 1.0), 180)
	PropKit.marker(root, "Anchor_spawn", Vector3(0.0, f, 0.4), 180)
	PropKit.marker(root, "Anchor_gate", Vector3(9.0, 0, 4.0), 180)
	PropKit.omni(root, "CabinLight", Vector3(0, f + 1.85, 0), Color("ffc07a"), 1.2, 7.5, true)
	var smoke := _smoke()
	smoke.position = Vector3(spec.hx + 0.4, spec.floor_y + spec.wall_h + spec.rise + 0.9, spec.chimney_z)
	root.add_child(smoke)
	PropKit.turn_children(root, PI)
	return root


static func _june_spec() -> CabinSpec:
	var s := CabinSpec.new()
	s.key = "june"
	s.floor_y = 0.55
	s.sag = 0.09
	s.broken_window = 4
	s.curtains = Color("9a8a6a")
	s.trim_color = Color("8a7e6a")
	s.hx = 3.5
	s.hz = 3.0
	s.wall_h = 2.35
	s.rise = 2.0
	s.log_color = Color("6a4c34")
	s.roof_color = Color("6a5a40")
	s.roof_under = Color("7a6248")
	s.floor_color = Color("7a5a3e")
	s.door_half = 0.56
	s.porch_half = 2.6
	s.porch_depth = 1.8
	s.chimney_z = -0.6
	s.shakes = true
	s.windows = [[0, -2.0, 0.45], [0, 2.0, 0.45], [2, 1.0, 0.4], [3, 0.2, 0.4], [1, 0.8, 0.4]]
	return s


static func _june_mesh() -> ArrayMesh:
	var s := _june_spec()
	var k := MeshKit.new(62)
	_log_cabin(k, s)
	var f := s.floor_y
	_door_leaf(k, MeshKit.xf(Vector3(0.56, f, s.hz - 0.3), Vector3(0, 100, 0)), 1.12, s.door_h)
	_porch(k, s)
	_porch_steps(k, s)
	_chair(k, MeshKit.xf(Vector3(-1.6, f, s.hz + 0.9), Vector3(0, 160, 0)))
	_chair(k, MeshKit.xf(Vector3(1.5, f, s.hz + 0.9), Vector3(0, 200, 0)))
	k.cyl(MeshKit.xf(Vector3(1.0, f, s.hz + 1.2)), 0.18, 0.2, 0.45, 8, Color("7a5a3a"))
	# Homestead bed with a patchwork quilt, table and chairs, stove, shelves.
	_homestead_bed(k, MeshKit.xf(Vector3(-2.45, f, -1.65)))
	table(k, Vector3(0.8, f, -0.75), Vector3(1.2, 0.76, 0.9), Color("7a5634"))
	_chair(k, MeshKit.xf(Vector3(0.8, f, -1.45)))
	_chair(k, MeshKit.xf(Vector3(0.8, f, -0.05), Vector3(0, 180, 0)))
	k.cyl(MeshKit.xf(Vector3(0.8, f + 0.76, -0.75)), 0.09, 0.07, 0.16, 10, Color("8a8478"))
	_stove(k, MeshKit.xf(Vector3(2.85, f, 0.2), Vector3(0, -90, 0)), s)
	_shelves(k, MeshKit.xf(Vector3(-3.05, f, 1.9), Vector3(0, 90, 0)), 1.4, 2.0)
	_rug(k, MeshKit.xf(Vector3(0.3, f + 0.005, 0.8)), 1.1, 0.8, Color("3e5a7a"), Color("c8b48a"))
	_hanging_lamp(k, Vector3(0, f + 2.0, 0), f + s.wall_h)
	_garden(k)
	_june_outside(k, s)
	_june_clutter(k, s)
	return k.commit()


## June's yard and lived-in clutter: firewood along the west wall, a rain
## barrel by the chimney, a laundry line with washing, withered flower boxes,
## tools by the back wall, herbs drying inside, photographs and cobwebs.
static func _june_outside(k: MeshKit, s: CabinSpec) -> void:
	var f := s.floor_y
	Rustic.woodpile(k, MeshKit.xf(Vector3(-4.12, 0, -0.5), Vector3(0, 90, 0)), 3.4, 7)
	Rustic.chopping_block(k, Vector3(-5.4, 0, -2.2))
	Rustic.rain_barrel(k, Vector3(4.0, 0, -2.45))
	k.tube(PackedVector3Array([Vector3(3.6, f + s.wall_h + 0.05, -2.9), Vector3(4.0, f + s.wall_h - 0.1, -2.6), Vector3(4.0, 1.0, -2.45)]), 0.04, 6, Rustic.RUST.darkened(0.1), false)
	Rustic.lean_tool(k, "rake", Vector3(-1.6, 0, -3.55), Vector3(-1.5, 1.55, -3.2))
	Rustic.lean_tool(k, "shovel", Vector3(-1.1, 0, -3.5), Vector3(-1.05, 1.35, -3.2))
	Rustic.lean_tool(k, "saw", Vector3(-0.4, 0.9, -3.3), Vector3(0.3, 1.25, -3.25))
	# Laundry line from the porch post to a pole, sheets and shirts pegged on.
	var a := Vector3(-s.porch_half + 0.1, f + 1.75, s.hz + s.porch_depth - 0.1)
	var b := Vector3(-7.6, 1.85, 6.2)
	k.cyl_between(b - Vector3(0, 1.85, 0), b + Vector3(0, 0.15, 0), 0.05, 0.045, 6, Rustic.wood(k, Rustic.BROWN))
	k.cyl_between(b + Vector3(-0.3, 0.05, 0), b + Vector3(0.3, 0.05, 0), 0.025, 0.025, 4, Rustic.wood(k, Rustic.BROWN))
	var pts := PackedVector3Array()
	for i in 7:
		var t := i / 6.0
		pts.append(a.lerp(b, t) + Vector3(0, -0.22 * sin(PI * t), 0))
	k.tube(pts, 0.004, 3, Color("8a8478"), false)
	k.use(MeshKit.CLOTH)
	var colors := [Color("b8b0a0"), Color("5a6a7a"), Color("8a4a3a"), Color("c0b8a8")]
	for i in 4:
		var t0 := 0.2 + i * 0.17
		var t1 := t0 + (0.12 if i % 2 == 0 else 0.07)
		var p0 := a.lerp(b, t0) + Vector3(0, -0.22 * sin(PI * t0), 0)
		var p1 := a.lerp(b, t1) + Vector3(0, -0.22 * sin(PI * t1), 0)
		var drop := Vector3(0.04, -(0.9 if i % 2 == 0 else 0.55), 0.03)
		k.quad_facing(p0, p1, p1 + drop + Vector3(0, 0.08, 0), p0 + drop, colors[i], (p1 - p0).cross(Vector3.DOWN))
	k.use(MeshKit.SOLID)
	# Flower boxes under the front windows, everything in them dead.
	for x: float in [-2.0, 2.0]:
		var c := Vector3(x, f + 0.8, s.hz + 0.12)
		k.box(MeshKit.xf(c), Vector3(1.0, 0.18, 0.22), Rustic.wood(k, Color("6a5a48")))
		k.box(MeshKit.xf(c + Vector3(0, 0.08, 0)), Vector3(0.94, 0.02, 0.18), Color("2a2018"))
		for i in 7:
			var p := c + Vector3(-0.4 + i * 0.13, 0.09, k.rng.randf_range(-0.05, 0.05))
			k.cyl_between(p, p + Vector3(k.rng.randf_range(-0.1, 0.1), k.rng.randf_range(0.12, 0.3), k.rng.randf_range(-0.05, 0.08)), 0.006, 0.003, 3, Color("6a5a3a"), false)
		for sx: float in [-0.4, 0.4]:
			k.cyl_between(c + Vector3(sx, -0.09, 0.08), c + Vector3(sx, -0.25, -0.1), 0.015, 0.015, 4, Rustic.IRON)
	# A bucket and a washtub on the porch, an old dog bowl.
	k.cyl(MeshKit.xf(Vector3(-2.0, f, s.hz + 0.35)), 0.3, 0.26, 0.22, 14, Color("7a7c78"), true, true)
	k.cyl(MeshKit.xf(Vector3(-2.0, f + 0.2, s.hz + 0.35)), 0.27, 0.27, 0.005, 14, Color("3a3e3a"))
	k.cyl(MeshKit.xf(Vector3(2.1, f, s.hz + 1.5)), 0.1, 0.08, 0.06, 10, Rustic.RUST)


## Inside June's cabin: bundles of herbs from the tie beams, framed
## photographs, a coat and hat on pegs, a cobweb or two.
static func _june_clutter(k: MeshKit, s: CabinSpec) -> void:
	var f := s.floor_y
	var beam := f + s.wall_h - 0.08
	for i in 6:
		var p := Vector3(-1.2 + i * 0.45, beam - 0.1, -s.hz + 1.0 + (i % 2) * 0.12)
		k.cyl_between(p + Vector3(0, 0.1, 0), p, 0.004, 0.004, 3, Color("8a7a5a"), false)
		k.blob(MeshKit.xf(p + Vector3(0, -0.14, 0)), Vector3(0.07, 0.15, 0.07), Color("5a6a34").lerp(Color("7a5e36"), k.rng.randf()), 0, 0.35)
	var wall := -s.hz + LOG_R * 2.0 + 0.02
	for i in 3:
		var t := MeshKit.xf(Vector3(-0.9 + i * 0.4, f + 1.55 + (i % 2) * 0.12, wall), Vector3(0, 0, k.rng.randf_range(-4, 4)))
		k.box(t, Vector3(0.18, 0.24, 0.02), Color("3a2a1e"))
		k.box(t * MeshKit.xf(Vector3(0, 0, 0.011)), Vector3(0.13, 0.18, 0.002), Color("8a8270").darkened(k.rng.randf_range(0.0, 0.3)))
	for i in 3:
		var peg := Vector3(s.hx - LOG_R * 2.0 - 0.02, f + 1.7, 1.6 + i * 0.3)
		k.cyl_between(peg, peg + Vector3(-0.1, 0.02, 0), 0.015, 0.015, 4, Rustic.DARK_WOOD)
	k.use(MeshKit.CLOTH)
	var coat := Vector3(s.hx - LOG_R * 2.0 - 0.06, f + 1.7, 1.6)
	k.quad_facing(coat + Vector3(0, 0, -0.2), coat + Vector3(0, 0, 0.2), coat + Vector3(-0.08, -0.95, 0.25), coat + Vector3(-0.08, -0.95, -0.25), Color("4a4a36"), Vector3.LEFT)
	k.use(MeshKit.SOLID)
	k.blob(MeshKit.xf(Vector3(s.hx - LOG_R * 2.0 - 0.12, f + 1.72, 2.2)), Vector3(0.16, 0.06, 0.16), Color("5a4630"), 1)
	var ceiling := f + s.wall_h - 0.05
	Rustic.cobweb(k, Vector3(-3.2, ceiling, -2.7), Vector3(-2.6, ceiling + 0.05, -2.7), Vector3(-3.2, ceiling - 0.5, -2.2))
	Rustic.cobweb(k, Vector3(3.2, ceiling, 2.7), Vector3(2.6, ceiling + 0.05, 2.7), Vector3(3.2, ceiling - 0.4, 2.2))


# --- Rook's shack ------------------------------------------------------------

## Rook's hand-built shack: a low 5 x 4 m hut of rough vertical planks under a
## tar-paper shed roof, antlers over the door, a woodpile, drying racks and
## two totems. Faces -Z.
static func rook_cabin() -> Node3D:
	var root := PropKit.root("rook_cabin")
	PropKit.add_mesh(root, PropKit.mesh("rook_cabin", _rook_mesh))
	var f := 0.2
	var floor_body := PropKit.body(root, "Floor", "wood")
	PropKit.box_span(floor_body, Vector3(-2.5, -0.5, -2.0), Vector3(2.5, f, 2.0))
	var sb := PropKit.body(root, "Walls")
	PropKit.box_span(sb, Vector3(-2.5, f, -2.0), Vector3(2.5, f + 2.0, -1.85))
	PropKit.box_span(sb, Vector3(-2.5, f, -2.0), Vector3(-2.35, f + 2.2, 2.0))
	PropKit.box_span(sb, Vector3(2.35, f, -2.0), Vector3(2.5, f + 2.2, 2.0))
	PropKit.box_span(sb, Vector3(-2.5, f, 1.85), Vector3(-0.55, f + 2.4, 2.0))
	PropKit.box_span(sb, Vector3(0.55, f, 1.85), Vector3(2.5, f + 2.4, 2.0))
	PropKit.box_span(sb, Vector3(-0.55, f + 2.12, 1.85), Vector3(0.55, f + 2.4, 2.0))
	var props := PropKit.body(root, "Furniture")
	PropKit.box_span(props, Vector3(1.4, f, -1.85), Vector3(2.35, f + 0.6, 0.15))
	PropKit.box_span(props, Vector3(-2.3, f, -1.8), Vector3(-1.6, f + 0.8, -1.1))
	PropKit.box_span(props, Vector3(-3.3, -0.2, -1.8), Vector3(-2.5, 1.3, 1.6))
	PropKit.box_span(props, Vector3(2.9, -0.2, 2.6), Vector3(5.1, 1.7, 3.2))
	PropKit.box_span(props, Vector3(-5.4, -0.2, 0.6), Vector3(-3.6, 1.7, 1.2))
	PropKit.cylinder(props, Vector3(-1.3, 0, 4.0), 0.06, 1.5)
	PropKit.cylinder(props, Vector3(1.5, 0, 4.4), 0.06, 1.5)
	PropKit.add_prop(root, "totem", MeshKit.xf(Vector3(-2.6, 0, 4.6), Vector3(0, 165, 0)))
	PropKit.add_prop(root, "totem", MeshKit.xf(Vector3(3.4, 0, 5.4), Vector3(0, 200, 0), Vector3(0.85, 0.85, 0.85)))
	PropKit.marker(root, "Anchor_bed", Vector3(1.87, f, -0.85))
	PropKit.marker(root, "Anchor_door", Vector3(0, f, 1.95), 180)
	PropKit.marker(root, "Anchor_spawn", Vector3(-0.3, f, -0.4), 180)
	var light := FlickerLight.new()
	light.name = "CabinLight"
	light.position = Vector3(-1.95, f + 1.0, -1.45)
	light.light_color = Color("ff9a52")
	light.omni_range = 6.0
	light.base_energy = 0.9
	light.light_energy = 0.9
	light.amount = 0.15
	light.shadow_enabled = true
	root.add_child(light)
	root.add_child(_bone_curtain(f))
	var smoke := _smoke()
	smoke.position = Vector3(-1.95, f + 3.5, -1.45)
	root.add_child(smoke)
	PropKit.turn_children(root, PI)
	return root


static func _rook_mesh() -> ArrayMesh:
	var k := MeshKit.new(63)
	var f := 0.2
	var gray := Color("6e665c")
	# Floor of split poles on a dark crawlspace, dirt banked against the walls.
	k.box_span(Transform3D.IDENTITY, Vector3(-2.45, -0.6, -1.95), Vector3(2.45, f - 0.03, 1.95), Color("1a1612"))
	for i in 13:
		var z := -1.8 + i * 0.3
		k.box(MeshKit.xf(Vector3(0, f - 0.015, z), Vector3(0, k.rng.randf_range(-0.6, 0.6), 0)), Vector3(4.8, 0.03, 0.28), Rustic.wood(k, Color("5a4a3a"), 0.3).darkened(0.15))
	for side: float in [-1.0, 1.0]:
		for i in 6:
			k.blob(MeshKit.xf(Vector3(k.rng.randf_range(-2.4, 2.4), 0.0, side * 2.0)), Vector3(0.5, 0.12, 0.22), Color("2e2a22"), 1, 0.3, true)
	# Walls of grey, rotting vertical planks: front 2.45 m, back 2.0 m.
	_plank_wall(k, Vector3(-2.45, f, 1.92), Vector3(2.45, f, 1.92), 2.45, 2.45, gray, [[-0.55, 0.55, 0.0, 2.12]])
	_plank_wall(k, Vector3(2.45, f, -1.92), Vector3(-2.45, f, -1.92), 2.0, 2.0, gray, [])
	_plank_wall(k, Vector3(-2.42, f, -1.92), Vector3(-2.42, f, 1.92), 2.0, 2.45, gray, [])
	_plank_wall(k, Vector3(2.42, f, 1.92), Vector3(2.42, f, -1.92), 2.45, 2.0, gray, [[-0.32, 0.32, 0.9, 1.47]])
	for c: Vector2 in [Vector2(-2.45, -1.95), Vector2(2.45, -1.95), Vector2(-2.45, 1.95), Vector2(2.45, 1.95)]:
		Rustic.round_log(k, Vector3(c.x, -0.1, c.y), Vector3(c.x, f + (2.45 if c.y > 0.0 else 2.0), c.y), 0.07, Rustic.wood(k, Color("5a4a3a")), false)
	_rook_window(k, f)
	_rook_roof(k, f)
	_rook_patches(k, f)
	_rook_door(k, f)
	var top := Rustic.stovepipe(k, Vector3(-1.95, f + 0.62, -1.45), 3.0, 0.22)
	k.blob(MeshKit.xf(top + Vector3(0, -0.1, 0)), Vector3(0.12, 0.05, 0.12), Color("0e0c0a"), 0)
	_rook_interior(k, f)
	_rook_yard(k)
	return k.commit()


## The east window: a small square opening half boarded over, one pane gone.
static func _rook_window(k: MeshKit, f: float) -> void:
	var t := MeshKit.xf(Vector3(2.42, f + 1.1, 0), Vector3(0, 90, 0))
	Rustic.window(k, t, 0.3, 0.55, 0.12, Color("5a5248"), true, true)
	for i in 2:
		Rustic.board(k, t * MeshKit.xf(Vector3(0, 0.15 + i * 0.22, 0.1), Vector3(0, 0, -14 + i * 22)), Vector3(0.85, 0.13, 0.025), Color("7a6a58"))
		Rustic.nails(k, t * MeshKit.xf(Vector3(0, 0.15 + i * 0.22, 0.115)), PackedVector3Array([Vector3(-0.38, 0, 0), Vector3(0.38, 0, 0)]))


## The shed roof: a sagging plank deck under ragged tar paper held down with
## battens and stones, a rusted tin sheet over a leak, flaps torn at the eave.
static func _rook_roof(k: MeshKit, f: float) -> void:
	var hi := Vector3(0, f + 2.52, 2.55)
	var lo := Vector3(0, f + 2.0, -2.45)
	var up := (hi - lo).normalized()
	var normal := Vector3(0, up.z, -up.y)
	if normal.y < 0.0:
		normal = -normal
	var basis := Basis(up, normal, up.cross(normal))
	var depth := 5.7
	var t := Transform3D(basis, lo + Vector3(depth * 0.5 * signf(-basis.z.x), 0, 0))
	var span := lo.distance_to(hi)
	var sag_m := 0.1
	_roof_deck(k, t, span, depth, Color("3e342a"), sag_m)
	var tar := Color("26221f")
	var strips := 6
	for i in strips:
		var u0 := i * span / strips - 0.05
		var u1 := (i + 1) * span / strips + 0.05
		for j in 8:
			var v0 := j * depth / 8.0
			var v1 := (j + 1) * depth / 8.0
			var pts: Array[Vector3] = []
			for c: Vector2 in [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]:
				pts.append(Vector3(c.x, 0.012 + i * 0.002 + Rustic.sag(c.x / span, c.y / depth, sag_m), c.y))
			k.quad_facing(t * pts[0], t * pts[1], t * pts[2], t * pts[3], tar.lightened(k.rng.randf_range(0.0, 0.08)), basis.y)
	for j in 6:
		var v := 0.3 + j * (depth - 0.6) / 5.0
		var pts := PackedVector3Array()
		for s in 5:
			var u := span * s / 4.0
			pts.append(t * Vector3(u, 0.04 + Rustic.sag(u / span, v / depth, sag_m), v))
		k.tube(pts, 0.022, 4, Rustic.wood(k, Color("5a4a3a")).darkened(0.2), false)
	Rustic.tin_plane(k, t * MeshKit.xf(Vector3(span * 0.45, -0.02, depth * 0.62)), span * 0.4, 1.6, Rustic.RUST, 0.0)
	for i in 7:
		var u := k.rng.randf_range(0.3, span - 0.3)
		var v := k.rng.randf_range(0.3, depth - 0.3)
		k.blob(t * MeshKit.xf(Vector3(u, 0.09 + Rustic.sag(u / span, v / depth, sag_m), v)), Vector3(0.17, 0.09, 0.14), Rustic.STONE.darkened(k.rng.randf_range(0.0, 0.3)), 0, 0.15, true)
	for i in 5:
		var u := k.rng.randf_range(0.2, span - 0.2)
		var v := k.rng.randf_range(0.3, depth - 0.3)
		k.flat(t * MeshKit.xf(Vector3(u, 0.03 + Rustic.sag(u / span, v / depth, sag_m), v)), k.splotch(k.rng.randf_range(0.2, 0.45), 8, 0.4), Rustic.MOSS.darkened(0.2))
	# Torn flaps of tar paper hanging off the front and back eaves.
	k.use(MeshKit.CLOTH)
	for i in 5:
		var edge := 0.0 if i % 2 == 0 else span
		var v := k.rng.randf_range(0.4, depth - 0.4)
		var w := k.rng.randf_range(0.2, 0.45)
		var a := t * Vector3(edge, 0.015, v)
		var b := t * Vector3(edge, 0.015, v + w)
		var out := basis.x * (1.0 if edge > 0.0 else -1.0)
		var drop := Vector3(0, -k.rng.randf_range(0.2, 0.45), 0) + out * 0.05
		k.quad_facing(a, b, b + drop + out * 0.02, a + drop, tar.lightened(0.05), out + Vector3(0, 0.3, 0))
	k.use(MeshKit.SOLID)


## Scavenged repairs: odd boards nailed across rot, a flattened tin patch, a
## hide tacked over a hole, and plastic sheeting on the back wall.
static func _rook_patches(k: MeshKit, f: float) -> void:
	for p: Array in [[Vector3(-1.5, f + 0.5, 1.99), -8.0, 0.9], [Vector3(1.4, f + 1.85, 1.99), 12.0, 1.1], [Vector3(-1.8, f + 1.6, 1.99), 30.0, 0.7]]:
		var t := MeshKit.xf(p[0] as Vector3, Vector3(0, 0, float(p[1])))
		Rustic.board(k, t, Vector3(float(p[2]), 0.16, 0.025), Color("8a7458"))
		Rustic.nails(k, t * MeshKit.xf(Vector3(0, 0, 0.014)), PackedVector3Array([Vector3(-float(p[2]) * 0.45, 0.03, 0), Vector3(float(p[2]) * 0.45, -0.03, 0)]))
	# Tin patch low on the west wall.
	var tin := MeshKit.xf(Vector3(-2.5, f + 0.45, -0.6), Vector3(0, -90, 3))
	k.box(tin, Vector3(0.9, 0.7, 0.01), Rustic.RUST)
	for i in 6:
		k.box(tin * MeshKit.xf(Vector3(-0.38 + i * 0.15, 0, 0.008)), Vector3(0.03, 0.68, 0.01), Rustic.RUST_LIGHT.darkened(0.2))
	Rustic.nails(k, tin * MeshKit.xf(Vector3(0, 0, 0.012)), PackedVector3Array([Vector3(-0.42, 0.32, 0), Vector3(0.42, 0.32, 0), Vector3(-0.42, -0.32, 0), Vector3(0.42, -0.32, 0)]))
	# Hide over a hole on the east wall.
	Rustic.hide(k, MeshKit.xf(Vector3(2.5, f + 0.85, -1.2), Vector3(0, 90, 6)), 0.8, 1.0, Color("5e4a36"))
	# Clouded plastic sheeting across the back wall, held by lath.
	k.use(MeshKit.CLOTH)
	var c := Color("8a8c80")
	for i in 4:
		var x0 := -2.3 + i * 0.6
		var x1 := x0 + 0.6
		var zf := -1.99 - (0.02 if i % 2 == 0 else 0.0)
		k.quad_facing(Vector3(x0, f + 0.3, -1.99), Vector3(x1, f + 0.3, zf), Vector3(x1, f + 1.85, zf), Vector3(x0, f + 1.85, -1.99), c.darkened(0.08 * (i % 2)), Vector3.BACK * -1.0)
	k.use(MeshKit.SOLID)
	for y: float in [f + 0.3, f + 1.85]:
		k.box(MeshKit.xf(Vector3(-1.1, y, -2.02)), Vector3(2.5, 0.04, 0.02), Rustic.wood(k, Color("6a5a48")))


## The doorway: a crude frame, a hide hung as a door flap and pulled aside,
## skulls nailed in a row over it, antlers, crossed long bones, traps, and
## symbols scratched into the boards.
static func _rook_door(k: MeshKit, f: float) -> void:
	var frame := Rustic.wood(k, Color("5a4a3a")).darkened(0.1)
	for sx: float in [-0.62, 0.62]:
		k.cyl_between(Vector3(sx, f, 1.96), Vector3(sx + k.rng.randf_range(-0.03, 0.03), f + 2.2, 1.96), 0.06, 0.055, 6, frame)
	k.cyl_between(Vector3(-0.8, f + 2.17, 1.97), Vector3(0.8, f + 2.2, 1.97), 0.065, 0.06, 6, frame)
	Rustic.board(k, MeshKit.xf(Vector3(0, f + 0.02, 1.9)), Vector3(1.1, 0.05, 0.25), Color("4a3e32"), 0.0)
	# Door flap: a hide rolled up on the left post.
	Rustic.hide(k, MeshKit.xf(Vector3(-0.82, f + 1.35, 2.05), Vector3(0, 0, 4)), 0.5, 1.6, Color("4a3a2a"))
	k.cyl_between(Vector3(-1.08, f + 1.2, 2.07), Vector3(-0.58, f + 1.15, 2.07), 0.01, 0.01, 4, Color("8a7a5a"), false)
	# A row of skulls over the door, snouts down; antlers in the middle.
	for i in 5:
		var x := -1.3 + i * 0.65
		if i == 2:
			continue
		var s := 0.55 + 0.12 * float(i % 2)
		PropsCamp.add_skull(k, MeshKit.xf(Vector3(x, f + 2.32 + 0.05 * float(i % 2), 2.03), Vector3(180, 0, k.rng.randf_range(-12, 12))), s)
		Rustic.nails(k, MeshKit.xf(Vector3(x, f + 2.36, 2.07)), PackedVector3Array([Vector3.ZERO]))
	PropsCamp.add_skull(k, MeshKit.xf(Vector3(0, f + 2.38, 2.05), Vector3(180, 0, 0)), 1.0)
	PropsRemains.add_antlers(k, MeshKit.xf(Vector3(0, f + 2.42, 2.02), Vector3(0, 90, 0), Vector3(0.85, 0.85, 0.85)), Color("b8a888"))
	var bone := Rustic.BONE.darkened(0.12)
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * 1.55, f + 1.2, 2.0)
		PropsRemains.add_bone(k, c + Vector3(-0.25, -0.3, 0), c + Vector3(0.25, 0.3, 0), 0.025, bone)
		PropsRemains.add_bone(k, c + Vector3(0.25, -0.3, 0.01), c + Vector3(-0.25, 0.3, 0.01), 0.025, bone.darkened(0.08))
		Rustic.nails(k, MeshKit.xf(c + Vector3(0, 0, 0.03)), PackedVector3Array([Vector3.ZERO]))
	Rustic.trap(k, Vector3(1.05, f + 1.75, 2.0))
	Rustic.trap(k, Vector3(2.0, f + 1.9, 2.0))
	# Symbols scratched pale into the grey boards, and an eye daubed in old blood.
	var scratch := Color("b8a88a")
	_symbol(k, MeshKit.xf(Vector3(-1.0, f + 1.0, 1.985)), "spiral", 0.18, scratch)
	_symbol(k, MeshKit.xf(Vector3(0.95, f + 0.9, 1.985)), "eye", 0.22, scratch)
	_symbol(k, MeshKit.xf(Vector3(1.85, f + 0.5, 1.985)), "fork", 0.16, scratch)
	_symbol(k, MeshKit.xf(Vector3(-2.0, f + 0.9, 1.985)), "eye", 0.16, scratch.darkened(0.2))
	_symbol(k, MeshKit.xf(Vector3(2.47, f + 1.45, 1.2), Vector3(0, 90, 0)), "eye", 0.3, Color("4a1a14"))
	_symbol(k, MeshKit.xf(Vector3(-2.47, f + 1.75, 0.8), Vector3(0, -90, 0)), "spiral", 0.22, Color("4a1a14"))
	Rustic.scratches(k, MeshKit.xf(Vector3(0.85, f + 1.5, 1.985), Vector3(0, 180, 0)), 2, 0.35, scratch.darkened(0.1))


## A scratched or daubed symbol of `size` on t's XY plane facing +Z: "eye",
## "spiral" or "fork" (a three-pronged mark).
static func _symbol(k: MeshKit, t: Transform3D, kind: String, size: float, color: Color) -> void:
	var lines: Array[PackedVector2Array] = []
	match kind:
		"eye":
			var top := PackedVector2Array()
			var bottom := PackedVector2Array()
			for i in 9:
				var x := lerpf(-1.0, 1.0, i / 8.0)
				top.append(Vector2(x, 0.5 * (1.0 - x * x)))
				bottom.append(Vector2(x, -0.5 * (1.0 - x * x)))
			lines.append(top)
			lines.append(bottom)
			var iris := PackedVector2Array()
			for i in 9:
				var a := TAU * i / 8.0
				iris.append(Vector2(cos(a), sin(a)) * 0.22)
			lines.append(iris)
			for x: float in [-0.6, -0.2, 0.2, 0.6]:
				lines.append(PackedVector2Array([Vector2(x, -0.45 * (1.0 - x * x)), Vector2(x * 1.1, -0.45 * (1.0 - x * x) - 0.45)]))
		"spiral":
			var sp := PackedVector2Array()
			for i in 22:
				var a := i * 0.6
				sp.append(Vector2(cos(a), sin(a)) * (0.06 + i * 0.045))
			lines.append(sp)
		_:
			lines.append(PackedVector2Array([Vector2(0, -1), Vector2(0, 0.6)]))
			lines.append(PackedVector2Array([Vector2(-0.6, 1), Vector2(0, 0.2), Vector2(0.6, 1)]))
			lines.append(PackedVector2Array([Vector2(-0.5, -0.2), Vector2(0.5, -0.2)]))
	for line in lines:
		for i in line.size() - 1:
			var a := Vector3(line[i].x, line[i].y, 0) * size
			var b := Vector3(line[i + 1].x, line[i + 1].y, 0) * size
			var mid := (a + b) * 0.5
			var ang := rad_to_deg(atan2(b.y - a.y, b.x - a.x))
			k.box(t * MeshKit.xf(mid, Vector3(0, 0, ang)), Vector3(a.distance_to(b) + 0.01, maxf(0.012, size * 0.07), 0.005), color)


## Strings of small bones hanging in the doorway, one mesh per strand
## (each hangs from its own pivot so a Sway can swing them).
static func _bone_strand(seed_i: int) -> ArrayMesh:
	var k := MeshKit.new(300 + seed_i)
	var length := k.rng.randf_range(0.7, 1.15)
	k.cyl_between(Vector3.ZERO, Vector3(0, -length, 0), 0.003, 0.003, 3, Color("8a7a5a"), false)
	var y := -0.12
	while y > -length:
		var c := Rustic.BONE.darkened(k.rng.randf_range(0.0, 0.3))
		match k.rng.randi() % 4:
			0:
				k.cyl(MeshKit.xf(Vector3(0, y - 0.03, 0)), 0.03, 0.03, 0.045, 7, c)
				k.box(MeshKit.xf(Vector3(0, y - 0.01, 0)), Vector3(0.1, 0.016, 0.02), c)
			1:
				PropsRemains.add_bone(k, Vector3(0, y, 0), Vector3(0, y - 0.13, 0.005), 0.012, c)
			2:
				k.blob(MeshKit.xf(Vector3(-0.01, y - 0.03, 0)), Vector3(0.016, 0.04, 0.01), c, 0)
				k.blob(MeshKit.xf(Vector3(0.015, y - 0.035, 0)), Vector3(0.016, 0.04, 0.01), c, 0)
			_:
				k.cyl(MeshKit.xf(Vector3(0, y - 0.015, 0)), 0.014, 0.01, 0.03, 5, Rustic.RUST)
		y -= k.rng.randf_range(0.1, 0.17)
	if seed_i % 3 == 1:
		PropsCamp.add_skull(k, MeshKit.xf(Vector3(0, -length - 0.02, 0), Vector3(180, 0, 0)), 0.35)
	return k.commit()


## The bone curtain: a Sway with seven strands hanging inside the lintel.
static func _bone_curtain(f: float) -> Sway:
	var sway := Sway.new()
	sway.name = "BoneCurtain"
	sway.amplitude_deg = 5.0
	sway.speed = 0.35
	for i in 9:
		var pivot := Node3D.new()
		pivot.name = "Strand%d" % i
		pivot.position = Vector3(-0.48 + i * 0.12, f + 2.1, 1.88)
		var key := "rook_strand_%d" % i
		PropKit.add_mesh(pivot, PropKit.mesh(key, func() -> ArrayMesh: return _bone_strand(i)), "Mesh", Transform3D.IDENTITY, false)
		sway.add_child(pivot)
	return sway


static func _rook_interior(k: MeshKit, f: float) -> void:
	# Bunk of poles heaped with furs.
	for x: float in [1.45, 2.3]:
		for z: float in [-1.85, 0.15]:
			k.cyl(MeshKit.xf(Vector3(x, f, z)), 0.05, 0.05, 0.55, 6, Color("5a4634"))
	for x: float in [1.45, 2.3]:
		Rustic.round_log(k, Vector3(x, f + 0.45, -1.9), Vector3(x, f + 0.45, 0.2), 0.05, Color("5a4634"), false)
	k.box(MeshKit.xf(Vector3(1.87, f + 0.5, -0.85)), Vector3(0.85, 0.06, 2.0), Color("4a3a2c"))
	k.blob(MeshKit.xf(Vector3(1.87, f + 0.58, -1.0)), Vector3(0.45, 0.08, 0.9), Color("5e4632"), 1, 0.2)
	k.blob(MeshKit.xf(Vector3(1.8, f + 0.63, -0.5), Vector3(0, 20, 0)), Vector3(0.4, 0.06, 0.5), Color("3a2e24"), 1, 0.25)
	k.blob(MeshKit.xf(Vector3(1.9, f + 0.64, 0.0)), Vector3(0.25, 0.07, 0.14), Color("6a5e4a"), 1)
	# Barrel stove on a stone pad.
	k.box(MeshKit.xf(Vector3(-1.95, f + 0.04, -1.45)), Vector3(0.9, 0.08, 1.0), Rustic.STONE.darkened(0.3))
	var stove := MeshKit.xf(Vector3(-1.95, f + 0.42, -1.45), Vector3(90, 0, 0))
	k.cyl(stove * MeshKit.xf(Vector3(0, -0.4, 0)), 0.28, 0.28, 0.8, 12, Rustic.IRON, true, true)
	for z: float in [-0.3, 0.3]:
		k.band(MeshKit.xf(Vector3(-1.95, f + 0.42, -1.45 + z), Vector3(90, 0, 0)), 0.285, 0.03, 12, Rustic.RUST.darkened(0.3))
	for sx: float in [-0.2, 0.2]:
		for z: float in [-0.3, 0.3]:
			k.cyl_between(Vector3(-1.95 + sx, f + 0.08, -1.45 + z), Vector3(-1.95 + sx * 1.1, f + 0.2, -1.45 + z), 0.02, 0.02, 4, Rustic.IRON)
	k.use(MeshKit.GLOW).box(MeshKit.xf(Vector3(-1.95, f + 0.38, -1.04)), Vector3(0.16, 0.1, 0.02), Color("ff6a22"))
	k.use(MeshKit.SOLID)
	k.box(MeshKit.xf(Vector3(-1.95, f + 0.38, -1.03)), Vector3(0.2, 0.025, 0.02), Rustic.IRON)
	_shelves(k, MeshKit.xf(Vector3(-2.25, f, 0.6), Vector3(0, 90, 0)), 1.2, 1.6)
	for i in 5:
		var p := Vector3(-2.3, f + 0.47 + (i % 3) * 0.5, 0.25 + i * 0.15)
		k.cyl(MeshKit.xf(p), 0.045, 0.045, 0.14, 8, Color(0.5, 0.48, 0.36).darkened(k.rng.randf_range(0.0, 0.4)))
		k.cyl(MeshKit.xf(p + Vector3(0, 0.035, 0)), 0.03, 0.03, 0.06, 8, Color("6a3a22").darkened(k.rng.randf_range(0.0, 0.5)))
	# Herbs, a skinned rabbit and bones hanging from the rafters.
	for i in 8:
		var p := Vector3(-1.4 + i * 0.32, f + 1.92, -0.3 + (i % 2) * 0.35)
		k.cyl_between(p + Vector3(0, 0.3, 0), p, 0.004, 0.004, 3, Color("8a7a5a"), false)
		match i % 4:
			0, 2:
				k.blob(MeshKit.xf(p + Vector3(0, -0.12, 0)), Vector3(0.06, 0.14, 0.06), Color("4e5a2e").lerp(Color("6a5232"), (i % 3) / 2.0), 0, 0.3)
			1:
				PropsRemains.add_bone(k, p, p + Vector3(0, -0.3, 0.02), 0.014, Rustic.BONE.darkened(0.2))
			_:
				k.blob(MeshKit.xf(p + Vector3(0, -0.2, 0)), Vector3(0.06, 0.2, 0.05), Color("7a3a2e"), 1, 0.15)
	table(k, Vector3(-0.2, f, -1.4), Vector3(0.9, 0.72, 0.6), Color("5a4634"))
	k.blob(MeshKit.xf(Vector3(-0.3, f + 0.76, -1.4)), Vector3(0.12, 0.04, 0.09), Color("ddd2b6"), 1)
	PropsCamp.add_skull(k, MeshKit.xf(Vector3(0.05, f + 0.78, -1.5), Vector3(90, 60, 0)), 0.45)
	k.cyl(MeshKit.xf(Vector3(-0.55, f + 0.72, -1.3)), 0.03, 0.025, 0.1, 8, Color("d8c8a0"))
	k.use(MeshKit.GLOW).blob(MeshKit.xf(Vector3(-0.55, f + 0.84, -1.3)), Vector3(0.008, 0.018, 0.008), Color("ffb060"), 0)
	k.use(MeshKit.SOLID)
	# Tally marks scratched by the bunk; a dark stain on the floor.
	Rustic.tally(k, MeshKit.xf(Vector3(2.37, f + 1.2, -1.6), Vector3(0, -90, 0)), 33, Color("b8a88a"))
	k.flat(MeshKit.xf(Vector3(0.4, f + 0.003, 0.4)), k.splotch(0.45, 10, 0.4), Color("2a1a14"))
	Rustic.cobweb(k, Vector3(2.38, f + 1.98, -1.88), Vector3(1.8, f + 2.0, -1.88), Vector3(2.38, f + 1.5, -1.88))
	Rustic.cobweb(k, Vector3(-2.38, f + 2.3, 1.88), Vector3(-1.9, f + 2.35, 1.88), Vector3(-2.38, f + 1.9, 1.88))


static func _rook_yard(k: MeshKit) -> void:
	Rustic.woodpile(k, MeshKit.xf(Vector3(-2.95, 0, 0.0), Vector3(0, 90, 0)), 3.2, 8, 0.6)
	Rustic.chopping_block(k, Vector3(-2.2, 0, 3.2))
	# A heap of bones and shed antlers by the corner, a gut bucket.
	var bone := Rustic.BONE.darkened(0.15)
	for i in 14:
		var c := Vector3(2.95 + k.rng.randf_range(-0.5, 0.5), 0.05, 1.3 + k.rng.randf_range(-0.5, 0.5))
		var d := Vector3(k.rng.randf_range(-1, 1), k.rng.randf_range(0.0, 0.3), k.rng.randf_range(-1, 1)).normalized() * k.rng.randf_range(0.15, 0.3)
		PropsRemains.add_bone(k, c - d, c + d, 0.02, bone.darkened(k.rng.randf_range(0.0, 0.3)))
	PropsRemains.add_antlers(k, MeshKit.xf(Vector3(3.1, 0.1, 1.0), Vector3(80, 30, 0), Vector3(0.7, 0.7, 0.7)), Color("a8987a"))
	PropsCamp.add_skull(k, MeshKit.xf(Vector3(2.7, 0.08, 1.55), Vector3(80, -20, 0)), 0.8)
	k.cyl(MeshKit.xf(Vector3(3.4, 0, 1.8)), 0.17, 0.15, 0.35, 10, Rustic.RUST, true, true)
	k.cyl(MeshKit.xf(Vector3(3.4, 0.3, 1.8)), 0.15, 0.15, 0.01, 10, Color("2a0e0a"))
	# Two drying racks with stretched hides and fish.
	for rack: Vector3 in [Vector3(4.0, 0, 2.9), Vector3(-4.5, 0, 0.9)]:
		var along := Vector3.RIGHT if rack.x > 0 else Vector3.BACK
		var e0 := rack - along * 1.0
		var e1 := rack + along * 1.0
		var pole := Rustic.wood(k, Color("5a4634"))
		for e: Vector3 in [e0, e1]:
			var side := along.cross(Vector3.UP) * 0.35
			k.cyl_between(e + side, e + Vector3(0, 1.75, 0), 0.04, 0.03, 6, pole)
			k.cyl_between(e - side, e + Vector3(0, 1.75, 0), 0.04, 0.03, 6, pole)
			k.cyl_between(e + Vector3(0, 1.6, 0), e + Vector3(0, 1.9, 0) + side * 0.4, 0.02, 0.015, 4, pole, false)
		k.cyl_between(e0 + Vector3(0, 1.7, 0), e1 + Vector3(0, 1.7, 0), 0.035, 0.035, 6, pole.darkened(0.1))
		var mid := rack + Vector3(0, 1.7, 0)
		var facing := Basis.looking_at(along.cross(Vector3.UP), Vector3.UP)
		Rustic.hide(k, Transform3D(facing, mid - along * 0.35 + Vector3(0, -0.55, 0)), 0.7, 1.0, Color("6a523a"))
		for i in 4:
			var p := mid + along * (0.2 + i * 0.18)
			k.cyl_between(p, p + Vector3(0, -0.15, 0), 0.004, 0.004, 3, Color("8a7a5a"), false)
			k.blob(MeshKit.xf(p + Vector3(0, -0.32, 0)), Vector3(0.05, 0.18, 0.025), Color("6a6248"), 1)
	# Skulls on stakes either side of the path.
	for p: Vector3 in [Vector3(-1.3, 0, 4.0), Vector3(1.5, 0, 4.4)]:
		k.cyl_between(p, p + Vector3(k.rng.randf_range(-0.08, 0.08), 1.35, 0), 0.03, 0.022, 5, Rustic.wood(k, Color("5a4634")))
		PropsCamp.add_skull(k, MeshKit.xf(p + Vector3(0, 1.45, 0), Vector3(-30, k.rng.randf_range(-30, 30), 0)), 0.7)
		for i in 3:
			k.cyl_between(p + Vector3(0, 1.2, 0), p + Vector3(k.rng.randf_range(-0.1, 0.1), 0.7 - i * 0.12, k.rng.randf_range(-0.1, 0.1)), 0.003, 0.003, 3, Color("6a5a40"), false)
			k.blob(MeshKit.xf(p + Vector3(k.rng.randf_range(-0.1, 0.1), 0.66 - i * 0.12, 0.05)), Vector3(0.012, 0.03, 0.01), Rustic.BONE, 0)


## A wall of rough vertical planks from `a` to `b` on the floor, height h0 at
## a rising to h1 at b. `holes` are openings [u0, u1, y0, y1], u measured
## from the wall's middle and y from its foot. Boards are weathered grey,
## darker and rotting low down, some split short or missing over the dark
## backing, with two rails across.
static func _plank_wall(k: MeshKit, a: Vector3, b: Vector3, h0: float, h1: float, color: Color, holes: Array) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var normal := dir.cross(Vector3.UP)
	var yaw := rad_to_deg(atan2(-dir.z, dir.x))
	var count := int(length / 0.2)
	k.box(MeshKit.xf((a + b) * 0.5 + Vector3(0, minf(h0, h1) * 0.5, 0) - normal * 0.03, Vector3(0, yaw, 0)), Vector3(length, minf(h0, h1) - 0.1, 0.02), Color("14110e"))
	for i in count:
		var u := (i + 0.5) * length / count
		var along := u - length * 0.5
		var h := lerpf(h0, h1, u / length) + k.rng.randf_range(-0.06, 0.04)
		var spans: Array = [[0.0, h]]
		for hole: Array in holes:
			if along > float(hole[0]) - 0.1 and along < float(hole[1]) + 0.1:
				spans = [[0.0, float(hole[2])], [float(hole[3]), h]]
		if k.rng.randf() < 0.07:
			spans = [[k.rng.randf_range(0.4, 0.9), h]]
		var w := length / count - k.rng.randf_range(0.012, 0.04)
		for sp: Array in spans:
			var y0: float = sp[0]
			var y1: float = sp[1]
			if y1 - y0 < 0.05:
				continue
			var p := a + dir * u + Vector3(0, (y0 + y1) * 0.5, 0) + normal * k.rng.randf_range(-0.012, 0.012)
			var c := Rustic.wood(k, color, (y0 + y1) * 0.5 - 0.6)
			k.box(MeshKit.xf(p, Vector3(0, yaw, k.rng.randf_range(-1.2, 1.2))), Vector3(w, y1 - y0, 0.045), c)
			if y0 < 0.1 and k.rng.randf() < 0.5:
				k.box(MeshKit.xf(a + dir * u + Vector3(0, 0.12, 0) + normal * 0.024, Vector3(0, yaw, 0)), Vector3(w * 0.9, 0.24, 0.004), Rustic.ROT)
	for y: float in [0.45, minf(h0, h1) - 0.4]:
		k.box(MeshKit.xf(a.lerp(b, 0.5) + Vector3(0, y, 0) - normal * 0.045, Vector3(0, yaw, 0)), Vector3(length, 0.1, 0.04), color.darkened(0.35))


# --- log cabin shell ---------------------------------------------------------

const LOG_R := 0.135
const LOG_STEP := 0.27
## How far log ends run past the corners (saddle notches).
const LOG_OVERHANG := 0.42


## Log walls with door and window openings, chinking, gables with purlins, a
## sagging roof, plank floor, stone piers and the stone chimney, for a cabin
## built with its door on +Z.
static func _log_cabin(k: MeshKit, s: CabinSpec) -> void:
	var top := s.floor_y + s.wall_h
	_footing(k, s)
	_floor(k, s)
	for wall in 4:
		var y := s.floor_y - 0.06 + (0.0 if wall < 2 else LOG_STEP * 0.5)
		while y < top:
			_log_course(k, s, wall, y, y + LOG_STEP < top)
			y += LOG_STEP
	_gables(k, s, top)
	_roof(k, s, top)
	_chimney(k, s, top)
	for i in s.windows.size():
		var w: Array = s.windows[i]
		_window(k, s, int(w[0]), float(w[1]), float(w[2]), i == s.broken_window)
	_door_frame(k, s)


## Stone piers under the sill logs, with a dark crawlspace behind them.
static func _footing(k: MeshKit, s: CabinSpec) -> void:
	k.box_span(Transform3D.IDENTITY, Vector3(-s.hx + 0.5, -0.8, -s.hz + 0.5), Vector3(s.hx - 0.5, s.floor_y - 0.16, s.hz - 0.5), Color("14110e"))
	for wall in 4:
		var along_x := wall < 2
		var half := (s.hx if along_x else s.hz) - LOG_R
		var plane := ((s.hz if along_x else s.hx) - LOG_R) * (1.0 if wall % 2 == 0 else -1.0)
		var sill := s.floor_y - 0.06 + (0.0 if along_x else LOG_STEP * 0.5) - LOG_R
		var n := ceili(half * 2.0 / 1.7)
		for i in n + 1:
			var u := -half + i * half * 2.0 / n
			Rustic.stone_pier(k, Vector3(u, 0, plane) if along_x else Vector3(plane, 0, u), sill + 0.02)


static func _floor(k: MeshKit, s: CabinSpec) -> void:
	var boards := int((s.hx * 2.0 - 0.3) / 0.2)
	for i in boards:
		var x := -s.hx + 0.15 + (i + 0.5) * 0.2
		var worn := 1.0 - absf(x) / s.hx
		var c := s.floor_color.lerp(Rustic.SILVER, k.rng.randf_range(0.0, 0.25)).darkened(k.rng.randf_range(0.0, 0.15) + worn * 0.08)
		k.box(MeshKit.xf(Vector3(x, s.floor_y - 0.03, 0)), Vector3(0.188, 0.06, s.hz * 2.0 - 0.3), c)
	k.box_span(Transform3D.IDENTITY, Vector3(-s.hx + 0.15, s.floor_y - 0.12, -s.hz + 0.15), Vector3(s.hx - 0.15, s.floor_y - 0.06, s.hz - 0.15), Color("2a221a"))
	for i in 6:
		var p := Vector3(k.rng.randf_range(-s.hx + 0.6, s.hx - 0.6), s.floor_y + 0.002, k.rng.randf_range(-s.hz + 0.6, s.hz - 0.6))
		k.flat(MeshKit.xf(p), k.splotch(k.rng.randf_range(0.15, 0.4), 8), s.floor_color.darkened(0.3))


## Openings in a course at height y on a wall: [[u0, u1], ...] sorted.
static func _course_gaps(s: CabinSpec, wall: int, y: float) -> Array:
	var gaps: Array = []
	if wall == 0 and y < s.floor_y + s.door_h + LOG_R * 0.5:
		gaps.append([-s.door_half - 0.05, s.door_half + 0.05])
	for w: Array in s.windows:
		if int(w[0]) == wall and y > s.floor_y + 0.95 - LOG_R * 0.6 and y < s.floor_y + 1.95 + LOG_R * 0.6:
			gaps.append([float(w[1]) - float(w[2]) - 0.05, float(w[1]) + float(w[2]) + 0.05])
	gaps.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	return gaps


## One course of logs along a wall, split around the door and windows, its
## ends running out past the corners, with chinking above it.
## Walls: 0 = +Z (door), 1 = -Z, 2 = +X, 3 = -X.
static func _log_course(k: MeshKit, s: CabinSpec, wall: int, y: float, chink: bool) -> void:
	var along_x := wall < 2
	var inner := s.hx if along_x else s.hz
	var side := 1.0 if wall % 2 == 0 else -1.0
	var plane := side * ((s.hz if along_x else s.hx) - LOG_R)
	var gaps := _course_gaps(s, wall, y)
	var r := LOG_R * k.rng.randf_range(0.92, 1.08)
	var col := Rustic.wood(k, s.log_color, y)
	var start := -inner - LOG_OVERHANG + k.rng.randf_range(-0.08, 0.08)
	var finish := inner + LOG_OVERHANG + k.rng.randf_range(-0.08, 0.08)
	for g: Array in gaps:
		_log_piece(k, along_x, plane, y, start, float(g[0]), r, col)
		start = float(g[1])
	_log_piece(k, along_x, plane, y, start, finish, r, col)
	if chink:
		_chinking(k, s, along_x, plane, y + LOG_STEP * 0.5, _course_gaps(s, wall, y + LOG_STEP * 0.5), inner)
	if y < s.floor_y + 0.45 and k.rng.randf() < 0.5:
		var u := k.rng.randf_range(-inner + 0.5, inner - 0.5)
		var p := Vector3(u, y, plane + side * r * 0.75) if along_x else Vector3(plane + side * r * 0.75, y, u)
		k.blob(MeshKit.xf(p), Vector3(0.16, 0.08, 0.16), Rustic.ROT, 1, 0.3, true)
		if k.rng.randf() < 0.4:
			var out := Vector3(0, 0, side) if along_x else Vector3(side, 0, 0)
			k.cyl(MeshKit.xf(p + out * 0.06 + Vector3(0, 0.05, 0)), 0.07, 0.06, 0.025, 8, Color("c8b48e"))


static func _log_piece(k: MeshKit, along_x: bool, plane: float, y: float, u0: float, u1: float, r: float, col: Color) -> void:
	if u1 - u0 < 0.05:
		return
	var a := Vector3(u0, y, plane) if along_x else Vector3(plane, y, u0)
	var b := Vector3(u1, y, plane) if along_x else Vector3(plane, y, u1)
	Rustic.round_log(k, a, b, r, col)


## Pale chinking in the seam between two courses, skipping the openings.
static func _chinking(k: MeshKit, s: CabinSpec, along_x: bool, plane: float, y: float, gaps: Array, inner: float) -> void:
	var start := -inner + LOG_R
	var spans: Array = []
	for g: Array in gaps:
		spans.append([start, float(g[0])])
		start = float(g[1])
	spans.append([start, inner - LOG_R])
	for sp: Array in spans:
		var u0: float = sp[0]
		var u1: float = sp[1]
		if u1 - u0 < 0.1:
			continue
		var c := Rustic.CHINK.darkened(k.rng.randf_range(0.0, 0.2))
		var mid := (u0 + u1) * 0.5
		var size := Vector3(u1 - u0, 0.055, 0.175) if along_x else Vector3(0.175, 0.055, u1 - u0)
		k.box(MeshKit.xf(Vector3(mid, y, plane) if along_x else Vector3(plane, y, mid)), size, c)


## Gable ends on the ±Z walls: shortening logs up to the ridge, backed with
## boards.
static func _gables(k: MeshKit, s: CabinSpec, top: float) -> void:
	for side: float in [1.0, -1.0]:
		var y := top + 0.04
		while y < top + s.rise - 0.15:
			var half := s.hx * (1.0 - (y - top + LOG_R) / s.rise)
			if half > 0.2:
				_log_piece(k, true, side * (s.hz - LOG_R), y, -half, half, LOG_R, Rustic.wood(k, s.log_color))
			y += LOG_STEP
		var tri := PackedVector2Array([Vector2(-s.hx, 0), Vector2(s.hx, 0), Vector2(0, s.rise)])
		k.prism(MeshKit.xf(Vector3(0, top, side * (s.hz - LOG_R))), tri, 0.12, s.log_color.darkened(0.35))


## The roof: purlin logs running past the gables, a sagging deck, shakes or
## rusting tin, ridge cap, fascia and barge boards, tie beams inside.
static func _roof(k: MeshKit, s: CabinSpec, top: float) -> void:
	var over := 0.6
	var theta := atan2(s.rise, s.hx)
	var span := (s.hx + over) / cos(theta)
	var depth := (s.hz + over) * 2.0
	var ridge := top + s.rise
	for side: float in [-1.0, 1.0]:
		var up_slope := Vector3(-side * cos(theta), sin(theta), 0)
		var normal := Vector3(side * sin(theta), cos(theta), 0)
		var basis := Basis(up_slope, normal, up_slope.cross(normal))
		var eave := Vector3(side * (s.hx + over), ridge - tan(theta) * (s.hx + over), 0) - basis.z * depth * 0.5
		var t := Transform3D(basis, eave + normal * 0.1)
		_roof_deck(k, t, span, depth, s.roof_under, s.sag)
		if s.shakes:
			Rustic.shake_plane(k, t, span, depth, s.roof_color, s.sag, 0.03)
		else:
			Rustic.tin_plane(k, t, span, depth, s.roof_color, s.sag)
		for f: float in [0.22, 0.58]:
			var p := t * Vector3(span * f, -0.08 - LOG_R, 0)
			Rustic.round_log(k, p, p + basis.z * depth, LOG_R * 0.9, Rustic.wood(k, s.log_color))
		k.box(t * MeshKit.xf(Vector3(0.02, -0.04, depth * 0.5)), Vector3(0.04, 0.18, depth), Rustic.wood(k, s.log_color).darkened(0.2))
		for v: float in [0.0, depth]:
			k.box(t * MeshKit.xf(Vector3(span * 0.5, -0.03, v)), Vector3(span, 0.2, 0.04), Rustic.wood(k, s.log_color).darkened(0.2))
		k.box(t * MeshKit.xf(Vector3(span - 0.12, 0.09, depth * 0.5), Vector3(0, 0, 4)), Vector3(0.3, 0.025, depth + 0.04), s.roof_color.darkened(0.3))
	Rustic.round_log(k, Vector3(0, ridge - 0.1, -s.hz - over), Vector3(0, ridge - 0.1, s.hz + over), LOG_R * 1.1, Rustic.wood(k, s.log_color))
	for i in 3:
		var z := -s.hz + 1.0 + i * (s.hz * 2.0 - 2.0) / 2.0
		Rustic.round_log(k, Vector3(-s.hx + 0.1, top + 0.02, z), Vector3(s.hx - 0.1, top + 0.02, z), 0.1, Rustic.wood(k, s.log_color), false)


## The underside of a roof plane: a deck that sags between the gables, seen
## from inside (frame as Rustic.shake_plane).
static func _roof_deck(k: MeshKit, t: Transform3D, span: float, depth: float, color: Color, sag_m: float) -> void:
	var nu := 4
	var nv := 8
	for i in nu:
		for j in nv:
			var pts: Array[Vector3] = []
			for c: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var u := c.x / nu
				var v := c.y / nv
				pts.append(Vector3(u * span, Rustic.sag(u, v, sag_m), v * depth))
			var col := color.darkened(0.05 * ((i + j) % 2))
			k.quad_facing(t * pts[0], t * pts[1], t * pts[2], t * pts[3], col, t.basis.y)
			var off := Vector3(0, -0.06, 0)
			k.quad_facing(t * (pts[0] + off), t * (pts[1] + off), t * (pts[2] + off), t * (pts[3] + off), col.darkened(0.1), -t.basis.y)


## Stone chimney outside the +X wall, sooty at the top.
static func _chimney(k: MeshKit, s: CabinSpec, top: float) -> void:
	var x0 := s.hx - 0.05
	var height := top + s.rise + 0.35
	var c := Vector3(x0 + 0.45, 0, s.chimney_z)
	k.box_span(Transform3D.IDENTITY, Vector3(x0, -0.8, c.z - 0.5), Vector3(x0 + 0.9, top - 0.2, c.z + 0.5), STONE)
	k.box_span(Transform3D.IDENTITY, Vector3(x0 + 0.1, top - 0.2, c.z - 0.33), Vector3(x0 + 0.75, height, c.z + 0.33), STONE)
	k.box_span(Transform3D.IDENTITY, Vector3(x0 + 0.05, height, c.z - 0.38), Vector3(x0 + 0.8, height + 0.1, c.z + 0.38), STONE_DARK)
	k.box_span(Transform3D.IDENTITY, Vector3(x0 + 0.25, height + 0.05, c.z - 0.18), Vector3(x0 + 0.6, height + 0.11, c.z + 0.18), Color("0e0c0a"))
	k.box_span(Transform3D.IDENTITY, Vector3(x0 + 0.09, height - 0.5, c.z - 0.34), Vector3(x0 + 0.76, height - 0.01, c.z + 0.34), Color("3a3632"))
	for i in 90:
		var y := k.rng.randf_range(0.0, height - 0.3)
		var narrow := y > top - 0.2
		var hw := 0.33 if narrow else 0.5
		var out := x0 + (0.75 if narrow else 0.9) + 0.01
		var size := Vector3(0.05, k.rng.randf_range(0.1, 0.2), k.rng.randf_range(0.16, 0.3))
		var col := STONE.lerp(Color("a49a88") if i % 3 == 0 else STONE_DARK, k.rng.randf_range(0.0, 0.6))
		if y > height - 0.6:
			col = col.darkened(0.45)
		match i % 3:
			0:
				k.blob(MeshKit.xf(Vector3(out, y, c.z + k.rng.randf_range(-hw + 0.12, hw - 0.12))), size * 0.6, col, 0, 0.15, true)
			1:
				k.blob(MeshKit.xf(Vector3(k.rng.randf_range(x0 + 0.15, out - 0.15), y, c.z + hw + 0.01), Vector3(0, 90, 0)), size * 0.6, col, 0, 0.15, true)
			_:
				k.blob(MeshKit.xf(Vector3(k.rng.randf_range(x0 + 0.15, out - 0.15), y, c.z - hw - 0.01), Vector3(0, 90, 0)), size * 0.6, col, 0, 0.15, true)
	k.blob(MeshKit.xf(Vector3(x0 + 0.5, 0.05, c.z)), Vector3(0.7, 0.12, 0.7), Rustic.MOSS, 1, 0.3, true)


## Window: the opening cut in the logs gets a weathered frame, sill and dirty
## panes (Rustic.window), with curtains inside when the cabin has them.
static func _window(k: MeshKit, s: CabinSpec, wall: int, center: float, half: float, broken: bool) -> void:
	var along_x := wall < 2
	var side := 1.0 if wall % 2 == 0 else -1.0
	var plane := side * ((s.hz if along_x else s.hx) - LOG_R)
	var pos := Vector3(center, s.floor_y + 0.95, plane) if along_x else Vector3(plane, s.floor_y + 0.95, center)
	var yaw := (0.0 if side > 0.0 else 180.0) if along_x else (90.0 if side > 0.0 else -90.0)
	var t := MeshKit.xf(pos, Vector3(0, yaw, 0))
	Rustic.window(k, t, half, 1.0, 0.34, s.trim_color, broken, k.rng.randf() < 0.6)
	if s.curtains.a > 0.0:
		k.use(MeshKit.CLOTH)
		for sx: float in [-1.0, 1.0]:
			var x0 := sx * half
			var x1 := sx * (half - 0.28)
			for f in 3:
				var xa := lerpf(x0, x1, f / 3.0)
				var xb := lerpf(x0, x1, (f + 1) / 3.0)
				var za := -0.2 - (0.03 if f % 2 == 0 else 0.0)
				var zb := -0.2 - (0.0 if f % 2 == 0 else 0.03)
				k.quad_facing(t * Vector3(xa, -0.05, za), t * Vector3(xb, -0.05, zb), t * Vector3(xb, 1.08, zb), t * Vector3(xa, 1.08, za),
					s.curtains.darkened(0.06 * f), -t.basis.z)
		k.use(MeshKit.SOLID)
		k.cyl_between(t * Vector3(-half - 0.1, 1.1, -0.2), t * Vector3(half + 0.1, 1.1, -0.2), 0.012, 0.012, 5, Rustic.IRON)


## Heavy hewn jambs, lintel and a worn threshold around the door.
static func _door_frame(k: MeshKit, s: CabinSpec) -> void:
	var c := Rustic.wood(k, s.log_color).darkened(0.1)
	for sx: float in [-1.0, 1.0]:
		k.box(MeshKit.xf(Vector3(sx * (s.door_half + 0.06), s.floor_y + s.door_h * 0.5, s.hz - LOG_R)), Vector3(0.12, s.door_h + 0.04, 0.32), c)
	k.box(MeshKit.xf(Vector3(0, s.floor_y + s.door_h + 0.07, s.hz - LOG_R)), Vector3(s.door_half * 2 + 0.36, 0.16, 0.34), c.darkened(0.05))
	k.box(MeshKit.xf(Vector3(0, s.floor_y + 0.01, s.hz - LOG_R)), Vector3(s.door_half * 2, 0.04, 0.34), c.darkened(0.2))


## Porch on +Z: weathered deck boards worn grey down the middle, stone
## piers, log posts with knee braces, railings on three sides (open at the
## steps) and a sagging shed roof.
static func _porch(k: MeshKit, s: CabinSpec) -> void:
	var z0 := s.hz
	var z1 := s.hz + s.porch_depth
	var w := s.porch_half
	var f := s.floor_y
	var boards := int(w * 2.0 / 0.16)
	for i in boards:
		var x := -w + (i + 0.5) * w * 2.0 / boards
		var worn := clampf(1.0 - absf(x) / 1.0, 0.0, 1.0)
		var c := Rustic.wood(k, Color("8a6a48"), 2.0).lerp(Rustic.SILVER, worn * 0.4)
		k.box(MeshKit.xf(Vector3(x, f - 0.03, (z0 + z1) * 0.5), Vector3(0, 0, k.rng.randf_range(-0.6, 0.6))),
			Vector3(w * 2.0 / boards - 0.018, 0.05, z1 - z0 + k.rng.randf_range(-0.04, 0.02)), c)
	k.box_span(Transform3D.IDENTITY, Vector3(-w + 0.3, -0.7, z0), Vector3(w - 0.3, f - 0.1, z1 - 0.3), Color("14110e"))
	Rustic.round_log(k, Vector3(-w - 0.15, f - 0.14, z1 - 0.08), Vector3(w + 0.15, f - 0.14, z1 - 0.08), 0.11, Rustic.wood(k, s.log_color))
	for x: float in [-w + 0.1, 0.0, w - 0.1]:
		Rustic.stone_pier(k, Vector3(x, 0, z1 - 0.1), f - 0.25)
	var roof_lo := s.floor_y + s.wall_h - 0.55
	var post_c := Rustic.wood(k, s.log_color)
	for sx: float in [-1.0, 1.0]:
		var foot := Vector3(sx * (w - 0.1), f, z1 - 0.1)
		Rustic.round_log(k, foot, foot + Vector3(0, roof_lo - f, 0), 0.085, post_c)
		k.cyl_between(foot + Vector3(-sx * 0.02, roof_lo - f - 0.5, 0), foot + Vector3(-sx * 0.5, roof_lo - f - 0.02, 0), 0.04, 0.04, 6, post_c.darkened(0.1))
		_railing(k, Vector3(sx * (w - 0.1), f, z1 - 0.1), Vector3(sx * (w - 0.1), f, z0 + 0.05))
		_railing(k, Vector3(sx * (w - 0.1), f, z1 - 0.1), Vector3(sx * 0.85, f, z1 - 0.1))
	Rustic.round_log(k, Vector3(-w - 0.3, roof_lo - 0.08, z1 - 0.1), Vector3(w + 0.3, roof_lo - 0.08, z1 - 0.1), 0.1, post_c.darkened(0.08))
	_porch_roof(k, s, roof_lo, z0, z1)


## A shed roof from the cabin wall down over the porch beam.
static func _porch_roof(k: MeshKit, s: CabinSpec, roof_lo: float, z0: float, z1: float) -> void:
	var w := s.porch_half
	var hi := Vector3(0, s.floor_y + s.wall_h + 0.2, z0 - 0.1)
	var lo := Vector3(0, roof_lo + 0.04, z1 + 0.35)
	var up_slope := (hi - lo).normalized()
	var normal := Vector3(0, -up_slope.z, up_slope.y)
	var basis := Basis(up_slope, normal, up_slope.cross(normal))
	var t := Transform3D(basis, lo + Vector3(-(w + 0.3), 0, 0) + normal * 0.06)
	var span := lo.distance_to(hi)
	_roof_deck(k, t, span, (w + 0.3) * 2.0, s.roof_under, s.sag * 0.6)
	if s.shakes:
		Rustic.shake_plane(k, t, span, (w + 0.3) * 2.0, s.roof_color, s.sag * 0.6, 0.05)
	else:
		Rustic.tin_plane(k, t, span, (w + 0.3) * 2.0, s.roof_color, s.sag * 0.6)


## A porch railing from a to b (deck level): top rail and balusters.
static func _railing(k: MeshKit, a: Vector3, b: Vector3) -> void:
	var c := Rustic.wood(k, Color("7a5e42"))
	k.cyl_between(a + Vector3(0, 0.92, 0), b + Vector3(0, 0.92, 0), 0.045, 0.04, 6, c)
	k.cyl_between(a + Vector3(0, 0.45, 0), b + Vector3(0, 0.45, 0), 0.03, 0.03, 5, c.darkened(0.1))
	var n := int(a.distance_to(b) / 0.3)
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / (n + 1))
		if k.rng.randf() < 0.12:
			k.cyl_between(p + Vector3(0, 0.0, 0), p + Vector3(0.1, 0.4, 0.05), 0.022, 0.02, 5, c.darkened(0.2))
			continue
		k.cyl_between(p, p + Vector3(k.rng.randf_range(-0.02, 0.02), 0.92, 0), 0.022, 0.022, 5, Rustic.wood(k, Color("7a5e42")))


## Worn steps down from the porch on stringers.
static func _porch_steps(k: MeshKit, s: CabinSpec) -> void:
	var z1 := s.hz + s.porch_depth
	var n := 3
	for i in n:
		var h := s.floor_y * (n - i) / (n + 1.0)
		var z := z1 + i * 0.3 + 0.15
		k.box(MeshKit.xf(Vector3(0, h - 0.025, z), Vector3(k.rng.randf_range(-1.0, 1.0), 0, 0)), Vector3(1.6, 0.05, 0.3), Rustic.wood(k, Color("7a5e42"), h))
		k.box(MeshKit.xf(Vector3(0, h + 0.001, z - 0.02)), Vector3(0.6, 0.002, 0.2), Rustic.SILVER.darkened(0.15))
	for sx: float in [-0.78, 0.78]:
		var top := Vector3(sx, s.floor_y - 0.05, z1)
		var bottom := Vector3(sx, -0.05, z1 + n * 0.3 + 0.2)
		k.box(Transform3D(Basis.looking_at(bottom - top, Vector3.UP), (top + bottom) * 0.5), Vector3(0.05, 0.22, top.distance_to(bottom)), Rustic.wood(k, Color("6a5038"), 0.3))
	Rustic.stone_pier(k, Vector3(0, 0, z1 + n * 0.3 + 0.1), 0.04)


## Colliders for a log cabin: floor, walls with the door gap, porch with
## gentle ramps on its open sides, steps and chimney.
static func _cabin_colliders(root: Node3D, s: CabinSpec) -> void:
	var f := s.floor_y
	var top := f + s.wall_h
	var floor_body := PropKit.body(root, "Floor", "wood")
	PropKit.box_span(floor_body, Vector3(-s.hx, -0.8, -s.hz), Vector3(s.hx, f, s.hz))
	var porch := ConvexPolygonShape3D.new()
	var z0 := s.hz
	var z1 := s.hz + s.porch_depth
	var w := s.porch_half
	porch.points = PackedVector3Array([
		Vector3(-w, f, z0), Vector3(w, f, z0), Vector3(w, f, z1), Vector3(-w, f, z1),
		Vector3(-w - 1.2, -0.3, z0), Vector3(w + 1.2, -0.3, z0), Vector3(w + 1.2, -0.3, z1 + 1.2), Vector3(-w - 1.2, -0.3, z1 + 1.2)])
	var cs := CollisionShape3D.new()
	cs.shape = porch
	floor_body.add_child(cs)
	var walls := PropKit.body(root, "Walls")
	var t := 0.32
	PropKit.box_span(walls, Vector3(-s.hx, f, -s.hz), Vector3(s.hx, top, -s.hz + t))
	PropKit.box_span(walls, Vector3(-s.hx, f, -s.hz), Vector3(-s.hx + t, top, s.hz))
	PropKit.box_span(walls, Vector3(s.hx - t, f, -s.hz), Vector3(s.hx, top, s.hz))
	PropKit.box_span(walls, Vector3(-s.hx, f, s.hz - t), Vector3(-s.door_half, top, s.hz))
	PropKit.box_span(walls, Vector3(s.door_half, f, s.hz - t), Vector3(s.hx, top, s.hz))
	PropKit.box_span(walls, Vector3(-s.door_half, f + s.door_h, s.hz - t), Vector3(s.door_half, top, s.hz))
	PropKit.box_span(walls, Vector3(-s.hx, top, -s.hz), Vector3(s.hx, top + 0.2, s.hz))
	PropKit.box_span(walls, Vector3(s.hx - 0.05, -0.5, s.chimney_z - 0.5), Vector3(s.hx + 0.9, top + s.rise + 0.8, s.chimney_z + 0.5))
	for sx: float in [-1.0, 1.0]:
		PropKit.box(walls, MeshKit.xf(Vector3(sx * (w - 0.1), f + 1.0, z1 - 0.1)), Vector3(0.16, 2.0, 0.16))
		PropKit.box_span(walls, Vector3(sx * (w - 0.1) - 0.05, f, z0), Vector3(sx * (w - 0.1) + 0.05, f + 0.95, z1))
		var inner := sx * 0.85
		var outer := sx * (w - 0.1)
		PropKit.box_span(walls, Vector3(minf(inner, outer), f, z1 - 0.15), Vector3(maxf(inner, outer), f + 0.95, z1 - 0.05))


# --- furniture ---------------------------------------------------------------

## A plain table of `size` (x, height, z) standing on `base`.
static func table(k: MeshKit, base: Vector3, size: Vector3, color: Color) -> void:
	k.box(MeshKit.xf(base + Vector3(0, size.y - 0.025, 0)), Vector3(size.x, 0.05, size.z), color)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(MeshKit.xf(base + Vector3(sx * (size.x * 0.5 - 0.06), (size.y - 0.05) * 0.5, sz * (size.z * 0.5 - 0.06))),
				Vector3(0.06, size.y - 0.05, 0.06), color.darkened(0.15))


## A wooden chair facing -Z at t.
static func _chair(k: MeshKit, t: Transform3D) -> void:
	var c := Color("6e4e32")
	k.box(t * MeshKit.xf(Vector3(0, 0.45, 0)), Vector3(0.44, 0.05, 0.42), c)
	for sx: float in [-0.19, 0.19]:
		for sz: float in [-0.18, 0.18]:
			k.box(t * MeshKit.xf(Vector3(sx, 0.22, sz)), Vector3(0.04, 0.45, 0.04), c.darkened(0.15))
		k.box(t * MeshKit.xf(Vector3(sx, 0.72, 0.19)), Vector3(0.04, 0.55, 0.04), c.darkened(0.1))
	k.box(t * MeshKit.xf(Vector3(0, 0.88, 0.19)), Vector3(0.42, 0.14, 0.03), c)


## Open shelves (width along t's x) loaded with cans, jars and books.
static func _shelves(k: MeshKit, t: Transform3D, width: float, height: float) -> void:
	var wood := Color("7a5a3a")
	for sx: float in [-1.0, 1.0]:
		k.box(t * MeshKit.xf(Vector3(sx * width * 0.5, height * 0.5, 0)), Vector3(0.04, height, 0.34), wood.darkened(0.1))
	var colors := [Color("b8452e"), Color("d8b24a"), Color("3e6a8a"), Color("8a9a5a"), Color("e0d8c4"), Color("6a3a5a")]
	for level in 4:
		var y := 0.1 + level * (height - 0.2) / 3.0
		k.box(t * MeshKit.xf(Vector3(0, y, 0)), Vector3(width, 0.03, 0.34), wood)
		if level == 3:
			continue
		var x := -width * 0.5 + 0.1
		while x < width * 0.5 - 0.12:
			var c: Color = colors[k.rng.randi() % colors.size()]
			if k.rng.randf() < 0.5:
				var h := k.rng.randf_range(0.1, 0.18)
				k.cyl(t * MeshKit.xf(Vector3(x, y + 0.015, k.rng.randf_range(-0.06, 0.06))), 0.045, 0.045, h, 8, c)
				x += 0.11
			else:
				var h := k.rng.randf_range(0.18, 0.26)
				k.box(t * MeshKit.xf(Vector3(x, y + 0.015 + h * 0.5, 0)), Vector3(0.05, h, 0.2), c)
				x += 0.065


## Double bunk: the bottom bunk is the same cot as the "bed" prop.
static func _bunk(k: MeshKit, t: Transform3D) -> void:
	PropsItems.build_cot(k, t, Color("a8442e"))
	var post := Color("6a4a30")
	for sx: float in [-0.42, 0.42]:
		for sz: float in [-0.98, 0.98]:
			k.box(t * MeshKit.xf(Vector3(sx, 0.95, sz)), Vector3(0.07, 1.9, 0.07), post)
	k.box(t * MeshKit.xf(Vector3(0, 1.38, 0)), Vector3(0.9, 0.06, 2.0), post)
	k.box(t * MeshKit.xf(Vector3(0, 1.43, 0)), Vector3(0.8, 0.06, 1.9), Color("6b6a48"))
	k.blob(t * MeshKit.xf(Vector3(0, 1.5, -0.2)), Vector3(0.36, 0.08, 0.7), Color("3c6a52"), 1, 0.08)
	k.blob(t * MeshKit.xf(Vector3(0, 1.52, 0.75)), Vector3(0.24, 0.06, 0.13), Color("e2dccb"), 1)
	for i in 4:
		k.box(t * MeshKit.xf(Vector3(-0.45, 0.35 + i * 0.32, 0.6)), Vector3(0.04, 0.04, 0.4), post)


## Homestead bed: wooden frame and a patchwork quilt, head toward -Z.
static func _homestead_bed(k: MeshKit, t: Transform3D) -> void:
	var wood := Color("6a4a30")
	k.box(t * MeshKit.xf(Vector3(0, 0.3, 0)), Vector3(1.3, 0.2, 2.0), wood)
	k.box(t * MeshKit.xf(Vector3(0, 0.6, -1.0)), Vector3(1.35, 1.2, 0.08), wood.darkened(0.1))
	k.box(t * MeshKit.xf(Vector3(0, 0.4, 1.0)), Vector3(1.35, 0.8, 0.08), wood.darkened(0.1))
	k.box(t * MeshKit.xf(Vector3(0, 0.48, 0)), Vector3(1.25, 0.16, 1.9), Color("e8e0cc"))
	var quilt := [Color("b04a3a"), Color("d8b46a"), Color("4a6a8a"), Color("8aa05a"), Color("e8d8b8")]
	for i in 4:
		for j in 6:
			var c: Color = quilt[(i * 3 + j * 2) % quilt.size()]
			k.box(t * MeshKit.xf(Vector3(-0.47 + i * 0.313, 0.58, -0.45 + j * 0.25)), Vector3(0.31, 0.04, 0.25), c)
	k.blob(t * MeshKit.xf(Vector3(0, 0.62, -0.8)), Vector3(0.45, 0.07, 0.16), Color("ece6d6"), 1)


## Cast-iron wood stove facing -Z at t, its pipe running up and out through
## the +X wall into the chimney.
static func _stove(k: MeshKit, t: Transform3D, s: CabinSpec) -> void:
	k.box(t * MeshKit.xf(Vector3(0, 0.5, 0)), Vector3(0.6, 0.5, 0.7), IRON)
	k.box(t * MeshKit.xf(Vector3(0, 0.77, 0)), Vector3(0.66, 0.04, 0.76), IRON.lightened(0.1))
	for sx: float in [-0.25, 0.25]:
		for sz: float in [-0.28, 0.28]:
			k.box(t * MeshKit.xf(Vector3(sx, 0.12, sz)), Vector3(0.06, 0.25, 0.06), IRON)
	k.box(t * MeshKit.xf(Vector3(0, 0.5, -0.36)), Vector3(0.36, 0.3, 0.02), Color("3a3634"))
	k.cyl(t * MeshKit.xf(Vector3(0.1, 0.79, 0.15)), 0.1, 0.07, 0.15, 10, Color("4a6a7a"))
	var pipe_base := t * Vector3(0, 0.79, 0.2)
	var top_y := s.floor_y + s.wall_h - 0.35
	var elbow := Vector3(pipe_base.x, top_y, pipe_base.z)
	k.cyl_between(pipe_base, elbow, 0.08, 0.08, 10, Color("3a3634"))
	k.cyl_between(elbow, Vector3(s.hx, top_y, s.chimney_z), 0.08, 0.08, 10, Color("3a3634"))
	k.box_span(Transform3D.IDENTITY, Vector3(pipe_base.x - 0.5, s.floor_y + 0.002, pipe_base.z - 0.6),
		Vector3(pipe_base.x + 0.5, s.floor_y + 0.012, pipe_base.z + 0.3), Color("6a6660"))


## A plank door hinged at t's origin, opening along +X (Rustic.plank_door).
static func _door_leaf(k: MeshKit, t: Transform3D, width: float, height: float) -> void:
	Rustic.plank_door(k, t, width, height, Color("6e5038"))


## A rug of w x d (half sizes) with a border.
static func _rug(k: MeshKit, t: Transform3D, w: float, d: float, body: Color, border: Color) -> void:
	var dull := body.lerp(Color("4a4038"), 0.35)
	var edge := border.lerp(Color("6a5a48"), 0.4)
	k.box(t, Vector3(w * 2.0, 0.01, d * 2.0), edge)
	k.box(t * MeshKit.xf(Vector3(0, 0.003, 0)), Vector3(w * 2.0 - 0.2, 0.01, d * 2.0 - 0.2), dull)
	for i in 3:
		k.box(t * MeshKit.xf(Vector3(-w * 0.5 + i * w * 0.5, 0.006, 0)), Vector3(0.06, 0.01, d * 2.0 - 0.3), edge.darkened(0.1))
	# Worn thin down the middle where the boots go, a scorch, a dark stain.
	k.flat(t * MeshKit.xf(Vector3(0, 0.0125, 0.1)), k.splotch(minf(w, d) * 0.6, 10, 0.4), dull.lerp(Color("7a6a58"), 0.35))
	k.flat(t * MeshKit.xf(Vector3(w * 0.6, 0.0128, -d * 0.5)), k.splotch(0.09, 7, 0.4), Color("1e1a16"))
	k.flat(t * MeshKit.xf(Vector3(-w * 0.5, 0.0128, d * 0.4)), k.splotch(0.2, 9, 0.5), dull.darkened(0.35))
	for i in 10:
		var x := -w + 0.05 + i * (w * 2.0 - 0.1) / 9.0
		for sz: float in [-1.0, 1.0]:
			k.box(t * MeshKit.xf(Vector3(x, 0.004, sz * (d + 0.035))), Vector3(0.012, 0.004, 0.07), edge.lightened(0.1))


## A bulb under a tin shade hanging from the tie beam (the light is separate).
static func _hanging_lamp(k: MeshKit, pos: Vector3, beam_y: float) -> void:
	k.cyl_between(pos + Vector3(0, 0.15, 0), Vector3(pos.x, beam_y, pos.z), 0.006, 0.006, 4, Color("1a1a1a"), false)
	k.cyl(MeshKit.xf(pos + Vector3(0, 0.02, 0)), 0.2, 0.05, 0.13, 12, Color("3e5a4a"))
	k.use(MeshKit.GLOW).blob(MeshKit.xf(pos + Vector3(0, 0.0, 0)), Vector3(0.05, 0.06, 0.05), Color("ffe2a8"), 1)
	k.use(MeshKit.SOLID)


## A survey map pinned to the wall.
static func _wall_map(k: MeshKit, t: Transform3D) -> void:
	k.box(t, Vector3(1.0, 0.7, 0.01), Color("e6dcbc"))
	var patches := [Color("8aa05a"), Color("6a8a4a"), Color("b8a070"), Color("a8b8c0")]
	for i in 9:
		var p := Vector3(k.rng.randf_range(-0.4, 0.4), k.rng.randf_range(-0.28, 0.28), 0.007)
		k.box(t * MeshKit.xf(p), Vector3(k.rng.randf_range(0.1, 0.3), k.rng.randf_range(0.08, 0.2), 0.004), patches[i % patches.size()])
	var river := PackedVector3Array()
	for i in 8:
		river.append(t * Vector3(-0.45 + i * 0.13, 0.2 - i * 0.05 + sin(i * 1.3) * 0.05, 0.012))
	k.tube(river, 0.008, 3, Color("3a6aa8"), false)
	for p: Vector3 in [Vector3(-0.2, 0.05, 0.013), Vector3(0.15, -0.1, 0.013), Vector3(0.3, 0.15, 0.013)]:
		k.blob(t * MeshKit.xf(p), Vector3(0.015, 0.015, 0.008), Color("c8302a"), 0)


## Bear-proof food locker: a green steel box, front with latches facing -Z at t.
static func _food_locker(k: MeshKit, t: Transform3D) -> void:
	var green := Color("56664e")
	k.box(t * MeshKit.xf(Vector3(0, 0.33, 0)), Vector3(1.2, 1.26, 0.75), green)
	k.box(t * MeshKit.xf(Vector3(0, 0.98, 0)), Vector3(1.24, 0.05, 0.79), green.darkened(0.15))
	for sx: float in [-0.3, 0.3]:
		k.box(t * MeshKit.xf(Vector3(sx, 0.6, -0.38)), Vector3(0.52, 0.66, 0.02), green.lightened(0.06))
		k.box(t * MeshKit.xf(Vector3(sx + (0.18 if sx < 0 else -0.18), 0.75, -0.4)), Vector3(0.08, 0.14, 0.03), Color("9a9a94"))
	k.box(t * MeshKit.xf(Vector3(0, 0.75, -0.39)), Vector3(0.24, 0.05, 0.03), Color("c8a02a"))


# --- garden ------------------------------------------------------------------

## June's vegetable garden: picket fence 9 x 7 m east of the cabin with a gate
## on its +Z side (left open), rows of vegetables, bean poles and pumpkins.
const GARDEN_MIN := Vector2(5.0, -3.0)
const GARDEN_MAX := Vector2(13.0, 4.0)
const GATE_X := 9.0
const GATE_HALF := 0.7


static func _garden(k: MeshKit) -> void:
	var corners := [Vector2(GARDEN_MIN.x, GARDEN_MAX.y), Vector2(GARDEN_MAX.x, GARDEN_MAX.y),
		Vector2(GARDEN_MAX.x, GARDEN_MIN.y), Vector2(GARDEN_MIN.x, GARDEN_MIN.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		if i == 0:
			_fence(k, a, Vector2(GATE_X - GATE_HALF, a.y))
			_fence(k, Vector2(GATE_X + GATE_HALF, a.y), b)
		else:
			_fence(k, a, b)
	# The gate, swung open outward.
	var hinge := Vector3(GATE_X - GATE_HALF, 0, GARDEN_MAX.y)
	var gate := MeshKit.xf(hinge, Vector3(0, -70, 0))
	for y: float in [0.25, 1.0]:
		k.box(gate * MeshKit.xf(Vector3(GATE_HALF, y, 0)), Vector3(GATE_HALF * 2, 0.08, 0.04), Color("8a7a62"))
	for i in 7:
		k.box(gate * MeshKit.xf(Vector3(0.1 + i * 0.2, 0.65, 0.03)), Vector3(0.08, 1.1, 0.025), Color("a8a090").lerp(Rustic.SILVER, 0.4))
	k.box(gate * MeshKit.xf(Vector3(GATE_HALF, 0.62, -0.03), Vector3(0, 0, 47)), Vector3(1.1, 0.07, 0.03), Color("8a7a62"))
	# Late-season beds: tired greens going yellow and brown, gaps where
	# things died, a few squash left to rot.
	var greens := [Color("4a6230"), Color("6a7038"), Color("3e5228"), Color("7a6a3a"), Color("5a4a2e")]
	for row in 4:
		var z := GARDEN_MIN.y + 1.0 + row * 1.5
		k.box_span(Transform3D.IDENTITY, Vector3(GARDEN_MIN.x + 0.8, -0.1, z - 0.4), Vector3(GARDEN_MAX.x - 0.8, 0.08, z + 0.4), Color("3e2e22"))
		var x := GARDEN_MIN.x + 1.1
		while x < GARDEN_MAX.x - 1.0:
			if k.rng.randf() < 0.2:
				k.cyl_between(Vector3(x, 0.08, z), Vector3(x + 0.05, 0.3, z), 0.01, 0.004, 3, Color("6a5a3a"), false)
				x += 0.45
				continue
			if row == 3:
				k.blob(MeshKit.xf(Vector3(x, 0.15, z), Vector3(0, 0, k.rng.randf_range(-20, 20))), Vector3(0.22, 0.15, 0.2), Color("a8642a").lerp(Color("5a4a2a"), k.rng.randf() * 0.6), 1, 0.15)
				k.blob(MeshKit.xf(Vector3(x + 0.3, 0.1, z + 0.15)), Vector3(0.3, 0.05, 0.25), greens[4], 0, 0.3)
				x += 0.9
			else:
				var c: Color = greens[k.rng.randi() % greens.size()]
				k.blob(MeshKit.xf(Vector3(x, 0.13, z)), Vector3(0.2, 0.12 * k.rng.randf_range(0.6, 1.0), 0.2), c, 1, 0.25)
				x += 0.45
	# Bean poles in teepees.
	for tp: Vector3 in [Vector3(GARDEN_MAX.x - 1.4, 0, GARDEN_MIN.y + 1.0), Vector3(GARDEN_MAX.x - 1.4, 0, GARDEN_MIN.y + 2.6)]:
		for i in 4:
			var a := TAU * i / 4.0
			var foot := tp + Vector3(cos(a), 0, sin(a)) * 0.45
			k.cyl_between(foot, tp + Vector3(0, 2.0, 0), 0.02, 0.015, 4, Color("8a7050"), false)
			k.blob(MeshKit.xf(foot.lerp(tp + Vector3(0, 2.0, 0), 0.5)), Vector3(0.12, 0.5, 0.12), Color("5a5a30").lerp(Color("6a4a2a"), float(i) / 4.0), 1, 0.35)


## A picket fence along the ground from a to b (x, z).
static func _fence(k: MeshKit, a: Vector2, b: Vector2) -> void:
	var p0 := Vector3(a.x, 0, a.y)
	var p1 := Vector3(b.x, 0, b.y)
	var length := p0.distance_to(p1)
	if length < 0.1:
		return
	var dir := (p1 - p0) / length
	var yaw := rad_to_deg(atan2(-dir.z, dir.x))
	var posts := int(ceil(length / 2.0))
	for i in posts + 1:
		var p := p0 + dir * (length * i / posts)
		k.box(MeshKit.xf(p + Vector3(0, 0.6, 0), Vector3(0, yaw, 0)), Vector3(0.1, 1.4, 0.1), Color("7a6a54"))
	for y: float in [0.3, 1.0]:
		k.box(MeshKit.xf((p0 + p1) * 0.5 + Vector3(0, y, 0), Vector3(0, yaw, 0)), Vector3(length, 0.07, 0.04), Color("8a7a62"))
	var pickets := int(length / 0.18)
	for i in pickets:
		var p := p0 + dir * ((i + 0.5) * length / pickets)
		var h := 1.15 + 0.05 * sin(i * 2.3)
		if k.rng.randf() < 0.07:
			continue
		var paint := Color("b4ac9a").lerp(Rustic.SILVER, k.rng.randf() * 0.7).darkened(k.rng.randf_range(0.0, 0.15))
		k.box(MeshKit.xf(p + Vector3(0, h * 0.5, 0) + dir.cross(Vector3.UP) * 0.03, Vector3(0, yaw, k.rng.randf_range(-4.0, 4.0))), Vector3(0.08, h, 0.02), paint)


static func _garden_colliders(root: Node3D) -> void:
	var sb := PropKit.body(root, "Fence")
	var t := 0.1
	PropKit.box_span(sb, Vector3(GARDEN_MIN.x, 0, GARDEN_MAX.y - t), Vector3(GATE_X - GATE_HALF, 1.3, GARDEN_MAX.y))
	PropKit.box_span(sb, Vector3(GATE_X + GATE_HALF, 0, GARDEN_MAX.y - t), Vector3(GARDEN_MAX.x, 1.3, GARDEN_MAX.y))
	PropKit.box_span(sb, Vector3(GARDEN_MIN.x, 0, GARDEN_MIN.y), Vector3(GARDEN_MAX.x, 1.3, GARDEN_MIN.y + t))
	PropKit.box_span(sb, Vector3(GARDEN_MIN.x, 0, GARDEN_MIN.y), Vector3(GARDEN_MIN.x + t, 1.3, GARDEN_MAX.y))
	PropKit.box_span(sb, Vector3(GARDEN_MAX.x - t, 0, GARDEN_MIN.y), Vector3(GARDEN_MAX.x, 1.3, GARDEN_MAX.y))
	var hinge := Vector3(GATE_X - GATE_HALF, 0, GARDEN_MAX.y)
	PropKit.box(sb, MeshKit.xf(hinge, Vector3(0, -70, 0)) * MeshKit.xf(Vector3(GATE_HALF, 0.6, 0)), Vector3(GATE_HALF * 2, 1.2, 0.08))


# --- smoke -------------------------------------------------------------------

static var _smoke_material: StandardMaterial3D


## Slow gray chimney smoke.
static func _smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 16
	p.lifetime = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3(0.25, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3(0.12, 0.15, 0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.6
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.max_value = 3.0
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(1, 3.0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(1.3, 1.3)
	if _smoke_material == null:
		_smoke_material = StandardMaterial3D.new()
		_smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# Unemitted particles have a zero transform; keep_scale hides them.
		_smoke_material.billboard_keep_scale = true
		_smoke_material.vertex_color_use_as_albedo = true
		_smoke_material.albedo_texture = _puff_texture()
		_smoke_material.disable_receive_shadows = true
		_smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = _smoke_material
	p.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.78, 0.76, 0.72, 0.55))
	ramp.set_color(1, Color(0.85, 0.84, 0.82, 0.0))
	p.color_ramp = ramp
	return p


static func _puff_texture() -> ImageTexture:
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size * 0.5 + 0.5, y - size * 0.5 + 0.5).length() / (size * 0.5)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) * clampf(1.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
