class_name Footsteps
extends AudioStreamPlayer
## Plays a footstep for the surface underfoot on every step, and a thud plus a
## step on landing. Each surface has its own folder of sounds under
## audio/sfx/footsteps/, named as in Surface.name_of().

const FOOTSTEP_DIR := "res://audio/sfx/footsteps/"
## Per surface: [pitch, volume dB]. Evens out the different sound sources
## and makes ash a soft, muffled crunch.
const TUNING: Dictionary[Surface.Type, Vector2] = {
	Surface.Type.GRASS: Vector2(1.0, -10.0),
	Surface.Type.DIRT: Vector2(1.0, -9.0),
	Surface.Type.GRAVEL: Vector2(1.0, -15.0),
	Surface.Type.ROCK: Vector2(0.9, -13.0),
	Surface.Type.ASH: Vector2(0.75, -11.0),
	Surface.Type.SNOW: Vector2(1.0, -9.0),
	Surface.Type.WATER: Vector2(1.0, -14.0),
	Surface.Type.WOOD: Vector2(1.0, -12.0),
}
const SPRINT_BOOST_DB := 2.0

@export var player: Player
@export var probe: SurfaceProbe

var _sets: Dictionary[Surface.Type, AudioStreamRandomizer] = {}
var _landing: AudioStreamPlayer


func _ready() -> void:
	for type: Surface.Type in Surface.Type.values():
		_sets[type] = _load_set(Surface.name_of(type))
	_landing = AudioStreamPlayer.new()
	_landing.stream = _load_set("land")
	_landing.bus = bus
	add_child(_landing)
	player.stepped.connect(_on_stepped)
	player.landed.connect(_on_landed)


func _load_set(folder: String) -> AudioStreamRandomizer:
	var set := AudioStreamRandomizer.new()
	set.random_pitch = 1.08
	set.random_volume_offset_db = 2.0
	set.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	var dir := FOOTSTEP_DIR + folder + "/"
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with(".ogg") or file.ends_with(".wav"):
			set.add_stream(-1, load(dir + file))
	if set.streams_count == 0:
		push_warning("No footstep sounds in " + dir)
	return set


func _on_stepped(_foot: int) -> void:
	_play_step(probe.surface, SPRINT_BOOST_DB if player.is_sprinting else 0.0)


func _on_landed(fall_speed: float) -> void:
	if fall_speed < 2.0:
		return
	_play_step(probe.surface, 2.0)
	_landing.volume_db = linear_to_db(clampf(fall_speed / 8.0, 0.2, 1.0)) - 9.0
	_landing.play()


func _play_step(surface: Surface.Type, boost_db: float) -> void:
	var tuning: Vector2 = TUNING[surface]
	stream = _sets[surface]
	pitch_scale = tuning.x
	volume_db = tuning.y + boost_db
	play()
