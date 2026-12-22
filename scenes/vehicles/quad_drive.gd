class_name QuadDrive
extends RefCounted
## The quad's arcade drive, kept apart from its body so it can be tested
## without physics: speed along the heading from the throttle and brakes, how
## slopes and rough ground hold it back, the slide on slopes too steep to
## climb, how fast it turns, and how a knock against something stops it.
##
## Speeds are along the quad's heading: positive forward, negative backward.
## Grades are along the heading too, in degrees: positive with the nose up.

## Top speed on a smooth, flat trail and in reverse (m/s).
const TOP_SPEED := 11.5
const REVERSE_SPEED := 3.5
## Speeding up, braking and rolling to a stop with nothing pressed (m/s²).
## About four seconds to top speed.
const ACCELERATION := 3.4
const BRAKING := 9.0
const COASTING := 2.4
## Steepest slope it climbs, in degrees. Nose up anything steeper the wheels
## spin, it loses way and slides back; nose down it runs away downhill.
const MAX_CLIMB_DEG := 32.0
## What part of the top speed is left on a climb just under MAX_CLIMB_DEG,
## and how the loss grows with the grade (1 = evenly).
const STEEP_CLIMB_SPEED := 0.32
const CLIMB_CURVE := 1.4
## Grip on a slope too steep to climb (how hard it holds against the slide),
## and the slowest it slides.
const SLIDE_GRIP := 0.45
const MIN_SLIDE := 0.9
const GRAVITY := 9.8
## Wheelbase (m), how far the front wheels turn, how fast they get there
## (full lock per second), and the most sideways pull a turn may put on the
## rider (m/s²), which widens the turns at speed.
const WHEELBASE := 1.24
const MAX_STEER_DEG := 30.0
const STEER_RATE := 3.2
const MAX_LATERAL := 6.0
## A knock at least this square-on (0 a graze, 1 head-on) stops it dead,
## with a little bounce back.
const HEAD_ON := 0.7
const BOUNCE := 0.12

## Speed along the heading, m/s.
var speed: float = 0.0
## The front wheels: -1 full left, 1 full right.
var steer: float = 0.0
## True while the slope it points up is too steep: the wheels spin.
var slipping: bool = false
## Engine speed, 0 at idle to 1 flat out, for the sound and the noise.
var revs: float = 0.0


## The most it does on this grade and ground: `ground` is 1 on a smooth trail,
## less on grass, forest floor, rock or snow and over bumps.
static func top_speed(grade_deg: float, ground: float) -> float:
	var climb := clampf(grade_deg / MAX_CLIMB_DEG, 0.0, 1.0)
	return TOP_SPEED * clampf(ground, 0.1, 1.0) * lerpf(1.0, STEEP_CLIMB_SPEED, pow(climb, CLIMB_CURVE))


## Runs one step: `throttle` -1 (brake, then reverse) to 1 (gas), `steer_input`
## -1 (left) to 1 (right). Returns the turn rate in radians per second, in
## Godot's sense (positive turns left, counter-clockwise from above).
func step(throttle: float, steer_input: float, grade_deg: float, ground: float, delta: float) -> float:
	throttle = clampf(throttle, -1.0, 1.0)
	var limit := top_speed(grade_deg, ground)
	slipping = grade_deg > MAX_CLIMB_DEG
	if slipping:
		# Nose up a slope it can't climb: whatever the gas, the wheels spin,
		# it loses its way in a few meters and slides back.
		if speed > 0.0:
			speed = move_toward(speed, 0.0, _stall(grade_deg) * delta)
		else:
			speed -= _slide(grade_deg) * delta
		var back := -REVERSE_SPEED * (1.5 if throttle < -0.05 else 1.2)
		speed = maxf(speed, back)
	elif grade_deg < -MAX_CLIMB_DEG:
		# Nose down one: backing up it stalls the same way, and going down the
		# brakes can't hold it, only slow the run.
		if speed < 0.0:
			speed = move_toward(speed, 0.0, _stall(-grade_deg) * delta)
		else:
			var pull := _slide(-grade_deg) - (BRAKING * 0.25 if throttle < -0.05 else 0.0)
			speed = minf(speed + maxf(pull, 0.3) * delta, limit)
	elif throttle > 0.05:
		if speed < -0.2:
			speed = move_toward(speed, 0.0, BRAKING * delta)
		else:
			var target := limit * throttle
			var rate := ACCELERATION if speed < target else BRAKING * 0.4
			speed = move_toward(speed, target, rate * delta)
	elif throttle < -0.05:
		if speed > 0.2:
			speed = move_toward(speed, 0.0, BRAKING * delta)
		else:
			var back := REVERSE_SPEED * minf(ground + 0.3, 1.0) * -throttle
			speed = move_toward(speed, -back, ACCELERATION * 0.6 * delta)
	else:
		speed = move_toward(speed, 0.0, COASTING * delta)
	_update_revs(throttle, delta)
	return _turn_rate(steer_input, delta)


## Stops at once (a hard hold: Cal stood up, a card came up).
func hold() -> void:
	speed = 0.0
	slipping = false


## A knock against something. `square` is how square-on (0 a graze, 1
## head-on). Returns the speed lost, for the thud and the jolt.
func hit(square: float) -> float:
	square = clampf(square, 0.0, 1.0)
	var before := speed
	if square >= HEAD_ON:
		speed = -speed * BOUNCE
	else:
		speed *= 1.0 - square * 0.9
	return absf(before - speed)


## How fast it loses way going up a slope too steep to climb (m/s²): gravity
## and the spinning wheels' lost grip.
static func _stall(grade_deg: float) -> float:
	return GRAVITY * sin(deg_to_rad(grade_deg)) + 4.0


## How hard gravity pulls it down a slope too steep to hold (m/s²).
static func _slide(grade_deg: float) -> float:
	var a := deg_to_rad(grade_deg)
	return maxf(GRAVITY * (sin(a) - SLIDE_GRIP * cos(a)), MIN_SLIDE)


func _turn_rate(steer_input: float, delta: float) -> float:
	steer = move_toward(steer, clampf(steer_input, -1.0, 1.0), STEER_RATE * delta)
	var angle := deg_to_rad(MAX_STEER_DEG) * steer
	var rate := -speed / WHEELBASE * tan(angle)
	var cap := MAX_LATERAL / maxf(absf(speed), 0.5)
	return clampf(rate, -cap, cap)


func _update_revs(throttle: float, delta: float) -> void:
	var target := clampf(absf(speed) / TOP_SPEED * 0.75 + absf(throttle) * 0.3, 0.0, 1.0)
	if slipping and absf(throttle) > 0.05:
		target = 0.95 # Wheelspin: the engine screams, going nowhere.
	revs = move_toward(revs, target, (2.8 if target > revs else 1.4) * delta)
