extends GutTest
## The research cabin's windows (WorldBuilder, BuildingsCabins._sash_windows):
## each opens and shuts with E, its lower sash sliding up and back down and
## its prompt (data/system_text.json "cabin_window") saying which; mid-day
## saves keep them as they were; and a window is only picked when Cal looks
## at it, not when they look at the radio on the desk just under it.

const SCRATCH_SAVE := "user://test_cabin_windows_save.json"

var world: Node3D
var builder: WorldBuilder
var _save_path: String
var _text: Dictionary


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	world = Node3D.new()
	add_child_autofree(world)
	builder = WorldBuilder.new()
	builder.name = "Structures"
	world.add_child(builder)
	builder.build()
	_text = (Content.load_json("res://data/system_text.json") as Dictionary).get("cabin_window", {})


func after_each() -> void:
	SaveSystem.path = _save_path
	# Building the world moves places onto the buildings' anchors.
	Content.clear_cache()


func _sash(index: int) -> Node3D:
	return builder.buildings["research_cabin"].get_node("Window%d/LowerSash" % index) as Node3D


func _window(index: int) -> Interactable:
	return builder.fixtures["cabin_window_%d" % index]


func _open_list() -> Array:
	var out := []
	for i in builder.cabin_window_count():
		out.append(builder.cabin_window_open(i))
	return out


func test_the_prompts_are_in_system_text() -> void:
	assert_eq(_text.get("open"), "Open the window")
	assert_eq(_text.get("close"), "Close the window")


func test_every_window_starts_shut_and_offers_to_open() -> void:
	assert_eq(builder.cabin_window_count(), 5, "the research cabin has five windows")
	for i in builder.cabin_window_count():
		assert_false(builder.cabin_window_open(i), "window %d starts shut" % i)
		assert_almost_eq(_sash(i).position.y, 0.0, 0.001, "its lower sash down on the sill")
		assert_eq(_window(i).current_prompt(), _text["open"])


func test_using_a_window_slides_it_open_and_then_shut() -> void:
	var it := _window(1)
	it.use()
	assert_true(builder.cabin_window_open(1), "E opens it")
	assert_eq(it.current_prompt(), _text["close"])
	await wait_seconds(0.3)
	var y := _sash(1).position.y
	assert_between(y, 0.02, BuildingsCabins.SASH_LIFT - 0.02, "the sash slides up, not jumps")
	await wait_seconds(0.8)
	assert_almost_eq(_sash(1).position.y, BuildingsCabins.SASH_LIFT, 0.002, "and stops raised")
	assert_false(builder.cabin_window_open(0), "the other windows stay shut")
	it.use()
	assert_false(builder.cabin_window_open(1), "E again shuts it")
	assert_eq(it.current_prompt(), _text["open"])
	await wait_seconds(0.9)
	assert_almost_eq(_sash(1).position.y, 0.0, 0.002, "down on the sill again")


func test_a_mid_day_save_keeps_the_windows_as_they_were() -> void:
	builder.set_cabin_window(0, true, true)
	builder.set_cabin_window(3, true, true)
	assert_almost_eq(_sash(0).position.y, BuildingsCabins.SASH_LIFT, 0.0001, "instant sets need no wait")
	assert_eq(_window(3).current_prompt(), _text["close"])
	# Through JSON, as the save file stores it (game.gd: "windows").
	var saved: Variant = JSON.parse_string(JSON.stringify({"windows": builder.cabin_windows()}))
	builder.set_cabin_windows([false, false, false, false, false])
	assert_eq(_open_list(), [false, false, false, false, false])
	builder.set_cabin_windows((saved as Dictionary)["windows"])
	assert_eq(_open_list(), [true, false, false, true, false], "back as saved")
	assert_almost_eq(_sash(3).position.y, BuildingsCabins.SASH_LIFT, 0.0001)
	assert_almost_eq(_sash(1).position.y, 0.0, 0.0001)
	builder.set_cabin_windows([])
	assert_eq(_open_list(), [true, false, false, true, false], "a save from before windows opened changes nothing")


func test_open_air_comes_in_only_while_a_window_is_open() -> void:
	builder.set_cabin_window(2, true, true)
	var air := builder.buildings["research_cabin"].get_node_or_null("Window2/Air") as AudioStreamPlayer3D
	assert_not_null(air, "an open window lets the outdoors in")
	assert_true(air.playing)
	builder.set_cabin_window(2, false, true)
	assert_false(air.playing, "a shut one doesn't")


func test_a_window_is_picked_only_when_looked_at() -> void:
	var cam := Camera3D.new()
	world.add_child(cam)
	var interactor := Interactor.new()
	interactor.camera = cam
	world.add_child(interactor)
	# The west window (4) is right over the radio on the desk.
	var cabin: Node3D = builder.buildings["research_cabin"]
	var radio := builder.anchor_of("research_cabin", "Anchor_radio")
	var eye := cabin.to_global(Vector3(-2.3, 0.55 + 1.6, -0.5))
	cam.global_transform = Transform3D(Basis.looking_at(_window(4).global_position - eye), eye)
	assert_eq(interactor._find(), _window(4), "looking at the window picks the window")
	var radio_it: Interactable = builder.fixtures["cabin_radio"]
	cam.global_transform = Transform3D(Basis.looking_at(radio_it.global_position - eye), eye)
	assert_eq(interactor._find(), radio_it, "the radio's prompt, just above the sash, still picks the radio")
	cam.global_transform = Transform3D(Basis.looking_at(radio.global_position - eye), eye)
	assert_ne(interactor._find(), _window(4), "looking down at the radio picks no window")
	cam.global_transform = Transform3D(Basis.looking_at(cabin.to_global(Vector3(-2.0, 0.55, 2.5)) - eye), eye)
	assert_ne(interactor._find(), _window(4), "looking away picks no window")
