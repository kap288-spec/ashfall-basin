class_name Moose
extends Animal
## A cow moose in the shallows or on the log crossing (no antlers; set
## `bull` before adding it for a bull). Bigger than a horse, and more
## dangerous than a bear to someone who misreads her.
##
## | State    | Signs                                       | Leads to                          |
## | unaware  | browsing                                    | aware when Cal comes near         |
## | aware    | head up, ears forward, staring              | stressed if he comes closer;      |
## |          |                                             | unaware once he is far            |
## | stressed | "ears_back", "hackles" (raised neck hair),  | charge if he keeps coming or      |
## |          | "lip_lick"                                  | stays close; backing off ends it  |
## | charge   | runs at Cal; contact catches him            | retreat as soon as a tree or rock |
## |          |                                             | blocks her view, or he is far     |
## | retreat  | walks back to her spot                      | unaware                           |
## | flee     | sprayed                                     | retreat                           |

const NOTICE := 50.0
const STRESS := 25.0
const CLOSE := 12.0
const CONTACT := 2.4

var bull: bool = false
var _engaged: bool = false
var _sign_step: int = 0
var _approach: float = 0.0
var _calm: float = 0.0
var _blocked: float = 0.0
var _hit: bool = false
var _wander: Vector3 = Vector3.INF
var _flee_dir: Vector3 = Vector3.FORWARD


func _init() -> void:
	kind = "moose"
	model = "moose_cow"
	walk_speed = 1.1
	run_speed = 11.0
	turn_speed = 2.4
	acceleration = 9.0
	photo_names = PackedStringArray(["cow_moose"])


func _ready() -> void:
	if bull:
		model = "moose"
	super()


func _define_states() -> void:
	add_state(&"unaware", _tick_unaware, _enter_unaware)
	add_state(&"aware", _tick_aware, _enter_aware)
	add_state(&"stressed", _tick_stressed, _enter_stressed)
	add_state(&"charge", _tick_charge, _enter_charge)
	add_state(&"retreat", _tick_retreat, _enter_retreat)
	add_state(&"flee", _tick_flee, _enter_flee)


func _resolve_state(requested: StringName) -> StringName:
	if requested in [&"idle", &"feeding", &"browsing", &"grazing", &"calm"]:
		return &"unaware"
	return super(requested)


func _enter_unaware() -> void:
	set_threat(0)
	look_at_player(false)
	body.pose = &"graze"
	_wander = Vector3.INF


func _tick_unaware(_delta: float) -> void:
	var d := player_distance()
	if d < NOTICE and (can_see_player() or player_speed() > 1.0 or d < STRESS):
		change_state(&"stressed" if d < CLOSE else &"aware")
		return
	if _wander == Vector3.INF or fmod(state_time, 25.0) < 0.02:
		_wander = home + Vector3(randf_range(-8.0, 8.0), 0.0, randf_range(-8.0, 8.0))
	if move_to(_wander, walk_speed * 0.7) > 1.0 and fmod(state_time, 25.0) < 8.0:
		body.pose = &"stand"
	else:
		halt()
		body.pose = &"graze"


func _enter_aware() -> void:
	halt()
	set_threat(1)
	_engaged = true
	_approach = 0.0
	body.pose = &"alert"


func _tick_aware(delta: float) -> void:
	face(player_position())
	look_at_player()
	var d := player_distance()
	_approach = _approach + delta if player_closing_speed() > 0.3 else maxf(_approach - delta, 0.0)
	if d < STRESS or (_approach > 2.0 and d < NOTICE * 0.7):
		change_state(&"stressed")
	elif d > NOTICE + 10.0 or state_time > 30.0:
		_settle()


func _enter_stressed() -> void:
	halt()
	_engaged = true
	set_threat(2)
	_sign_step = 0
	_approach = 0.0
	_calm = 0.0
	body.pose = &"stomp"
	body.breath_rate = 3.5
	give_sign("ears_back", &"grunt")


func _tick_stressed(delta: float) -> void:
	face(player_position())
	look_at_player()
	if _sign_step == 0 and state_time > 1.2:
		_sign_step = 1
		give_sign("hackles")
	elif _sign_step == 1 and state_time > 2.4:
		_sign_step = 2
		give_sign("lip_lick", &"snort")
	var d := player_distance()
	var closing := player_closing_speed()
	_approach = _approach + delta if closing > 0.3 else maxf(_approach - delta * 0.5, 0.0)
	if closing < -0.3 or d > STRESS:
		_calm += delta
	else:
		_calm = maxf(_calm - delta * 0.5, 0.0)
	if may_close_in() and (_approach > 1.0 or (d < CLOSE and state_time > 6.0)):
		change_state(&"charge")
	elif _calm > 3.0 and d > CLOSE:
		# Cal backed off: that ends it.
		_settle()


func _enter_charge() -> void:
	set_threat(3)
	_hit = false
	_blocked = 0.0
	body.pose = &"charge"
	play(&"grunt", 4.0)


func _tick_charge(delta: float) -> void:
	var d := player_distance()
	if _hit:
		halt()
		if state_time > 1.5:
			change_state(&"retreat")
		return
	_blocked = _blocked + delta if not can_see_player() else 0.0
	if _blocked > 0.5 or d > 45.0 or state_time > 9.0:
		# A tree between them, or Cal is gone: she stops.
		end_encounter(true)
		change_state(&"retreat")
		return
	move_to(player_position(), run_speed)
	if reaches_player(CONTACT):
		_hit = true
		state_time = 0.0
		catch_player()


func _enter_retreat() -> void:
	set_threat(1)
	body.pose = &"stand"
	body.breath_rate = 2.0
	look_at_player(false)


func _tick_retreat(_delta: float) -> void:
	if move_to(home, walk_speed) < 2.0 or state_time > 25.0:
		_settle()
	elif player_distance() < CLOSE and state_time > 3.0:
		change_state(&"stressed")


func _enter_flee() -> void:
	set_threat(1)
	body.pose = &"flee"
	_flee_dir = -to_player()


func _tick_flee(_delta: float) -> void:
	move_along(_flee_dir, 8.0)
	if state_time > 5.0:
		end_encounter(true)
		change_state(&"retreat")


func _settle() -> void:
	if _engaged:
		end_encounter(true)
	_engaged = false
	reset_episode()
	change_state(&"unaware")


func _on_noise(_origin: Vector3, heard: float, sound: StringName) -> void:
	if state == &"unaware" and heard > 0.2 and sound != &"pack_call":
		change_state(&"aware")


func _on_spray(_origin: Vector3) -> void:
	if state != &"flee":
		change_state(&"flee")
