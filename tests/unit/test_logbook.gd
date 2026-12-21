extends GutTest
## The cabin logbook: its data loads and validates, the reading view opens on
## the last written spread, turns pages within the book and closes with E or
## Esc, and reading it on day 1 still adds the clue, plays Cal's lines and
## finishes the step, while on later days it just opens.

const GAME_UI := preload("res://scenes/ui/game_ui.tscn")
const Hand := preload("res://scenes/ui/logbook/hand.gd")
const LogbookPage := preload("res://scenes/ui/logbook/logbook_page.gd")
const SAVE_PATH := "user://test_logbook_save.json"

var gui: GameUI


func before_each() -> void:
	DialogueRunner.stop_all()
	GameState.reset()
	Notebook.reset()
	TaskManager.start_day({})
	SaveSystem.path = SAVE_PATH
	Content.clear_cache()
	gui = GAME_UI.instantiate() as GameUI
	add_child_autofree(gui)
	await wait_process_frames(1)
	# The headless window is tiny: give the book the UI's base canvas, as in
	# the game.
	gui.logbook.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	gui.logbook.size = Vector2(1280.0, 720.0)


func after_each() -> void:
	DialogueRunner.stop_all()
	TaskManager.start_day({})
	Hand.plain_only = false
	Hand.clear_fonts()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func after_all() -> void:
	SaveSystem.delete_save()
	SaveSystem.path = SaveSystem.SAVE_PATH
	Content.clear_cache()


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	get_viewport().push_input(release)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	gui.logbook._gui_input(event)


## The left (0) or right (1) page on show.
func _page(k: int) -> LogbookPage:
	return gui.logbook.page_views()[k] as LogbookPage


func _day_spawn(day: int, id: String) -> Dictionary:
	for spec: Dictionary in Content.day(day).get("spawns", []):
		if str(spec.get("id", "")) == id:
			return spec
	return {}


func _use(spawner: Spawner, id: String) -> Interactable:
	var node: Node3D = spawner.nodes.get(id)
	assert_not_null(node, "%s is spawned" % id)
	var found := node.find_children("*", "Interactable", true, false)
	assert_eq(found.size(), 1, "%s can be used" % id)
	var it := found[0] as Interactable
	it.use()
	return it


# --- Content ------------------------------------------------------------------------

func test_the_logbook_loads_and_validates() -> void:
	var data := Content.book("logbook")
	assert_false(data.is_empty(), "data/logbook.json loads")
	assert_gt((data.get("pages", []) as Array).size(), 4)
	var validator := ContentValidator.new()
	validator.check_book("logbook", data)
	assert_eq(validator.errors.size(), 0, "no errors: %s" % "\n".join(validator.errors))
	assert_eq(validator.warnings.size(), 0, "no warnings: %s" % "\n".join(validator.warnings))
	var whole := ContentValidator.new()
	whole.run()
	assert_eq(whole.errors.size(), 0, "all content validates: %s" % "\n".join(whole.errors))


func test_the_validator_catches_a_broken_book() -> void:
	var validator := ContentValidator.new()
	validator.check_book("broken", {
		"desk": {"place": "nowhere_at_all", "interact": ""},
		"hands": {"a": {"style": "copperplate", "ink": "blood", "size": 200}},
		"pages": [{"entries": [{"hand": "b", "text": "Hi."}, {"hand": "a", "text": ""}],
			"stains": [{"kind": "jam", "x": 2.0}]}],
	})
	var all := "\n".join(validator.errors)
	for part in ["nowhere_at_all", "interact", "\"style\"", "\"ink\"", "\"size\"", "unknown hand 'b'",
			"needs \"text\"", "unknown stain 'jam'", "\"x\""]:
		assert_string_contains(all, part)


func test_every_style_and_ink_has_a_look() -> void:
	for style in Content.BOOK_STYLES:
		assert_true(Hand.STYLES.has(style), "style %s has fonts" % style)
	for ink in Content.BOOK_INKS:
		assert_true(Hand.INKS.has(ink), "ink %s has a colour" % ink)


func test_the_last_line_is_in_a_hand_of_its_own() -> void:
	var data := Content.book("logbook")
	var last_page: Dictionary = {}
	for page: Dictionary in data["pages"]:
		if not (page.get("entries", []) as Array).is_empty():
			last_page = page
	var last: Dictionary = (last_page["entries"] as Array).back()
	assert_eq(last.get("text"), "Danny out Aug 14.")
	assert_false(last.has("date"), "the last line has no date in the date column")
	var hand := str(last.get("hand"))
	for page: Dictionary in data["pages"]:
		for entry: Dictionary in page.get("entries", []):
			if entry != last:
				assert_ne(str(entry.get("hand")), hand, "nobody else writes in the last line's hand")


# --- The reading view ---------------------------------------------------------------

func test_opens_on_the_last_written_spread_and_blocks() -> void:
	watch_signals(gui)
	gui.open_logbook()
	var view := gui.logbook
	assert_true(view.is_open())
	assert_true(gui.is_blocking(), "reading blocks the game like the notebook")
	assert_signal_emitted_with_parameters(gui, "blocking_changed", [true])
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "the mouse shows while reading")
	assert_eq(view.spread, view.last_written_spread())
	assert_gt(view.spread, 0, "the last written spread is not the first")
	assert_lt(view.spread, view.spread_count() - 1, "blank pages follow it")
	var right: Dictionary = view.spread_pages(view.spread)[1]
	var last: Dictionary = (right.get("entries", []) as Array).back()
	assert_eq(last.get("text"), "Danny out Aug 14.", "the last line is on show")
	assert_eq(_page(1).placed.back().get("entry"), last, "and written on the right page")
	view.close()
	assert_false(gui.is_blocking())
	assert_signal_emitted_with_parameters(gui, "blocking_changed", [false])


func test_pages_turn_forward_and_back_within_the_book() -> void:
	gui.open_logbook()
	var view := gui.logbook
	var start := view.spread
	assert_true(view.previous_spread())
	assert_eq(view.spread, start - 1)
	while view.previous_spread():
		pass
	assert_eq(view.spread, 0, "back to the cover")
	assert_false(view.previous_spread(), "nothing before the cover")
	assert_eq(view.spread, 0)
	assert_true(_page(0).is_endpaper(), "the inside cover is on the left")
	while view.next_spread():
		pass
	assert_eq(view.spread, view.spread_count() - 1)
	assert_false(view.next_spread(), "nothing after the last page")
	assert_eq(view.spread, view.spread_count() - 1)
	view.close()
	gui.open_logbook()
	assert_eq(view.spread, view.last_written_spread(), "opens on the last written spread again")


func test_keys_turn_pages_and_close_the_book() -> void:
	gui.open_logbook()
	var view := gui.logbook
	var start := view.spread
	_press(&"move_left")
	assert_eq(view.spread, start - 1, "A goes back")
	_press(&"move_right")
	_press(&"move_right")
	assert_eq(view.spread, start + 1, "D goes on")
	_press(&"ui_left")
	assert_eq(view.spread, start, "so do the arrow keys")
	_press(&"pause")
	assert_false(view.is_open(), "Esc closes the book")
	assert_false(gui.is_blocking())
	gui.open_logbook()
	_press(&"interact")
	assert_false(view.is_open(), "so does E")
	assert_false(gui.is_blocking())


func test_clicking_a_corner_or_the_mouse_buttons_turn_pages() -> void:
	gui.open_logbook()
	var view := gui.logbook
	var start := view.spread
	_click(view.corner_point(-1))
	assert_eq(view.spread, start - 1, "the left corner goes back")
	_click(view.corner_point(1))
	assert_eq(view.spread, start, "the right corner goes on")
	_click(view.size * 0.5)
	assert_eq(view.spread, start, "a click on the page itself does nothing")
	_click(Vector2.ZERO, MOUSE_BUTTON_XBUTTON1)
	assert_eq(view.spread, start - 1, "the mouse's back button goes back")
	_click(Vector2.ZERO, MOUSE_BUTTON_WHEEL_DOWN)
	assert_eq(view.spread, start, "the wheel turns pages")


func test_every_page_fits_in_its_lines() -> void:
	gui.open_logbook()
	var view := gui.logbook
	for index in view.spread_count():
		while view.spread > index:
			view.previous_spread()
		while view.spread < index:
			view.next_spread()
		var pages := view.spread_pages(index)
		for k in 2:
			var page_view := _page(k)
			if pages[k].is_empty() or page_view.is_endpaper():
				continue
			assert_eq(page_view.placed.size(), (pages[k].get("entries", []) as Array).size(),
				"spread %d page %d: every entry is written" % [index, k])
			assert_true(page_view._place_entries() <= page_view.capacity(),
				"spread %d page %d: the writing fits on the ruled lines" % [index, k])


func test_reads_without_handwriting_fonts() -> void:
	Hand.plain_only = true
	Hand.clear_fonts()
	gui.open_logbook()
	var view := gui.logbook
	assert_true(view.is_open())
	for hand: Variant in view.hands.values():
		assert_true(hand.plain, "the default font stands in")
	assert_eq((_page(1).placed.back().get("entry") as Dictionary).get("text"), "Danny out Aug 14.")


func test_the_notebook_and_map_close_the_book() -> void:
	GameState.give_item("map")
	gui.open_logbook()
	gui.open_notebook("clues")
	assert_false(gui.logbook.is_open())
	assert_true(gui.notebook.is_open())
	gui.open_logbook()
	assert_false(gui.notebook.is_open(), "and the book closes the notebook")
	assert_true(gui.logbook.is_open())
	gui.close_screens()
	assert_false(gui.logbook.is_open())
	assert_false(gui.is_blocking())


# --- On the desk --------------------------------------------------------------------

func test_day_one_reading_opens_the_book_adds_the_clue_and_finishes_the_step() -> void:
	var spec := _day_spawn(1, "logbook")
	assert_eq(spec.get("read"), "logbook", "day 1's logbook opens the book")
	TaskManager.start_day(Content.day(1))
	var spawner := Spawner.new()
	add_child_autofree(spawner)
	spawner.read_requested.connect(func(book: String) -> void: gui.open_logbook(book))
	watch_signals(spawner)
	watch_signals(GameState)
	watch_signals(TaskManager)
	spawner.spawn_day([spec])
	assert_eq(spawner.nodes.size(), 1, "the day's logbook replaces the standing one")
	var it := _use(spawner, "logbook")
	assert_signal_emitted_with_parameters(spawner, "read_requested", ["logbook"])
	assert_true(gui.logbook.is_open(), "the pages show")
	assert_true(Notebook.has_clue("danny_out_aug14"), "the clue is added")
	assert_signal_emitted_with_parameters(GameState, "effect_requested", [{"dialogue": "day01_logbook"}])
	assert_signal_emitted_with_parameters(TaskManager, "step_done", ["settle_in", 0])
	assert_true(it.last_use_mattered)
	assert_true(it.enabled, "the book can be read again")
	gui.logbook.close()
	_use(spawner, "logbook")
	assert_true(gui.logbook.is_open(), "reading again opens the book")
	assert_signal_emit_count(spawner, "read_requested", 2)
	assert_signal_emit_count(GameState, "effect_requested", 1, "but plays nothing again")
	assert_signal_emit_count(TaskManager, "step_done", 1)


func test_a_mid_day_save_remembers_the_first_read() -> void:
	var spawner := Spawner.new()
	add_child_autofree(spawner)
	watch_signals(GameState)
	spawner.spawn_day([_day_spawn(1, "logbook")])
	spawner.restore_used(["logbook"])
	_use(spawner, "logbook")
	assert_signal_not_emitted(GameState, "effect_requested", "a reload does not replay Cal's lines")
	assert_false(Notebook.has_clue("danny_out_aug14"))


func test_cal_reads_aloud_while_the_book_is_open() -> void:
	gui.open_logbook()
	DialogueRunner.start("day01_logbook")
	await wait_seconds(0.6)
	var first := str((Content.dialogue("day01_logbook")["nodes"] as Dictionary)["n03"]["text"])
	assert_eq(gui.dialogue.subtitle.current_text(), first, "the line shows over the book")
	for i in 3:
		await wait_seconds(0.4)
		_press(&"advance_dialogue")
		await wait_process_frames(2)
	assert_true(gui.logbook.is_open(), "skipping a line leaves the book open")
	var journal: Array[String] = []
	for note: Dictionary in Notebook.notes:
		journal.append(str(note.get("text")))
	assert_string_contains("\n".join(journal), "Danny out Aug 14.", "the journal note is written")


func test_the_logbook_lies_on_the_desk_on_later_days() -> void:
	for day in range(2, Content.LAST_DAY + 1):
		assert_true(_day_spawn(day, "logbook").is_empty(), "day %d uses the standing logbook" % day)
	var desk := Content.standing_logbook()
	assert_eq(desk.get("place"), "cabin_desk")
	assert_eq(desk.get("read"), "logbook")
	assert_false(desk.has("effects"))
	var spawner := Spawner.new()
	add_child_autofree(spawner)
	spawner.read_requested.connect(func(book: String) -> void: gui.open_logbook(book))
	watch_signals(GameState)
	spawner.spawn_day([])
	assert_true(spawner.nodes.has("logbook"))
	_use(spawner, "logbook")
	assert_true(gui.logbook.is_open())
	assert_signal_not_emitted(GameState, "effect_requested")
	assert_false(Notebook.has_clue("danny_out_aug14"), "no clue from a plain read")
