extends Node
## Layered ambience: wind, birdsong, crickets and owls, mixed by time of day.
## Wind always plays and grows with altitude; birds and owls are short calls
## placed in 3D around the listener so the forest feels alive on headphones.
##
## Birds fall silent while a predator is near (ThreatDirector). Music plays
## by mood (calm, uneasy, tense, threat, silent) and rises with the threat
## level; weather adds rain, blizzard and thunder layers. play_sfx() and
## play_sfx_at() play one-shot effects by file name from audio/.

const WIND: AudioStream = preload("res://audio/ambience/wind_loop.wav")
const CRICKETS: AudioStream = preload("res://audio/ambience/crickets_loop.wav")
const BIRD_SONGS: Array[AudioStream] = [
	preload("res://audio/animals/bird_song_00.wav"),
	preload("res://audio/animals/bird_song_01.wav"),
	# bird_song_02 (a fast electronic trill) is left out: it buzzed.
	preload("res://audio/animals/bird_song_03.wav"),
	preload("res://audio/animals/bird_song_04.wav"),
	preload("res://audio/animals/bird_song_05.wav"),
]
const OWL_HOOTS: Array[AudioStream] = [
	preload("res://audio/animals/owl_hoot_00.wav"),
	preload("res://audio/animals/owl_hoot_01.wav"),
]

const MUSIC_DIR := "res://audio/music/"
## Music mood names, each a list of file name prefixes in audio/music/.
## Left out, because each throbs like a vibration (measured: a strong
## 7 to 33 Hz pulse in the envelope and heavy low end):
## - tense_loop (low strings, 33 Hz tremolo);
## - threat_loop (74% low rumble, 7 to 9 Hz throb, still there high-passed);
## - calm_02 (a 9 to 11 Hz and 29 Hz throb in a heavy low register).
## Moods that push past "uneasy" keep its clean drone going instead.
const MOOD_FILES: Dictionary[String, Array] = {
	"calm": ["calm_01", "calm_03"],
	"uneasy": ["uneasy_loop"],
	"tense": ["uneasy_loop"],
	"threat": ["uneasy_loop"],
	"ending": ["ending_01"],
}
## Tracks that must never play (see MOOD_FILES).
const THROBBING_TRACKS: Array[String] = ["tense_loop", "threat_loop", "calm_02"]
const MUSIC_DB := -12.0
const WEATHER_DB := -6.0
## How far the day's mood is pushed by the threat level (0 to 3).
const THREAT_MOODS: Array[String] = ["", "uneasy", "tense", "threat"]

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
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _mood: String = "calm"
var _playing_mood: String = ""
var _threat: int = 0
var _predator_near: bool = false
var _weather_loop: AudioStreamPlayer
var _weather_target: float = 0.0
var _weather_level: float = 0.0
var _thunder_timer: float = 0.0
var _thunder: bool = false
var _interior: bool = false
var _sfx_cache: Dictionary[String, AudioStream] = {}


func _ready() -> void:
	_rng.randomize()
	_wind = _make_loop("Wind", WIND)
	_crickets = _make_loop("Crickets", CRICKETS)
	for i in 4:
		_birds.append(_make_call("Bird%d" % i, BIRD_DB))
	_owl = _make_call("Owl", OWL_DB)
	_owl.unit_size = 25.0
	_music_a = _make_music("MusicA")
	_music_b = _make_music("MusicB")
	_weather_loop = AudioStreamPlayer.new()
	_weather_loop.name = "Weather"
	_weather_loop.bus = BUS
	_weather_loop.volume_db = -80.0
	add_child(_weather_loop)
	ThreatDirector.threat_level_changed.connect(func(level: int) -> void:
		_threat = level
		_update_music())
	ThreatDirector.predator_near_changed.connect(func(near: bool) -> void: _predator_near = near)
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
	if _predator_near or _interior:
		_targets[&"birds"] = 0.0
		_targets[&"owls"] = 0.0
		_targets[&"insects"] *= 0.2
	if _interior:
		_targets[&"wind"] = 0.05


## Sets the day's music mood: calm, uneasy, tense, threat, silent or ending.
## The mood playing (for co-op, which sends it to players joining).
func current_mood() -> String:
	return _mood


func set_mood(mood: String) -> void:
	_mood = mood
	_update_music()


## Inside the mine: no birds, wind or weather.
func set_interior(on: bool) -> void:
	_interior = on
	_on_time_changed(TimeOfDay.hour)


## Weather layers: clear, haze, storm (rain and thunder), snow, blizzard.
func set_weather(kind: String) -> void:
	var loop := ""
	match kind:
		"storm":
			loop = "ambience/rain_loop"
		"blizzard":
			loop = "ambience/blizzard_loop"
		"snow":
			loop = "ambience/wind_strong_loop"
	_thunder = kind == "storm"
	_thunder_timer = _rng.randf_range(4.0, 10.0)
	_weather_target = 0.0 if loop == "" else (0.5 if kind == "snow" else 1.0)
	if loop != "":
		var stream := _sound(loop)
		if stream and _weather_loop.stream != stream:
			_weather_loop.stream = stream
			_weather_loop.play()


## Plays a one-shot from audio/ (path without extension, e.g. "sfx/air_horn_01").
func play_sfx(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := _sound(sound)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = &"SFX"
	player.volume_db = volume_db
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## Plays a one-shot in 3D at a world position.
func play_sfx_at(sound: String, position: Vector3, volume_db: float = 0.0, unit_size: float = 10.0) -> void:
	var stream := _sound(sound)
	if stream == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = &"SFX"
	player.volume_db = volume_db
	player.unit_size = unit_size
	player.max_distance = 2000.0
	add_child(player)
	player.global_position = position
	player.finished.connect(player.queue_free)
	player.play()


## A random file whose name starts with `prefix` in an audio folder, e.g.
## random_sound("sfx", "thunder") -> "sfx/thunder_02". "" if none.
func random_sound(folder: String, prefix: String) -> String:
	var names: Array[String] = []
	for file in ResourceLoader.list_directory("res://audio/%s/" % folder):
		if file.begins_with(prefix) and (file.ends_with(".ogg") or file.ends_with(".wav")):
			names.append(folder + "/" + file.get_basename())
	return "" if names.is_empty() else names[_rng.randi() % names.size()]


func _sound(sound: String) -> AudioStream:
	if _sfx_cache.has(sound):
		return _sfx_cache[sound]
	var stream: AudioStream = null
	for ext in [".ogg", ".wav"]:
		var path := "res://audio/%s%s" % [sound, ext]
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	if stream == null:
		push_warning("AudioDirector: no sound %s" % sound)
	_sfx_cache[sound] = stream
	return stream


func _update_music() -> void:
	var mood := _mood
	var push := THREAT_MOODS[clampi(_threat, 0, 3)]
	var order := ["calm", "uneasy", "tense", "threat"]
	if push != "" and order.find(push) > order.find(mood) and mood != "ending":
		mood = push
	if mood == _playing_mood:
		return
	var same_music: bool = MOOD_FILES.get(mood, []) == MOOD_FILES.get(_playing_mood, [mood])
	_playing_mood = mood
	if same_music:
		return  # The same track already plays: no restart.
	var incoming := _music_b if _music_a.playing and _music_a.volume_db > -40.0 else _music_a
	var outgoing := _music_a if incoming == _music_b else _music_b
	var fade := 1.5 if _threat >= 2 else 4.0
	var tween := create_tween().set_parallel()
	tween.tween_property(outgoing, "volume_db", -80.0, fade)
	if MOOD_FILES.has(mood):
		var files: Array = MOOD_FILES[mood]
		var stream := _sound("music/" + str(files[_rng.randi() % files.size()]))
		if stream:
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
			incoming.stream = stream
			incoming.volume_db = -50.0
			incoming.play()
			tween.tween_property(incoming, "volume_db", MUSIC_DB, fade)


func _make_music(node_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.bus = &"Music"
	player.volume_db = -80.0
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	return player


func _process(delta: float) -> void:
	for key in _levels:
		_levels[key] = move_toward(_levels[key], _targets[key], FADE_RATE * delta)
	var listener := _listener_position()
	# Wind picks up on high ground.
	var altitude_boost := smoothstep(60.0, 160.0, listener.y) * 0.6
	_set_level(_wind, WIND_DB, _levels[&"wind"] + altitude_boost)
	_set_level(_crickets, CRICKETS_DB, _levels[&"insects"])
	var weather_target := 0.0 if _interior else _weather_target
	_weather_level = move_toward(_weather_level, weather_target, 0.3 * delta)
	_set_level(_weather_loop, WEATHER_DB, _weather_level)
	if _thunder and not _interior:
		_thunder_timer -= delta
		if _thunder_timer <= 0.0:
			_thunder_timer = _rng.randf_range(12.0, 30.0)
			var clap := random_sound("ambience", "thunder")
			if clap != "":
				play_sfx(clap, -4.0)
	if _predator_near:
		_targets[&"birds"] = 0.0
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
