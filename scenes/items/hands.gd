class_name Hands
extends Node
## What Cal carries and holds: the hotbar of the day's items (keys 1-9, the
## wheel, Q and R), and using the held one with the mouse. Shouting (G),
## howling (H) and the headlamp (F) work with any item in hand.

signal noise_made(origin: Vector3, loudness: float, sound: StringName)
signal first_aid_used

const SPRAY_RANGE := 9.0
const SPRAY_CONE_DEG := 32.0
const SPRAYS_PER_DAY := 10

var ui: GameUI
var camera: Camera3D
var player: Player
var receiver: TelemetryReceiver
var photo: PhotoCamera
var selected: int = 0
## Set while menus, cards or choices are up.
var blocked: bool = false
var sprays_left: int = SPRAYS_PER_DAY
var _headlamp: SpotLight3D
var _shout_cooldown: float = 0.0
## Items Cal carries in their arms, shown in view while held.
const CARRIED := ["food_bag"]
var _carried: Node3D
var _carried_id: String = ""
var _had: Array[String] = []
## Set while Cal's hands are busy with something else: what they carry is
## put out of view.
var _stowed: bool = false


func setup(p_ui: GameUI, p_player: Player, p_camera: Camera3D) -> void:
	ui = p_ui
	player = p_player
	camera = p_camera
	receiver = TelemetryReceiver.new()
	receiver.ui = ui
	receiver.camera = camera
	add_child(receiver)
	photo = PhotoCamera.new()
	photo.ui = ui
	photo.camera = camera
	add_child(photo)
	_headlamp = SpotLight3D.new()
	_headlamp.name = "Headlamp"
	_headlamp.light_color = Color("fff1d6")
	_headlamp.light_energy = 6.0
	_headlamp.spot_range = 50.0
	_headlamp.spot_angle = 36.0
	_headlamp.spot_angle_attenuation = 1.6
	_headlamp.spot_attenuation = 0.55
	_headlamp.shadow_enabled = true
	_headlamp.visible = false
	camera.add_child(_headlamp)
	_headlamp.position = Vector3(0.0, 0.08, 0.0)
	GameState.items_changed.connect(_refresh)
	_refresh()


func items() -> Array[String]:
	return GameState.items


func held() -> String:
	var list := items()
	return "" if list.is_empty() else list[clampi(selected, 0, list.size() - 1)]


func select(index: int) -> void:
	var list := items()
	if list.is_empty():
		return
	selected = wrapi(index, 0, list.size())
	_refresh()


func select_item(item: String) -> void:
	var index := items().find(item)
	if index >= 0:
		select(index)


func headlamp_on() -> bool:
	return _headlamp.visible


func set_headlamp(on: bool) -> void:
	_headlamp.visible = on and GameState.has_item("headlamp")


## Puts what Cal carries out of view while their hands do something else
## (FirstPersonArms), and back after.
func set_stowed(on: bool) -> void:
	_stowed = on
	if _carried:
		_carried.visible = not on


func new_day() -> void:
	sprays_left = SPRAYS_PER_DAY
	selected = 0
	_refresh()


func _refresh() -> void:
	# Something carried in the arms is taken in hand the moment it's picked up.
	for id: String in CARRIED:
		if GameState.has_item(id) and id not in _had:
			selected = items().find(id)
	_had = items().duplicate()
	var item := held()
	_show_carried(item if item in CARRIED else "")
	receiver.set_active(item == "telemetry")
	ui.show_compass(item == "compass")
	if item != "camera":
		photo.set_raised(false)
	ui.set_hotbar(items(), clampi(selected, 0, maxi(items().size() - 1, 0)))
	if not GameState.has_item("headlamp"):
		_headlamp.visible = false


## Shows `id` held low in front of Cal (or nothing for "").
func _show_carried(id: String) -> void:
	if id == _carried_id:
		return
	if _carried:
		_carried.queue_free()
		_carried = null
	_carried_id = id
	if id == "" or camera == null:
		return
	_carried = PropFactory.build(id)
	_carried.name = "Carried"
	camera.add_child(_carried)
	# Low at the right, the top of it in view, the rest below the frame.
	_carried.position = Vector3(0.34, -0.6, -0.72)
	_carried.rotation_degrees = Vector3(8.0, -30.0, 6.0)
	_carried.scale = Vector3.ONE * 0.85
	_carried.visible = not _stowed
	for mesh: MeshInstance3D in _carried.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_shout_cooldown = maxf(_shout_cooldown - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if blocked or get_tree().paused or (player and player.busy):
		return
	for i in 9:
		if event.is_action_pressed(StringName("item_%d" % (i + 1))):
			select(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"next_item"):
		select(selected + 1)
	elif event.is_action_pressed(&"previous_item"):
		select(selected - 1)
	elif event.is_action_pressed(&"headlamp"):
		if GameState.has_item("headlamp"):
			set_headlamp(not _headlamp.visible)
			AudioDirector.play_sfx("sfx/metal_clink_01", -12.0)
	elif event.is_action_pressed(&"shout"):
		shout()
	elif event.is_action_pressed(&"howl"):
		howl()
	elif event.is_action_pressed(&"use_item"):
		use_held()
	elif event.is_action_pressed(&"aim_item"):
		aim_held(true)
	elif event.is_action_released(&"aim_item"):
		aim_held(false)


func use_held() -> void:
	match held():
		"telemetry":
			receiver.take_bearing()
		"camera":
			photo.take_photo()
		"bear_spray":
			spray()
		"air_horn":
			air_horn()
		"map":
			ui.open_map()
		"compass":
			ui.show_toast("Heading %d°" % roundi(TelemetryReceiver.bearing_of(-camera.global_basis.z)))
		"headlamp":
			set_headlamp(not _headlamp.visible)
		"radio":
			if GameState.is_set("radio_dead"):
				ui.show_toast("The radio is dead.")
			else:
				AudioDirector.play_sfx("sfx/radio_squelch_02", -6.0)
				ui.show_toast("Only static. Ruth calls on the cabin radio.")
		"first_aid_kit":
			first_aid_used.emit()
		"sample_kit":
			ui.show_toast("Find a sample, look at it and press E to bag it.")
		"satellite_messenger":
			AudioDirector.play_sfx("sfx/electric_crackle_01", -10.0)
			ui.show_toast("Check-in sent: position and \"OK\".")


func aim_held(on: bool) -> void:
	match held():
		"camera":
			photo.set_raised(on)
		"telemetry":
			if on:
				receiver.next_channel()


func spray() -> void:
	if sprays_left <= 0:
		ui.show_toast("The can is empty.")
		return
	sprays_left -= 1
	AudioDirector.play_sfx("sfx/bear_spray_hiss_01", 0.0)
	var origin := camera.global_position
	var forward := -camera.global_basis.z
	_spray_cloud(origin + forward * 0.6, forward)
	for node in get_tree().get_nodes_in_group(&"animal"):
		var animal := node as Node3D
		if animal == null or not animal.has_method("hit_by_spray"):
			continue
		var to := animal.global_position + Vector3(0.0, 0.8, 0.0) - origin
		if to.length() <= SPRAY_RANGE and rad_to_deg(forward.angle_to(to)) <= SPRAY_CONE_DEG:
			animal.call("hit_by_spray", origin)
	ui.show_toast("Bear spray: %d burst%s left." % [sprays_left, "" if sprays_left == 1 else "s"])


func air_horn() -> void:
	AudioDirector.play_sfx("sfx/air_horn_01", 2.0)
	make_noise(camera.global_position, 1.0, &"air_horn", 180.0)


func shout() -> void:
	if _shout_cooldown > 0.0:
		return
	_shout_cooldown = 1.2
	AudioDirector.play_sfx("sfx/scream_distant_01", -8.0, 0.92)
	ui.show_toast("\"Hey! Hey bear! Go on!\"")
	make_noise(camera.global_position, 0.6, &"shout", 70.0)


func howl() -> void:
	if _shout_cooldown > 0.0:
		return
	_shout_cooldown = 4.0
	AudioDirector.play_sfx("animals/wolf_howl_02", -10.0, 0.82)
	ui.show_toast("You cup your hands and howl.")
	make_noise(camera.global_position, 0.7, &"howl", 2200.0)


## Every animal within `radius` hears it.
func make_noise(origin: Vector3, loudness: float, sound: StringName, radius: float) -> void:
	for node in get_tree().get_nodes_in_group(&"animal"):
		var animal := node as Node3D
		if animal and animal.has_method("hear_noise") and animal.global_position.distance_to(origin) <= radius:
			animal.call("hear_noise", origin, loudness, sound)
	noise_made.emit(origin, loudness, sound)


func _spray_cloud(at: Vector3, forward: Vector3) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = 70
	particles.lifetime = 1.6
	particles.explosiveness = 0.85
	particles.direction = Vector3(0.0, 0.0, -1.0)
	particles.spread = 14.0
	particles.initial_velocity_min = 7.0
	particles.initial_velocity_max = 11.0
	particles.damping_min = 6.0
	particles.damping_max = 8.0
	particles.gravity = Vector3(0.0, 0.3, 0.0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.4
	var mesh := SphereMesh.new()
	mesh.radius = 0.25
	mesh.height = 0.5
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.55, 0.3, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	particles.mesh = mesh
	get_tree().current_scene.add_child(particles)
	particles.global_position = at
	particles.global_basis = Basis.looking_at(forward, Vector3.UP)
	particles.emitting = true
	get_tree().create_timer(3.0).timeout.connect(particles.queue_free)
