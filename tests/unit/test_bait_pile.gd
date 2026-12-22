extends GutTest
## Day 4's bait pile (PropsBaitPile): the heap at the bait site's centre,
## the bread bag of wolf paws lying on its front slope where a photo of the
## pile also catches it, the bear feeding at its edge, and the dropped
## collar and the brass on the ground close by (Spawner "center", "near",
## "anchor", "facing").

const SCRATCH_SAVE := "user://test_bait_pile_save.json"
const SITE := "bait_site_1"

var world: Node3D
var spawner: Spawner
var _save_path: String


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	DialogueRunner.stop_all()
	GameState.reset()
	Notebook.reset()
	TaskManager.start_day({})
	Content.clear_cache()
	world = Node3D.new()
	add_child_autofree(world)
	spawner = Spawner.new()
	spawner.name = "Spawns"
	world.add_child(spawner)


func after_each() -> void:
	SaveSystem.delete_save()
	SaveSystem.path = _save_path
	TaskManager.start_day({})
	GameState.reset()
	Notebook.reset()
	Content.clear_cache()


# --- Helpers ---------------------------------------------------------------------

## Flat ground round the bait site (the tests have no terrain).
func _add_ground() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	body.add_child(shape)
	world.add_child(body)
	body.global_position = Places.position(SITE) - Vector3(0.0, 0.5, 0.0)


func _spawn_day_4() -> void:
	spawner.spawn_day(Content.day(4).get("spawns", []))


func _node(id: String) -> Node3D:
	return spawner.nodes.get(id)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## What a photo from `eye`, looking at the pile, would have in it.
func _photo_from(eye: Vector3) -> Array[Node3D]:
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.global_position = eye
	camera.look_at(Places.position(SITE) + Vector3(0.0, 0.3, 0.0))
	camera.make_current()
	var photo := PhotoCamera.new()
	add_child_autofree(photo)
	photo.camera = camera
	await wait_physics_frames(3)
	var found := photo.subjects_in_view()
	camera.queue_free()
	return found


## A spot `distance` m from the pile, toward `place`, at eye height.
func _eye_toward(place: String, distance: float, turn_deg: float = 0.0) -> Vector3:
	var center := Places.position(SITE)
	var away := Places.position(place) - center
	away.y = 0.0
	away = away.normalized().rotated(Vector3.UP, deg_to_rad(turn_deg))
	return center + away * distance + Vector3(0.0, 1.6, 0.0)


# --- The prop --------------------------------------------------------------------

func test_the_pile_has_a_collider_anchors_and_no_sound() -> void:
	var pile := PropFactory.build("bait_pile")
	add_child_autofree(pile)
	assert_not_null(pile.find_children("*", "StaticBody3D", true, false).front(), "a body to walk round")
	for anchor in ["feed", "bag", "collar", "shell"]:
		assert_not_null(pile.get_node_or_null("Anchor_" + anchor), "anchor " + anchor)
	assert_true(pile.get_meta(&"follow_slope", false), "it lies along the slope")
	assert_true(pile.find_children("*", "AudioStreamPlayer3D", true, false).is_empty(), "the flies are silent")
	assert_true(pile.find_children("*", "AudioStreamPlayer", true, false).is_empty(), "the flies are silent")
	var bag := pile.get_node("Anchor_bag") as Node3D
	assert_gt(bag.position.y, 0.1, "the bag lies up on the heap")
	assert_lt(Vector2(bag.position.x, bag.position.z).length(), PropsBaitPile.COLLIDER_RADIUS, "within its foot")
	assert_lt(bag.position.z, 0.0, "on the front slope")
	var triangles := 0
	for mesh: MeshInstance3D in pile.find_children("*", "MeshInstance3D", true, false):
		triangles += mesh.mesh.get_faces().size() / 3
	assert_between(triangles, 1000, 40000, "detailed, but one cheap mesh")


func test_the_bag_is_looked_for_at_its_middle() -> void:
	var bag := PropFactory.build("paw_bag")
	add_child_autofree(bag)
	bag.global_position = Vector3(3.0, 2.0, -1.0)
	var point := PhotoCamera.check_point(bag)
	assert_almost_eq(point.y, 2.0 + PropsItems.BAG_MID_Y, 0.001, "at the bag, not 0.6 m above it")
	var crate := PropFactory.build("supply_crate")
	add_child_autofree(crate)
	crate.global_position = Vector3(1.0, 0.0, 1.0)
	assert_eq(PhotoCamera.check_point(crate), Vector3(1.0, 0.6, 1.0), "others as before")


# --- Day 4's spawns --------------------------------------------------------------

func test_day_4_puts_everything_round_the_pile() -> void:
	_spawn_day_4()
	var center := Places.position(SITE)
	var pile := _node("bait_pile_subject")
	var bag := _node("paw_bag_subject")
	var bear := _node("m31")
	assert_lt(_flat_distance(pile.global_position, center), 0.01, "the pile is the site's centre")
	var front := -pile.global_basis.z
	var to_edge := Places.position("burn_edge") - center
	assert_gt(front.dot(Vector3(to_edge.x, 0.0, to_edge.z).normalized()), 0.99, "it faces the burn edge")
	# The bag on the heap's front slope, a photo subject of its own.
	assert_lt(_flat_distance(bag.global_position, center), 0.8, "the bag is on the pile")
	assert_gt(bag.global_position.y - center.y, 0.1, "up on the heap, not under it")
	assert_true(bag.is_in_group(&"photo_subject"))
	assert_has(bag.get_meta(&"subjects", PackedStringArray()), "paw_bag_subject")
	assert_has(pile.get_meta(&"subjects", PackedStringArray()), "bait_pile_subject")
	# The bear at the heap's edge, facing it.
	var bear_at := _flat_distance(bear.global_position, center)
	assert_almost_eq(bear_at, PropsBaitPile.FEED_DISTANCE, 0.05, "the bear feeds at the edge")
	var ahead := -bear.global_basis.z
	var to_pile := center - bear.global_position
	assert_gt(ahead.dot(Vector3(to_pile.x, 0.0, to_pile.z).normalized()), 0.95, "nose to the pile")
	assert_gt(bear_at, PropsBaitPile.COLLIDER_RADIUS + 1.0, "not inside the heap")
	# The collar, the cut collar and the brass: close, not in it.
	for id in ["AF-5", "cut_collar_prop", "shell_bait"]:
		assert_between(_flat_distance(_node(id).global_position, center), 1.2, 4.0, id + " is by the pile")
	assert_lt(_flat_distance(_node("AF-5").global_position, _node("cut_collar_prop").global_position), 0.01,
		"the collar's signal comes from the cut collar")


func test_a_photo_of_the_pile_catches_the_bag() -> void:
	_add_ground()
	_spawn_day_4()
	var pile := _node("bait_pile_subject")
	var bag := _node("paw_bag_subject")
	for view: Array in [["burn_edge", 40.0, 0.0], ["burn_edge", 8.0, 0.0], ["burn_edge", 30.0, 70.0],
			["burn_edge", 30.0, -70.0]]:
		var found := await _photo_from(_eye_toward(view[0], view[1], view[2]))
		var where := "from %d m, %d deg round" % [view[1], view[2]]
		assert_has(found, pile, "the pile " + where)
		assert_has(found, bag, "the bag " + where)


# --- The content checks ----------------------------------------------------------

func test_the_validator_checks_where_spawns_go() -> void:
	Content._cache[Content.day_path(97)] = {"day": 97, "start_place": "cabin_porch",
		"spawns": [
			{"type": "animal", "kind": "grizzly", "id": "early", "place": SITE, "near": "pile", "anchor": "feed"},
			{"type": "subject", "id": "pile", "place": SITE, "scene": "bait_pile", "center": "yes", "facing": "nowhere"},
			{"type": "collar", "id": "c", "place": SITE, "near": "pile", "anchor": "trough"},
			{"type": "prop", "scene": "rifle_shell", "id": "s", "place": SITE, "anchor": "shell"},
			{"type": "prop", "scene": "rifle_shell", "id": "far", "place": "burn_edge", "near": "pile", "anchor": "shell"}],
		"tasks": [{"id": "t", "steps": [{"text": "x", "trigger": {"type": "hour", "hour": 9.0}}]}],
		"end": {"text": "y", "trigger": {"type": "hour", "hour": 10.0}}}
	var validator := ContentValidator.new()
	validator._check_day(97)
	var text := " ".join(validator.errors)
	assert_string_contains(text, "spawn early: near 'pile', which isn't spawned before it")
	assert_string_contains(text, "spawn pile: \"center\" must be true or false")
	assert_string_contains(text, "spawn pile.facing: unknown place 'nowhere'")
	assert_string_contains(text, "spawn c: 'pile' has no anchor 'trough'")
	assert_string_contains(text, "spawn s: \"anchor\" goes with \"near\"")
	assert_false(text.contains("spawn far:"), "its anchor is fine")
	assert_string_contains(" ".join(validator.warnings), "spawn far: near 'pile', which is at another place")
	assert_eq(validator.anchors_of("bait_pile"), PackedStringArray(["feed", "bag", "collar", "shell"]))
