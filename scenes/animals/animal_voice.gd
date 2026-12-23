class_name AnimalVoice
extends AudioStreamPlayer3D
## An animal's positional voice on the SFX bus. play_cue() picks a matching
## file through AnimalSounds; with no file it stays silent. `loop_cue` keeps
## replaying one cue (the rattlesnake's rattle) until stopped.

## Per cue: [unit size, max distance] in meters. Howls and bugles carry
## across the valley; a hiss is heard only up close.
const RANGES: Dictionary = {
	&"howl": Vector2(70.0, 2500.0), &"chorus": Vector2(90.0, 3000.0), &"bugle": Vector2(45.0, 1500.0),
	&"roar": Vector2(20.0, 400.0), &"call": Vector2(35.0, 900.0), &"scream": Vector2(30.0, 700.0),
	&"rattle": Vector2(2.5, 40.0), &"hiss": Vector2(3.0, 50.0), &"snap": Vector2(6.0, 90.0),
	&"wings": Vector2(4.0, 60.0), &"swarm": Vector2(10.0, 120.0),
	&"bleat": Vector2(3.0, 70.0), &"bleat_kid": Vector2(2.5, 60.0),
}
const DEFAULT_RANGE := Vector2(9.0, 160.0)

var kind: String = ""
## Base pitch (a small animal borrowing a bigger one's recording).
var pitch: float = 1.0
var loop_cue: StringName = &""
var _loop_volume: float = 0.0

## A one-shot cue started (not a loop's repeats), for co-op to pass on.
signal cue_played(cue: StringName, volume: float)


func _init() -> void:
	bus = &"SFX"
	attenuation_filter_cutoff_hz = 9000.0
	finished.connect(_on_finished)


## Plays a random file for the cue. Returns false if there is none.
func play_cue(cue: StringName, volume: float = 0.0, pitch_spread: float = 0.06) -> bool:
	var s := AnimalSounds.pick(kind, cue)
	if s == null:
		return false
	var r: Vector2 = RANGES.get(cue, DEFAULT_RANGE)
	unit_size = r.x
	max_distance = r.y
	volume_db = volume
	pitch_scale = pitch * (1.0 + randf_range(-pitch_spread, pitch_spread))
	stream = s
	if is_inside_tree():
		play()
	if cue != loop_cue:
		cue_played.emit(cue, volume)
	return true


## Replays the cue whenever it ends, until stop_loop().
func start_loop(cue: StringName, volume: float = 0.0) -> void:
	if loop_cue == cue and playing:
		return
	loop_cue = cue
	_loop_volume = volume
	play_cue(cue, volume, 0.02)


func stop_loop() -> void:
	if loop_cue != &"":
		loop_cue = &""
		stop()


func _on_finished() -> void:
	if loop_cue != &"":
		play_cue(loop_cue, _loop_volume, 0.02)
