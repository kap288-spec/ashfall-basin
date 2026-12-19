class_name Wolf
extends Animal
## A wolf of the Ashfall pack. Wolves are atmosphere, not enemies: wary of
## people, they keep KEEP_AWAY meters from Cal and never threaten him.
##
## | State | What it does                                        |
## | roam  | trots between points (the pack's target when in one) |
## | rest  | lies down                                            |
## | howl  | sits and howls (answers Cal's howl)                  |
## | watch | stands and stares at Cal from long range (a glimpse) |
## | flee  | moves off to keep its distance                       |

## Cal's noise reached a pack member: the pack decides what to do.
signal heard_noise(origin: Vector3, heard: float, sound: StringName)

const KEEP_AWAY := 60.0
const WATCH_RANGE := 130.0

var coat: String = "wolf_grey"
## Set by the pack: where to roam, and this wolf's offset from it.
var in_pack: bool = false
var pack_target: Vector3 = Vector3.INF
var pack_offset: Vector3 = Vector3.ZERO
## Whether this wolf's own voice plays when it howls.
var voiced: bool = true

var _target: Vector3 = Vector3.INF
var _howl_delay: float = 0.0
var _howl_for: float = 7.0
var _howled: bool = false
var _flee_from: Vector3 = Vector3.ZERO
var _next_after_howl: StringName = &"rest"


func _init(p_coat: String = "wolf_grey") -> void:
	coat = p_coat
	model = coat
	kind = "wolf"
	walk_speed = 1.5
	run_speed = 9.0
	turn_speed = 4.0
	active_range = 320.0
	photo_names = PackedStringArray(["ashfall_pack"])


func _define_states() -> void:
	add_state(&"roam", _tick_roam, _enter_roam)
	add_state(&"rest", _tick_rest, _enter_rest)
	add_state(&"howl", _tick_howl, _enter_howl)
	add_state(&"watch", _tick_watch, _enter_watch)
	add_state(&"flee", _tick_flee, _enter_flee)


func default_state() -> StringName:
	return &"roam"


func _resolve_state(requested: StringName) -> StringName:
	match requested:
		&"unaware", &"roaming", &"idle":
			return &"roam"
		&"resting":
			return &"rest"
		&"howling":
			return &"howl"
	return super(requested)


## Orders from the pack: howl after `delay` seconds, then `after`.
func command_howl(delay: float, duration: float, after: StringName = &"rest") -> void:
	_howl_delay = delay
	_howl_for = duration
	_next_after_howl = after
	if state != &"flee":
		change_state(&"howl")


## Orders from the pack: go to a state (roam, rest).
func command(next: StringName) -> void:
	if state != &"flee" and state != next:
		change_state(next)


func hear_noise(origin: Vector3, loudness: float, sound: StringName) -> void:
	if in_pack:
		# The pack answers together; Cal's howl carries for kilometers.
		heard_noise.emit(origin, loudness, sound)
		if sound == &"howl" or sound == &"pack_call":
			return
	super(origin, loudness, sound)


func _keep_active() -> bool:
	# A howl must be heard across the valley, even far from Cal.
	return state == &"howl"


func _wary() -> bool:
	var d := player_distance()
	if d < KEEP_AWAY:
		_flee_from = player_position()
		alarmed.emit(_flee_from)
		change_state(&"flee")
		return true
	return false


func _enter_roam() -> void:
	body.pose = &"stand"
	look_at_player(false)
	_target = Vector3.INF


func _tick_roam(_delta: float) -> void:
	if _wary():
		return
	var goal := _target
	if in_pack and pack_target != Vector3.INF:
		goal = pack_target + pack_offset
	elif goal == Vector3.INF or _flat(goal - global_position).length() < 2.0 or state_time > 40.0:
		_target = home + Vector3(randf_range(-60.0, 60.0), 0.0, randf_range(-60.0, 60.0))
		goal = _target
		state_time = 0.0
	var left := _flat(goal - global_position).length()
	if left < 2.0:
		halt()
		body.pose = &"alert" if fmod(_time, 9.0) > 6.0 else &"stand"
	else:
		move_to(goal, 2.6 if left > 12.0 else walk_speed)
	if player_distance() < WATCH_RANGE and can_see_player() and randf() < 0.0005:
		change_state(&"watch")


func _enter_rest() -> void:
	halt()
	body.pose = &"lie"


func _tick_rest(_delta: float) -> void:
	if _wary():
		return
	if not in_pack and state_time > randf_range(40.0, 80.0):
		change_state(&"roam")


func _enter_howl() -> void:
	halt()
	_howled = false
	body.pose = &"sit"


func _tick_howl(_delta: float) -> void:
	if player_distance() < KEEP_AWAY * 0.6 and _wary():
		return
	if not _howled and state_time >= _howl_delay:
		_howled = true
		body.pose = &"howl"
		if voiced:
			play(&"howl", -2.0)
	if state_time > _howl_delay + _howl_for:
		change_state(_next_after_howl)


func _enter_watch() -> void:
	halt()
	body.pose = &"alert"


func _tick_watch(_delta: float) -> void:
	if _wary():
		return
	face(player_position())
	look_at_player()
	if state_time > 6.0:
		change_state(&"roam")


func _enter_flee() -> void:
	body.pose = &"flee"
	look_at_player(false)


func _tick_flee(_delta: float) -> void:
	var p := player_position()
	if p != Vector3.INF:
		_flee_from = p
	move_away_from(_flee_from, 7.0 if player_distance() < KEEP_AWAY * 0.7 else 4.0)
	if player_distance() > KEEP_AWAY + 35.0 or state_time > 20.0:
		change_state(&"roam")


func _on_noise(_origin: Vector3, heard: float, sound: StringName) -> void:
	if sound == &"howl" or sound == &"pack_call":
		if state != &"flee":
			command_howl(randf_range(1.5, 3.0), randf_range(5.0, 8.0), &"roam")
	elif heard > 0.3 and player_distance() < KEEP_AWAY * 1.8:
		_flee_from = player_position()
		change_state(&"flee")
