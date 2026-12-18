extends Node
## Layered ambience: wind, birdsong, crickets and owls, mixed by time of day.
## Wind always plays and grows with altitude; birds and owls are short calls
## placed in 3D around the listener so the forest feels alive on headphones.
##
## Milestone 4 adds the silence-near-predators rule and adaptive music
## intensity 0 to 3.

const WIND: AudioStream = preload("res://audio/ambience/wind_loop.wav")
const CRICKETS: AudioStream = preload("res://audio/ambience/crickets_loop.wav")
const BIRD_SONGS: Array[AudioStream] = [
	preload("res://audio/animals/bird_song_00.wav"),
	preload("res://audio/animals/bird_song_01.wav"),
	preload("res://audio/animals/bird_song_02.wav"),
	preload("res://audio/animals/bird_song_03.wav"),
	preload("res://audio/animals/bird_song_04.wav"),
	preload("res://audio/animals/bird_song_05.wav"),
]
const OWL_HOOTS: Array[AudioStream] = [
	preload("res://audio/animals/owl_hoot_00.wav"),
	preload("res://audio/animals/owl_hoot_01.wav"),
]

const BUS := &"Ambience"
const WIND_DB := -10.0
const CRICKETS_DB := -14.0
const BIRD_DB := -6.0
const OWL_DB := -4.0
## How fast layers fade toward their target level, per second.
const FADE_RATE := 0.25

var _wind: AudioStreamPlayer
var _crickets: AudioStreamPlayer
var _birds: Array[AudioStreamPlayer3D] = []
var _owl: AudioStreamPlayer3D
var _targets: Dictionary[StringName, float] = {}
var _levels: Dictionary[StringName, float] = {&"wind": 0.0, &"birds": 0.0, &"insects": 0.0, &"owls": 0.0}
var _bird_timer: float = 2.0
var _owl_timer: float = 15.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_wind = _make_loop("Wind", WIND)
	_crickets = _make_loop("Crickets", CRICKETS)
	for i in 4:
		_birds.append(_make_call("Bird%d" % i, BIRD_DB))
	_owl = _make_call("Owl", OWL_DB)
	_owl.unit_size = 25.0
	TimeOfDay.time_changed.connect(_on_time_changed)
	_on_time_changed(TimeOfDay.hour)
	_levels = _targets.duplicate()


## How loud each ambience layer is at an hour, from 0 to 1.
static func layer_levels(hour: float) -> Dictionary[StringName, float]:
	var h := wrapf(hour, 0.0, 24.0)
	var dawn_chorus := smoothstep(4.5, 5.5, h) * (1.0 - smoothstep(8.0, 9.5, h))
	var daytime := smoothstep(5.5, 7.0, h) * (1.0 - smoothstep(20.0, 21.5, h))
	var evening := smoothstep(18.5, 19.5, h) * (1.0 - smoothstep(20.8, 21.8, h))
	var night := maxf(smoothstep(20.5, 22.0, h), 1.0 - smoothstep(4.0, 5.5, h))
	var afternoon_wind := smoothstep(12.0, 14.0, h) * (1.0 - smoothstep(18.0, 20.0, h))
	return {
		&"wind": 0.5 + afternoon_wind * 0.3 - night * 0.1,
		&"birds": clampf(maxf(dawn_chorus, maxf(daytime * 0.45, evening * 0.6)), 0.0, 1.0),
		&"insects": maxf(smoothstep(19.5, 21.5, h), 1.0 - smoothstep(4.5, 6.0, h)),
		&"owls": maxf(smoothstep(21.5, 22.5, h), 1.0 - smoothstep(4.0, 5.0, h)),
	}


func _on_time_changed(hour: float) -> void:
	_targets = layer_levels(hour)


func _process(delta: float) -> void:
	for key in _levels:
		_levels[key] = move_toward(_levels[key], _targets[key], FADE_RATE * delta)
	var listener := _listener_position()
	# Wind picks up on high ground.
	var altitude_boost := smoothstep(60.0, 160.0, listener.y) * 0.6
	_set_level(_wind, WIND_DB, _levels[&"wind"] + altitude_boost)
	_set_level(_crickets, CRICKETS_DB, _levels[&"insects"])
	_tick_calls(delta, listener)


func _tick_calls(delta: float, listener: Vector3) -> void:
	var birds := _levels[&"birds"]
	if birds > 0.05:
		_bird_timer -= delta
		if _bird_timer <= 0.0:
			_play_call(_free_bird(), BIRD_SONGS, listener, 12.0, 45.0, 3.0, 10.0)
			_bird_timer = lerpf(9.0, 1.5, birds) * _rng.randf_range(0.6, 1.4)
	var owls := _levels[&"owls"]
	if owls > 0.3:
		_owl_timer -= delta
		if _owl_timer <= 0.0:
			_play_call(_owl, OWL_HOOTS, listener, 40.0, 90.0, 6.0, 14.0)
			_owl_timer = _rng.randf_range(25.0, 60.0)


func _play_call(player: AudioStreamPlayer3D, sounds: Array[AudioStream], listener: Vector3,
		min_dist: float, max_dist: float, min_up: float, max_up: float) -> void:
	if player == null:
		return
	var angle := _rng.randf() * TAU
	var dist := _rng.randf_range(min_dist, max_dist)
	player.global_position = listener + Vector3(cos(angle) * dist, _rng.randf_range(min_up, max_up), sin(angle) * dist)
	player.stream = sounds[_rng.randi() % sounds.size()]
	player.pitch_scale = _rng.randf_range(0.94, 1.06)
	player.play()


func _free_bird() -> AudioStreamPlayer3D:
	for bird in _birds:
		if not bird.playing:
			return bird
	return null


func _listener_position() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera else Vector3.ZERO


func _set_level(player: AudioStreamPlayer, base_db: float, level: float) -> void:
	player.volume_db = base_db + linear_to_db(maxf(level, 0.0001))


func _make_loop(node_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.bus = BUS
	player.volume_db = -80.0
	add_child(player)
	player.play()
	return player


func _make_call(node_name: String, volume_db: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = node_name
	player.bus = BUS
	player.volume_db = volume_db
	player.unit_size = 12.0
	player.max_distance = 150.0
	add_child(player)
	return player
