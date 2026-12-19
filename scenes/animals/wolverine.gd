class_name Wolverine
extends Animal
## The wolverine in the mine's side tunnel, defending a cache: the game's
## one true jump scare, always followed by a real decision.
##
## | State   | Signs                         | Leads to                                 |
## | hidden  | -                             | warning when Cal comes close or provoke()|
## | warning | "hiss", then "growl"          | burst                                    |
## | burst   | bolts out past Cal, knocking  | defend                                   |
## |         | him back (no catch)           |                                          |
## | defend  | "growl" every few seconds     | attack if Cal walks toward it; retreat   |
## |         |                               | if he backs out or holds still           |
## | attack  | contact: Cal is caught        | retreat                                  |
## | retreat | backs into the dark           | gone; the encounter ends well            |

const WAKE_RANGE := 7.0

var _target: Vector3 = Vector3.ZERO
var _knocked: bool = false
var _approach: float = 0.0
var _next_growl: float = 0.0
var _hit: bool = false
var _sign_step: int = 0


func _init() -> void:
	kind = "wolverine"
	model = "wolverine"
	model_scale = 1.15
	is_predator = true
	walk_speed = 1.4
	run_speed = 10.0
	turn_speed = 6.0
	acceleration = 22.0


func _ready() -> void:
	super()
	voice.pitch = 1.45


func _define_states() -> void:
	add_state(&"hidden", _tick_hidden, _enter_hidden)
	add_state(&"warning", _tick_warning, _enter_warning)
	add_state(&"burst", _tick_burst, _enter_burst)
	add_state(&"defend", _tick_defend, _enter_defend)
	add_state(&"attack", _tick_attack, _enter_attack)
	add_state(&"retreat", _tick_retreat, _enter_retreat)
	add_state(&"gone", Callable(), _enter_gone, _exit_gone)


func default_state() -> StringName:
	return &"hidden"


func _resolve_state(requested: StringName) -> StringName:
	if requested in [&"unaware", &"idle", &"resting", &"feeding"]:
		return &"hidden"
	return super(requested)


## Makes it burst out now (the "wolverine_charge" event): it still hisses
## and growls first.
func provoke() -> void:
	if state == &"hidden" or state == &"gone":
		set_hidden(false)
		change_state(&"warning")


func on_world_event(event: String) -> bool:
	if event == "wolverine_charge":
		provoke()
		return true
	return false


func _enter_hidden() -> void:
	halt()
	set_threat(0)
	body.pose = &"lie"
	look_at_player(false)


func _tick_hidden(_delta: float) -> void:
	if player_distance() < WAKE_RANGE:
		change_state(&"warning")


func _enter_warning() -> void:
	halt()
	set_threat(2)
	body.pose = &"hiss"
	body.breath_rate = 5.0
	_sign_step = 0
	give_sign("hiss", &"hiss", 3.0)


func _tick_warning(_delta: float) -> void:
	face(player_position())
	look_at_player()
	if _sign_step == 0 and state_time > 0.8:
		_sign_step = 1
		give_sign("growl", &"growl", 3.0)
	if state_time > 1.6 and may_close_in():
		change_state(&"burst")


func _enter_burst() -> void:
	set_threat(3)
	body.pose = &"charge"
	_knocked = false
	var dir := to_player()
	var side := dir.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	var p := player_position()
	if p == Vector3.INF:
		p = global_position + dir * 4.0
	_target = _flat(p) + side * 1.1 + dir * 6.0
	_target.y = global_position.y
	play(&"growl", 6.0)


func _tick_burst(_delta: float) -> void:
	var left := move_to(_target, run_speed)
	if not _knocked and player_distance() < 1.4:
		_knocked = true
		# Shoved aside as it bolts past.
		knock_player(to_player() * 4.5 + Vector3.UP * 1.2)
	if left < 1.0 or state_time > 3.0:
		change_state(&"defend")


func _enter_defend() -> void:
	halt()
	set_threat(2)
	body.pose = &"hiss"
	_approach = 0.0
	_next_growl = 1.0


func _tick_defend(delta: float) -> void:
	face(player_position())
	look_at_player()
	if state_time >= _next_growl:
		give_sign("growl", &"growl", 2.0)
		_next_growl = state_time + randf_range(1.8, 2.8)
	var d := player_distance()
	if player_closing_speed() > 0.4 and d < 7.0:
		_approach += delta
	else:
		_approach = maxf(_approach - delta, 0.0)
	if _approach > 0.9 and may_close_in():
		change_state(&"attack")
	elif d > 14.0 or state_time > 9.0:
		change_state(&"retreat")


func _enter_attack() -> void:
	set_threat(3)
	body.pose = &"charge"
	_hit = false
	play(&"growl", 6.0)


func _tick_attack(_delta: float) -> void:
	if _hit:
		halt()
		if state_time > 1.0:
			change_state(&"retreat")
		return
	move_to(player_position(), 9.0)
	if reaches_player(1.3):
		_hit = true
		state_time = 0.0
		catch_player()
	elif state_time > 4.0:
		change_state(&"defend")


func _enter_retreat() -> void:
	set_threat(1)
	body.pose = &"stand"
	body.breath_rate = 2.5
	look_at_player(false)


func _tick_retreat(_delta: float) -> void:
	move_away_from(player_position(), 4.0)
	if state_time > 3.0 or player_distance() > 18.0:
		set_threat(0)
		end_encounter(true)
		change_state(&"gone")


func _enter_gone() -> void:
	set_threat(0)
	set_hidden(true)


func _exit_gone() -> void:
	set_hidden(false)


func _on_spray(_origin: Vector3) -> void:
	if state != &"gone" and state != &"hidden":
		change_state(&"retreat")
