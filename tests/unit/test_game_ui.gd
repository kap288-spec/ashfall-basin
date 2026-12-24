extends GutTest
## GameUI: builds, shows dialogue lines and choices, plays title cards, and
## opens and closes the notebook, map and minigames with the right blocking.

const GAME_UI := preload("res://scenes/ui/game_ui.tscn")

var gui: GameUI


func before_each() -> void:
	DialogueRunner.stop_all()
	GameState.reset()
	Notebook.reset()
	TaskManager.start_day({})
	Content.clear_cache()
	gui = GAME_UI.instantiate() as GameUI
	add_child_autofree(gui)


func after_each() -> void:
	DialogueRunner.stop_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func after_all() -> void:
	Content.clear_cache()


func _fake_dialogue(id: String, data: Dictionary) -> void:
	Content._cache[Content.dialogue_path(id)] = data


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	get_viewport().push_input(release)


func test_instantiates_with_nothing_blocking() -> void:
	assert_not_null(gui.root, "the scaled UI root exists")
	assert_false(gui.is_blocking())
	assert_false(gui.notebook.is_open())
	assert_false(gui.map.is_open())


func test_a_line_shows_as_a_subtitle_and_can_be_skipped() -> void:
	_fake_dialogue("t", {"id": "t", "start": "a", "nodes": {
		"a": {"speaker": "ruth", "text": "Ashfall base to Cal.", "next": "b"},
		"b": {"speaker": "cal", "text": "Here.", "end": true}}})
	DialogueRunner.start("t")
	await wait_seconds(0.6)
	assert_eq(gui.dialogue.subtitle.current_text(), "Ashfall base to Cal.")
	assert_eq(gui.dialogue.subtitle.current_speaker(), str(Content.character("ruth").get("name", "ruth")))
	_press(&"advance_dialogue")
	await wait_process_frames(2)
	assert_eq(gui.dialogue.subtitle.current_text(), "Here.", "skipping moves to the next line")


func test_lines_advance_by_themselves() -> void:
	_fake_dialogue("t", {"id": "t", "start": "a", "nodes": {"a": {"speaker": "cal", "text": "Hm.", "end": true}}})
	watch_signals(DialogueRunner)
	DialogueRunner.start("t")
	assert_almost_eq(gui.dialogue.reading_time("Hm."), 2.2, 0.001, "short lines stay at least 2.2 s")
	await wait_seconds(2.6)
	assert_signal_emitted(DialogueRunner, "finished")


func test_choices_appear_block_and_item_1_picks() -> void:
	_fake_dialogue("c", {"id": "c", "start": "ask", "nodes": {
		"ask": {"speaker": "cal", "text": "Well?", "choices": [
			{"text": "Yes", "next": "y", "effects": [{"set": "said_yes"}]},
			{"text": "Say nothing.", "silent": true, "next": "n"}]},
		"y": {"speaker": "cal", "text": "Yes.", "end": true},
		"n": {"speaker": "cal", "text": "...", "end": true}}})
	watch_signals(gui)
	DialogueRunner.start("c")
	await wait_seconds(0.35)
	gui.dialogue.skip()
	assert_true(gui.dialogue.choices_open(), "choices show after the line")
	assert_true(gui.is_blocking())
	assert_signal_emitted_with_parameters(gui, "blocking_changed", [true])
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "the mouse shows for choices")
	_press(&"item_1")
	assert_true(GameState.is_set("said_yes"), "1 picks the first choice")
	assert_false(gui.dialogue.choices_open())
	assert_false(gui.is_blocking())
	assert_signal_emitted_with_parameters(gui, "blocking_changed", [false])


func test_timed_choices_run_out() -> void:
	_fake_dialogue("c", {"id": "c", "start": "ask", "nodes": {
		"ask": {"speaker": "cal", "text": "Well?", "timeout": 0.3, "timeout_next": "late",
			"choices": [{"text": "Yes", "next": "y"}]},
		"y": {"speaker": "cal", "text": "Yes.", "end": true},
		"late": {"speaker": "cal", "text": "Too late.", "effects": [{"set": "too_late"}], "end": true}}})
	DialogueRunner.start("c")
	await wait_seconds(0.35)
	gui.dialogue.skip()
	assert_true(gui.dialogue.choices_open())
	await wait_seconds(0.6)
	assert_false(gui.dialogue.choices_open())
	assert_true(GameState.is_set("too_late"), "running out takes timeout_next")


func test_skipping_drops_the_story_cards_but_keeps_the_day_card() -> void:
	gui.show_card("Ashfall Basin", "Six wolves.", 30.0, true)
	gui.show_card("The den", "AF-2.", 30.0, true)
	gui.show_card("Day 1", "June 20", 30.0)
	await wait_physics_frames(2)
	assert_eq(gui.card.current_text(), "Ashfall Basin")
	gui.card.skip()
	await wait_physics_frames(2)
	assert_eq(gui.card.current_text(), "Day 1", "every story card goes at once; the day card stays")
	gui.card.skip()
	assert_eq(gui.card.current_text(), "Day 1", "the day card can't be skipped")


func test_the_pack_tab_lists_the_six_wolves() -> void:
	gui.open_notebook("pack")
	assert_eq(gui.notebook.current_tab, "pack")
	var tab: Control = gui.notebook.tab_node("pack")
	var texts: Array[String] = []
	for label: Node in tab.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	for id in ["AF-1", "AF-2", "AF-3", "AF-4", "AF-5", "AF-6"]:
		assert_true(texts.any(func(t: String) -> bool: return t.begins_with(id)), id + " is listed")


func test_show_card_emits_card_finished() -> void:
	watch_signals(gui)
	gui.show_card("Day 1", "Hike in", 0.1)
	assert_true(gui.is_blocking(), "a card blocks")
	await wait_for_signal(gui.card_finished, 5.0)
	assert_signal_emitted(gui, "card_finished")
	assert_false(gui.is_blocking())


func test_fades_emit_fade_finished() -> void:
	watch_signals(gui)
	gui.fade_to_black(0.05)
	await wait_for_signal(gui.fade_finished, 2.0)
	assert_true(gui.fader.is_black())
	gui.fade_from_black(0.0)
	await wait_for_signal(gui.fade_finished, 2.0)
	assert_signal_emit_count(gui, "fade_finished", 2)
	assert_false(gui.fader.is_black())


func test_notebook_and_map_open_close_and_block() -> void:
	watch_signals(gui)
	gui.open_notebook("clues")
	assert_true(gui.notebook.is_open())
	assert_eq(gui.notebook.current_tab, "clues")
	assert_true(gui.is_blocking())
	assert_signal_emitted_with_parameters(gui, "blocking_changed", [true])
	gui.open_map()
	assert_true(gui.map.is_open())
	assert_false(gui.notebook.is_open(), "one screen at a time")
	assert_true(gui.is_blocking())
	gui.close_screens()
	assert_false(gui.map.is_open())
	assert_false(gui.is_blocking())
	assert_signal_emitted_with_parameters(gui, "blocking_changed", [false])


func test_keys_toggle_the_notebook_and_map() -> void:
	_press(&"notebook")
	assert_true(gui.notebook.is_open(), "Tab opens the notebook")
	_press(&"pause")
	assert_false(gui.notebook.is_open(), "Esc closes it")
	_press(&"map")
	assert_false(gui.map.is_open(), "no map without the map item")
	GameState.give_item("map")
	_press(&"map")
	assert_true(gui.map.is_open())
	_press(&"map")
	assert_false(gui.map.is_open(), "M closes it again")
	assert_false(gui.is_blocking())


func test_notebook_pages_show_found_clues_and_answers() -> void:
	var clues: Array = Content.clues().get("clues", [])
	if clues.is_empty():
		pass_test("no clues in data yet")
		return
	Notebook.add_clue(str(clues[0]["id"]))
	gui.open_notebook("clues")
	var tab := gui.notebook.tab_node("clues")
	assert_eq(tab.get("selected"), str(clues[0]["id"]), "the newest clue is shown")
	gui.open_notebook("questions")
	var questions := Content.questions()
	for q: Dictionary in questions:
		for a: Dictionary in q.get("answers", []):
			if (a.get("needs", []) as Array).is_empty():
				tab = gui.notebook.tab_node("questions")
				tab.call("_answer", str(q["id"]), str(a["id"]))
				assert_eq(Notebook.answers.get(q["id"], ""), str(a["id"]))
				tab.call("_answer", str(q["id"]), str(a["id"]))
				return


func test_minigame_quits_with_escape_and_unknown_ids_finish() -> void:
	watch_signals(gui)
	gui.start_minigame("first_aid_theo")
	assert_true(gui.is_blocking())
	_press(&"pause")
	assert_signal_emitted_with_parameters(gui, "minigame_finished", ["first_aid_theo", false])
	assert_false(gui.is_blocking())
	gui.start_minigame("nope")
	await wait_process_frames(2)
	assert_signal_emitted_with_parameters(gui, "minigame_finished", ["nope", true])


func test_first_aid_theo_can_be_finished() -> void:
	watch_signals(gui)
	gui.start_minigame("first_aid_theo")
	var game := gui.minigame.game
	game.set("pressure", 1.0)
	game.next_step()
	for item: String in ["pad", "gauze", "pad", "bandage"]:
		game.call("use_item", item)
	assert_eq(game.step, 2, "packing needs the right order")
	game.set("splint_placed", true)
	for i in 3:
		game.call("_press", game.call("_tie_point", i))
	assert_true(game.finished)
	await wait_for_signal(gui.minigame_finished, 4.0)
	assert_signal_emitted_with_parameters(gui, "minigame_finished", ["first_aid_theo", true])


func test_hud_pieces() -> void:
	gui.set_prompt("E   Read the logbook")
	assert_eq(gui.prompt.shown_text(), "Read the logbook")
	var items: Array[String] = ["radio", "map", "telemetry"]
	gui.set_hotbar(items, 2)
	assert_eq(gui.hotbar.selected_name(), "Telemetry receiver")
	gui.show_toast("Photo saved")
	assert_has(gui.toasts.texts(), "Photo saved")
	gui.show_receiver("AF-2", 0.5, true)
	assert_true(gui.receiver.visible)
	gui.hide_receiver()
	assert_false(gui.receiver.visible)
	Notebook.add_clue("missing_clue_for_test")
	assert_has(gui.toasts.texts(), "Clue added: missing_clue_for_test")


func test_map_clicks_add_and_remove_marks_and_wheel_zooms() -> void:
	GameState.give_item("map")
	gui.open_map()
	await wait_process_frames(2)
	var view := gui.map.view
	view.fit()
	var at := view.world_to_view(Vector2(100, -200))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.pressed = true
	view._gui_input(click)
	var up := click.duplicate() as InputEventMouseButton
	up.pressed = false
	view._gui_input(up)
	assert_eq(Notebook.marks.size(), 1, "a click pencils a mark")
	assert_almost_eq(float(Notebook.marks[0]["x"]), 100.0, 2.0)
	assert_almost_eq(float(Notebook.marks[0]["z"]), -200.0, 2.0)
	var erase := InputEventMouseButton.new()
	erase.button_index = MOUSE_BUTTON_RIGHT
	erase.position = at + Vector2(3, 2)
	erase.pressed = true
	view._gui_input(erase)
	assert_eq(Notebook.marks.size(), 0, "a right-click erases it")
	var before := view.zoom
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.position = view.size * 0.5
	wheel.pressed = true
	view._gui_input(wheel)
	assert_gt(view.zoom, before, "the wheel zooms in")


func test_clean_danny_wound_can_be_finished() -> void:
	watch_signals(gui)
	gui.start_minigame("clean_danny_wound")
	var game := gui.minigame.game
	game.call("light_stove")
	game.set("heat", 0.999)
	await wait_seconds(1.3)
	assert_eq(game.step, 1, "boiled water moves on to cleaning")
	for x in range(290, 480, 6):
		for y in range(140, 250, 6):
			game.call("rub", Vector2(x, y), 80.0)
	assert_eq(game.step, 2, "a clean wound moves on to dressing")
	for i in 3:
		game.call("_press", game.call("_wrap_point", i))
	await wait_for_signal(gui.minigame_finished, 4.0)
	assert_signal_emitted_with_parameters(gui, "minigame_finished", ["clean_danny_wound", true])


func test_photo_viewer_shows_one_picture_at_a_time_until_the_talk_ends() -> void:
	var ui := GameUI.new()
	add_child_autofree(ui)
	await get_tree().process_frame
	ui.show_photo({"image": "card1_wolves", "title": "Card 1 of 3", "stamp": "CAM1"})
	assert_true(ui.photo.is_open(), "the first card's picture is up")
	assert_eq(ui.photo.showing(), "card1_wolves")
	ui.show_photo({"image": "card2_figure", "title": "Card 2 of 3", "stamp": "CAM2"})
	assert_eq(ui.photo.showing(), "card2_figure", "the next replaces it")
	ui.show_photo({"image": "no_such_picture"})
	assert_false(ui.photo.is_open(), "a missing picture puts it away")
	ui.show_photo({"image": "card3_bear"})
	DialogueRunner.stopped.emit()
	assert_false(ui.photo.is_open(), "it goes when the conversation is stopped")
