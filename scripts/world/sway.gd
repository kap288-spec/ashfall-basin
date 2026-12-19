class_name Sway
extends Node3D
## Gently swings each direct child Node3D around its own origin, like things
## hanging on strings in the wind (wind chimes, meat on a pole, a windsock).
## Put the pivot at the top of the string and hang the mesh below it.

## Largest swing in degrees.
@export var amplitude_deg := 6.0
## Swings per second, roughly.
@export var speed := 0.6

var _time := 0.0
var _phases: Array[float] = []
var _rests: Array[Vector3] = []


func _ready() -> void:
	for child in get_children():
		var node := child as Node3D
		_phases.append(randf() * TAU)
		_rests.append(node.rotation if node != null else Vector3.ZERO)


func _process(delta: float) -> void:
	_time += delta
	var amp := deg_to_rad(amplitude_deg)
	var gust := 0.7 + 0.3 * sin(_time * 0.23)
	var i := 0
	for child in get_children():
		var node := child as Node3D
		if node != null and i < _phases.size():
			var p := _phases[i]
			var w := TAU * speed * (0.85 + 0.3 * fmod(p, 1.0))
			node.rotation = _rests[i] + Vector3(
				amp * gust * sin(_time * w + p),
				0.0,
				amp * gust * 0.7 * sin(_time * w * 0.83 + p * 1.7))
		i += 1
