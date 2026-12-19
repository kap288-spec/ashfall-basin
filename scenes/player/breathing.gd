class_name Breathing
extends AudioStreamPlayer
## Heavier, louder breathing as stamina runs low, easing off as it recovers.

@export var stamina: Stamina
## Breathing starts to be heard below this stamina ratio.
@export var start_ratio: float = 0.35
@export var max_volume_db: float = -17.0

var _level: float = 0.0


func _ready() -> void:
	volume_db = -80.0
	play()


func _process(delta: float) -> void:
	var target := clampf((start_ratio - stamina.ratio) / start_ratio, 0.0, 1.0)
	if stamina.is_exhausted:
		target = 1.0
	# Catch your breath slowly: rise fast, fall slowly.
	_level = move_toward(_level, target, delta * (1.2 if target > _level else 0.25))
	volume_db = max_volume_db + linear_to_db(maxf(_level, 0.0001))
	pitch_scale = lerpf(0.95, 1.12, _level)
