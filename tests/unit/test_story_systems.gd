extends GutTest
## GameState, Notebook, TaskManager, DialogueRunner and SaveSystem logic,
## driven with small made-up days and conversations.

const SAVE_PATH := "user://test_save.json"


func before_each() -> void:
	DialogueRunner.stop_all()
	GameState.reset()
	Notebook.reset()
	TaskManager.start_day({})
	SaveSystem.path = SAVE_PATH
	Content.clear_cache()


func after_all() -> void:
	SaveSystem.delete_save()
	SaveSystem.path = SaveSystem.SAVE_PATH
	Content.clear_cache()


func _fake_dialogue(id: String, data: Dictionary) -> void:
	Content._cache[Content.dialogue_path(id)] = data


# --- GameState ----------------------------------------------------------------------

func test_conditions() -> void:
	GameState.set_flag("a")
	GameState.set_flag("count", 2)
	GameState.add_stat("ruth_trust", 2)
	assert_true(GameState.check({}))
	assert_true(GameState.check({"flag": "a"}))
	assert_false(GameState.check({"flag": "b"}))
	assert_true(GameState.check({"flag": "b", "value": false}), "unset reads as false")
	assert_true(GameState.check({"flag": "count", "value": 2}))
	assert_true(GameState.check({"flags": ["a", "count"]}))
	assert_false(GameState.check({"not_flags": ["a"]}))
	assert_true(GameState.check({"stat": "ruth_trust", "min": 2}))
	assert_false(GameState.check({"stat": "ruth_trust", "max": 1}))
	assert_true(GameState.check({"any": [{"flag": "b"}, {"flag": "a"}]}))
	assert_false(GameState.check({"flag": "a", "any": [{"flag": "b"}]}), "every key must hold")


func test_effects_change_state_and_request_the_rest() -> void:
	watch_signals(GameState)
	GameState.apply([
		{"set": "met_june"}, {"set": "mood", "value": "sad"}, {"add": "june_trust", "value": 2},
		{"item": "camera"}, {"remove_item": "camera"}, {"item": "map"}, {"note": "A note."},
		{"dialogue": "x"}, {"event": "wolves_howl"},
	])
	assert_true(GameState.is_set("met_june"))
	assert_eq(GameState.get_flag("mood"), "sad")
	assert_eq(GameState.get_stat("june_trust"), 2.0)
	assert_eq(GameState.items, ["map"] as Array[String])
	assert_eq(Notebook.notes.size(), 1)
	assert_signal_emit_count(GameState, "effect_requested", 2)


func test_state_round_trips() -> void:
	GameState.day = 5
	GameState.set_flag("x", 3)
	GameState.give_item("radio")
	var data := GameState.to_dict()
	GameState.reset()
	GameState.from_dict(JSON.parse_string(JSON.stringify(data)))
	assert_eq(GameState.day, 5)
	assert_true(GameState.check({"flag": "x", "value": 3}))
	assert_true(GameState.has_item("radio"))
	assert_eq(GameState.get_stat("supplies"), 3.0, "default stats survive")


# --- Notebook -----------------------------------------------------------------------

func test_bearings_count_only_spread_out_spots() -> void:
	Notebook.add_bearing(Vector3(0, 0, 0), 10.0, "AF-2", 1.0)
	Notebook.add_bearing(Vector3(10, 0, 0), 12.0, "AF-2", 1.0)
	assert_eq(Notebook.spread_bearings("AF-2", 40.0), 1)
	Notebook.add_bearing(Vector3(100, 0, 0), 300.0, "AF-2", 1.0)
	Notebook.add_bearing(Vector3(0, 0, 100), 300.0, "AF-5", 1.0)
	assert_eq(Notebook.spread_bearings("AF-2", 40.0), 2)


# --- TaskManager --------------------------------------------------------------------

func _day() -> Dictionary:
	return {
		"day": 1, "start_hour": 9.0,
		"tasks": [
			{"id": "walk", "steps": [
				{"text": "Reach the cabin", "trigger": {"type": "reach", "place": "cabin_porch"}},
				{"text": "Use the radio", "trigger": {"type": "interact", "target": "cabin_radio"},
				 "effects": [{"set": "radioed"}]},
			], "effects": [{"set": "walk_done"}]},
			{"id": "wait", "steps": [{"text": "Wait for the flag", "trigger": {"type": "flag", "flag": "radioed"}}]},
		],
		"events": [
			{"id": "howl", "trigger": {"type": "hour", "hour": 19.0}, "effects": [{"set": "heard_howl"}]},
			{"id": "gated", "trigger": {"type": "interact", "target": "door"}, "if": {"flag": "walk_done"},
			 "effects": [{"set": "door_after_walk"}]},
		],
		"end": {"text": "Sleep", "trigger": {"type": "interact", "target": "cabin_bed"}},
	}


func test_steps_advance_in_order() -> void:
	TaskManager.start_day(_day())
	TaskManager.notify("interact", {"target": "cabin_radio"})
	assert_false(GameState.is_set("radioed"), "the radio step is not live until the cabin is reached")
	var porch := Content.place_xz("cabin_porch")
	TaskManager.update_position(Vector3(porch.x + 1.0, 30.0, porch.y))
	assert_eq(TaskManager.next_objective(), "Use the radio")
	TaskManager.notify("interact", {"target": "cabin_radio"})
	assert_true(GameState.is_set("walk_done"), "task effects run on the last step")
	assert_true(TaskManager.all_done(), "the flag step completes as soon as its flag is set")


func test_day_ends_only_when_tasks_are_done() -> void:
	TaskManager.start_day(_day())
	watch_signals(TaskManager)
	TaskManager.notify("interact", {"target": "cabin_bed"})
	assert_signal_emitted(TaskManager, "end_blocked")
	assert_false(TaskManager.day_over)
	var porch := Content.place_xz("cabin_porch")
	TaskManager.update_position(Vector3(porch.x, 0.0, porch.y))
	TaskManager.notify("interact", {"target": "cabin_radio"})
	TaskManager.notify("interact", {"target": "cabin_bed"})
	assert_signal_emitted(TaskManager, "day_end_requested")
	assert_true(TaskManager.day_over)


func test_events_fire_once_and_respect_conditions() -> void:
	TaskManager.start_day(_day())
	TaskManager.notify("interact", {"target": "door"})
	assert_false(GameState.is_set("door_after_walk"), "condition not met yet")
	GameState.set_flag("walk_done")
	TaskManager.notify("interact", {"target": "door"})
	assert_true(GameState.is_set("door_after_walk"), "events wait until their condition holds")


func test_hour_triggers_follow_the_clock_past_midnight() -> void:
	var day := _day()
	day["events"] = [{"id": "late", "trigger": {"type": "hour", "hour": 2.0}, "effects": [{"set": "late"}]}]
	TaskManager.start_day(day)
	TimeOfDay.set_hour(9.0)
	TimeOfDay.set_hour(23.0)
	assert_false(GameState.is_set("late"))
	TimeOfDay.set_hour(2.5)
	assert_true(GameState.is_set("late"), "2 a.m. comes after the evening")


func test_progress_round_trips() -> void:
	TaskManager.start_day(_day())
	var porch := Content.place_xz("cabin_porch")
	TaskManager.update_position(Vector3(porch.x, 0.0, porch.y))
	var saved := TaskManager.to_dict()
	assert_eq(int(saved["progress"]["walk"]), 1)


# --- DialogueRunner -----------------------------------------------------------------

func test_dialogue_walks_lines_choices_and_effects() -> void:
	_fake_dialogue("t1", {"start": "a", "nodes": {
		"a": {"speaker": "ruth", "text": "Hi.", "next": "b"},
		"b": {"speaker": "ruth", "text": "Well?", "choices": [
			{"text": "Hidden", "if": {"flag": "never"}, "next": "c"},
			{"text": "Nice", "next": "c", "effects": [{"add": "ruth_trust", "value": 1}]},
			{"text": "...", "silent": true, "next": "d"},
		], "timeout": 5, "timeout_next": "d"},
		"c": {"speaker": "ruth", "text": "Glad.", "end": true},
		"d": {"speaker": "ruth", "text": "Cal?", "end": true, "effects": [{"set": "silent"}]},
	}})
	watch_signals(DialogueRunner)
	DialogueRunner.start("t1")
	assert_signal_emit_count(DialogueRunner, "line", 1)
	DialogueRunner.advance()
	DialogueRunner.advance()
	assert_true(DialogueRunner.is_waiting_for_choice())
	var offered: Array = get_signal_parameters(DialogueRunner, "choices_offered")[0]
	assert_eq(offered.size(), 2, "choices whose condition fails are hidden")
	DialogueRunner.choose(0)
	assert_eq(GameState.get_stat("ruth_trust"), 1.0)
	DialogueRunner.advance()
	assert_false(DialogueRunner.is_running())
	assert_signal_emitted_with_parameters(DialogueRunner, "finished", ["t1"])


func test_timed_choice_running_out_takes_timeout_branch() -> void:
	_fake_dialogue("t2", {"start": "b", "nodes": {
		"b": {"speaker": "ruth", "text": "Well?", "choices": [{"text": "Yes", "next": "c"}],
			"timeout": 5, "timeout_next": "d"},
		"c": {"speaker": "ruth", "text": "Ok.", "end": true},
		"d": {"speaker": "ruth", "text": "Cal?", "end": true, "effects": [{"set": "silent"}]},
	}})
	DialogueRunner.start("t2")
	DialogueRunner.advance()
	DialogueRunner.choose(-1)
	assert_true(GameState.is_set("silent"))


func test_conversations_queue() -> void:
	_fake_dialogue("q1", {"start": "a", "nodes": {"a": {"speaker": "ruth", "text": "One.", "end": true}}})
	_fake_dialogue("q2", {"start": "a", "nodes": {"a": {"speaker": "ruth", "text": "Two.", "end": true}}})
	DialogueRunner.start("q1")
	DialogueRunner.start("q2")
	assert_eq(DialogueRunner.current_id, "q1")
	DialogueRunner.advance()
	assert_eq(DialogueRunner.current_id, "q2", "the queued conversation starts next")
	DialogueRunner.advance()
	assert_false(DialogueRunner.is_running())


func test_dialogue_knows_the_line_for_its_voice() -> void:
	_fake_dialogue("t_voice", {"start": "a", "nodes": {
		"a": {"speaker": "ruth", "text": "Hi.", "next": "b"},
		"b": {"speaker": "ruth", "text": "Bye.", "end": true},
	}})
	DialogueRunner.start("t_voice")
	assert_eq(DialogueRunner.current_node, "a")
	DialogueRunner.advance()
	assert_eq(DialogueRunner.current_node, "b")
	# Not recorded: the line is shown for its reading time instead.
	assert_null(DialogueRunner.current_voice())
	assert_null(DialogueRunner.voice_for("no_such_dialogue", "n01"))


func test_dialogue_done_completes_tasks() -> void:
	_fake_dialogue("t3", {"start": "a", "nodes": {"a": {"speaker": "ruth", "text": "Done.", "end": true}}})
	TaskManager.start_day({"day": 1, "start_hour": 9.0, "tasks": [
		{"id": "talk", "steps": [{"trigger": {"type": "dialogue_done", "id": "t3"}}]}]})
	DialogueRunner.start("t3")
	DialogueRunner.advance()
	assert_true(TaskManager.all_done())


# --- SaveSystem ---------------------------------------------------------------------

func test_save_and_load_round_trip() -> void:
	GameState.day = 3
	GameState.set_flag("met_hollis")
	Notebook.add_clue("test_clue")
	assert_true(SaveSystem.save_game())
	GameState.reset()
	Notebook.reset()
	assert_true(SaveSystem.load_game())
	assert_eq(GameState.day, 3)
	assert_true(GameState.is_set("met_hollis"))
	assert_true(Notebook.has_clue("test_clue"))


func test_mid_day_saves_keep_where_cal_was() -> void:
	GameState.day = 2
	GameState.give_item("food_bag")
	var data := SaveSystem.snapshot()
	data["extra"] = {"day": 2, "mid_day": {"position": [1.5, 2.0, -3.0], "hour": 15.25, "used": ["food_bag"]}}
	assert_true(SaveSystem.save_data(data))
	GameState.reset()
	var saved := SaveSystem.read_save()
	assert_true(SaveSystem.restore(saved))
	assert_eq(GameState.day, 2)
	assert_true(GameState.has_item("food_bag"))
	var mid: Dictionary = saved["extra"]["mid_day"]
	assert_eq(float(mid["hour"]), 15.25)
	assert_eq((mid["position"] as Array).map(func(v: Variant) -> float: return float(v)), [1.5, 2.0, -3.0])
	assert_eq(mid["used"], ["food_bag"])


func test_damaged_or_old_saves_are_ignored() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	assert_false(SaveSystem.has_save())
	file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 999, "game_state": {}}))
	file.close()
	assert_false(SaveSystem.load_game())
