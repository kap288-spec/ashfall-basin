extends GutTest
## Animals: every kind builds, and the fair-scare rules hold. Each test builds
## a flat floor, a stand-in for Cal in the "player" group, and ticks the
## animals by hand at 60 Hz while moving Cal.

const DT := 1.0 / 60.0


## Stands in for the player: a position, a facing and a sprint flag.
class FakeCal:
	extends Node3D
	var look: Vector3 = Vector3.FORWARD
	var is_sprinting: bool = false

	func facing() -> Vector3:
		return look

	func face_toward(point: Vector3) -> void:
		var d := point - global_position
		d.y = 0.0
		if d.length() > 0.01:
			look = d.normalized()


var world: Node3D
var cal: FakeCal


func before_each() -> void:
	ThreatDirector.reset()
	world = Node3D.new()
	add_child_autofree(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600.0, 1.0, 600.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	cal = FakeCal.new()
	cal.add_to_group(&"player")
	world.add_child(cal)
	cal.global_position = Vector3(0.0, 0.0, 200.0)


func after_each() -> void:
	ThreatDirector.reset()


# --- Helpers ---------------------------------------------------------------------

func _spawn(kind: String, id: String, start_state: String, encounter: String, at: Vector3) -> Node3D:
	var node := Animals.create(kind)
	node.call(&"setup", kind, id, start_state, encounter)
	world.add_child(node)
	node.global_position = at
	return node


## Runs the animals (and their members) for `seconds`; `move` is called
## every tick with the step to move Cal.
func _run(nodes: Array, seconds: float, move: Callable = Callable(), until: Callable = Callable()) -> void:
	for i in int(seconds / DT):
		if move.is_valid():
			move.call(DT)
		for node: Node in nodes:
			_tick(node)
		if until.is_valid() and bool(until.call()):
			return


## Lets the physics server take in the new bodies before ticking by hand.
func _settle() -> void:
	await wait_physics_frames(3)


func _tick(node: Node) -> void:
	if node is Animal:
		(node as Animal)._physics_process(DT)
	elif node is AnimalGroup:
		(node as AnimalGroup)._process(DT)
		for member: Node3D in (node as AnimalGroup).members:
			_tick(member)
	elif node.has_method(&"_process"):
		node.call(&"_process", DT)


func _walk_toward(target: Node3D, speed: float) -> Callable:
	return func(dt: float) -> void:
		var d := target.global_position - cal.global_position
		d.y = 0.0
		cal.face_toward(target.global_position)
		if d.length() > 0.5:
			cal.global_position += d.normalized() * speed * dt


func _flat_distance(a: Node3D, b: Node3D) -> float:
	var d := a.global_position - b.global_position
	return Vector2(d.x, d.z).length()


# --- Tests -------------------------------------------------------------------------

func test_every_kind_creates() -> void:
	for kind: String in Animals.kinds():
		var node := _spawn(kind, "test_" + kind, "unaware", "", Vector3(randf_range(-50.0, 50.0), 0.0, 0.0))
		assert_not_null(node, kind)
		for method: String in ["setup", "hear_noise", "hit_by_spray", "photo_subjects", "calm_down"]:
			assert_true(node.has_method(method), "%s has %s" % [kind, method])
		for sig: String in ["state_changed", "encounter_ended", "player_caught"]:
			assert_true(node.has_signal(sig), "%s has signal %s" % [kind, sig])
		assert_eq(str(node.get(&"kind")), kind, "kind is set")
		assert_true((node.call(&"photo_subjects") as PackedStringArray).size() > 0, kind + " has photo subjects")
		await _settle()
		_run([node], 0.5)
		assert_ne(str(node.get(&"state")), "", kind + " has a state")
	assert_null(Animals.create("dragon"))


func test_singles_are_animals_in_the_right_groups() -> void:
	for kind: String in ["grizzly", "black_bear", "cougar", "wolverine", "moose", "wolf", "rattlesnake", "mule_deer"]:
		var animal := _spawn(kind, kind, "unaware", "", Vector3.ZERO) as Animal
		assert_not_null(animal, kind + " is an Animal")
		assert_true(animal.is_in_group(&"animal"), kind + " is in group animal")
		var predator := kind in ["grizzly", "black_bear", "cougar", "wolverine"]
		assert_eq(animal.is_in_group(&"predator"), predator, kind + " predator group")
		assert_not_null(animal.body, kind + " has a body")
		animal.queue_free()


func test_groups_have_the_right_members() -> void:
	var pack := _spawn("wolf_pack", "pack", "unaware", "", Vector3.ZERO) as AnimalGroup
	assert_between(pack.members.size(), 5, 6, "wolves in the pack")
	var herd := _spawn("elk", "herd", "unaware", "", Vector3(100.0, 0.0, 0.0)) as AnimalGroup
	assert_between(herd.members.size(), 7, 11, "elk in the herd")
	var bulls := herd.members.filter(func(m: Node3D) -> bool: return (m as Elk).bull)
	assert_eq(bulls.size(), 1, "one bull")
	var goats := _spawn("mountain_goat", "goats", "unaware", "", Vector3(-100.0, 0.0, 0.0)) as AnimalGroup
	assert_between(goats.members.size(), 3, 4, "goats")
	var ravens := _spawn("raven_flock", "ravens", "unaware", "", Vector3(0.0, 0.0, -100.0)) as AnimalGroup
	assert_between(ravens.members.size(), 5, 8, "ravens")
	var bats := _spawn("bats", "bats", "swarming", "", Vector3(0.0, 2.0, -150.0)) as BatSwarm
	assert_between(bats.count, 60, 150, "bats")


func test_grizzly_gives_two_signs_before_it_charges() -> void:
	var bear := _spawn("grizzly", "m31", "feeding", "bait_pile_bear", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 90.0)
	var signs_at_charge: Array[int] = []
	bear.state_changed.connect(func(s: StringName) -> void:
		if s in [&"bluff_charge", &"attack", &"chase"]:
			signs_at_charge.append(ThreatDirector.signs_given(bear)))
	var caught: Array[bool] = []
	bear.player_caught.connect(func(_a: Animal) -> void: caught.append(ThreatDirector.signs_given(bear) >= 2))
	_run([bear], 120.0, _walk_toward(bear, 1.3), func() -> bool: return not signs_at_charge.is_empty())
	assert_false(signs_at_charge.is_empty(), "walking up to M-31 makes it charge")
	for n: int in signs_at_charge:
		assert_gte(n, 2, "at least two signs before the charge")
	for ok: bool in caught:
		assert_true(ok, "never caught before two signs")


func test_grizzly_sprinted_at_still_warns_first() -> void:
	var bear := _spawn("grizzly", "m31", "unaware", "", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 30.0)
	cal.is_sprinting = true
	var first_close: Array[int] = []
	bear.state_changed.connect(func(s: StringName) -> void:
		if s in [&"bluff_charge", &"attack", &"chase"] and first_close.is_empty():
			first_close.append(ThreatDirector.signs_given(bear)))
	await _settle()
	_run([bear], 15.0, _walk_toward(bear, 6.0))
	for n: int in first_close:
		assert_gte(n, 2, "two signs before closing in")
	assert_gte(ThreatDirector.signs_given(bear), 2)


func test_grizzly_backing_away_ends_the_encounter_well() -> void:
	var bear := _spawn("grizzly", "m31", "feeding", "bait_pile_bear", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 35.0)
	watch_signals(bear)
	await _settle()
	_run([bear], 3.0)
	assert_eq(bear.state, &"aware", "it stands and looks at Cal")
	var back := func(dt: float) -> void:
		cal.face_toward(bear.global_position)
		cal.global_position += Vector3(0.0, 0.0, 1.0) * dt
	_run([bear], 40.0, back)
	assert_signal_emitted_with_parameters(bear, "encounter_ended", ["bait_pile_bear", true])
	assert_signal_not_emitted(bear, "player_caught")


func test_spray_makes_the_grizzly_retreat() -> void:
	var bear := _spawn("grizzly", "m31", "unaware", "final_bear", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 6.0)
	cal.face_toward(bear.global_position)
	watch_signals(bear)
	await _settle()
	_run([bear], 2.0)
	assert_eq(bear.state, &"stressed")
	bear.hit_by_spray(cal.global_position + Vector3.UP * 1.5)
	assert_eq(bear.state, &"flee")
	var before := _flat_distance(bear, cal)
	_run([bear], 4.0)
	assert_gt(_flat_distance(bear, cal), before + 10.0, "it runs away from Cal")
	assert_signal_emitted_with_parameters(bear, "encounter_ended", ["final_bear", true])
	assert_signal_not_emitted(bear, "player_caught")


func test_cougar_retreats_when_faced_and_shouted_at() -> void:
	var cougar := _spawn("cougar", "cougar", "stalking", "cougar_stalk", Vector3(0.0, 0.0, 30.0)) as Cougar
	cal.global_position = Vector3.ZERO
	cal.look = Vector3.FORWARD  # Back to the cougar, which is behind him (+z).
	watch_signals(cougar)
	cougar.start_stalking()
	await _settle()
	_run([cougar], 6.0)
	assert_eq(cougar.state, &"stalking")
	assert_lt(_flat_distance(cougar, cal), 30.0, "it closes in behind Cal")
	cal.face_toward(cougar.global_position)
	cougar.hear_noise(cal.global_position, 0.6, &"shout")
	assert_eq(cougar.state, &"retreat")
	var before := _flat_distance(cougar, cal)
	_run([cougar], 8.0)
	assert_gt(_flat_distance(cougar, cal), before + 5.0, "it backs off")
	assert_signal_emitted_with_parameters(cougar, "encounter_ended", ["cougar_stalk", true])
	assert_signal_not_emitted(cougar, "player_caught")


func test_cougar_only_pounces_after_two_signs() -> void:
	var cougar := _spawn("cougar", "cougar", "stalking", "", Vector3(0.0, 0.0, 20.0)) as Cougar
	cal.global_position = Vector3.ZERO
	cal.look = Vector3.FORWARD
	var signs_at_pounce: Array[int] = []
	cougar.state_changed.connect(func(s: StringName) -> void:
		if s == &"pounce":
			signs_at_pounce.append(ThreatDirector.signs_given(cougar)))
	cougar.start_stalking()
	await _settle()
	# Cal walks slowly away and never turns round.
	_run([cougar], 60.0, func(dt: float) -> void: cal.global_position += Vector3.FORWARD * 0.5 * dt,
		func() -> bool: return not signs_at_pounce.is_empty())
	assert_false(signs_at_pounce.is_empty(), "a cougar behind an unaware Cal pounces")
	for n: int in signs_at_pounce:
		assert_gte(n, 2)


func test_wolf_pack_answers_a_howl() -> void:
	var pack := _spawn("wolf_pack", "den_pack", "resting", "", Vector3.ZERO) as WolfPack
	cal.global_position = Vector3(0.0, 0.0, 800.0)
	watch_signals(pack)
	await _settle()
	_run([pack], 1.0)
	# Cal's howl reaches each wolf (as Hands.make_noise does).
	for wolf: Node3D in pack.members:
		wolf.call(&"hear_noise", cal.global_position, 0.7, &"howl")
	assert_signal_emit_count(pack, "howled", 1, "one chorus, not one per wolf")
	assert_signal_emitted_with_parameters(pack, "howled", [true])
	_run([pack], 6.0)
	var howling := pack.members.filter(func(w: Node3D) -> bool: return (w as Wolf).state == &"howl")
	assert_gte(howling.size(), 4, "the wolves sit and howl")
	var posing := pack.members.filter(func(w: Node3D) -> bool: return (w as Wolf).body.pose == &"howl")
	assert_gt(posing.size(), 0, "heads up, howling")


func test_wolf_pack_call_event_howls_without_doubling_the_sound() -> void:
	var pack := _spawn("wolf_pack", "den_pack", "resting", "", Vector3.ZERO) as WolfPack
	watch_signals(pack)
	await _settle()
	_run([pack], 0.5)
	for wolf: Node3D in pack.members:
		wolf.call(&"hear_noise", cal.global_position, 0.0, &"pack_call")
	assert_signal_emitted_with_parameters(pack, "howled", [false])
	for wolf: Node3D in pack.members:
		assert_false((wolf as Wolf).voiced)


func test_wolves_keep_their_distance() -> void:
	var pack := _spawn("wolf_pack", "den_pack", "roaming", "", Vector3.ZERO) as WolfPack
	await _settle()
	_run([pack], 1.0)
	cal.global_position = Vector3(0.0, 0.0, 40.0)
	_run([pack], 20.0)
	for wolf: Node3D in pack.members:
		assert_gt(_flat_distance(wolf, cal), 60.0, "wolves stay 60 m away")
		assert_eq((wolf as Wolf).threat_level(), 0)


func test_black_bear_raid_ends_when_cal_makes_noise() -> void:
	var bear := _spawn("black_bear", "raider", "unaware", "cabin_raid", Vector3(0.0, 0.0, -6.0)) as BlackBear
	cal.global_position = Vector3(0.0, 3.0, 4.0)
	watch_signals(bear)
	await _settle()
	_run([bear], 0.2)
	bear.start_raid(Vector3(0.0, 1.0, -1.0))
	_run([bear], 12.0)
	assert_eq(bear.state, &"raiding")
	assert_gte(ThreatDirector.signs_given(bear), 2, "scratching and huffing at the door")
	bear.hear_noise(cal.global_position, 1.0, &"air_horn")
	assert_eq(bear.state, &"flee")
	_run([bear], 5.0)
	assert_signal_emitted_with_parameters(bear, "encounter_ended", ["cabin_raid", true])


func test_rattlesnake_rattles_before_it_strikes() -> void:
	var snake := _spawn("rattlesnake", "snake", "unaware", "", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 10.0)
	var at_strike: Array[int] = []
	snake.state_changed.connect(func(s: StringName) -> void:
		if s == &"strike":
			at_strike.append(ThreatDirector.signs_given(snake)))
	await _settle()
	_run([snake], 0.2)
	_run([snake], 20.0, _walk_toward(snake, 0.8), func() -> bool: return not at_strike.is_empty())
	assert_false(at_strike.is_empty(), "stepping on it gets Cal bitten")
	assert_gte(at_strike[0] if not at_strike.is_empty() else 0, 2, "alert and rattle first")
	assert_true("rattle" in snake.signs_log)


func test_rattlesnake_leaves_cal_alone_when_he_steps_back() -> void:
	var snake := _spawn("rattlesnake", "snake", "unaware", "", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 3.0)
	watch_signals(snake)
	await _settle()
	_run([snake], 1.0)
	assert_eq(snake.state, &"rattling")
	_run([snake], 8.0, func(dt: float) -> void: cal.global_position += Vector3.BACK * 1.2 * dt)
	assert_signal_not_emitted(snake, "player_caught")
	assert_eq(snake.state, &"coiled")


func test_moose_warns_and_backing_off_ends_it() -> void:
	var moose := _spawn("moose", "moose", "unaware", "", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 20.0)
	watch_signals(moose)
	await _settle()
	_run([moose], 3.0)
	assert_eq(moose.state, &"stressed")
	assert_true("ears_back" in moose.signs_log and "hackles" in moose.signs_log)
	_run([moose], 20.0, func(dt: float) -> void:
		cal.face_toward(moose.global_position)
		cal.global_position += Vector3.BACK * 1.0 * dt)
	assert_signal_not_emitted(moose, "player_caught")
	assert_signal_emitted_with_parameters(moose, "encounter_ended", ["", true])
	assert_true(moose.state in [&"aware", &"unaware"], "she only watches him now")


func test_wolverine_warns_bursts_past_and_only_catches_a_pursuer() -> void:
	var wolverine := _spawn("wolverine", "wolverine", "unaware", "mine_wolverine", Vector3.ZERO) as Wolverine
	cal.global_position = Vector3(0.0, 0.0, 4.0)
	cal.face_toward(wolverine.global_position)
	watch_signals(wolverine)
	await _settle()
	_run([wolverine], 0.2)
	wolverine.provoke()
	var at_burst: Array[int] = []
	wolverine.state_changed.connect(func(s: StringName) -> void:
		if s == &"burst":
			at_burst.append(ThreatDirector.signs_given(wolverine)))
	_run([wolverine], 4.0)
	assert_false(at_burst.is_empty(), "it bursts out")
	assert_gte(at_burst[0] if not at_burst.is_empty() else 0, 2, "hiss and growl first")
	assert_signal_not_emitted(wolverine, "player_caught")
	# Cal stands still: it gives up and backs into the dark.
	_run([wolverine], 15.0)
	assert_signal_not_emitted(wolverine, "player_caught")
	assert_signal_emitted_with_parameters(wolverine, "encounter_ended", ["mine_wolverine", true])


func test_wolverine_catches_cal_if_he_walks_at_it() -> void:
	var wolverine := _spawn("wolverine", "wolverine", "unaware", "mine_wolverine", Vector3.ZERO) as Wolverine
	cal.global_position = Vector3(0.0, 0.0, 5.0)
	watch_signals(wolverine)
	await _settle()
	_run([wolverine], 0.2)
	wolverine.provoke()
	_run([wolverine], 3.5)
	_run([wolverine], 10.0, _walk_toward(wolverine, 1.4))
	assert_signal_emitted(wolverine, "player_caught")


func test_elk_run_from_a_sprinting_cal() -> void:
	var herd := _spawn("elk", "elk", "unaware", "", Vector3.ZERO) as Herd
	await _settle()
	_run([herd], 1.0)
	var cow: Elk = null
	for m: Node3D in herd.members:
		if not (m as Elk).bull:
			cow = m
			break
	cal.global_position = cow.global_position + Vector3(0.0, 0.0, 75.0)
	cal.is_sprinting = true
	_run([herd], 1.0, _walk_toward(cow, 6.0))
	assert_eq(cow.state, &"flee")
	var fleeing := herd.members.filter(func(m: Node3D) -> bool: return (m as Elk).state in [&"flee", &"rut_warn"])
	assert_gte(fleeing.size(), herd.members.size() - 1, "the whole herd runs")


func test_calm_down_resets_an_animal() -> void:
	var bear := _spawn("grizzly", "m31", "feeding", "x", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 8.0)
	await _settle()
	_run([bear], 3.0)
	assert_ne(bear.state, &"feeding")
	bear.calm_down()
	assert_eq(bear.state, &"feeding")
	assert_eq(bear.episode_signs, 0)
	assert_eq(bear.threat_level(), 0)


func test_a_story_tween_moves_the_bear_without_breaking_it() -> void:
	var bear := _spawn("grizzly", "m31", "feeding", "final_bear", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 300.0)
	await _settle()
	_run([bear], 0.5)
	# Something else (a tween) pulls it along +x at 8 m/s.
	_run([bear], 3.0, func(dt: float) -> void: bear.global_position += Vector3.RIGHT * 8.0 * dt)
	assert_eq(bear.state, &"feeding", "its own state machine waits")
	assert_almost_eq(wrapf(bear.rotation.y, -PI, PI), -PI / 2.0, 0.2, "it faces where it is pulled")
	assert_eq(bear.body.pose, &"charge")


func test_a_wall_keeps_cal_safe() -> void:
	var bear := _spawn("grizzly", "m31", "unaware", "", Vector3.ZERO) as Animal
	cal.global_position = Vector3(0.0, 0.0, 2.2)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 4.0, 0.2)  # Too long to walk round in time.
	shape.shape = box
	wall.add_child(shape)
	world.add_child(wall)
	wall.global_position = Vector3(0.0, 2.0, 1.3)
	watch_signals(bear)
	await _settle()
	bear.give_sign("huff")
	bear.give_sign("jaw_pop")
	_run([bear], 1.0)
	bear.change_state(&"attack")
	_run([bear], 6.0)
	assert_signal_not_emitted(bear, "player_caught")


func test_a_sprayed_grizzly_stays_away_for_the_day() -> void:
	var bear := _spawn("grizzly", "m31", "feeding", "bait_pile_bear", Vector3.ZERO) as Bear
	cal.global_position = Vector3(0.0, 0.0, 6.0)
	cal.face_toward(bear.global_position)
	watch_signals(bear)
	await _settle()
	_run([bear], 2.0)
	bear.hit_by_spray(cal.global_position + Vector3.UP * 1.5)
	assert_signal_emitted(bear, "sprayed")
	_run([bear], 20.0)
	assert_eq(bear.state, &"gone")
	cal.global_position = Vector3(0.0, 0.0, 300.0)
	_run([bear], 90.0)
	assert_eq(bear.state, &"gone", "it doesn't come back to the bait once Cal has left")
	assert_false(bear.visible)


func test_a_grizzly_sent_off_walks_away_and_stays_gone() -> void:
	var bear := _spawn("grizzly", "m31", "feeding", "bait_pile_bear", Vector3.ZERO) as Bear
	cal.global_position = Vector3(0.0, 0.0, 60.0)
	await _settle()
	_run([bear], 1.0)
	bear.on_world_event("bear_moves_off")
	assert_eq(bear.state, &"retreat", "it walks off")
	_run([bear], 45.0)
	assert_eq(bear.state, &"gone")
	assert_gt(_flat_distance(bear, cal), 65.0, "out of sight first")
	cal.global_position = Vector3(0.0, 0.0, 300.0)
	_run([bear], 90.0)
	assert_eq(bear.state, &"gone", "and it stays gone")


func test_a_restored_grizzly_can_be_kept_away() -> void:
	var bear := _spawn("grizzly", "m31", "feeding", "bait_pile_bear", Vector3.ZERO) as Bear
	await _settle()
	bear.stay_away()
	assert_eq(bear.state, &"gone")
	assert_false(bear.visible)


func test_a_grizzly_back_at_its_bait_ends_the_encounter_once_cal_is_far() -> void:
	var bear := _spawn("grizzly", "m31", "feeding", "bait_pile_bear", Vector3.ZERO) as Bear
	cal.global_position = Vector3(0.0, 0.0, 35.0)
	cal.face_toward(bear.global_position)
	watch_signals(bear)
	await _settle()
	_run([bear], 3.0)
	assert_eq(bear.state, &"aware", "it noticed Cal")
	var back := func(dt: float) -> void:
		cal.face_toward(bear.global_position)
		if cal.global_position.z < 50.0:
			cal.global_position += Vector3(0.0, 0.0, 0.5) * dt
	_run([bear], 50.0, back, func() -> bool: return bear.state == &"feeding")
	assert_eq(bear.state, &"feeding", "Cal backed off and held still: it went back to its bait")
	assert_signal_not_emitted(bear, "encounter_ended")
	cal.global_position = Vector3(0.0, 0.0, 130.0)
	_run([bear], 1.0)
	assert_signal_emitted_with_parameters(bear, "encounter_ended", ["bait_pile_bear", true])
