class_name CoopSession
extends Node
## The game scene's side of co-op (docs/coop-plan.md). The director adds it
## when the game is in a session (Coop).
##
## Every game sends its player's pose a dozen times a second and shows the
## others as CrewAvatars. The host's game runs the story and the world and
## sends them out: the day (on starting it and to anyone joining), the story
## state whenever it changes, the director's world effects, conversations
## line by line, the clock, the world's state (what was used, the cabin's
## door, windows and lights) and every animal. A crew member's game shows
## all of that; its own story calls go to the host's game through
## Coop.forward, and spray and noise that reach animals through messages.

## Seconds between pose updates, the clock, story state and animals.
## Another player's photo file was written here (the notebook can show it).
signal photo_arrived(file: String)

const POSE_EVERY := 1.0 / 15.0
const CLOCK_EVERY := 1.0
const STATE_EVERY := 0.12
const ANIMALS_EVERY := 0.1
## How far round a spot the crew stand, so nobody starts inside another.
const SLOT_SPACING := 1.3

## The director (game.gd). Untyped: the director's class is in game.gd.
var game: Node
var player: Player
## peer id -> CrewAvatar
var avatars: Dictionary = {}

var _pose_in: float = 0.0
var _clock_in: float = 0.0
var _state_in: float = 0.0
var _animals_in: float = 0.0
var _state_dirty: bool = false
var _world_dirty: bool = false
var _animals: Dictionary = {}
var _animals_seen: int = -1


func setup(director: Node, local_player: Player) -> void:
	game = director
	player = local_player
	process_mode = Node.PROCESS_MODE_ALWAYS
	Coop.game_message.connect(_on_message)
	Coop.roster_changed.connect(_sync_avatars)
	Coop.session_ended.connect(_on_session_ended)
	if Coop.is_host():
		GameState.flag_changed.connect(func(_f: String, _v: Variant) -> void: _state_dirty = true)
		GameState.stat_changed.connect(func(_s: String, _v: float) -> void: _state_dirty = true)
		GameState.items_changed.connect(func() -> void: _state_dirty = true)
		GameState.placed_changed.connect(func() -> void: _state_dirty = true)
		Notebook.clue_added.connect(func(_id: String) -> void: _state_dirty = true)
		Notebook.note_added.connect(func(_t: String) -> void: _state_dirty = true)
		Notebook.photo_added.connect(func(_p: Dictionary) -> void: _state_dirty = true)
		Notebook.bearing_added.connect(func(_b: Dictionary) -> void: _state_dirty = true)
		Notebook.marks_changed.connect(func() -> void: _state_dirty = true)
		Notebook.question_answered.connect(func(_q: String, _a: String, _c: bool) -> void: _state_dirty = true)
		TaskManager.tasks_changed.connect(func() -> void: _state_dirty = true)
		DialogueRunner.started.connect(func(id: String) -> void:
			Coop.send("dlg_start", [id, DialogueRunner.chooser]))
		DialogueRunner.line.connect(func(speaker: String, text: String, radio: bool) -> void:
			Coop.send("dlg_line", [DialogueRunner.current_id, DialogueRunner.current_node, speaker, text, radio]))
		DialogueRunner.choices_offered.connect(func(choices: Array, timeout: float) -> void:
			Coop.send("dlg_choices", [DialogueRunner.current_id, choices, timeout, DialogueRunner.chooser]))
		DialogueRunner.finished.connect(func(id: String) -> void: Coop.send("dlg_end", [id]))
		DialogueRunner.stopped.connect(func() -> void: Coop.send("dlg_stop"))
	_sync_avatars()
	Coop.flush_pending()
	if Coop.is_client():
		Coop.send("ready", null, 1)


func _exit_tree() -> void:
	if Coop.game_message.is_connected(_on_message):
		Coop.game_message.disconnect(_on_message)


# --- Each frame -----------------------------------------------------------------

func _keeper() -> QuadKeeper:
	return game.get(&"quad_keeper") as QuadKeeper


func _physics_process(delta: float) -> void:
	if not Coop.is_active():
		return
	# Riders sit exactly on their seats in this game's quads.
	var keeper := _keeper()
	for peer: int in avatars:
		(avatars[peer] as CrewAvatar).on_seat = keeper.rider_seat(peer) if keeper else null
	_pose_in -= delta
	if _pose_in <= 0.0:
		_pose_in = POSE_EVERY
		Coop.send("pose", my_pose(), 0, false)
	if not Coop.is_host():
		return
	_clock_in -= delta
	if _clock_in <= 0.0:
		_clock_in = CLOCK_EVERY
		Coop.send("clock", [TimeOfDay.hour, TimeOfDay.running], 0, false)
	_state_in -= delta
	if _state_dirty and _state_in <= 0.0:
		_state_in = STATE_EVERY
		_state_dirty = false
		Coop.send("state", SaveSystem.snapshot())
	if _world_dirty:
		_world_dirty = false
		Coop.send("world", game.call(&"coop_world"))
	_animals_in -= delta
	if _animals_in <= 0.0:
		_animals_in = ANIMALS_EVERY
		_send_animals()


## This player's pose: [feet, view yaw, view pitch, velocity, flags] (flags:
## 1 riding, 2 asleep, 4 down).
func my_pose() -> Array:
	var flags := 0
	if player.seat != null:
		flags |= 1
	if game.get(&"asleep") == true:
		# Lying in a bunk: where the body lies, and toward the feet.
		var lying: Array = game.call(&"lying_pose")
		return [lying[0], float(lying[1]), 0.0, Vector3.ZERO, 2]
	return [player.global_position, player.view_yaw(), player.head.rotation.x, player.velocity, flags]


# --- Players --------------------------------------------------------------------

func _sync_avatars() -> void:
	if not Coop.is_active():
		return
	for peer: int in avatars.keys():
		if not Coop.players.has(peer):
			(avatars[peer] as Node).queue_free()
			avatars.erase(peer)
			TaskManager.crew_positions.erase(peer)
	for peer: int in Coop.others():
		if avatars.has(peer):
			continue
		var avatar := CrewAvatar.new()
		avatar.setup_player(peer, Coop.slot_of(peer), Coop.name_of(peer))
		avatar.visible = false
		game.add_child(avatar)
		avatars[peer] = avatar


## Where the player in `slot` stands round a spot: Cal on it, the crew in a
## small ring behind.
static func slot_offset(slot: int, yaw: float) -> Vector3:
	if slot <= 0:
		return Vector3.ZERO
	var angle := yaw + PI + (slot - 2) * 0.8
	return Vector3(-sin(angle), 0.0, -cos(angle)) * SLOT_SPACING


func _on_session_ended(reason: String) -> void:
	game.call(&"coop_ended", reason)


# --- Messages --------------------------------------------------------------------

func _on_message(from: int, kind: String, data: Variant) -> void:
	match kind:
		"pose":
			var pose: Array = data
			var avatar := avatars.get(from) as CrewAvatar
			if avatar and pose.size() >= 5:
				avatar.apply_pose(pose[0], float(pose[1]), float(pose[2]), pose[3], int(pose[4]))
			if Coop.is_host() and pose.size() >= 1:
				TaskManager.crew_positions[from] = pose[0]
		"ready":
			if Coop.is_host():
				_welcome(from)
		# The quads: from whoever drives or parks one, to everyone.
		"quad":
			_keeper().apply_sync(data)
		"quad_park":
			_keeper().apply_park(data)
		"quad_lights":
			_keeper().apply_lights(data)
		# A photo someone took, from their game to everyone's.
		"photo_file":
			_keep_photo(data)
		_:
			if Coop.is_host():
				_on_crew_message(from, kind, data)
			else:
				_on_host_message(kind, data)


## A crew member's game is up: send it everything, and where Cal is, and
## the notebook's photos so far.
func _welcome(peer: int) -> void:
	Coop.send("day", {"day": GameState.day, "state": SaveSystem.snapshot(), "world": game.call(&"coop_world"),
		"opening": false, "near": player.global_position, "yaw": player.view_yaw()}, peer)
	for photo: Dictionary in Notebook.photos:
		Coop.share_photo(str(photo.get("file", "")), peer)
	if DialogueRunner.is_running():
		Coop.send("dlg_start", [DialogueRunner.current_id, DialogueRunner.chooser], peer)


## Another player's photo file, kept at the same path as in their game so
## the shared notebook finds it here too. Only into user://photos, and never
## over a photo already here.
func _keep_photo(data: Variant) -> void:
	if not data is Array or (data as Array).size() < 2 or not data[1] is PackedByteArray:
		return
	var file := str(data[0])
	if not Coop.is_photo_path(file) or FileAccess.file_exists(file):
		return
	var bytes: PackedByteArray = data[1]
	if bytes.is_empty() or bytes.size() > Coop.PHOTO_MAX_BYTES:
		return
	DirAccess.make_dir_recursive_absolute("user://photos")
	var out := FileAccess.open(file, FileAccess.WRITE)
	if out == null:
		return
	out.store_buffer(bytes)
	out.close()
	photo_arrived.emit(file)


## Host: a message from a crew member's game.
func _on_crew_message(from: int, kind: String, data: Variant) -> void:
	match kind:
		"animal_spray":
			var animal := _animal(str(data[0]))
			if animal:
				animal.hit_by_spray(data[1])
		"animal_herd":
			var animal := _animal(str(data[0]))
			if animal and animal.has_method("herd"):
				animal.call("herd", data[1])
		"noise":
			game.call(&"coop_noise", data[0], float(data[1]), StringName(data[2]), float(data[3]))
		"used":
			game.call(&"coop_mark_used", str(data))
		"fixture":
			game.call(&"coop_fixture", data)
		"caught":
			game.call(&"caught_by", str(data), null)
		"quad_claim":
			_keeper().claim(from, int(data[0]), int(data[1]))
		"sleep":
			game.call(&"set_sleeper", from, data)
		_:
			push_warning("CoopSession: unknown message '%s' from %d" % [kind, from])


## Crew member: a message from the host's game.
func _on_host_message(kind: String, data: Variant) -> void:
	match kind:
		"day":
			var d: Dictionary = data
			game.call(&"begin_crew_day", int(d["day"]), d["state"], d["world"], bool(d.get("opening", false)),
				d.get("near", Vector3.INF), float(d.get("yaw", 0.0)))
		"state":
			apply_state(data)
		"world":
			game.call(&"apply_coop_world", data)
		"effect":
			game.call(&"run_shared_effect", data)
		"clock":
			var c: Array = data
			if absf(angle_difference(TimeOfDay.hour / 24.0 * TAU, float(c[0]) / 24.0 * TAU)) > 0.004:
				TimeOfDay.set_hour(float(c[0]))
			TimeOfDay.running = bool(c[1])
		"animals":
			_apply_animals(data)
		"animal_cue":
			var animal := _animal(str(data[0]))
			if animal and animal.voice:
				animal.voice.play_cue(StringName(data[1]), float(data[2]))
		"dlg_start":
			DialogueRunner.mirror_start(str(data[0]), int(data[1]))
		"dlg_line":
			DialogueRunner.mirror_line(str(data[0]), str(data[1]), str(data[2]), str(data[3]), bool(data[4]))
		"dlg_choices":
			DialogueRunner.mirror_choices(str(data[0]), data[1], float(data[2]), int(data[3]))
		"dlg_end":
			DialogueRunner.mirror_finish(str(data[0]))
		"dlg_stop":
			DialogueRunner.mirror_stop()
		"caught":
			game.call(&"crew_caught", str(data))
		"night":
			game.call(&"crew_night")
		"quad_seats":
			_keeper().apply_seats(data)
		"quad_refused":
			_keeper().claim_refused(data)
		"sleepers":
			game.call(&"set_sleepers", data)
		"wake":
			game.call(&"get_up")
		_:
			push_warning("CoopSession: unknown message '%s' from the host" % kind)


## Takes the host's story state, and tells this game's screens what is new
## in it (a clue found by someone else shows its toast here too).
func apply_state(state: Dictionary) -> void:
	var clues := Notebook.clues.duplicate()
	var notes := Notebook.notes.size()
	var photos := Notebook.photos.size()
	var bearings := Notebook.bearings.size()
	var flags := GameState.flags.duplicate(true)
	var progress := TaskManager.progress.duplicate()
	Coop.applying_host = true
	SaveSystem.restore(state)
	Coop.applying_host = false
	for id in Notebook.clues:
		if id not in clues:
			Notebook.clue_added.emit(id)
	for i in range(notes, Notebook.notes.size()):
		Notebook.note_added.emit(str(Notebook.notes[i].get("text", "")))
	for i in range(photos, Notebook.photos.size()):
		Notebook.photo_added.emit(Notebook.photos[i])
	for i in range(bearings, Notebook.bearings.size()):
		Notebook.bearing_added.emit(Notebook.bearings[i])
	for flag: String in GameState.flags:
		if not flags.has(flag) or flags[flag] != GameState.flags[flag]:
			GameState.flag_changed.emit(flag, GameState.flags[flag])
	for task: String in TaskManager.progress:
		var was := int(progress.get(task, 0))
		for step in range(was, int(TaskManager.progress[task])):
			TaskManager.step_done.emit(task, step)


## Host: tells the crew's games about a world effect the director runs
## (not conversations, which go line by line).
func share_effect(effect: Dictionary) -> void:
	if Coop.is_host() and Coop.is_active() and not effect.has("dialogue"):
		Coop.send("effect", effect)


## Host: the world's state changed (something used, a door or a light).
func world_changed() -> void:
	_world_dirty = true


# --- Animals -----------------------------------------------------------------------

func _refresh_animals() -> void:
	var list := get_tree().get_nodes_in_group(&"animal")
	if list.size() == _animals_seen and _animals.size() == list.size():
		return
	_animals.clear()
	for node in list:
		var animal := node as Animal
		if animal == null:
			continue
		_animals[animal.key()] = animal
		if Coop.is_host() and animal.voice and not animal.voice.cue_played.is_connected(_on_cue):
			animal.voice.cue_played.connect(_on_cue.bind(animal))
	_animals_seen = list.size()


func _animal(key: String) -> Animal:
	_refresh_animals()
	var animal := _animals.get(key) as Animal
	if animal == null or not is_instance_valid(animal):
		_animals_seen = -1
		_refresh_animals()
		animal = _animals.get(key) as Animal
	return animal if animal and is_instance_valid(animal) else null


func _send_animals() -> void:
	_refresh_animals()
	var out := {}
	for key: String in _animals:
		var animal := _animals[key] as Animal
		if is_instance_valid(animal) and animal.is_inside_tree():
			out[key] = animal.sync_data()
	if not out.is_empty():
		Coop.send("animals", out, 0, false)


func _apply_animals(data: Dictionary) -> void:
	for key: String in data:
		var animal := _animal(key)
		if animal:
			animal.apply_sync(data[key])


func _on_cue(cue: StringName, volume: float, animal: Animal) -> void:
	if is_instance_valid(animal):
		Coop.send("animal_cue", [animal.key(), cue, volume])
