extends GutTest
## Day 3's trail cameras: the resupply hands Cal three (a counted item the
## hotbar shows), each is strapped to the flagged stake at its spot in the
## gorge (Spawner's "from_item" props, FlaggedPost), by Cal's hands when the
## game shows them (CameraStrapping), and what's put up stays put through
## saves and on every later day.

const SCRATCH_SAVE := "user://test_trail_cameras_save.json"
const STEP := 1.0 / 30.0
const Hotbar := preload("res://scenes/ui/hud/hotbar.gd")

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

## A day's trail camera spawns, without its people and animals.
func _camera_spawns(day: int) -> Array:
	return (Content.day(day).get("spawns", []) as Array).filter(func(s: Dictionary) -> bool:
		return str(s.get("scene", "")) == "trail_camera")


func _post(id: String) -> FlaggedPost:
	return spawner.posts.get(id)


func _use(id: String) -> Interactable:
	return _post(id).get_node_or_null("Use") as Interactable


func _camera(id: String) -> Node3D:
	return _post(id).get_node("Thing") as Node3D


## The hours Cal has had cameras for, as begin_day sets day 3 up.
func _start_day_3() -> void:
	var data := Content.day(3)
	GameState.day = 3
	GameState.set_items(data.get("items", []))
	GameState.apply(data.get("on_start", []))
	TaskManager.start_day(data)
	spawner.spawn_day(_camera_spawns(3))


func _cameras_progress() -> int:
	return int(TaskManager.progress.get("cameras", -1))


func _note_texts() -> Array:
	return Notebook.notes.map(func(n: Dictionary) -> String: return str(n.get("text", "")))


# --- Getting the cameras -----------------------------------------------------------

func test_day_3_hands_cal_three_cameras() -> void:
	_start_day_3()
	assert_true(GameState.has_item("trail_cameras"), "they come in Cal's kit")
	assert_eq(GameState.item_count("trail_cameras"), 3)
	var ruth := str(Content.dialogue("day03_morning")["nodes"]["n07"]["text"])
	assert_string_contains(ruth, "three trail cameras", "Ruth says the resupply brought them")
	var flagging := str(Content.dialogue("day03_morning")["nodes"]["n04"]["text"])
	assert_string_contains(flagging, "flagging", "and how to find the spots")


func test_the_hotbar_shows_how_many_are_left() -> void:
	var hotbar: Hotbar = Hotbar.new()
	add_child_autofree(hotbar)
	var items: Array[String] = ["radio", "trail_cameras"]
	hotbar.set_items(items, 1, {"trail_cameras": 3})
	assert_eq(hotbar.selected_name(), "Trail cameras ×3")
	assert_eq(hotbar.count_text(1), "×3")
	assert_eq(hotbar.count_text(0), "", "the radio has no count")
	hotbar.set_items(items, 1, {"trail_cameras": 2})
	assert_eq(hotbar.selected_name(), "Trail cameras ×2")
	assert_eq(hotbar.count_text(1), "×2")
	hotbar.set_items(items, 0, {"trail_cameras": 2})
	assert_eq(hotbar.selected_name(), "Radio")


func test_counted_items_go_one_at_a_time() -> void:
	GameState.apply([{"item": "trail_cameras", "count": 2}])
	assert_eq(GameState.item_count("trail_cameras"), 2)
	assert_true(GameState.use_one("trail_cameras"))
	assert_eq(GameState.item_count("trail_cameras"), 1)
	assert_true(GameState.use_one("trail_cameras"))
	assert_false(GameState.has_item("trail_cameras"), "the last one leaves the kit")
	assert_false(GameState.use_one("trail_cameras"), "none left")
	GameState.give_item("radio")
	assert_eq(GameState.item_count("radio"), 1, "an item without a count is one")


# --- Putting them up ---------------------------------------------------------------

func test_each_spot_is_flagged_and_waiting() -> void:
	_start_day_3()
	for id: String in ["cam1", "cam2", "cam3"]:
		var post := _post(id)
		assert_not_null(post, "%s has a stake" % id)
		assert_not_null(post.get_node_or_null("flagged_stake/Tails"), "with orange flagging tape on it")
		assert_false(post.is_up(), "no camera yet")
		assert_false(_camera(id).visible)
		assert_true(_use(id).enabled)
		assert_eq(_use(id).current_prompt(), "Strap a trail camera here")


func test_strapping_a_camera_at_a_spot() -> void:
	_start_day_3()
	_use("cam1").use()
	assert_true(_post("cam1").is_up(), "the camera is on the stake")
	assert_true(_camera("cam1").visible)
	assert_almost_eq(_camera("cam1").global_position.y - _post("cam1").global_position.y, 1.2, 0.01,
		"at chest height")
	assert_eq(GameState.item_count("trail_cameras"), 2, "one fewer in the kit")
	assert_true(GameState.is_set("cam1_set"))
	assert_true(GameState.is_placed("cam1"))
	assert_has(_note_texts(), "Camera 1: lower gorge ledge. Chest height, angled across the game trail.")
	assert_false(_use("cam1").enabled, "done with")
	assert_true(spawner.used_today.has("cam1"), "a mid-day save remembers it")
	assert_false(_post("cam2").is_up(), "the others wait")
	assert_true(_use("cam2").enabled)


func test_the_cameras_go_up_in_any_order() -> void:
	_start_day_3()
	_use("cam3").use()
	_use("cam1").use()
	assert_eq(_cameras_progress(), 0, "Hollis first, as the task says")
	TaskManager.notify("talk", {"npc": "hollis"})
	assert_eq(_cameras_progress(), 2, "the step for camera 1 is done at once")
	_use("cam2").use()
	assert_eq(_cameras_progress(), 4, "and camera 3's after camera 2")
	assert_false(GameState.has_item("trail_cameras"), "the last one leaves the kit")
	assert_eq(GameState.item_count("trail_cameras"), 0)


func test_without_a_camera_nothing_goes_up() -> void:
	_start_day_3()
	GameState.remove_item("trail_cameras")
	watch_signals(spawner)
	_use("cam1").use()
	assert_signal_emitted_with_parameters(spawner, "put_up_refused", ["trail_cameras"])
	assert_false(_post("cam1").is_up())
	assert_false(GameState.is_set("cam1_set"))
	assert_false(GameState.is_placed("cam1"))
	assert_true(_use("cam1").enabled, "it can be done once Cal has one")
	var text := Content.load_json("res://data/system_text.json") as Dictionary
	assert_ne(str((text["put_up_without"] as Dictionary).get("trail_cameras", "")), "", "the game says why")


# --- Saves and later days ----------------------------------------------------------

func test_a_mid_day_save_keeps_the_count_and_the_cameras_up() -> void:
	_start_day_3()
	_use("cam1").use()
	var data := SaveSystem.snapshot()
	data["extra"] = {"day": 3, "mid_day": {"used": spawner.used_today.keys()}}
	assert_true(SaveSystem.save_data(data))
	GameState.reset()
	spawner.spawn_day(_camera_spawns(3))
	assert_false(_post("cam1").is_up(), "a fresh game has nothing up")
	# Continue, as Game does it: the save, the day's kit, the spawns, the save again.
	var saved := SaveSystem.read_save()
	assert_true(SaveSystem.restore(saved))
	GameState.set_items(Content.day(3).get("items", []))
	spawner.spawn_day(_camera_spawns(3))
	assert_true(_post("cam1").is_up(), "the camera Cal put up is still there")
	SaveSystem.restore(saved)
	spawner.restore_used((saved["extra"] as Dictionary)["mid_day"]["used"])
	assert_eq(GameState.item_count("trail_cameras"), 2, "two left to put up")
	assert_true(_post("cam1").is_up())
	assert_false(_use("cam1").enabled)
	assert_false(_post("cam2").is_up())
	assert_true(_use("cam2").enabled)
	_use("cam2").use()
	assert_eq(GameState.item_count("trail_cameras"), 1)


func test_a_checkpoint_from_before_takes_it_down_again() -> void:
	_start_day_3()
	var before := SaveSystem.snapshot()
	_use("cam1").use()
	SaveSystem.restore(before)
	assert_false(_post("cam1").is_up(), "back as it was")
	assert_true(_use("cam1").enabled)
	assert_eq(GameState.item_count("trail_cameras"), 3)
	assert_false(spawner.used_today.has("cam1"))


func test_cameras_put_up_stand_on_later_days() -> void:
	_start_day_3()
	for id: String in ["cam1", "cam2", "cam3"]:
		_use(id).use()
	var at := _post("cam2").global_position
	var facing := _post("cam2").global_basis.z
	# Day 4 places none of its own.
	GameState.set_items(Content.day(4).get("items", []))
	spawner.spawn_day([])
	for id: String in ["cam1", "cam2", "cam3"]:
		assert_not_null(_post(id), "%s still stands" % id)
		assert_true(_post(id).is_up())
		assert_null(_use(id), "nothing to do with it today")
	assert_almost_eq(_post("cam2").global_position.distance_to(at), 0.0, 0.001, "where Cal put it")
	assert_almost_eq(_post("cam2").global_basis.z.dot(facing), 1.0, 0.001, "facing as it was")
	# Day 5's card swaps are those same cameras.
	spawner.spawn_day(_camera_spawns(5))
	assert_true(_post("cam1").is_up())
	assert_eq(_use("cam1").current_prompt(), "Swap the memory card")
	_use("cam1").use()
	assert_has(_note_texts(), "Memory card from trail camera 1 bagged.")


func test_starting_on_a_later_day_puts_them_up() -> void:
	var game := Game.new()
	game._fast_forward_to(5)
	game.free()
	for i in 3:
		assert_true(GameState.is_placed("cam%d" % (i + 1)), "camera %d is up" % (i + 1))
		assert_true(GameState.is_set("cam%d_set" % (i + 1)))
	spawner.spawn_day(_camera_spawns(5))
	assert_true(_post("cam3").is_up(), "day 5 finds them strapped up")


func test_the_story_data_checks_out() -> void:
	var real := ContentValidator.new()
	assert_true(real.run(), str(real.errors))
	Content._cache[Content.day_path(96)] = {"day": 96, "start_place": "cabin_porch",
		"on_start": [{"item": "trail_cameras", "count": 0}, {"count": 2}],
		"spawns": [
			{"type": "prop", "scene": "trail_camera", "place": "gorge_cam_1", "id": "a", "from_item": "drone"},
			{"type": "sample", "place": "gorge_cam_2", "id": "b", "from_item": "trail_cameras"},
			{"type": "prop", "scene": "trail_camera", "place": "gorge_cam_3", "id": "c", "from_item": "trail_cameras",
				"once": true}],
		"tasks": [{"id": "t", "steps": [{"text": "x", "trigger": {"type": "hour", "hour": 9.0}}]}],
		"end": {"text": "y", "trigger": {"type": "hour", "hour": 10.0}}}
	var validator := ContentValidator.new()
	validator._check_day(96)
	var text := " ".join(validator.errors)
	assert_string_contains(text, "\"count\" must be a whole number")
	assert_string_contains(text, "\"count\" goes with \"item\"")
	assert_string_contains(text, "spawn a: unknown item 'drone'")
	assert_string_contains(text, "spawn b: only a prop can be put up")
	assert_string_contains(" ".join(validator.warnings), "spawn c: a stake is done with")


# --- Where they look and Cal's hands -------------------------------------------------

func test_the_camera_looks_across_the_trail() -> void:
	var at := Places.position("gorge_cam_1")
	# A straight trail running north and south 3 m east of the spot.
	var trails := Node3D.new()
	world.add_child(trails)
	var path := Path3D.new()
	var curve := Curve3D.new()
	curve.add_point(at + Vector3(3.0, 0.0, 30.0))
	curve.add_point(at + Vector3(3.0, 0.0, -30.0))
	path.curve = curve
	trails.add_child(path)
	spawner.trails = trails
	spawner.spawn_day(_camera_spawns(3))
	var lens := -_post("cam1").global_basis.z
	assert_gt(lens.dot(Vector3.RIGHT), cos(deg_to_rad(35.0)), "it looks over the trail")
	assert_between(absf(lens.dot(Vector3.FORWARD)), 0.2, 0.6, "angled across it, not along it")
	assert_gt(_post("cam1").stand.global_position.x - at.x, 0.3, "Cal straps it from the trail side")
	assert_eq(FlaggedPost.lens_direction(at, Vector3.INF, Vector3.ZERO), Vector3.FORWARD, "no trail near")


func test_cals_hands_strap_it_up() -> void:
	var ground := StaticBody3D.new()
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4000.0, 1.0, 4000.0)
	box.shape = shape
	box.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(box)
	world.add_child(ground)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	world.add_child(player)
	var camera := player.get_node("Neck/Bob/Head/Camera3D") as Camera3D
	var arms := FirstPersonArms.new()
	arms.player = player
	camera.add_child(arms)
	var strapping := CameraStrapping.new()
	strapping.spawner = spawner
	strapping.arms = arms
	world.add_child(strapping)
	_start_day_3()
	var post := _post("cam1")
	# Cal walks up to the stake from in front of where the lens will be.
	player.global_position = post.stand.global_position + post.stand.global_basis.z * 1.2
	player.reset_physics_interpolation()
	await wait_physics_frames(2)
	_use("cam1").use()
	assert_true(arms.is_playing(), "Cal's hands do it")
	assert_true(player.busy)
	assert_false(post.is_up(), "not until the hands get it there")
	assert_eq(GameState.item_count("trail_cameras"), 3)
	assert_almost_eq(player.global_position.distance_to(post.stand.global_position), 0.0, 0.05, "Cal steps up to it")
	var up_at := -1.0
	var t := 0.0
	while arms.is_playing() and t < 6.0:
		arms.advance(STEP)
		t += STEP
		if up_at < 0.0 and post.is_up():
			up_at = t
	assert_false(arms.is_playing(), "the clip ends")
	assert_between(up_at, 0.3, 1.0, "the camera goes on as the hands reach the stake")
	assert_true(GameState.is_set("cam1_set"))
	assert_eq(GameState.item_count("trail_cameras"), 2)
	assert_false(player.busy, "Cal can move again")
	assert_false(arms.visible, "the arms hide again")


func test_cut_short_it_still_goes_up() -> void:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	world.add_child(player)
	var camera := player.get_node("Neck/Bob/Head/Camera3D") as Camera3D
	var arms := FirstPersonArms.new()
	arms.player = player
	camera.add_child(arms)
	var strapping := CameraStrapping.new()
	strapping.spawner = spawner
	strapping.arms = arms
	world.add_child(strapping)
	_start_day_3()
	var post := _post("cam2")
	player.global_position = post.stand.global_position
	_use("cam2").use()
	assert_true(arms.is_playing())
	arms.cancel()
	assert_true(post.is_up(), "a cut or a fall doesn't leave it half done")
	assert_true(GameState.is_set("cam2_set"))
