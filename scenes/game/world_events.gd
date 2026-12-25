class_name WorldEvents
extends Node
## The story's named world events (docs/content-format.md, "World events"):
## wolves howling, the watcher, the cabin raid, the lightning storm, the
## helicopter, widowmakers, the cougar, the mine's wolverine, bats and
## collapse, gunshots, Hollis's death, the flash flood, the dead radio, the
## cornice, Rook drawing the bear away, and Cal being sick.

const TREE_LINE := 205.0
## Seconds into the night-2 raid when the bear tears the screen door off
## (whatever Cal does: Cal tells Ruth so on the night call).
const SCREEN_DOOR_TORN_AFTER := 7.0
## Encounters that end safely when Cal reaches a place.
const SAFE_PLACES: Dictionary[String, String] = {"cougar_stalk": "rook_totems"}

var game: Game
var _howl_window: float = 0.0
var _watcher: Node3D
var _watcher_seen: float = 0.0
var _watcher_time: float = 0.0
var _storm_time: float = -1.0
var _strike_timer: float = 0.0
var _helicopter: Node3D
var _flood: Node3D
var _flood_level: float = 0.0
var _flood_under: float = 0.0
var _raid_time: float = -1.0
var _raid_sound: AudioStreamPlayer3D


func fire(event_name: String) -> void:
	match event_name:
		"wolves_howl":
			_wolves_howl()
		"watcher_appears":
			_watcher_appears()
		"black_bear_raid":
			_black_bear_raid()
		"lightning_storm":
			_lightning_storm()
		"helicopter_arrives":
			_helicopter_arrives()
		"helicopter_leaves":
			_helicopter_leaves()
		"widowmakers":
			_widowmakers()
		"cougar_stalk":
			_cougar_stalk()
		"wolverine_charge":
			_wolverine_charge()
		"bats_swarm":
			_bats_swarm()
		"mine_collapse":
			_mine_collapse()
		"gunshot":
			_gunshot()
		"hollis_mauled":
			_hollis_mauled()
		"flash_flood":
			_flash_flood()
		"radio_dies":
			_radio_dies()
		"cornice_break":
			_cornice_break()
		"rook_draws_bear":
			_rook_draws_bear()
		"bear_moves_off":
			_bear_moves_off()
		"vomit":
			_vomit()
		_:
			push_warning("WorldEvents: unknown event %s" % event_name)


## Clears anything an event left in the world (at the start of a day).
func reset() -> void:
	for node: Node3D in [_watcher, _helicopter, _flood]:
		if is_instance_valid(node):
			node.queue_free()
	_watcher = null
	_helicopter = null
	_flood = null
	_storm_time = -1.0
	_howl_window = 0.0
	_raid_time = -1.0
	if is_instance_valid(_raid_sound):
		_raid_sound.queue_free()


func _player_pos() -> Vector3:
	return game.player.global_position


func _text(key: String) -> String:
	return str(game.system_text.get(key, ""))


## The spawned animal of today with this encounter id, or of this kind.
func find_animal(encounter: String, kind: String = "") -> Node3D:
	for node: Node3D in game.spawner.nodes.values():
		if not is_instance_valid(node):
			continue
		if encounter != "" and str(node.get_meta(&"encounter", "")) == encounter:
			return node
		if kind != "" and str(node.get("kind")) == kind:
			return node
	return null


func _process(delta: float) -> void:
	if game == null:
		return
	_howl_window = maxf(_howl_window - delta, 0.0)
	_tick_watcher(delta)
	_tick_storm(delta)
	_tick_flood(delta)
	_tick_raid(delta)
	_check_safe_places()


# --- Wolves ---------------------------------------------------------------------

func _wolves_howl() -> void:
	var at := _pack_position()
	var sound := AudioDirector.random_sound("animals", "wolf_pack_howl")
	AudioDirector.play_sfx_at(sound, at, 10.0, 220.0)
	for node in get_tree().get_nodes_in_group(&"animal"):
		if node.has_method("hear_noise") and str(node.get("kind")).begins_with("wolf"):
			node.call("hear_noise", _player_pos(), 0.0, &"pack_call")
	_howl_window = 50.0
	game.ui.show_hint(_text("howl_hint"))


func _pack_position() -> Vector3:
	var pack := find_animal("", "wolf_pack")
	if pack:
		return pack.global_position
	var den := Places.position("den")
	var dir := (den - _player_pos())
	dir.y = 0.0
	if dir.length() < 300.0:
		return den + Vector3(0.0, 20.0, 0.0)
	return _player_pos() + dir.normalized() * 450.0 + Vector3(0.0, 60.0, 0.0)


## Called by the game when Cal howls (Hands.noise_made).
func on_noise(_origin: Vector3, _loudness: float, sound: StringName) -> void:
	if sound != &"howl" or _howl_window <= 0.0:
		return
	_howl_window = 0.0
	GameState.set_flag("howled_back", true)
	if find_animal("", "wolf_pack") != null:
		return # The pack answers in its own voices.
	await get_tree().create_timer(3.5).timeout
	AudioDirector.play_sfx_at(AudioDirector.random_sound("animals", "wolf_howl"), _pack_position(), 8.0, 220.0)


# --- The watcher ----------------------------------------------------------------

func _watcher_appears() -> void:
	if is_instance_valid(_watcher):
		return
	_watcher = PropFactory.build_npc("hermit")
	game.add_child(_watcher)
	var at := Places.position("far_treeline")
	_watcher.global_position = at
	_watcher.look_at(Vector3(_player_pos().x, at.y, _player_pos().z), Vector3.UP)
	_watcher.add_to_group(&"photo_subject")
	_watcher.set_meta(&"subjects", PackedStringArray(["watcher", "night_figure"]))
	_watcher_seen = 0.0
	_watcher_time = 0.0


func _tick_watcher(delta: float) -> void:
	if not is_instance_valid(_watcher):
		return
	_watcher_time += delta
	var camera := game.camera
	var point := _watcher.global_position + Vector3(0.0, 1.5, 0.0)
	var to := point - camera.global_position
	var looking := camera.is_position_in_frustum(point) and rad_to_deg((-camera.global_basis.z).angle_to(to)) < 18.0 and to.length() < 600.0
	if looking:
		_watcher_seen += delta * (4.0 if game.hands.photo.raised else 1.0)
		if _watcher_seen > 1.0:
			GameState.set_flag("saw_watcher", true)
	if _watcher_seen > 4.0 or _watcher_time > 90.0:
		_watcher.queue_free()
		_watcher = null


# --- The cabin raid -------------------------------------------------------------

func _black_bear_raid() -> void:
	var bear := find_animal("cabin_raid", "black_bear")
	var door := Places.position("cabin_door")
	var porch := Places.position("cabin_porch")
	var outside := porch + (porch - door).normalized() * 2.0
	if bear:
		bear.global_position = outside + Vector3(0.0, 0.3, 0.0)
		if bear.has_method("start_raid"):
			bear.call("start_raid", door)
	_raid_sound = AudioStreamPlayer3D.new()
	_raid_sound.stream = load("res://audio/animals/bear_scratch_door_01.ogg") if ResourceLoader.exists("res://audio/animals/bear_scratch_door_01.ogg") else null
	_raid_sound.bus = &"SFX"
	_raid_sound.unit_size = 6.0
	game.add_child(_raid_sound)
	_raid_sound.global_position = door
	_raid_sound.play()
	_raid_time = 0.0
	game.take_checkpoint()
	# A few seconds of scraping, then the bear wrenches the screen door off.
	get_tree().create_timer(SCREEN_DOOR_TORN_AFTER).timeout.connect(func() -> void:
		if is_instance_valid(game):
			game.builder.set_screen_door_torn(true, false))


func _tick_raid(delta: float) -> void:
	if _raid_time < 0.0:
		return
	_raid_time += delta
	if is_instance_valid(_raid_sound) and not _raid_sound.playing and _raid_time < 60.0:
		_raid_sound.play()


## The game calls this when Cal makes noise during the raid.
func scare_raid(loudness: float) -> void:
	if _raid_time < 0.0 or loudness < 0.5:
		return
	_raid_time = -1.0
	if is_instance_valid(_raid_sound):
		_raid_sound.queue_free()
	var bear := find_animal("cabin_raid", "black_bear")
	if bear and bear.has_method("hear_noise") and bear.has_signal("encounter_ended"):
		# The bear flees and ends the encounter itself (see Game._on_animal_spawned).
		bear.call("hear_noise", _player_pos(), 1.0, &"air_horn")
	else:
		TaskManager.notify("survive", {"encounter": "cabin_raid"})


# --- Lightning storm ------------------------------------------------------------

func _lightning_storm() -> void:
	game.set_weather("storm", 25.0)
	game.ui.show_hint(_text("storm_hint"))
	_storm_time = 0.0
	_strike_timer = 6.0


func _tick_storm(delta: float) -> void:
	if _storm_time < 0.0:
		return
	_storm_time += delta
	var exposed := _player_pos().y > TREE_LINE - 8.0
	if not exposed and _storm_time > 20.0:
		_storm_time = -1.0
		GameState.set_flag("storm_escaped", true)
		game.restore_day_weather(60.0)
		return
	_strike_timer -= delta
	if _strike_timer <= 0.0:
		_strike_timer = randf_range(5.0, 11.0) if exposed else randf_range(14.0, 26.0)
		var close := exposed and _storm_time > 45.0
		var distance := randf_range(14.0, 30.0) if close else randf_range(60.0, 260.0)
		var angle := randf() * TAU
		_strike(_player_pos() + Vector3(cos(angle), 0.0, sin(angle)) * distance)
		if close:
			game.ui.set_hurt(0.6)
			game.shake(0.8, 0.12)
			get_tree().create_timer(1.5).timeout.connect(func() -> void: game.ui.set_hurt(0.0))


func _strike(at: Vector3) -> void:
	at.y = Places.ground(at.x, at.z)
	var bolt := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.6, 260.0, 0.6)
	bolt.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.92, 0.95, 1.0)
	bolt.material_override = mat
	game.add_child(bolt)
	bolt.global_position = at + Vector3(0.0, 130.0, 0.0)
	var light := OmniLight3D.new()
	light.light_energy = 16.0
	light.omni_range = 400.0
	light.light_color = Color(0.85, 0.9, 1.0)
	bolt.add_child(light)
	light.position = Vector3(0.0, -100.0, 0.0)
	game.ui.flash()
	var distance := at.distance_to(_player_pos())
	var delay := distance / 343.0
	get_tree().create_timer(0.18).timeout.connect(bolt.queue_free)
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		var clap := AudioDirector.random_sound("ambience", "thunder")
		AudioDirector.play_sfx(clap, lerpf(4.0, -6.0, clampf(distance / 300.0, 0.0, 1.0))))


# --- Helicopter -----------------------------------------------------------------

func _helicopter_arrives() -> void:
	if is_instance_valid(_helicopter):
		return
	var parked := game.spawner.helicopter_id()
	if parked != "":
		_fly_in(game.spawner.nodes[parked] as Node3D, game.spawner.riders(parked))
		return
	_helicopter = PropFactory.build("helicopter")
	game.add_child(_helicopter)
	var pad := Places.position("helipad")
	var from := pad + Vector3(500.0, 160.0, 700.0)
	_helicopter.global_position = from
	_helicopter.look_at(Vector3(pad.x, from.y, pad.z), Vector3.UP)
	_attach_loop(_helicopter, "sfx/helicopter_loop", 4.0, 40.0)
	var tween := _helicopter.create_tween()
	tween.tween_property(_helicopter, "global_position", pad + Vector3(0.0, 25.0, 0.0), 16.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_helicopter, "global_position", pad, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_spin_rotor(_helicopter)


## The day's own helicopter (a spawn, day 9) flies in from the south-east
## and sets down where it was spawned, on the pad. Those aboard it are out
## of the world (hidden, no E, no collision) until it is down, then stand
## where they were spawned, beside it; then the pilot shuts it down.
func _fly_in(heli: Node3D, riders: Array[Node3D]) -> void:
	for rider in riders:
		_stow(rider, true)
	var parked := heli.global_transform
	var pad := parked.origin
	var from := pad + Vector3(500.0, 160.0, 700.0)
	heli.global_position = from
	heli.look_at(Vector3(pad.x, from.y, pad.z), Vector3.UP)
	var sound := _attach_loop(heli, "sfx/helicopter_loop", 4.0, 40.0)
	var spin := _spin_rotor(heli)
	var tween := heli.create_tween()
	tween.tween_property(heli, "global_position", pad + Vector3(0.0, 25.0, 0.0), 16.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(heli, "global_position", pad, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(heli, "quaternion", parked.basis.get_rotation_quaternion(), 4.0).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		for rider in riders:
			_stow(rider, false))
	tween.tween_interval(4.0)
	tween.tween_callback(func() -> void:
		if spin:
			spin.kill()
		if is_instance_valid(sound):
			var fade := sound.create_tween()
			fade.tween_property(sound, "volume_db", -40.0, 3.0)
			fade.tween_callback(sound.queue_free))


## Takes a node out of the world while `away` (hidden, not processed, so no
## collision, and its E off), or puts it back as it was.
func _stow(node: Node3D, away: bool) -> void:
	if not is_instance_valid(node):
		return
	node.visible = not away
	node.process_mode = Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT
	for it in node.find_children("*", "Interactable", true, false):
		var use := it as Interactable
		if away:
			use.set_meta(&"was_enabled", use.enabled)
			use.enabled = false
		elif use.has_meta(&"was_enabled"):
			use.enabled = bool(use.get_meta(&"was_enabled"))
			use.remove_meta(&"was_enabled")


func _helicopter_leaves() -> void:
	if not is_instance_valid(_helicopter):
		return
	var heli := _helicopter
	_helicopter = null
	var pad := heli.global_position
	var tween := heli.create_tween()
	tween.tween_property(heli, "global_position", pad + Vector3(0.0, 30.0, 0.0), 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(heli, "global_position", pad + Vector3(-600.0, 200.0, 800.0), 18.0)
	tween.tween_callback(heli.queue_free)


func _spin_rotor(heli: Node3D) -> Tween:
	var rotor := heli.find_child("Rotor", true, false) as Node3D
	if rotor == null:
		return null
	var tween := rotor.create_tween().set_loops()
	tween.tween_property(rotor, "rotation:y", TAU, 0.25).as_relative()
	return tween


func _attach_loop(node: Node3D, sound: String, volume_db: float, unit_size: float) -> AudioStreamPlayer3D:
	var path := "res://audio/%s.ogg" % sound
	if not ResourceLoader.exists(path):
		return null
	var player := AudioStreamPlayer3D.new()
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	player.stream = stream
	player.bus = &"SFX"
	player.volume_db = volume_db
	player.unit_size = unit_size
	player.max_distance = 3000.0
	player.autoplay = true
	node.add_child(player)
	return player


# --- Widowmakers ----------------------------------------------------------------

func _widowmakers() -> void:
	game.ui.show_hint(_text("widowmaker_hint"))
	for i in 4:
		get_tree().create_timer(4.0 + i * randf_range(6.0, 11.0)).timeout.connect(_drop_snag)


func _drop_snag() -> void:
	var p := _player_pos()
	var angle := randf() * TAU
	var base := p + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(7.0, 13.0)
	base.y = Places.ground(base.x, base.z) - 0.2
	var scene: PackedScene = load("res://art/models/painterly/burned_snag.tscn")
	var snag := scene.instantiate() as Node3D
	game.add_child(snag)
	snag.global_position = base
	snag.scale = Vector3.ONE * randf_range(9.0, 12.0)
	AudioDirector.play_sfx_at(AudioDirector.random_sound("sfx", "tree_creak"), base + Vector3(0, 8, 0), 6.0, 20.0)
	# Fall sideways past Cal, never onto him.
	var to_player := (p - base)
	to_player.y = 0.0
	var side := to_player.normalized().cross(Vector3.UP)
	var axis := side.cross(Vector3.UP).normalized() if randf() < 0.5 else -side.cross(Vector3.UP).normalized()
	var tween := snag.create_tween()
	tween.tween_interval(2.2)
	tween.tween_method(func(t: float) -> void:
		snag.global_basis = Basis(axis, t * deg_to_rad(86.0)).scaled(snag.scale), 0.0, 1.0, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		AudioDirector.play_sfx_at(AudioDirector.random_sound("sfx", "tree_fall"), base, 8.0, 25.0)
		game.shake(0.6, 0.06))


# --- Cougar, wolverine, bats, the mine ---------------------------------------------

func _cougar_stalk() -> void:
	var cougar := find_animal("cougar_stalk", "cougar")
	game.take_checkpoint()
	if cougar == null:
		return
	var back := game.camera.global_basis.z
	back.y = 0.0
	var at := _player_pos() + back.normalized() * 45.0
	at.y = Places.ground(at.x, at.z) + 0.3
	cougar.global_position = at
	if cougar.has_method("start_stalking"):
		cougar.call("start_stalking")


func _check_safe_places() -> void:
	for encounter: String in SAFE_PLACES:
		var animal := find_animal(encounter)
		if animal == null or animal.get_meta(&"safe_done", false):
			continue
		if not GameState.is_set("encounter_" + encounter + "_started") and str(animal.get("state")) in ["unaware", "feeding", "idle", ""]:
			continue
		if _player_pos().distance_to(Places.position(SAFE_PLACES[encounter])) < 25.0:
			animal.set_meta(&"safe_done", true)
			if animal.has_method("calm_down"):
				animal.call("calm_down")
			TaskManager.notify("survive", {"encounter": encounter})


func _wolverine_charge() -> void:
	var wolverine := find_animal("mine_wolverine", "wolverine")
	game.take_checkpoint()
	if wolverine and wolverine.has_method("provoke"):
		wolverine.call("provoke")


func _bats_swarm() -> void:
	var bats := Animals.create("bats")
	if bats == null:
		return
	game.add_child(bats)
	var from := Places.position("mine_bats") + Vector3(0.0, 2.0, 0.0)
	bats.global_position = from
	var to := _player_pos() - from
	if to.length() > 0.5:
		bats.look_at(from + to, Vector3.UP)
	AudioDirector.play_sfx_at("animals/bats_swarm_01", from, 6.0, 15.0)
	get_tree().create_timer(14.0).timeout.connect(bats.queue_free)


func _mine_collapse() -> void:
	var tunnels: Node3D = game.builder.buildings.get("mine_tunnels")
	if tunnels:
		var blocker := tunnels.find_child("CollapseBlocker", true, false) as Node3D
		if blocker:
			blocker.show()
			for shape in blocker.find_children("*", "CollisionShape3D", true, false):
				(shape as CollisionShape3D).set_deferred("disabled", false)
	AudioDirector.play_sfx(AudioDirector.random_sound("sfx", "timber_creak"), 0.0)
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		AudioDirector.play_sfx("sfx/collapse_01", 4.0)
		game.shake(2.5, 0.18))
	GameState.set_flag("mine_collapsed", true)


# --- Sounds in the night ----------------------------------------------------------

func _gunshot() -> void:
	var angle := randf() * TAU
	var at := _player_pos() + Vector3(cos(angle), 0.3, sin(angle)) * randf_range(140.0, 260.0)
	AudioDirector.play_sfx_at(AudioDirector.random_sound("sfx", "rifle_shot"), at, 14.0, 200.0)


func _hollis_mauled() -> void:
	var angle := randf() * TAU
	var at := _player_pos() + Vector3(cos(angle), 0.5, sin(angle)) * 70.0
	AudioDirector.set_mood("silent")
	AudioDirector.play_sfx_at(AudioDirector.random_sound("animals", "grizzly_roar"), at, 10.0, 60.0)
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		AudioDirector.play_sfx_at("sfx/scream_distant_01", at, 4.0, 40.0))
	get_tree().create_timer(3.4).timeout.connect(func() -> void:
		AudioDirector.play_sfx_at(AudioDirector.random_sound("animals", "grizzly_growl"), at, 6.0, 50.0))
	get_tree().create_timer(5.5).timeout.connect(func() -> void:
		AudioDirector.play_sfx_at("sfx/body_thud_01", at, 4.0, 30.0)
		game.shake(0.4, 0.04))


# --- Flash flood -----------------------------------------------------------------

func _flash_flood() -> void:
	game.take_checkpoint()
	game.ui.show_hint(_text("flood_hint"))
	AudioDirector.play_sfx(AudioDirector.random_sound("sfx", "rockfall"), 2.0)
	_flood = _build_flood()
	if _flood == null:
		return
	game.add_child(_flood)
	_flood_level = -1.5
	_flood.position.y = _flood_level
	var tween := _flood.create_tween()
	tween.tween_property(self, "_flood_level", 5.5, 50.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_attach_loop(_flood, "ambience/river_loop", 12.0, 40.0)


## A wide copy of the river surface through the gorge, raised as it floods.
func _build_flood() -> Node3D:
	var river := game.get_node_or_null("World/River") as Path3D
	if river == null:
		return null
	var curve := river.curve
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector3] = []
	for i in curve.point_count:
		var p := curve.get_point_position(i)
		if p.z > -320.0 and p.z < 240.0 and p.x < -280.0:
			points.append(p)
	if points.size() < 2:
		return null
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var side := (b - a).cross(Vector3.UP).normalized() * 18.0
		for v: Vector3 in [a - side, b - side, b + side, a - side, b + side, a + side]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) * 0.1)
			st.add_vertex(v)
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var water := game.get_node_or_null("World/RiverWater") as MeshInstance3D
	if water:
		mesh.material_override = water.material_override
	mesh.add_to_group(&"water")
	var holder := Node3D.new()
	holder.name = "Flood"
	holder.add_child(mesh)
	holder.set_meta(&"points", points)
	return holder


func _tick_flood(delta: float) -> void:
	if not is_instance_valid(_flood):
		return
	_flood.position.y = _flood_level
	var p := _player_pos()
	var points: Array = _flood.get_meta(&"points", [])
	var surface := -INF
	for q: Vector3 in points:
		if Vector2(q.x - p.x, q.z - p.z).length() < 20.0:
			surface = maxf(surface, q.y + _flood_level)
	if surface > p.y + 1.1:
		_flood_under += delta
		game.ui.set_hurt(clampf(_flood_under / 5.0, 0.0, 1.0))
		if _flood_under > 5.0:
			_flood_under = 0.0
			game.caught_by("drowned", null)
	else:
		if _flood_under > 0.0:
			game.ui.set_hurt(0.0)
		_flood_under = 0.0
	if p.distance_to(Places.position("gorge_climb_out")) < 12.0 or p.y > Places.position("gorge_climb_out").y + 8.0:
		if _flood_level > 2.0:
			GameState.set_flag("escaped_flood", true)


# --- Pass and the end -------------------------------------------------------------

func _radio_dies() -> void:
	AudioDirector.play_sfx("sfx/electric_crackle_01", 0.0)
	GameState.set_flag("radio_dead", true)
	GameState.remove_item("radio")


func _cornice_break() -> void:
	AudioDirector.play_sfx(AudioDirector.random_sound("sfx", "rockfall"), 4.0)
	game.shake(1.6, 0.16)
	game.ui.flash()
	var p := _player_pos()
	var down := Vector3(1.0, 0.0, 0.2).normalized()
	var to := p + down * 14.0
	to.y = Places.ground(to.x, to.z) + 0.2
	var tween := game.player.create_tween()
	tween.tween_property(game.player, "global_position", to, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	game.ui.set_hurt(0.7)
	get_tree().create_timer(3.0).timeout.connect(func() -> void: game.ui.set_hurt(0.0))


## Every bear out there leaves for the day (day 4: M-31 walks off the bait
## pile once Cal has got clear and called Ruth).
func _bear_moves_off() -> void:
	for node in get_tree().get_nodes_in_group(&"animal"):
		if node is Bear:
			(node as Bear).on_world_event("bear_moves_off")


func _rook_draws_bear() -> void:
	var bear := find_animal("final_bear", "grizzly")
	var rook := PropFactory.build_npc("hermit")
	game.add_child(rook)
	var from := bear.global_position if bear else _player_pos() + Vector3(30.0, 0.0, -20.0)
	var away := (from - _player_pos())
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
	var start := from + away.cross(Vector3.UP) * 18.0
	start.y = Places.ground(start.x, start.z)
	rook.global_position = start
	AudioDirector.play_sfx("sfx/scream_distant_01", -4.0, 0.85)
	if bear and bear.has_method("calm_down"):
		bear.call("calm_down")
	var end := start + away * 160.0
	end.y = Places.ground(end.x, end.z)
	var tween := rook.create_tween()
	tween.tween_interval(2.0)
	tween.tween_property(rook, "global_position", end, 14.0)
	tween.tween_callback(rook.queue_free)
	if bear:
		bear.set_meta(&"safe_done", true)
		var bear_tween := bear.create_tween()
		bear_tween.tween_interval(3.0)
		bear_tween.tween_property(bear, "global_position", end + away * 10.0, 13.0)
		bear_tween.tween_callback(bear.queue_free)
	TaskManager.notify("survive", {"encounter": "final_bear"})


func _vomit() -> void:
	AudioDirector.play_sfx("sfx/gasp_01", 0.0)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		game.ui.set_hurt(0.35 + 0.25 * sin(t * 9.0))
		game.camera.rotation.z = sin(t * 2.3) * 0.08 * (1.0 - t / 6.0), 0.0, 6.0, 6.0)
	tween.tween_callback(func() -> void:
		game.ui.set_hurt(0.0)
		game.camera.rotation.z = 0.0)
