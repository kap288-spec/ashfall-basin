class_name Animal
extends CharacterBody3D
## The base every animal extends: a state machine (enter, tick and exit per
## state, with `state_time` for timers), senses for Cal (distance, which way
## he faces, how fast he moves, line of sight), ground movement through an
## AnimalMotor (gravity, steering around trees and rocks, no navmesh), a
## procedurally animated AnimalBody and a positional AnimalVoice.
##
## Fair scares: a threat gives its warning signs through give_sign(), which
## reports each one to ThreatDirector, and may only close in on Cal once
## may_close_in() holds (two signs this episode, the second at least
## MIN_SIGN_GAP seconds ago). report its level with set_threat().
##
## Co-op: the host's game runs every animal and reacts to whichever player
## is nearest. On a crew member's game each animal is a `puppet`: no mind
## of its own, it shows what the host's game sends (apply_sync) and passes
## spray that hits it to the host's game.
## Far from Cal (beyond `active_range`) an animal freezes: no physics, no
## animation, no thinking. Animals are placed by the game at a named place's
## ground position; on the first physics frame they settle onto the ground
## and remember it as `home`.

## The state machine entered a new state.
signal state_changed(state: StringName)
## The encounter is over; `survived` is true when Cal is unhurt.
signal encounter_ended(encounter: String, survived: bool)
## It reached and hurt Cal; the game fades out and restores a checkpoint.
signal player_caught(animal: Animal)
## It knocked Cal back without catching him (a goat's butt, the wolverine
## bolting past). The push is already applied to Cal's velocity.
signal player_knocked(animal: Animal, impulse: Vector3)
## A warning sign was given (also reported to ThreatDirector).
signal sign_shown(sign_kind: String)
## Something frightened it; herds and packs pass the alarm on.
signal alarmed(from: Vector3)
## Bear spray reached it (before it reacts).
signal sprayed

const PHYSICS_RANGE := 150.0
## An air horn (loudness 1) is heard out to this distance; quieter sounds
## carry proportionally less far.
const HEARING_RANGE := 170.0
const MIN_SIGN_GAP := 0.75
const LOD_INTERVAL := 0.5

var kind: String = ""
var id: String = ""
var encounter: String = ""
var state: StringName = &""
## Seconds since the current state was entered.
var state_time: float = 0.0
## Where the animal was placed (its den, bait pile, wallow...).
var home: Vector3 = Vector3.ZERO
var body: AnimalBody
var voice: AnimalVoice
var motor: AnimalMotor = AnimalMotor.new(self)
## Every warning sign this animal gave, in order.
var signs_log: PackedStringArray = PackedStringArray()
## Signs given since the animal last calmed down.
var episode_signs: int = 0

# Tuning, set by each kind in _init().
var model: String = ""
var model_scale: float = 1.0
var walk_speed: float = 1.2
var run_speed: float = 8.0
## Turning speed in radians per second.
var turn_speed: float = 3.0
var acceleration: float = 8.0
var active_range: float = PHYSICS_RANGE
var is_predator: bool = false
## Extra names for photo triggers besides kind and id.
var photo_names: PackedStringArray = PackedStringArray()
## Settle onto the ground from high above when first placed (herd members
## that stand at an offset from their group's place).
var snap_from_above: bool = false
## Co-op, on a crew member's game: shows the host's animal (see apply_sync).
var puppet: bool = false
## Co-op: how both games name this animal (its path in the game scene).
var sync_key: String = ""

var _states: Dictionary = {}
var _requested_state: StringName = &""
var _active: bool = true
var _lod_timer: float = 0.0
var _placed: bool = false
var _time: float = 0.0
var _warned_at: float = -100.0
var _caught: bool = false
var _encounter_done: bool = false
var _threat_level: int = 0
var _player: Node3D
var _player_seek: float = 0.0
var _player_prev: Vector3 = Vector3.ZERO
var _player_has_prev: bool = false
var _player_vel: Vector3 = Vector3.ZERO
var _los: bool = false
var _los_timer: float = 0.0
var _tilt: Basis = Basis.IDENTITY
var _hidden: bool = false
var _sync_at: Vector3 = Vector3.ZERO
var _sync_yaw: float = 0.0
var _have_sync: bool = false


## Call before add_child or right after. start_state is a state name from
## the design doc (unaware, feeding, stalking, howling...); unknown names
## fall back to the kind's default.
func setup(p_kind: String, p_id: String, start_state: String, p_encounter: String) -> void:
	if p_kind != "":
		kind = p_kind
	id = p_id if p_id != "" else kind
	encounter = p_encounter
	_requested_state = StringName(start_state)
	if voice:
		voice.kind = kind
	if is_inside_tree() and state != &"":
		change_state(_resolve_state(_requested_state))


func _ready() -> void:
	puppet = Coop.is_client()
	if id == "":
		id = kind
	add_to_group(&"animal")
	if is_predator:
		add_to_group(&"predator")
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(52.0)
	safe_margin = 0.02
	_build_body()
	_ensure_states()
	change_state(_resolve_state(_requested_state))


func _enter_tree() -> void:
	ThreatDirector.register(self)


func _exit_tree() -> void:
	ThreatDirector.unregister(self)


## Reacts to a noise Cal made: &"air_horn" (1.0), &"shout" (0.6), &"howl"
## (Cal howling, 0.7), &"gunshot" (1.0), &"bang" (pots, 0.8). Loudness falls
## off with distance. &"pack_call" (loudness 0) is the world event that
## makes the wolves howl, heard at any range.
func hear_noise(origin: Vector3, loudness: float, sound: StringName) -> void:
	if _hidden or puppet:
		# A puppet's noises reach the host's animal from the crew's game.
		return
	var heard := 1.0
	if sound != &"pack_call":
		var d := _flat(origin - global_position).length()
		heard = loudness * clampf(1.0 - d / (HEARING_RANGE * maxf(loudness, 0.05)), 0.0, 1.0)
		if heard <= 0.0:
			return
	_on_noise(origin, heard, sound)


## The bear spray cloud reached the animal.
func hit_by_spray(origin: Vector3) -> void:
	if _hidden or global_position.distance_to(origin) > 11.0:
		return
	if puppet:
		Coop.send("animal_spray", [key(), origin], 1)
		return
	sprayed.emit()
	_on_spray(origin)


## Names for photo triggers, e.g. ["grizzly", "m31"].
func photo_subjects() -> PackedStringArray:
	var names := PackedStringArray([kind])
	if id != "" and id != kind:
		names.append(id)
	names.append_array(photo_names)
	return names


## Forces the animal back to a calm state, ready for its encounter again
## (used after a checkpoint restore).
func calm_down() -> void:
	_caught = false
	_encounter_done = false
	reset_episode()
	set_threat(0)
	velocity = Vector3.ZERO
	motor.leap_time = 0.0
	set_hidden(false)
	if voice:
		voice.stop_loop()
	change_state(_resolve_state(calm_state()))


## Another member of its herd or pack took fright at `from`.
func alarm(_from: Vector3) -> void:
	pass


## A story world event reached this animal; returns true if it reacted.
## Kinds override this (the cougar starts stalking on "cougar_stalk").
func on_world_event(_event: String) -> bool:
	return false


# --- State machine ---------------------------------------------------------------

## Registers a state: `tick` runs every physics frame (with delta), `enter`
## and `exit` once.
func add_state(state_name: StringName, tick: Callable, enter: Callable = Callable(),
		exit: Callable = Callable()) -> void:
	_states[state_name] = [enter, tick, exit]


func has_state(state_name: StringName) -> bool:
	_ensure_states()
	return _states.has(state_name)


## Leaves the current state and enters `next`.
func change_state(next: StringName) -> void:
	if puppet:
		return
	_ensure_states()
	if not _states.has(next):
		push_warning("%s: no state %s" % [kind, next])
		return
	if state != &"" and _states.has(state):
		var exit: Callable = _states[state][2]
		if exit.is_valid():
			exit.call()
	state = next
	state_time = 0.0
	state_changed.emit(next)
	var enter: Callable = _states[next][0]
	if enter.is_valid():
		enter.call()


## Kinds register their states here.
func _define_states() -> void:
	pass


## The state a start-state name maps to (aliases such as "unaware" for a
## kind that calls it "grazing").
func _resolve_state(requested: StringName) -> StringName:
	if requested != &"" and _states.has(requested):
		return requested
	return default_state()


## The state an animal starts in when nothing else is asked.
func default_state() -> StringName:
	return &"unaware"


## The state calm_down() returns to.
func calm_state() -> StringName:
	return _requested_state if _requested_state != &"" else default_state()


func _ensure_states() -> void:
	if _states.is_empty():
		_define_states()


# --- Hooks for kinds ---------------------------------------------------------------

func _on_noise(_origin: Vector3, _heard: float, _sound: StringName) -> void:
	pass


func _on_spray(_origin: Vector3) -> void:
	pass


## Called once the animal has settled on the ground where it was placed.
func _on_placed() -> void:
	pass


## True while the animal must keep thinking even when Cal is far away.
func _keep_active() -> bool:
	return false


# --- Signs, threat and encounters --------------------------------------------------

## Gives a warning sign: counts it, reports it to ThreatDirector and plays
## the cue if one is given.
func give_sign(sign_kind: String, cue: StringName = &"", volume: float = 0.0) -> void:
	episode_signs += 1
	if episode_signs == ThreatDirector.MIN_SIGNS:
		_warned_at = _time
	signs_log.append(sign_kind)
	ThreatDirector.give_sign(self, sign_kind)
	sign_shown.emit(sign_kind)
	if cue != &"":
		play(cue, volume)


## Whether the animal has warned Cal enough to charge, pounce or strike.
func may_close_in() -> bool:
	return episode_signs >= ThreatDirector.MIN_SIGNS and ThreatDirector.may_approach(self) \
		and _time - _warned_at >= MIN_SIGN_GAP


## Starts a new episode of warnings (after the animal calmed down).
func reset_episode() -> void:
	episode_signs = 0
	_warned_at = -100.0


## Reports the threat level (0 calm, 1 aware, 2 stressed, 3 charging).
func set_threat(level: int) -> void:
	if level != _threat_level:
		_threat_level = level
		ThreatDirector.report_level(self, level)


func threat_level() -> int:
	return _threat_level


## The animal reached Cal and hurt him.
func catch_player() -> void:
	if _caught:
		return
	_caught = true
	set_threat(3)
	player_caught.emit(self)
	end_encounter(false)


## Pushes Cal away without catching him.
func knock_player(impulse: Vector3) -> void:
	var p := player()
	if p is CharacterBody3D:
		(p as CharacterBody3D).velocity += impulse
	player_knocked.emit(self, impulse)


## Ends the encounter once; later calls are ignored until calm_down().
func end_encounter(survived: bool) -> void:
	if _encounter_done:
		return
	_encounter_done = true
	encounter_ended.emit(encounter, survived)


func encounter_done() -> bool:
	return _encounter_done


func play(cue: StringName, volume: float = 0.0) -> bool:
	return voice != null and voice.play_cue(cue, volume)


# --- Senses ---------------------------------------------------------------------

## Cal, or null when there is no player. In co-op, whichever player is
## nearest (looked at again twice a second; a closer one must be clearly
## closer to take over, so a charge doesn't flip between two people).
func player() -> Node3D:
	var have := is_instance_valid(_player) and _player.is_inside_tree()
	if have and (_time < _player_seek or not Coop.is_active()):
		return _player
	if not have and _time < _player_seek or not is_inside_tree():
		return _player if have else null
	_player_seek = _time + (0.5 if Coop.is_active() else 1.0)
	var best: Node3D = _player if have else null
	var best_d := global_position.distance_to(best.global_position) - 3.0 if best else INF
	for group: StringName in [&"player", &"crew_avatar"]:
		for node in get_tree().get_nodes_in_group(group):
			var p := node as Node3D
			if p == null or p == best or not p.is_inside_tree() or p.get(&"down") == true:
				continue
			var d := global_position.distance_to(p.global_position)
			if d < best_d:
				best = p
				best_d = d
	if best != _player:
		_player = best
		_player_has_prev = false
	return _player


## Cal's feet, or Vector3.INF.
func player_position() -> Vector3:
	var p := player()
	return p.global_position if p else Vector3.INF


## Ground distance to Cal, or INF.
func player_distance() -> float:
	var p := player()
	if p == null:
		return INF
	return _flat(p.global_position - global_position).length()


## Flat direction from the animal to Cal.
func to_player() -> Vector3:
	var p := player()
	if p == null:
		return -global_basis.z
	var d := _flat(p.global_position - global_position)
	return d.normalized() if d.length() > 0.01 else -global_basis.z


## Which way Cal faces, flat.
func player_facing() -> Vector3:
	var p := player()
	if p == null:
		return Vector3.FORWARD
	var f: Vector3 = p.call(&"facing") if p.has_method(&"facing") else -p.global_basis.z
	f = _flat(f)
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


## How squarely Cal faces the animal: 1 straight at it, -1 his back to it.
func player_facing_dot() -> float:
	return player_facing().dot(-to_player())


## Cal's ground speed in m/s.
func player_speed() -> float:
	return _flat(_player_vel).length()


## How fast Cal comes closer (negative when he backs away), m/s.
func player_closing_speed() -> float:
	return _player_vel.dot(-to_player())


func player_running() -> bool:
	var p := player()
	if p == null:
		return false
	return p.get(&"is_sprinting") == true or player_speed() > 3.9


## Line of sight from the animal's head to Cal's head (checked a few times a
## second; trees and rocks block it).
func can_see_player() -> bool:
	return _los


## Cal is within `reach` (on the ground, not up a cliff) with nothing
## between them: a wall or a closed door keeps him safe.
func reaches_player(reach: float) -> bool:
	var p := player()
	if p == null or player_distance() > reach:
		return false
	return absf(p.global_position.y - global_position.y) < 2.5 and _los


func _sense(delta: float) -> void:
	var p := player()
	if p == null:
		_player_vel = Vector3.ZERO
		return
	if p is CharacterBody3D:
		_player_vel = (p as CharacterBody3D).velocity
	elif _player_has_prev and delta > 0.0:
		var v := (p.global_position - _player_prev) / delta
		_player_vel = _player_vel.lerp(v, clampf(delta * 10.0, 0.0, 1.0))
	_player_prev = p.global_position
	_player_has_prev = true
	_los_timer -= delta
	if _los_timer <= 0.0:
		_los_timer = 0.3
		var eye := global_position + Vector3.UP * (body.head_height() * model_scale if body else 1.0)
		var hit := motor.ray(eye, p.global_position + Vector3.UP * 1.5, [p])
		_los = hit.is_empty()


# --- Movement (see AnimalMotor) ---------------------------------------------------

## Walks or runs toward a point; returns the ground distance left.
func move_to(target: Vector3, speed: float) -> float:
	return motor.move_to(target, speed)


## Moves along a direction (flattened).
func move_along(dir: Vector3, speed: float) -> void:
	motor.move_along(dir, speed)


func move_away_from(point: Vector3, speed: float) -> void:
	motor.move_along(global_position - point, speed)


func halt() -> void:
	motor.move_speed = 0.0


## Turns on the spot toward a point while standing (Vector3.INF to stop).
func face(point: Vector3) -> void:
	motor.face_target = point


## Throws the animal through the air (a pounce); steering pauses until it
## lands.
func leap(v: Vector3, duration: float = 0.6) -> void:
	motor.leap(v, duration)


func is_leaping() -> bool:
	return motor.leap_time > 0.0


func current_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Settles the animal onto the ground under it.
func snap_to_ground(from_above: bool) -> void:
	motor.snap_to_ground(from_above)


## Hides the animal and turns off its collision (it has left the scene).
func set_hidden(value: bool) -> void:
	_hidden = value
	visible = not value
	if is_predator:
		if value:
			remove_from_group(&"predator")
		else:
			add_to_group(&"predator")
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = value
	if value:
		halt()
		velocity = Vector3.ZERO


func is_hidden() -> bool:
	return _hidden


func _physics_process(delta: float) -> void:
	_time += delta
	if puppet:
		_puppet_step(delta)
		return
	if not _placed:
		# The second frame: the physics server has seen where it was put.
		if _time < delta * 1.5:
			return
		_placed = true
		snap_to_ground(snap_from_above)
		home = global_position
		_on_placed()
	motor.check_driven(delta)
	var driven := motor.driven > 0.0
	_lod_timer -= delta
	if _lod_timer <= 0.0 or (driven and not _active):
		_lod_timer = LOD_INTERVAL
		_update_lod()
	if not _active:
		return
	_sense(delta)
	if driven and not _hidden:
		# A story tween is moving it: its own mind waits.
		motor.follow_drive(delta)
		return
	state_time += delta
	var tick: Callable = _states[state][1] if _states.has(state) else Callable()
	if tick.is_valid():
		tick.call(delta)
	if not _hidden:
		motor.step(delta)
		_update_body(delta)


func _update_lod() -> void:
	var near := _keep_active() or motor.driven > 0.0 or player_distance() < active_range
	if near == _active:
		return
	_active = near
	if body:
		body.set_process(near and not _hidden)
	if near:
		if motor.driven <= 0.0:
			snap_to_ground(false)
	else:
		velocity = Vector3.ZERO


# --- Co-op ------------------------------------------------------------------------

## How both games name this animal: its path in the game scene.
func key() -> String:
	if sync_key == "" and is_inside_tree() and get_tree().current_scene:
		sync_key = str(get_tree().current_scene.get_path_to(self))
	return sync_key


## What a crew member's game needs to show this animal (host's game).
func sync_data() -> Array:
	return [global_position, rotation.y, velocity, state, body.pose if body else &"stand",
		body.looking if body else false, body.look_point if body else Vector3.ZERO,
		body.gait_style if body else &"", body.breath_rate if body else 1.6, _hidden, _threat_level,
		voice.loop_cue if voice else &""]


## Shows the host's animal as sync_data() described it (a puppet).
func apply_sync(d: Array) -> void:
	if d.size() < 12:
		return
	_sync_at = d[0]
	_sync_yaw = float(d[1])
	velocity = d[2]
	if not _have_sync or global_position.distance_to(_sync_at) > 8.0:
		global_position = _sync_at
		rotation.y = _sync_yaw
	_have_sync = true
	_placed = true
	var next := StringName(d[3])
	if next != state:
		state = next
		state_time = 0.0
		state_changed.emit(next)
	if body:
		body.pose = StringName(d[4])
		body.looking = bool(d[5])
		body.look_point = d[6]
		body.gait_style = StringName(d[7])
		body.breath_rate = float(d[8])
	if bool(d[9]) != _hidden:
		set_hidden(bool(d[9]))
	if int(d[10]) != _threat_level:
		set_threat(int(d[10]))
	if voice:
		var loop := StringName(d[11])
		if loop == &"":
			voice.stop_loop()
		elif loop != voice.loop_cue:
			voice.start_loop(loop)


func _puppet_step(delta: float) -> void:
	if not _have_sync:
		return
	var follow := 1.0 - exp(-delta / 0.1)
	global_position = global_position.lerp(_sync_at, follow)
	rotation.y = lerp_angle(rotation.y, _sync_yaw, follow)
	state_time += delta
	if body and not _hidden:
		body.set_process(true)
		body.speed = current_speed() / model_scale


# --- Body ---------------------------------------------------------------------------

func _build_body() -> void:
	if body != null:
		return
	body = AnimalModels.build(model)
	body.scale = Vector3.ONE * model_scale
	add_child(body)
	# Settle the procedural pose now: a far (frozen) animal keeps it.
	for i in 20:
		body.animate(0.05)
	AnimalModels.add_colliders(self, model, model_scale)
	voice = AnimalVoice.new()
	voice.name = "Voice"
	voice.kind = kind
	var length := float(AnimalModels.params(model).get("length", 1.5)) * model_scale
	voice.position = Vector3(0.0, body.head_height() * model_scale, -length * 0.4)
	add_child(voice)


func _update_body(delta: float) -> void:
	if body == null:
		return
	body.speed = current_speed() / model_scale
	var n := get_floor_normal() if is_on_floor() else Vector3.UP
	var local_n := (global_basis.inverse() * n).normalized()
	if local_n.y < 0.05:
		# No usable floor normal (physics can report a zero one when bodies
		# press into each other): stand upright.
		local_n = Vector3.UP
	if local_n.angle_to(Vector3.UP) > deg_to_rad(28.0):
		local_n = Vector3.UP.slerp(local_n, deg_to_rad(28.0) / local_n.angle_to(Vector3.UP))
	var target := Basis(Quaternion(Vector3.UP, local_n))
	_tilt = _tilt.slerp(target, 1.0 - exp(-6.0 * delta)).orthonormalized()
	body.basis = _tilt.scaled(Vector3.ONE * model_scale)


## Turns the head toward Cal (or stops).
func look_at_player(on: bool = true) -> void:
	if body == null:
		return
	var p := player()
	body.looking = on and p != null
	if p:
		body.look_point = p.global_position + Vector3.UP * 1.5


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
