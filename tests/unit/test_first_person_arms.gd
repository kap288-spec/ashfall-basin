extends GutTest
## Cal's first-person arms (FirstPersonArms) and the cabin chores they act
## out (CabinChores): the clips run to the end and say so, Cal can't move,
## look or use anything while they play and gets the view back exactly after,
## the wood toss leaves the stove lit, and the arms hide when idle.

const STEP := 1.0 / 30.0
const SCRATCH_SAVE := "user://test_first_person_arms_save.json"

var world: Node3D
var builder: WorldBuilder
var player: Player
var camera: Camera3D
var arms: FirstPersonArms
var chores: CabinChores
var interactor: Interactor
var _save_path: String


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	world = Node3D.new()
	add_child_autofree(world)
	builder = WorldBuilder.new()
	builder.name = "Structures"
	world.add_child(builder)
	builder.build()
	player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	world.add_child(player)
	camera = player.get_node("Neck/Bob/Head/Camera3D") as Camera3D
	arms = FirstPersonArms.new()
	arms.player = player
	camera.add_child(arms)
	chores = CabinChores.new()
	chores.builder = builder
	chores.arms = arms
	world.add_child(chores)
	interactor = Interactor.new()
	interactor.camera = camera
	interactor.player = player
	player.add_child(interactor)


func after_each() -> void:
	SaveSystem.path = _save_path
	# Building the world moves places onto the buildings' anchors.
	Content.clear_cache()


# --- Helpers ---------------------------------------------------------------------

func _cabin() -> Node3D:
	return builder.buildings["research_cabin"]


## Puts Cal in the cabin at cabin-local `at`, facing `yaw_deg`, looking down
## a little, as the game's _put_player does.
func _put_cal(at: Vector3, yaw_deg: float) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = _cabin().to_global(at)
	player.neck.rotation = Vector3(0.0, _cabin().global_rotation.y + deg_to_rad(yaw_deg), 0.0)
	player.head.rotation = Vector3(deg_to_rad(-25.0), 0.0, 0.0)
	player.reset_physics_interpolation()


func _splash_targets() -> Dictionary:
	return {
		"stand": builder.anchor_of("research_cabin", "Anchor_basin_stand"),
		"water": builder.anchor_of("research_cabin", "Anchor_basin_water"),
	}


## Steps the playing clip to its end; returns the seconds it took.
func _run_out(limit: float = 8.0) -> float:
	var t := 0.0
	while arms.is_playing() and t < limit:
		arms.advance(STEP)
		t += STEP
	return t


# --- Tests -----------------------------------------------------------------------

func test_arms_hidden_when_idle() -> void:
	assert_false(arms.visible, "no arms in view before anything plays")
	assert_false(arms.is_playing())
	_put_cal(Vector3(1.6, 0.6, 1.6), 200.0)
	arms.play(&"splash_face", _splash_targets())
	assert_true(arms.visible, "the arms show while a clip plays")
	_run_out()
	assert_false(arms.visible, "and hide again after")


func test_splash_finishes_and_signals() -> void:
	_put_cal(Vector3(1.6, 0.6, 1.6), 200.0)
	watch_signals(arms)
	arms.play(&"splash_face", _splash_targets())
	assert_signal_emitted(arms, "started")
	assert_true(arms.is_playing())
	var took := _run_out()
	assert_false(arms.is_playing())
	assert_signal_emitted_with_parameters(arms, "finished", [&"splash_face"])
	assert_signal_emitted(arms, "cue")
	assert_between(took, 2.5, 3.6, "the splash takes about three seconds")


func test_input_blocked_during_and_restored_after() -> void:
	_put_cal(Vector3(1.6, 0.6, 1.6), 200.0)
	var neck := player.neck.rotation
	var head := player.head.rotation
	var view := camera.transform
	arms.play(&"splash_face", _splash_targets())
	for i in 30:
		arms.advance(STEP)
	assert_true(player.busy, "Cal's hands are busy")
	player._look(40.0, 25.0)
	assert_eq(player.head.rotation, head, "no looking around")
	assert_eq(player.neck.rotation, neck)
	interactor._physics_process(STEP)
	assert_null(interactor.focused, "no E prompt while the hands are busy")
	assert_ne(camera.transform, view, "the clip moves the view")
	_run_out()
	assert_false(player.busy, "Cal is free again")
	assert_eq(camera.transform, view, "the view is back exactly")
	assert_eq(player.neck.rotation, neck)
	assert_eq(player.head.rotation, head)
	player._look(10.0, 0.0)
	assert_ne(player.neck.rotation, neck, "and they can look around again")


func test_wood_toss_lights_the_stove() -> void:
	builder.set_cabin_light("cabin_stove", false, true)
	assert_false(builder.cabin_light_on("cabin_stove"))
	_put_cal(Vector3(1.95, 0.6, 1.1), -75.0)
	watch_signals(arms)
	builder._use_cabin_light("cabin_stove")
	assert_true(arms.is_playing(), "Build up the fire plays the toss")
	var door := _cabin().get_node("StoveDoor") as Node3D
	var door_rest := door.rotation.y
	_run_out()
	assert_signal_emitted_with_parameters(arms, "finished", [&"toss_wood"])
	assert_true(builder.cabin_light_on("cabin_stove"), "the stove ends up lit")
	assert_not_null(_cabin().get_node_or_null("StoveLog"), "the log is in the stove")
	assert_almost_eq(door.rotation.y, door_rest, 0.001, "the door is back as it was")
	assert_false(player.busy)
	builder.set_cabin_light("cabin_stove", false, true)
	var burnt := _cabin().get_node_or_null("StoveLog")
	assert_true(burnt == null or burnt.is_queued_for_deletion(), "the log burns away with the fire")


func test_cancel_mid_toss_is_safe() -> void:
	builder.set_cabin_light("cabin_stove", false, true)
	_put_cal(Vector3(1.95, 0.6, 1.1), -75.0)
	var view := camera.transform
	builder._use_cabin_light("cabin_stove")
	for i in 50:
		arms.advance(STEP)
	arms.cancel()
	assert_false(arms.is_playing())
	assert_false(arms.visible)
	assert_false(player.busy)
	assert_eq(camera.transform, view)
	assert_true(builder.cabin_light_on("cabin_stove"), "a cut-short toss still lights the stove")
	assert_eq(arms.get_node("ArmR/Hand/Grip").get_child_count(), 0, "nothing is left in Cal's hand")
