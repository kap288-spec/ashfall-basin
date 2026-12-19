class_name Cougar
extends Animal
## The cougar: never collared, rarely seen. It stalks from behind, keeping
## out of Cal's view, and closes in while he is not looking.
##
## | State    | Signs                                         | Leads to                         |
## | resting  | -                                             | stalking when Cal comes near     |
## | stalking | "birds_silent", "branch_snap" behind Cal      | frozen when Cal looks its way;   |
## |          |                                               | crouch once close and warned     |
## | frozen   | "glimpse": a shape that freezes when looked at | slink off out of sight           |
## | slink    | -                                             | stalking                         |
## | crouch   | "tail_twitch", "growl" at close range         | pounce if Cal turns his back and |
## |          |                                               | walks away; slinks back if he    |
## |          |                                               | stares it down                   |
## | pounce   | the leap: Cal is caught (he must fight back)  | retreat                          |
## | retreat  | Cal faced it and shouted or blew the horn      | gone; the encounter ends well    |
## | flee     | sprayed or shot at                            | gone                             |

const MIN_STALK := 9.0
const START_STALK := 40.0
const ENGAGE_RANGE := 120.0
const VIEW_DOT := 0.8

var stalk_distance: float = START_STALK
var _stalking: bool = false
var _side: float = 1.0
var _snap_timer: float = 10.0
var _birds_signed: bool = false
var _freeze_for: float = 1.5
var _slink_to: Vector3 = Vector3.ZERO
var _turned: float = 0.0
var _faced: float = 0.0
var _growled: bool = false
var _leaped: bool = false
var _hit: bool = false
var _away: Vector3 = Vector3.FORWARD


func _init() -> void:
	kind = "cougar"
	model = "cougar"
	is_predator = true
	walk_speed = 1.2
	run_speed = 12.0
	turn_speed = 4.0
	acceleration = 14.0
	photo_names = PackedStringArray(["mountain_lion"])


func _define_states() -> void:
	add_state(&"resting", _tick_resting, _enter_resting)
	add_state(&"stalking", _tick_stalking, _enter_stalking)
	add_state(&"frozen", _tick_frozen, _enter_frozen)
	add_state(&"slink", _tick_slink, _enter_slink)
	add_state(&"crouch", _tick_crouch, _enter_crouch)
	add_state(&"pounce", _tick_pounce, _enter_pounce)
	add_state(&"retreat", _tick_retreat, _enter_retreat)
	add_state(&"flee", _tick_retreat, _enter_flee)
	add_state(&"gone", _tick_gone, _enter_gone, _exit_gone)


func default_state() -> StringName:
	return &"resting"


func _resolve_state(requested: StringName) -> StringName:
	match requested:
		&"unaware", &"idle", &"feeding":
			return &"resting"
		&"stalk":
			return &"stalking"
	return super(requested)


## Starts the stalk now (the game places the cougar out of sight first).
func start_stalking() -> void:
	set_hidden(false)
	reset_episode()
	_encounter_done = false
	_birds_signed = false
	var d := player_distance()
	stalk_distance = clampf(d if d != INF else START_STALK, MIN_STALK + 6.0, START_STALK)
	change_state(&"stalking")


func on_world_event(event: String) -> bool:
	if event == "cougar_stalk":
		start_stalking()
		return true
	return false


func _keep_active() -> bool:
	return state == &"stalking" or state == &"slink" or state == &"crouch"


## True while Cal is looking straight at it and can see it.
func _seen() -> bool:
	return player_distance() < 75.0 and player_facing_dot() > VIEW_DOT and can_see_player()


# --- Resting and stalking ------------------------------------------------------------

func _enter_resting() -> void:
	halt()
	set_threat(0)
	body.pose = &"lie"
	look_at_player(false)


func _tick_resting(_delta: float) -> void:
	if player_distance() < 35.0:
		change_state(&"stalking")


func _enter_stalking() -> void:
	set_threat(1)
	body.breath_rate = 1.8


func _tick_stalking(delta: float) -> void:
	var p := player_position()
	if p == Vector3.INF:
		halt()
		return
	var d := player_distance()
	if d > ENGAGE_RANGE and state_time > 0.1:
		halt()
		body.pose = &"lie"
		return
	look_at_player()
	if not _birds_signed and d < 70.0:
		_birds_signed = true
		give_sign("birds_silent")
	_snap_timer -= delta
	if _snap_timer <= 0.0 and d < 45.0:
		give_sign("branch_snap", &"snap", 2.0)
		_snap_timer = randf_range(14.0, 24.0)
	if _seen():
		change_state(&"frozen")
		return
	stalk_distance = maxf(MIN_STALK, stalk_distance - delta * 0.6)
	var back := -player_facing()
	var target := p + back * stalk_distance + back.cross(Vector3.UP) * _side * stalk_distance * 0.3
	var to_target := _flat(target - global_position).length()
	var speed := clampf(to_target * 0.7, 0.0, 7.0)
	if to_target < 1.0:
		halt()
		face(p)
	else:
		move_to(target, speed)
	body.pose = &"crouch" if speed < 3.2 else &"stand"
	if d < 13.0 and episode_signs >= ThreatDirector.MIN_SIGNS:
		change_state(&"crouch")


func _enter_frozen() -> void:
	halt()
	body.pose = &"crouch"
	_freeze_for = randf_range(1.2, 2.2)
	stalk_distance = minf(stalk_distance + 4.0, START_STALK)
	if _seen():
		give_sign("glimpse")


func _tick_frozen(_delta: float) -> void:
	face(player_position())
	look_at_player()
	if state_time > _freeze_for:
		change_state(&"crouch" if player_distance() < 14.0 else &"slink")


func _enter_slink() -> void:
	_side = -_side
	var side := to_player().cross(Vector3.UP) * _side
	_slink_to = global_position + side * 12.0 - to_player() * 6.0
	body.pose = &"crouch"


func _tick_slink(_delta: float) -> void:
	move_to(_slink_to, 6.0)
	if (state_time > 1.5 and not _seen()) or state_time > 5.0:
		change_state(&"stalking")


# --- Close in ----------------------------------------------------------------------

func _enter_crouch() -> void:
	halt()
	set_threat(2)
	body.pose = &"crouch"
	body.breath_rate = 3.0
	_turned = 0.0
	_faced = 0.0
	_growled = false
	give_sign("tail_twitch")


func _tick_crouch(delta: float) -> void:
	face(player_position())
	look_at_player()
	if not _growled and state_time > 1.0:
		_growled = true
		give_sign("growl", &"growl")
	var d := player_distance()
	var facing := player_facing_dot()
	if facing > 0.7:
		_faced += delta
		_turned = 0.0
	else:
		_faced = 0.0
		if facing < 0.2 and player_closing_speed() < 0.4:
			_turned += delta * (1.6 if player_closing_speed() < -0.4 else 1.0)
	# Creeps closer while his back is turned.
	if facing < 0.3 and d > 6.0:
		move_to(player_position(), 1.6)
	else:
		halt()
	if _turned > 1.6 and d < 11.0 and may_close_in():
		change_state(&"pounce")
	elif _faced > 8.0:
		stalk_distance = 22.0
		change_state(&"slink")
	elif d > 24.0:
		change_state(&"stalking")


func _enter_pounce() -> void:
	set_threat(3)
	body.pose = &"crouch"
	_leaped = false
	_hit = false
	play(&"scream")


func _tick_pounce(_delta: float) -> void:
	var d := player_distance()
	if _hit:
		halt()
		if state_time > 1.2:
			change_state(&"retreat")
		return
	if not _leaped:
		move_to(player_position(), 11.0)
		if d < 4.5:
			_leaped = true
			body.pose = &"pounce"
			leap(to_player() * 10.0 + Vector3.UP * 3.0, 0.45)
		elif state_time > 2.5:
			change_state(&"crouch")
		return
	if reaches_player(1.9):
		_hit = true
		state_time = 0.0
		catch_player()
	elif not is_leaping() and is_on_floor():
		change_state(&"crouch")


# --- Backing off -------------------------------------------------------------------

func _enter_retreat() -> void:
	set_threat(1)
	halt()
	body.pose = &"hiss"
	_away = -to_player()
	play(&"hiss")


func _enter_flee() -> void:
	set_threat(1)
	body.pose = &"flee"
	_away = -to_player()
	state_time = 1.5
	play(&"growl")


func _tick_retreat(_delta: float) -> void:
	if state_time < 1.4:
		face(player_position())
		look_at_player()
		return
	body.pose = &"flee"
	look_at_player(false)
	move_along(_away, 8.0)
	if player_distance() > 45.0 or state_time > 10.0:
		set_threat(0)
		end_encounter(true)
		change_state(&"gone")


func _enter_gone() -> void:
	set_threat(0)
	set_hidden(true)


func _tick_gone(_delta: float) -> void:
	var p := player_position()
	if state_time > 90.0 and (p == Vector3.INF or _flat(p - home).length() > 140.0):
		global_position = home
		reset_episode()
		change_state(&"resting")


func _exit_gone() -> void:
	set_hidden(false)


# --- Reactions ---------------------------------------------------------------------

func _on_noise(_origin: Vector3, heard: float, sound: StringName) -> void:
	if state in [&"retreat", &"flee", &"gone", &"resting"]:
		return
	if sound == &"gunshot" and heard > 0.15:
		change_state(&"flee")
		return
	if not (sound in [&"shout", &"air_horn", &"bang", &"gunshot"]) or heard < 0.08:
		return
	if player_distance() < 60.0 and (player_facing_dot() > 0.55 or state == &"frozen"):
		# Faced and shouted at: it backs off.
		change_state(&"retreat")
	elif state != &"pounce":
		stalk_distance = minf(stalk_distance + 8.0, START_STALK)
		change_state(&"frozen")


func _on_spray(_origin: Vector3) -> void:
	if state != &"gone":
		change_state(&"flee")
