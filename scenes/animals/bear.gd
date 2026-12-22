class_name Bear
extends Animal
## Bears, following the design doc's M-31 state table.
##
## | State        | Signs                                   | Leads to                          |
## | unaware      | "smell" when Cal first comes within 70 m | aware on noticing Cal             |
## | feeding      | head down at the bait; "smell" too       | aware (notices from further off)  |
## | aware        | stands up ("bear_stands"), sniffs,       | stressed if Cal comes closer or   |
## |              | swings its head ("sniff")                | runs; settles if he backs away    |
## | stressed     | "huff", "jaw_pop", "ground_swat"         | bluff_charge if Cal stays close;  |
## |              |                                          | chase if he sprints off; calms    |
## |              |                                          | if he backs away or holds still   |
## | bluff_charge | charges and stops short                  | retreat if Cal stands firm;       |
## |              |                                          | attack if he runs                 |
## | attack       | contact: Cal is caught                   | retreat                           |
## | chase        | Cal sprinted: the bear runs him down     | attack, or a bluff if he stops    |
## | retreat      | walks off                                | the encounter ends, Cal unhurt    |
## | flee         | sprayed: runs away                       | gone                              |
##
## Sprayed, or sent off (the "bear_moves_off" world event, stay_away()), it
## stays gone for the day instead of coming back to its bait or range.
##
## Charges, chases and attacks wait for may_close_in(): two signs first.
## The encounter also ends well when Cal detours around an unaware bear.

const SMELL_RANGE := 70.0
const AVOIDED_RANGE := 120.0

var notice_range: float = 40.0
var feeding_notice_range: float = 48.0
var stress_range: float = 22.0
var charge_range: float = 12.0
var contact_range: float = 1.9
var safe_range: float = 55.0
var charge_speed: float = 12.0
var noise_alert: float = 0.12

var _bluffs: int = 0
var _stop_at: float = 4.0
var _stopped: bool = false
var _stop_time: float = 0.0
var _calm: float = 0.0
var _approach: float = 0.0
var _hold: float = 0.0
var _engaged: bool = false
var _met: bool = false
var _smelled: bool = false
var _next_sign: float = 0.0
var _sign_step: int = 0
var _talked_at: float = -100.0
var _wander: Vector3 = Vector3.INF
var _pause: float = 0.0
var _flee_dir: Vector3 = Vector3.FORWARD
var _hit: bool = false
var _stays_gone: bool = false


func _init() -> void:
	is_predator = true
	turn_speed = 2.6
	acceleration = 10.0


func _define_states() -> void:
	add_state(&"unaware", _tick_unaware, _enter_calm)
	add_state(&"feeding", _tick_feeding, _enter_calm)
	add_state(&"aware", _tick_aware, _enter_aware)
	add_state(&"stressed", _tick_stressed, _enter_stressed, _exit_stressed)
	add_state(&"bluff_charge", _tick_bluff, _enter_bluff)
	add_state(&"attack", _tick_attack, _enter_attack)
	add_state(&"chase", _tick_chase, _enter_chase)
	add_state(&"retreat", _tick_retreat, _enter_retreat)
	add_state(&"flee", _tick_flee, _enter_flee)
	add_state(&"gone", _tick_gone, _enter_gone, _exit_gone)


func _resolve_state(requested: StringName) -> StringName:
	match requested:
		&"idle", &"wandering", &"foraging", &"calm":
			return &"unaware"
		&"eating", &"guarding":
			return &"feeding"
	return super(requested)


func on_world_event(event: String) -> bool:
	if event == "rook_draws_bear":
		change_state(&"retreat")
		return true
	if event == "bear_moves_off":
		if state == &"flee" or state == &"gone":
			_stays_gone = true
			return true
		# Walks off into the trees and doesn't come back today.
		_stays_gone = true
		change_state(&"retreat")
		return true
	return false


## Gone for the rest of the day at once (a save restored after it was
## sprayed or sent off).
func stay_away() -> void:
	_stays_gone = true
	if state != &"gone":
		change_state(&"gone")


func stays_away() -> bool:
	return _stays_gone


# --- Calm -------------------------------------------------------------------------

func _enter_calm() -> void:
	set_threat(0)
	body.breath_rate = 1.6
	look_at_player(false)
	_wander = Vector3.INF
	_pause = randf_range(2.0, 6.0)


func _tick_unaware(delta: float) -> void:
	if _watch_for_cal():
		return
	_pause -= delta
	if _wander == Vector3.INF or move_to(_wander, walk_speed) < 1.0 or state_time > 40.0:
		halt()
		body.pose = &"feed"
		if _pause <= 0.0:
			_wander = home + Vector3(randf_range(-22.0, 22.0), 0.0, randf_range(-22.0, 22.0))
			_pause = randf_range(4.0, 10.0)
			state_time = 0.0
	else:
		body.pose = &"stand"


func _tick_feeding(_delta: float) -> void:
	if _watch_for_cal():
		return
	if move_to(home, walk_speed) > 2.5:
		body.pose = &"stand"
		return
	halt()
	# Head down at the bait; now and then it lifts its head and looks round.
	var cycle := fmod(state_time, 11.0)
	body.pose = &"alert" if cycle > 8.5 else &"feed"
	look_at_player(cycle > 8.5 and player_distance() < 80.0)


## Smell sign, noticing Cal, and ending the encounter if he detoured.
func _watch_for_cal() -> bool:
	var d := player_distance()
	if d < SMELL_RANGE:
		_met = true
		if not _smelled:
			_smelled = true
			give_sign("smell")
	if _met and d > AVOIDED_RANGE:
		# Cal detoured, or backed off after it noticed him and it went back
		# to what it was doing: either way the encounter is over.
		end_encounter(true)
	if not _notices(d):
		return false
	if d < charge_range:
		change_state(&"stressed")
	else:
		change_state(&"aware")
	return true


func _notices(d: float) -> bool:
	var r := feeding_notice_range if state == &"feeding" else notice_range
	if d > r * 1.6:
		return false
	if d < r * 0.45:
		return true
	if player_running() and d < r * 1.5:
		return true
	return d < r and (can_see_player() or player_speed() > 1.0)


# --- Aware: stands, sniffs, swings its head ---------------------------------------

func _enter_aware() -> void:
	halt()
	_engaged = true
	_approach = 0.0
	set_threat(1)
	body.pose = &"rear"
	give_sign("bear_stands", &"sniff", -4.0)
	_sign_step = 0


func _tick_aware(delta: float) -> void:
	face(player_position())
	look_at_player()
	if _sign_step == 0 and state_time > 1.3:
		_sign_step = 1
		give_sign("sniff", &"huff", -8.0)
	if state_time > 3.4:
		body.pose = &"sniff"
	var d := player_distance()
	_approach = _approach + delta if player_closing_speed() > 0.5 else maxf(_approach - delta, 0.0)
	if player_running() and d < notice_range * 1.5:
		change_state(&"chase" if may_close_in() and player_closing_speed() < -1.0 else &"stressed")
	elif d < stress_range or (_approach > 1.5 and d < notice_range * 0.8):
		change_state(&"stressed")
	elif d > safe_range:
		_settle()
	elif d > stress_range * 1.4 and player_speed() < 0.6 and (state_time > 14.0 or (_time - _talked_at < 3.0 and state_time > 6.0)):
		# Cal stands still at a distance (or talks calmly): it goes back to
		# what it was doing, still keeping an eye on him.
		change_state(_home_state())


# --- Stressed: huffs, pops its jaw, swats the ground ------------------------------

func _enter_stressed() -> void:
	halt()
	_engaged = true
	_calm = 0.0
	_approach = 0.0
	_hold = 0.0
	set_threat(2)
	body.pose = &"huff"
	body.breath_rate = 4.5
	give_sign("huff", &"huff")
	_next_sign = 0.6 if episode_signs < ThreatDirector.MIN_SIGNS else randf_range(1.5, 2.2)
	_sign_step = 0


func _exit_stressed() -> void:
	body.breath_rate = 2.4


func _tick_stressed(delta: float) -> void:
	face(player_position())
	look_at_player()
	if state_time >= _next_sign:
		_sign_step += 1
		match _sign_step % 3:
			1:
				give_sign("jaw_pop", &"jaw_pop")
			2:
				give_sign("ground_swat", &"swat")
			_:
				give_sign("huff", &"huff")
		_next_sign = state_time + randf_range(1.5, 2.4)
	var d := player_distance()
	var closing := player_closing_speed()
	if player_running() and closing < -1.0 and may_close_in():
		change_state(&"chase")
		return
	if d < contact_range * 2.2 and may_close_in():
		change_state(&"attack")
		return
	if d < charge_range:
		_hold += delta
		_approach = _approach + delta if closing > 0.3 else maxf(_approach - delta * 0.5, 0.0)
		if may_close_in() and (_approach > 0.8 or _hold > 7.0):
			change_state(&"attack" if _bluffs >= 2 else &"bluff_charge")
			return
	else:
		_hold = maxf(_hold - delta, 0.0)
	# Backing away slowly, or holding still and talking, calms it.
	var talking := _time - _talked_at < 3.0
	if closing < -0.2 or (player_speed() < 0.5 and (d > charge_range or talking)):
		_calm += delta * (1.6 if talking else 1.0)
	else:
		_calm = maxf(_calm - delta, 0.0)
	if _calm > 6.0 or d > stress_range + 10.0:
		change_state(&"aware")


# --- Bluff charge, attack, chase ------------------------------------------------------

func _enter_bluff() -> void:
	set_threat(3)
	_bluffs += 1
	_stopped = false
	_stop_at = randf_range(3.0, 6.0)
	body.pose = &"charge"
	play(&"roar")


func _tick_bluff(_delta: float) -> void:
	var d := player_distance()
	look_at_player()
	if not _stopped:
		if state_time < 0.25:
			halt()
			face(player_position())
			return
		move_to(player_position(), charge_speed)
		if player_running() and player_closing_speed() < -1.5:
			change_state(&"attack")
			return
		if d <= _stop_at or state_time > 6.0:
			_stopped = true
			_stop_time = state_time
			halt()
			body.pose = &"huff"
			play(&"huff")
		return
	face(player_position())
	if player_running() and player_closing_speed() < -1.5:
		change_state(&"chase")
	elif state_time - _stop_time > 1.8:
		change_state(&"retreat")


func _enter_attack() -> void:
	set_threat(3)
	_hit = false
	body.pose = &"charge"
	play(&"roar")


func _tick_attack(_delta: float) -> void:
	var d := player_distance()
	if _hit:
		halt()
		if state_time > 1.5:
			change_state(&"retreat")
		return
	look_at_player()
	move_to(player_position(), charge_speed)
	if reaches_player(contact_range):
		_hit = true
		state_time = 0.0
		halt()
		body.pose = &"swipe"
		play(&"growl")
		catch_player()
	elif state_time > 8.0:
		change_state(&"stressed")


func _enter_chase() -> void:
	set_threat(3)
	body.pose = &"charge"
	play(&"roar")


func _tick_chase(_delta: float) -> void:
	var d := player_distance()
	look_at_player()
	move_to(player_position(), charge_speed * 1.05)
	if d < contact_range:
		change_state(&"attack")
	elif player_speed() < 0.8 and state_time > 0.8 and d > 3.0:
		# Cal stopped and stood his ground: the charge stops short.
		change_state(&"bluff_charge")
	elif d > 70.0:
		change_state(&"stressed")


# --- Retreat, flee, gone ---------------------------------------------------------

func _enter_retreat() -> void:
	set_threat(1)
	body.pose = &"stand"
	body.breath_rate = 2.4
	look_at_player(false)


func _tick_retreat(_delta: float) -> void:
	var d := player_distance()
	move_away_from(player_position(), walk_speed * 1.7)
	# Leaving for good, it walks on until well out of sight.
	var far := 70.0 if _stays_gone else 30.0
	var limit := 40.0 if _stays_gone else 12.0
	if d < charge_range and player_closing_speed() > 0.5 and state_time > 2.0:
		change_state(&"stressed")
	elif d > far or state_time > limit:
		_settle()


func _enter_flee() -> void:
	set_threat(1)
	body.pose = &"flee"
	_flee_dir = -to_player()
	play(&"roar")


func _tick_flee(_delta: float) -> void:
	move_along(_flee_dir, run_speed)
	if state_time > 3.0:
		set_threat(0)
		end_encounter(true)
	if player_distance() > 90.0 or state_time > 15.0:
		change_state(&"gone")


func _enter_gone() -> void:
	set_threat(0)
	set_hidden(true)


func _tick_gone(_delta: float) -> void:
	if _stays_gone:
		return
	# Back to its bait or range once Cal has gone.
	var p := player_position()
	if state_time > 60.0 and (p == Vector3.INF or _flat(p - home).length() > 100.0):
		global_position = home
		_engaged = false
		_met = false
		_smelled = false
		_bluffs = 0
		reset_episode()
		change_state(_home_state())


func _exit_gone() -> void:
	set_hidden(false)


## The episode is over with Cal unhurt: back to calm.
func _settle() -> void:
	if _engaged:
		end_encounter(true)
	_engaged = false
	_bluffs = 0
	reset_episode()
	change_state(&"gone" if _stays_gone else _home_state())


func _home_state() -> StringName:
	return &"feeding" if calm_state() == &"feeding" else &"unaware"


# --- Reactions -------------------------------------------------------------------

func _on_noise(_origin: Vector3, heard: float, sound: StringName) -> void:
	if sound == &"howl" or sound == &"pack_call":
		return
	match state:
		&"unaware", &"feeding":
			if heard > noise_alert:
				# Warned early: no surprise, the bear stands and looks.
				change_state(&"aware")
		&"aware", &"stressed", &"retreat":
			_talked_at = _time


func _on_spray(_origin: Vector3) -> void:
	if state == &"flee" or state == &"gone":
		return
	_stays_gone = true
	change_state(&"flee")
