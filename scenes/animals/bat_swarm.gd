class_name BatSwarm
extends Node3D
## Bats pouring out of a mine roost: 60 to 150 of them stream out along the
## node's -Z (aim it at Cal with look_at) over a couple of seconds, flutter
## past and are gone after about DURATION seconds. One MultiMesh; the wings
## flap in the shader.
##
## Created without setup() (the bats_swarm world event) it swarms at once.
## Spawned with a start state ("unaware", "roosting") it waits, hidden, for
## a noise or for Cal to come within WAKE_RANGE, or for swarm().
## It plays the swarm sound only if `play_sound` is set (the world event
## plays its own).

signal state_changed(state: StringName)
signal encounter_ended(encounter: String, survived: bool)
signal player_caught(animal: Animal)

const DURATION := 6.0
const WAKE_RANGE := 7.0
const LIFETIME := 20.0

var kind: String = "bats"
var id: String = "bats"
var encounter: String = ""
var state: StringName = &""
var count: int = 0
var play_sound: bool = false

var _mm: MultiMesh
var _bats: Array[Dictionary] = []
var _time: float = 0.0
var _roosting: bool = false
var _dir: Vector3 = Vector3.FORWARD
var _origin: Vector3 = Vector3.ZERO
var _voice: AnimalVoice


func setup(_p_kind: String, p_id: String, start_state: String, p_encounter: String) -> void:
	id = p_id if p_id != "" else "bats"
	encounter = p_encounter
	_roosting = start_state != "swarming" and start_state != "swarm"


func _ready() -> void:
	add_to_group(&"animal")
	count = randi_range(60, 150)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/animals/bat_swarm.gdshader") as Shader
	_mm.mesh = AnimalRecipesSmall.bat_mesh(material)
	_mm.instance_count = count
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Bats"
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_voice = AnimalVoice.new()
	_voice.kind = "bats"
	add_child(_voice)
	if _roosting:
		_set_state(&"roosting")
	else:
		_set_state(&"waiting")


func _process(delta: float) -> void:
	_time += delta
	match state:
		&"waiting":
			swarm()
		&"roosting":
			var p := get_tree().get_first_node_in_group(&"player") as Node3D
			if p and p.global_position.distance_to(global_position) < WAKE_RANGE:
				swarm(p.global_position)
		&"swarming":
			_fly(delta)


## Sends the bats out now, toward `toward` if given (else along -Z).
func swarm(toward: Vector3 = Vector3.INF) -> void:
	if state == &"swarming" or state == &"gone":
		return
	_origin = global_position
	_dir = -global_basis.z
	if toward != Vector3.INF and (toward - _origin).length() > 0.5:
		_dir = (toward - _origin).normalized()
	_dir = _dir.normalized() if _dir.length() > 0.01 else Vector3.FORWARD
	var side := _dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var up := side.cross(_dir).normalized()
	_bats.clear()
	for i in count:
		var spread := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * randf_range(0.05, 0.45)
		var v := (_dir + side * spread.x + up * spread.y * 0.6).normalized() * randf_range(6.0, 11.0)
		_bats.append({
			"start": randf_range(0.0, 2.2),
			"pos": _origin + Vector3(randf_range(-0.8, 0.8), randf_range(-0.4, 0.4), randf_range(-0.8, 0.8)),
			"vel": v,
			"wobble": Vector3(randf_range(1.5, 3.5), randf_range(2.0, 4.0), randf() * TAU),
			"life": randf_range(DURATION * 0.6, DURATION),
		})
		_mm.set_instance_custom_data(i, Color(randf(), randf_range(7.0, 11.0), 0.0, 0.0))
	_mm.visible_instance_count = count
	_time = 0.0
	_set_state(&"swarming")
	if play_sound:
		_voice.play_cue(&"swarm", 2.0)


func _fly(delta: float) -> void:
	var inv := global_transform.affine_inverse()
	var alive := 0
	for i in count:
		var bat: Dictionary = _bats[i]
		var t := _time - float(bat["start"])
		var xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
		if t > 0.0 and t < float(bat["life"]):
			alive += 1
			var wob: Vector3 = bat["wobble"]
			var v: Vector3 = bat["vel"]
			var flutter := Vector3(sin(_time * wob.x + wob.z), sin(_time * wob.y + wob.z * 1.3) * 0.6, 0.0) * 2.5
			var pos: Vector3 = bat["pos"]
			pos += (v + _dir.cross(Vector3.UP) * flutter.x + Vector3.UP * flutter.y) * delta
			bat["pos"] = pos
			var heading := (v + Vector3.UP * flutter.y).normalized()
			var b := Basis.looking_at(heading, Vector3.UP).rotated(heading, sin(_time * 3.0 + wob.z) * 0.5)
			var fade := clampf((float(bat["life"]) - t) / 0.4, 0.0, 1.0)
			xf = inv * Transform3D(b.scaled(Vector3.ONE * fade), pos)
		_mm.set_instance_transform(i, xf)
	if _time > 2.5 and alive == 0:
		_mm.visible_instance_count = 0
		_set_state(&"gone")
		encounter_ended.emit(encounter, true)
		get_tree().create_timer(LIFETIME - _time).timeout.connect(queue_free)


func _set_state(next: StringName) -> void:
	state = next
	state_changed.emit(next)


# --- Animal API ----------------------------------------------------------------

func hear_noise(origin: Vector3, loudness: float, _sound: StringName) -> void:
	if state == &"roosting" and origin.distance_to(global_position) < 60.0 * loudness:
		swarm(origin)


func hit_by_spray(origin: Vector3) -> void:
	if state == &"roosting":
		swarm(origin)


func photo_subjects() -> PackedStringArray:
	return PackedStringArray(["bats"])


func calm_down() -> void:
	pass
