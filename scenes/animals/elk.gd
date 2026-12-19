class_name Elk
extends Grazer
## An elk. Cows are wary and run from a sprinting Cal. A bull in the rut
## (September) guards his herd: if Cal crosses between the bull and the
## herd, or walks up on him, the bull warns and then charges.
##
## | State    | Signs                                   | Leads to                         |
## | rut_warn | "bugle" (screaming), "antlers_lowered"  | charge if Cal stays in his line; |
## |          |                                         | alert once Cal moves away        |
## | charge   | runs at Cal; contact catches him        | rut_warn, or alert when he's off |

const RUT_RANGE := 26.0
const CONTACT := 2.3

var bull: bool = false
var rut: bool = true

var _next_bugle: float = 20.0
var _lowered: bool = false
var _clear_time: float = 0.0
var _hit: bool = false


func _init(p_bull: bool = false) -> void:
	super()
	kind = "elk"
	bull = p_bull
	model = "elk_bull" if bull else "elk_cow"
	walk_speed = 1.2
	run_speed = 11.0
	flee_speed = 10.0
	notice_range = 70.0
	flight_range = 32.0
	sprint_range = 85.0
	alert_cue = &"bark"
	active_range = 220.0
	photo_names = PackedStringArray(["bull_elk"] if bull else [])
	_next_bugle = randf_range(10.0, 50.0)


func _define_states() -> void:
	super()
	add_state(&"rut_warn", _tick_rut_warn, _enter_rut_warn)
	add_state(&"charge", _tick_charge, _enter_charge)


func _check_cal() -> bool:
	if bull and rut and _rut_trigger():
		change_state(&"rut_warn")
		return true
	return super()


## Cal walked up on the bull, or stands between him and his cows.
func _rut_trigger() -> bool:
	var d := player_distance()
	if d > RUT_RANGE * 1.6:
		return false
	if d < RUT_RANGE * 0.6:
		return true
	return d < RUT_RANGE and _between_bull_and_herd()


func _between_bull_and_herd() -> bool:
	if herd_center == Vector3.INF:
		return false
	var line := _flat(herd_center - global_position)
	var length := line.length()
	if length < 1.0:
		return false
	var dir := line / length
	var rel := _flat(player_position() - global_position)
	var along := rel.dot(dir)
	return along > 0.0 and along < length + 10.0 and absf(rel.dot(dir.cross(Vector3.UP))) < 14.0


func _graze_extra(delta: float) -> void:
	# Bulls in the rut bugle now and then, all day and night.
	if not (bull and rut):
		return
	_next_bugle -= delta
	if _next_bugle <= 0.0:
		_next_bugle = randf_range(35.0, 90.0)
		halt()
		body.pose = &"bugle"
		play(&"bugle")


func _enter_rut_warn() -> void:
	halt()
	set_threat(2)
	_lowered = false
	_clear_time = 0.0
	body.pose = &"bugle"
	give_sign("bugle", &"bugle", 4.0)


func _tick_rut_warn(delta: float) -> void:
	face(player_position())
	look_at_player()
	if not _lowered and state_time > 2.4:
		_lowered = true
		body.pose = &"lowered"
		give_sign("antlers_lowered", &"bark")
	var d := player_distance()
	var threatened := d < RUT_RANGE * 0.6 or _between_bull_and_herd()
	_clear_time = 0.0 if threatened and d < RUT_RANGE else _clear_time + delta
	if _clear_time > 3.0 or d > RUT_RANGE * 1.8:
		reset_episode()
		change_state(&"alert")
	elif threatened and state_time > 4.0 and may_close_in():
		change_state(&"charge")


func _enter_charge() -> void:
	set_threat(3)
	_hit = false
	body.pose = &"charge"
	play(&"bugle", 4.0)


func _tick_charge(_delta: float) -> void:
	var d := player_distance()
	if _hit:
		halt()
		if state_time > 1.5:
			reset_episode()
			change_state(&"alert")
		return
	move_to(player_position(), run_speed)
	if reaches_player(CONTACT):
		_hit = true
		state_time = 0.0
		catch_player()
	elif d > RUT_RANGE * 1.5 or state_time > 6.0:
		halt()
		change_state(&"rut_warn")


func calm_down() -> void:
	_hit = false
	super()
