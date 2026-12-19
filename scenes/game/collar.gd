class_name Collar
extends Node3D
## A radio collar's transmitter. Moving collars wander slowly around where
## they were spawned (a wolf with its pack); mortality collars sit still and
## pulse twice as fast, the "mortality signal".

@export var collar_id: String = ""
@export var moving: bool = false
@export var mortality: bool = false
## How far a moving collar wanders from home, in meters.
@export var roam: float = 120.0

var home: Vector3
var _phase: float = 0.0


func _ready() -> void:
	add_to_group(&"collar")
	home = global_position
	_phase = randf() * 100.0


func _process(delta: float) -> void:
	if not moving:
		return
	_phase += delta * 0.004
	var offset := Vector3(sin(_phase * 1.7) + 0.5 * sin(_phase * 4.1), 0.0, cos(_phase * 1.3) + 0.5 * sin(_phase * 3.3))
	global_position = home + offset * roam * 0.6


## Pulses per second on the receiver.
func pulse_rate() -> float:
	return 2.0 if mortality else 1.0
