class_name WorldBuilder
extends Node3D
## Puts the basin's buildings in place (the research cabin, June's and Rook's
## cabins, Hollis's camp, the drill camp, the helipad, the trailhead, the mine
## with its tunnels, and June's goat pen with her goats) and the fixed objects
## the story's triggers can name: cabin_radio, cabin_bed, cabin_door,
## food_locker, june_cabin_bed, rook_cabin_bed and mine_entrance; the
## research cabin's windows open and shut (cabin_window_0 to _4). Anchors
## inside buildings override the matching places, so "cabin_desk" is wherever
## the desk really is.

signal enter_mine_requested
signal leave_mine_requested
signal fixture_used(id: String, mattered: bool)
## A fixture refused E (the bed with the door open): the text to show.
signal fixture_refused(text: String)
## Cal asked to build up the dead stove fire while feeding_stove_by_hand is
## on: whoever listens shows them doing it and lights it with
## set_cabin_light("cabin_stove", true, false, seconds).
signal stove_feeding_requested

## [building kind, place, place it faces ("" keeps +Z/-Z as built), anchor to
## put on the place ("" = the building's origin)].
const BUILDINGS: Array = [
	["research_cabin", "cabin_porch", "", "Anchor_porch"],
	["june_cabin", "june_cabin", "june_gate", ""],
	["rook_cabin", "rook_cabin", "rook_totems", ""],
	["outfitter_camp", "outfitter_camp", "trailhead", ""],
	["drill_camp", "drill_camp", "drill_road", ""],
	["helipad", "helipad", "", ""],
	["trailhead", "trailhead", "june_gate", ""],
	["mine_portal", "mine_entrance", "mine_tailings", "Anchor_outside"],
]
## Things in the research cabin Cal can use: [fixture id, anchor, prompt].
## The lights' prompts come from CABIN_LIGHTS; what Cal finds at the others
## is in data/system_text.json, shown by the director.
const CABIN_THINGS: Array = [
	["cabin_stove", "Anchor_stove", ""],
	["cabin_lamp", "Anchor_lamp", ""],
	["cabin_light", "Anchor_light", ""],
	["cabin_basin", "Anchor_basin", "Splash water on your face"],
	["cabin_shelves", "Anchor_shelves", "Look over the shelves"],
	["cabin_chart", "Anchor_chart", "Read the frequency chart"],
	["cabin_wall_map", "Anchor_wallmap", "Study the wall map"],
]
## The cabin's lights Cal can put out and light again: fixture id ->
## [nodes in the cabin, prompt while lit, prompt while out].
const CABIN_LIGHTS: Dictionary = {
	"cabin_stove": [["StoveFire", "StoveFlames"], "Let the fire burn down", "Build up the fire"],
	"cabin_lamp": [["LampLight", "LampFlame"], "Blow out the lamp", "Light the lamp"],
	"cabin_light": [["CabinLight", "LampPool", "Bulb"], "Switch off the light", "Switch on the light"],
}

## Places moved onto building anchors: [building, anchor, place, and true
## when a spawn there turns as the anchor does (a map on a wall)].
const ANCHORED_PLACES: Array = [
	["research_cabin", "Anchor_radio", "cabin_radio"],
	["research_cabin", "Anchor_desk", "cabin_desk", true],
	["research_cabin", "Anchor_bed", "cabin_bed"],
	["research_cabin", "Anchor_wall", "cabin_wall"],
	["research_cabin", "Anchor_door", "cabin_door"],
	["research_cabin", "Anchor_locker", "food_locker"],
	["research_cabin", "Anchor_food", "cabin_food"],
	["june_cabin", "Anchor_spawn", "june_cabin"],
	["rook_cabin", "Anchor_spawn", "rook_cabin"],
	["rook_cabin", "Anchor_yard", "rook_yard"],
	["mine_tunnels", "Anchor_mine_inside", "mine_inside"],
	["mine_tunnels", "Anchor_mine_fork", "mine_fork"],
	["mine_tunnels", "Anchor_mine_bats", "mine_bats"],
	["mine_tunnels", "Anchor_mine_wolverine", "mine_wolverine"],
	["mine_tunnels", "Anchor_mine_collapse", "mine_collapse"],
	["mine_tunnels", "Anchor_mine_skeleton", "mine_skeleton"],
	["mine_tunnels", "Anchor_mine_danny", "mine_danny"],
	["mine_tunnels", "Anchor_mine_air_shaft", "mine_air_shaft"],
	["drill_camp", "Anchor_lease_map", "drill_trailer_map", true],
	["drill_camp", "Anchor_rig", "drill_rig_front", true],
	["research_cabin", "Anchor_cards", "cabin_desk_cards", true],
]
## Doors that open and shut besides the research cabin's (HingedDoor):
## [fixture id, building, door node, anchor its E sits on].
const DOORS: Array = [
	["drill_trailer_door", "drill_camp", "TrailerDoor", "Anchor_trailer_door"],
]

## Where each bed target sleeps people (co-op): the building, its beds
## ([anchor, kind of bed]; Anchor_bunk2's only once set_party built it) and
## the floor spots where the crew's bedrolls go, one per player after the
## first.
const BED_SPOTS: Dictionary = {
	"cabin_bed": {"building": "research_cabin", "beds": [["Anchor_bed", "bunk"], ["Anchor_bunk2", "bunk"]], "floor": []},
	"june_cabin_bed": {"building": "june_cabin", "beds": [["Anchor_bed", "homestead"]],
		"floor": ["Anchor_floor1", "Anchor_floor2", "Anchor_floor3"]},
	"rook_cabin_bed": {"building": "rook_cabin", "beds": [["Anchor_bed", "cot"]],
		"floor": ["Anchor_floor1", "Anchor_floor2", "Anchor_floor3"]},
}
## Each kind of bed, in its anchor's space: the middle of each berth's
## mattress top (bottom bunk first), which way the head lies (+1 toward +Z)
## and where someone getting up stands.
const BED_KINDS: Dictionary = {
	"bunk": {"berths": [Vector3(0, 0.53, 0), Vector3(0, 1.58, 0)], "head": 1.0, "stand": Vector3(-0.85, 0, 0.45)},
	"homestead": {"berths": [Vector3(0, 0.62, 0)], "head": -1.0, "stand": Vector3(1.15, 0, 0.3)},
	"cot": {"berths": [Vector3(0, 0.58, 0)], "head": 1.0, "stand": Vector3(-0.9, 0, 0.3)},
	"bedroll": {"berths": [Vector3(0, 0.12, 0)], "head": 1.0, "stand": Vector3(-0.75, 0, 0.3)},
}

## Meters from Cal's eyes within which the basin and the stove can be used:
## close, as Cal's hands have to reach them.
const HANDS_REACH: Dictionary = {"cabin_basin": 1.5, "cabin_stove": 1.6}
## The stove's crackle at full fire.
const CRACKLE_DB := -12.0
## Outdoors heard through an open window: wind in the trees, quiet, only
## near it.
const WINDOW_AIR := "res://audio/ambience/wind_trees_loop.ogg"
const WINDOW_AIR_DB := -14.0

var buildings: Dictionary[String, Node3D] = {}
var fixtures: Dictionary[String, Interactable] = {}
## The doors from DOORS, by fixture id.
var doors: Dictionary[String, HingedDoor] = {}
## How many players the cabins are set up for (set_party).
var party: int = 1
## Co-op: what E on a bed does first (see Interactable.intercept).
var _sleep_hook: Callable = Callable()
## The second bunk and the bedrolls set_party put out: anchor path -> node.
var _extra_beds: Dictionary[String, Node3D] = {}
var _locker_busy: bool = false
var _door_tween: Tween
## Where the research cabin's door is swinging to while _door_tween runs.
var _door_target: bool = false
var _windows_open: Array[bool] = []
var _window_tweens: Dictionary[int, Tween] = {}
## data/system_text.json "cabin_window": the windows' prompts.
var _window_text: Dictionary = {}
var _lights_on: Dictionary = {}
var _crackle: AudioStreamPlayer3D
## True while the food locker is taking Cal's food bag.
var storing_food: bool = false
## When on, "Build up the fire" emits stove_feeding_requested instead of
## lighting the stove at once (the game shows Cal's hands doing it).
var feeding_stove_by_hand: bool = false
var _fire_tween: Tween
var _restock_check: float = 0.0


func build() -> void:
	for spec: Array in BUILDINGS:
		_place_building(spec[0], spec[1], spec[2], spec[3])
	var tunnels := PropFactory.build("mine_tunnels")
	tunnels.name = "MineTunnels"
	add_child(tunnels)
	tunnels.global_position = Places.MINE_ORIGIN
	buildings["mine_tunnels"] = tunnels
	for spec: Array in ANCHORED_PLACES:
		var anchor := anchor_of(spec[0], spec[1])
		if anchor:
			var turned := spec.size() > 3 and bool(spec[3])
			Places.override(spec[2], anchor.global_position, anchor.global_rotation.y if turned else NAN)
	_add_fixtures()
	_add_waterfall()
	_still_lakes()
	_add_goat_pen()


## June's goats in their pen behind her gate, there every day.
func _add_goat_pen() -> void:
	if not Places.exists("june_pen") or not Places.exists("june_gate"):
		return
	var pen := GoatPen.new()
	pen.name = "GoatPen"
	add_child(pen)
	pen.place_at(Places.position("june_pen"), Places.position("june_gate"))
	pen.build()
	buildings["goat_pen"] = pen
	var goats := JuneGoats.new(pen)
	goats.name = "JuneGoats"
	pen.add_child(goats)


## Lakes share the river's water material but have no current. The river's
## strip is subdivided so its surface can carry waves.
func _still_lakes() -> void:
	var river := get_parent().get_node_or_null("World/RiverWater") as MeshInstance3D
	if river and river.mesh:
		river.mesh = RiverSurface.densify(river.mesh)
	for node in get_tree().get_nodes_in_group(&"water"):
		var surface := node as GeometryInstance3D
		if surface and String(surface.name).begins_with("Lake"):
			surface.set_instance_shader_parameter(&"flow", 0.0)


## The waterfall: a falling sheet of water where Hollow River steps down at
## the head of the gorge, with spray and its roar.
func _add_waterfall() -> void:
	var river := get_parent().get_node_or_null("World/River") as Path3D
	if river == null:
		return
	var curve := river.curve
	var near := Places.position("waterfall")
	var best := -1
	var best_drop := 2.0
	for i in curve.point_count - 1:
		var a := curve.get_point_position(i)
		var b := curve.get_point_position(i + 1)
		if Vector2(a.x - near.x, a.z - near.z).length() > 90.0:
			continue
		var drop := a.y - b.y
		if drop > best_drop:
			best_drop = drop
			best = i
	if best < 0:
		return
	var top := curve.get_point_position(best)
	var bottom := curve.get_point_position(best + 1)
	var mid := (top + bottom) * 0.5
	var flow := Vector3(bottom.x - top.x, 0.0, bottom.z - top.z).normalized()
	var sheet := MeshInstance3D.new()
	sheet.name = "Waterfall"
	var quad := QuadMesh.new()
	quad.size = Vector2(7.5, top.y - bottom.y + 1.5)
	sheet.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = _falling_water_shader()
	sheet.material_override = mat
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	sheet.global_position = Vector3(mid.x, mid.y + 0.2, mid.z)
	sheet.global_basis = Basis.looking_at(-flow, Vector3.UP)
	var mist := CPUParticles3D.new()
	mist.amount = 60
	mist.lifetime = 3.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(3.5, 0.3, 1.5)
	mist.direction = Vector3.UP
	mist.spread = 60.0
	mist.initial_velocity_min = 0.6
	mist.initial_velocity_max = 1.6
	mist.gravity = Vector3(0.0, 0.2, 0.0)
	mist.scale_amount_min = 1.0
	mist.scale_amount_max = 2.5
	var puff := SphereMesh.new()
	puff.radius = 0.6
	puff.height = 1.2
	puff.radial_segments = 8
	puff.rings = 4
	var puff_mat := StandardMaterial3D.new()
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.albedo_color = Color(0.8, 0.83, 0.84, 0.16)
	puff.material = puff_mat
	mist.mesh = puff
	add_child(mist)
	mist.global_position = bottom + Vector3(0.0, 0.5, 0.0)
	if ResourceLoader.exists("res://audio/ambience/waterfall_loop.ogg"):
		var roar := AudioStreamPlayer3D.new()
		var stream: AudioStream = load("res://audio/ambience/waterfall_loop.ogg")
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		roar.stream = stream
		roar.bus = &"Ambience"
		roar.unit_size = 10.0
		roar.max_distance = 160.0
		roar.volume_db = -3.0
		roar.autoplay = true
		add_child(roar)
		roar.global_position = mid


func _falling_water_shader() -> Shader:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque;
void fragment() {
	float streak = sin(UV.x * 90.0 + sin(UV.x * 13.0) * 4.0) * 0.5 + 0.5;
	float flow = fract(UV.y * 3.0 - TIME * 1.6 + streak * 0.35);
	float foam = smoothstep(0.55, 1.0, flow) * 0.6 + smoothstep(0.75, 1.0, UV.y) * 0.5;
	vec3 deep = vec3(0.24, 0.32, 0.34);
	ALBEDO = mix(deep, vec3(0.78, 0.8, 0.79), clamp(foam + streak * 0.25, 0.0, 1.0));
	ROUGHNESS = 0.35;
	SPECULAR = 0.3;
	float edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALPHA = 0.82 * edge;
}
"""
	return shader


## A building's anchor node, or null.
func anchor_of(building: String, anchor: String) -> Node3D:
	var node: Node3D = buildings.get(building)
	if node == null:
		return null
	return node.find_child(anchor, true, false) as Node3D


func _place_building(kind: String, place: String, facing: String, anchor_name: String) -> void:
	if not PropFactory.has(kind) or not Places.exists(place):
		push_warning("WorldBuilder: can't place %s at %s" % [kind, place])
		return
	var node := PropFactory.build(kind)
	node.name = kind.to_pascal_case()
	add_child(node)
	var target := Places.position(place)
	var basis := Basis.IDENTITY
	if facing != "" and Places.exists(facing):
		var to := Places.position(facing) - target
		to.y = 0.0
		if to.length() > 0.1:
			basis = Basis.looking_at(to.normalized(), Vector3.UP)
	node.global_basis = basis
	var offset := Vector3.ZERO
	if anchor_name != "":
		var anchor := node.find_child(anchor_name, true, false) as Node3D
		if anchor:
			offset = basis * anchor.position
	var origin := target - Vector3(offset.x, 0.0, offset.z)
	origin.y = Places.ground(origin.x, origin.z)
	if kind == "mine_portal":
		origin.y = Places.ground(target.x, target.z)
	node.global_position = origin
	buildings[kind] = node


func _add_fixtures() -> void:
	_fixture("cabin_radio", "research_cabin", "Anchor_radio", "Use the radio", true)
	var bed := _fixture("cabin_bed", "research_cabin", "Anchor_bed", "Sleep", true)
	# No sleeping with the door open: Cal has to shut it first.
	bed.refusal = _bed_refusal
	bed.refused.connect(func(text: String) -> void: fixture_refused.emit(text))
	var locker := _fixture("food_locker", "research_cabin", "Anchor_locker", "Open the food locker", true)
	locker.used.connect(_open_locker)
	# A method, not a lambda, so the connection goes when the builder does.
	GameState.items_changed.connect(_update_locker_prompt)
	var door := _fixture("cabin_door", "research_cabin", "Anchor_door", "Close the door", true)
	door.used.connect(_toggle_cabin_door)
	for spec: Array in DOORS:
		_add_door(spec[0], spec[1], spec[2], spec[3])
	_add_cabin_windows()
	for thing: Array in CABIN_THINGS:
		var it := _fixture(thing[0], "research_cabin", thing[1], thing[2], false)
		it.reach = float(HANDS_REACH.get(thing[0], it.reach))
		if CABIN_LIGHTS.has(thing[0]):
			it.used.connect(_use_cabin_light.bind(thing[0]))
	_stove_crackle()
	for id: String in CABIN_LIGHTS:
		set_cabin_light(id, true, true)
	_fixture("june_cabin_bed", "june_cabin", "Anchor_bed", "Sleep", true)
	_fixture("rook_cabin_bed", "rook_cabin", "Anchor_bed", "Sleep", true)
	# Which berths of its target each bed's E offers (co-op: see berths()).
	bed.set_meta(&"berths", [0, 1])
	fixtures["june_cabin_bed"].set_meta(&"berths", [0])
	fixtures["rook_cabin_bed"].set_meta(&"berths", [0])
	var entrance := _fixture("mine_entrance", "mine_portal", "Anchor_inside", "Enter the mine", true)
	entrance.reach = 4.0
	entrance.used.connect(func() -> void: enter_mine_requested.emit())
	var exit := Interactable.new()
	exit.name = "MineExit"
	exit.target_id = "mine_exit"
	exit.prompt = "Leave the mine"
	exit.reach = 3.5
	var inside := anchor_of("mine_tunnels", "Anchor_mine_inside")
	if inside:
		inside.add_child(exit)
		exit.position = Vector3(0.0, 1.2, 1.0)
	exit.used.connect(func() -> void: leave_mine_requested.emit())


func _fixture(id: String, building: String, anchor_name: String, prompt: String, from_step: bool) -> Interactable:
	var it := Interactable.new()
	it.name = "Fixture_" + id
	it.target_id = id
	it.prompt = prompt
	it.prompt_from_step = from_step
	var anchor := anchor_of(building, anchor_name)
	if anchor:
		anchor.add_child(it)
		it.position = Vector3(0.0, 0.9, 0.0)
	else:
		add_child(it)
		it.global_position = Places.position(id) + Vector3(0.0, 0.9, 0.0)
	it.use_finished.connect(func(mattered: bool) -> void: fixture_used.emit(id, mattered))
	fixtures[id] = it
	return it


## Swings the food locker's doors open with a creak, then shuts them.
func _open_locker() -> void:
	var cabin: Node3D = buildings.get("research_cabin")
	if cabin == null or _locker_busy:
		return
	var left := cabin.get_node_or_null("LockerDoors/HingeL") as Node3D
	var right := cabin.get_node_or_null("LockerDoors/HingeR") as Node3D
	if left == null or right == null:
		return
	_locker_busy = true
	var storing := GameState.carries("food_bag")
	storing_food = storing
	if storing:
		# Cal's food goes in: out of their hands at once, so the task moves on.
		GameState.remove_item("food_bag")
		GameState.set_flag("food_stored")
	var at := left.global_position
	AudioDirector.play_sfx_at("sfx/door_creak_01", at, -4.0, 4.0)
	var open := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	open.tween_property(left, "rotation:y", deg_to_rad(105.0), 0.7)
	open.tween_property(right, "rotation:y", deg_to_rad(-105.0), 0.7)
	if storing:
		await open.finished
		await _push_food_in(cabin)
		await get_tree().create_timer(0.6).timeout
	else:
		await get_tree().create_timer(2.6).timeout
	var shut := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	shut.tween_property(left, "rotation:y", 0.0, 0.45)
	shut.tween_property(right, "rotation:y", 0.0, 0.45)
	await shut.finished
	AudioDirector.play_sfx_at("sfx/metal_clink_01", at, -2.0, 4.0)
	_locker_busy = false
	storing_food = false


## The food bag slides off the locker's lip into the dark inside.
func _push_food_in(cabin: Node3D) -> void:
	var bag := PropFactory.build("food_bag")
	bag.name = "StoredFood"
	cabin.add_child(bag)
	bag.position = Vector3(5.25, 0.27, 4.8)
	bag.rotation_degrees.y = 160.0
	AudioDirector.play_sfx_at("sfx/cloth_rustle_01", bag.global_position, -6.0, 4.0)
	var slide := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	slide.tween_property(bag, "position:z", 4.05, 1.1)
	await slide.finished
	bag.queue_free()


func _update_locker_prompt() -> void:
	var locker: Interactable = fixtures.get("food_locker")
	if locker:
		locker.prompt = "Put the food bag in the locker" if GameState.carries("food_bag") else "Open the food locker"


func _use_cabin_light(id: String) -> void:
	var on := not cabin_light_on(id)
	if id == "cabin_stove" and on and feeding_stove_by_hand:
		stove_feeding_requested.emit()
	else:
		set_cabin_light(id, on)


## Which of CABIN_LIGHTS are lit: id -> bool.
func cabin_lights() -> Dictionary:
	return _lights_on.duplicate()


## True while one of CABIN_LIGHTS is lit.
func cabin_light_on(id: String) -> bool:
	return bool(_lights_on.get(id, true))


## Lights or puts out one of CABIN_LIGHTS (the stove burns down to embers).
## A stove lit with `grow_seconds` catches slowly: its flames, glow and
## crackle come up over that long. The sounds of lighting it are left to
## the caller then (they go with Cal's hands).
func set_cabin_light(id: String, on: bool, quiet: bool = false, grow_seconds: float = 0.0) -> void:
	var cabin: Node3D = buildings.get("research_cabin")
	if cabin == null or not CABIN_LIGHTS.has(id):
		return
	var spec: Array = CABIN_LIGHTS[id]
	for node_name: String in spec[0]:
		var node := cabin.get_node_or_null(node_name) as Node3D
		if node:
			node.visible = on
	_lights_on[id] = on
	var it: Interactable = fixtures.get(id)
	if it:
		it.prompt = str(spec[1] if on else spec[2])
	if id == "cabin_stove":
		_grow_fire(cabin, grow_seconds if on else 0.0)
		if _crackle:
			if on:
				_crackle.play()
			else:
				_crackle.stop()
		if not on:
			# The log Cal fed it burns away with the fire.
			var burnt := cabin.get_node_or_null("StoveLog")
			if burnt:
				burnt.queue_free()
		if grow_seconds > 0.0:
			return
	if quiet or it == null:
		return
	var at := it.global_position
	match id:
		"cabin_stove":
			AudioDirector.play_sfx_at("sfx/metal_clink_01", at, -10.0, 3.0)
			if on:
				AudioDirector.play_sfx_at("sfx/body_thud_01", at, -16.0, 3.0)
				AudioDirector.play_sfx_at("sfx/branch_snap_02", at, -18.0, 3.0)
		"cabin_lamp":
			AudioDirector.play_sfx_at("sfx/metal_clink_01" if on else "sfx/wind_gust_01", at, -16.0 if on else -30.0, 2.0)
		"cabin_light":
			AudioDirector.play_sfx_at("sfx/metal_clink_01", at, -18.0, 2.0)


## Brings the stove's flames, glow and crackle up from almost nothing over
## `seconds` (0: at full strength at once).
func _grow_fire(cabin: Node3D, seconds: float) -> void:
	var glow := cabin.get_node_or_null("StoveFire") as FlickerLight
	if _fire_tween and _fire_tween.is_valid():
		_fire_tween.kill()
	if glow:
		glow.strength = 1.0
	if _crackle:
		_crackle.volume_db = CRACKLE_DB
	if seconds <= 0.0 or glow == null:
		return
	glow.strength = 0.05
	_fire_tween = create_tween().set_parallel()
	_fire_tween.tween_property(glow, "strength", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _crackle:
		_crackle.volume_db = CRACKLE_DB - 24.0
		_fire_tween.tween_property(_crackle, "volume_db", CRACKLE_DB, seconds * 0.8).set_ease(Tween.EASE_OUT)


## Puts a fresh split log back on the stove wood once Cal has taken it,
## while they aren't looking that way.
func _process(delta: float) -> void:
	_restock_check -= delta
	if _restock_check > 0.0:
		return
	_restock_check = 1.0
	var cabin: Node3D = buildings.get("research_cabin")
	if cabin == null or cabin.get_node_or_null("StoveWood") != null:
		return
	var at := anchor_of("research_cabin", "Anchor_stove_wood")
	if at == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.is_position_in_frustum(at.global_position) \
			and camera.global_position.distance_to(at.global_position) < 12.0:
		return
	var wood := BuildingsCabins.firewood()
	wood.name = "StoveWood"
	wood.transform = at.transform
	cabin.add_child(wood)


## The stove's crackle, heard close to it while the fire burns.
func _stove_crackle() -> void:
	var it: Interactable = fixtures.get("cabin_stove")
	var stream := load("res://audio/ambience/stove_crackle_loop.ogg") as AudioStreamOggVorbis
	if it == null or stream == null:
		return
	stream.loop = true
	_crackle = AudioStreamPlayer3D.new()
	_crackle.name = "StoveCrackle"
	_crackle.stream = stream
	_crackle.bus = &"SFX"
	_crackle.volume_db = CRACKLE_DB
	_crackle.unit_size = 2.0
	_crackle.max_distance = 14.0
	it.add_child(_crackle)


# --- Beds for the party (co-op) ----------------------------------------------------

## Sets the cabins up for `players` (1 to 4): a second bunk in the research
## cabin from three players, and on June's and Rook's floors a bedroll for
## each player after the first.
func set_party(players: int) -> void:
	party = clampi(players, 1, 4)
	for target: String in BED_SPOTS:
		var spot: Dictionary = BED_SPOTS[target]
		var building := str(spot["building"])
		for bed: Array in spot["beds"]:
			if str(bed[0]) == "Anchor_bunk2":
				_set_extra_bed(building, "Anchor_bunk2", target, party >= 3, [2, 3])
		var floor: Array = spot["floor"]
		var first := 1
		for bed: Array in spot["beds"]:
			if str(bed[0]) != "Anchor_bunk2":
				first += (BED_KINDS[str(bed[1])]["berths"] as Array).size() - 1
		for i in floor.size():
			_set_extra_bed(building, str(floor[i]), target, i < party - 1, [first + i])


## The second bunk or a bedroll at `anchor`: put out (`wanted`) or taken in.
func _set_extra_bed(building: String, anchor_name: String, target: String, wanted: bool, offers: Array) -> void:
	var key := building + "/" + anchor_name
	var have: Node3D = _extra_beds.get(key)
	if have != null and not is_instance_valid(have):
		have = null
	if wanted == (have != null):
		return
	if not wanted:
		have.queue_free()
		_extra_beds.erase(key)
		return
	var anchor := anchor_of(building, anchor_name)
	if anchor == null:
		return
	var bunk := anchor_name == "Anchor_bunk2"
	var node := BuildingsCabins.bunk_bed() if bunk else PropsItems.bedroll()
	node.name = "Bunk2" if bunk else "Bedroll"
	anchor.add_child(node)
	var it := Interactable.new()
	it.name = "Sleep"
	it.target_id = target
	it.prompt = "Sleep"
	it.prompt_from_step = true
	it.position = Vector3(0.0, 0.9 if bunk else 0.35, 0.0)
	it.set_meta(&"berths", offers)
	it.intercept = _sleep_hook
	if target == "cabin_bed":
		it.refusal = _bed_refusal
		it.refused.connect(func(text: String) -> void: fixture_refused.emit(text))
	node.add_child(it)
	_extra_beds[key] = node


## What E on any bed does first (co-op lies down and waits for everyone).
func set_sleep_hook(hook: Callable) -> void:
	_sleep_hook = hook
	for id in BED_SPOTS:
		var it: Interactable = fixtures.get(id)
		if it:
			it.intercept = hook
	for node: Node3D in _extra_beds.values():
		if is_instance_valid(node):
			var it := node.get_node_or_null(^"Sleep") as Interactable
			if it:
				it.intercept = hook


## Where people sleep for a bed target, in order: the beds' berths (bottom
## bunk first), then the bedrolls set out. Each is {"xf": the middle of the
## mattress's top, its -Z toward the feet; "stand": where someone getting
## up stands}.
func berths(target: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var spot: Dictionary = BED_SPOTS.get(target, {})
	if spot.is_empty():
		return out
	var building := str(spot["building"])
	for bed: Array in spot["beds"]:
		var anchor := anchor_of(building, str(bed[0]))
		if anchor == null or (str(bed[0]) == "Anchor_bunk2" and not _extra_beds.has(building + "/Anchor_bunk2")):
			continue
		_add_berths(out, anchor.global_transform, BED_KINDS[str(bed[1])])
	for anchor_name: String in spot["floor"]:
		if _extra_beds.has(building + "/" + anchor_name):
			var anchor := anchor_of(building, anchor_name)
			if anchor:
				_add_berths(out, anchor.global_transform, BED_KINDS["bedroll"])
	return out


static func _add_berths(out: Array[Dictionary], at: Transform3D, kind: Dictionary) -> void:
	var basis := at.basis.orthonormalized()
	if float(kind["head"]) < 0.0:
		basis = basis * Basis(Vector3.UP, PI)
	for middle: Vector3 in kind["berths"]:
		out.append({"xf": Transform3D(basis, at * middle), "stand": at * (kind["stand"] as Vector3)})


## Why the research cabin's bed won't do yet: the door stands open.
func _bed_refusal() -> String:
	if not cabin_door_open():
		return ""
	var text: Variant = Content.load_json("res://data/system_text.json")
	return str((text as Dictionary).get("bed_door_open", "")) if text is Dictionary else ""


## The research cabin's door, open or shut whenever Cal likes.
func _toggle_cabin_door() -> void:
	set_cabin_door(not cabin_door_open())


## True while the research cabin's door stands open, or is swinging open
## (so co-op never reads a door caught mid-swing as the old state).
func cabin_door_open() -> bool:
	if _door_tween and _door_tween.is_valid() and _door_tween.is_running():
		return _door_target
	var hinge := _door_hinge()
	return hinge != null and absf(hinge.rotation_degrees.y) > 45.0


## Swings the research cabin's door open or shut, with a creak or a thud.
func set_cabin_door(open: bool, instant: bool = false) -> void:
	var hinge := _door_hinge()
	if hinge == null:
		return
	var target := deg_to_rad(BuildingsCabins.DOOR_OPEN_DEG if open else 0.0)
	if _door_tween and _door_tween.is_valid():
		_door_tween.kill()
	_door_target = open
	if instant:
		hinge.rotation.y = target
	else:
		_door_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_door_tween.tween_property(hinge, "rotation:y", target, 0.6 if open else 0.5)
		AudioDirector.play_sfx_at("sfx/door_creak_01", hinge.global_position, -6.0, 4.0)
		if not open:
			_door_tween.tween_callback(func() -> void:
				AudioDirector.play_sfx_at("sfx/door_close_01", hinge.global_position, -4.0, 4.0))
	var door: Interactable = fixtures.get("cabin_door")
	if door:
		door.prompt = "Open the door" if not open else "Close the door"


## A door from DOORS: E opens and shuts it. Starts shut.
func _add_door(id: String, building: String, door_name: String, anchor_name: String) -> void:
	var house: Node3D = buildings.get(building)
	var door := house.get_node_or_null(door_name) as HingedDoor if house else null
	if door == null:
		return
	var it := _fixture(id, building, anchor_name, "", false)
	it.reach = 2.4
	doors[id] = door
	it.used.connect(func() -> void: set_door(id, not door.is_open))
	set_door(id, false, true)


## Opens or shuts a door from DOORS (`instant`: no swing or sound).
func set_door(id: String, open: bool, instant: bool = false) -> void:
	var door: HingedDoor = doors.get(id)
	if door == null:
		return
	if door.is_open != open or instant:
		door.set_open(open, instant)
	var it: Interactable = fixtures.get(id)
	if it:
		it.prompt = "Close the door" if open else "Open the door"


## Which of the doors from DOORS stand open: fixture id -> bool.
func doors_open() -> Dictionary:
	var out := {}
	for id: String in doors:
		out[id] = doors[id].is_open
	return out


## The research cabin's screen door (ScreenDoor) torn off and lying in the
## grass, or hung. Tearing it off sets the code flag "screen_door_torn"; the
## night-2 bear does it (WorldEvents), and from day 3 it stays off.
func set_screen_door_torn(torn: bool, quiet: bool = true) -> void:
	var door := screen_door()
	if door == null or door.torn == torn:
		return
	if torn:
		GameState.set_flag("screen_door_torn")
	door.set_torn(torn, _screen_door_rest(), quiet)


func screen_door() -> ScreenDoor:
	var cabin: Node3D = buildings.get("research_cabin")
	return cabin.get_node_or_null("ScreenDoor") as ScreenDoor if cabin else null


## Where the torn screen door lies: face up in the grass west of the porch,
## flung a little askew (the hinge corner at the porch's front corner).
func _screen_door_rest() -> Transform3D:
	var cabin: Node3D = buildings.get("research_cabin")
	var at := cabin.to_global(Vector3(-2.85, 0.0, 6.0))
	at.y = Places.ground(at.x, at.z) + 0.04
	var lie := Basis(Vector3.UP, deg_to_rad(12.0)) * Basis(Vector3.RIGHT, deg_to_rad(-90.0)) \
		* Basis(Vector3.FORWARD, deg_to_rad(3.0))
	return Transform3D((cabin.global_basis * lie).orthonormalized(), at)


func _door_hinge() -> Node3D:
	var cabin: Node3D = buildings.get("research_cabin")
	return cabin.get_node_or_null("DoorHinge") as Node3D if cabin else null


# --- The research cabin's windows ---------------------------------------------

## Each of the research cabin's windows is a fixture, "cabin_window_<i>",
## that slides its lower sash up or down (BuildingsCabins._sash_windows).
## They start shut.
func _add_cabin_windows() -> void:
	var text: Variant = Content.load_json("res://data/system_text.json")
	_window_text = (text as Dictionary).get("cabin_window", {}) if text is Dictionary else {}
	_windows_open.clear()
	var cabin: Node3D = buildings.get("research_cabin")
	if cabin == null:
		return
	while cabin.has_node("Window%d" % _windows_open.size()):
		var i := _windows_open.size()
		_windows_open.append(false)
		var it := _fixture("cabin_window_%d" % i, "research_cabin", "Anchor_window%d" % i, "", false)
		# Picked only when looked at: the radio and the basin sit right
		# under windows.
		it.aim_radius = 0.3
		it.reach = 2.2
		it.used.connect(_toggle_cabin_window.bind(i))
		_update_window_prompt(i)


## How many windows the research cabin has.
func cabin_window_count() -> int:
	return _windows_open.size()


## True while the research cabin's window `index` stands open.
func cabin_window_open(index: int) -> bool:
	return index >= 0 and index < _windows_open.size() and _windows_open[index]


## Which of the research cabin's windows are open, in order (mid-day saves).
func cabin_windows() -> Array[bool]:
	return _windows_open.duplicate()


## Opens or shuts the research cabin's windows as saved by cabin_windows(),
## at once. Windows the list doesn't cover stay as they are.
func set_cabin_windows(states: Array) -> void:
	for i in mini(states.size(), _windows_open.size()):
		set_cabin_window(i, bool(states[i]), true)


func _toggle_cabin_window(index: int) -> void:
	set_cabin_window(index, not cabin_window_open(index))


## Slides window `index`'s lower sash up (open) or down (shut): the lock's
## click, the wood scraping in its track, a knock as it lands on the sill;
## and outdoors comes in, a breeze in the trees just by the open window.
func set_cabin_window(index: int, open: bool, instant: bool = false) -> void:
	var window := _cabin_window(index)
	if window == null:
		return
	var sash := window.get_node("LowerSash") as Node3D
	var air := _window_air(window)
	var lift := BuildingsCabins.SASH_LIFT if open else 0.0
	var air_db := WINDOW_AIR_DB if open else -60.0
	var old: Tween = _window_tweens.get(index)
	if old and old.is_valid():
		old.kill()
	var was_open := _windows_open[index]
	_windows_open[index] = open
	_update_window_prompt(index)
	if open and not air.playing:
		air.play(randf() * 60.0)
	if instant:
		sash.position.y = lift
		air.volume_db = air_db
		if not open:
			air.stop()
		return
	if open == was_open and is_equal_approx(sash.position.y, lift):
		return
	var at := window.global_transform * BuildingsCabins.SASH_PROMPT
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_window_tweens[index] = tween
	tween.tween_property(sash, "position:y", lift, 0.7 if open else 0.55)
	tween.parallel().tween_property(air, "volume_db", air_db, 1.2 if open else 0.6)
	if open:
		AudioDirector.play_sfx_at("sfx/metal_clink_01", at, -12.0, 2.0)
		AudioDirector.play_sfx_at("sfx/timber_creak_01", at, -14.0, 2.5)
	else:
		AudioDirector.play_sfx_at("sfx/timber_creak_01", at, -15.0, 2.5)
		tween.tween_callback(func() -> void:
			AudioDirector.play_sfx_at("sfx/body_thud_01", at, -20.0, 2.0)
			AudioDirector.play_sfx_at("sfx/metal_clink_01", at, -14.0, 2.0)
			air.stop())


func _update_window_prompt(index: int) -> void:
	var it: Interactable = fixtures.get("cabin_window_%d" % index)
	if it:
		it.prompt = str(_window_text.get("close" if cabin_window_open(index) else "open", ""))


func _cabin_window(index: int) -> Node3D:
	var cabin: Node3D = buildings.get("research_cabin")
	return cabin.get_node_or_null("Window%d" % index) as Node3D if cabin and index >= 0 else null


## The quiet outdoor air at a window (made the first time it opens).
func _window_air(window: Node3D) -> AudioStreamPlayer3D:
	var air := window.get_node_or_null("Air") as AudioStreamPlayer3D
	if air:
		return air
	air = AudioStreamPlayer3D.new()
	air.name = "Air"
	var stream := (load(WINDOW_AIR) as AudioStream).duplicate() as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	air.stream = stream
	air.bus = &"Ambience"
	air.volume_db = -60.0
	air.unit_size = 1.5
	air.max_distance = 9.0
	air.position = Vector3(0.0, 0.2, 0.1)
	window.add_child(air)
	return air
