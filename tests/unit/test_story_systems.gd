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

func _wolf(id: String) -> Dictionary:
	for wolf: Dictionary in Content.pack().get("wolves", []):
		if wolf.get("id", "") == id:
			return wolf
	return {}


func test_each_wolf_s_status_follows_what_cal_has_found() -> void:
	assert_eq(Content.pack().get("wolves", []).size(), 6, "six collared wolves")
	assert_eq(Content.wolf_status(_wolf("AF-5")).get("tag"), "alive")
	Notebook.add_clue("af5_mortality")
	assert_eq(Content.wolf_status(_wolf("AF-5")).get("tag"), "mortality")
	Notebook.add_clue("cut_collar_strap")
	assert_eq(Content.wolf_status(_wolf("AF-5")).get("tag"), "killed")
	assert_eq(Content.wolf_status(_wolf("AF-1")).get("tag"), "alive")
	GameState.set_flag("af1_dark")
	assert_eq(Content.wolf_status(_wolf("AF-1")).get("tag"), "collar dark")
	assert_eq(Content.wolf_status(_wolf("AF-2")).get("tag"), "alive", "AF-2 lives to the end")


func test_the_first_day_opens_with_the_story_so_far() -> void:
	var cards: Array = Content.day(1).get("prologue", [])
	assert_gt(cards.size(), 2)
	var all_text := " ".join(cards.map(func(c: Dictionary) -> String: return str(c.get("text", ""))))
	for words in ["gray wolves", "AF-1 to AF-6", "mortality signal", "AF-2", "den"]:
		assert_true(all_text.contains(words), "the opening explains: " + words)
	for day in range(2, Content.LAST_DAY + 1):
		assert_false(Content.day(day).has("prologue"), "only day 1 has an opening")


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


func test_a_line_can_leave_the_radio() -> void:
	_fake_dialogue("t_radio", {"radio": true, "start": "a", "nodes": {
		"a": {"speaker": "ruth", "text": "Over.", "next": "b"},
		"b": {"speaker": "danny", "text": "Look.", "radio": false, "next": "c"},
		"c": {"speaker": "cal", "text": "Yeah.", "end": true},
	}})
	watch_signals(DialogueRunner)
	DialogueRunner.start("t_radio")
	DialogueRunner.advance()
	DialogueRunner.advance()
	assert_eq(get_signal_parameters(DialogueRunner, "line", 0), ["ruth", "Over.", true])
	assert_eq(get_signal_parameters(DialogueRunner, "line", 1), ["danny", "Look.", false],
		"someone beside Cal is not on the radio")
	assert_eq(get_signal_parameters(DialogueRunner, "line", 2), ["cal", "Yeah.", false])
	DialogueRunner.advance()
	assert_false(DialogueRunner.is_running())


func _voice_validator() -> ContentValidator:
	_fake_dialogue("t_vd", {"start": "a", "nodes": {
		"a": {"speaker": "ruth", "text": "Hi.", "next": "b"},
		"b": {"speaker": "cal", "choices": [{"text": "Bye.", "next": "c"}]},
		"c": {"speaker": "ruth", "text": "Bye.", "end": true},
	}})
	var validator := ContentValidator.new()
	validator._dialogues_used["t_vd"] = "test"
	return validator


func test_voice_direction_passes_and_warns_about_missing_lines() -> void:
	var validator := _voice_validator()
	validator.check_voice_direction({"version": 1, "lines": {"t_vd": {
		"a": {"intensity": 0.4, "pace": "normal", "style": "soft", "say": "[sigh] Hi.", "note": "warm"},
	}}})
	assert_eq(validator.errors.size(), 0, str(validator.errors))
	assert_eq(validator.warnings.size(), 1, str(validator.warnings))
	assert_string_contains(" ".join(validator.warnings), "no direction for t_vd.c")


func test_voice_direction_rejects_bad_entries() -> void:
	var validator := _voice_validator()
	validator.check_voice_direction({"version": 1, "lines": {
		"t_vd": {
			"a": {"intensity": 1.5, "pace": "quick", "style": "yell", "say": "[sneeze] Hi. [laugh]"},
			"b": {"intensity": 0.3, "pace": "normal", "style": "normal"},
			"c": {"intensity": 0.5, "pace": "slow", "style": "whisper", "say": "", "mood": "sad"},
		},
		"no_such_dialogue": {"n01": {"intensity": 0.3, "pace": "normal", "style": "normal"}},
	}})
	var all := " ".join(validator.errors)
	assert_eq(validator.errors.size(), 8, all)
	for expected: String in ["\"intensity\" must be", "\"pace\" must be", "\"style\" must be",
			"unknown sound tag [sneeze]", "more than one sound tag", "t_vd.b: no line with text",
			"t_vd.c: \"say\" must be text", "no dialogue 'no_such_dialogue'"]:
		assert_string_contains(all, expected)
	assert_string_contains(" ".join(validator.warnings), "unknown field 'mood'")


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


func test_the_start_day_is_read_from_the_command_line_in_any_form() -> void:
	assert_eq(Content.day_from_args(PackedStringArray(["--path", ".", "--", "--day=3"])), 3)
	assert_eq(Content.day_from_args(PackedStringArray(["--path", ".", "--day=5"])), 5)
	assert_eq(Content.day_from_args(PackedStringArray(["--day", "7"])), 7)
	assert_eq(Content.day_from_args(PackedStringArray(["--day=99"])), Content.LAST_DAY)
	assert_eq(Content.day_from_args(PackedStringArray(["--day=0"])), 1)
	assert_eq(Content.day_from_args(PackedStringArray(["--path", "."])), 0, "no day asked for")
	assert_eq(Content.day_from_args(PackedStringArray(["--day=x"])), 0, "not a number")


# --- What already happened today ------------------------------------------------------

func _bait_day() -> Dictionary:
	return {
		"day": 4, "start_hour": 8.0,
		"tasks": [{"id": "pile", "steps": [
			{"text": "Reach the cabin", "trigger": {"type": "reach", "place": "cabin_porch"}},
			{"text": "Photograph the pile", "trigger": {"type": "photo", "subject": "bait_pile_subject"}},
			{"text": "Back away", "trigger": {"type": "survive", "encounter": "bait_pile_bear"}},
			{"text": "Examine the collar", "trigger": {"type": "interact", "target": "cut_collar_prop"}},
		]}],
		"end": {"text": "Sleep", "trigger": {"type": "interact", "target": "cabin_bed"}},
	}


func test_a_step_counts_what_already_happened_today() -> void:
	TaskManager.update_position(Vector3(5000.0, 0.0, 5000.0))
	TaskManager.start_day(_bait_day())
	TaskManager.notify("survive", {"encounter": "bait_pile_bear"})
	TaskManager.notify("photo", {"subjects": ["bait_pile_subject", "bait_pile"]})
	TaskManager.notify("interact", {"target": "cut_collar_prop", "once": true})
	assert_eq(TaskManager.next_objective(), "Reach the cabin", "steps still go in order")
	var porch := Content.place_xz("cabin_porch")
	TaskManager.update_position(Vector3(porch.x, 0.0, porch.y))
	assert_true(TaskManager.all_done(), "the photo, the bear sprayed off early and the collar all still count")


func test_only_one_time_things_are_remembered_and_never_for_the_end() -> void:
	TaskManager.update_position(Vector3(5000.0, 0.0, 5000.0))
	TaskManager.start_day(_day())
	TaskManager.notify("interact", {"target": "cabin_radio"})
	TaskManager.notify("interact", {"target": "cabin_bed", "once": true})
	var porch := Content.place_xz("cabin_porch")
	TaskManager.update_position(Vector3(porch.x, 0.0, porch.y))
	assert_eq(TaskManager.next_objective(), "Use the radio", "a thing that can be used again isn't remembered")
	TaskManager.notify("interact", {"target": "cabin_radio"})
	assert_true(TaskManager.all_done())
	assert_false(TaskManager.day_over, "using the bed early doesn't end the day later by itself")


func test_what_happened_today_is_saved_and_cleared_each_day() -> void:
	TaskManager.start_day(_bait_day())
	TaskManager.notify("survive", {"encounter": "bait_pile_bear"})
	var saved := TaskManager.to_dict()
	TaskManager.start_day(_bait_day())
	assert_true(TaskManager.happened.is_empty(), "a new day remembers nothing")
	TaskManager.from_dict(saved)
	assert_true(TaskManager.happened.has("survive:bait_pile_bear"), "a mid-day save keeps it")
