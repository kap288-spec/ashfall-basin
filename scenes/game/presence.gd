class_name Presence
extends Node
## Rare unseen sounds around Cal when they are out alone, mostly at night:
## trees creaking, an owl, wolves far off, a gust, ravens by day, and on
## later nights a few footsteps behind them that stop when they turn round.
## None of them is an animal's warning sign (branch snaps, huffs, birds
## falling silent), so they never muddy the signs the player learns to read.

## The first day footsteps can follow Cal at night.
const FOOTSTEPS_FROM_DAY := 3
## Seconds between sounds, by day and by night.
const DAY_WAIT := Vector2(200.0, 420.0)
const NIGHT_WAIT := Vector2(60.0, 150.0)

var game: Game

var _wait: float = 90.0
var _footsteps_day: int = -1
var _rng := RandomNumberGenerator.new()
var _following: bool = false


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	if game == null or not _quiet_moment():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var night := _is_night()
	var range_s := NIGHT_WAIT if night else DAY_WAIT
	_wait = _rng.randf_range(range_s.x, range_s.y)
	if night:
		_night_sound()
	else:
		_day_sound()


## True when nothing else is happening: time runs, no dialogue, no animal
## near, Cal is outdoors in the basin.
func _quiet_moment() -> bool:
	return TimeOfDay.running and not DialogueRunner.is_running() \
		and not ThreatDirector.predator_near and ThreatDirector.level == 0 \
		and not game.in_mine and not _following


func _is_night() -> bool:
	var hour := fposmod(TimeOfDay.hour, 24.0)
	return hour >= 20.5 or hour < 5.5


func _night_sound() -> void:
	if GameState.day >= FOOTSTEPS_FROM_DAY and _footsteps_day != GameState.day and _rng.randf() < 0.3:
		_footsteps_day = GameState.day
		_follow()
		return
	match _rng.randi() % 5:
		0, 1:
			_play("animals", "owl_hoot_real", _around(40.0, 90.0), -4.0, 30.0)
		2:
			_play("animals", "wolf_howl", _around(350.0, 650.0), 6.0, 220.0)
		3:
			_play("sfx", "tree_creak", _around(14.0, 30.0), -2.0, 12.0)
		_:
			_play("sfx", "wind_gust", _around(20.0, 40.0), -6.0, 25.0)


func _day_sound() -> void:
	match _rng.randi() % 4:
		0, 1:
			_play("animals", "raven_call", _around(40.0, 120.0), -2.0, 40.0)
		2:
			_play("sfx", "tree_creak", _around(14.0, 30.0), -4.0, 12.0)
		_:
			_play("sfx", "wind_gust", _around(20.0, 40.0), -6.0, 25.0)


## A few footsteps somewhere behind Cal, keeping pace, that stop as soon as
## Cal looks their way.
func _follow() -> void:
	_following = true
	var surface := "grass" if _rng.randf() < 0.5 else "dirt"
	var behind := _behind(12.0)
	for step in _rng.randi_range(3, 5):
		if _facing(behind) or DialogueRunner.is_running():
			break
		_play("sfx/footsteps/" + surface, "footstep", behind, -3.0, 5.0)
		await get_tree().create_timer(_rng.randf_range(0.55, 0.7)).timeout
		if not is_inside_tree():
			return
		behind = behind.move_toward(_player_position(), 0.6)
	_following = false


func _play(folder: String, prefix: String, at: Vector3, volume_db: float, unit_size: float) -> void:
	var sound := AudioDirector.random_sound(folder, prefix)
	if sound != "":
		AudioDirector.play_sfx_at(sound, at, volume_db, unit_size)


func _player_position() -> Vector3:
	return game.player.global_position


## A point at a random bearing between the two distances, at ear height.
func _around(near: float, far: float) -> Vector3:
	var angle := _rng.randf() * TAU
	var distance := _rng.randf_range(near, far)
	return _player_position() + Vector3(sin(angle) * distance, 1.0, cos(angle) * distance)


## A point behind where Cal is looking.
func _behind(distance: float) -> Vector3:
	var forward := _forward()
	var side := Vector3(-forward.z, 0.0, forward.x) * _rng.randf_range(-3.0, 3.0)
	return _player_position() - forward * distance + side + Vector3(0.0, 0.2, 0.0)


func _forward() -> Vector3:
	var camera := game.camera
	if camera == null:
		return Vector3.FORWARD
	var forward := -camera.global_basis.z
	forward.y = 0.0
	return forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD


func _facing(point: Vector3) -> bool:
	var to := point - _player_position()
	to.y = 0.0
	return _forward().dot(to.normalized()) > 0.6
