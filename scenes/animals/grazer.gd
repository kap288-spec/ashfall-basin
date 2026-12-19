class_name Grazer
extends Animal
## Elk, mule deer and mountain goats: they graze, look up when Cal comes
## near and run when he gets too close, sprints at them or makes a loud
## noise. In a herd the whole herd runs, and regroups further off.
##
## | State | What it does                                  | Leads to                           |
## | graze | heads down, drifting with the herd           | alert when Cal is near             |
## | alert | head up, staring; deer snort and stamp       | flee if he comes closer or sprints;|
## |       |                                               | graze again if he keeps away       |
## | flee  | runs away from Cal (deer bound, goats climb)  | graze, further off                 |
##
## Kinds add a defence: the rutting bull elk, the goat on a ledge.

var notice_range: float = 45.0
var flight_range: float = 22.0
## A sprinting Cal sends it running from this far.
var sprint_range: float = 60.0
var flee_speed: float = 9.0
var flee_time: float = 6.0
var alert_cue: StringName = &""
## Set by the herd: where it gathers and this animal's place in it.
var in_herd: bool = false
var herd_center: Vector3 = Vector3.INF
var herd_offset: Vector3 = Vector3.ZERO

var _wander: Vector3 = Vector3.INF
var _pause: float = 0.0
var _phase: float = 0.0
var _flee_from: Vector3 = Vector3.ZERO
var _flee_dir: Vector3 = Vector3.FORWARD


func _init() -> void:
	walk_speed = 1.1
	turn_speed = 3.2
	_phase = randf() * 20.0


func _define_states() -> void:
	add_state(&"graze", _tick_graze, _enter_graze)
	add_state(&"alert", _tick_alert, _enter_alert)
	add_state(&"flee", _tick_flee, _enter_flee)


func default_state() -> StringName:
	return &"graze"


func _resolve_state(requested: StringName) -> StringName:
	if requested in [&"unaware", &"idle", &"grazing", &"feeding", &"resting", &"calm"]:
		return &"graze"
	return super(requested)


func alarm(from: Vector3) -> void:
	if state == &"graze" or state == &"alert":
		_flee_from = from
		change_state(&"flee")


## Runs from `from` and tells the herd.
func bolt(from: Vector3) -> void:
	_flee_from = from
	alarmed.emit(from)
	if state != &"flee":
		change_state(&"flee")


# --- States ---------------------------------------------------------------------

func _enter_graze() -> void:
	set_threat(0)
	look_at_player(false)
	_wander = Vector3.INF
	_pause = randf_range(2.0, 8.0)
	body.pose = &"graze"


func _tick_graze(delta: float) -> void:
	if _check_cal():
		return
	_pause -= delta
	var goal := Vector3.INF
	var close := 1.2
	if in_herd and herd_center != Vector3.INF:
		goal = herd_center + herd_offset
		close = 3.0
	else:
		if _wander == Vector3.INF or (_pause <= 0.0 and _flat(_wander - global_position).length() < 1.2):
			_wander = home + Vector3(randf_range(-14.0, 14.0), 0.0, randf_range(-14.0, 14.0))
			_pause = randf_range(8.0, 20.0)
		goal = _wander
	var left := _flat(goal - global_position).length()
	if left > close:
		move_to(goal, walk_speed if left < 14.0 else walk_speed * 2.6)
		body.pose = &"stand"
	else:
		halt()
		body.pose = &"alert" if fmod(_time + _phase, 15.0) > 12.5 else &"graze"
	_graze_extra(delta)


## Kinds add idle behaviour here (the bull's bugling).
func _graze_extra(_delta: float) -> void:
	pass


## Reacts to Cal; true when it changed state.
func _check_cal() -> bool:
	var d := player_distance()
	if d == INF:
		return false
	if d < flight_range or (player_running() and d < sprint_range):
		bolt(player_position())
		return true
	if state == &"graze" and d < notice_range and (can_see_player() or player_speed() > 1.5):
		change_state(&"alert")
		return true
	return false


func _enter_alert() -> void:
	halt()
	set_threat(0)
	body.pose = &"alert"
	look_at_player()
	if alert_cue != &"":
		play(alert_cue)


func _tick_alert(_delta: float) -> void:
	face(player_position())
	look_at_player()
	if _check_cal():
		return
	var d := player_distance()
	if player_closing_speed() > 1.6 and d < notice_range * 0.7:
		bolt(player_position())
	elif state_time > 9.0 and d > notice_range * 0.8:
		change_state(&"graze")


func _enter_flee() -> void:
	set_threat(0)
	look_at_player(false)
	body.pose = &"flee"
	var away := _flat(global_position - _flee_from)
	_flee_dir = away.normalized() if away.length() > 0.3 else -global_basis.z


func _tick_flee(delta: float) -> void:
	var p := player_position()
	if p != Vector3.INF and player_distance() < notice_range:
		var away := _flat(global_position - p)
		if away.length() > 0.3:
			_flee_dir = _flee_dir.slerp(away.normalized(), clampf(delta * 1.5, 0.0, 1.0)).normalized()
	move_along(_flee_dir, flee_speed)
	if state_time > flee_time and player_distance() > notice_range * 1.2:
		if not in_herd:
			home = global_position
		change_state(&"graze")


# --- Reactions --------------------------------------------------------------------

func _on_noise(origin: Vector3, heard: float, sound: StringName) -> void:
	if state == &"flee":
		return
	if sound == &"howl" or sound == &"pack_call":
		if state == &"graze":
			change_state(&"alert")
	elif heard > 0.15:
		bolt(origin)
	elif state == &"graze":
		change_state(&"alert")


func _on_spray(origin: Vector3) -> void:
	bolt(origin)
