class_name Rattlesnake
extends Animal
## A rattlesnake coiled on a warm rock. It never moves off the rock.
##
## | State    | Signs                               | Leads to                          |
## | coiled   | -                                   | alert when Cal is within 6 m      |
## | alert    | head rises, tongue ("snake_alert")  | rattling within 4 m; coiled again |
## |          |                                     | once he steps back                |
## | rattling | the buzz ("rattle")                 | strike if he keeps coming to 1.2 m|
## | strike   | Cal is bitten (caught)              | rattling                          |
##
## The right answer: freeze, find it, step back and go around.

const ALERT_RANGE := 6.0
const RATTLE_RANGE := 4.0
const STRIKE_RANGE := 1.2

var _engaged: bool = false
var _far_time: float = 0.0
var _bit: bool = false


func _init() -> void:
	kind = "rattlesnake"
	model = "rattlesnake"
	walk_speed = 0.0
	run_speed = 0.0
	turn_speed = 0.0
	active_range = 60.0
	photo_names = PackedStringArray(["snake"])


func _define_states() -> void:
	add_state(&"coiled", _tick_coiled, _enter_coiled)
	add_state(&"alert", _tick_alert, _enter_alert)
	add_state(&"rattling", _tick_rattling, _enter_rattling, _exit_rattling)
	add_state(&"strike", _tick_strike, _enter_strike)


func default_state() -> StringName:
	return &"coiled"


func _resolve_state(requested: StringName) -> StringName:
	if requested in [&"unaware", &"idle", &"basking", &"resting"]:
		return &"coiled"
	return super(requested)


func _enter_coiled() -> void:
	set_threat(0)
	body.pose = &"coiled"
	look_at_player(false)


func _tick_coiled(_delta: float) -> void:
	halt()
	if player_distance() < ALERT_RANGE:
		change_state(&"alert")


func _enter_alert() -> void:
	set_threat(1)
	body.pose = &"alert"
	_far_time = 0.0
	if not _engaged:
		_engaged = true
		give_sign("snake_alert", &"hiss", -6.0)


func _tick_alert(delta: float) -> void:
	halt()
	look_at_player()
	var d := player_distance()
	if d < RATTLE_RANGE:
		change_state(&"rattling")
		return
	_far_time = _far_time + delta if d > ALERT_RANGE + 1.5 else 0.0
	if _far_time > 3.0:
		if _engaged:
			end_encounter(true)
		_engaged = false
		reset_episode()
		change_state(&"coiled")


func _enter_rattling() -> void:
	set_threat(2)
	body.pose = &"rattle"
	give_sign("rattle")
	if voice:
		voice.start_loop(&"rattle", 2.0)


func _exit_rattling() -> void:
	if voice and state != &"strike":
		voice.stop_loop()


func _tick_rattling(_delta: float) -> void:
	halt()
	look_at_player()
	var d := player_distance()
	if d <= STRIKE_RANGE and may_close_in():
		change_state(&"strike")
	elif d > RATTLE_RANGE + 0.8:
		if voice:
			voice.stop_loop()
		change_state(&"alert")


func _enter_strike() -> void:
	set_threat(3)
	body.pose = &"strike"
	_bit = false
	play(&"hiss", 4.0)


func _tick_strike(_delta: float) -> void:
	halt()
	if not _bit and state_time > 0.16:
		_bit = true
		if player_distance() < STRIKE_RANGE + 0.35:
			catch_player()
	if state_time > 0.8:
		change_state(&"rattling")


func calm_down() -> void:
	_engaged = false
	super()


func _build_body() -> void:
	super()
	# A low cylinder for the rock it lies on, not a standing capsule.
	for child in get_children():
		if child is CollisionShape3D:
			child.queue_free()
	var rock := CollisionShape3D.new()
	rock.name = "Rock"
	var shape := CylinderShape3D.new()
	shape.radius = 0.4
	shape.height = 0.3
	rock.shape = shape
	rock.position = Vector3(0.0, 0.15, 0.0)
	add_child(rock)
