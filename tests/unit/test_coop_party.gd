extends GutTest
## Co-op stage 3 (docs/coop-plan.md): the world sized for the party (one
## bunk and one quad for one or two players, two of each for three or four;
## bedrolls on June's and Rook's floors), a berth for everyone, beds asking
## the sleep hook first, two seats on each quad handed out by the host's
## game, a quad following the game of whoever drives it, and the food bag in
## the hands of whoever picked it up. Hosting uses a real (empty) session on
## TEST_PORT; the crew are entries in the roster.

const SCRATCH_SAVE := "user://test_coop_party_save.json"
const TEST_PORT := 24694
const STEP := 1.0 / 60.0
## The quad tests' floor: around the quad's delivery spot (see test_quad).
const YARD := Vector3(46.0, 0.0, 641.0)
const ANA := 300
const BEN := 400
const SLEEP_DAY := {"day": 99, "tasks": [],
	"end": {"text": "Sleep in the cabin", "trigger": {"type": "interact", "target": "cabin_bed"}}}

var world: Node3D
var _save_path: String
var _terrain: Terrain3D
var _saved_players: Dictionary
var _saved_port: int
var _toasts: Array[String] = []


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	_terrain = Places.terrain
	Places.terrain = null
	_saved_players = Coop.players.duplicate(true)
	_saved_port = Coop.port
	ThreatDirector.reset()
	GameState.reset()
	Content.clear_cache()
	world = Node3D.new()
	add_child_autofree(world)
	_toasts.clear()


func after_each() -> void:
	Coop.leave()
	Coop.players = _saved_players
	Coop.port = _saved_port
	Coop.acting_peer = 1
	TaskManager.start_day({})
	ThreatDirector.reset()
	GameState.reset()
	Places.terrain = _terrain
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
	SaveSystem.path = _save_path
	Content.clear_cache()


# --- Helpers ---------------------------------------------------------------------

## Hosts an empty session, with `crew` (peer ids) in the roster as slots 1 on.
func _host_with(crew: Array[int]) -> void:
	Coop.port = TEST_PORT
	assert_eq(Coop.host("Cal"), OK, "hosting on the test port")
	var names := ["Ana", "Ben", "Kim"]
	for i in crew.size():
		Coop.players[crew[i]] = {"name": names[i], "slot": i + 1}


func _builder() -> WorldBuilder:
	var builder := WorldBuilder.new()
	builder.name = "Structures"
	world.add_child(builder)
	builder.build()
	return builder


func _keeper() -> QuadKeeper:
	_add_box(world, YARD + Vector3(0.0, -0.5, 0.0), Vector3(300.0, 1.0, 300.0))
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	world.add_child(player)
	player.global_position = YARD + Vector3(0.0, 0.0, 20.0)
	var system: Dictionary = Content.load_json("res://data/system_text.json")
	var keeper := QuadKeeper.new()
	world.add_child(keeper)
	keeper.setup(world, player, null, system.get("quad", {}))
	keeper.toast_requested.connect(func(text: String) -> void: _toasts.append(text))
	return keeper


func _add_box(parent: Node3D, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	body.global_position = center
	return body


func _text(key: String) -> String:
	var system: Dictionary = Content.load_json("res://data/system_text.json")
	return str((system.get("quad", {}) as Dictionary).get(key, key))


func _bunk2(builder: WorldBuilder) -> Node3D:
	var anchor := builder.anchor_of("research_cabin", "Anchor_bunk2")
	return anchor.get_node_or_null(^"Bunk2") as Node3D if anchor else null


## The bodies a player standing at `feet` would overlap (a capsule a
## little slimmer than theirs, clear of the floor).
func _standing_room(feet: Vector3) -> Array[String]:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0.0, 1.0, 0.0))
	var out: Array[String] = []
	for hit in world.get_world_3d().direct_space_state.intersect_shape(query, 8):
		var body := hit["collider"] as Node
		out.append(str(body.get_path()) if body else "?")
	return out


## The bodies (other than `skip`) a box of `size` at `xf` would overlap.
func _overlaps(xf: Transform3D, size: Vector3, skip: Array[RID] = []) -> Array[String]:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = xf
	query.exclude = skip
	var out: Array[String] = []
	for hit in world.get_world_3d().direct_space_state.intersect_shape(query, 8):
		var body := hit["collider"] as Node
		out.append(str(body.get_path()) if body else "?")
	return out


# --- The world for the party ------------------------------------------------------------

func test_one_bunk_and_one_quad_for_two_two_of_each_for_three_or_four() -> void:
	var bunks: Array[int] = []
	var quads: Array[int] = []
	for n in range(1, 5):
		bunks.append(Game.bunks_for(n))
		quads.append(Game.quads_for(n))
	assert_eq(bunks, [1, 1, 2, 2] as Array[int])
	assert_eq(quads, [1, 1, 2, 2] as Array[int])


func test_a_second_bunk_comes_in_for_three_and_goes_for_two() -> void:
	var builder := _builder()
	assert_eq(builder.berths("cabin_bed").size(), 2, "one bunk: a bottom and a top")
	assert_null(_bunk2(builder), "no second bunk alone")
	builder.set_party(2)
	assert_null(_bunk2(builder), "nor for two")
	builder.set_party(3)
	var bunk := _bunk2(builder)
	assert_not_null(bunk, "a second bunk for three")
	if bunk == null:
		return
	assert_eq(builder.berths("cabin_bed").size(), 4)
	var sleep := bunk.get_node(^"Sleep") as Interactable
	assert_eq(sleep.target_id, "cabin_bed", "it counts as the cabin's bed")
	assert_eq(sleep.get_meta(&"berths"), [2, 3], "and offers its own two berths")
	builder.set_party(4)
	assert_eq(_bunk2(builder), bunk, "the same bunk for four")
	builder.set_party(2)
	assert_eq(builder.berths("cabin_bed").size(), 2)
	await wait_process_frames(2)
	assert_false(is_instance_valid(bunk), "taken away for two")


func test_june_and_rook_put_out_a_bedroll_for_each_guest() -> void:
	var builder := _builder()
	for target: String in ["june_cabin_bed", "rook_cabin_bed"]:
		assert_eq(builder.berths(target).size(), 1, "%s: their own bed alone" % target)
	for players in range(2, 5):
		builder.set_party(players)
		for target: String in ["june_cabin_bed", "rook_cabin_bed"]:
			assert_eq(builder.berths(target).size(), players, "%s: a berth each for %d" % [target, players])
	builder.set_party(2)
	assert_eq(builder.berths("rook_cabin_bed").size(), 2, "the spare bedrolls are taken in again")


func test_every_berth_is_its_own_with_room_to_stand_up() -> void:
	var builder := _builder()
	builder.set_party(4)
	await wait_physics_frames(3)
	var bunk := _bunk2(builder)
	var bunk_body := bunk.get_node(^"Furniture") as StaticBody3D if bunk else null
	if bunk_body:
		# The second bunk stands clear of the walls and the other furniture.
		var anchor := builder.anchor_of("research_cabin", "Anchor_bunk2")
		var inside := anchor.global_transform.translated_local(Vector3(0.0, 0.95, 0.0))
		assert_eq(_overlaps(inside, Vector3(0.9, 1.7, 1.98), [bunk_body.get_rid()]), [] as Array[String],
			"the second bunk is clear of everything else")
	for target: String in ["cabin_bed", "june_cabin_bed", "rook_cabin_bed"]:
		var list := builder.berths(target)
		assert_eq(list.size(), 4, target)
		for i in list.size():
			var xf: Transform3D = list[i]["xf"]
			var stand: Vector3 = list[i]["stand"]
			for j in range(i + 1, list.size()):
				var other: Transform3D = list[j]["xf"]
				assert_gt(xf.origin.distance_to(other.origin), 0.6, "%s: berths %d and %d apart" % [target, i, j])
			assert_almost_eq(xf.basis.y.y, 1.0, 0.01, "lying flat")
			var flat := Vector2(stand.x - xf.origin.x, stand.z - xf.origin.z).length()
			assert_between(flat, 0.5, 1.6, "%s %d: stands up beside it" % [target, i])
			assert_eq(_standing_room(stand), [] as Array[String], "%s %d: room to stand at %s" % [target, i, stand])
			if i >= list.size() - 3 and target != "cabin_bed":
				# A bedroll on the floor: nothing in the way of lying there.
				var pad := Transform3D(xf.basis, xf * Vector3(0.0, 0.12, 0.0))
				assert_eq(_overlaps(pad, Vector3(0.5, 0.16, 1.8)), [] as Array[String],
					"%s %d: the bedroll is clear of furniture" % [target, i])


func test_a_bed_asks_the_sleep_hook_first() -> void:
	var builder := _builder()
	TaskManager.start_day(SLEEP_DAY)
	builder.set_cabin_door(false, true)
	var asked: Array = []
	builder.set_sleep_hook(func(it: Interactable) -> bool:
		asked.append([it.target_id, it.get_meta(&"berths")])
		return true)
	builder.set_party(3)
	builder.fixtures["cabin_bed"].use()
	assert_false(TaskManager.day_over, "lying down: the story waits for the others")
	(_bunk2(builder).get_node(^"Sleep") as Interactable).use()
	var bedroll := builder.anchor_of("june_cabin", "Anchor_floor1").get_node(^"Bedroll/Sleep") as Interactable
	bedroll.use()
	assert_eq(asked, [["cabin_bed", [0, 1]], ["cabin_bed", [2, 3]], ["june_cabin_bed", [1]]])
	builder.set_sleep_hook(func(_it: Interactable) -> bool: return false)
	builder.fixtures["cabin_bed"].use()
	assert_true(TaskManager.day_over, "when the hook lets it by, the bed ends the day as before")


func test_the_second_bunk_also_wont_do_with_the_door_open() -> void:
	var builder := _builder()
	TaskManager.start_day(SLEEP_DAY)
	builder.set_party(3)
	builder.set_cabin_door(true, true)
	var reasons: Array[String] = []
	builder.fixture_refused.connect(func(text: String) -> void: reasons.append(text))
	(_bunk2(builder).get_node(^"Sleep") as Interactable).use()
	assert_false(TaskManager.day_over)
	assert_eq(reasons.size(), 1, "it says why")


# --- The food bag ---------------------------------------------------------------

func test_the_food_bag_is_in_the_hands_of_whoever_picked_it_up() -> void:
	_host_with([ANA])
	Coop.acting_peer = ANA
	GameState.give_item("food_bag")
	GameState.give_item("camera")
	Coop.acting_peer = 1
	assert_true(GameState.has_item("food_bag"), "the crew has it")
	assert_eq(GameState.holder_slot("food_bag"), 1, "Ana took it")
	assert_false(GameState.carries("food_bag"), "so it isn't in Cal's hands")
	assert_true(GameState.carries("camera"), "everyone has their own camera")
	var saved := GameState.to_dict()
	GameState.reset()
	GameState.from_dict(saved)
	assert_eq(GameState.holder_slot("food_bag"), 1, "who has it is kept")
	Coop.players.erase(ANA)
	assert_true(GameState.carries("food_bag"), "if Ana leaves, it's Cal's")


func test_solo_the_food_bag_is_cal_s() -> void:
	GameState.give_item("food_bag")
	assert_true(GameState.carries("food_bag"))
	assert_eq(GameState.holder_slot("food_bag"), 0)


# --- Quads ------------------------------------------------------------------------

func test_three_players_get_a_second_quad_beside_the_first() -> void:
	var keeper := _keeper()
	keeper.start_day(3)
	assert_eq(keeper.quads.size(), 1, "one quad to start with")
	keeper.set_count(2)
	assert_eq(keeper.quads.size(), 2, "a second for three players")
	var gap := keeper.quads[1].global_position - keeper.quads[0].global_position
	assert_almost_eq(Vector2(gap.x, gap.z).length(), QuadKeeper.DELIVERY_GAP, 0.05, "parked beside the first")
	assert_eq(keeper.quads[1].map_label, "Quad 2")
	assert_eq(keeper.quad, keeper.quads[0], "the first is still `quad`")
	keeper.quads[1].place(YARD + Vector3(10.0, 0.0, 0.0), 1.0)
	keeper.quads[1].set_lights_switch(true)
	var saved := keeper.to_dict()
	assert_eq((saved.get("others", []) as Array).size(), 1, "the save has both")
	var other := _keeper()
	other.set_count(2)
	other.start_day(4, saved)
	assert_eq(other.quads.size(), 2)
	assert_almost_eq(other.quads[1].global_position.x, YARD.x + 10.0, 0.01, "the second is where it was left")
	assert_true(other.quads[1].lights_switch)
	keeper.set_count(1)
	assert_eq(keeper.quads.size(), 1, "back to one for two players")
	assert_false(keeper.to_dict().has("others"))


func test_alone_or_in_twos_there_is_one_quad_and_cal_drives() -> void:
	var keeper := _keeper()
	keeper.set_count(1)
	keeper.start_day(3)
	assert_eq(keeper.quads.size(), 1)
	assert_true(keeper.get_on())
	assert_eq(keeper.seat, QuadKeeper.DRIVER)
	assert_eq(keeper.player.seat, keeper.quad.seat)


func test_the_host_hands_out_seats_drivers_first() -> void:
	_host_with([ANA, BEN])
	var keeper := _keeper()
	keeper.start_day(3)
	var q := keeper.quad
	assert_true(keeper.claim(ANA, 0, QuadKeeper.DRIVER))
	assert_false(keeper.claim(BEN, 0, QuadKeeper.DRIVER), "someone got there first")
	assert_eq(keeper._free_seat(0), QuadKeeper.PASSENGER, "the next one rides behind")
	assert_true(keeper.claim(BEN, 0, QuadKeeper.PASSENGER))
	assert_eq(keeper._free_seat(0), -1, "both seats taken")
	assert_eq(keeper.rider_seat(ANA), q.seat)
	assert_eq(keeper.rider_seat(BEN), q.back_seat)
	assert_true(q.remote, "Ana's game drives it, so this one follows")
	assert_false(keeper.get_on_quad(q), "Cal can't get on a full quad")
	assert_eq(_toasts, [_text("full")])
	assert_true(keeper.claim(ANA, 0, -1), "Ana gets off")
	assert_false(q.remote, "nobody drives it now")
	assert_eq(keeper.seats_table(), {0: [0, BEN]})
	Coop.players.erase(BEN)
	keeper.drop_missing_riders()
	assert_eq(keeper.seats_table(), {}, "Ben left: his seat is free")


func test_cal_rides_behind_and_hops_off_only_when_slow() -> void:
	_host_with([ANA])
	var keeper := _keeper()
	keeper.start_day(3)
	var q := keeper.quad
	keeper.claim(ANA, 0, QuadKeeper.DRIVER)
	assert_eq(q.interactable.current_prompt(), _text("ride_behind") % "Ana")
	q.interactable.use()
	assert_true(keeper.riding)
	assert_eq(keeper.seat, QuadKeeper.PASSENGER)
	assert_eq(keeper.player.seat, q.back_seat, "on the crate behind")
	assert_eq(keeper.seats_table(), {0: [ANA, Coop.my_id()]})
	assert_false(q.running, "Cal doesn't start someone else's engine")
	# Ana drives off.
	var goal := q.global_transform.translated(Vector3(0.0, 0.0, -4.0))
	keeper.apply_sync([0, goal, 6.0, 0.0, 0.6, 1.0, true, false])
	await wait_physics_frames(20)
	assert_true(q.running, "her engine runs here too")
	assert_lt(q.global_position.distance_to(goal.origin), 2.6, "it follows her game")
	var seat_ground := q.back_seat.global_position - q.back_seat.global_basis.y * (keeper.player.eye_height - Player.SEAT_EYE)
	assert_lt(keeper.player.global_position.distance_to(seat_ground), 0.3, "and Cal rides along")
	keeper.get_off()
	assert_true(keeper.riding, "not while it's moving")
	assert_eq(_toasts.back(), _text("moving"), "and says so (after the one-time seat hint)")
	keeper.apply_sync([0, q.global_transform, 0.0, 0.0, 0.0, 0.0, true, false])
	keeper.get_off()
	assert_false(keeper.riding, "stopped: Cal hops off")
	assert_null(keeper.player.seat)
	assert_eq(keeper.seats_table(), {0: [ANA, 0]}, "Ana still drives")


func test_a_quad_driven_on_another_game_follows_it() -> void:
	var keeper := _keeper()
	keeper.start_day(3)
	var q := keeper.quad
	var start := q.global_position
	var goal := Transform3D(Basis(Vector3.UP, 0.5), YARD + Vector3(4.0, 0.0, -6.0))
	q.follow(goal, 6.0, 0.3, 0.6, 1.0, true, true)
	assert_false(q.running, "only a remote quad follows")
	q.set_remote(true)
	q.follow(goal, 6.0, 0.3, 0.6, 1.0, true, true)
	assert_true(q.running)
	assert_true(q.lights_on(), "with its headlights as the driver has them")
	await wait_physics_frames(40)
	var ahead := goal.origin - goal.basis.z * 6.0 * Quad.FOLLOW_AHEAD
	assert_lt(q.global_position.distance_to(ahead), 0.3, "where the driver's game has it, carried on a moment")
	assert_almost_eq(q.yaw, 0.5, 0.02, "facing their way")
	assert_gt(q.global_position.distance_to(start), 5.0)
	q.set_remote(false)
	assert_false(q.running, "left: the engine stops")
	await wait_physics_frames(10)
	assert_lt(q.global_position.distance_to(ahead), 0.3, "and it stays where they left it")


func test_a_parked_quad_s_switch_and_spot_come_from_the_others() -> void:
	var keeper := _keeper()
	keeper.start_day(3)
	var q := keeper.quad
	keeper.apply_lights([0, true])
	assert_true(q.lights_switch, "flipped on another game")
	var spot := Transform3D(Basis(Vector3.UP, -1.0), YARD + Vector3(-5.0, 0.0, 3.0))
	keeper.apply_park([0, spot, false])
	assert_almost_eq(q.global_position.x, spot.origin.x, 0.01, "parked where they left it")
	assert_almost_eq(q.yaw, -1.0, 0.01)
	assert_false(q.lights_switch)
