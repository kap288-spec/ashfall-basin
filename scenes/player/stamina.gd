class_name Stamina
extends Node
## Sprinting and jumping spend stamina; it refills after a short rest. Running
## it all the way out locks sprinting until it recovers past a threshold.

signal changed(value: float, max_value: float)
signal exhausted
signal recovered

@export var max_value: float = 100.0
## Per second while sprinting.
@export var sprint_drain: float = 14.0
## Per second once regen_delay has passed without spending.
@export var regen_rate: float = 22.0
@export var regen_delay: float = 1.2
## After running out, sprinting unlocks again at this value.
@export var recover_threshold: float = 35.0

var value: float = 100.0
var is_exhausted: bool = false
var _since_spent: float = 0.0

var ratio: float:
	get:
		return value / max_value


func _ready() -> void:
	value = max_value


## Call once per physics frame. Returns true if the player may sprint this frame.
func update(delta: float, wants_sprint: bool) -> bool:
	var sprinting := wants_sprint and not is_exhausted and value > 0.0
	if sprinting:
		_spend(sprint_drain * delta)
	else:
		_since_spent += delta
		if _since_spent >= regen_delay:
			_set_value(value + regen_rate * delta)
	return sprinting


## Spends a fixed amount, as for a jump. Returns false, spending nothing, if
## there isn't enough.
func try_spend(amount: float) -> bool:
	if is_exhausted or value < amount:
		return false
	_spend(amount)
	return true


func _spend(amount: float) -> void:
	_since_spent = 0.0
	_set_value(value - amount)
	if value <= 0.0 and not is_exhausted:
		is_exhausted = true
		exhausted.emit()


func _set_value(new_value: float) -> void:
	new_value = clampf(new_value, 0.0, max_value)
	if is_equal_approx(new_value, value):
		return
	value = new_value
	changed.emit(value, max_value)
	if is_exhausted and value >= recover_threshold:
		is_exhausted = false
		recovered.emit()
