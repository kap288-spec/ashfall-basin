extends GutTest
## Co-op (docs/coop-plan.md) without the network: solo play is one player
## hosting, the roster's slots and names, the crew's positions counting for
## the host's steps, where the crew stand, their avatars, animals going for
## the nearest player and following the host's, and a crew member's game
## announcing what the host's found. The networked parts are checked by
## running games side by side (see the plan's "Testing").

var _saved_players: Dictionary


func before_each() -> void:
	_saved_players = Coop.players.duplicate(true)
	DialogueRunner.stop_all()
	GameState.reset()
	Notebook.reset()
	TaskManager.start_day({})
	TaskManager.crew_positions.clear()
	Content.clear_cache()


func after_each() -> void:
	Coop.players = _saved_players
	TaskManager.crew_positions.clear()
	TaskManager.update_position(Vector3.INF)
	TaskManager.start_day({})


func test_solo_play_is_one_player_who_hosts() -> void:
	assert_false(Coop.is_active())
	assert_true(Coop.is_host(), "a solo game runs the story")
	assert_false(Coop.is_client())
	assert_false(Coop.forwarding(), "nothing is sent anywhere")
	assert_eq(Coop.count(), 1)
	assert_eq(Coop.my_slot(), 0, "the solo player is Cal")


func test_solo_story_calls_happen_here() -> void:
	GameState.set_flag("coop_test_flag")
	Notebook.add_clue("june_mine_warning")
	assert_true(GameState.is_set("coop_test_flag"))
	assert_has(Notebook.clues, "june_mine_warning")


func test_the_crew_get_the_lowest_free_slots() -> void:
	Coop.players = {1: {"name": "Cal", "slot": 0}}
	assert_eq(Coop._free_slot(), 1)
	Coop.players[300] = {"name": "Ana", "slot": 1}
	Coop.players[400] = {"name": "Ben", "slot": 3}
	assert_eq(Coop._free_slot(), 2, "a gap left by someone leaving is filled first")
	Coop.players[500] = {"name": "Kim", "slot": 2}
	assert_eq(Coop._free_slot(), -1, "four is a full game")


func test_names_are_tidied_and_never_shared() -> void:
	assert_eq(Coop._clean_name("  Sam \n", "Crew"), "Sam")
	assert_eq(Coop._clean_name("   ", "Crew"), "Crew")
	assert_eq(Coop._clean_name("A very long name indeed for a tag", "Crew").length(), 18)
	Coop.players = {1: {"name": "Sam", "slot": 0}, 300: {"name": "Sam 2", "slot": 1}}
	assert_eq(Coop._unique_name("Sam"), "Sam 3")
	assert_eq(Coop._unique_name("Ana"), "Ana")


func test_an_address_can_name_its_port() -> void:
	assert_eq(Coop.split_address("192.168.1.20:24681"), ["192.168.1.20", 24681])
	assert_eq(Coop.split_address(" 192.168.1.20 "), ["192.168.1.20", Coop.port])
	assert_eq(Coop.split_address(""), ["127.0.0.1", Coop.port], "empty is this computer")
	assert_eq(Coop.split_address("cabin.local"), ["cabin.local", Coop.port])


func test_everyone_else_comes_in_slot_order() -> void:
	Coop.players = {1: {"name": "Cal", "slot": 0}, 500: {"name": "Kim", "slot": 3},
		300: {"name": "Ana", "slot": 1}, 400: {"name": "Ben", "slot": 2}}
	assert_eq(Coop.others(), [300, 400, 500] as Array[int])
	assert_eq(Coop.name_of(400), "Ben")
	assert_eq(Coop.slot_of(500), 3)
	assert_eq(Coop.name_of(1), "Cal")


func _reach_day() -> Dictionary:
	return {"tasks": [{"id": "walk", "title": "Walk", "steps": [
		{"text": "Get to June's gate", "trigger": {"type": "reach", "place": "june_gate", "radius": 15}},
		{"text": "Read the logbook", "trigger": {"type": "interact", "target": "logbook"}}]}]}


func test_a_crew_member_at_a_place_reaches_it_for_everyone() -> void:
	TaskManager.start_day(_reach_day())
	var gate := Places.position("june_gate")
	TaskManager.update_position(gate + Vector3(400.0, 0.0, 0.0))
	assert_eq(int(TaskManager.progress.get("walk", 0)), 0, "Cal is far from the gate")
	TaskManager.crew_positions[300] = gate + Vector3(3.0, 0.0, 0.0)
	TaskManager.update_position(gate + Vector3(400.0, 0.0, 0.0))
	assert_eq(int(TaskManager.progress.get("walk", 0)), 1, "the crew member at the gate counts")


func test_a_crew_member_s_game_can_tell_what_will_count() -> void:
	TaskManager.start_day(_reach_day())
	assert_false(TaskManager.would_count("interact", {"target": "logbook"}), "not the live step yet")
	TaskManager.crew_positions[300] = Places.position("june_gate")
	TaskManager.update_position(Vector3.INF)
	assert_true(TaskManager.would_count("interact", {"target": "logbook"}))
	assert_false(TaskManager.would_count("interact", {"target": "cabin_radio"}))


func test_the_crew_stand_round_cal_not_on_them() -> void:
	assert_eq(CoopSession.slot_offset(0, 0.4), Vector3.ZERO, "Cal stands on the spot")
	var spots: Array[Vector3] = []
	for slot in range(1, 4):
		var at := CoopSession.slot_offset(slot, 0.4)
		assert_almost_eq(at.length(), CoopSession.SLOT_SPACING, 0.01)
		assert_eq(at.y, 0.0)
		for other in spots:
			assert_gt(at.distance_to(other), 0.8, "two of the crew don't share a spot")
		spots.append(at)


func test_each_slot_has_its_own_look() -> void:
	assert_eq(CrewAvatar.look_for_slot(0), "cal")
	assert_eq(CrewAvatar.look_for_slot(2), "crew_2")
	assert_eq(CrewAvatar.look_for_slot(9), "crew_3")
	for slot in 4:
		assert_has(NpcLooks.NAMES, CrewAvatar.look_for_slot(slot))


func test_an_avatar_is_seen_but_never_blocks_or_counts_as_the_player() -> void:
	var avatar := CrewAvatar.new()
	avatar.setup_player(300, 1, "Ana")
	add_child_autofree(avatar)
	assert_null(avatar.get_node_or_null(^"Collider"), "players walk through each other")
	assert_true(avatar.is_in_group(&"crew_avatar"))
	assert_false(avatar.is_in_group(&"player"))
	assert_false(avatar.visible, "hidden until its first pose")
	avatar.apply_pose(Vector3(10.0, 2.0, -4.0), 1.2, -0.2, Vector3.ZERO, 2 | 4)
	assert_true(avatar.visible)
	assert_eq(avatar.global_position, Vector3(10.0, 2.0, -4.0), "the first pose puts it there")
	assert_true(avatar.asleep)
	assert_true(avatar.down)
	assert_false(avatar.riding)
	assert_gt(avatar.eye_position().y, avatar.global_position.y + 1.0)


## A stand-in for Cal: the animals ask for a facing.
class FakeCal:
	extends Node3D
	var is_sprinting: bool = false

	func facing() -> Vector3:
		return Vector3.FORWARD


func _world() -> Node3D:
	var world := Node3D.new()
	add_child_autofree(world)
	return world


func test_an_animal_goes_for_the_nearest_player_on_their_feet() -> void:
	var world := _world()
	var cal := FakeCal.new()
	cal.add_to_group(&"player")
	world.add_child(cal)
	cal.global_position = Vector3(0.0, 0.0, 120.0)
	var near := CrewAvatar.new()
	near.setup_player(300, 1, "Ana")
	world.add_child(near)
	near.apply_pose(Vector3(0.0, 0.0, 20.0), 0.0, 0.0, Vector3.ZERO, 0)
	var bear := Animals.create("black_bear") as Animal
	bear.setup("black_bear", "bear", "unaware", "")
	world.add_child(bear)
	bear.global_position = Vector3.ZERO
	assert_eq(bear.player(), near, "the crew member is closer than Cal")

	near.apply_pose(near.global_position, 0.0, 0.0, Vector3.ZERO, 4)
	var bear2 := Animals.create("black_bear") as Animal
	bear2.setup("black_bear", "bear2", "unaware", "")
	world.add_child(bear2)
	bear2.global_position = Vector3(0.0, 0.0, 2.0)
	assert_eq(bear2.player(), cal, "a player who is down is left alone")


func test_a_puppet_follows_the_host_s_animal() -> void:
	var world := _world()
	var host_bear := Animals.create("black_bear") as Animal
	host_bear.setup("black_bear", "bear", "unaware", "")
	world.add_child(host_bear)
	host_bear.global_position = Vector3(30.0, 0.0, -12.0)
	host_bear.rotation.y = 1.1
	var puppet := Animals.create("black_bear") as Animal
	puppet.setup("black_bear", "bear", "unaware", "")
	world.add_child(puppet)
	puppet.puppet = true
	puppet.apply_sync(host_bear.sync_data())
	assert_almost_eq(puppet.global_position.distance_to(host_bear.global_position), 0.0, 0.01,
		"the first update puts it where the host's is")
	assert_almost_eq(puppet.rotation.y, 1.1, 0.01)
	var data := host_bear.sync_data()
	data[0] = host_bear.global_position + Vector3(2.0, 0.0, 0.0)
	puppet.apply_sync(data)
	for i in 60:
		puppet._puppet_step(1.0 / 60.0)
	assert_almost_eq(puppet.global_position.distance_to(data[0]), 0.0, 0.05, "then it glides to each new spot")
	var before := puppet.state
	puppet.change_state(&"flee")
	assert_eq(puppet.state, before, "a puppet's state is the host's to change")


func test_a_crew_member_s_game_announces_what_the_host_found() -> void:
	TaskManager.start_day(Content.day(1))
	Notebook.add_clue("june_mine_warning")
	GameState.set_flag("coop_test_flag")
	TaskManager.progress["reach_cabin"] = 1
	var host_state := SaveSystem.snapshot()
	GameState.reset()
	Notebook.reset()
	TaskManager.progress["reach_cabin"] = 0
	var session := CoopSession.new()
	add_child_autofree(session)
	watch_signals(Notebook)
	watch_signals(GameState)
	watch_signals(TaskManager)
	session.apply_state(host_state)
	assert_has(Notebook.clues, "june_mine_warning")
	assert_signal_emitted_with_parameters(Notebook, "clue_added", ["june_mine_warning"])
	assert_signal_emitted_with_parameters(GameState, "flag_changed", ["coop_test_flag", true])
	assert_signal_emitted_with_parameters(TaskManager, "step_done", ["reach_cabin", 0])
	assert_false(Coop.applying_host, "back to normal afterwards")


func test_another_players_photo_is_kept_only_in_the_photos_folder() -> void:
	var session := CoopSession.new()
	add_child_autofree(session)
	var image := Image.create(16, 9, false, Image.FORMAT_RGB8)
	image.fill(Color.DARK_GREEN)
	var bytes := image.save_jpg_to_buffer(0.8)
	var file := "user://photos/test_coop_s2_00001_001.jpg"
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)
	watch_signals(session)
	session._keep_photo([file, bytes])
	assert_true(FileAccess.file_exists(file), "written at the same path as in their game")
	assert_signal_emitted_with_parameters(session, "photo_arrived", [file])
	assert_eq(FileAccess.get_file_as_bytes(file), bytes)
	for bad: String in ["user://save.json", "user://photos/../save.json", "user://photos/a/b.jpg",
			"res://icon.png", "user://photos/notes.txt", "user://photos/"]:
		assert_false(Coop.is_photo_path(bad), bad)
	session._keep_photo(["user://photos/../evil.jpg", bytes])
	assert_false(FileAccess.file_exists("user://evil.jpg"), "never outside user://photos")
	DirAccess.remove_absolute(file)
