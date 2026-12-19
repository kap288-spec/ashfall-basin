extends Node
## Keeps scares fair. Every dangerous animal registers here and reports the
## warning signs it gives (a huff, tracks, birds going quiet, a snapped
## branch). An animal may only close in on Cal after giving at least
## MIN_SIGNS signs. The director also sets the music's threat level and
## silences the birds while a predator is near.

signal threat_level_changed(level: int)
signal predator_near_changed(near: bool)
## A warning sign was given: for hints and the audio.
signal sign_given(kind: String, position: Vector3)

const MIN_SIGNS := 2
## Birds and insects go quiet when a predator is within this range of Cal.
const QUIET_RANGE := 70.0

## Threat levels: 0 none, 1 a sign or an aware animal, 2 close and stressed,
## 3 charging or attacking.
var level: int = 0
var predator_near: bool = false
var _signs: Dictionary = {} ## animal instance id -> count
var _levels: Dictionary = {} ## animal instance id -> level
var _animals: Dictionary = {} ## animal instance id -> Node3D


func register(animal: Node3D) -> void:
	var id := animal.get_instance_id()
	_animals[id] = animal
	_signs[id] = int(_signs.get(id, 0))
	_levels[id] = 0
	animal.tree_exiting.connect(func() -> void: unregister(animal), CONNECT_ONE_SHOT)


func unregister(animal: Node3D) -> void:
	var id := animal.get_instance_id()
	_animals.erase(id)
	_levels.erase(id)
	_signs.erase(id)
	_update()


func give_sign(animal: Node3D, kind: String) -> void:
	var id := animal.get_instance_id()
	_signs[id] = int(_signs.get(id, 0)) + 1
	sign_given.emit(kind, animal.global_position)


func signs_given(animal: Node3D) -> int:
	return int(_signs.get(animal.get_instance_id(), 0))


## Whether the animal has warned Cal enough to come closer.
func may_approach(animal: Node3D) -> bool:
	return signs_given(animal) >= MIN_SIGNS


func report_level(animal: Node3D, threat: int) -> void:
	_levels[animal.get_instance_id()] = clampi(threat, 0, 3)
	_update()


func reset() -> void:
	_signs.clear()
	_levels.clear()
	_animals.clear()
	_update()


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var near := false
	if player:
		for id: int in _animals:
			var animal: Node3D = _animals[id]
			if is_instance_valid(animal) and animal.is_in_group(&"predator") \
					and animal.global_position.distance_to(player.global_position) < QUIET_RANGE:
				near = true
				break
	if near != predator_near:
		predator_near = near
		predator_near_changed.emit(near)


func _update() -> void:
	var highest := 0
	for id: int in _levels:
		highest = maxi(highest, int(_levels[id]))
	if highest != level:
		level = highest
		threat_level_changed.emit(level)
