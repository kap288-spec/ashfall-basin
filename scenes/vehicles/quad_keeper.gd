class_name QuadKeeper
extends Node
## Cal's quad from day 3 on, when the morning's resupply flight brings it in:
## whether it exists, where it is parked and whether its headlight switch is
## on (to_dict, kept in the day's saves), getting on and off (E), driving it
## (W/S gas and brake or reverse, A/D steer) and its headlights (L while
## riding, or E on the switch on its bars).
##
## Animals: Cal never rides into an encounter. While an animal is stressed or
## charging (ThreatDirector level THREAT_LEVEL or more), or the animal of a
## story encounter that isn't over is within encounter_range of the quad (the
## range at which the game takes the encounter's checkpoint), Cal kills the
## engine and gets off once it stops, and won't get back on until it's clear.
## The engine is loud, so animals hear it coming well before Cal is close.

signal riding_changed(on: bool)
## The engine, for animals to hear: wire it to Hands.make_noise.
signal noise_made(origin: Vector3, loudness: float, sound: StringName, radius: float)
signal toast_requested(text: String)

const FIRST_DAY := 3
## Where it is delivered, and the place its nose points at.
const DELIVERY_PLACE := "quad_yard"
const DELIVERY_FACES := "helipad"
const THREAT_LEVEL := 2
## The mine's mouth: a circle it won't drive into, around this place.
const MINE_PLACE := "mine_entrance"
const MINE_KEEP_OUT := 5.0
## Spots to step off to, in the quad's space: left, right, behind, ahead,
## then farther out.
const STEP_OFF: Array[Vector3] = [Vector3(-1.15, 0.0, 0.15), Vector3(1.15, 0.0, 0.15),
	Vector3(0.0, 0.0, 1.8), Vector3(0.0, 0.0, -1.8), Vector3(-1.6, 0.0, 1.3), Vector3(1.6, 0.0, 1.3),
	Vector3(-1.6, 0.0, -1.3), Vector3(1.6, 0.0, -1.3), Vector3(-2.4, 0.0, 0.0), Vector3(2.4, 0.0, 0.0)]
## Cal gets off once it is this slow.
const STOPPED := 0.35
## Farthest a saved spot may be from the middle of the map.
const MAP_HALF := 1024.0
## Riding with the headlights off once the sun is this far down brings a
## hint about them (once a game).
const DARK_SUN_DEG := -4.0

var player: Player
var world: Node3D
var river: Path3D
## The "quad" block of data/system_text.json.
var texts: Dictionary = {}
## Meters from a story encounter's animal at which Cal goes on foot
## (Game.CHECKPOINT_RANGE).
var encounter_range: float = 110.0
var quad: Quad
var riding: bool = false
var _leaving: bool = false
var _lights_hint_given: bool = false


func _ready() -> void:
	# Before the quad, so the controls are in for its physics step.
	process_physics_priority = -1


func setup(p_world: Node3D, p_player: Player, p_river: Path3D, p_texts: Dictionary) -> void:
	world = p_world
	player = p_player
	river = p_river
	texts = p_texts


func text(key: String) -> String:
	return str(texts.get(key, key))


# --- Days and saves ----------------------------------------------------------------

## Starts day `day`: no quad before FIRST_DAY; after, parked at `saved`
## (to_dict's form, from a save) if that is usable, else where Cal left it,
## else at its delivery spot (headlight switch off).
func start_day(day: int, saved: Dictionary = {}) -> void:
	unseat()
	if day < FIRST_DAY:
		_remove()
		return
	var where := saved if is_usable(saved) else {}
	if where.is_empty() and has_quad():
		where = to_dict()
	if not is_usable(where):
		where = delivery()
	_ensure_quad()
	quad.keep_out = _keep_outs()
	quad.lanes = _lanes()
	quad.place(Vector3(float(where["x"]), float(where["y"]), float(where["z"])), float(where["yaw"]))
	# Saves from before the switch have no "lights": off, like a new quad.
	quad.set_lights_switch(where.get("lights", false) == true)


func has_quad() -> bool:
	return quad != null and is_instance_valid(quad)


## Where it is parked and its headlight switch: {x, y, z, yaw, lights}, or
## {} when there is none.
func to_dict() -> Dictionary:
	if not has_quad():
		return {}
	var at := quad.global_position
	return {"x": snappedf(at.x, 0.001), "y": snappedf(at.y, 0.001), "z": snappedf(at.z, 0.001),
		"yaw": snappedf(quad.yaw, 0.0001), "lights": quad.lights_switch}


## Its delivery spot, by the cabin, nose toward the helipad.
static func delivery() -> Dictionary:
	var at := Places.position(DELIVERY_PLACE)
	var to := Places.position(DELIVERY_FACES) - at
	return {"x": at.x, "y": at.y, "z": at.z, "yaw": atan2(-to.x, -to.z)}


## Whether a saved spot can be used: all four numbers, finite, on the map
## and not sunk into the ground.
static func is_usable(where: Dictionary) -> bool:
	for key: String in ["x", "y", "z", "yaw"]:
		var value: Variant = where.get(key)
		if not (value is float or value is int) or not is_finite(float(value)):
			return false
	var x := float(where["x"])
	var z := float(where["z"])
	if absf(x) > MAP_HALF or absf(z) > MAP_HALF:
		return false
	if Places.terrain and is_instance_valid(Places.terrain) and Places.terrain.data:
		return float(where["y"]) > Places.ground(x, z) - 1.5
	return true


func _ensure_quad() -> void:
	if has_quad():
		return
	quad = Quad.new()
	quad.name = "Quad"
	world.add_child(quad)
	quad.map_label = text("map_label")
	quad.interactable.prompt = text("ride")
	quad.water = QuadWater.from_world(get_tree(), river)
	quad.interactable.used.connect(_on_used)
	quad.lights_switched.connect(_show_switch_prompt)
	_show_switch_prompt(quad.lights_switch)
	quad.bumped.connect(_on_bumped)
	quad.jarred.connect(func(strength: float) -> void:
		if riding:
			player.jolt(strength))
	quad.refused.connect(_on_refused)
	quad.noise_made.connect(func(origin: Vector3, loudness: float, sound: StringName, radius: float) -> void:
		noise_made.emit(origin, loudness, sound, radius))


func _remove() -> void:
	if has_quad():
		quad.queue_free()
	quad = null


## The footbridges, deck and ramps, for the quad to line up on.
func _lanes() -> Array[Array]:
	var lanes: Array[Array] = []
	for node in world.find_children("*", "StaticBody3D", true, false):
		var bridge := node as Footbridge
		if bridge == null:
			continue
		var ramp := Vector2(bridge.ramp_length, bridge.ramp_drop).length()
		lanes.append([bridge.global_transform, bridge.deck_length * 0.5 + ramp])
	return lanes


func _keep_outs() -> Array[Vector3]:
	var circles: Array[Vector3] = []
	if Places.exists(MINE_PLACE):
		var at := Places.position(MINE_PLACE)
		circles.append(Vector3(at.x, at.z, MINE_KEEP_OUT))
	return circles


# --- Headlights ------------------------------------------------------------------

## L flips the headlight switch while Cal rides (on foot, E on the switch
## does: Quad.switch_interactable).
func _unhandled_input(event: InputEvent) -> void:
	if not riding or not has_quad() or not event.is_action_pressed(&"quad_lights"):
		return
	# Not under a card, a menu or the pause screen, nor while Cal's hands are
	# busy.
	if get_tree().paused or not player.can_process() or player.busy:
		return
	get_viewport().set_input_as_handled()
	quad.flip_lights_switch()


func _show_switch_prompt(on: bool) -> void:
	quad.switch_interactable.prompt = text("lights_off" if on else "lights_on")


# --- Getting on and off --------------------------------------------------------------

func _on_used() -> void:
	if riding:
		get_off()
	else:
		get_on()


## Cal gets on and starts it, unless an animal is too close (then a toast).
func get_on() -> bool:
	if not has_quad() or riding or player == null:
		return false
	if threat_reason() != "":
		toast_requested.emit(text("refuse_threat"))
		return false
	riding = true
	_leaving = false
	quad.ridden = true
	quad.braking = false
	quad.ignore_terrain()
	player.sit(quad.seat)
	quad.start_engine()
	quad.interactable.prompt = text("get_off")
	riding_changed.emit(true)
	return true


## Cal asks to get off: it brakes to a stop first.
func get_off() -> void:
	if riding:
		_leaving = true


## Off at once, where it stands (Cal is being moved: a teleport, a checkpoint,
## a new day).
func unseat() -> void:
	if not riding:
		return
	quad.hold()
	_step_off()


func _step_off() -> void:
	var spot := standing_spot()
	quad.stop_engine(false)
	quad.set_controls(0.0, 0.0)
	quad.braking = false
	quad.ridden = false
	riding = false
	_leaving = false
	player.stand_up(spot, player.view_yaw())
	quad.interactable.prompt = text("ride")
	riding_changed.emit(false)


## Where Cal stands: their own spot on foot, or a free one beside the quad
## while riding (for the mid-day save).
func standing_spot() -> Vector3:
	if not riding or not has_quad():
		return player.global_position
	var space := quad.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.exclude = [quad.get_rid(), player.get_rid()]
	var flat := Basis(Vector3.UP, quad.yaw)
	var base := quad.global_position
	for offset in STEP_OFF:
		var p := base + flat * offset
		var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, base.y + 2.0, p.z), Vector3(p.x, base.y - 3.0, p.z))
		ray.exclude = [quad.get_rid(), player.get_rid()]
		var hit := space.intersect_ray(ray)
		var ground := Places.ground(p.x, p.z) if hit.is_empty() else (hit["position"] as Vector3).y
		if hit.is_empty() and Places.terrain == null:
			continue
		if absf(ground - base.y) > 1.2:
			continue
		query.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, ground + 1.08, p.z))
		if space.intersect_shape(query, 1).is_empty():
			return Vector3(p.x, ground + 0.05, p.z)
	var fallback := base + flat * STEP_OFF[0]
	return Vector3(fallback.x, base.y + 0.4, fallback.z)


# --- Riding -----------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not riding:
		return
	if not has_quad() or player.seat != quad.seat:
		riding = false
		riding_changed.emit(false)
		return
	if not _leaving and threat_reason() != "":
		_leaving = true
		quad.stop_engine(true)
		toast_requested.emit(text("stop_threat"))
	var frozen := not player.can_process()
	if frozen:
		quad.hold()
	if _leaving:
		quad.braking = true
		quad.set_controls(0.0, 0.0)
		if absf(quad.speed()) < STOPPED and not frozen:
			_step_off()
		return
	var held := frozen or player.hold_still or player.busy
	quad.braking = held
	if held:
		quad.set_controls(0.0, 0.0)
		return
	quad.set_controls(Input.get_axis(&"move_back", &"move_forward"), Input.get_axis(&"move_left", &"move_right"))
	if not _lights_hint_given and quad.running and not quad.lights_switch \
			and TimeOfDay.sun_elevation_deg() < DARK_SUN_DEG:
		_lights_hint_given = true
		toast_requested.emit(text("lights_hint"))


## Why Cal won't ride right now ("" if nothing): "threat" while an animal is
## stressed or charging, "encounter" near a story encounter's animal.
func threat_reason() -> String:
	if ThreatDirector.level >= THREAT_LEVEL:
		return "threat"
	var at := quad.global_position if has_quad() else player.global_position
	for node in get_tree().get_nodes_in_group(&"animal"):
		var animal := node as Node3D
		if animal == null:
			continue
		var encounter := str(animal.get_meta(&"encounter", ""))
		var holder := animal.get_parent()
		if encounter == "" and holder:
			encounter = str(holder.get_meta(&"encounter", ""))
		if encounter == "":
			continue
		if animal.has_method(&"encounter_done") and bool(animal.call(&"encounter_done")):
			continue
		if animal.global_position.distance_to(at) < encounter_range:
			return "encounter"
	return ""


func _on_bumped(strength: float) -> void:
	if riding:
		player.jolt(minf(strength * 0.3, 3.0))
	var volume := linear_to_db(clampf(strength / 9.0, 0.12, 1.0))
	AudioDirector.play_sfx_at("sfx/body_thud_01", quad.global_position + Vector3.UP * 0.5, volume, 6.0)


func _on_refused(reason: StringName) -> void:
	if reason == &"water":
		AudioDirector.play_sfx_at("sfx/water_splash_01", quad.global_position, -10.0, 6.0)
		toast_requested.emit(text("too_deep"))
	else:
		toast_requested.emit(text("keep_out"))
