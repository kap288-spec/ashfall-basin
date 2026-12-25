class_name QuadKeeper
extends Node
## Cal's quad from day 3 on, when the morning's resupply flight brings it in:
## whether it exists, where it is parked and whether its headlight switch is
## on (to_dict, kept in the day's saves), getting on and off (E), driving it
## (W/S gas and brake or reverse, A/D steer) and its headlights (L while
## riding, or E on the switch on its bars).
##
## Co-op: one quad for one or two players, two for three or four
## (set_count, from Game.quads_for), each with two seats: the driver's, and
## one behind on the crate on the back rack. The host's game keeps who sits
## where (seats, claimed with "quad_claim"), the driver's game works out
## that quad's physics and sends where it is ("quad", about 20 times a
## second), and every other game shows it following (Quad.remote).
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
## A second quad is delivered this far to the first one's left.
const DELIVERY_GAP := 2.6
const THREAT_LEVEL := 2
## The mine's mouth: a circle it won't drive into, around this place.
const MINE_PLACE := "mine_entrance"
const MINE_KEEP_OUT := 5.0
## Spots to step off to, in the quad's space: left, right, behind, ahead,
## then farther out.
const STEP_OFF: Array[Vector3] = [Vector3(-1.15, 0.0, 0.15), Vector3(1.15, 0.0, 0.15),
	Vector3(0.0, 0.0, 1.8), Vector3(0.0, 0.0, -1.8), Vector3(-1.6, 0.0, 1.3), Vector3(1.6, 0.0, 1.3),
	Vector3(-1.6, 0.0, -1.3), Vector3(1.6, 0.0, -1.3), Vector3(-2.4, 0.0, 0.0), Vector3(2.4, 0.0, 0.0)]
## Cal gets off once it is this slow; a passenger may hop off below
## PASSENGER_OFF (m/s).
const STOPPED := 0.35
const PASSENGER_OFF := 1.5
## Farthest a saved spot may be from the middle of the map.
const MAP_HALF := 1024.0
## Riding with the headlights off once the sun is this far down brings a
## hint about them (once a game).
const DARK_SUN_DEG := -4.0
## Co-op: seconds between the driver's updates of where their quad is.
const SYNC_EVERY := 1.0 / 20.0
## Seats: the driver's and the one behind.
const DRIVER := 0
const PASSENGER := 1
## Co-op: seconds to wait for the host's game to answer a seat asked for.
const CLAIM_WAIT := 3.0

var player: Player
var world: Node3D
var river: Path3D
## The "quad" block of data/system_text.json.
var texts: Dictionary = {}
## Meters from a story encounter's animal at which Cal goes on foot
## (Game.CHECKPOINT_RANGE).
var encounter_range: float = 110.0
## Every quad there is (none before FIRST_DAY), and the first of them.
var quads: Array[Quad] = []
var quad: Quad
var riding: bool = false
## The quad this player is on and their seat (DRIVER or PASSENGER).
var ride: Quad
var seat: int = DRIVER
## Co-op: who sits where, as the host's game has it: quad index ->
## [driver's peer id, passenger's peer id] (0: empty).
var seats: Dictionary = {}
var _wanted: int = 1
var _leaving: bool = false
var _lights_hint_given: bool = false
var _ride_hint_given: bool = false
## Co-op: the seat asked of the host's game and not yet answered: [quad
## index, seat], or []; and for how long it's been asked (given up after
## CLAIM_WAIT).
var _claim: Array = []
var _claim_age: float = 0.0
var _sync_in: float = 0.0
## Set while applying what another game sent, so it isn't sent back.
var _applying: bool = false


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

## Starts day `day`: no quad before FIRST_DAY; after, with `park` (a new
## morning: the day's "quad_place", by default DELIVERY_PLACE) every quad
## parked there side by side (parking_for, nose toward `faces`), headlight
## switch off, wherever it was left: Cal is brought there overnight, and the
## quad with them. Without (a mid-day save) the first is parked at `saved`
## (to_dict's form) if that is usable, else where Cal left it, else at its
## delivery spot, and any more set_count asks for at `saved`'s "others",
## where they were, or beside it.
func start_day(day: int, saved: Dictionary = {}, park: String = "", faces: String = "") -> void:
	unseat()
	seats.clear()
	_claim = []
	if day < FIRST_DAY:
		_remove_from(0)
		return
	var others: Array = saved.get("others", []) if saved.get("others") is Array else []
	var count := maxi(_wanted, 1)
	_remove_from(count)
	for i in count:
		var where: Dictionary = saved if i == 0 else (others[i - 1] if i - 1 < others.size() and others[i - 1] is Dictionary else {})
		if park != "":
			where = parking_for(i, park, faces)
		if not is_usable(where):
			where = {}
		if where.is_empty() and i < quads.size():
			where = _spot_of(quads[i])
		if not is_usable(where):
			where = delivery_for(i)
		var q := _ensure_quad(i)
		q.set_remote(false)
		q.keep_out = _keep_outs()
		q.lanes = _lanes()
		q.place(Vector3(float(where["x"]), float(where["y"]), float(where["z"])), float(where["yaw"]))
		# Saves from before the switch have no "lights": off, like a new quad.
		q.set_lights_switch(where.get("lights", false) == true)
	_update_prompts()


## How many quads the group needs (Game.quads_for): more are delivered
## beside the first at once (from FIRST_DAY); fewer go at once if no one
## is on them, else the next morning.
func set_count(count: int) -> void:
	_wanted = clampi(count, 1, 2)
	if quads.is_empty():
		return
	for i in range(quads.size(), _wanted):
		var where := delivery_for(i)
		var q := _ensure_quad(i)
		q.keep_out = _keep_outs()
		q.lanes = _lanes()
		q.place(Vector3(float(where["x"]), float(where["y"]), float(where["z"])), float(where["yaw"]))
		q.set_lights_switch(false)
	for i in range(quads.size() - 1, _wanted - 1, -1):
		if _anyone_on(i):
			break
		_remove_from(i)
	_update_prompts()


func has_quad() -> bool:
	return quad != null and is_instance_valid(quad)


## Where it is parked and its headlight switch: {x, y, z, yaw, lights}, with
## "others" for more quads (co-op), or {} when there is none.
func to_dict() -> Dictionary:
	if not has_quad():
		return {}
	var out := _spot_of(quad)
	if quads.size() > 1:
		var others: Array = []
		for i in range(1, quads.size()):
			others.append(_spot_of(quads[i]))
		out["others"] = others
	return out


static func _spot_of(q: Quad) -> Dictionary:
	var at := q.global_position
	return {"x": snappedf(at.x, 0.001), "y": snappedf(at.y, 0.001), "z": snappedf(at.z, 0.001),
		"yaw": snappedf(q.yaw, 0.0001), "lights": q.lights_switch}


## Its delivery spot, by the cabin, nose toward the helipad.
static func delivery() -> Dictionary:
	return delivery_for(0)



## Where quad `index` is parked at `place` in the morning: DELIVERY_PLACE
## gives delivery_for; another place, the first on the spot, nose toward
## `faces` (a place; none: as at the cabin), and the next DELIVERY_GAP to
## its left, on the ground.
static func parking_for(index: int, place: String, faces: String = "") -> Dictionary:
	if place == DELIVERY_PLACE or not Places.exists(place):
		return delivery_for(index)
	var at := Places.position(place)
	var yaw := float(delivery_for(0)["yaw"])
	if faces != "" and Places.exists(faces):
		var to := Places.position(faces) - at
		if Vector2(to.x, to.z).length() > 0.5:
			yaw = atan2(-to.x, -to.z)
	var left := Vector3(-cos(yaw), 0.0, sin(yaw))
	at += left * DELIVERY_GAP * index
	at.y = Places.ground(at.x, at.z)
	return {"x": at.x, "y": at.y, "z": at.z, "yaw": yaw}


## Where quad `index` is delivered: the first by the cabin, nose toward
## the helipad, the next one beside it.
static func delivery_for(index: int) -> Dictionary:
	var at := Places.position(DELIVERY_PLACE)
	var to := Places.position(DELIVERY_FACES) - at
	var yaw := atan2(-to.x, -to.z)
	var left := Vector3(-cos(yaw), 0.0, sin(yaw))
	at += left * DELIVERY_GAP * index
	if index > 0:
		at.y = Places.ground(at.x, at.z)
	return {"x": at.x, "y": at.y, "z": at.z, "yaw": yaw}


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


func _ensure_quad(index: int) -> Quad:
	if index < quads.size() and is_instance_valid(quads[index]):
		return quads[index]
	var q := Quad.new()
	q.name = "Quad" if index == 0 else "Quad%d" % (index + 1)
	world.add_child(q)
	q.map_label = text("map_label") if index == 0 or not texts.has("map_label_n") \
		else text("map_label_n") % (index + 1)
	q.interactable.prompt = text("ride")
	q.water = QuadWater.from_world(get_tree(), river)
	q.interactable.used.connect(_on_used.bind(q))
	q.lights_switched.connect(_on_lights_switched.bind(q))
	_show_switch_prompt(q.lights_switch, q)
	q.bumped.connect(_on_bumped.bind(q))
	q.jarred.connect(func(strength: float) -> void:
		if riding and ride == q:
			player.jolt(strength))
	q.refused.connect(_on_refused.bind(q))
	q.noise_made.connect(func(origin: Vector3, loudness: float, sound: StringName, radius: float) -> void:
		noise_made.emit(origin, loudness, sound, radius))
	if index < quads.size():
		quads[index] = q
	else:
		quads.append(q)
	quad = quads[0]
	return q


## Takes away every quad from `index` on.
func _remove_from(index: int) -> void:
	while quads.size() > index:
		var q: Quad = quads.pop_back()
		if is_instance_valid(q):
			q.queue_free()
		seats.erase(quads.size())
	quad = quads[0] if not quads.is_empty() else null


func _anyone_on(index: int) -> bool:
	if riding and ride == (quads[index] if index < quads.size() else null):
		return true
	var pair: Array = seats.get(index, [0, 0])
	return int(pair[0]) != 0 or int(pair[1]) != 0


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

## L flips the headlight switch while Cal drives; so does E with the switch
## on the handlebars in view (Interactor.also), and on foot E on the switch
## (Quad.switch_interactable).
func _unhandled_input(event: InputEvent) -> void:
	if not riding or seat != DRIVER or not is_instance_valid(ride) or not event.is_action_pressed(&"quad_lights"):
		return
	# Not under a card, a menu or the pause screen, nor while Cal's hands are
	# busy.
	if get_tree().paused or not player.can_process() or player.busy:
		return
	get_viewport().set_input_as_handled()
	ride.flip_lights_switch()


func _on_lights_switched(on: bool, q: Quad) -> void:
	_show_switch_prompt(on, q)
	# Co-op: flipped here on a parked quad: the others' games flip theirs.
	# (A driven quad's switch goes with the driver's updates.)
	if not _applying and Coop.is_active() and _driver_of(q) == 0:
		Coop.send("quad_lights", [quads.find(q), on])


func _show_switch_prompt(on: bool, q: Quad) -> void:
	q.switch_interactable.prompt = text("lights_off" if on else "lights_on")


# --- Getting on and off --------------------------------------------------------------

func _on_used(q: Quad) -> void:
	if riding:
		get_off()
	else:
		get_on_quad(q)


## Cal gets on the (first) quad and starts it, unless an animal is too
## close (then a toast).
func get_on() -> bool:
	return has_quad() and get_on_quad(quad)


## Gets on `q`: in the driver's seat if it's free, else behind (co-op).
## Solo it's at once; in co-op the host's game hands out seats, so a crew
## member's game asks and sits down when the answer comes (apply_seats).
## False when refused (an animal close by, both seats taken).
func get_on_quad(q: Quad) -> bool:
	if q == null or not is_instance_valid(q) or riding or player == null or not _claim.is_empty():
		return false
	if threat_reason(q) != "":
		toast_requested.emit(text("refuse_threat"))
		return false
	var index := quads.find(q)
	var wanted := _free_seat(index)
	if wanted < 0:
		toast_requested.emit(text("full"))
		return false
	if not Coop.is_active():
		_sit(q, DRIVER)
		return true
	if Coop.is_host():
		if not claim(Coop.my_id(), index, wanted):
			toast_requested.emit(text("taken"))
			return false
		_sit(q, wanted)
		return true
	_claim = [index, wanted]
	_claim_age = 0.0
	Coop.send("quad_claim", [index, wanted], 1)
	return true


## The seat a new rider would take on quad `index`: the driver's, else the
## one behind, else -1. Solo it's always the driver's.
func _free_seat(index: int) -> int:
	if not Coop.is_active():
		return DRIVER
	var pair: Array = seats.get(index, [0, 0])
	if int(pair[0]) == 0:
		return DRIVER
	if int(pair[1]) == 0:
		return PASSENGER
	return -1


func _sit(q: Quad, which: int) -> void:
	riding = true
	ride = q
	seat = which
	_leaving = false
	_claim = []
	if which == DRIVER:
		q.set_remote(false)
		q.ridden = true
		q.braking = false
		q.ignore_terrain()
		player.sit(q.seat)
		q.start_engine()
		_sync_in = 0.0
	else:
		player.sit(q.back_seat)
	q.interactable.prompt = text("get_off")
	riding_changed.emit(true)
	# Once a game: what works from the seat.
	if not _ride_hint_given and texts.has("ride_hint"):
		_ride_hint_given = true
		toast_requested.emit(text("ride_hint" if which == DRIVER else "ride_hint_back"))


## Cal asks to get off: a driver brakes to a stop first; a passenger hops
## off if it's slow enough.
func get_off() -> void:
	if not riding:
		return
	if seat == DRIVER:
		_leaving = true
	elif absf(ride.speed()) < PASSENGER_OFF or not is_instance_valid(ride):
		_step_off()
	else:
		toast_requested.emit(text("moving"))


## Off at once, where it stands (Cal is being moved: a teleport, a checkpoint,
## a new day).
func unseat() -> void:
	if not riding:
		_claim = []
		return
	if seat == DRIVER and is_instance_valid(ride):
		ride.hold()
	_step_off()


func _step_off() -> void:
	var q := ride
	var spot := standing_spot()
	if is_instance_valid(q) and seat == DRIVER:
		q.stop_engine(false)
		q.set_controls(0.0, 0.0)
		q.braking = false
		q.ridden = false
		if Coop.is_active():
			# Where it stopped, for everyone's game.
			Coop.send("quad_park", [quads.find(q), q.global_transform, q.lights_switch])
	riding = false
	ride = null
	_leaving = false
	player.stand_up(spot, player.view_yaw())
	if Coop.is_active():
		if Coop.is_host():
			release(Coop.my_id())
		else:
			Coop.send("quad_claim", [quads.find(q), -1], 1)
	_update_prompts()
	riding_changed.emit(false)


## Where Cal stands: their own spot on foot, or a free one beside the quad
## while riding (for the mid-day save).
func standing_spot() -> Vector3:
	if not riding or not is_instance_valid(ride):
		return player.global_position
	var q := ride
	var space := q.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.exclude = [q.get_rid(), player.get_rid()]
	var flat := Basis(Vector3.UP, q.yaw)
	var base := q.global_position
	for offset in STEP_OFF:
		var p := base + flat * offset
		var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, base.y + 2.0, p.z), Vector3(p.x, base.y - 3.0, p.z))
		ray.exclude = [q.get_rid(), player.get_rid()]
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


# --- Co-op: seats and following the driver -----------------------------------------

## Host: gives `peer` seat `which` of quad `index` (-1: they got off).
## False if someone else has it (a crew member's game is told:
## "quad_refused"). Tells everyone the new seats.
func claim(peer: int, index: int, which: int) -> bool:
	if which >= 0:
		var holder := -1
		if index >= 0 and index < quads.size():
			holder = int((seats.get(index, [0, 0]) as Array)[which])
		if holder != 0 and holder != peer:
			if peer != Coop.my_id():
				Coop.send("quad_refused", [index, which], peer)
			return false
	_free_peer(peer)
	if which >= 0:
		var pair: Array = (seats.get(index, [0, 0]) as Array).duplicate()
		pair[which] = peer
		seats[index] = pair
	_send_seats()
	return true


## Host: `peer` is off every quad.
func release(peer: int) -> void:
	_free_peer(peer)
	_send_seats()


func _free_peer(peer: int) -> void:
	for index: int in seats.keys():
		var pair: Array = (seats[index] as Array).duplicate()
		for i in 2:
			if int(pair[i]) == peer:
				pair[i] = 0
		if int(pair[0]) == 0 and int(pair[1]) == 0:
			seats.erase(index)
		else:
			seats[index] = pair


## Host: forgets the seats of players who left.
func drop_missing_riders() -> void:
	if not Coop.is_active() or not Coop.is_host():
		return
	var changed := false
	for index: int in seats.keys():
		for peer: Variant in seats[index]:
			if int(peer) != 0 and not Coop.players.has(int(peer)):
				_free_peer(int(peer))
				changed = true
	if changed:
		_send_seats()


func _send_seats() -> void:
	if Coop.is_active() and Coop.is_host():
		Coop.send("quad_seats", seats)
	apply_seats(seats)


## Who sits where, for the world message.
func seats_table() -> Dictionary:
	return seats.duplicate(true)


## The seats as the host's game has them: sits down once a seat asked for
## is ours, and makes each quad someone else drives follow their game.
func apply_seats(table: Dictionary) -> void:
	seats = {}
	for key: Variant in table:
		seats[int(key)] = (table[key] as Array).duplicate()
	var me := Coop.my_id()
	if not _claim.is_empty():
		# Someone else's seat may come first: this one waits for its answer.
		var index := int(_claim[0])
		var which := int(_claim[1])
		var pair: Array = seats.get(index, [0, 0])
		if int(pair[which]) == me and index < quads.size() and not riding:
			_sit(quads[index], which)
	elif riding and is_instance_valid(ride) and Coop.is_active():
		var pair: Array = seats.get(quads.find(ride), [0, 0])
		if int(pair[seat]) != me:
			# The host's game has us off (a new day, a seat lost).
			if seat == DRIVER:
				ride.hold()
			_step_off()
	for i in quads.size():
		var driver := _driver_of(quads[i])
		quads[i].set_remote(driver != 0 and driver != me)
		quads[i].ridden = driver != 0
	_update_prompts()


func _driver_of(q: Quad) -> int:
	var pair: Array = seats.get(quads.find(q), [0, 0])
	return int(pair[0])


## The seat node `peer` sits on (on this game's quads), or null on foot:
## the others' figures are put there.
func rider_seat(peer: int) -> Node3D:
	for index: int in seats:
		var pair: Array = seats[index]
		if index >= quads.size():
			continue
		if int(pair[0]) == peer:
			return quads[index].seat
		if int(pair[1]) == peer:
			return quads[index].back_seat
	return null


## The host's game said no to the seat asked for ("quad_refused").
func claim_refused(data: Array) -> void:
	if not _claim.is_empty() and int(_claim[0]) == int(data[0]) and int(_claim[1]) == int(data[1]):
		_claim = []
		toast_requested.emit(text("taken"))


## Where the driver's game has quad `index` (Coop "quad").
func apply_sync(data: Array) -> void:
	var index := int(data[0])
	if index < 0 or index >= quads.size() or (riding and seat == DRIVER and ride == quads[index]):
		return
	_applying = true
	quads[index].follow(data[1], float(data[2]), float(data[3]), float(data[4]), float(data[5]), bool(data[6]), bool(data[7]))
	_applying = false


## Where quad `index` was left (Coop "quad_park").
func apply_park(data: Array) -> void:
	var index := int(data[0])
	if index < 0 or index >= quads.size() or (riding and seat == DRIVER and ride == quads[index]):
		return
	_applying = true
	var q := quads[index]
	var xf: Transform3D = data[1]
	q.stop_engine(false)
	q.set_lights_switch(bool(data[2]))
	if q.remote:
		q.follow(xf, 0.0, 0.0, 0.0, 0.0, false, bool(data[2]))
	else:
		q.place(xf.origin, Player.heading_of(xf.basis))
	_applying = false


## A parked quad's headlight switch, flipped on another game.
func apply_lights(data: Array) -> void:
	var index := int(data[0])
	if index >= 0 and index < quads.size():
		_applying = true
		quads[index].set_lights_switch(bool(data[1]), true)
		_applying = false


## "Ride the quad", "Ride behind Sam", or "Get off" for the one this
## player is on.
func _update_prompts() -> void:
	for q in quads:
		if not is_instance_valid(q):
			continue
		if riding and ride == q:
			q.interactable.prompt = text("get_off")
			continue
		var driver := _driver_of(q)
		q.interactable.prompt = text("ride") if driver == 0 or not texts.has("ride_behind") \
			else text("ride_behind") % Coop.name_of(driver)


# --- Riding -----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not _claim.is_empty():
		_claim_age += delta
		if _claim_age > CLAIM_WAIT:
			_claim = []
	if not riding:
		return
	if not is_instance_valid(ride) or (player.seat != ride.seat and player.seat != ride.back_seat):
		riding = false
		ride = null
		riding_changed.emit(false)
		return
	if seat == PASSENGER:
		# Behind someone else: off when it stops near trouble, like them.
		if threat_reason(ride) != "" and absf(ride.speed()) < STOPPED:
			toast_requested.emit(text("stop_threat"))
			_step_off()
		return
	var q := ride
	if Coop.is_active():
		_sync_in -= delta
		if _sync_in <= 0.0:
			_sync_in = SYNC_EVERY
			Coop.send("quad", [quads.find(q), q.global_transform, q.drive.speed, q.drive.steer, q.drive.revs,
				q.throttle_input(), q.running, q.lights_switch], 0, false)
	if not _leaving and threat_reason(q) != "":
		_leaving = true
		q.stop_engine(true)
		toast_requested.emit(text("stop_threat"))
	var frozen := not player.can_process()
	if frozen:
		q.hold()
	if _leaving:
		q.braking = true
		q.set_controls(0.0, 0.0)
		if absf(q.speed()) < STOPPED and not frozen:
			_step_off()
		return
	var held := frozen or player.hold_still or player.busy
	q.braking = held
	if held:
		q.set_controls(0.0, 0.0)
		return
	q.set_controls(Input.get_axis(&"move_back", &"move_forward"), Input.get_axis(&"move_left", &"move_right"))
	if not _lights_hint_given and q.running and not q.lights_switch \
			and TimeOfDay.sun_elevation_deg() < DARK_SUN_DEG:
		_lights_hint_given = true
		toast_requested.emit(text("lights_hint"))


## Why Cal won't ride right now ("" if nothing): "threat" while an animal is
## stressed or charging, "encounter" near a story encounter's animal.
func threat_reason(q: Quad = null) -> String:
	if ThreatDirector.level >= THREAT_LEVEL:
		return "threat"
	if q == null:
		q = ride if riding and is_instance_valid(ride) else quad
	var at := q.global_position if q != null and is_instance_valid(q) else player.global_position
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


func _on_bumped(strength: float, q: Quad) -> void:
	if riding and ride == q:
		player.jolt(minf(strength * 0.3, 3.0))
	var volume := linear_to_db(clampf(strength / 9.0, 0.12, 1.0))
	AudioDirector.play_sfx_at("sfx/body_thud_01", q.global_position + Vector3.UP * 0.5, volume, 6.0)


func _on_refused(reason: StringName, q: Quad) -> void:
	if reason == &"water":
		AudioDirector.play_sfx_at("sfx/water_splash_01", q.global_position, -10.0, 6.0)
		toast_requested.emit(text("too_deep"))
	else:
		toast_requested.emit(text("keep_out"))
