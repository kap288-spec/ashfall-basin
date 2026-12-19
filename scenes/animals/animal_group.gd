class_name AnimalGroup
extends Node3D
## A herd, pack or flock: one node the game spawns and places, holding the
## member animals as children. It has the same API as Animal so the game can
## treat it the same way, and it coordinates its members (the herd's
## gathering point, the pack's howl chorus, the flock's circling).
##
## Members are in the "animal" group themselves (so Cal's noise, spray and
## camera reach them directly); the group node is not. It re-emits its
## members' encounter_ended; player_caught stays on the members (the game
## connects to each member).

signal state_changed(state: StringName)
signal encounter_ended(encounter: String, survived: bool)
signal player_caught(animal: Animal)

var kind: String = ""
var id: String = ""
var encounter: String = ""
var state: StringName = &""
var members: Array[Node3D] = []

var _requested: StringName = &""
var _ended: bool = false
var _noise_seen: Dictionary = {}
var _time: float = 0.0
var _player: Node3D
var _player_seek: float = 0.0


func setup(p_kind: String, p_id: String, start_state: String, p_encounter: String) -> void:
	if p_kind != "":
		kind = p_kind
	id = p_id if p_id != "" else kind
	encounter = p_encounter
	_requested = StringName(start_state)
	for m: Node3D in members:
		_setup_member(m)


func _ready() -> void:
	if id == "":
		id = kind
	if members.is_empty():
		_spawn_members()
	set_state(_requested if _requested != &"" else &"unaware")


func _process(delta: float) -> void:
	_time += delta


## Kinds create their members here (with add_member).
func _spawn_members() -> void:
	pass


func add_member(member: Node3D, offset: Vector3) -> void:
	member.position = offset
	member.rotation.y = randf_range(-PI, PI)
	members.append(member)
	_setup_member(member)
	add_child(member)
	if member.has_signal(&"encounter_ended"):
		member.connect(&"encounter_ended", _on_member_encounter_ended)


func _setup_member(member: Node3D) -> void:
	if member.has_method(&"setup"):
		member.call(&"setup", "", id, _member_state(), encounter)


## The start state handed to members.
func _member_state() -> String:
	return str(_requested)


func set_state(next: StringName) -> void:
	if next != state:
		state = next
		state_changed.emit(next)


## Cal's noise: each member hears it for itself (with distance falloff).
func hear_noise(origin: Vector3, loudness: float, sound: StringName) -> void:
	for m: Node3D in members:
		if is_instance_valid(m) and m.has_method(&"hear_noise"):
			m.call(&"hear_noise", origin, loudness, sound)


func hit_by_spray(origin: Vector3) -> void:
	for m: Node3D in members:
		if is_instance_valid(m) and m.has_method(&"hit_by_spray"):
			m.call(&"hit_by_spray", origin)


func photo_subjects() -> PackedStringArray:
	var names := PackedStringArray([kind])
	if id != "" and id != kind:
		names.append(id)
	return names


func calm_down() -> void:
	for m: Node3D in members:
		if is_instance_valid(m) and m.has_method(&"calm_down"):
			m.call(&"calm_down")
	_ended = false
	set_state(_requested if _requested != &"" else &"unaware")


## Members that are still around.
func living() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for m: Node3D in members:
		if is_instance_valid(m):
			out.append(m)
	return out


## Where the members are on average.
func center() -> Vector3:
	var list := living()
	if list.is_empty():
		return global_position
	var sum := Vector3.ZERO
	for m: Node3D in list:
		sum += m.global_position
	return sum / float(list.size())


## True the first time a noise (by sound and rough origin) is seen within
## `window` seconds: several members forward the same noise.
func first_hearing(origin: Vector3, sound: StringName, window: float = 1.0) -> bool:
	var key := "%s:%d:%d" % [sound, roundi(origin.x / 4.0), roundi(origin.z / 4.0)]
	var last: float = _noise_seen.get(key, -100.0)
	_noise_seen[key] = _time
	return _time - last > window


func player() -> Node3D:
	if is_instance_valid(_player) and _player.is_inside_tree():
		return _player
	if _time < _player_seek or not is_inside_tree():
		return null
	_player_seek = _time + 1.0
	_player = get_tree().get_first_node_in_group(&"player") as Node3D
	return _player


func _on_member_encounter_ended(enc: String, survived: bool) -> void:
	if not _ended:
		_ended = true
		encounter_ended.emit(enc, survived)


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
