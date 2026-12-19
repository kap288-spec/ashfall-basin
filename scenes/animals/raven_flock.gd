class_name RavenFlock
extends AnimalGroup
## 5 to 8 ravens over carrion: most circle high above it, a few land beside
## it and feed, and they trade places now and then. Kraa calls carry far, so
## Cal can follow them to what is dead. Cal walking up (or any loud noise)
## sends the feeding ravens up into the circle.
##
## Place the flock at the carcass. States: "circling" (all in the air),
## "feeding" (some on the ground), "scattered" (just put up by Cal).

const FLUSH_RANGE := 16.0
const ACTIVE_RANGE := 700.0

var center_y: float = 0.0
var _ravens: Array[Raven] = []
var _ready_done: bool = false
var _swap: float = 15.0
var _call: float = 2.0
var _scatter: float = 0.0


func _init() -> void:
	kind = "raven_flock"


func _spawn_members() -> void:
	for i in randi_range(5, 8):
		var raven := Raven.new()
		raven.name = "Raven%d" % (i + 1)
		raven.circle_radius = randf_range(10.0, 24.0)
		raven.circle_height = randf_range(14.0, 30.0)
		raven.circle_dir = 1.0 if randf() < 0.75 else -1.0
		raven.angle = randf() * TAU
		var offset := Vector3(cos(raven.angle) * raven.circle_radius, raven.circle_height, sin(raven.angle) * raven.circle_radius)
		add_member(raven, offset)
		raven.heard_noise.connect(_on_heard)
		_ravens.append(raven)


func _process(delta: float) -> void:
	super(delta)
	if not _ready_done:
		_ready_done = true
		_settle_start()
	var p := player()
	var far := p != null and flat(p.global_position - global_position).length() > ACTIVE_RANGE
	for raven: Raven in _ravens:
		raven.body.set_process(not far)
	if far:
		return
	for raven: Raven in _ravens:
		raven.circle_center = global_position
		raven.step(delta)
	_tick_flock(delta, p)


func _settle_start() -> void:
	center_y = _ground_y(global_position)
	var land := 0 if state == &"circling" else randi_range(2, 3)
	for i in _ravens.size():
		var raven: Raven = _ravens[i]
		raven.circle_center = global_position
		raven.global_position = global_position + Vector3(cos(raven.angle) * raven.circle_radius, raven.circle_height,
			sin(raven.angle) * raven.circle_radius)
		raven.vel = Vector3(-sin(raven.angle), 0.0, cos(raven.angle)) * raven.circle_dir * 9.0
		if i < land:
			raven.spot = _landing_spot()
			raven.global_position = raven.spot
			raven.set_mode(Raven.Mode.GROUND)
	set_state(&"feeding" if land > 0 else &"circling")


func _tick_flock(delta: float, p: Node3D) -> void:
	_call -= delta
	if _call <= 0.0:
		_call = randf_range(3.0, 9.0)
		var who: Raven = _ravens.pick_random()
		who.call_out()
	if _scatter > 0.0:
		_scatter -= delta
		if _scatter <= 0.0:
			set_state(&"circling")
		return
	if p != null:
		for raven: Raven in _ravens:
			if raven.mode == Raven.Mode.GROUND and raven.global_position.distance_to(p.global_position) < FLUSH_RANGE:
				_flush(p.global_position)
				return
	_swap -= delta
	if _swap <= 0.0:
		_swap = randf_range(15.0, 35.0)
		_trade_places(p)


## One raven drops in to feed and, sometimes, another goes back up.
func _trade_places(p: Node3D) -> void:
	if p != null and flat(p.global_position - global_position).length() < FLUSH_RANGE * 2.0:
		return
	var grounded := _in_mode(Raven.Mode.GROUND)
	var flying := _in_mode(Raven.Mode.CIRCLE)
	if grounded.size() < 3 and not flying.is_empty():
		var lander: Raven = flying.pick_random()
		lander.spot = _landing_spot()
		lander.set_mode(Raven.Mode.LAND)
		lander.call_out()
	if grounded.size() >= 2 and randf() < 0.6:
		_send_up(grounded.pick_random(), global_position)
	set_state(&"feeding")


## Cal came close or made a noise: everything on the ground goes up.
func _flush(from: Vector3) -> void:
	var any := false
	for raven: Raven in _ravens:
		if raven.mode == Raven.Mode.GROUND or raven.mode == Raven.Mode.LAND:
			_send_up(raven, from)
			any = true
	if any:
		_ravens.pick_random().call_out()
		set_state(&"scattered")
		_scatter = randf_range(25.0, 45.0)


func _send_up(raven: Raven, from: Vector3) -> void:
	var away := flat(raven.global_position - from)
	away = away.normalized() if away.length() > 0.3 else Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	raven.away = raven.global_position + away * 25.0 + Vector3.UP * raven.circle_height
	raven.set_mode(Raven.Mode.TAKE_OFF)


func _on_heard(origin: Vector3, loudness: float, sound: StringName) -> void:
	if not first_hearing(origin, sound, 2.0):
		return
	if sound == &"howl" or sound == &"pack_call":
		return
	var d := flat(origin - global_position).length()
	if loudness * 170.0 > d:
		_flush(origin)


func hear_noise(origin: Vector3, loudness: float, sound: StringName) -> void:
	_on_heard(origin, loudness, sound)


func _in_mode(m: Raven.Mode) -> Array[Raven]:
	var out: Array[Raven] = []
	for raven: Raven in _ravens:
		if raven.mode == m:
			out.append(raven)
	return out


func _landing_spot() -> Vector3:
	var a := randf() * TAU
	var r := randf_range(1.2, 4.5)
	var p := global_position + Vector3(cos(a) * r, 0.0, sin(a) * r)
	p.y = _ground_y(p)
	return p


## The ground under a point (the flock's own height if nothing is there).
func _ground_y(p: Vector3) -> float:
	if not is_inside_tree():
		return p.y
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 40.0, p + Vector3.DOWN * 40.0)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return global_position.y
	return (hit["position"] as Vector3).y
