class_name AnimalMotor
extends RefCounted
## Moves an Animal over the ground: gravity, turning, acceleration, simple
## steering around trees and rocks (a fan of rays ahead, a few times a
## second, no navmesh), getting unstuck, leaps, settling onto the ground,
## and following when a story tween drags the animal along.

const STEER_INTERVAL := 0.2

var animal: Animal
var move_dir: Vector3 = Vector3.ZERO
var move_speed: float = 0.0
var face_target: Vector3 = Vector3.INF
var leap_time: float = 0.0
## Seconds left of being moved by something else (a tween).
var driven: float = 0.0
var drive_vel: Vector3 = Vector3.ZERO

var _steer_timer: float = 0.0
var _steer_angle: float = 0.0
var _stuck_time: float = 0.0
var _last_pos: Vector3 = Vector3.INF
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _init(p_animal: Animal) -> void:
	animal = p_animal


## Walks or runs toward a point; returns the ground distance left.
func move_to(target: Vector3, speed: float) -> float:
	var d := flat(target - animal.global_position)
	var dist := d.length()
	if dist < 0.05:
		move_speed = 0.0
		return dist
	move_dir = d / dist
	move_speed = speed
	return dist


func move_along(dir: Vector3, speed: float) -> void:
	var d := flat(dir)
	if d.length() < 0.001:
		move_speed = 0.0
		return
	move_dir = d.normalized()
	move_speed = speed


func leap(v: Vector3, duration: float) -> void:
	animal.velocity = v
	leap_time = duration


## One physics step of walking, turning, falling and sliding.
func step(delta: float) -> void:
	var a := animal
	var moving := move_speed > 0.05
	var desired := _steer(move_dir, delta) if moving else move_dir
	var yaw := a.rotation.y
	var turning := moving
	if moving:
		yaw = atan2(-desired.x, -desired.z)
	elif face_target != Vector3.INF:
		var f := flat(face_target - a.global_position)
		if f.length() > 0.1:
			yaw = atan2(-f.x, -f.z)
			turning = true
	if turning:
		a.rotation.y = rotate_toward(a.rotation.y, yaw, a.turn_speed * delta)
	var on_floor := a.is_on_floor()
	if leap_time > 0.0:
		leap_time -= delta
	else:
		var fwd := flat(-a.global_basis.z).normalized()
		var align := clampf(fwd.dot(desired), 0.0, 1.0) if moving else 0.0
		var target := fwd * move_speed * lerpf(0.2, 1.0, align) if moving else Vector3.ZERO
		var h := Vector3(a.velocity.x, 0.0, a.velocity.z).move_toward(target, a.acceleration * delta)
		a.velocity.x = h.x
		a.velocity.z = h.z
	if on_floor and leap_time <= 0.0:
		a.velocity.y = minf(a.velocity.y, 0.0)
	else:
		a.velocity.y -= _gravity * delta
	a.move_and_slide()
	if moving and a.get_real_velocity().length() < 0.15 * move_speed and leap_time <= 0.0:
		_stuck_time += delta
		if _stuck_time > 1.2:
			# Wedged against something the rays missed: try a new heading.
			_stuck_time = 0.0
			_steer_angle = randf_range(0.9, 1.8) * (1.0 if randf() < 0.5 else -1.0)
			_steer_timer = 1.5
	else:
		_stuck_time = maxf(_stuck_time - delta, 0.0)
	if a.global_position.y < a.home.y - 40.0:
		a.global_position = a.home + Vector3.UP * 0.5
		a.velocity = Vector3.ZERO
		snap_to_ground(false)
	_last_pos = a.global_position


## Notices when something else moves the animal (a story tween, such as
## Rook drawing M-31 away): small steps between ticks that it did not make.
## Teleports (big jumps) are ignored. Call once per physics tick.
func check_driven(delta: float) -> void:
	var pos := animal.global_position
	if _last_pos != Vector3.INF and delta > 0.0:
		var moved := pos - _last_pos
		var length := flat(moved).length()
		if length > 0.01 and length < 4.0:
			driven = 0.35
			drive_vel = drive_vel.lerp(moved / delta, 0.5)
		else:
			driven = maxf(driven - delta, 0.0)
			if driven <= 0.0:
				drive_vel = Vector3.ZERO
				if animal.body:
					animal.body.position.y = 0.0
	_last_pos = pos


## While driven: it runs the way it is moved, feet on the ground.
func follow_drive(delta: float) -> void:
	var a := animal
	a.velocity = Vector3.ZERO
	var v := flat(drive_vel)
	if v.length() > 0.2:
		a.rotation.y = rotate_toward(a.rotation.y, atan2(-v.x, -v.z), a.turn_speed * 1.5 * delta)
	if a.body == null:
		return
	a.body.speed = v.length() / a.model_scale
	a.body.pose = &"charge" if v.length() > 4.0 else &"stand"
	a.body.looking = false
	var hit := ground_ray(a.global_position + Vector3.UP * 30.0, a.global_position + Vector3.DOWN * 60.0)
	if not hit.is_empty():
		a.body.position.y = (hit["position"] as Vector3).y - a.global_position.y


## Picks a clear heading near `dir`, a few times a second.
func _steer(dir: Vector3, delta: float) -> Vector3:
	_steer_timer -= delta
	if _steer_timer <= 0.0:
		_steer_timer = STEER_INTERVAL
		_steer_angle = _clear_angle(dir)
	return dir.rotated(Vector3.UP, _steer_angle)


func _clear_angle(dir: Vector3) -> float:
	var length := float(AnimalModels.params(animal.model).get("length", 1.5)) * animal.model_scale
	var look := clampf(move_speed * 0.8 + length * 0.7, 1.5, 10.0)
	var lean := signf(_steer_angle) if absf(_steer_angle) > 0.01 else (1.0 if randf() < 0.5 else -1.0)
	for a: float in [0.0, 0.45 * lean, -0.45 * lean, 0.9 * lean, -0.9 * lean, 1.4 * lean, -1.4 * lean,
			2.0 * lean, -2.0 * lean]:
		if _clear(dir.rotated(Vector3.UP, a), look):
			return a
	return PI * 0.8 * lean


## No wall, trunk or rock this way (other animals, Cal and walkable
## slopes don't count).
func _clear(dir: Vector3, look: float) -> bool:
	var chest := float(AnimalModels.params(animal.model).get("body_y", 0.6)) * animal.model_scale
	var from := animal.global_position + Vector3.UP * maxf(chest, 0.25)
	var hit := ray(from, from + dir * look, [])
	if hit.is_empty() or _is_creature(hit["collider"]):
		return true
	var n: Vector3 = hit["normal"]
	return n.y > 0.65


## Settles the animal onto whatever is under it. With `from_above` it looks
## down from high up first (for animals placed inside a slope).
func snap_to_ground(from_above: bool) -> void:
	if not animal.is_inside_tree():
		return
	var p := animal.global_position
	var hit := ground_ray(p + Vector3.UP * 1.5, p + Vector3.DOWN * 8.0)
	if from_above or hit.is_empty():
		var high := ground_ray(p + Vector3.UP * 60.0, p + Vector3.DOWN * 80.0)
		if not high.is_empty():
			var y: float = (high["position"] as Vector3).y
			if hit.is_empty() or y - p.y < 25.0:
				hit = high
	if not hit.is_empty():
		animal.global_position.y = (hit["position"] as Vector3).y + 0.03
		animal.velocity.y = 0.0
	_last_pos = animal.global_position


## The first hit that is not an animal or Cal.
func ground_ray(from: Vector3, to: Vector3) -> Dictionary:
	var skip: Array = []
	for i in 4:
		var hit := ray(from, to, skip)
		if hit.is_empty() or not _is_creature(hit["collider"]):
			return hit
		skip.append(hit["collider"])
	return {}


## A ray that ignores the animal itself and `exclude_nodes`.
func ray(from: Vector3, to: Vector3, exclude_nodes: Array) -> Dictionary:
	if not animal.is_inside_tree():
		return {}
	var space := animal.get_world_3d().direct_space_state
	if space == null:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var rids: Array[RID] = [animal.get_rid()]
	for n: Variant in exclude_nodes:
		if n is CollisionObject3D:
			rids.append((n as CollisionObject3D).get_rid())
	query.exclude = rids
	return space.intersect_ray(query)


static func _is_creature(collider: Object) -> bool:
	return collider is Node and ((collider as Node).is_in_group(&"animal") or (collider as Node).is_in_group(&"player"))


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
