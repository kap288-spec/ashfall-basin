extends GutTest
## The research cabin's doors: the bunk refuses while the plank door stands
## open (Interactable.refusal, data/system_text.json "bed_door_open"), and
## the spring screen door (ScreenDoor) swings open as Cal comes up, slaps
## shut behind them, and is torn off by the night-2 bear for good.

const SCRATCH_SAVE := "user://test_cabin_doors_save.json"
const SLEEP_DAY := {"day": 99, "tasks": [],
	"end": {"text": "Sleep in the cabin", "trigger": {"type": "interact", "target": "cabin_bed"}}}

var world: Node3D
var builder: WorldBuilder
var cal: Node3D
var _save_path: String


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	GameState.reset()
	world = Node3D.new()
	add_child_autofree(world)
	builder = WorldBuilder.new()
	builder.name = "Structures"
	world.add_child(builder)
	builder.build()
	cal = Node3D.new()
	cal.add_to_group(&"player")
	world.add_child(cal)
	cal.global_position = Vector3(0.0, 0.0, 5000.0)
	TaskManager.start_day(SLEEP_DAY)


func after_each() -> void:
	SaveSystem.path = _save_path
	TaskManager.start_day({})
	GameState.reset()
	Content.clear_cache()


func _bed() -> Interactable:
	return builder.fixtures["cabin_bed"]


func _screen() -> ScreenDoor:
	return builder.screen_door()


func _swing_deg() -> float:
	return rad_to_deg((_screen().get_node("Swing") as Node3D).rotation.y)


# --- No sleeping with the door open --------------------------------------------

func test_the_bunk_refuses_while_the_door_stands_open() -> void:
	builder.set_cabin_door(true, true)
	var reasons: Array[String] = []
	builder.fixture_refused.connect(func(text: String) -> void: reasons.append(text))
	_bed().use()
	assert_false(TaskManager.day_over, "no sleep with the door open")
	assert_eq(reasons.size(), 1, "Cal is told why")
	var text: Dictionary = Content.load_json("res://data/system_text.json")
	assert_eq(reasons[0], str(text["bed_door_open"]))
	assert_true(builder.cabin_door_open(), "and the door is left as it was")


func test_the_bunk_works_once_the_door_is_shut() -> void:
	builder.set_cabin_door(false, true)
	_bed().use()
	assert_true(TaskManager.day_over, "door shut: Cal sleeps")


# --- The screen door ---------------------------------------------------------------

func test_the_research_cabin_has_a_screen_door_shut_outside_the_plank_door() -> void:
	var screen := _screen()
	assert_not_null(screen)
	assert_false(screen.is_open)
	assert_false(screen.torn)
	var cabin: Node3D = builder.buildings["research_cabin"]
	var hinge := cabin.get_node("DoorHinge") as Node3D
	assert_gt(screen.position.z, hinge.position.z, "it hangs outside the plank door, on the porch side")


func test_it_swings_open_as_cal_comes_up_and_shuts_behind_them() -> void:
	var screen := _screen()
	await wait_physics_frames(2)
	cal.global_position = screen.to_global(Vector3(-screen.width * 0.5, 0.0, 1.0))
	await wait_physics_frames(2)
	assert_true(screen.is_open, "open as Cal walks up")
	assert_true((screen.get_node("Swing/Body/Shape") as CollisionShape3D).disabled,
		"no collider while open, so it never shoves Cal")
	cal.global_position = screen.to_global(Vector3(-screen.width * 0.5, 0.0, 6.0))
	await wait_seconds(ScreenDoor.SHUT_DELAY + 0.5)
	assert_false(screen.is_open, "slaps shut behind them")
	assert_almost_eq(_swing_deg(), 0.0, 0.5)
	assert_false((screen.get_node("Swing/Body/Shape") as CollisionShape3D).disabled)


func test_the_bear_tears_it_off_and_it_stays_off() -> void:
	var screen := _screen()
	builder.set_screen_door_torn(true)
	assert_true(screen.torn)
	assert_true(GameState.is_set("screen_door_torn"), "the code flag records it for saves")
	var lying := (screen.get_node("Swing") as Node3D).global_transform
	assert_gt(lying.basis.z.dot(Vector3.UP), 0.9, "it lies face up in the grass")
	assert_gt(screen.global_position.distance_to(lying.origin), 2.0, "away from the doorway")
	# Cal walking up no longer swings it.
	cal.global_position = screen.to_global(Vector3(-screen.width * 0.5, 0.0, 1.0))
	await wait_physics_frames(3)
	assert_false(screen.is_open)


func test_a_reloaded_day_two_hangs_it_back() -> void:
	builder.set_screen_door_torn(true)
	builder.set_screen_door_torn(false)
	assert_false(_screen().torn)
	assert_almost_eq(_swing_deg(), 0.0, 0.5)
