extends SceneTree
## Renders the trail-camera pictures day 5's cards show on the cabin laptop
## (art/textures/ui/trail_cam/*.png, the "photo" effect in
## data/dialogue/day05_cards.json). It plays day 5 on a scratch save, puts
## out the sun, and at each gorge camera stands the night's subjects in front
## of the lens: the wolves on card 1, the limping walker on a log crossing on
## card 2, Theo and the bear behind him on card 3. A camera at the lens with
## an infrared flash takes each picture, which is then turned into a grainy
## black-and-white night shot.
##
## Run it windowed (it renders), from the repo root, then import:
##   godot --path . -s scripts/tools/render_trail_cam_photos.gd
##   godot --headless --path . --import

const OUT := "res://art/textures/ui/trail_cam/"
const RENDER := Vector2i(1280, 720)
const SAVE := Vector2i(960, 540)
const SCRATCH_SAVE := "user://trail_cam_render_scratch.json"

## Each picture: the camera place, and its subjects in the lens's frame:
## "d" metres out, "x" metres to the right, "y" up, "heading" the way they
## face in degrees (0 away from the lens, 90 to its right, 180 toward it).
## "on_log": stands on the log (its height, not the ground's under them).
const SHOTS := [
	{"name": "card1_wolves", "place": "gorge_cam_1", "look_at": 5.5, "subjects": [
		{"kind": "wolf", "d": 5.2, "x": -0.4, "heading": 100.0},
		{"kind": "wolf", "d": 6.4, "x": -2.6, "heading": 85.0, "scale": 0.82},
	]},
	{"name": "card2_figure", "place": "gorge_cam_2", "look_at": 6.5, "subjects": [
		{"kind": "log", "d": 6.5, "x": 0.0, "heading": -130.0},
		{"kind": "npc", "look": "night_figure", "d": 6.04, "x": 0.39, "y": 0.45, "on_log": true, "heading": -25.0},
	]},
	{"name": "card2_figure_back", "place": "gorge_cam_2", "look_at": 6.5, "subjects": [
		{"kind": "log", "d": 6.5, "x": 0.0, "heading": -130.0},
		{"kind": "npc", "look": "night_figure", "d": 6.96, "x": -0.39, "y": 0.45, "on_log": true, "heading": -40.0},
	]},
	{"name": "card3_theo", "place": "gorge_cam_3", "look_at": 5.0, "subjects": [
		{"kind": "rock", "d": 4.6, "x": 0.7},
		{"kind": "granola", "d": 4.55, "x": 0.62, "y": 0.6},
		{"kind": "npc", "look": "hiker", "d": 4.7, "x": -0.25, "heading": 80.0},
		{"kind": "black_bear", "d": 7.8, "x": -1.5, "heading": 150.0},
	]},
	{"name": "card3_bear", "place": "gorge_cam_3", "look_at": 6.0, "subjects": [
		{"kind": "rock", "d": 4.6, "x": 0.7},
		{"kind": "granola", "d": 4.55, "x": 0.62, "y": 0.6},
		{"kind": "black_bear", "d": 7.0, "x": -0.6, "heading": 200.0},
	]},
]

## Scripts that use the game's autoloads are loaded once the game runs: a
## tool script can't name them, as it is compiled before the autoloads exist.
var _places: GDScript
var _game: Node
var _spawner: Node
var _player: Node3D
var _view: SubViewport
var _cam: Camera3D
var _flash: SpotLight3D
var _props: Array[Node] = []
var _shot := -1
var _wait := 0
## Animals in the picture run a few frames to take their pose, then stop.
var _animals: Array[Node] = []
var _log_y := 0.0
var _t := 0.0
var _phase := "boot"


func _process(delta: float) -> bool:
	_t += delta
	match _phase:
		"boot":
			root.get_node("/root/SaveSystem").set("path", SCRATCH_SAVE)
			var state := root.get_node("/root/GameState")
			state.set("day", 5)
			state.set("start_mode", "day")
			change_scene_to_file("res://scenes/game/game.tscn")
			_phase = "loading"
		"loading":
			_game = current_scene
			if _t > 180.0:
				push_error("render_trail_cam_photos: the game didn't start")
				quit(1)
			if _game == null or not _game.has_method("begin_day") or _game.get("_busy"):
				return false
			_spawner = _game.get("spawner")
			_places = load("res://scenes/game/places.gd")
			if not (_spawner.get("nodes") as Dictionary).has("cam1"):
				return false
			_setup()
			_phase = "shoot"
			_next_shot()
		"shoot":
			_wait -= 1
			if _wait == 40:
				for animal in _animals:
					animal.process_mode = Node.PROCESS_MODE_DISABLED
			if _wait == 0:
				_save_picture()
				_next_shot()
	return false


func _setup() -> void:
	var dialogue := root.get_node("/root/DialogueRunner")
	dialogue.call("stop_all")
	root.get_node("/root/TimeOfDay").set("running", false)
	# Night: no sun, no sky light, only the flash and a little moonlight.
	for light in root.find_children("*", "DirectionalLight3D", true, false):
		(light as Node3D).visible = false
	# Today's animals stay out of the pictures and still.
	for animal in root.get_tree().get_nodes_in_group(&"animal"):
		if animal.has_method("set_hidden"):
			animal.call("set_hidden", true)
		animal.process_mode = Node.PROCESS_MODE_DISABLED
	# The trail cameras themselves would sit right in front of the lens.
	var spawned: Dictionary = _spawner.get("nodes")
	for id: String in ["cam1", "cam2", "cam3"]:
		if spawned.has(id):
			(spawned[id] as Node3D).visible = false
	_player = _game.get("player")
	(_game.get("ui") as CanvasLayer).visible = false
	_view = SubViewport.new()
	_view.size = RENDER
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_game.add_child(_view)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.near = 0.1
	_cam.far = 400.0
	_cam.environment = _night_environment()
	_view.add_child(_cam)
	_cam.current = true
	_flash = SpotLight3D.new()
	_flash.light_energy = 40.0
	_flash.spot_range = 32.0
	_flash.spot_angle = 44.0
	_flash.spot_attenuation = 1.1
	_flash.light_specular = 0.2
	# The flash is beside the lens: its shadows hide behind what casts them,
	# and the flagging stake right at the lens would cast one over the frame.
	_flash.shadow_enabled = false
	_game.add_child(_flash)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))


func _night_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.6)
	env.ambient_light_energy = 0.3
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	return env


func _next_shot() -> void:
	for node in _props:
		if is_instance_valid(node):
			node.queue_free()
	_props.clear()
	_animals.clear()
	_shot += 1
	if _shot >= SHOTS.size():
		print("render_trail_cam_photos: %d pictures in %s" % [SHOTS.size(), OUT])
		quit()
		return
	var shot: Dictionary = SHOTS[_shot]
	var place := str(shot["place"])
	var at: Vector3 = _places.position(place)
	at.y = _places.ground(at.x, at.z)
	var ahead: Vector3 = _spawner.call("_across_trail", at)
	ahead.y = 0.0
	ahead = ahead.normalized()
	var right := ahead.cross(Vector3.UP).normalized()
	var lens := at + Vector3.UP * 1.15
	var target := _ground(at + ahead * float(shot["look_at"])) + Vector3.UP * 0.7
	_cam.global_position = lens
	_cam.look_at(target, Vector3.UP)
	# The infrared LEDs sit above the lens (a light right at the camera
	# draws a blocky shadow down the middle of the frame).
	_flash.global_transform = _cam.global_transform
	_flash.global_position += Vector3.UP * 0.35
	# Cal stands behind the camera, so the terrain and plants round it are
	# drawn in full.
	_player.global_position = _ground(at - ahead * 3.0) + Vector3.UP * 0.1
	# Only the flash lights the picture: Cal's headlamp behind the stake
	# would throw its shadow over the frame.
	for light in _game.find_children("*", "Light3D", true, false):
		if light != _flash and light is Light3D and not light is DirectionalLight3D:
			(light as Light3D).visible = (light as Node3D).global_position.distance_to(lens) > 60.0
	for subject: Dictionary in shot["subjects"]:
		var node := _make(subject)
		if node == null:
			continue
		var spot := at + ahead * float(subject.get("d", 5.0)) + right * float(subject.get("x", 0.0))
		spot = _ground(spot)
		if str(subject.get("kind", "")) == "log":
			_log_y = spot.y
		if bool(subject.get("on_log", false)):
			spot.y = _log_y
		spot += Vector3.UP * float(subject.get("y", 0.0))
		_game.add_child(node)
		_props.append(node)
		node.global_position = spot
		var heading := deg_to_rad(float(subject.get("heading", 0.0)))
		var facing := ahead * cos(heading) + right * sin(heading)
		node.global_rotation = Vector3(0.0, atan2(-facing.x, -facing.z), 0.0)
		var size := float(subject.get("scale", 1.0))
		node.scale = Vector3.ONE * size
		if node.has_method("change_state"):
			_animals.append(node)
	_wait = 45


func _make(subject: Dictionary) -> Node3D:
	match str(subject.get("kind", "")):
		"npc":
			return PropFactory.build_npc(str(subject.get("look", "hiker")))
		"log":
			return _log()
		"rock":
			return _rock()
		"granola":
			return _granola()
		"wolf":
			return load("res://scenes/animals/wolf.gd").new("wolf_grey")
		var kind:
			return load("res://scenes/animals/animals.gd").call("create", kind)


## A long fallen tree across the way: the log crossing.
func _log() -> Node3D:
	var k := MeshKit.new(17)
	var bark := Color("5a4a3a")
	k.cyl_between(Vector3(-4.5, 0.22, 0.0), Vector3(4.5, 0.2, 0.08), 0.26, 0.2, 12, bark)
	k.cyl_between(Vector3(-1.6, 0.3, -0.1), Vector3(-1.9, 0.7, -0.5), 0.06, 0.03, 6, bark)
	k.cyl_between(Vector3(2.1, 0.3, 0.1), Vector3(2.4, 0.6, 0.5), 0.05, 0.02, 6, bark)
	var node := MeshInstance3D.new()
	node.mesh = k.commit()
	var holder := Node3D.new()
	holder.add_child(node)
	return holder


## A little heap of granola bars, their wrappers pale in the flash.
func _granola() -> Node3D:
	var k := MeshKit.new(29)
	for i in 4:
		var at := Vector3(0.05 * float(i) - 0.08, 0.012 + 0.018 * float(i % 2), 0.03 * float(i % 3) - 0.03)
		k.box(MeshKit.xf(at, Vector3(0, 30.0 * float(i), 0)), Vector3(0.11, 0.018, 0.04), Color("e8e4d8"))
	var node := MeshInstance3D.new()
	node.mesh = k.commit()
	var holder := Node3D.new()
	holder.add_child(node)
	return holder


## A rounded boulder at the trail's edge.
func _rock() -> Node3D:
	var k := MeshKit.new(23)
	k.blob(MeshKit.xf(Vector3(0, 0.25, 0)), Vector3(0.6, 0.38, 0.5), Color("8a867c"), 2, 0.18, false, 0.0)
	var node := MeshInstance3D.new()
	node.mesh = k.commit()
	var holder := Node3D.new()
	holder.add_child(node)
	return holder


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _places.ground(p.x, p.z), p.z)


## The frame as a trail camera's night shot: black and white with leaves
## bright (they shine in infrared), lifted shadows, a vignette and grain.
func _save_picture() -> void:
	var shot: Dictionary = SHOTS[_shot]
	var img := _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_L8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4021 + _shot
	var center := Vector2(w, h) * 0.5
	var reach := center.length()
	# Like the camera's own exposure: the darkest and brightest few pixels
	# set black and white.
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var l := 0.3 * c.r + 0.55 * c.g + 0.15 * c.b
			lum[y * w + x] = l + maxf(0.0, c.g - (c.r + c.b) * 0.5) * 0.9
	var sorted := lum.duplicate()
	sorted.sort()
	var lo := sorted[int(sorted.size() * 0.02)]
	var hi := maxf(sorted[int(sorted.size() * 0.997)], lo + 0.02)
	for y in h:
		for x in w:
			var l := clampf((lum[y * w + x] - lo) / (hi - lo), 0.0, 1.0)
			l = pow(l, 0.85)
			var edge := Vector2(x, y).distance_to(center) / reach
			l *= 1.0 - 0.6 * smoothstep(0.4, 1.0, edge)
			l += rng.randf_range(-0.035, 0.035)
			out.set_pixel(x, y, Color(l, l, l))
	out.resize(SAVE.x, SAVE.y, Image.INTERPOLATE_LANCZOS)
	var path := ProjectSettings.globalize_path(OUT + str(shot["name"]) + ".png")
	var err := out.save_png(path)
	print("render_trail_cam_photos: %s %s" % [path, "saved" if err == OK else "FAILED %d" % err])
