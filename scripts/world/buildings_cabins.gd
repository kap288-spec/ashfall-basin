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
	var log_color := Color("8a5a38")
	var roof_color := Color("8e3e2c")
	var roof_under := Color("9a7a52")
	var floor_color := Color("8a6646")
	var door_half := 0.6
	var door_h := 2.15
	var porch_half := 2.5
	var porch_depth := 1.95
	var chimney_z := 0.8
	var shakes := false
	## Windows: [wall, center, half width] with wall 0 = +Z, 1 = -Z, 2 = +X, 3 = -X.
	var windows: Array = []


# --- research cabin ----------------------------------------------------------

## Cal's field station: an 8 x 6.5 m log cabin with a red tin roof, porch and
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
	var light := PropKit.omni(root, "CabinLight", Vector3(0, f + 2.15, -0.3), Color("ffc88a"), 1.4, 8.5, true)
	light.omni_attenuation = 0.9
	return root


static func _research_spec() -> CabinSpec:
	var s := CabinSpec.new()
	s.key = "research"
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
	return k.commit()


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
	PropKit.marker(root, "Anchor_bed", Vector3(-2.45, f, -1.65))
	PropKit.marker(root, "Anchor_porch", Vector3(0, f, spec.hz + 1.0), 180)
	PropKit.marker(root, "Anchor_spawn", Vector3(0.0, f, 0.4), 180)
	PropKit.marker(root, "Anchor_gate", Vector3(9.0, 0, 4.0), 180)
	PropKit.omni(root, "CabinLight", Vector3(0, f + 2.0, 0), Color("ffc07a"), 1.1, 7.0, true)
	var smoke := _smoke()
	smoke.position = Vector3(spec.hx + 0.4, spec.floor_y + spec.wall_h + spec.rise + 0.9, spec.chimney_z)
	root.add_child(smoke)
	PropKit.turn_children(root, PI)
	return root


static func _june_spec() -> CabinSpec:
	var s := CabinSpec.new()
	s.key = "june"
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
	return k.commit()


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
	var smoke := _smoke()
	smoke.position = Vector3(-1.95, f + 3.3, -1.45)
	root.add_child(smoke)
	PropKit.turn_children(root, PI)
	return root


static func _rook_mesh() -> ArrayMesh:
	var k := MeshKit.new(63)
	var f := 0.2
	var gray := Color("7e7468")
	# Floor and skirt.
	k.box_span(Transform3D.IDENTITY, Vector3(-2.45, -0.6, -1.95), Vector3(2.45, f, 1.95), Color("4e4238"))
	for i in 12:
		var z := -1.8 + i * 0.33
		k.box(MeshKit.xf(Vector3(0, f + 0.005, z)), Vector3(4.7, 0.02, 0.3), k.vary(Color("6a5a48"), 0.1))
	# Plank walls: front 2.45 m tall, back 2.0 m, shed roof between.
	_plank_wall(k, Vector3(-2.45, f, 1.92), Vector3(2.45, f, 1.92), 2.45, 2.45, gray, [-0.55, 0.55], 2.12)
	_plank_wall(k, Vector3(-2.45, f, -1.92), Vector3(2.45, f, -1.92), 2.0, 2.0, gray, [], 0.0)
	_plank_wall(k, Vector3(-2.42, f, -1.92), Vector3(-2.42, f, 1.92), 2.0, 2.45, gray, [], 0.0)
	_plank_wall(k, Vector3(2.42, f, -1.92), Vector3(2.42, f, 1.92), 2.0, 2.45, gray, [], 0.0)
	# A small window in the east wall: dark gap with a pane.
	k.box(MeshKit.xf(Vector3(2.46, f + 1.35, 0.0)), Vector3(0.06, 0.5, 0.6), Color("3e3630"))
	k.box(MeshKit.xf(Vector3(2.49, f + 1.35, 0.0)), Vector3(0.02, 0.4, 0.5), GLASS.darkened(0.25))
	# Shed roof of tar paper, weighted with stones.
	var a := Vector3(0, f + 2.5, 2.5)
	var b := Vector3(0, f + 2.0, -2.4)
	var slope := -rad_to_deg(atan2(a.y - b.y, a.z - b.z))
	k.box(MeshKit.xf((a + b) * 0.5, Vector3(slope, 0, 0)), Vector3(5.6, 0.08, a.distance_to(b)), Color("34302e"))
	k.box(MeshKit.xf((a + b) * 0.5 + Vector3(0, -0.06, 0), Vector3(slope, 0, 0)), Vector3(5.5, 0.04, a.distance_to(b) - 0.1), Color("6a5a48"))
	for i in 5:
		var p := a.lerp(b, k.rng.randf_range(0.15, 0.85)) + Vector3(k.rng.randf_range(-2.4, 2.4), 0.08, 0)
		k.blob(MeshKit.xf(p), Vector3(0.18, 0.1, 0.15), STONE, 0, 0.1, true)
	for i in 4:
		var p := a.lerp(b, k.rng.randf_range(0.1, 0.9)) + Vector3(k.rng.randf_range(-2.5, 2.5), 0.045, 0)
		k.flat(MeshKit.xf(p, Vector3(slope, 0, 0)), k.splotch(0.35, 7), Color("5a6a34"))
	# Door frame, an open door, antlers over the door.
	for sx: float in [-0.6, 0.6]:
		k.box(MeshKit.xf(Vector3(sx, f + 1.06, 1.94)), Vector3(0.1, 2.12, 0.1), Color("5e5040"))
	k.box(MeshKit.xf(Vector3(0, f + 2.17, 1.94)), Vector3(1.3, 0.1, 0.1), Color("5e5040"))
	_door_leaf(k, MeshKit.xf(Vector3(-0.55, f, 1.8), Vector3(0, -100, 0)), 1.1, 2.1)
	PropsCamp.add_skull(k, MeshKit.xf(Vector3(0, f + 2.4, 2.02), Vector3(-90, 0, 0)), 1.0)
	PropsRemains.add_antlers(k, MeshKit.xf(Vector3(0, f + 2.38, 2.0), Vector3(0, 90, 0), Vector3(0.8, 0.8, 0.8)), Color("cbb894"))
	# Stovepipe through the roof.
	k.cyl(MeshKit.xf(Vector3(-1.95, f + 0.95, -1.45)), 0.08, 0.08, 2.4, 8, Color("3a3634"))
	k.cyl(MeshKit.xf(Vector3(-1.95, f + 3.3, -1.45)), 0.16, 0.0, 0.12, 8, Color("3a3634"))
	_rook_interior(k, f)
	_rook_yard(k)
	return k.commit()


static func _rook_interior(k: MeshKit, f: float) -> void:
	# Bunk of poles with furs, barrel stove, shelf with jars, hanging herbs.
	for x: float in [1.45, 2.3]:
		for z: float in [-1.85, 0.15]:
			k.cyl(MeshKit.xf(Vector3(x, f, z)), 0.05, 0.05, 0.55, 6, Color("6a5440"))
	for x: float in [1.45, 2.3]:
		k.cyl_between(Vector3(x, f + 0.45, -1.85), Vector3(x, f + 0.45, 0.15), 0.05, 0.05, 6, Color("6a5440"))
	k.box(MeshKit.xf(Vector3(1.87, f + 0.5, -0.85)), Vector3(0.85, 0.08, 2.0), Color("5a4a38"))
	k.blob(MeshKit.xf(Vector3(1.87, f + 0.58, -1.0)), Vector3(0.45, 0.08, 0.9), Color("7a5a3e"), 1, 0.15)
	k.blob(MeshKit.xf(Vector3(1.8, f + 0.63, -0.5), Vector3(0, 20, 0)), Vector3(0.4, 0.06, 0.5), Color("4a3a2e"), 1, 0.2)
	k.blob(MeshKit.xf(Vector3(1.9, f + 0.64, 0.0)), Vector3(0.25, 0.07, 0.14), Color("8a7a62"), 1)
	var stove := MeshKit.xf(Vector3(-1.95, f + 0.15, -1.45), Vector3(90, 0, 0))
	k.cyl(stove * MeshKit.xf(Vector3(0, -0.4, 0)), 0.3, 0.3, 0.8, 10, IRON)
	k.box(MeshKit.xf(Vector3(-1.95, f + 0.07, -1.45)), Vector3(0.5, 0.14, 0.7), IRON)
	k.use(MeshKit.GLOW).box(MeshKit.xf(Vector3(-1.95, f + 0.42, -1.05)), Vector3(0.18, 0.12, 0.02), Color("ff7a2e"))
	k.use(MeshKit.SOLID)
	_shelves(k, MeshKit.xf(Vector3(-2.25, f, 0.6), Vector3(0, 90, 0)), 1.2, 1.6)
	for i in 6:
		var p := Vector3(-1.2 + i * 0.35, f + 1.95, -0.2 + (i % 2) * 0.3)
		k.cyl_between(p + Vector3(0, 0.25, 0), p, 0.004, 0.004, 3, Color("b8a47a"), false)
		k.blob(MeshKit.xf(p + Vector3(0, -0.12, 0)), Vector3(0.06, 0.14, 0.06), Color("6a7a3a").lerp(Color("8a6a3a"), (i % 3) / 2.0), 0, 0.2)
	table(k, Vector3(-0.2, f, -1.4), Vector3(0.9, 0.72, 0.6), Color("6a5440"))
	k.blob(MeshKit.xf(Vector3(-0.3, f + 0.76, -1.4)), Vector3(0.12, 0.04, 0.09), Color("ddd2b6"), 1)


static func _rook_yard(k: MeshKit) -> void:
	# Woodpile along the west wall, outside.
	for row in 5:
		for i in 9:
			var y := 0.12 + row * 0.23
			var z := -1.6 + i * 0.37 + (0.18 if row % 2 == 1 else 0.0)
			if z > 1.55:
				continue
			k.cyl_between(Vector3(-3.25, y, z), Vector3(-2.55, y, z), 0.11, 0.11, 7, k.vary(Color("7a5434"), 0.12), true, false)
	# Two drying racks with hides and fish.
	for rack: Vector3 in [Vector3(4.0, 0, 2.9), Vector3(-4.5, 0, 0.9)]:
		var along := Vector3.RIGHT if rack.x > 0 else Vector3.BACK
		var e0 := rack - along * 1.0
		var e1 := rack + along * 1.0
		for e: Vector3 in [e0, e1]:
			var side := along.cross(Vector3.UP) * 0.35
			k.cyl_between(e + side, e + Vector3(0, 1.75, 0), 0.04, 0.03, 5, Color("6a5440"))
			k.cyl_between(e - side, e + Vector3(0, 1.75, 0), 0.04, 0.03, 5, Color("6a5440"))
		k.cyl_between(e0 + Vector3(0, 1.7, 0), e1 + Vector3(0, 1.7, 0), 0.035, 0.035, 5, Color("5e4a38"))
		k.use(MeshKit.CLOTH)
		var mid := rack + Vector3(0, 1.7, 0)
		var hide := [mid - along * 0.6, mid - along * 0.05, mid - along * 0.1 + Vector3(0, -1.1, 0), mid - along * 0.55 + Vector3(0, -1.0, 0)]
		k.quad_facing(hide[0], hide[1], hide[2], hide[3], Color("8a6a4a"), along.cross(Vector3.UP))
		k.use(MeshKit.SOLID)
		for i in 4:
			var p := mid + along * (0.2 + i * 0.18)
			k.cyl_between(p, p + Vector3(0, -0.15, 0), 0.004, 0.004, 3, Color("b8a47a"), false)
			k.blob(MeshKit.xf(p + Vector3(0, -0.32, 0)), Vector3(0.05, 0.18, 0.025), Color("8a7a5a"), 1)
	# Chopping block with an axe.
	k.cyl(MeshKit.xf(Vector3(-2.2, 0, 3.2)), 0.3, 0.28, 0.5, 9, Color("7a5a3a"))
	k.cyl_between(Vector3(-2.2, 0.5, 3.2), Vector3(-2.0, 1.1, 3.4), 0.025, 0.025, 5, Color("a07a4a"))
	k.box(MeshKit.xf(Vector3(-2.18, 0.52, 3.18), Vector3(0, 45, 0)), Vector3(0.18, 0.08, 0.03), Color("6a6a6a"))


## A wall of rough vertical planks from `a` to `b` on the floor, height h0 at
## a rising to h1 at b, with an opening between `door` (along the wall) up to
## door_h.
static func _plank_wall(k: MeshKit, a: Vector3, b: Vector3, h0: float, h1: float, color: Color,
		door: Array, door_h: float) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var normal := dir.cross(Vector3.UP)
	var count := int(length / 0.24)
	k.box(MeshKit.xf((a + b) * 0.5 + Vector3(0, h0 * 0.5, 0), Vector3(0, rad_to_deg(atan2(-dir.z, dir.x)), 0)),
		Vector3(length, minf(h0, h1) - 0.1, 0.03), Color("2e2824"))
	for i in count:
		var u := (i + 0.5) * length / count
		var along := u - length * 0.5
		var h := lerpf(h0, h1, u / length) + k.rng.randf_range(-0.05, 0.05)
		var y0 := 0.0
		if door.size() == 2 and along > float(door[0]) - 0.1 and along < float(door[1]) + 0.1:
			y0 = door_h
		if y0 >= h:
			continue
		var p := a + dir * u + Vector3(0, (y0 + h) * 0.5, 0) + normal * k.rng.randf_range(-0.012, 0.012)
		var yaw := rad_to_deg(atan2(-dir.z, dir.x))
		k.box(MeshKit.xf(p, Vector3(0, yaw, k.rng.randf_range(-1.0, 1.0))), Vector3(length / count - 0.02, h - y0, 0.05),
			k.vary(color, 0.12))
	for y: float in [0.5, minf(h0, h1) - 0.4]:
		k.box(MeshKit.xf(a.lerp(b, 0.5) + Vector3(0, y, 0) + normal * 0.04, Vector3(0, rad_to_deg(atan2(-dir.z, dir.x)), 0)),
			Vector3(length, 0.1, 0.04), color.darkened(0.25))


# --- log cabin shell ---------------------------------------------------------

## Log walls with door and window openings, gables, roof, floor, footing and
## stone chimney, for a cabin built with its door on +Z.
static func _log_cabin(k: MeshKit, s: CabinSpec) -> void:
	var top := s.floor_y + s.wall_h
	k.box_span(Transform3D.IDENTITY, Vector3(-s.hx + 0.15, -0.8, -s.hz + 0.15), Vector3(s.hx - 0.15, s.floor_y - 0.12, s.hz - 0.15), STONE_DARK)
	_floor(k, s)
	var r := 0.15
	var step := 0.28
	for wall in 4:
		var offset := 0.0 if wall < 2 else step * 0.5
		var y := s.floor_y - 0.08 + offset
		while y < top:
			_log_course(k, s, wall, y, r)
			y += step
	_gables(k, s, top)
	_roof(k, s, top)
	_chimney(k, s, top)
	for w: Array in s.windows:
		_window(k, s, int(w[0]), float(w[1]), float(w[2]))
	# Door frame.
	for sx: float in [-1.0, 1.0]:
		k.box(MeshKit.xf(Vector3(sx * (s.door_half + 0.05), s.floor_y + s.door_h * 0.5, s.hz - r)), Vector3(0.1, s.door_h, 0.34), FRAME.darkened(0.3))
	k.box(MeshKit.xf(Vector3(0, s.floor_y + s.door_h + 0.05, s.hz - r)), Vector3(s.door_half * 2 + 0.2, 0.1, 0.34), FRAME.darkened(0.3))


static func _floor(k: MeshKit, s: CabinSpec) -> void:
	var boards := int((s.hx * 2.0 - 0.3) / 0.2)
	for i in boards:
		var x := -s.hx + 0.15 + (i + 0.5) * 0.2
		k.box(MeshKit.xf(Vector3(x, s.floor_y - 0.03, 0)), Vector3(0.19, 0.06, s.hz * 2.0 - 0.3), k.vary(s.floor_color, 0.08))
	k.box_span(Transform3D.IDENTITY, Vector3(-s.hx + 0.15, s.floor_y - 0.12, -s.hz + 0.15), Vector3(s.hx - 0.15, s.floor_y - 0.06, s.hz - 0.15), Color("3a2e24"))


## One course of logs along a wall, split around the door and windows.
## Walls: 0 = +Z (door), 1 = -Z, 2 = +X, 3 = -X.
static func _log_course(k: MeshKit, s: CabinSpec, wall: int, y: float, r: float) -> void:
	var along_x := wall < 2
	var half := (s.hx if along_x else s.hz) + 0.28
	var side := 1.0 if wall % 2 == 0 else -1.0
	var plane := (s.hz if along_x else s.hx) - r
	var gaps: Array = []
	if wall == 0 and y < s.floor_y + s.door_h + r * 0.5:
		gaps.append([-s.door_half - 0.05, s.door_half + 0.05])
	for w: Array in s.windows:
		if int(w[0]) == wall and y > s.floor_y + 0.95 - r * 0.6 and y < s.floor_y + 1.95 + r * 0.6:
			gaps.append([float(w[1]) - float(w[2]) - 0.05, float(w[1]) + float(w[2]) + 0.05])
	gaps.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var start := -half
	var radius := r * k.rng.randf_range(0.94, 1.06)
	var col := k.vary(s.log_color, 0.1)
	for g: Array in gaps:
		_log_piece(k, along_x, side * plane, y, start, float(g[0]), radius, col)
		start = float(g[1])
	_log_piece(k, along_x, side * plane, y, start, half, radius, col)


static func _log_piece(k: MeshKit, along_x: bool, plane: float, y: float, u0: float, u1: float, r: float, col: Color) -> void:
	if u1 - u0 < 0.05:
		return
	var a := Vector3(u0, y, plane) if along_x else Vector3(plane, y, u0)
	var b := Vector3(u1, y, plane) if along_x else Vector3(plane, y, u1)
	k.cyl_between(a, b, r, r, 8, col, false, false)
	var dir := (b - a).normalized()
	k.cyl_between(a, a + dir * 0.01, r * 0.92, r * 0.92, 8, END_GRAIN, true, false)
	k.cyl_between(b - dir * 0.01, b, r * 0.92, r * 0.92, 8, END_GRAIN, true, false)


## Gable ends on the ±Z walls: shortening logs up to the ridge.
static func _gables(k: MeshKit, s: CabinSpec, top: float) -> void:
	var r := 0.15
	for side: float in [1.0, -1.0]:
		var y := top + 0.06
		while y < top + s.rise - 0.15:
			var half := s.hx * (1.0 - (y - top + r) / s.rise)
			if half > 0.2:
				_log_piece(k, true, side * (s.hz - r), y, -half, half, r, k.vary(s.log_color, 0.1))
			y += 0.28
		# Back the logs with boards so the gable is closed.
		var tri := PackedVector2Array([Vector2(-s.hx, 0), Vector2(s.hx, 0), Vector2(0, s.rise)])
		k.prism(MeshKit.xf(Vector3(0, top, side * (s.hz - r))), tri, 0.12, s.log_color.darkened(0.25))


static func _roof(k: MeshKit, s: CabinSpec, top: float) -> void:
	var over := 0.55
	var theta := atan2(s.rise, s.hx)
	var span := (s.hx + over) / cos(theta)
	var depth := (s.hz + 0.5) * 2.0
	var ridge := top + s.rise
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * (s.hx + over) * 0.5, ridge - tan(theta) * (s.hx + over) * 0.5, 0)
		var rot := Vector3(0, 0, rad_to_deg(-side * theta))
		var normal := Vector3(side * sin(theta), cos(theta), 0)
		k.box(MeshKit.xf(center + normal * 0.09, rot), Vector3(span, 0.06, depth), s.roof_color)
		k.box(MeshKit.xf(center + normal * 0.02, rot), Vector3(span - 0.05, 0.08, depth - 0.05), s.roof_under)
		if s.shakes:
			_shake_rows(k, center + normal * 0.13, rot, span, depth, s.roof_color)
		else:
			var ribs := int(depth / 0.5)
			for i in ribs + 1:
				var z := -depth * 0.5 + i * depth / ribs
				k.box(MeshKit.xf(center + normal * 0.135 + Vector3(0, 0, z), rot), Vector3(span, 0.035, 0.04), s.roof_color.darkened(0.15))
		# Rafters under the roof.
		for i in 5:
			var z := -s.hz + 0.4 + i * (s.hz * 2.0 - 0.8) / 4.0
			k.box(MeshKit.xf(center - normal * 0.08 + Vector3(0, 0, z), rot), Vector3(span, 0.14, 0.1), PLANK.darkened(0.1))
	k.box(MeshKit.xf(Vector3(0, ridge + 0.12, 0)), Vector3(0.3, 0.08, depth + 0.02), s.roof_color.darkened(0.25))
	k.box(MeshKit.xf(Vector3(0, ridge - 0.15, 0)), Vector3(0.16, 0.22, s.hz * 2.0), PLANK.darkened(0.15))
	for i in 3:
		var z := -s.hz + 1.0 + i * (s.hz * 2.0 - 2.0) / 2.0
		k.box(MeshKit.xf(Vector3(0, top + 0.05, z)), Vector3(s.hx * 2.0, 0.16, 0.14), PLANK.darkened(0.1))


## Rows of wooden shakes with moss patches on a roof slab.
static func _shake_rows(k: MeshKit, center: Vector3, rot: Vector3, span: float, depth: float, color: Color) -> void:
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	var rows := int(span / 0.35)
	for i in rows:
		var u := -span * 0.5 + (i + 0.5) * span / rows
		var p := center + basis * Vector3(u, 0, 0)
		k.box(Transform3D(basis * Basis(Vector3.FORWARD, deg_to_rad(4.0)), p), Vector3(span / rows + 0.04, 0.04, depth), k.vary(color, 0.08))
	for i in 7:
		var p := center + basis * Vector3(k.rng.randf_range(-span * 0.4, span * 0.4), 0.04, k.rng.randf_range(-depth * 0.45, depth * 0.45))
		k.flat(Transform3D(basis, p), k.splotch(k.rng.randf_range(0.3, 0.6), 8), Color("5a6e34"))


## Stone chimney outside the +X wall.
static func _chimney(k: MeshKit, s: CabinSpec, top: float) -> void:
	var x0 := s.hx - 0.05
	var height := top + s.rise + 0.3
	var c := Vector3(x0 + 0.45, 0, s.chimney_z)
	k.box_span(Transform3D.IDENTITY, Vector3(x0, -0.8, c.z - 0.5), Vector3(x0 + 0.9, top - 0.2, c.z + 0.5), STONE)
	k.box_span(Transform3D.IDENTITY, Vector3(x0 + 0.1, top - 0.2, c.z - 0.33), Vector3(x0 + 0.75, height, c.z + 0.33), STONE)
	k.box_span(Transform3D.IDENTITY, Vector3(x0 + 0.05, height, c.z - 0.38), Vector3(x0 + 0.8, height + 0.12, c.z + 0.38), STONE_DARK)
	k.box_span(Transform3D.IDENTITY, Vector3(x0 + 0.25, height + 0.05, c.z - 0.18), Vector3(x0 + 0.6, height + 0.13, c.z + 0.18), Color("1a1816"))
	for i in 40:
		var y := k.rng.randf_range(0.1, height - 0.3)
		var narrow := y > top - 0.2
		var hw := 0.33 if narrow else 0.5
		var out := x0 + (0.75 if narrow else 0.9) + 0.01
		var size := Vector3(0.04, k.rng.randf_range(0.12, 0.2), k.rng.randf_range(0.18, 0.3))
		var col := k.vary(STONE.lightened(0.12) if i % 2 == 0 else STONE.darkened(0.12), 0.1)
		match i % 3:
			0:
				k.box(MeshKit.xf(Vector3(out, y, c.z + k.rng.randf_range(-hw + 0.12, hw - 0.12))), size, col)
			1:
				k.box(MeshKit.xf(Vector3(k.rng.randf_range(x0 + 0.15, out - 0.15), y, c.z + hw + 0.01), Vector3(0, 90, 0)), size, col)
			_:
				k.box(MeshKit.xf(Vector3(k.rng.randf_range(x0 + 0.15, out - 0.15), y, c.z - hw - 0.01), Vector3(0, 90, 0)), size, col)


## Window: an opening already cut in the logs gets jambs, sill, head and a pane.
static func _window(k: MeshKit, s: CabinSpec, wall: int, center: float, half: float) -> void:
	var r := 0.15
	var y0 := s.floor_y + 0.95
	var y1 := s.floor_y + 1.95
	var along_x := wall < 2
	var side := 1.0 if wall % 2 == 0 else -1.0
	var plane := side * ((s.hz if along_x else s.hx) - r)
	var t := MeshKit.xf(Vector3(center, 0, plane) if along_x else Vector3(plane, 0, center),
		Vector3(0, 0 if along_x else 90, 0))
	var depth := 0.36
	k.box(t * MeshKit.xf(Vector3(-half - 0.05, (y0 + y1) * 0.5, 0)), Vector3(0.1, y1 - y0 + 0.2, depth), FRAME)
	k.box(t * MeshKit.xf(Vector3(half + 0.05, (y0 + y1) * 0.5, 0)), Vector3(0.1, y1 - y0 + 0.2, depth), FRAME)
	k.box(t * MeshKit.xf(Vector3(0, y0 - 0.05, 0.02 * side)), Vector3(half * 2 + 0.3, 0.08, depth + 0.08), FRAME)
	k.box(t * MeshKit.xf(Vector3(0, y1 + 0.05, 0)), Vector3(half * 2 + 0.2, 0.1, depth), FRAME)
	k.box(t * MeshKit.xf(Vector3(0, (y0 + y1) * 0.5, 0)), Vector3(0.05, y1 - y0, 0.06), FRAME)
	k.box(t * MeshKit.xf(Vector3(0, (y0 + y1) * 0.5 + 0.1, 0)), Vector3(half * 2, 0.05, 0.06), FRAME)
	k.use(MeshKit.CLOTH)
	k.quad_facing(t * Vector3(-half, y0, 0), t * Vector3(half, y0, 0), t * Vector3(half, y1, 0), t * Vector3(-half, y1, 0),
		GLASS, t.basis * Vector3.BACK)
	k.use(MeshKit.SOLID)


## Porch deck on +Z with posts, a shed roof, side rails and a skirt.
static func _porch(k: MeshKit, s: CabinSpec) -> void:
	var z0 := s.hz
	var z1 := s.hz + s.porch_depth
	var w := s.porch_half
	var f := s.floor_y
	var boards := int(w * 2.0 / 0.18)
	for i in boards:
		var x := -w + (i + 0.5) * w * 2.0 / boards
		k.box(MeshKit.xf(Vector3(x, f - 0.03, (z0 + z1) * 0.5)), Vector3(w * 2.0 / boards - 0.015, 0.06, z1 - z0), k.vary(Color("9a7650"), 0.08))
	k.box_span(Transform3D.IDENTITY, Vector3(-w, -0.7, z0), Vector3(w, f - 0.06, z1 - 0.05), Color("3e3228"))
	k.box_span(Transform3D.IDENTITY, Vector3(-w, -0.7, z1 - 0.05), Vector3(w, f - 0.06, z1), Color("5a4634"))
	var roof_lo := s.floor_y + s.wall_h - 0.4
	var roof_hi := s.floor_y + s.wall_h - 0.02
	for sx: float in [-1.0, 1.0]:
		k.box(MeshKit.xf(Vector3(sx * (w - 0.1), (f + roof_lo) * 0.5, z1 - 0.1)), Vector3(0.14, roof_lo - f, 0.14), Color("7a5a3a"))
		k.box(MeshKit.xf(Vector3(sx * (w - 0.08), f + 0.9, (z0 + z1) * 0.5)), Vector3(0.07, 0.07, z1 - z0), Color("7a5a3a"))
		k.box(MeshKit.xf(Vector3(sx * (w - 0.08), f + 0.45, (z0 + z1) * 0.5 + 0.2)), Vector3(0.05, 0.9, 0.05), Color("7a5a3a"))
	var a := Vector3(0, roof_hi, z0)
	var b := Vector3(0, roof_lo, z1 + 0.3)
	var slope := rad_to_deg(atan2(a.y - b.y, b.z - a.z))
	k.box(MeshKit.xf((a + b) * 0.5 + Vector3(0, 0.05, 0), Vector3(slope, 0, 0)), Vector3(w * 2.0 + 0.3, 0.05, a.distance_to(b)), s.roof_color)
	k.box(MeshKit.xf((a + b) * 0.5, Vector3(slope, 0, 0)), Vector3(w * 2.0 + 0.25, 0.06, a.distance_to(b) - 0.04), s.roof_under)
	k.box(MeshKit.xf(Vector3(0, roof_lo - 0.08, z1 - 0.1)), Vector3(w * 2.0, 0.14, 0.12), Color("7a5a3a"))


static func _porch_steps(k: MeshKit, s: CabinSpec) -> void:
	var z1 := s.hz + s.porch_depth
	for i in 2:
		var h := s.floor_y * (2 - i) / 3.0
		k.box_span(Transform3D.IDENTITY, Vector3(-0.8, -0.3, z1 + i * 0.3), Vector3(0.8, h, z1 + (i + 1) * 0.3), Color("8a6a46").darkened(i * 0.05))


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


## A door leaf (planks with a Z brace) hinged at t's origin, opening along +X.
static func _door_leaf(k: MeshKit, t: Transform3D, width: float, height: float) -> void:
	var c := Color("7a5236")
	var planks := 5
	for i in planks:
		k.box(t * MeshKit.xf(Vector3((i + 0.5) * width / planks, height * 0.5, 0)), Vector3(width / planks - 0.01, height - 0.04, 0.05), k.vary(c, 0.08))
	for y: float in [0.3, height - 0.3]:
		k.box(t * MeshKit.xf(Vector3(width * 0.5, y, -0.04)), Vector3(width - 0.1, 0.12, 0.03), c.darkened(0.15))
	var brace_len := Vector2(width - 0.2, height - 0.6).length()
	var brace_angle := rad_to_deg(atan2(height - 0.6, width - 0.2))
	k.box(t * MeshKit.xf(Vector3(width * 0.5, height * 0.5, -0.04), Vector3(0, 0, brace_angle)), Vector3(brace_len, 0.1, 0.03), c.darkened(0.15))
	k.cyl_between(t * Vector3(width - 0.1, 1.0, 0.03), t * Vector3(width - 0.1, 1.0, 0.07), 0.03, 0.03, 8, Color("2a2a2a"))


## A rug of w x d (half sizes) with a border.
static func _rug(k: MeshKit, t: Transform3D, w: float, d: float, body: Color, border: Color) -> void:
	k.box(t, Vector3(w * 2.0, 0.01, d * 2.0), border)
	k.box(t * MeshKit.xf(Vector3(0, 0.003, 0)), Vector3(w * 2.0 - 0.2, 0.01, d * 2.0 - 0.2), body)
	for i in 3:
		k.box(t * MeshKit.xf(Vector3(-w * 0.5 + i * w * 0.5, 0.006, 0)), Vector3(0.06, 0.01, d * 2.0 - 0.3), border)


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
		k.box(gate * MeshKit.xf(Vector3(0.1 + i * 0.2, 0.65, 0.03)), Vector3(0.08, 1.1, 0.025), Color("d8d0bc"))
	k.box(gate * MeshKit.xf(Vector3(GATE_HALF, 0.62, -0.03), Vector3(0, 0, 47)), Vector3(1.1, 0.07, 0.03), Color("8a7a62"))
	# Beds of vegetables.
	var greens := [Color("4e7e34"), Color("6a9a42"), Color("3e6a2e")]
	for row in 4:
		var z := GARDEN_MIN.y + 1.0 + row * 1.5
		k.box_span(Transform3D.IDENTITY, Vector3(GARDEN_MIN.x + 0.8, -0.1, z - 0.4), Vector3(GARDEN_MAX.x - 0.8, 0.08, z + 0.4), Color("5a3e2a"))
		var x := GARDEN_MIN.x + 1.1
		while x < GARDEN_MAX.x - 1.0:
			if row == 3:
				k.blob(MeshKit.xf(Vector3(x, 0.15, z)), Vector3(0.22, 0.17, 0.2), Color("d87a2a"), 1)
				k.blob(MeshKit.xf(Vector3(x + 0.3, 0.1, z + 0.15)), Vector3(0.3, 0.06, 0.25), greens[0], 0, 0.2)
				x += 0.9
			else:
				k.blob(MeshKit.xf(Vector3(x, 0.15, z)), Vector3(0.2, 0.14, 0.2), greens[(row + int(x)) % 3], 1, 0.15)
				x += 0.45
	# Bean poles in teepees.
	for tp: Vector3 in [Vector3(GARDEN_MAX.x - 1.4, 0, GARDEN_MIN.y + 1.0), Vector3(GARDEN_MAX.x - 1.4, 0, GARDEN_MIN.y + 2.6)]:
		for i in 4:
			var a := TAU * i / 4.0
			var foot := tp + Vector3(cos(a), 0, sin(a)) * 0.45
			k.cyl_between(foot, tp + Vector3(0, 2.0, 0), 0.02, 0.015, 4, Color("8a7050"), false)
			k.blob(MeshKit.xf(foot.lerp(tp + Vector3(0, 2.0, 0), 0.5)), Vector3(0.12, 0.5, 0.12), Color("5a8a3a"), 1, 0.3)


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
		k.box(MeshKit.xf(p + Vector3(0, h * 0.5, 0) + dir.cross(Vector3.UP) * 0.03, Vector3(0, yaw, 0)), Vector3(0.08, h, 0.02), k.vary(Color("d8d0bc"), 0.06))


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
