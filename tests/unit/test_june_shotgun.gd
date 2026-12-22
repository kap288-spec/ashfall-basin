extends GutTest
## June Whitlock's shotgun (NpcFigure, NpcPoses.cradled_gun, PropsItems):
## broken open under her left arm wherever she stands outdoors, riding on her
## arm, its barrels at the ground and never at whoever she's facing; indoors
## she leaves it leaning by her cabin door (Spawner, june_cabin Anchor_gun).

const SCRATCH_SAVE := "user://test_june_shotgun_save.json"

var world: Node3D
var builder: WorldBuilder
var _save_path: String


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	world = Node3D.new()
	add_child_autofree(world)
	builder = WorldBuilder.new()
	builder.name = "Structures"
	world.add_child(builder)
	builder.build()


func after_each() -> void:
	SaveSystem.path = _save_path
	# Building the world moves places onto the buildings' anchors.
	Content.clear_cache()


## Every day June is in the world, as [day, her spawn].
func _june_days() -> Array:
	var out := []
	var n := 1
	while FileAccess.file_exists(Content.day_path(n)):
		for spec: Variant in Content.day(n).get("spawns", []):
			if spec is Dictionary and spec.get("type", "") == "npc" and spec.get("look", "") == "old_woman":
				out.append([n, spec])
		n += 1
	return out


func test_june_is_in_the_story() -> void:
	assert_gt(_june_days().size(), 0, "June is spawned on some day")


func test_she_carries_it_outdoors_and_props_it_by_the_door_indoors() -> void:
	var outdoors := 0
	var rest := builder.anchor_of("june_cabin", "Anchor_gun")
	assert_not_null(rest, "June's cabin has a place for the gun by the door")
	for entry: Array in _june_days():
		var day: int = entry[0]
		var spec: Dictionary = entry[1]
		var spawner := Spawner.new()
		world.add_child(spawner)
		spawner.spawn_day([spec])
		var june := spawner.nodes[str(spec["id"])] as NpcFigure
		var leaning := spawner.get_node_or_null("LeaningShotgun") as Node3D
		if Content.place(str(spec["place"])).has("y"):
			assert_false(june.holds_gun(), "day %d: indoors the gun is out of her hands" % day)
			assert_not_null(leaning, "day %d: it leans by her door" % day)
			if leaning:
				assert_almost_eq(leaning.global_position.distance_to(rest.global_position), 0.0, 0.01)
		else:
			outdoors += 1
			assert_true(june.holds_gun(), "day %d: outdoors June has her shotgun" % day)
			assert_null(leaning, "day %d: and none is left lying about" % day)
		spawner.free()
	assert_gt(outdoors, 0, "she's met outdoors at least once")


func test_the_gun_rides_on_her_arm_and_points_at_the_ground() -> void:
	var june := PropFactory.build_npc("old_woman")
	world.add_child(june)
	june.set_talking(true)
	var body := june.get_node("Body") as Node3D
	var gun := june.find_child("Shotgun", true, false) as Node3D
	assert_not_null(gun, "June has a shotgun")
	assert_eq(str(gun.get_parent().name), "Elbow", "on her forearm, so it moves with her")
	assert_eq(str(gun.get_parent().get_parent().name), "ArmL", "her left arm")
	var drop := Basis(Vector3.RIGHT, -deg_to_rad(PropsItems.SHOTGUN_OPEN_DEG))
	for i in 90:
		june._process(1.0 / 30.0)
		if i % 15 != 0:
			continue
		# In her own frame: she faces -Z; whoever she talks to stands there.
		var xf := body.global_transform.affine_inverse() * gun.global_transform
		var along := (xf.basis * (drop * Vector3.FORWARD)).normalized()
		var muzzle := xf * (drop * Vector3(0.0, 0.021, -0.46))
		assert_lt(along.y, -0.75, "the barrels hang at the ground")
		assert_lt(muzzle.y, 0.75, "the muzzles are below her hips")
		var hit := muzzle + along * (-muzzle.y / along.y)
		assert_lt(Vector2(hit.x, hit.z).length(), 1.0, "the bore meets the ground within a step of her feet")


func test_without_a_gun_indoors_her_hands_are_as_ever() -> void:
	var june := PropFactory.build_npc("old_woman", false)
	world.add_child(june)
	assert_false(june.holds_gun())
	assert_not_null(june.find_child("Stick", true, false), "she still has her stick")
	var hiker := PropFactory.build_npc("hiker")
	world.add_child(hiker)
	assert_false(hiker.holds_gun(), "only June carries a gun")
