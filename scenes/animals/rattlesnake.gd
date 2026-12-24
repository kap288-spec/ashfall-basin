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
## | leaving  | slides off the rock into the talus  | gone for the day                   |
##
## The right answer: freeze, find it, step back and go around, or ease it off
## the path with a long stick from out of reach (E), or spray it: either way
## it pours off its rock and away into the rocks (leaving), and is gone.

const ALERT_RANGE := 6.0
const RATTLE_RANGE := 4.0
const STRIKE_RANGE := 1.2
## How far off Cal can reach it with a stick, and how close is too close.
const STICK_REACH := 3.6
const STICK_MIN := STRIKE_RANGE + 0.4
## How far it slides away from Cal, and how long it takes.
const LEAVE_DISTANCE := 3.0
const LEAVE_SECONDS := 2.2

## E with the stick while Cal stands too close: why not.
signal herd_refused(reason: String)

var _engaged: bool = false
var _far_time: float = 0.0
var _bit: bool = false
var _leave_from: Vector3
var _leave_to: Vector3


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
	add_state(&"leaving", _tick_leaving, _enter_leaving)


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


func _ready() -> void:
	super()
	var text: Variant = Content.load_json("res://data/system_text.json")
	var words: Dictionary = (text as Dictionary).get("snake", {}) if text is Dictionary else {}
	var stick := Interactable.new()
	stick.name = "Stick"
	stick.target_id = id + "_stick"
	stick.prompt = str(words.get("herd", "Ease it off the path with a stick"))
	stick.reach = STICK_REACH
	stick.aim_radius = 0.6
	stick.position = Vector3(0.0, 0.3, 0.0)
	var too_close := str(words.get("too_close", ""))
	stick.refusal = func() -> String: return too_close if player_distance() < STICK_MIN else ""
	stick.refused.connect(func(reason: String) -> void: herd_refused.emit(reason))
	stick.used.connect(func() -> void:
		AudioDirector.play_sfx_at("sfx/branch_snap_02", global_position, -8.0, 3.0)
		var p := player()
		herd(p.global_position if p else global_position + Vector3.FORWARD))
	add_child(stick)


## Cal poked at it from out of reach (or sprayed it) from `origin`: it slides
## off its rock away from them and is gone for the day.
func herd(origin: Vector3) -> void:
	if _hidden or state == &"leaving":
		return
	if puppet:
		Coop.send("animal_herd", [key(), origin], 1)
		return
	var away := global_position - origin
	away.y = 0.0
	if away.length() < 0.01:
		away = -global_basis.z
	_leave_from = global_position
	_leave_to = global_position + away.normalized() * LEAVE_DISTANCE
	change_state(&"leaving")


func _on_spray(origin: Vector3) -> void:
	herd(origin)


func _enter_leaving() -> void:
	set_threat(1)
	body.pose = &"alert"
	if voice:
		voice.stop_loop()
	play(&"hiss", -2.0)
	var way := _leave_to - _leave_from
	rotation.y = atan2(-way.x, -way.z)


func _tick_leaving(_delta: float) -> void:
	halt()
	var t := clampf(state_time / LEAVE_SECONDS, 0.0, 1.0)
	var at := _leave_from.lerp(_leave_to, t * t * (3.0 - 2.0 * t))
	at.y = Places.ground(at.x, at.z) if Places.terrain else _leave_from.y
	global_position = at
	if t >= 1.0:
		AudioDirector.play_sfx_at("sfx/rockfall_01", global_position, -18.0, 2.0)
		set_threat(0)
		set_hidden(true)
		end_encounter(true)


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
