class_name WolfPack
extends AnimalGroup
## The Ashfall pack: 5 or 6 wolves of mixed coats around their den. They
## rest, roam together and howl, answer Cal's howl, and keep at least
## Wolf.KEEP_AWAY meters from him. Never a threat.
##
## | Pack state | What the wolves do                                    |
## | resting    | lie near the den                                       |
## | roaming    | trot together between points around the den            |
## | howling    | sit and howl as a chorus, then rest                    |
##
## Cal's howl (&"howl") gets an answer 2 to 4 seconds later, with the
## pack's own voices. The &"pack_call" world event (which plays its own pack
## recording) makes them howl silently, so the sound is not doubled.

## The pack started a chorus; `answering` when it answers Cal's howl.
signal howled(answering: bool)

const ROAM_RADIUS := 90.0
const VOICED_WOLVES := 2

var home: Vector3 = Vector3.INF
var _mode_time: float = 0.0
var _mode_length: float = 60.0
var _target: Vector3 = Vector3.INF
var _wolves: Array[Wolf] = []
var _think: float = 0.0


func _init() -> void:
	kind = "wolf_pack"


func _member_state() -> String:
	return "rest"


func _spawn_members() -> void:
	var count := randi_range(5, 6)
	var coats: Array[String] = ["wolf_grey", "wolf_black", "wolf_grey", "wolf_pale", "wolf_grey", "wolf_black"]
	for i in count:
		var wolf := Wolf.new(coats[i])
		wolf.in_pack = true
		wolf.snap_from_above = true
		wolf.name = "Wolf%d" % (i + 1)
		var offset := Vector3(randf_range(-7.0, 7.0), 0.0, randf_range(-7.0, 7.0))
		wolf.pack_offset = offset
		add_member(wolf, offset)
		wolf.heard_noise.connect(_on_wolf_heard)
		wolf.alarmed.connect(_on_alarm)
		_wolves.append(wolf)


func _ready() -> void:
	super()
	if state == &"howling" or state == &"howl":
		howl(true, 1.0)
	else:
		_set_mode(&"roaming" if state == &"roaming" else &"resting")


func _process(delta: float) -> void:
	super(delta)
	if home == Vector3.INF:
		home = global_position
	_mode_time += delta
	_think -= delta
	if _think > 0.0:
		return
	_think = 1.0
	var p := player()
	if state == &"roaming" and p != null and _target != Vector3.INF \
			and flat(p.global_position - _target).length() < Wolf.KEEP_AWAY + 15.0:
		_on_alarm(p.global_position)
	if _mode_time > _mode_length:
		_set_mode(&"roaming" if state != &"roaming" else &"resting")


## Starts a chorus; `voiced` plays the wolves' own howls.
func howl(voiced: bool, delay: float = 0.0) -> void:
	set_state(&"howling")
	_mode_time = 0.0
	_mode_length = 14.0
	var i := 0
	for wolf: Wolf in _alive():
		wolf.voiced = voiced and i < VOICED_WOLVES
		wolf.command_howl(delay + i * randf_range(0.3, 0.8), randf_range(5.0, 8.0), &"rest")
		i += 1
	howled.emit(voiced)


func _set_mode(mode: StringName) -> void:
	set_state(mode)
	_mode_time = 0.0
	if mode == &"roaming":
		_mode_length = randf_range(60.0, 120.0)
		_pick_target(Vector3.INF)
		for wolf: Wolf in _alive():
			wolf.command(&"roam")
	else:
		_mode_length = randf_range(60.0, 150.0)
		for wolf: Wolf in _alive():
			wolf.command(&"rest")


func _pick_target(avoid: Vector3) -> void:
	var base := home if home != Vector3.INF else global_position
	for _try in 8:
		var t := base + Vector3(randf_range(-ROAM_RADIUS, ROAM_RADIUS), 0.0, randf_range(-ROAM_RADIUS, ROAM_RADIUS))
		if avoid == Vector3.INF or flat(t - avoid).length() > Wolf.KEEP_AWAY + 30.0:
			_target = t
			break
	for wolf: Wolf in _alive():
		wolf.pack_target = _target


## A wolf saw Cal too close: the pack moves off together.
func _on_alarm(from: Vector3) -> void:
	var c := center()
	var away := flat(c - from)
	away = away.normalized() if away.length() > 0.5 else Vector3.FORWARD
	_target = c + away * (Wolf.KEEP_AWAY + 50.0)
	set_state(&"roaming")
	_mode_time = 0.0
	_mode_length = 90.0
	for wolf: Wolf in _alive():
		wolf.pack_target = _target
		if wolf.state != &"flee":
			wolf.command(&"roam")


func _on_wolf_heard(origin: Vector3, loudness: float, sound: StringName) -> void:
	if not first_hearing(origin, sound, 6.0):
		return
	if sound == &"howl":
		howl(true, randf_range(2.0, 4.0))
	elif sound == &"pack_call":
		howl(false, 0.3)
	elif loudness > 0.3 and player() != null:
		_on_alarm(origin)


## The pack hears directly (tests, world events).
func hear_noise(origin: Vector3, loudness: float, sound: StringName) -> void:
	_on_wolf_heard(origin, loudness, sound)


func photo_subjects() -> PackedStringArray:
	var names := super()
	names.append("wolf")
	return names


func _alive() -> Array[Wolf]:
	var out: Array[Wolf] = []
	for wolf: Wolf in _wolves:
		if is_instance_valid(wolf):
			out.append(wolf)
	return out
