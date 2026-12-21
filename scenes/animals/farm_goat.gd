class_name FarmGoat
extends Animal
## One of June's farm goats (JuneGoats), on the mountain goat's baked body
## in a look of its own (FarmGoatLook). Tame: it never threatens Cal, gives
## no warning signs and never reaches ThreatDirector, and it never leaves its
## pen (GoatPen): every place it heads for is inside the fence, and a goat
## pushed against the fence is put back inside.
##
## | State   | What it does                                       | Leads to                          |
## | graze   | head down cropping grass, at the manger or trough; | wander, or rest; watch when Cal   |
## |         | now and then lifts its head to chew                | comes to the fence                |
## | wander  | ambles to another spot in the pen                  | graze, or rest when it gets there |
## | rest    | lies down (in the shed at night) and chews         | graze                             |
## | watch   | Cal near the fence: looks up at them; the curious  | graze once they have moved off    |
## |         | ones come to the fence nearest them and bleat      |                                   |
## | scatter | Cal ran at the fence, shouted or made a racket:    | watch, from the far side          |
## |         | trots off across the pen with the others           |                                   |

## Cal within this of the fence gets looked at.
const WATCH_RANGE := 9.0
## Cal running at the fence from within this scatters the goats.
const SCATTER_RANGE := 9.0
## Cal this far from the fence is gone: back to grazing.
const LEAVE_RANGE := 14.0
## Bleats only while Cal could hear them.
const BLEAT_RANGE := 90.0
## A bleat's level (dB): farm goats are background, not a call to answer.
const BLEAT_DB := -9.0
## Lying down or getting up, in rig.lie per second.
const LIE_SPEED := 0.75

## The look (FarmGoatLook): coat, horns, ears, kid, size.
var look: Dictionary = {}
var pen: GoatPen
var herd: JuneGoats
## Where JuneGoats put it in the pen.
var in_pen_spot: Vector3 = Vector3.INF
var rig: FarmGoatRig
## How likely it comes over to the fence to see Cal (0..1).
var curiosity: float = 0.5
var kid: bool = false

var _goal: Vector3 = Vector3.INF
var _goal_face: Vector3 = Vector3.INF
var _then: StringName = &"graze"
var _timer: float = 0.0
var _phase: float = 0.0
var _bleat_in: float = 0.0
var _lie_target: float = 0.0
var _lie: float = 0.0
var _alarm_from: Vector3 = Vector3.ZERO
var _comes: bool = false
var _seen_cal_at: Vector3 = Vector3.INF
var _along: float = 0.0
var _away: float = 0.0


func _init(p_look: Dictionary = {}) -> void:
	look = p_look
	kind = "farm_goat"
	model = FarmGoatLook.MODEL
	kid = bool(look.get("kid", false))
	model_scale = float(look.get("size", 0.85))
	walk_speed = 0.75 if kid else 0.6
	run_speed = 2.8 if kid else 2.4
	turn_speed = 2.6
	acceleration = 5.0
	active_range = 90.0
	photo_names = PackedStringArray(["goat"])
	curiosity = float(look.get("curiosity", 0.85 if kid else randf_range(0.35, 0.85)))
	_phase = randf() * 30.0
	_bleat_in = randf_range(15.0, 60.0)


func _ready() -> void:
	super()
	if body is BakedAnimalBody:
		rig = FarmGoatLook.apply(body as BakedAnimalBody, look)
	if voice and kid:
		voice.pitch = 1.35


## Tame: ThreatDirector never hears of it (no threat level, no signs).
func _enter_tree() -> void:
	pass


func _exit_tree() -> void:
	pass


func photo_subjects() -> PackedStringArray:
	return PackedStringArray(["goat", "farm_goat"])


func default_state() -> StringName:
	return &"graze"


func _resolve_state(requested: StringName) -> StringName:
	return requested if requested in [&"graze", &"wander", &"rest", &"watch"] else &"graze"


func _define_states() -> void:
	add_state(&"graze", _tick_graze, _enter_graze)
	add_state(&"wander", _tick_wander, _enter_wander)
	add_state(&"rest", _tick_rest, _enter_rest, func() -> void: _lie_target = 0.0)
	add_state(&"watch", _tick_watch, _enter_watch)
	add_state(&"scatter", _tick_scatter, _enter_scatter)


## Another goat took fright at `from` (see JuneGoats).
func alarm(from: Vector3) -> void:
	if state != &"scatter":
		_alarm_from = from
		change_state(&"scatter")


## Lying down, 0..1 (1 lying).
func lying() -> float:
	return _lie


# --- States ---------------------------------------------------------------------

func _enter_graze() -> void:
	halt()
	look_at_player(false)
	face(_goal_face)
	_timer = randf_range(6.0, 16.0)
	body.pose = &"graze"


func _tick_graze(delta: float) -> void:
	if _check_cal():
		return
	_timer -= delta
	# Now and then the head comes up to chew and look about.
	body.pose = &"stand" if fmod(_time + _phase, 19.0) > 16.0 else &"graze"
	if _timer <= 0.0:
		_goal_face = Vector3.INF
		face(Vector3.INF)
		_next_activity()


## Picks what to do next: lie down (mostly in the shed at night), drink, eat
## hay or amble to fresh grass.
func _next_activity() -> void:
	if pen == null:
		_head_for(home + Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0)), &"graze")
		return
	var night := _is_night()
	var r := randf()
	var rest := 0.6 if night else 0.15
	if r < rest:
		_head_for(pen.shed_spot() if night or randf() < 0.3 else pen.spot_near(global_position, 3.0), &"rest")
	elif r < rest + 0.12:
		var spot := pen.trough_spot()
		_head_for(spot[0], &"graze", spot[1])
	elif r < rest + 0.32:
		var spot := pen.manger_spot()
		_head_for(spot[0], &"graze", spot[1])
	else:
		_head_for(pen.spot_near(global_position, 5.0), &"graze")


func _head_for(spot: Vector3, then: StringName, facing: Vector3 = Vector3.INF) -> void:
	_goal = spot
	_then = then
	_goal_face = facing
	change_state(&"wander")


func _enter_wander() -> void:
	look_at_player(false)
	face(Vector3.INF)
	body.pose = &"stand"


func _tick_wander(_delta: float) -> void:
	if _check_cal():
		return
	var step := pen.waypoint(global_position, _goal) if pen else _goal
	move_to(step, walk_speed)
	body.pose = &"stand"
	if _flat(_goal - global_position).length() < 0.4 or state_time > 30.0:
		halt()
		change_state(_then)


func _enter_rest() -> void:
	halt()
	face(Vector3.INF)
	body.pose = &"stand"
	_lie_target = 1.0
	_timer = randf_range(30.0, 80.0) * (2.5 if _is_night() else 1.0)


func _tick_rest(delta: float) -> void:
	halt()
	if _startled():
		return
	look_at_player(_lie > 0.8 and _cal_from_fence() < WATCH_RANGE)
	_timer -= delta
	if _timer <= 0.0:
		_lie_target = 0.0
		if _lie < 0.02:
			change_state(&"graze")


func _enter_watch() -> void:
	look_at_player()
	body.pose = &"alert"
	_comes = randf() < curiosity
	_seen_cal_at = Vector3.INF
	_along = randf_range(-1.8, 1.8)
	_away = 0.0


func _tick_watch(delta: float) -> void:
	if _startled():
		return
	var cal := player_position()
	var d := _cal_from_fence()
	look_at_player()
	if cal == Vector3.INF or d > LEAVE_RANGE:
		halt()
		_away += delta
		if _away > 3.0:
			change_state(&"graze")
		return
	_away = 0.0
	if not _comes or pen == null:
		halt()
		face(cal)
		# The shy ones keep an eye on Cal between mouthfuls.
		body.pose = &"alert" if fmod(state_time + _phase, 12.0) < 5.0 else &"graze"
		return
	if _seen_cal_at == Vector3.INF or _flat(cal - _seen_cal_at).length() > 1.5:
		_seen_cal_at = cal
		_goal = pen.fence_spot(cal, _along)
	if _flat(_goal - global_position).length() > 0.35:
		move_to(pen.waypoint(global_position, _goal), walk_speed * 1.4)
		body.pose = &"stand"
	else:
		halt()
		face(cal)
		body.pose = &"alert" if fmod(state_time + _phase, 9.0) < 7.0 else &"stand"


func _enter_scatter() -> void:
	look_at_player(false)
	face(Vector3.INF)
	_lie_target = 0.0
	var away := _flat(global_position - _alarm_from)
	away = away.normalized() if away.length() > 0.2 else -global_basis.z
	away = away.rotated(Vector3.UP, randf_range(-0.5, 0.5))
	var target := global_position + away * randf_range(5.0, 8.0)
	_goal = pen.clamp_inside(target) if pen else target
	_timer = randf_range(2.5, 4.0)
	if herd == null or herd.may_bleat():
		bleat()


func _tick_scatter(_delta: float) -> void:
	if _lie > 0.3:
		halt()
		return
	body.pose = &"flee"
	var left := move_to(_goal, run_speed)
	if left < 0.5 or state_time > _timer + 2.0:
		halt()
		change_state(&"watch")


# --- Cal ----------------------------------------------------------------------------

## Reacts to Cal; true when it changed state.
func _check_cal() -> bool:
	if _startled():
		return true
	if _cal_from_fence() < WATCH_RANGE and player_speed() < 3.0:
		change_state(&"watch")
		return true
	return false


## Cal is running at the fence: the goat (and the herd) scatter.
func _startled() -> bool:
	if not player_running():
		return false
	var d := _cal_from_fence()
	if d > SCATTER_RANGE or (player_closing_speed() < 1.5 and d > 2.0):
		return false
	_startle(player_position())
	return true


func _startle(from: Vector3) -> void:
	_alarm_from = from
	alarmed.emit(from)
	if state != &"scatter":
		change_state(&"scatter")


func _cal_from_fence() -> float:
	var p := player_position()
	if p == Vector3.INF:
		return INF
	return pen.distance_outside(p) if pen else player_distance()


func _on_noise(origin: Vector3, heard: float, _sound: StringName) -> void:
	if heard > 0.08 and state != &"scatter":
		_startle(origin)


func _on_spray(origin: Vector3) -> void:
	_startle(origin)


# --- Every tick -----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	super(delta)
	if not _active or not _placed or _hidden:
		return
	_keep_in_pen()
	var speed := LIE_SPEED * (3.0 if state == &"scatter" else 1.0)
	_lie = move_toward(_lie, _lie_target, speed * delta)
	if rig:
		rig.lie = smoothstep(0.0, 1.0, _lie)
	_tick_bleat(delta)


## Never outside the fence: a goat shoved against it goes back inside.
func _keep_in_pen() -> void:
	if pen == null or pen.contains(global_position, 0.2):
		return
	var inside := pen.clamp_inside(global_position, 0.3)
	global_position = Vector3(inside.x, global_position.y, inside.z)
	velocity.x = 0.0
	velocity.z = 0.0


func _tick_bleat(delta: float) -> void:
	if player_distance() > BLEAT_RANGE:
		return
	_bleat_in -= delta * (1.6 if state == &"watch" and _comes else 1.0)
	if _bleat_in > 0.0:
		return
	_bleat_in = randf_range(45.0, 120.0)
	if herd == null or herd.may_bleat():
		bleat()


## Bleats, mouth open: a goat recording from audio/animals/ (a kid's own when
## there is one), otherwise GoatBleat's made-up voice.
func bleat() -> void:
	var length := 0.9
	var recorded := kid and play(&"bleat_kid", BLEAT_DB)
	if not recorded:
		recorded = play(&"bleat", BLEAT_DB)
	if not recorded and voice:
		var stream := GoatBleat.pick(kid)
		voice.stream = stream
		voice.unit_size = 3.0
		voice.max_distance = 70.0
		voice.volume_db = BLEAT_DB
		voice.pitch_scale = randf_range(0.94, 1.06)
		if voice.is_inside_tree():
			voice.play()
		length = stream.get_length()
	elif voice and voice.stream:
		length = voice.stream.get_length()
	if rig:
		rig.open_mouth(length)


func _is_night() -> bool:
	var hour := TimeOfDay.hour
	return hour < 5.5 or hour > 21.0
