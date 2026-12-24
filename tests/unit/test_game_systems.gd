extends GutTest
## The game layer: dates and sun, places, the receiver's signal, interactables
## and the real story days loading cleanly into TaskManager.


func before_each() -> void:
	DialogueRunner.stop_all()
	GameState.reset()
	Notebook.reset()
	TaskManager.start_day({})
	Content.clear_cache()


func after_all() -> void:
	TaskManager.start_day({})
	Content.clear_cache()


func test_declination_follows_the_calendar() -> void:
	assert_almost_eq(Game.declination_for("June 21"), 23.44, 0.2, "midsummer")
	assert_almost_eq(Game.declination_for("September 22"), 0.0, 1.0, "equinox")
	assert_almost_eq(Game.declination_for("September 27 to 28"), Game.declination_for("September 27"), 0.001)
	assert_lt(Game.declination_for("August 16"), Game.declination_for("July 3"), "the sun gets lower")
	assert_almost_eq(Game.declination_for("nonsense"), 23.4, 0.001)


func test_receiver_is_loudest_pointing_at_the_collar() -> void:
	var eye := Vector3.ZERO
	var collar := Vector3(0.0, 0.0, -500.0)
	var at := TelemetryReceiver.strength_for(eye, Vector3.FORWARD, collar)
	var side := TelemetryReceiver.strength_for(eye, Vector3.RIGHT, collar)
	var away := TelemetryReceiver.strength_for(eye, Vector3.BACK, collar)
	assert_gt(at, side)
	assert_gt(side, 0.0, "a faint back lobe still beeps")
	assert_almost_eq(side, away, 0.001)
	var far := TelemetryReceiver.strength_for(eye, Vector3.FORWARD, Vector3(0.0, 0.0, -2000.0))
	assert_gt(at, far, "closer is louder")
	assert_eq(TelemetryReceiver.strength_for(eye, Vector3.FORWARD, Vector3(0.0, 0.0, -9000.0)), 0.0, "out of range")


func test_bearings_are_compass_degrees() -> void:
	assert_almost_eq(TelemetryReceiver.bearing_of(Vector3.FORWARD), 0.0, 0.01, "north is -z")
	assert_almost_eq(TelemetryReceiver.bearing_of(Vector3.RIGHT), 90.0, 0.01)
	assert_almost_eq(TelemetryReceiver.bearing_of(Vector3.BACK), 180.0, 0.01)
	assert_almost_eq(TelemetryReceiver.bearing_of(Vector3.LEFT), 270.0, 0.01)


func test_places_in_the_mine_and_inside_buildings() -> void:
	var inside := Places.position("mine_fork")
	assert_almost_eq(inside.x, Places.MINE_ORIGIN.x + float(Content.place("mine_fork")["x"]), 0.01)
	assert_true(Places.in_mine("mine_fork"))
	assert_false(Places.in_mine("cabin_porch"))
	Places.override("cabin_desk", Vector3(1.0, 2.0, 3.0))
	assert_eq(Places.position("cabin_desk"), Vector3(1.0, 2.0, 3.0))
	Places.override("brand_new_place", Vector3(4.0, 5.0, 6.0))
	assert_true(Places.exists("brand_new_place"))


func test_using_an_interactable_advances_its_step() -> void:
	TaskManager.start_day({"day": 1, "tasks": [{"id": "t", "text": "T", "steps": [
		{"text": "Use the thing", "trigger": {"type": "interact", "target": "thing"}}]}]})
	var it := Interactable.new()
	it.target_id = "thing"
	it.prompt_from_step = true
	add_child_autofree(it)
	assert_eq(it.current_prompt(), "Use the thing", "a live step names the prompt")
	watch_signals(it)
	it.use()
	assert_signal_emitted_with_parameters(it, "use_finished", [true])
	assert_true(TaskManager.all_done())
	it.use()
	assert_signal_emitted_with_parameters(it, "use_finished", [false], 1)


func test_once_interactables_turn_off() -> void:
	var it := Interactable.new()
	it.once = true
	add_child_autofree(it)
	it.use()
	assert_false(it.enabled)


func test_every_story_day_starts_and_names_known_places() -> void:
	for n in range(1, Content.LAST_DAY + 1):
		var data := Content.day(n)
		assert_false(data.is_empty(), "day %d loads" % n)
		TaskManager.start_day(data)
		assert_gt(TaskManager.tasks().size(), 0, "day %d has tasks" % n)
		assert_true(Places.exists(str(data.get("start_place", ""))), "day %d start place" % n)
		for spawn: Dictionary in data.get("spawns", []):
			assert_true(Places.exists(str(spawn.get("place", ""))), "day %d spawn %s place" % [n, spawn.get("id", "?")])


func test_system_text_has_every_caught_card() -> void:
	var text: Dictionary = Content.load_json("res://data/system_text.json")
	var caught: Dictionary = text.get("caught", {})
	for kind in ["grizzly", "black_bear", "cougar", "moose", "wolverine", "rattlesnake", "default"]:
		assert_true(caught.has(kind), kind)
	assert_true(text.has("drowned"))


func test_talk_state_waits_until_the_step_asking_for_it() -> void:
	TaskManager.start_day({"day": 6, "tasks": [{"id": "t", "text": "T", "steps": [
		{"text": "Read the map", "trigger": {"type": "interact", "target": "map"}},
		{"text": "Talk to Caleb", "trigger": {"type": "talk", "npc": "caleb"}}]}]})
	assert_eq(TaskManager.talk_state("caleb"), "waiting", "the map comes first")
	assert_eq(TaskManager.talk_state("june"), "none", "no step asks for June")
	TaskManager.notify("interact", {"target": "map"})
	assert_eq(TaskManager.talk_state("caleb"), "live", "his step is up")
	TaskManager.notify("talk", {"npc": "caleb"})
	assert_eq(TaskManager.talk_state("caleb"), "done", "talked")


func test_people_sharing_a_talk_count_together() -> void:
	TaskManager.start_day({"day": 5, "tasks": [{"id": "t", "text": "T", "steps": [
		{"text": "Talk to Theo and Mara", "trigger": {"type": "talk", "npc": "theo"}}]},
		{"id": "u", "text": "U", "steps": [
		{"text": "Talk to Mara", "trigger": {"type": "talk", "npc": "mara"}}]}]})
	assert_eq(TaskManager.talk_state("theo"), "live")
	assert_eq(TaskManager.talk_state("mara"), "live")
	TaskManager.notify("talk", {"npc": "theo"})
	TaskManager.notify("talk", {"npc": "mara"})
	assert_true(TaskManager.all_done(), "one conversation finishes both")
