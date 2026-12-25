extends GutTest
## Cal's quad (QuadKeeper, Quad, QuadDrive, QuadEngineSound): getting on and
## off, the top speed, the slope limit, what stops it (walls, deep water, the
## keep-out circles), lining up on a footbridge, where it is parked across
## saves and days, no quad before day 3, the day-3 delivery in the story
## data, the rule that Cal never rides into an animal encounter, and the
## headlights and their switch on the dashboard.

const SCRATCH_SAVE := "user://test_quad_save.json"
const STEP := 1.0 / 60.0
## Where the test floor is: around the quad's delivery spot, so the keeper's
## own delivery lands on it.
const YARD := Vector3(46.0, 0.0, 641.0)

## An animal of a story encounter, for the encounter rule.
class FakeAnimal:
	extends Node3D
	var done: bool = false

	func encounter_done() -> bool:
		return done


var world: Node3D
var player: Player
var keeper: QuadKeeper
var texts: Dictionary
var _save_path: String
var _terrain: Terrain3D
var _toasts: Array[String] = []


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	_terrain = Places.terrain
	Places.terrain = null
	ThreatDirector.reset()
	GameState.reset()
	Content.clear_cache()
	world = Node3D.new()
	add_child_autofree(world)
	_add_box(world, YARD + Vector3(0.0, -0.5, 0.0), Vector3(300.0, 1.0, 300.0))
	player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	world.add_child(player)
	player.global_position = YARD + Vector3(0.0, 0.0, 20.0)
	var system: Dictionary = Content.load_json("res://data/system_text.json")
	texts = system.get("quad", {})
	keeper = QuadKeeper.new()
	world.add_child(keeper)
	keeper.setup(world, player, null, texts)
	_toasts.clear()
	keeper.toast_requested.connect(func(text: String) -> void: _toasts.append(text))


func after_each() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"move_back")
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	ThreatDirector.reset()
	GameState.reset()
	Places.terrain = _terrain
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
	SaveSystem.path = _save_path
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Helpers ---------------------------------------------------------------------

func _add_box(parent: Node3D, center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	body.global_transform = Transform3D(basis, center)
	return body


## A quad of the keeper's, parked at `at` facing `yaw` (0 faces -Z).
func _quad_at(at: Vector3, yaw: float = 0.0, day: int = 3) -> Quad:
	keeper.start_day(day, {"x": at.x, "y": at.y, "z": at.z, "yaw": yaw})
	return keeper.quad


func _run(quad: Quad, seconds: float, throttle: float, steer: float = 0.0) -> void:
	quad.wake()
	var frames := int(seconds / STEP)
	for i in frames:
		quad.set_controls(throttle, steer)
		await wait_physics_frames(1)


func _start_quad(quad: Quad) -> void:
	quad.ridden = true
	quad.start_engine()
	await wait_physics_frames(4)


# --- The drive -------------------------------------------------------------------

func test_top_speed_on_a_flat_trail_is_about_seventeen() -> void:
	var drive := QuadDrive.new()
	for i in 60 * 15:
		drive.step(1.0, 0.0, 0.0, 1.0, STEP)
	assert_between(drive.speed, 16.5, 17.5, "flat out on a smooth flat trail")
	for i in 60 * 15:
		drive.step(-1.0, 0.0, 0.0, 1.0, STEP)
	assert_between(drive.speed, -QuadDrive.REVERSE_SPEED - 0.01, -3.0, "reverse is slow")


func test_it_is_slower_uphill_and_on_rough_ground() -> void:
	var flat := QuadDrive.top_speed(0.0, 1.0)
	assert_lt(QuadDrive.top_speed(15.0, 1.0), flat, "uphill")
	assert_lt(QuadDrive.top_speed(28.0, 1.0), QuadDrive.top_speed(15.0, 1.0), "steeper is slower")
	assert_lt(QuadDrive.top_speed(0.0, 0.72), flat, "forest floor")
	assert_lt(QuadDrive.top_speed(0.0, 0.5), QuadDrive.top_speed(0.0, 0.72), "creek bed")
	assert_almost_eq(QuadDrive.top_speed(-15.0, 1.0), flat, 0.01, "downhill is not held back")


func test_it_climbs_up_to_32_degrees_and_slides_back_beyond() -> void:
	var climb := QuadDrive.new()
	climb.speed = 2.0
	for i in 60 * 5:
		climb.step(1.0, 0.0, 30.0, 1.0, STEP)
	assert_gt(climb.speed, 1.0, "30 degrees: it still climbs")
	assert_false(climb.slipping)
	var stall := QuadDrive.new()
	stall.speed = 4.0
	for i in 60 * 3:
		stall.step(1.0, 0.0, 35.0, 1.0, STEP)
	assert_lt(stall.speed, 0.0, "35 degrees: full gas and it slides back")
	assert_true(stall.slipping)
	assert_gt(stall.revs, 0.8, "the engine screams with the wheels spinning")


func test_a_head_on_knock_stops_it_and_a_graze_slows_it() -> void:
	var drive := QuadDrive.new()
	drive.speed = 10.0
	var lost := drive.hit(1.0)
	assert_lt(absf(drive.speed), 1.5, "stopped, with a little bounce")
	assert_gt(lost, 9.0)
	drive.speed = 10.0
	drive.hit(0.15)
	assert_between(drive.speed, 8.0, 10.0, "a graze only slows it")


func test_steering_turns_it_the_right_way() -> void:
	var drive := QuadDrive.new()
	drive.speed = 5.0
	var rate := 0.0
	for i in 30:
		rate = drive.step(0.5, 1.0, 0.0, 1.0, STEP)
	assert_lt(rate, 0.0, "steering right turns clockwise from above")


# --- The body in the world -----------------------------------------------------------

func test_on_flat_ground_it_reaches_top_speed_and_no_more() -> void:
	var quad := _quad_at(YARD + Vector3(0.0, 0.0, 120.0), 0.0)
	await _start_quad(quad)
	var top := 0.0
	quad.wake()
	for i in 60 * 5:
		quad.set_controls(1.0, 0.0)
		await wait_physics_frames(1)
		top = maxf(top, absf(quad.speed()))
	assert_between(top, 15.5, 17.5, "flat out, about 17 m/s")
	assert_lt(quad.global_position.z, YARD.z + 120.0 - 35.0, "it went forward (-Z)")
	assert_almost_eq(quad.global_position.y, 0.0, 0.05, "on the ground")


func test_it_stalls_on_a_slope_steeper_than_32_degrees() -> void:
	var start := YARD + Vector3(-60.0, 0.0, 60.0)
	_ramp(start, 36.0)
	var quad := _quad_at(start + Vector3(0.0, 0.0, 3.0), 0.0)
	await _start_quad(quad)
	await _run(quad, 5.0, 1.0)
	assert_lt(quad.global_position.y, 1.2, "it gets no way up a 36 degree slope")


func test_it_climbs_a_25_degree_slope() -> void:
	var start := YARD + Vector3(60.0, 0.0, 60.0)
	_ramp(start, 25.0)
	var quad := _quad_at(start + Vector3(0.0, 0.0, 3.0), 0.0)
	await _start_quad(quad)
	await _run(quad, 2.0, 1.0)  # The ramp is 36 m long: longer and it drives off the top.
	assert_gt(quad.global_position.y, 4.0, "a 25 degree slope is climbable")
	assert_false(quad.drive.slipping)


## A long ramp rising toward -Z from `foot` at `degrees`.
func _ramp(foot: Vector3, degrees: float) -> void:
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(degrees))
	_add_box(world, foot + tilt * Vector3(0.0, -0.5, -20.0), Vector3(6.0, 1.0, 40.0), tilt)


func test_a_wall_stops_it_with_a_bump() -> void:
	var at := YARD + Vector3(-60.0, 0.0, -60.0)
	_add_box(world, at + Vector3(0.0, 1.0, -20.0), Vector3(8.0, 2.0, 0.5))
	var quad := _quad_at(at, 0.0)
	var bumps: Array[float] = []
	quad.bumped.connect(func(strength: float) -> void: bumps.append(strength))
	await _start_quad(quad)
	await _run(quad, 4.0, 1.0)
	assert_false(bumps.is_empty(), "it bumped the wall")
	assert_gt(quad.global_position.z, at.z - 20.0 + 0.25, "it stopped at the wall, not through it")


func test_it_stops_short_of_deep_water_and_fords_shallow_water() -> void:
	var deep := YARD + Vector3(100.0, 0.0, -100.0)
	_lake(deep + Vector3(0.0, 0.0, -25.0), 0.8)
	var quad := _quad_at(deep, 0.0)
	quad.water = QuadWater.from_world(get_tree(), null)
	var refusals: Array[StringName] = []
	quad.refused.connect(func(reason: StringName) -> void: refusals.append(reason))
	await _start_quad(quad)
	await _run(quad, 4.5, 1.0)
	assert_has(refusals, &"water", "too deep: it refuses")
	assert_gt(quad.global_position.z, deep.z - 25.0 + 10.0 - 0.2, "it never drove into the lake")
	assert_true(_toasts.has(str(texts["too_deep"])), "Cal is told why")


func test_shallow_water_is_forded() -> void:
	var ford := YARD + Vector3(-100.0, 0.0, -100.0)
	_lake(ford + Vector3(0.0, 0.0, -25.0), 0.4)
	var quad := _quad_at(ford, 0.0)
	quad.water = QuadWater.from_world(get_tree(), null)
	var refusals: Array[StringName] = []
	quad.refused.connect(func(reason: StringName) -> void: refusals.append(reason))
	await _start_quad(quad)
	await _run(quad, 5.0, 1.0)
	assert_eq(refusals.size(), 0)
	assert_lt(quad.global_position.z, ford.z - 25.0, "it drove into the shallow lake")


## A flat disc of water `depth` deep, 10 m across, like the basin's lakes.
func _lake(center: Vector3, depth: float) -> void:
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 10.0
	disc.bottom_radius = 10.0
	disc.height = 0.02
	water.mesh = disc
	water.add_to_group(&"water")
	world.add_child(water)
	water.global_position = center + Vector3(0.0, depth - 0.01, 0.0)


func test_it_will_not_go_into_a_keep_out_circle() -> void:
	var at := YARD + Vector3(100.0, 0.0, 100.0)
	var quad := _quad_at(at, 0.0)
	quad.keep_out = [Vector3(at.x, at.z - 20.0, 5.0)]
	var refusals: Array[StringName] = []
	quad.refused.connect(func(reason: StringName) -> void: refusals.append(reason))
	await _start_quad(quad)
	await _run(quad, 4.0, 1.0)
	assert_has(refusals, &"keep_out")
	assert_gt(quad.global_position.z, at.z - 20.0 + 5.0, "it stopped outside the circle")


func test_the_keeper_keeps_it_out_of_the_mine_mouth() -> void:
	keeper.start_day(3)
	var mine := Places.position("mine_entrance")
	assert_eq(keeper.quad.keep_out.size(), 1)
	assert_almost_eq(Vector2(keeper.quad.keep_out[0].x, keeper.quad.keep_out[0].y), Vector2(mine.x, mine.z), Vector2.ONE * 0.01)


func test_it_lines_up_on_a_footbridge_and_crosses_between_the_rails() -> void:
	var middle := YARD + Vector3(0.0, 0.0, -76.0)
	# Rails 1.5 m apart, from 5 m before the middle to 5 m past it.
	for side: float in [-0.8, 0.8]:
		_add_box(world, middle + Vector3(side, 0.5, 0.0), Vector3(0.1, 1.0, 10.0))
	# Off to the side and askew, 2.4 m short of the rails.
	var quad := _quad_at(middle + Vector3(0.6, 0.0, 7.4), 0.2)
	quad.lanes = [[Transform3D(Basis(Vector3.UP, PI * 0.5), middle), 5.0]]
	await _start_quad(quad)
	await _run(quad, 5.0, 0.6)
	assert_lt(quad.global_position.z, middle.z - 6.0, "it came out the far end")
	assert_lt(absf(quad.global_position.x - middle.x), 0.3, "on the middle line")


# --- Getting on and off ----------------------------------------------------------------

func test_cal_gets_on_rides_with_it_and_gets_off_beside_it() -> void:
	var quad := _quad_at(YARD, 0.0)
	var changes: Array[bool] = []
	keeper.riding_changed.connect(func(on: bool) -> void: changes.append(on))
	assert_eq(quad.interactable.current_prompt(), str(texts["ride"]))
	quad.interactable.use()
	assert_true(keeper.riding)
	assert_eq(player.seat, quad.seat)
	assert_true(quad.running, "the engine starts")
	assert_eq(quad.interactable.current_prompt(), str(texts["get_off"]))
	await wait_physics_frames(3)
	assert_true(player.get_node("Collision").disabled, "Cal's own body is out of the way")
	assert_lt(Vector2(player.global_position.x - quad.global_position.x, player.global_position.z - quad.global_position.z).length(), 0.5,
		"Cal is where the quad is")
	Input.action_press(&"move_forward")
	await wait_physics_frames(90)
	Input.action_release(&"move_forward")
	assert_gt(quad.speed(), 3.0, "W drives it")
	assert_lt(Vector2(player.global_position.x - quad.global_position.x, player.global_position.z - quad.global_position.z).length(), 0.5,
		"and Cal goes along with it")
	quad.interactable.use()
	for i in 240:
		if not keeper.riding:
			break
		await wait_physics_frames(1)
	await wait_physics_frames(2)
	assert_false(keeper.riding)
	assert_null(player.seat)
	assert_false(quad.running, "the engine is off")
	assert_lt(absf(quad.speed()), QuadKeeper.STOPPED + 0.01, "it stopped before Cal got off")
	assert_false(player.get_node("Collision").disabled)
	var local := quad.global_transform.affine_inverse() * player.global_position
	assert_true(absf(local.x) > 0.95 or absf(local.z) > 1.35, "Cal stands clear of the quad: %s" % local)
	assert_lt(local.length(), 3.0, "and beside it")
	assert_eq(changes, [true, false] as Array[bool])
	assert_eq(quad.interactable.current_prompt(), str(texts["ride"]))


func test_cal_steps_off_on_the_free_side() -> void:
	var quad := _quad_at(YARD, 0.0)
	# A rock on the quad's left.
	_add_box(world, YARD + Vector3(-1.3, 1.0, 0.0), Vector3(0.8, 2.0, 3.0))
	await wait_physics_frames(2)
	keeper.get_on()
	await wait_physics_frames(2)
	keeper.get_off()
	await wait_physics_frames(3)
	assert_false(keeper.riding)
	assert_gt(player.global_position.x, YARD.x + 0.9, "Cal got off on the right")


func test_while_riding_the_view_turns_with_the_quad_within_limits() -> void:
	var quad := _quad_at(YARD, 0.0)
	keeper.get_on()
	player._look(400.0, 0.0)
	assert_almost_eq(rad_to_deg(player._seat_look), Player.SEAT_LOOK_DEG, 0.01, "Cal can't look straight back")
	player._look(-400.0, -200.0)
	assert_almost_eq(rad_to_deg(player.head.rotation.x), -Player.SEAT_PITCH_DEG, 0.01)
	player._look(Player.SEAT_LOOK_DEG, 0.0)
	Input.action_press(&"move_forward", 0.6)
	Input.action_press(&"move_right")
	await wait_physics_frames(120)
	Input.action_release(&"move_forward")
	Input.action_release(&"move_right")
	assert_lt(quad.yaw, -0.3, "D turned it right")
	player._process(STEP)
	assert_almost_eq(player.view_yaw(), quad.yaw, 0.05, "looking ahead, the view follows the quad's turn")
	var eye: Vector3 = quad.seat.global_position + quad.seat.global_basis.y * Player.SEAT_EYE
	assert_lt(player.neck.global_position.distance_to(eye), 0.4, "eyes at seated height")


func test_e_while_riding_is_only_for_getting_off() -> void:
	var interactor := Interactor.new()
	interactor.player = player
	world.add_child(interactor)
	var quad := _quad_at(YARD, 0.0)
	keeper.riding_changed.connect(func(on: bool) -> void:
		interactor.only = quad.interactable if on else null)
	keeper.get_on()
	assert_eq(interactor._find(), quad.interactable)
	keeper.unseat()
	assert_null(interactor.only)


# --- Days and saves --------------------------------------------------------------------

func test_there_is_no_quad_before_day_3() -> void:
	for day in [1, 2]:
		keeper.start_day(day)
		assert_false(keeper.has_quad(), "day %d" % day)
		assert_eq(keeper.to_dict(), {})
	assert_eq(get_tree().get_nodes_in_group(&"quad").size(), 0)
	keeper.start_day(3)
	assert_true(keeper.has_quad(), "it arrives on day 3")
	var delivery := Places.position(QuadKeeper.DELIVERY_PLACE)
	assert_almost_eq(Vector2(keeper.quad.global_position.x, keeper.quad.global_position.z), Vector2(delivery.x, delivery.z),
		Vector2.ONE * 0.01, "parked at its delivery spot")
	var to := Places.position(QuadKeeper.DELIVERY_FACES) - delivery
	assert_almost_eq(keeper.quad.yaw, atan2(-to.x, -to.z), 0.001, "nose toward the helipad")
	keeper.start_day(2)
	await wait_process_frames(2)
	assert_false(keeper.has_quad(), "replaying day 2 takes it away again")


func test_where_it_was_left_carries_over_to_the_next_day() -> void:
	keeper.start_day(3)
	keeper.quad.place(YARD + Vector3(12.0, 0.0, -30.0), 1.2)
	await wait_physics_frames(3)
	keeper.start_day(4)
	assert_almost_eq(keeper.quad.global_position.x, YARD.x + 12.0, 0.05)
	assert_almost_eq(keeper.quad.global_position.z, YARD.z - 30.0, 0.05)
	assert_almost_eq(keeper.quad.yaw, 1.2, 0.001)


func test_each_morning_it_is_parked_where_cal_wakes() -> void:
	keeper.start_day(5)
	keeper.quad.place(YARD + Vector3(-300.0, 0.0, -400.0), 0.4)  # left far off, at the drill camp
	keeper.quad.set_lights_switch(true)
	await wait_physics_frames(3)
	keeper.start_day(6, keeper.to_dict(), QuadKeeper.DELIVERY_PLACE)
	var delivery := Places.position(QuadKeeper.DELIVERY_PLACE)
	assert_almost_eq(keeper.quad.global_position.x, delivery.x, 0.01, "brought home with Cal overnight")
	assert_almost_eq(keeper.quad.global_position.z, delivery.z, 0.01)
	assert_false(keeper.quad.lights_switch, "parked for the night: lights off")
	# A morning away from the cabin (day 9, at the helipad): beside Cal there.
	keeper.start_day(9, keeper.to_dict(), "helipad_quad", "helipad_wait")
	var spot := Places.position("helipad_quad")
	assert_almost_eq(Vector2(keeper.quad.global_position.x, keeper.quad.global_position.z), Vector2(spot.x, spot.z),
		Vector2.ONE * 0.01, "parked at the day's quad_place")
	var to := Places.position("helipad_wait") - spot
	assert_almost_eq(keeper.quad.yaw, atan2(-to.x, -to.z), 0.001, "nose toward where Cal wakes")
	# Every day with a quad parks it within a short walk of where Cal wakes.
	for day in range(QuadKeeper.FIRST_DAY, Content.LAST_DAY + 1):
		var data := Content.day(day)
		var park := Places.position(str(data.get("quad_place", QuadKeeper.DELIVERY_PLACE)))
		var wake := Places.position(str(data.get("start_place", "")))
		assert_lt(Vector2(park.x - wake.x, park.z - wake.z).length(), 60.0, "day %d" % day)


func test_where_it_is_survives_a_save_and_a_load() -> void:
	keeper.start_day(3)
	keeper.quad.place(YARD + Vector3(-25.0, 0.0, 40.0), -2.0)
	await wait_physics_frames(3)
	# The day-start save and the mid-day save both carry it.
	SaveSystem.save_game({"day": 3, "quad": keeper.to_dict(), "mid_day": {"quad": keeper.to_dict()}})
	var saved := SaveSystem.read_save()
	var extra: Dictionary = saved.get("extra", {})
	# A fresh game: a new keeper loads it.
	keeper.start_day(1)
	await wait_process_frames(2)
	var other := QuadKeeper.new()
	world.add_child(other)
	other.setup(world, player, null, texts)
	other.start_day(3, (extra.get("mid_day", {}) as Dictionary).get("quad", {}))
	assert_almost_eq(other.quad.global_position.x, YARD.x - 25.0, 0.05)
	assert_almost_eq(other.quad.global_position.z, YARD.z + 40.0, 0.05)
	assert_almost_eq(other.quad.yaw, -2.0, 0.001)
	other.start_day(5, extra.get("quad", {}))
	assert_almost_eq(other.quad.global_position.z, YARD.z + 40.0, 0.05, "the day-start save's copy too")


func test_a_broken_saved_spot_puts_it_back_at_its_delivery_spot() -> void:
	assert_false(QuadKeeper.is_usable({}))
	assert_false(QuadKeeper.is_usable({"x": 1.0, "y": 2.0, "z": 3.0}))
	assert_false(QuadKeeper.is_usable({"x": NAN, "y": 0.0, "z": 0.0, "yaw": 0.0}))
	assert_false(QuadKeeper.is_usable({"x": 5000.0, "y": 0.0, "z": 0.0, "yaw": 0.0}))
	assert_false(QuadKeeper.is_usable({"x": "a", "y": 0.0, "z": 0.0, "yaw": 0.0}))
	assert_true(QuadKeeper.is_usable({"x": 1, "y": 2.5, "z": -3.0, "yaw": 0.5}))
	keeper.start_day(3, {"x": NAN, "y": 0.0, "z": 0.0, "yaw": 0.0})
	var delivery := Places.position(QuadKeeper.DELIVERY_PLACE)
	assert_almost_eq(keeper.quad.global_position.x, delivery.x, 0.01)


func test_day_3_brings_the_quad_in_the_story_data() -> void:
	var day := Content.day(3)
	var event: Dictionary = {}
	for e: Dictionary in day.get("events", []):
		if e.get("id", "") == "quad_delivered":
			event = e
	assert_eq(event.get("trigger", {}), {"type": "dialogue_done", "id": "day03_morning"}, "after the morning call")
	assert_eq(event.get("effects", []), [{"dialogue": "day03_quad"}])
	var task: Dictionary = {}
	for t: Dictionary in day.get("tasks", []):
		if t.get("id", "") == "quad":
			task = t
	assert_eq((task.get("steps", []) as Array).size(), 1, "one small step")
	assert_eq(task["steps"][0]["trigger"], {"type": "interact", "target": "quad"})
	var lines := Content.dialogue("day03_quad")
	assert_false(lines.is_empty())
	var cast: Dictionary = (Content.load_json("res://data/voice_cast.json") as Dictionary).get("cast", {})
	var direction: Dictionary = (Content.load_json("res://data/voice_direction.json") as Dictionary).get("lines", {})
	for id: String in (lines["nodes"] as Dictionary):
		var node: Dictionary = lines["nodes"][id]
		assert_true(cast.has(str(node["speaker"])), "speaker %s is cast" % node["speaker"])
		assert_true((direction.get("day03_quad", {}) as Dictionary).has(id), "line %s has direction" % id)
	for n in [1, 2]:
		assert_false(JSON.stringify(Content.day(n)).contains("quad"), "day %d knows nothing of it" % n)


func test_the_morning_call_ending_brings_the_quad_call() -> void:
	var asked: Array[Dictionary] = []
	var on_effect := func(effect: Dictionary) -> void: asked.append(effect)
	GameState.effect_requested.connect(on_effect)
	TaskManager.start_day(Content.day(3))
	TaskManager.notify("dialogue_done", {"id": "day03_morning"})
	GameState.effect_requested.disconnect(on_effect)
	TaskManager.start_day({})
	assert_has(asked, {"dialogue": "day03_quad"})


# --- Animals -------------------------------------------------------------------------

func test_the_engine_is_heard_by_animals() -> void:
	var quad := _quad_at(YARD, 0.0)
	var heard: Array = []
	keeper.noise_made.connect(func(origin: Vector3, loudness: float, sound: StringName, radius: float) -> void:
		heard.append([origin, loudness, sound, radius]))
	keeper.get_on()
	await wait_physics_frames(int(Quad.NOISE_SECONDS / STEP) + 4)
	assert_false(heard.is_empty(), "the engine makes noise")
	var noise: Array = heard[0]
	assert_eq(noise[2], &"engine")
	assert_between(float(noise[1]), Quad.IDLE_LOUDNESS - 0.01, Quad.FULL_LOUDNESS + 0.01)
	assert_lt(float(noise[1]), 0.5, "quieter than what scares off a raid (0.5)")
	assert_eq(float(noise[3]), Quad.NOISE_RADIUS)


func test_cal_wont_ride_while_an_animal_is_stressed() -> void:
	var quad := _quad_at(YARD, 0.0)
	var bear := Node3D.new()
	world.add_child(bear)
	ThreatDirector.report_level(bear, 2)
	assert_false(keeper.get_on(), "refused")
	assert_null(player.seat)
	assert_has(_toasts, str(texts["refuse_threat"]))
	ThreatDirector.report_level(bear, 1)
	assert_true(keeper.get_on(), "an aware animal alone doesn't stop Cal")
	keeper.unseat()
	assert_false(quad.running)


func test_an_animal_getting_stressed_puts_cal_on_foot() -> void:
	var quad := _quad_at(YARD + Vector3(0.0, 0.0, 100.0), 0.0)
	keeper.get_on()
	Input.action_press(&"move_forward")
	for i in 120:
		await wait_physics_frames(1)
	assert_gt(quad.speed(), 5.0, "riding along")
	var bear := Node3D.new()
	world.add_child(bear)
	ThreatDirector.report_level(bear, 2)
	for i in 180:
		if not keeper.riding:
			break
		await wait_physics_frames(1)
	Input.action_release(&"move_forward")
	assert_false(keeper.riding, "Cal is off it")
	assert_false(quad.running, "engine off")
	assert_lt(absf(quad.speed()), 0.5, "it stopped first")
	assert_has(_toasts, str(texts["stop_threat"]))


func test_cal_goes_on_foot_near_a_story_encounter() -> void:
	var quad := _quad_at(YARD, 0.0)
	var animal := FakeAnimal.new()
	animal.add_to_group(&"animal")
	animal.set_meta(&"encounter", "bait_pile_bear")
	world.add_child(animal)
	animal.global_position = YARD + Vector3(0.0, 0.0, -(keeper.encounter_range + 15.0))
	assert_eq(keeper.threat_reason(), "", "far enough away")
	assert_true(keeper.get_on())
	Input.action_press(&"move_forward")
	for i in 60 * 6:
		if not keeper.riding:
			break
		await wait_physics_frames(1)
	Input.action_release(&"move_forward")
	assert_false(keeper.riding, "stopped near the encounter")
	var distance := quad.global_position.distance_to(animal.global_position)
	assert_between(distance, keeper.encounter_range - 15.0, keeper.encounter_range, "about at the encounter's range")
	assert_false(keeper.get_on(), "it won't be ridden on")
	animal.done = true
	assert_true(keeper.get_on(), "once the encounter is over it's clear")
	keeper.unseat()


# --- The engine sound ------------------------------------------------------------------

func test_the_engine_sound_idles_and_revs() -> void:
	var synth := QuadEngineSound.Synth.new()
	synth.rpm = QuadEngineSound.IDLE_RPM
	synth.target_rpm = QuadEngineSound.IDLE_RPM
	var idle := _loudness(synth, 8000)
	assert_gt(idle, 0.02, "it is heard idling")
	synth.target_rpm = QuadEngineSound.TOP_RPM
	synth.load = 1.0
	_loudness(synth, 8000)
	var revving := _loudness(synth, 8000)
	assert_gt(revving, idle, "louder revving")
	assert_gt(synth.rpm, QuadEngineSound.TOP_RPM * 0.9, "the revs follow")
	synth.target_rpm = 0.0
	synth.load = 0.0
	_loudness(synth, 32000)
	assert_lt(_loudness(synth, 4000), 0.01, "silent once it has died")


## RMS of `count` samples; also checks they stay in range.
func _loudness(synth: QuadEngineSound.Synth, count: int) -> float:
	var sum := 0.0
	var peak := 0.0
	for i in count:
		if i % 256 == 0:
			synth.prepare()
		var s := synth.next()
		sum += s * s
		peak = maxf(peak, absf(s))
	assert_lte(peak, 1.0, "no clipping")
	return sqrt(sum / count)


func test_the_quad_looks_like_a_quad() -> void:
	var model := PropsQuad.quad()
	add_child_autofree(model)
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var aabb := mesh.global_transform * mesh.get_aabb()
		box = aabb if first else box.merge(aabb)
		first = false
	assert_between(box.size.z, 1.9, 2.4, "about 2 m long")
	assert_between(box.size.x, 1.1, 1.35, "about 1.2 m wide")
	assert_between(box.size.y, 1.0, 1.4, "about 1.2 m high with the crate")
	for i in 4:
		assert_not_null(model.get_node_or_null("Wheel%d/Spin" % i), "wheel %d" % i)
	assert_not_null(model.get_node_or_null("Bars"))
	for beam: String in ["BeamL", "BeamR"]:
		var light := model.get_node_or_null(beam) as SpotLight3D
		assert_not_null(light, beam)
		assert_false(light.visible, "%s is dark until lit" % beam)
		assert_lt(light.global_position.z, -1.0, "%s on the nose" % beam)
		assert_lt((-light.global_basis.z).y, 0.0, "%s aimed down the trail" % beam)
	for part: String in ["LampL", "LampR", "TailLamps", "Bars/PodLamp", "Bars/Switch/Lever", "Bars/Indicator", "Bars/Dial"]:
		assert_not_null(model.get_node_or_null(part), part)


# --- Headlights --------------------------------------------------------------------

func _beams(quad: Quad) -> Array[Light3D]:
	return [quad.find_child("BeamL", true, false) as Light3D, quad.find_child("BeamR", true, false) as Light3D]


## Whether the headlights look lit: both beams on, the lenses and the green
## lamp glowing (true), or all of them dark (false); anything between fails.
func _assert_lit(quad: Quad, lit: bool, why: String) -> void:
	for beam in _beams(quad):
		assert_eq(beam.visible, lit, "%s: %s" % [why, beam.name])
	for part: String in ["LampL", "LampR", "TailLamps", "PodLamp", "Indicator"]:
		var glows := (quad.find_child(part, true, false) as GeometryInstance3D).material_override != null
		assert_eq(glows, lit, "%s: %s" % [why, part])


func test_the_switch_turns_the_headlights_on_and_off() -> void:
	var quad := _quad_at(YARD, 0.0)
	var lever := quad.find_child("Lever", true, false) as Node3D
	var flips: Array[bool] = []
	quad.lights_switched.connect(func(on: bool) -> void: flips.append(on))
	assert_false(quad.lights_switch, "a new quad's switch is off")
	assert_almost_eq(lever.rotation.x, PropsQuad.lever_angle(false), 0.001)
	quad.start_engine()
	_assert_lit(quad, false, "engine running, switch off")
	quad.flip_lights_switch()
	assert_true(quad.lights_switch)
	assert_true(quad.lights_on())
	_assert_lit(quad, true, "switched on")
	assert_almost_eq(lever.rotation.x, PropsQuad.lever_angle(false), 0.001, "the lever flips over, not jumps")
	await wait_seconds(Quad.SWITCH_SECONDS + 0.05)
	assert_almost_eq(lever.rotation.x, PropsQuad.lever_angle(true), 0.001, "and over in about a tenth of a second")
	assert_eq(quad.switch_interactable.current_prompt(), str(texts["lights_off"]))
	quad.flip_lights_switch()
	assert_false(quad.lights_on())
	_assert_lit(quad, false, "switched off")
	await wait_seconds(Quad.SWITCH_SECONDS + 0.05)
	assert_almost_eq(lever.rotation.x, PropsQuad.lever_angle(false), 0.001)
	assert_eq(quad.switch_interactable.current_prompt(), str(texts["lights_on"]))
	assert_eq(flips, [true, false] as Array[bool])
	assert_ne(PropsQuad.lever_angle(true), PropsQuad.lever_angle(false), "the lever sits differently on and off")


func test_the_headlights_are_dark_with_the_engine_off() -> void:
	var quad := _quad_at(YARD, 0.0)
	quad.set_lights_switch(true)
	assert_false(quad.running)
	assert_false(quad.lights_on())
	_assert_lit(quad, false, "switch on, engine off")
	quad.start_engine()
	_assert_lit(quad, true, "the engine starts")
	quad.stop_engine(true)
	_assert_lit(quad, false, "the engine dies")
	assert_true(quad.lights_switch, "the switch stays on")
	# Getting on starts the engine, and the lamps with it; getting off stops both.
	keeper.get_on()
	_assert_lit(quad, true, "Cal gets on")
	keeper.unseat()
	_assert_lit(quad, false, "Cal gets off")
	assert_true(quad.lights_switch)


func test_the_switch_survives_a_save_and_a_load() -> void:
	keeper.start_day(3)
	keeper.quad.set_lights_switch(true)
	assert_eq(keeper.to_dict().get("lights"), true)
	SaveSystem.save_game({"day": 3, "quad": keeper.to_dict(), "mid_day": {"quad": keeper.to_dict()}})
	var saved := SaveSystem.read_save()
	var extra: Dictionary = saved.get("extra", {})
	# A fresh game: a new keeper loads it.
	keeper.start_day(1)
	await wait_process_frames(2)
	var other := QuadKeeper.new()
	world.add_child(other)
	other.setup(world, player, null, texts)
	other.start_day(3, (extra.get("mid_day", {}) as Dictionary).get("quad", {}))
	assert_true(other.quad.lights_switch, "the mid-day save's switch")
	var lever := other.quad.find_child("Lever", true, false) as Node3D
	assert_almost_eq(lever.rotation.x, PropsQuad.lever_angle(true), 0.001, "the lever is already over")
	assert_eq(other.quad.switch_interactable.current_prompt(), str(texts["lights_off"]))
	_assert_lit(other.quad, false, "parked, so dark")
	other.start_day(4, extra.get("quad", {}))
	assert_true(other.quad.lights_switch, "the day-start save's switch")
	other.get_on()
	_assert_lit(other.quad, true, "they come on with the engine")
	other.unseat()
	# Off is kept too, and a save from before the switch loads it off.
	other.quad.set_lights_switch(false)
	assert_eq(other.to_dict().get("lights"), false)
	other.quad.set_lights_switch(true)
	var old_save := other.to_dict()
	old_save.erase("lights")
	other.start_day(5, old_save)
	assert_false(other.quad.lights_switch, "no switch in the save: off")


func test_l_flips_the_switch_only_while_riding() -> void:
	assert_true(InputMap.has_action(&"quad_lights"))
	var keys: Array[Key] = []
	for event in InputMap.action_get_events(&"quad_lights"):
		if event is InputEventKey:
			keys.append((event as InputEventKey).physical_keycode)
	assert_eq(keys, [KEY_L] as Array[Key], "L")
	for action in InputMap.get_actions():
		if action == &"quad_lights" or str(action).begins_with("ui_"):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				assert_ne((event as InputEventKey).physical_keycode, KEY_L, "L is free of %s" % action)
	var quad := _quad_at(YARD, 0.0)
	var press := InputEventAction.new()
	press.action = &"quad_lights"
	press.pressed = true
	keeper._unhandled_input(press)
	assert_false(quad.lights_switch, "not on foot")
	keeper.get_on()
	keeper._unhandled_input(press)
	assert_true(quad.lights_switch, "riding")
	_assert_lit(quad, true, "L while riding")
	keeper._unhandled_input(press)
	assert_false(quad.lights_switch, "and off again")


func test_on_foot_e_on_the_switch_flips_it_and_e_on_the_quad_still_gets_on() -> void:
	var interactor := Interactor.new()
	interactor.player = player
	world.add_child(interactor)
	var cam := Camera3D.new()
	world.add_child(cam)
	interactor.camera = cam
	var quad := _quad_at(YARD, 0.0)
	var switch_at := quad.switch_interactable.global_position
	# Standing beside the bars, looking right at the switch.
	cam.global_position = YARD + Vector3(0.9, 1.62, -0.3)
	cam.look_at(switch_at)
	assert_eq(interactor._find(), quad.switch_interactable, "looking at the switch")
	assert_eq(quad.switch_interactable.current_prompt(), str(texts["lights_on"]))
	quad.switch_interactable.use()
	assert_true(quad.lights_switch, "E flipped it")
	assert_false(keeper.riding, "and Cal stays on foot")
	# Looking at the seat from the same spot is for getting on.
	cam.look_at(YARD + Vector3(0.0, 0.85, 0.3))
	assert_eq(interactor._find(), quad.interactable, "looking at the seat")
	# Out of reach of the switch, even looking at it, E gets on.
	cam.global_position = YARD + Vector3(2.4, 1.62, 0.5)
	cam.look_at(switch_at)
	assert_eq(interactor._find(), quad.interactable, "the switch is out of reach")


func test_riding_in_the_dark_with_the_lights_off_brings_a_hint_once() -> void:
	var hour := TimeOfDay.hour
	TimeOfDay.set_hour(1.0)
	var quad := _quad_at(YARD, 0.0)
	keeper.get_on()
	await wait_physics_frames(3)
	keeper.unseat()
	keeper.get_on()
	await wait_physics_frames(3)
	assert_eq(_toasts.count(str(texts["lights_hint"])), 1, "once")
	keeper.unseat()
	TimeOfDay.set_hour(hour)
	assert_false(quad.lights_switch, "the hint doesn't switch them on")


func test_the_driver_reaches_the_light_switch_but_e_still_gets_off_elsewhere() -> void:
	var interactor := Interactor.new()
	interactor.player = player
	world.add_child(interactor)
	var quad := _quad_at(YARD, 0.0)
	keeper.get_on()
	interactor.only = quad.interactable
	interactor.also.append(quad.switch_interactable)
	interactor.camera = get_viewport().get_camera_3d()
	if interactor.camera == null:
		interactor.camera = Camera3D.new()
		world.add_child(interactor.camera)
	var cam := interactor.camera
	var switch_at := quad.switch_interactable.global_position
	cam.global_position = switch_at + quad.global_basis.z * 0.45 + Vector3.UP * 0.35
	cam.look_at(switch_at)
	assert_eq(interactor._find(), quad.switch_interactable, "looking down at the switch: E flips it")
	cam.look_at(cam.global_position - quad.global_basis.z * 5.0 + Vector3.UP * 0.5)
	assert_eq(interactor._find(), quad.interactable, "looking ahead: E gets off")
