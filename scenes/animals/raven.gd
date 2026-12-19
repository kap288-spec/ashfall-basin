class_name Raven
extends Node3D
## One raven of a RavenFlock. Ravens fly without physics: each one steers
## its velocity toward a goal the flock gives it (a point on the circle over
## the carcass, a landing spot, a perch away from Cal). Kraa calls and wing
## sounds come from its AnimalVoice.
##
## It is in the "animal" group, so Cal's noise, spray and camera reach it,
## and passes what it hears to its flock.

## Cal's noise reached this raven.
signal heard_noise(origin: Vector3, loudness: float, sound: StringName)

enum Mode { CIRCLE, LAND, GROUND, TAKE_OFF }

var kind: String = "raven"
var id: String = "raven"
var encounter: String = ""
var state: StringName = &"circle"
var mode: Mode = Mode.CIRCLE
var body: AnimalBody
var voice: AnimalVoice
var vel: Vector3 = Vector3.ZERO
## The circle: center (on the ground), radius, height above it, direction.
var circle_center: Vector3 = Vector3.ZERO
var circle_radius: float = 18.0
var circle_height: float = 20.0
var circle_dir: float = 1.0
var angle: float = 0.0
## Where it lands, and where it flies off to when it takes off.
var spot: Vector3 = Vector3.ZERO
var away: Vector3 = Vector3.ZERO

var _mode_time: float = 0.0
var _hop_timer: float = 2.0
var _hop_to: Vector3 = Vector3.INF
var _bank: float = 0.0
var _flap_timer: float = 0.0


func _ready() -> void:
	add_to_group(&"animal")
	if body == null:
		body = AnimalModels.build("raven")
		add_child(body)
		body.animate(0.05)
		voice = AnimalVoice.new()
		voice.kind = "raven"
		add_child(voice)
	body.pose = &"glide"


func set_mode(next: Mode) -> void:
	mode = next
	_mode_time = 0.0
	state = [&"circle", &"land", &"ground", &"take_off"][next]
	match next:
		Mode.GROUND:
			vel = Vector3.ZERO
			body.pose = &"ground"
			_hop_to = Vector3.INF
		Mode.TAKE_OFF:
			body.pose = &"fly"
			vel += Vector3.UP * 3.0
			voice.play_cue(&"wings", -4.0)
		_:
			body.pose = &"fly"


## Advances the raven by `delta` seconds (the flock calls this).
func step(delta: float) -> void:
	_mode_time += delta
	match mode:
		Mode.CIRCLE:
			_circle(delta)
		Mode.LAND:
			_land(delta)
		Mode.GROUND:
			_ground(delta)
		Mode.TAKE_OFF:
			_take_off(delta)
	if mode != Mode.GROUND:
		global_position += vel * delta
		_orient(delta)


func _circle(delta: float) -> void:
	var speed := 9.0
	angle += circle_dir * speed / circle_radius * delta
	var ahead := angle + circle_dir * 0.35
	var bob := sin(angle * 2.0 + circle_radius) * 2.0
	var goal := circle_center + Vector3(cos(ahead) * circle_radius, circle_height + bob, sin(ahead) * circle_radius)
	_seek(goal, speed, 1.6, delta)
	# Mostly gliding, with a few wingbeats now and then.
	_flap_timer -= delta
	if _flap_timer <= 0.0:
		body.pose = &"fly" if body.pose == &"glide" else &"glide"
		_flap_timer = randf_range(0.8, 1.6) if body.pose == &"fly" else randf_range(3.0, 7.0)


func _land(delta: float) -> void:
	var to := spot - global_position
	var dist := to.length()
	_seek(spot + Vector3.UP * clampf(dist * 0.25, 0.0, 6.0), clampf(dist * 0.6, 1.5, 9.0), 2.5, delta)
	if dist < 0.35 or _mode_time > 20.0:
		global_position = spot
		set_mode(Mode.GROUND)


func _ground(delta: float) -> void:
	_hop_timer -= delta
	if _hop_to != Vector3.INF:
		var to := _hop_to - global_position
		if to.length() < 0.05:
			_hop_to = Vector3.INF
			body.pose = &"peck" if randf() < 0.6 else &"ground"
		else:
			global_position += to.limit_length(1.6 * delta)
		return
	if _hop_timer <= 0.0:
		_hop_timer = randf_range(1.5, 5.0)
		if randf() < 0.5:
			var step_to := spot + Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-1.2, 1.2))
			_hop_to = Vector3(step_to.x, spot.y, step_to.z)
			body.pose = &"hop"
			var d := _hop_to - global_position
			if Vector2(d.x, d.z).length() > 0.05:
				rotation.y = atan2(-d.x, -d.z)
		else:
			body.pose = &"peck" if body.pose != &"peck" else &"ground"
			rotation.y += randf_range(-1.2, 1.2)
	rotation.x = 0.0
	rotation.z = 0.0


func _take_off(delta: float) -> void:
	_seek(away, 10.0, 2.0, delta)
	if _mode_time > 5.0 or global_position.distance_to(away) < 3.0:
		set_mode(Mode.CIRCLE)


func _seek(goal: Vector3, speed: float, agility: float, delta: float) -> void:
	var want := (goal - global_position).limit_length(speed)
	if want.length() < speed * 0.5 and mode == Mode.CIRCLE:
		want = want.normalized() * speed
	vel = vel.lerp(want, clampf(agility * delta, 0.0, 1.0))


func _orient(delta: float) -> void:
	var flat := Vector2(vel.x, vel.z)
	if flat.length() < 0.2:
		return
	var yaw := atan2(-vel.x, -vel.z)
	var turn := wrapf(yaw - rotation.y, -PI, PI)
	rotation.y = yaw
	_bank = lerpf(_bank, clampf(-turn / maxf(delta, 0.001) * 0.08, -0.6, 0.6), clampf(delta * 3.0, 0.0, 1.0))
	rotation.z = _bank
	rotation.x = clampf(atan2(vel.y, flat.length()), -0.5, 0.5)


func call_out() -> void:
	voice.play_cue(&"call", randf_range(-3.0, 1.0), 0.08)


# --- Animal API ----------------------------------------------------------------

func hear_noise(origin: Vector3, loudness: float, sound: StringName) -> void:
	heard_noise.emit(origin, loudness, sound)


func hit_by_spray(origin: Vector3) -> void:
	heard_noise.emit(origin, 1.0, &"spray")


func photo_subjects() -> PackedStringArray:
	var names := PackedStringArray(["raven"])
	if id != "" and id != "raven":
		names.append(id)
	return names


func calm_down() -> void:
	pass


func setup(_p_kind: String, p_id: String, _start_state: String, p_encounter: String) -> void:
	id = p_id
	encounter = p_encounter
