class_name MountainGoat
extends Grazer
## A mountain goat: white, shaggy, black dagger horns. Goats are slow to
## run; they step away along the cliffs. A goat holding a narrow ledge
## (`holds_ledge`, the herd's lead nanny) stands its ground instead.
##
## | State  | Signs                               | Leads to                             |
## | defend | "horns_lowered", then "stamp"       | butt if Cal pushes in to 2 m; it     |
## |        |                                     | walks on past once he backs off      |
## | butt   | a short lunge: knocks Cal back      | defend                               |
## | pass   | walks on along the ledge, away      | graze                                |

const DEFEND_RANGE := 8.0
const BUTT_RANGE := 2.1

var holds_ledge: bool = false
var kid: bool = false

var _stamped: bool = false
var _clear_time: float = 0.0
var _butted: bool = false


func _init(p_kid: bool = false) -> void:
	super()
	kind = "mountain_goat"
	model = "mountain_goat"
	kid = p_kid
	model_scale = 0.6 if kid else 1.0
	walk_speed = 0.8
	run_speed = 5.0
	flee_speed = 4.5
	flee_time = 5.0
	notice_range = 32.0
	flight_range = 9.0
	sprint_range = 20.0
	alert_cue = &"bleat"
	photo_names = PackedStringArray(["goat"])


func _define_states() -> void:
	super()
	add_state(&"defend", _tick_defend, _enter_defend)
	add_state(&"butt", _tick_butt, _enter_butt)
	add_state(&"pass", _tick_pass, _enter_pass)


func _check_cal() -> bool:
	if holds_ledge and not kid and player_distance() < DEFEND_RANGE:
		change_state(&"defend")
		return true
	return super()


func _enter_defend() -> void:
	halt()
	set_threat(2)
	_stamped = false
	_clear_time = 0.0
	body.pose = &"lowered"
	give_sign("horns_lowered", &"bleat")


func _tick_defend(delta: float) -> void:
	face(player_position())
	look_at_player()
	if not _stamped and state_time > 1.2:
		_stamped = true
		body.pose = &"stomp"
		give_sign("stamp", &"stamp")
	elif _stamped and state_time > 2.6:
		body.pose = &"lowered"
	var d := player_distance()
	_clear_time = _clear_time + delta if d > DEFEND_RANGE + 2.0 else 0.0
	if d < BUTT_RANGE and may_close_in():
		change_state(&"butt")
	elif _clear_time > 3.0:
		change_state(&"pass")


func _enter_butt() -> void:
	set_threat(3)
	_butted = false
	body.pose = &"charge"


func _tick_butt(_delta: float) -> void:
	if not _butted:
		move_to(player_position(), 3.5)
		if player_distance() < 1.4 or state_time > 0.6:
			_butted = true
			halt()
			if player_distance() < 1.8:
				knock_player(to_player() * 6.0 + Vector3.UP * 1.5)
	elif state_time > 1.2:
		change_state(&"defend")


func _enter_pass() -> void:
	set_threat(0)
	reset_episode()
	body.pose = &"stand"
	look_at_player(false)
	end_encounter(true)


func _tick_pass(_delta: float) -> void:
	move_away_from(player_position(), walk_speed)
	if state_time > 8.0:
		home = global_position
		change_state(&"graze")
