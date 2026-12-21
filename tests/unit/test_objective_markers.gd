extends GutTest
## Objective markers: where a task step points on the minimap and the field
## map (ObjectiveMarkers), the tracker that keeps markers current, the
## content check for a step's "markers" list, and the minimap's showing and
## hiding.

const ObjectiveMarkers := preload("res://scenes/ui/map/objective_markers.gd")
const ObjectiveTracker := preload("res://scenes/ui/map/objective_tracker.gd")
const GAME_UI := preload("res://scenes/ui/game_ui.tscn")
const TEST_SETTINGS := "user://test_minimap_settings.cfg"


func before_each() -> void:
	DialogueRunner.stop_all()
	GameState.reset()
	Notebook.reset()
	TaskManager.start_day({})
	Content.clear_cache()


func after_all() -> void:
	TaskManager.start_day({})
	Content.clear_cache()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _at(place: String) -> Vector2:
	return Content.place_xz(place)


func _points(trigger: Dictionary, spawns: Array = []) -> PackedVector2Array:
	return ObjectiveMarkers.step_points({"trigger": trigger}, spawns)


# --- What a step marks ---------------------------------------------------------------

func test_reach_marks_its_place() -> void:
	assert_eq(_points({"type": "reach", "place": "cabin_porch"}), PackedVector2Array([_at("cabin_porch")]))
	assert_eq(_points({"type": "reach", "place": "nowhere"}).size(), 0, "unknown places mark nothing")


func test_interact_and_collect_mark_the_spawn_or_fixed_object() -> void:
	var spawns := [{"type": "prop", "id": "cam1", "place": "gorge_cam_1", "scene": "trail_camera"},
		{"type": "sample", "id": "scat_sample_1", "place": "gorge_scat_1"}]
	assert_eq(_points({"type": "interact", "target": "cam1"}, spawns), PackedVector2Array([_at("gorge_cam_1")]))
	assert_eq(_points({"type": "collect", "target": "scat_sample_1"}, spawns), PackedVector2Array([_at("gorge_scat_1")]))
	assert_eq(_points({"type": "interact", "target": "cabin_radio"}), PackedVector2Array([_at("cabin_radio")]),
		"fixed objects have places of their own")


func test_talk_marks_where_the_person_is_spawned() -> void:
	var spawns := [{"type": "npc", "id": "june", "place": "june_gate", "talk": "day01_june"}]
	assert_eq(_points({"type": "talk", "npc": "june"}, spawns), PackedVector2Array([_at("june_gate")]))


func test_photo_marks_only_a_subject_with_a_place() -> void:
	var spawns := [{"type": "subject", "id": "den_subject", "place": "den_lookout", "scene": "sign"}]
	assert_eq(_points({"type": "photo", "subject": "den_subject"}, spawns), PackedVector2Array([_at("den_lookout")]))
	assert_eq(ObjectiveMarkers.step_targets({"trigger": {"type": "photo", "subject": "watcher"}}, spawns).size(), 0)


func test_triggers_without_a_place_mark_nothing() -> void:
	for trigger: Dictionary in [{"type": "telemetry", "collar": "AF-2", "bearings": 3}, {"type": "locate", "collar": "AF-5"},
			{"type": "hour", "hour": 19.5}, {"type": "flag", "flag": "x"}, {"type": "dialogue_done", "id": "d"},
			{"type": "survive", "encounter": "e"}, {"type": "minigame", "id": "first_aid_theo"}]:
		assert_eq(ObjectiveMarkers.step_targets({"trigger": trigger}, []).size(), 0, str(trigger["type"]))


func test_a_markers_list_replaces_what_the_trigger_marks() -> void:
	var ridges := {"markers": ["ridge_west", "ridge_east", "ridge_north"], "trigger": {"type": "telemetry", "collar": "AF-2"}}
	assert_eq(ObjectiveMarkers.step_points(ridges, []),
		PackedVector2Array([_at("ridge_west"), _at("ridge_east"), _at("ridge_north")]))
	assert_eq(ObjectiveMarkers.step_targets(ridges, [])[0]["collar"], "AF-2", "telemetry spots know their collar")
	var hidden := {"markers": [], "trigger": {"type": "reach", "place": "cabin_porch"}}
	assert_eq(ObjectiveMarkers.step_points(hidden, []).size(), 0, "an empty list marks nothing")
	var odd := {"markers": ["nowhere", "helipad"], "trigger": {"type": "hour", "hour": 9.0}}
	assert_eq(ObjectiveMarkers.step_points(odd, []), PackedVector2Array([_at("helipad")]), "unknown ids are skipped")


func test_the_mine_is_marked_at_its_entrance() -> void:
	assert_eq(_points({"type": "reach", "place": "mine_fork"}), PackedVector2Array([_at("mine_entrance")]))
	assert_eq(ObjectiveMarkers.surface_point(Places.MINE_ORIGIN + Vector3(10, 0, -40)), _at("mine_entrance"))
	assert_eq(ObjectiveMarkers.surface_point(Vector3(120, 30, -50)), Vector2(120, -50))


func test_the_first_step_is_primary_and_the_end_comes_last() -> void:
	var entries := [{"step": {"trigger": {"type": "reach", "place": "cabin_porch"}}},
		{"step": {"trigger": {"type": "interact", "target": "food_locker"}}}]
	var targets := ObjectiveMarkers.current_targets(entries, {}, false)
	assert_eq(targets.size(), 2)
	assert_true(targets[0]["primary"], "the HUD's objective")
	assert_false(targets[1]["primary"])
	var day := {"end": {"text": "Sleep", "trigger": {"type": "interact", "target": "cabin_bed"}}}
	var end := ObjectiveMarkers.current_targets([], day, false)
	assert_eq(end.size(), 1, "with every step done, the end is marked")
	assert_eq(end[0]["place"], "cabin_bed")
	assert_true(end[0]["primary"])
	assert_eq(ObjectiveMarkers.current_targets([], day, true).size(), 0, "nothing once the day is over")


# --- The tracker -----------------------------------------------------------------------

func test_tracker_follows_tasks_people_and_bearings() -> void:
	var june := Node3D.new()
	june.add_to_group(&"npc")
	june.set_meta(&"npc_id", "june")
	add_child_autofree(june)
	june.global_position = Vector3(5, 0, 7)
	var tracker: ObjectiveTracker = ObjectiveTracker.new()
	add_child_autofree(tracker)
	GameState.day = 99
	TaskManager.start_day({"day": 99, "spawns": [{"type": "npc", "id": "june", "place": "june_gate"}],
		"tasks": [{"id": "t", "steps": [
			{"text": "Talk to June", "trigger": {"type": "talk", "npc": "june"}},
			{"text": "Bearings", "markers": ["ridge_west", "ridge_east"],
				"trigger": {"type": "telemetry", "collar": "AF-2", "bearings": 2}}]}],
		"end": {"text": "Sleep", "trigger": {"type": "interact", "target": "cabin_bed"}}})
	assert_eq(tracker.markers.size(), 1)
	assert_eq(tracker.markers[0].point, Vector2(5, 7), "a person is marked where they stand")
	june.global_position = Vector3(20, 0, -3)
	var before := tracker.version
	await wait_process_frames(2)
	assert_eq(tracker.markers[0].point, Vector2(20, -3), "and followed as they move")
	assert_gt(tracker.version, before)

	TaskManager.notify("talk", {"npc": "june"})
	assert_eq(tracker.markers.size(), 2, "the next step's markers")
	assert_eq(tracker.markers[0].point, _at("ridge_west"))
	assert_true(tracker.markers[0].primary)
	var west := _at("ridge_west")
	Notebook.add_bearing(Vector3(west.x + 12.0, 0.0, west.y), 90.0, "AF-2", 1.0)
	assert_true(tracker.markers[0].done, "a bearing taken there ticks the spot off")
	assert_false(tracker.markers[1].done)


# --- Content check ----------------------------------------------------------------------

func test_validator_checks_marker_places() -> void:
	Content._cache[Content.day_path(98)] = {"day": 98, "start_place": "cabin_porch",
		"tasks": [{"id": "t", "steps": [{"text": "x", "markers": ["ridge_west", "nowhere"],
			"trigger": {"type": "hour", "hour": 9.0}}]}],
		"end": {"text": "y", "markers": "ridge_east", "trigger": {"type": "hour", "hour": 10.0}}}
	var validator := ContentValidator.new()
	validator._check_day(98)
	assert_eq(validator.errors.size(), 2, str(validator.errors))
	assert_string_contains(" ".join(validator.errors), "unknown place 'nowhere'")
	assert_string_contains(" ".join(validator.errors), "must be a list of place ids")


# --- The minimap ------------------------------------------------------------------------

func test_minimap_shows_with_the_map_and_steps_aside() -> void:
	var saved_path := Settings.path
	var saved_on: bool = Settings.get_value(&"minimap")
	Settings.path = TEST_SETTINGS
	Settings.set_value(&"minimap", true)
	var gui: GameUI = GAME_UI.instantiate() as GameUI
	add_child_autofree(gui)
	await wait_process_frames(1)
	assert_false(gui.minimap.visible, "no map in hand, no minimap")
	GameState.give_item("map")
	assert_true(gui.minimap.visible)
	gui.show_card("Day 2")
	assert_false(gui.minimap.visible, "hidden under a title card")
	await wait_for_signal(gui.card_finished, 6.0)
	assert_true(gui.minimap.visible)
	gui.show_viewfinder(true)
	assert_false(gui.minimap.visible, "hidden behind the camera")
	gui.show_viewfinder(false)
	Settings.set_value(&"minimap", false)
	assert_false(gui.minimap.visible, "the setting turns it off")
	Settings.set_value(&"minimap", saved_on)
	Settings.path = saved_path
	assert_true(gui.map.view.objectives == gui.objectives, "the map screen shares the markers")
