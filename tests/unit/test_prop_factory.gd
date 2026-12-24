extends GutTest
## PropFactory builds every prop, building and person from code.

const BUILDING_ANCHORS := {
	"research_cabin": ["Anchor_radio", "Anchor_desk", "Anchor_cards", "Anchor_bed", "Anchor_wall", "Anchor_door", "Anchor_locker",
		"Anchor_spawn", "Anchor_porch"],
	"june_cabin": ["Anchor_bed", "Anchor_gate", "Anchor_porch", "Anchor_spawn"],
	"rook_cabin": ["Anchor_bed", "Anchor_door", "Anchor_spawn"],
	"outfitter_camp": ["Anchor_tent", "Anchor_truck", "Anchor_table"],
	"drill_camp": ["Anchor_office", "Anchor_gate", "Anchor_rig", "Anchor_lease_map", "Anchor_trailer_door"],
	"helipad": ["Anchor_pad"],
	"trailhead": ["Anchor_kiosk"],
	"mine_portal": ["Anchor_inside", "Anchor_outside"],
	"mine_tunnels": ["Anchor_mine_inside", "Anchor_mine_fork", "Anchor_mine_bats", "Anchor_mine_wolverine",
		"Anchor_mine_collapse", "Anchor_mine_skeleton", "Anchor_mine_danny", "Anchor_mine_air_shaft"],
}
## Small things the player can walk over; everything else needs a collider.
const NO_COLLIDER := ["rifle_shell", "letter", "notebook", "logbook", "blood_trail", "skeleton", "raven_skull_note",
	"cut_collar", "paw_bag", "collar_sack", "wind_chimes", "lantern", "food_bag", "survey_map", "card_reader",
	"look_spot", "raven_skull_door"]
## Nothing to see: a spot to E at something the world already has.
const INVISIBLE := ["look_spot"]


func _visual_count(node: Node) -> int:
	return node.find_children("*", "MeshInstance3D", true, false).size() \
		+ node.find_children("*", "Decal", true, false).size()


func test_every_kind_builds_with_a_mesh() -> void:
	assert_gt(PropFactory.kinds().size(), 35, "props and buildings are listed")
	for kind: String in PropFactory.kinds():
		assert_true(PropFactory.has(kind), kind)
		var node := PropFactory.build(kind)
		assert_not_null(node, kind)
		if node == null:
			continue
		if kind not in INVISIBLE:
			assert_gt(_visual_count(node), 0, "%s has something to see" % kind)
		node.free()


func test_solid_kinds_have_colliders() -> void:
	for kind: String in PropFactory.kinds():
		if kind in NO_COLLIDER:
			continue
		var node := PropFactory.build(kind)
		var shapes := node.find_children("*", "CollisionShape3D", true, false)
		assert_gt(shapes.size(), 0, "%s has a collider" % kind)
		node.free()


func test_buildings_have_their_anchors() -> void:
	for building: String in BUILDING_ANCHORS:
		var node := PropFactory.build(building)
		for anchor: String in BUILDING_ANCHORS[building]:
			assert_not_null(node.find_child(anchor, true, false), "%s has %s" % [building, anchor])
		node.free()


func test_mine_has_a_hidden_collapse_blocker() -> void:
	var tunnels := PropFactory.build("mine_tunnels")
	var blocker := tunnels.find_child("CollapseBlocker", true, false) as CollapseBlocker
	assert_not_null(blocker)
	assert_false(blocker.visible, "starts hidden")
	for shape: CollisionShape3D in blocker.find_children("*", "CollisionShape3D", true, false):
		assert_true(shape.disabled, "starts without collision")
	assert_not_null(tunnels.find_child("ShaftLight", true, false))
	tunnels.free()


func test_mine_anchors_sit_on_the_floor() -> void:
	var tunnels := PropFactory.build("mine_tunnels")
	for anchor: String in BUILDING_ANCHORS["mine_tunnels"]:
		var marker := tunnels.find_child(anchor, true, false) as Node3D
		assert_almost_eq(marker.position.y, 0.0, 0.001, anchor)
	tunnels.free()


func test_lights_and_moving_parts_are_named() -> void:
	var cabin := PropFactory.build("research_cabin")
	assert_true(cabin.find_child("CabinLight", true, false) is OmniLight3D)
	cabin.free()
	var heli := PropFactory.build("helicopter")
	assert_not_null(heli.find_child("Rotor", true, false))
	heli.free()


func test_unknown_kind_gives_a_placeholder() -> void:
	assert_false(PropFactory.has("no_such_thing"))
	var node := PropFactory.build("no_such_thing")
	assert_not_null(node)
	assert_gt(_visual_count(node), 0)
	node.free()


func test_every_look_builds_a_figure() -> void:
	for look: String in NpcLooks.NAMES:
		var figure := PropFactory.build_npc(look)
		assert_true(figure is NpcFigure, look)
		assert_eq(figure.look_name, look)
		assert_gt(_visual_count(figure), 3, "%s has body parts" % look)
		assert_eq(figure.find_children("*", "CollisionShape3D", true, false).size(), 1, "%s has one collider" % look)
		figure.free()


func test_unknown_look_falls_back_to_hiker() -> void:
	var figure := PropFactory.build_npc("astronaut")
	assert_eq(figure.look_name, "hiker")
	figure.free()


func test_figure_turns_toward_a_point_off_to_the_side() -> void:
	var figure := PropFactory.build_npc("ranger")
	add_child_autofree(figure)
	figure.face(figure.global_position + Vector3(-5.0, 1.6, 0.0))
	for i in 120:
		figure._process(1.0 / 30.0)
		figure.face(figure.global_position + Vector3(-5.0, 1.6, 0.0))
	var body := figure.get_node("Body") as Node3D
	var head := body.get_node("Torso/Head") as Node3D
	var forward := (head.global_basis * Vector3.FORWARD).normalized()
	assert_gt(forward.dot(Vector3.LEFT), 0.8, "looks at the point")
	figure.set_talking(true)
	figure._process(0.5)
	assert_true(figure._talking)


func test_the_cabin_door_has_a_mount_on_its_outside_face_that_swings_with_it() -> void:
	var cabin := PropFactory.build("research_cabin")
	add_child_autofree(cabin)
	var hinge := cabin.get_node("DoorHinge") as Node3D
	var mount := hinge.get_node("Mount") as Node3D
	assert_true(mount.is_in_group(&"mount_cabin_door"), "the spawner finds it by its group")
	assert_almost_eq(mount.position.z, BuildingsCabins.DOOR_FACE, 0.001, "on the planks, porch side")
	assert_between(mount.position.x, -1.2, 0.0, "on the leaf")
	var note := PropFactory.build("raven_skull_door")
	mount.add_child(note)
	hinge.rotation_degrees.y = 0.0
	var shut := note.global_position
	hinge.rotation_degrees.y = BuildingsCabins.DOOR_OPEN_DEG
	assert_gt(note.global_position.distance_to(shut), 0.3, "it swings with the door")


func test_office_trailer_door_swings_and_says_so() -> void:
	var camp := PropFactory.build("drill_camp")
	add_child_autofree(camp)
	var door := camp.find_child("TrailerDoor", true, false) as HingedDoor
	assert_not_null(door, "the drill camp's office trailer has a door")
	if door == null:
		return
	var heard: Array[bool] = []
	door.moved.connect(func(open: bool) -> void: heard.append(open))
	door.set_open(true, true)
	assert_true(door.is_open, "it opens")
	assert_almost_eq(door.rotation_degrees.y, door.open_deg, 0.5, "swung all the way")
	door.set_open(true, true)
	door.set_open(false, true)
	assert_eq(heard, [true, false] as Array[bool], "each change is heard once")
	assert_almost_eq(door.rotation_degrees.y, 0.0, 0.5, "shut again")
