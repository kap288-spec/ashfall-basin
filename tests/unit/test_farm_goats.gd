extends GutTest
## June's farm goats (JuneGoats, FarmGoat) in their pen (GoatPen): WorldBuilder
## puts the herd behind June's gate with a mix of looks, the goats never leave
## the pen whatever Cal does, and they are never a threat. Each test builds a
## flat floor under the pen (no terrain in tests, so the ground is at 0) and a
## stand-in for Cal, and ticks the goats by hand at 60 Hz.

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
var builder: WorldBuilder
var pen: GoatPen
var herd: JuneGoats
var _hour: float = 9.0
## The furthest any goat got outside the fence during _run (m).
var _worst_outside: float = 0.0


func before_each() -> void:
	ThreatDirector.reset()
	_hour = TimeOfDay.hour
	TimeOfDay.set_hour(11.0)
	world = Node3D.new()
	add_child_autofree(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	floor_body.global_position = Places.position("june_pen")
	cal = FakeCal.new()
	cal.add_to_group(&"player")
	world.add_child(cal)
	cal.global_position = Places.position("june_pen") + Vector3(0.0, 0.0, 70.0)
	builder = WorldBuilder.new()
	world.add_child(builder)
	builder._add_goat_pen()
	pen = builder.buildings.get("goat_pen") as GoatPen
	herd = pen.get_node_or_null("JuneGoats") as JuneGoats if pen else null
	_worst_outside = 0.0


func after_each() -> void:
	ThreatDirector.reset()
	TimeOfDay.set_hour(_hour)


# --- Helpers ---------------------------------------------------------------------

## Lets the physics server take in the pen and the goats before ticking by hand.
func _settle() -> void:
	await wait_physics_frames(3)


func _goats() -> Array[FarmGoat]:
	var list: Array[FarmGoat] = []
	for m: Node3D in herd.members:
		list.append(m as FarmGoat)
	return list


## Runs the herd for `seconds`; `move` is called every tick with the step to
## move Cal. Keeps _worst_outside.
func _run(seconds: float, move: Callable = Callable()) -> void:
	for i in int(seconds / DT):
		if move.is_valid():
			move.call(DT)
		herd._process(DT)
		for goat in _goats():
			goat._physics_process(DT)
			_worst_outside = maxf(_worst_outside, pen.distance_outside(goat.global_position))


## Cal walks (or runs) toward `target` at `speed` and stops `stop` short.
func _go_to(target: Vector3, speed: float, stop: float = 0.3) -> Callable:
	return func(dt: float) -> void:
		var d := target - cal.global_position
		d.y = 0.0
		cal.face_toward(target)
		if d.length() > stop:
			cal.global_position += d.normalized() * minf(speed * dt, d.length() - stop)


## A point `out` metres outside the middle of the fence on the gate side.
func _outside_front(out: float) -> Vector3:
	var p := pen.world_at(Vector2(0.0, -GoatPen.HALF.y - out))
	return Vector3(p.x, 0.0, p.z)


# --- Tests -------------------------------------------------------------------------

func test_herd_is_at_junes_farm_with_mixed_looks() -> void:
	assert_not_null(pen, "WorldBuilder builds the goat pen")
	assert_not_null(herd, "the pen has June's goats")
	if herd == null:
		return
	await _settle()
	var gate := Places.position("june_gate")
	var center := Places.position("june_pen")
	assert_lt(Vector2(gate.x - center.x, gate.z - center.z).length(), 20.0, "the pen is by June's gate")
	assert_gt(pen.distance_outside(gate), 2.0, "the gate place on the trail stays outside the fence")
	var goats := _goats()
	assert_between(goats.size(), 5, 7, "a small herd")
	var coats := {}
	var kids := 0
	var horned := 0
	var polled := 0
	var lop := 0
	var smallest_adult := INF
	var biggest_kid := 0.0
	for goat in goats:
		assert_true(pen.contains(goat.global_position), "%s starts inside the pen" % goat.name)
		assert_eq(goat.kind, "farm_goat")
		assert_not_null(goat.rig, "%s wears its farm look" % goat.name)
		coats[goat.look["coat"]] = true
		if goat.kid:
			kids += 1
			biggest_kid = maxf(biggest_kid, goat.model_scale)
		else:
			smallest_adult = minf(smallest_adult, goat.model_scale)
		if float(goat.look.get("horns", 0.0)) > 0.0:
			horned += 1
		else:
			polled += 1
		if goat.look.get("ears") == &"lop":
			lop += 1
		assert_lt(goat.model_scale, 1.0, "%s is smaller than a mountain goat" % goat.name)
	assert_eq(coats.size(), goats.size(), "every goat has a coat of its own")
	assert_between(kids, 1, 2, "one or two kids")
	assert_gt(horned, 0, "some have small horns")
	assert_gt(polled, 0, "some have none")
	assert_gt(lop, 0, "some have floppy ears")
	assert_lt(biggest_kid, smallest_adult, "the kids are smaller than the does")


func test_goats_stay_inside_the_pen() -> void:
	await _settle()
	# Cal away: the goats graze, wander and lie about on their own.
	_run(40.0)
	var start: Dictionary = {}
	for goat in _goats():
		start[goat] = goat.global_position
	# Cal comes to the gate side and waits; then walks round the pen.
	_run(25.0, _go_to(_outside_front(1.0), 1.4))
	var corners: Array[Vector2] = [
		Vector2(GoatPen.HALF.x + 1.0, -GoatPen.HALF.y - 1.0), Vector2(GoatPen.HALF.x + 1.0, GoatPen.HALF.y + 1.0),
		Vector2(-GoatPen.HALF.x - 1.0, GoatPen.HALF.y + 1.0)]
	for c in corners:
		_run(12.0, _go_to(pen.world_at(c), 1.4))
	# A goat shoved against the fence goes back inside.
	var pushed := _goats()[0]
	pushed.global_position = pen.world_at(Vector2(GoatPen.HALF.x + 0.4, 0.0))
	_run(0.1)
	assert_true(pen.contains(pushed.global_position), "a goat put outside the fence is put back in")
	_worst_outside = 0.0
	# Cal runs at the fence, more than once, and makes a racket.
	for i in 3:
		cal.is_sprinting = false
		cal.global_position = _outside_front(14.0)
		_run(4.0)
		cal.is_sprinting = true
		_run(4.0, _go_to(_outside_front(0.5), 5.5))
	cal.is_sprinting = false
	herd.hear_noise(cal.global_position, 1.0, &"shout")
	_run(20.0)
	assert_eq(_worst_outside, 0.0, "no goat ever got outside the fence")
	var moved := 0
	for goat in _goats():
		assert_true(pen.contains(goat.global_position), "%s ends inside the pen" % goat.name)
		if goat.global_position.distance_to(start[goat]) > 1.0:
			moved += 1
	assert_gt(moved, 2, "the goats move about")


func test_curious_goats_come_to_the_fence_then_go_back_to_grazing() -> void:
	await _settle()
	for goat in _goats():
		goat.curiosity = 1.0
	_run(4.0)
	var at := _outside_front(1.0)
	cal.global_position = at
	_run(25.0)
	var near := 0
	for goat in _goats():
		assert_eq(goat.state, &"watch", "%s watches Cal" % goat.name)
		if pen.distance_outside(at) + AnimalGroup.flat(goat.global_position - at).length() < 4.5:
			near += 1
	assert_gt(near, 2, "the curious ones come to the fence by Cal")
	cal.global_position = Places.position("june_pen") + Vector3(0.0, 0.0, 70.0)
	_run(10.0)
	for goat in _goats():
		assert_ne(goat.state, &"watch", "%s goes back to its day once Cal has gone" % goat.name)


func test_running_at_the_fence_scatters_them() -> void:
	await _settle()
	_run(4.0)
	cal.global_position = _outside_front(14.0)
	cal.is_sprinting = true
	var scattered := {}
	var move := _go_to(_outside_front(0.5), 5.5)
	for i in int(4.0 / DT):
		_run(DT, move)
		for goat in _goats():
			if goat.state == &"scatter":
				scattered[goat] = true
	assert_gt(scattered.size(), _goats().size() / 2, "most of the herd scatters")
	assert_eq(_worst_outside, 0.0, "scattering, they keep inside the fence")


func test_goats_are_never_a_threat() -> void:
	watch_signals(ThreatDirector)
	await _settle()
	for goat in _goats():
		watch_signals(goat)
	_run(4.0)
	cal.global_position = _outside_front(14.0)
	cal.is_sprinting = true
	_run(4.0, _go_to(_outside_front(0.3), 5.5))
	cal.is_sprinting = false
	herd.hear_noise(cal.global_position, 1.0, &"shout")
	herd.hit_by_spray(cal.global_position)
	_run(6.0)
	await wait_process_frames(2)
	for goat in _goats():
		assert_false(ThreatDirector._animals.has(goat.get_instance_id()), "%s is not one of ThreatDirector's animals" % goat.name)
		assert_eq(ThreatDirector.signs_given(goat), 0, "%s gives no warning signs" % goat.name)
		assert_eq(goat.threat_level(), 0, "%s stays calm toward Cal" % goat.name)
		assert_signal_not_emitted(goat, "player_caught")
		assert_signal_not_emitted(goat, "sign_shown")
	assert_signal_not_emitted(ThreatDirector, "sign_given")
	assert_eq(ThreatDirector.level, 0, "the threat level stays at 0")
	assert_false(ThreatDirector.predator_near, "no predator near")


func test_photos_are_of_farm_goats_not_mountain_goats() -> void:
	await _settle()
	for goat in _goats():
		var names := goat.photo_subjects()
		assert_has(names, "goat")
		assert_has(names, "farm_goat")
		assert_does_not_have(names, "mountain_goat")
		assert_does_not_have(names, "goats")
	var subjects := herd.photo_subjects()
	assert_does_not_have(subjects, "mountain_goat")
	assert_does_not_have(subjects, "goats")


func test_goats_bleat() -> void:
	await _settle()
	for kid in [false, true]:
		var stream := GoatBleat.make(kid, 3)
		assert_not_null(stream)
		assert_between(stream.get_length(), 0.4, 1.2, "a bleat is about a second long")
		assert_gt(stream.data.size(), 1000)
	var goat := _goats()[0]
	goat.bleat()
	assert_not_null(goat.voice.stream, "the goat has a voice to bleat with")


func test_goats_bleat_from_recordings_quietly() -> void:
	await _settle()
	var adult := AnimalSounds.paths("farm_goat", &"bleat")
	var kid := AnimalSounds.paths("farm_goat", &"bleat_kid")
	assert_gt(adult.size(), 2, "real goat bleats in audio/animals/")
	assert_gt(kid.size(), 1, "and kids' bleats")
	for path in adult:
		assert_false(path.get_file().contains("kid"), "a grown goat doesn't use a kid's bleat: " + path)
	for path in kid:
		assert_true(path.get_file().contains("kid"), "a kid bleats like a kid: " + path)
	for path in AnimalSounds.paths("mountain_goat", &"bleat"):
		assert_false(path.get_file().contains("kid"), "a mountain goat doesn't use a kid's bleat")
	for goat in _goats():
		goat.bleat()
		assert_almost_eq(goat.voice.volume_db, FarmGoat.BLEAT_DB, 0.01, "a bleat is background, not loud")
		assert_lte(goat.voice.unit_size, 3.0, "and doesn't carry far")
		assert_lte(goat.voice.max_distance, 70.0)


func test_goats_keep_quiet_while_someone_talks() -> void:
	await _settle()
	var herd := _goats()[0].herd
	assert_not_null(herd)
	DialogueRunner.current_id = "day01_june"
	assert_false(herd.may_bleat(), "no bleating over a conversation")
	DialogueRunner.current_id = ""
	assert_true(herd.may_bleat(), "a goat may bleat once the talking stops")
	assert_false(herd.may_bleat(), "but not two at once")
