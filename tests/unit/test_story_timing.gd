extends GutTest
## The story's timing on the real days: the clock waits for the evening a
## story needs, a cut to dusk or night only comes once Cal has done what
## leads to it, and nights don't start before the day's work.

const SAVE_PATH := "user://test_story_timing_save.json"
const DialogueView := preload("res://scenes/ui/dialogue/dialogue_view.gd")

var _effects: Array[Dictionary] = []
var _finished: Array[String] = []
## Starts conversations asked for by effects, as the game's director does.
var _director_on: bool = false


func before_each() -> void:
	DialogueRunner.stop_all()
	GameState.reset()
	Notebook.reset()
	ThreatDirector.reset()
	SaveSystem.path = SAVE_PATH
	Content.clear_cache()
	TimeOfDay.running = false
	TaskManager.start_day({})
	TaskManager.update_position(Vector3.INF)
	_effects.clear()
	_finished.clear()
	_director_on = false
	if not GameState.effect_requested.is_connected(_on_effect):
		GameState.effect_requested.connect(_on_effect)
	if not DialogueRunner.finished.is_connected(_on_finished):
		DialogueRunner.finished.connect(_on_finished)


func after_each() -> void:
	GameState.effect_requested.disconnect(_on_effect)
	DialogueRunner.finished.disconnect(_on_finished)
	DialogueRunner.stop_all()
	TaskManager.start_day({})
	TimeOfDay.running = false


func after_all() -> void:
	SaveSystem.delete_save()
	SaveSystem.path = SaveSystem.SAVE_PATH
	Content.clear_cache()


func _on_effect(effect: Dictionary) -> void:
	_effects.append(effect)
	if _director_on and effect.has("dialogue"):
		DialogueRunner.start(str(effect["dialogue"]))


func _on_finished(id: String) -> void:
	_finished.append(id)


func _cards() -> Array[String]:
	var out: Array[String] = []
	for e in _effects:
		if e.has("card"):
			out.append(str(e["card"]))
	return out


## Starts a real story day the way the director does: the clock set to the
## day's first hour, then TaskManager, with Cal at the day's start place.
func _start(day: int) -> Dictionary:
	var data := Content.day(day)
	GameState.day = day
	TimeOfDay.set_hour(float(data.get("start_hour", 8.0)))
	TaskManager.start_day(data)
	_stand_at(str(data.get("start_place", "cabin_porch")))
	return data


func _stand_at(place: String, offset := Vector2.ZERO) -> void:
	var p := Content.place_xz(place) + offset
	TaskManager.update_position(Vector3(p.x, 0.0, p.y))


## Runs the clock as the game does, `hours` of game time in small frames.
func _run_clock(hours: float) -> void:
	var was := TimeOfDay.seconds_per_hour
	TimeOfDay.seconds_per_hour = 1.0
	TimeOfDay.running = true
	var frames := int(ceil(hours / 0.05))
	for i in frames:
		TimeOfDay._process(0.05)
	TimeOfDay.running = false
	TimeOfDay.seconds_per_hour = was


func _bearing_at(place: String, offset := Vector2.ZERO) -> void:
	var p := Content.place_xz(place) + offset
	TaskManager.update_position(Vector3(p.x, 0.0, p.y))
	Notebook.add_bearing(Vector3(p.x, 0.0, p.y), 10.0, "AF-2", 1.0)


func _progress(task: String) -> int:
	return int(TaskManager.progress.get(task, -1))


func _current_texts() -> Array[String]:
	var out: Array[String] = []
	for entry in TaskManager.current_steps():
		out.append(str(entry["text"]))
	return out


# --- Day 2: the north rise at dusk ---------------------------------------------------

func test_day2_clock_does_not_run_into_the_evening_before_the_north_rise() -> void:
	_start(2)
	_run_clock(20.0)
	assert_almost_eq(TimeOfDay.hour, 19.5, 0.01,
		"with the bearings still to take, the day stops at the dusk the story cuts to")
	_bearing_at("bearing_west")
	_bearing_at("bearing_east")
	_bearing_at("bearing_north", Vector2(0.0, 19.0))
	_run_clock(3.0)
	assert_almost_eq(TimeOfDay.hour, 19.5, 0.01, "still waiting for Cal on the north rise")
	assert_false("Dusk" in _cards())


func test_day2_dusk_only_comes_when_cal_sits_down_on_the_north_rise() -> void:
	_start(2)
	_bearing_at("bearing_west")
	_bearing_at("bearing_east")
	# The hint for the last bearing shows 20 m out, so that's where it's taken.
	_bearing_at("bearing_north", Vector2(0.0, 19.0))
	assert_eq(_progress("telemetry"), 1, "three bearings")
	assert_false("Dusk" in _cards(), "no cut while Cal is still below the rise")
	assert_string_contains(TaskManager.next_objective(), "north rise")
	assert_string_contains(TaskManager.next_objective(), "wolves", "the task says what the pack is")
	_stand_at("bearing_north", Vector2(0.0, 6.0))
	_stand_at("bearing_north")
	assert_false("Dusk" in _cards(), "walking up there isn't the cut: Cal waits there for dusk")
	assert_true(TaskManager.names_target("north_rise_log"), "the log counts for a step today")
	assert_false(TaskManager.names_target("no_such_thing"))
	var said := []
	var hear := func(reason: String) -> void: said.append(reason)
	TaskManager.end_blocked.connect(hear)
	TaskManager.explain_not_yet()
	TaskManager.end_blocked.disconnect(hear)
	assert_eq(said, ["Not yet: " + TaskManager.next_objective()], "used too early, a thing says what comes first")
	assert_eq(_progress("telemetry"), 1)
	TaskManager.notify("interact", {"target": "north_rise_log"})
	assert_true("Dusk" in _cards(), "sitting down to wait brings the dusk")
	assert_eq(_progress("telemetry"), 2)
	TimeOfDay.set_hour(19.5) # the cut, as the director plays it
	assert_eq(_progress("telemetry"), 3, "the wolves howl at dusk")
	assert_string_contains(" ".join(_current_texts()), "Head back to the cabin")


func test_day2_bed_does_not_start_the_night_before_the_evening() -> void:
	_start(2)
	assert_false(" ".join(_current_texts()).contains("Turn in"), "no bed step in the morning")
	_stand_at("cabin_bed")
	TaskManager.notify("interact", {"target": "cabin_bed"})
	assert_eq(_progress("night"), 0, "the bed doesn't start the night at 7 a.m.")
	assert_false("2 a.m." in _cards())
	assert_eq(TaskManager.next_objective(), "Take three bearings on AF-2 from the rises round the cabin")
	# The whole evening, then the bed.
	_bearing_at("bearing_west")
	_bearing_at("bearing_east")
	_bearing_at("bearing_north")
	TaskManager.notify("interact", {"target": "north_rise_log"})
	TimeOfDay.set_hour(19.5)
	_stand_at("cabin_porch")
	assert_true(TaskManager.is_task_done(TaskManager.tasks()[0]))
	assert_eq(TaskManager.next_objective(), "Turn in for the night")
	TaskManager.notify("interact", {"target": "cabin_bed"})
	assert_eq(_progress("night"), 1)
	assert_true("2 a.m." in _cards())


# --- Day 2's night: the raid ends in sleep ---------------------------------------------

## The dialogue box on screen, which times the lines and moves conversations on.
func _dialogue_box() -> Control:
	var view: Control = DialogueView.new()
	add_child_autofree(view)
	return view


## Lets up to `seconds` of conversation play out in the dialogue box, taking
## the first answer whenever choices come up.
func _play_talk(view: Control, seconds: float = 300.0) -> void:
	var t := 0.0
	while DialogueRunner.is_running() and t < seconds:
		if view.choices.is_open():
			view.choices.pick(0)
		view._process(0.25)
		t += 0.25


func test_a_conversation_that_starts_when_another_ends_plays_through() -> void:
	Content._cache[Content.dialogue_path("chain_a")] = {"start": "a", "nodes": {
		"a": {"speaker": "cal", "text": "First.", "end": true}}}
	Content._cache[Content.dialogue_path("chain_b")] = {"start": "a", "nodes": {
		"a": {"speaker": "cal", "text": "Second, said when the first ends.", "next": "b"},
		"b": {"speaker": "cal", "text": "And more.", "end": true}}}
	var view := _dialogue_box()
	_director_on = true
	TaskManager.start_day({"day": 99, "tasks": [], "events": [
		{"id": "then", "trigger": {"type": "dialogue_done", "id": "chain_a"}, "effects": [{"dialogue": "chain_b"}]}],
		"end": {"text": "Sleep", "trigger": {"type": "interact", "target": "cabin_bed"}}})
	DialogueRunner.start("chain_a")
	_play_talk(view, 60.0)
	assert_eq(_finished, ["chain_a", "chain_b"] as Array[String], "the second conversation is shown and ends")
	assert_false(DialogueRunner.is_running(), "nothing is left hanging")


func test_day2_night_ends_in_sleep_after_the_raid() -> void:
	var view := _dialogue_box()
	_director_on = true
	var bed := Interactable.new()
	bed.target_id = "cabin_bed"
	bed.prompt = "Sleep"
	bed.prompt_from_step = true
	add_child_autofree(bed)
	_start(2)
	_play_talk(view)
	_bearing_at("bearing_west")
	_bearing_at("bearing_east")
	_bearing_at("bearing_north")
	_play_talk(view)
	TaskManager.notify("interact", {"target": "north_rise_log"})
	TimeOfDay.set_hour(19.5)
	# The wolves, then the man at the treeline, then Ruth on the radio.
	_play_talk(view)
	assert_true("day02_howl" in _finished)
	assert_true("day02_watcher" in _finished, "the watcher's lines play to the end")
	assert_true("day02_dusk" in _finished, "and Ruth's dusk call after them")
	assert_false(DialogueRunner.is_running(), "no conversation left hanging into the night")
	_stand_at("cabin_porch")
	assert_eq(bed.current_prompt(), "Turn in for the night")
	bed.use()
	assert_true("2 a.m." in _cards())
	TimeOfDay.set_hour(2.0)
	_play_talk(view)
	assert_true("day02_raid" in _finished, "the raid's lines play (with the hint to make noise)")
	TaskManager.notify("survive", {"encounter": "cabin_raid"})
	assert_eq(TaskManager.next_objective(), "Settle down after the raid")
	assert_eq(bed.current_prompt(), "Sleep")
	watch_signals(TaskManager)
	watch_signals(bed)
	bed.use()
	assert_signal_emitted_with_parameters(bed, "use_finished", [true])
	assert_signal_emitted(TaskManager, "day_end_requested", "E on the bed ends the day")
	# The director plays the evening call and then moves to day 3.
	DialogueRunner.start("day02_night")
	assert_eq(DialogueRunner.current_id, "day02_night", "the evening call starts at once")
	_play_talk(view)
	assert_true("day02_night" in _finished)
	assert_false(DialogueRunner.is_running())


# --- The same pattern on other days -------------------------------------------------

func test_day6_night_waits_for_the_drill_camp_and_the_walk_home() -> void:
	_start(6)
	assert_eq(_progress("home"), 0, "starting on the porch isn't walking back from the plateau")
	TaskManager.notify("interact", {"target": "cabin_bed"})
	assert_eq(_progress("night"), 0, "no 2 a.m. emergency before the drill camp")
	assert_false("2 a.m." in _cards())


func test_day11_bait_site_waits_for_the_day_and_comes_at_dusk() -> void:
	_start(11)
	_stand_at("drill_road")
	_stand_at("bait_site_2")
	assert_eq(_progress("night"), 0, "the bait site at noon is not the night scene")
	assert_false(_effects.any(func(e: Dictionary) -> bool: return e.get("dialogue", "") == "day11_bait2"))
	_run_clock(16.0)
	assert_almost_eq(TimeOfDay.hour, 19.5, 0.01, "the day waits at dusk for the bait site")
	for task: String in ["jesse", "truck", "caleb"]:
		TaskManager.progress[task] = (TaskManager.tasks().filter(func(t: Dictionary) -> bool:
			return t["id"] == task)[0]["steps"] as Array).size()
	_stand_at("bait_site_2", Vector2(60.0, 0.0))
	_stand_at("bait_site_2")
	assert_eq(_progress("night"), 1)
	assert_eq(_cards(), ["Dusk"] as Array[String])


# --- The format ---------------------------------------------------------------------

func test_validator_checks_task_after() -> void:
	Content._cache[Content.day_path(97)] = {"day": 97, "start_place": "cabin_porch",
		"tasks": [
			{"id": "a", "steps": [{"text": "x", "trigger": {"type": "hour", "hour": 9.0}}]},
			{"id": "b", "after": ["a"], "steps": [{"text": "y", "trigger": {"type": "hour", "hour": 10.0}}]},
			{"id": "c", "after": ["d", "nope"], "steps": [{"text": "z", "trigger": {"type": "hour", "hour": 11.0}}]},
			{"id": "d", "after": "a", "steps": [{"text": "w", "trigger": {"type": "hour", "hour": 12.0}}]}],
		"end": {"text": "e", "trigger": {"type": "hour", "hour": 13.0}}}
	var validator := ContentValidator.new()
	validator._check_day(97)
	var text := " ".join(validator.errors)
	assert_eq(validator.errors.size(), 3, text)
	assert_string_contains(text, "task c: \"after\" names 'd'")
	assert_string_contains(text, "task c: \"after\" names 'nope'")
	assert_string_contains(text, "task d: \"after\" must be a list")
