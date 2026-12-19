class_name BlackBear
extends Bear
## A black bear: smaller, black, straight-faced. Same warning signs as the
## grizzly, but loud noise (shouting, the air horn, banging pots) drives it
## off: making noise and looking big is the right answer.
##
## The night cabin raid (start_raid): it walks to the cabin door and
## scratches and huffs at it ("scratching", "huff", "door_rattle" signs)
## until Cal makes noise; then it flees and the encounter ends well. If Cal
## never does, it gives up after RAID_TIMEOUT seconds and wanders off.

const RAID_TIMEOUT := 120.0
const SCARE_LEVEL := 0.18

var _door: Vector3 = Vector3.INF
var _raid_spot: Vector3 = Vector3.INF


func _init() -> void:
	super()
	kind = "black_bear"
	model = "black_bear"
	walk_speed = 1.1
	run_speed = 9.5
	charge_speed = 10.5
	notice_range = 30.0
	feeding_notice_range = 34.0
	stress_range = 13.0
	charge_range = 7.0
	contact_range = 1.6
	safe_range = 45.0
	photo_names = PackedStringArray(["bear"])


func _define_states() -> void:
	super()
	add_state(&"raiding", _tick_raiding, _enter_raiding)


func _resolve_state(requested: StringName) -> StringName:
	if requested == &"raid":
		return &"raiding"
	return super(requested)


## Sends the bear to scratch at the cabin door (a point on the door).
func start_raid(door: Vector3) -> void:
	_door = door
	var out := _flat(global_position - door)
	out = out.normalized() if out.length() > 0.3 else Vector3.BACK
	_raid_spot = door + out * 1.1
	set_hidden(false)
	reset_episode()
	_encounter_done = false
	change_state(&"raiding")


func on_world_event(event: String) -> bool:
	if event == "black_bear_raid":
		start_raid(global_position - global_basis.z * 2.0)
		return true
	return super(event)


func _enter_raiding() -> void:
	_engaged = true
	set_threat(2)
	if _door == Vector3.INF:
		_door = global_position - global_basis.z * 1.2
		_raid_spot = global_position
	_next_sign = 0.0
	_sign_step = 0


func _tick_raiding(_delta: float) -> void:
	if move_to(_raid_spot, walk_speed * 1.3) > 0.6 and state_time < 30.0:
		body.pose = &"stand"
		return
	halt()
	face(_door)
	body.pose = &"scratch"
	if state_time >= _next_sign:
		match _sign_step % 3:
			0:
				give_sign("scratching", &"scratch")
			1:
				give_sign("huff", &"huff")
			_:
				give_sign("door_rattle", &"jaw_pop")
		_sign_step += 1
		_next_sign = state_time + randf_range(2.5, 4.0)
	# Cal walked out to it without a sound: it turns on him.
	if player_distance() < charge_range and player_closing_speed() > 0.3:
		change_state(&"stressed")
	elif state_time > RAID_TIMEOUT:
		end_encounter(true)
		change_state(&"retreat")


func _on_noise(origin: Vector3, heard: float, sound: StringName) -> void:
	if sound == &"howl" or sound == &"pack_call":
		return
	if heard >= SCARE_LEVEL and state != &"flee" and state != &"gone" and state != &"attack":
		_flee_from(origin)
		return
	super(origin, heard, sound)


func _flee_from(origin: Vector3) -> void:
	change_state(&"flee")
	var away := _flat(global_position - origin)
	if away.length() > 0.3:
		_flee_dir = away.normalized()
	play(&"huff")
