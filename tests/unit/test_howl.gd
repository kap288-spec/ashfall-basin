extends GutTest
## Howling (Hands, H): Cal cups their hands round their mouth and howls up at
## the sky (the "howl" clip of ArmClips, played by FirstPersonArms). The clip
## exists and lasts as long as the howl sound, it tips the view up and gives
## it back exactly, a second H while it plays does nothing, the howl still
## makes noise and counts as howling back to the pack, and whatever Cal
## carries is put away for it and comes back after.

const GAME_UI := preload("res://scenes/ui/game_ui.tscn")
const STEP := 1.0 / 30.0
const SCRATCH_SAVE := "user://test_howl_save.json"

var gui: GameUI
var player: Player
var camera: Camera3D
var arms: FirstPersonArms
var hands: Hands
var _save_path: String


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	DialogueRunner.stop_all()
	GameState.reset()
	gui = GAME_UI.instantiate() as GameUI
	add_child_autofree(gui)
	var world := Node3D.new()
	add_child_autofree(world)
	player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	world.add_child(player)
	camera = player.get_node("Neck/Bob/Head/Camera3D") as Camera3D
	hands = Hands.new()
	player.add_child(hands)
	hands.setup(gui, player, camera)
	arms = FirstPersonArms.new()
	arms.player = player
	camera.add_child(arms)
	# Wired as the game wires them (Game._ready).
	arms.started.connect(func(_clip: StringName) -> void: hands.set_stowed(true))
	arms.finished.connect(func(_clip: StringName) -> void: hands.set_stowed(false))
	hands.arms = arms


func after_each() -> void:
	SaveSystem.path = _save_path
	GameState.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Helpers ---------------------------------------------------------------------

func _press_h() -> void:
	var event := InputEventAction.new()
	event.action = &"howl"
	event.pressed = true
	hands._unhandled_input(event)


## How far above the horizon the camera looks, in degrees.
func _pitch() -> float:
	return rad_to_deg(asin(clampf(-camera.global_basis.z.y, -1.0, 1.0)))


## Steps the playing clip on by about `seconds`.
func _run(seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.001 and arms.is_playing():
		arms.advance(STEP)
		t += STEP


## Steps the playing clip to its end; returns the seconds it took.
func _run_out(limit: float = 12.0) -> float:
	var t := 0.0
	while arms.is_playing() and t < limit:
		arms.advance(STEP)
		t += STEP
	return t


# --- Tests -----------------------------------------------------------------------

func test_howl_clip_exists_and_lasts_as_long_as_the_howl() -> void:
	var clip := ArmClips.get_clip(&"howl")
	assert_false(clip.is_empty(), "there is a howl clip")
	var stream := load("res://audio/%s.ogg" % ArmClips.HOWL_SOUND) as AudioStream
	var seconds := ArmClips.howl_seconds()
	assert_almost_eq(seconds, stream.get_length() / ArmClips.HOWL_PITCH, 0.001, "the howl as it plays, at its pitch")
	var cues: Array = clip["cues"]
	var cue: Array = cues[0]
	assert_eq(str(cue[1]), "howl", "a cue where the howl starts")
	assert_eq(str(cue[2]), ArmClips.HOWL_SOUND, "and the howl sound plays there")
	var held := float(clip["length"]) - float(cue[0])
	assert_between(held, seconds, seconds + 1.2, "the clip lasts as long as the howl, then the hands come down")
	var longer := float(ArmClips.howl(0.0, seconds + 3.0)["length"])
	assert_almost_eq(longer, float(clip["length"]) + 3.0, 0.01, "a longer howl holds the hands up longer")


func test_the_view_tips_up_at_the_sky() -> void:
	assert_between(ArmClips.howl_tilt(0.0), 25.0, 35.0, "about 30° up from a level look")
	assert_gt(-40.0 + ArmClips.howl_tilt(-40.0), 10.0, "from a look at the ground it still ends above the horizon")
	assert_lte(60.0 + ArmClips.howl_tilt(60.0), 80.01, "never past 80° up")
	assert_almost_eq(ArmClips.howl_tilt(85.0), 0.0, 0.001, "already looking straight up: no further")


func test_h_plays_the_howl_and_gives_the_view_back() -> void:
	player.head.rotation.x = deg_to_rad(-5.0)
	var view := camera.transform
	var head := player.head.rotation
	var neck := player.neck.rotation
	var start_pitch := _pitch()
	watch_signals(arms)
	_press_h()
	assert_true(arms.is_playing(), "H plays the howl")
	assert_signal_emitted_with_parameters(arms, "started", [&"howl"])
	assert_true(arms.visible, "Cal's hands show")
	assert_true(player.busy, "and are busy")
	_run(2.5)
	assert_between(_pitch() - start_pitch, 25.0, 36.0, "Cal looks up at the sky")
	var right := arms.get_node("ArmR/Hand") as Node3D
	var left := arms.get_node("ArmL/Hand") as Node3D
	for hand: Node3D in [right, left]:
		assert_between(hand.position.y, -0.22, -0.1, "the wrists are just below the mouth")
		assert_between(hand.position.z, -0.16, -0.05, "close in front of the face")
	assert_between(right.position.x, 0.03, 0.12, "the right hand on the right of the mouth")
	assert_between(left.position.x, -0.12, -0.03, "the left on the left")
	for side: String in ["R", "L"]:
		var tip := arms.get_node("Arm%s/Hand/F10/F11/F12" % side) as Node3D
		assert_true(camera.is_position_in_frustum(tip.global_position), "the cupped fingers are in view")
	var took := 2.5 + _run_out()
	assert_false(arms.is_playing())
	assert_signal_emitted_with_parameters(arms, "finished", [&"howl"])
	assert_almost_eq(took, ArmClips.HOWL_AT + ArmClips.howl_seconds() + 0.65, 0.2, "as long as the howl")
	assert_eq(camera.transform, view, "the view is back exactly where Cal was looking")
	assert_eq(player.head.rotation, head)
	assert_eq(player.neck.rotation, neck)
	assert_false(player.busy, "Cal is free again")
	assert_false(arms.visible, "and the hands are out of view")


func test_a_second_h_while_howling_does_nothing() -> void:
	watch_signals(arms)
	watch_signals(hands)
	_press_h()
	_run(1.0)
	_press_h()
	hands._shout_cooldown = 0.0
	hands.howl()
	assert_signal_emit_count(arms, "started", 1, "one howl, not started over")
	_run_out()
	assert_signal_emit_count(hands, "noise_made", 1, "and heard once")
	assert_signal_emit_count(arms, "finished", 1)


func test_the_howl_is_heard_and_counts_as_howling_back() -> void:
	# WorldEvents as the game has it, with the pack out there to answer.
	var events := WorldEvents.new()
	var game := Game.new()
	var spawner := Spawner.new()
	var pack := WolfPack.new()
	autofree(events)
	autofree(game)
	autofree(spawner)
	autofree(pack)
	spawner.nodes["pack"] = pack
	game.spawner = spawner
	events.game = game
	hands.noise_made.connect(events.on_noise)
	events._howl_window = 50.0
	watch_signals(hands)
	_press_h()
	assert_signal_not_emitted(hands, "noise_made", "not before the howl itself starts")
	assert_false(GameState.is_set("howled_back"))
	_run(ArmClips.HOWL_AT + 0.1)
	assert_signal_emitted(hands, "noise_made", "the howl is heard as it starts")
	var params: Array = get_signal_parameters(hands, "noise_made")
	assert_almost_eq(float(params[1]), 0.7, 0.001, "as loud as before")
	assert_eq(params[2], &"howl")
	assert_true(GameState.is_set("howled_back"), "inside the window it counts as howling back")
	_run_out()


func test_what_cal_carries_is_put_away_and_comes_back() -> void:
	GameState.give_item("food_bag")
	var carried := camera.get_node_or_null("Carried") as Node3D
	assert_not_null(carried, "the food bag is carried in view")
	if carried == null:
		return
	assert_true(carried.visible)
	_press_h()
	assert_false(carried.visible, "put away while the hands howl")
	_run_out()
	assert_true(carried.visible, "and back in view after")
	assert_eq(hands.held(), "food_bag", "still the item in hand")


func test_howls_with_any_item_and_the_headlamp_on() -> void:
	for item: String in ["headlamp", "telemetry", "camera"]:
		GameState.give_item(item)
	hands.select_item("camera")
	hands.aim_held(true)
	hands.set_headlamp(true)
	_press_h()
	assert_true(arms.is_playing(), "H howls with the camera raised and the headlamp on")
	assert_false(hands.photo.raised, "the camera comes down to howl")
	_run_out()
	assert_true(hands.headlamp_on(), "the headlamp stays on")
	assert_eq(hands.held(), "camera", "and the same item is in hand")


func test_without_arms_the_howl_is_only_heard() -> void:
	hands.arms = null
	watch_signals(hands)
	hands.howl()
	assert_false(arms.is_playing())
	assert_signal_emitted(hands, "noise_made", "still heard at once")
