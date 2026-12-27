class_name Hands
extends Node
## What Cal carries and holds: the hotbar of the day's items (keys 1-9, the
## wheel, Q and R), and using the held one with the mouse. Shouting (G),
## howling (H) and the headlamp (F) work with any item in hand.

signal noise_made(origin: Vector3, loudness: float, sound: StringName)
## The same, with how far it carries (co-op sends it to the host's animals).
signal noise_spread(origin: Vector3, loudness: float, sound: StringName, radius: float)
signal first_aid_used

const SPRAY_RANGE := 9.0
const SPRAY_CONE_DEG := 32.0
const SPRAYS_PER_DAY := 10

## The headlamp's beam outdoors: brightness, reach, cone and falloff.
const LAMP_ENERGY := 6.0
const LAMP_RANGE := 50.0
const LAMP_ANGLE := 36.0
const LAMP_FALLOFF := 0.55
## In the mine, where it is the only light: brighter and wider, and with no
## falloff along its reach. The painterly shaders take a light's attenuation
## below one half for shadow, so with the outdoor falloff the beam would end
## some 3.5 m out; the mine's fog (DayNight) fades it down the tunnel instead.
const MINE_LAMP_ENERGY := 9.0
const MINE_LAMP_RANGE := 34.0
const MINE_LAMP_ANGLE := 44.0
const MINE_LAMP_FALLOFF := 0.0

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
## Set while Cal rides the quad: both hands are on the bars, so what they
## carry is out of view, and only the headlamp and shouting work.
var riding: bool = false
## Items Cal carries in their arms, shown in view while held.
const CARRIED := ["food_bag"]
var _carried: Node3D
var _carried_id: String = ""
var _had: Array[String] = []
## Set while Cal's hands are busy with something else: what they carry is
## put out of view.
var _stowed: bool = false
## Cal's arms in view (FirstPersonArms): howling cups the hands round the
## mouth and tips the head back. Without them the howl is only heard.
var arms: FirstPersonArms:
	set(value):
		if arms and arms.cue.is_connected(_on_arms_cue):
			arms.cue.disconnect(_on_arms_cue)
		arms = value
		if arms:
			arms.cue.connect(_on_arms_cue)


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
	_headlamp.light_energy = LAMP_ENERGY
	_headlamp.spot_range = LAMP_RANGE
	_headlamp.spot_angle = LAMP_ANGLE
	_headlamp.spot_angle_attenuation = 1.6
	_headlamp.spot_attenuation = LAMP_FALLOFF
	_headlamp.shadow_enabled = true
	_headlamp.visible = false
	camera.add_child(_headlamp)
	_headlamp.position = Vector3(0.0, 0.08, 0.0)
	# The beam's spill: short enough to light only Cal's own hands up close
	# (cupped to howl, say), not the ground.
	var spill := OmniLight3D.new()
	spill.name = "Spill"
	spill.light_color = _headlamp.light_color
	spill.light_energy = 0.28
	spill.omni_range = 0.75
	spill.omni_attenuation = 1.4
	_headlamp.add_child(spill)
	spill.position = Vector3(0.0, -0.06, -0.1)
	GameState.items_changed.connect(_refresh)
	_refresh()


## What this player has in hand: the day's kit, less the one-of-a-kind
## things another co-op player carries (GameState.carries).
func items() -> Array[String]:
	var out: Array[String] = []
	for item in GameState.items:
		if GameState.carries(item):
			out.append(item)
	return out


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


## In the mine (Game._set_mine): the headlamp shines brighter, wider and
## further.
func set_underground(on: bool) -> void:
	_headlamp.light_energy = MINE_LAMP_ENERGY if on else LAMP_ENERGY
	_headlamp.spot_range = MINE_LAMP_RANGE if on else LAMP_RANGE
	_headlamp.spot_angle = MINE_LAMP_ANGLE if on else LAMP_ANGLE
	_headlamp.spot_attenuation = MINE_LAMP_FALLOFF if on else LAMP_FALLOFF


func headlamp_on() -> bool:
	return _headlamp.visible


func set_headlamp(on: bool) -> void:
	_headlamp.visible = on and GameState.has_item("headlamp")


## Puts what Cal carries out of view while their hands do something else
## (FirstPersonArms), and back after.
func set_stowed(on: bool) -> void:
	_stowed = on
	if _carried:
		_carried.visible = not (_stowed or riding)


## Cal gets on the quad (true) or off it.
## On the quad the kit still works (a photo or a bearing from the seat, the
## spray, the horn, the map); only what's carried in the arms is stowed, and
## there's no howling with both hands on the bars.
func set_riding(on: bool) -> void:
	riding = on
	if on:
		photo.set_raised(false)
	if _carried:
		_carried.visible = not (_stowed or riding)


func new_day() -> void:
	sprays_left = SPRAYS_PER_DAY
	selected = 0
	_refresh()


func _refresh() -> void:
	# Something carried in the arms is taken in hand the moment it's picked up.
	for id: String in CARRIED:
		if GameState.carries(id) and id not in _had:
			selected = items().find(id)
	_had = items().duplicate()
	var item := held()
	_show_carried(item if item in CARRIED else "")
	receiver.set_active(item == "telemetry")
	ui.show_compass(item == "compass")
	if item != "camera":
		photo.set_raised(false)
	ui.set_hotbar(items(), clampi(selected, 0, maxi(items().size() - 1, 0)), GameState.counts)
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
	_carried.visible = not (_stowed or riding)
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
		if not riding:
			howl()
	elif event.is_action_pressed(&"use_item"):
		use_held()
	elif event.is_action_pressed(&"aim_item"):
		aim_held(true)
	elif event.is_action_released(&"aim_item"):
		aim_held(false)


func use_held() -> void:
	if riding and held() in CARRIED:
		return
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
		"trail_cameras":
			var text: Variant = Content.load_json("res://data/system_text.json")
			ui.show_toast(str((text as Dictionary).get("trail_cameras_hint", "")) if text is Dictionary else "")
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


## Cal cups their hands round their mouth and howls up at the sky (the
## "howl" clip of ArmClips). Animals hear it, and WorldEvents counts it as
## howling back, when the howl itself starts (the clip's "howl" cue).
func howl() -> void:
	if _shout_cooldown > 0.0 or (arms and arms.is_playing()):
		return
	_shout_cooldown = 4.0
	photo.set_raised(false)
	ui.show_toast("You cup your hands and howl.")
	if arms == null:
		AudioDirector.play_sfx(ArmClips.HOWL_SOUND, ArmClips.HOWL_VOLUME, ArmClips.HOWL_PITCH)
		_howl_heard()
		return
	var pitch := rad_to_deg(asin(clampf(-camera.global_basis.z.y, -1.0, 1.0)))
	arms.play_clip(&"howl", ArmClips.howl(pitch))


func _on_arms_cue(cue_name: StringName) -> void:
	if cue_name == &"howl":
		_howl_heard()


func _howl_heard() -> void:
	make_noise(camera.global_position, 0.7, &"howl", 2200.0)


## Every animal within `radius` hears it.
func make_noise(origin: Vector3, loudness: float, sound: StringName, radius: float) -> void:
	for node in get_tree().get_nodes_in_group(&"animal"):
		var animal := node as Node3D
		if animal and animal.has_method("hear_noise") and animal.global_position.distance_to(origin) <= radius:
			animal.call("hear_noise", origin, loudness, sound)
	noise_made.emit(origin, loudness, sound)
	noise_spread.emit(origin, loudness, sound, radius)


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
