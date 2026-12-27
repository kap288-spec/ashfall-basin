class_name Game
extends Node3D
## Runs the story. Starts each day from its JSON (time, date, weather, music,
## items, where Cal wakes, what is spawned), saves at the start of every day,
## presents world effects in order (title cards, time jumps, teleports,
## dialogue, events, weather, music, the ending), keeps a checkpoint before
## each animal encounter and puts Cal back there if an animal catches them, and
## moves to the next day after the evening call.

## Real seconds per game hour: a field day of 14 hours is about half an hour.
const SECONDS_PER_HOUR := 130.0
## How often the day is saved while things are calm (seconds).
const AUTOSAVE_SECONDS := 45.0
const MONTHS := ["january", "february", "march", "april", "may", "june", "july",
	"august", "september", "october", "november", "december"]
const MONTH_START := [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
## Meters from an encounter's animal at which the checkpoint is taken.
const CHECKPOINT_RANGE := 110.0
## An encounter animal in one of these has noticed Cal.
const NOTICING_STATES: Array[StringName] = [&"aware", &"stressed", &"bluff_charge", &"chase", &"attack"]

@onready var player: Player = $Player
@onready var ui: GameUI = $GameUI
@onready var day_night: DayNight = $DayNight
@onready var builder: WorldBuilder = $Structures
@onready var spawner: Spawner = $Spawns
@onready var events: WorldEvents = $Events
@onready var weather: Weather = $Weather
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var life: AmbientLife = $AmbientLife

## How near an NPC must be for a conversation to be face to face.
const TALK_RANGE := 7.0

## The colour grade over the 3D view.
var grade: DreadGrade
## The NPC Cal is talking with face to face, if any.
var _talk_partner: NpcFigure
var _orphan_check: float = 2.0
var _view_tween: Tween
var camera: Camera3D
var interactor: Interactor
var hands: Hands
## Cal's arms in view, for the cabin's basin and stove and for howling.
var arms: FirstPersonArms
var chores: CabinChores
## Cal's quad, from day 3 on.
var quad_keeper: QuadKeeper
## Co-op (docs/coop-plan.md): the session's side of the game, or null solo.
var coop: CoopSession
## Co-op: lying in a bunk (or a bedroll) until everyone is, and where:
## {"target": the bed's trigger target, "index": which of its berths,
## "xf", "stand" (WorldBuilder.berths)}.
var asleep: bool = false
var _berth: Dictionary = {}
var _berth_seat: Marker3D
## While lying down, E only gets up.
var _get_up: Interactable
## Co-op: who is lying down ({peer: [target, berth index]}), as the host's
## game has it.
var sleepers: Dictionary = {}
## How many players the world is set up for today (co-op: one bunk and one
## quad for one or two, two of each for three or four). It grows when
## someone joins and is set again each morning.
var party_size: int = 1
var _world_sent: String = ""
## The sleepers already told of (a toast for each new one).
var _sleepers_shown: Dictionary = {}
var _world_check: float = 0.0
var system_text: Dictionary = {}
var in_mine: bool = false

var _queue: Array[Dictionary] = []
var _presenting: bool = false
var _busy: bool = false
var _restoring: bool = false
var _ending_started: bool = false
var _checkpoint: Dictionary = {}
var _line_turns: Dictionary = {}
## Seconds to the next mid-day save (made only while things are calm).
var _autosave_in: float = AUTOSAVE_SECONDS
var _encounter_checked: Dictionary[String, bool] = {}
var _day_weather: String = "clear"
var _shake_time: float = 0.0
var _shake_strength: float = 0.0
var _dark_hint_given: bool = false
var _minigame_running: bool = false


func _ready() -> void:
	var data: Variant = Content.load_json("res://data/system_text.json")
	system_text = data if data is Dictionary else {}
	Places.terrain = get_tree().get_first_node_in_group(&"terrain") as Terrain3D
	TimeOfDay.seconds_per_hour = SECONDS_PER_HOUR
	camera = player.get_node("Neck/Bob/Head/Camera3D") as Camera3D
	interactor = Interactor.new()
	interactor.name = "Interactor"
	interactor.camera = camera
	interactor.player = player
	player.add_child(interactor)
	hands = Hands.new()
	hands.name = "Hands"
	player.add_child(hands)
	hands.setup(ui, player, camera)
	arms = FirstPersonArms.new()
	arms.player = player
	camera.add_child(arms)
	arms.started.connect(func(_clip: StringName) -> void: hands.set_stowed(true))
	arms.finished.connect(func(_clip: StringName) -> void: hands.set_stowed(false))
	hands.arms = arms
	chores = CabinChores.new()
	chores.name = "CabinChores"
	chores.builder = builder
	chores.arms = arms
	add_child(chores)
	spawner.trails = get_node_or_null("World/Trails") as Node3D
	var strapping := CameraStrapping.new()
	strapping.name = "CameraStrapping"
	strapping.spawner = spawner
	strapping.arms = arms
	add_child(strapping)
	events.game = self
	grade = DreadGrade.new()
	grade.name = "DreadGrade"
	add_child(grade)
	var stamina: Stamina = player.stamina
	stamina.changed.connect(func(value: float, max_value: float) -> void:
		ui.set_stamina(value / max_value, stamina.is_exhausted))
	var presence := Presence.new()
	presence.name = "Presence"
	presence.game = self
	add_child(presence)
	var current := RiverCurrent.new()
	current.name = "RiverCurrent"
	current.river = get_node_or_null("World/River") as Path3D
	current.player = player
	add_child(current)
	var spray := RiverSpray.new()
	spray.name = "RiverSpray"
	spray.river = current.river
	spray.player = player
	add_child(spray)
	quad_keeper = QuadKeeper.new()
	quad_keeper.name = "QuadKeeper"
	quad_keeper.encounter_range = CHECKPOINT_RANGE
	add_child(quad_keeper)
	quad_keeper.setup(self, player, current.river, system_text.get("quad", {}))
	var overlay := get_node_or_null("DebugOverlay") as CanvasLayer
	if overlay:
		overlay.hide()
	builder.build()
	builder.set_sleep_hook(_try_sleep)
	_get_up = Interactable.new()
	_get_up.name = "GetUp"
	_get_up.trigger_type = ""
	_get_up.prompt = str(system_text.get("get_up", "Get up"))
	# Only while lying down (it's on Cal's own body).
	_get_up.enabled = false
	_get_up.intercept = func(_it: Interactable) -> bool:
		get_up()
		return true
	player.add_child(_get_up)
	_connect_signals()
	if Coop.is_active():
		coop = CoopSession.new()
		coop.name = "CoopSession"
		add_child(coop)
		coop.setup(self, player)
		# Another player's photo arrived: an open notebook shows it now.
		coop.photo_arrived.connect(func(_file: String) -> void: ui.notebook.call(&"_queue_refresh"))
		pause_menu.visibility_changed.connect(func() -> void:
			_set_blocked(pause_menu.visible or ui.is_blocking()))
		hands.noise_spread.connect(func(origin: Vector3, loudness: float, sound: StringName, radius: float) -> void:
			if Coop.is_client():
				Coop.send("noise", [origin, loudness, sound, radius], 1))
		Coop.roster_changed.connect(_on_roster_changed)
	ui.fade_to_black(0.0)
	await get_tree().process_frame
	await get_tree().physics_frame
	_start()


func _connect_signals() -> void:
	add_to_group(&"save_on_exit")
	TaskManager.tasks_changed.connect(func() -> void: _autosave_in = minf(_autosave_in, 3.0))
	interactor.focus_changed.connect(func(_target: Interactable, text: String) -> void:
		ui.set_prompt("" if text == "" else "E   " + text))
	ui.blocking_changed.connect(_set_blocked)
	GameState.effect_requested.connect(_on_effect)
	TaskManager.day_end_requested.connect(_on_day_end)
	TaskManager.tasks_changed.connect(_check_minigame_step)
	TaskManager.locate_provider = spawner.collar_position
	spawner.animal_spawned.connect(_on_animal_spawned)
	spawner.read_requested.connect(func(book: String) -> void: ui.open_logbook(book))
	spawner.put_up_refused.connect(_on_put_up_refused)
	builder.enter_mine_requested.connect(_enter_mine)
	builder.leave_mine_requested.connect(_leave_mine)
	builder.fixture_used.connect(_on_fixture_used)
	builder.fixture_refused.connect(ui.show_toast)
	spawner.talk_refused.connect(ui.show_toast)
	hands.first_aid_used.connect(_on_first_aid)
	hands.noise_made.connect(func(origin: Vector3, loudness: float, sound: StringName) -> void:
		events.on_noise(origin, loudness, sound)
		events.scare_raid(loudness))
	quad_keeper.noise_made.connect(hands.make_noise)
	quad_keeper.toast_requested.connect(ui.show_toast)
	quad_keeper.riding_changed.connect(func(on: bool) -> void:
		hands.set_riding(on)
		var ride := quad_keeper.ride if on and is_instance_valid(quad_keeper.ride) else null
		interactor.only = ride.interactable if ride else null
		# The driver can reach the headlight switch on the handlebars.
		interactor.also.clear()
		if ride and quad_keeper.seat == QuadKeeper.DRIVER:
			interactor.also.append(ride.switch_interactable))
	ui.minigame_finished.connect(_on_minigame_finished)
	DialogueRunner.line.connect(_on_line)
	DialogueRunner.finished.connect(func(_id: String) -> void: _check_minigame_step())
	DialogueRunner.finished.connect(_on_dialogue_finished)


func _start() -> void:
	if GameState.start_mode == "crew":
		# A crew member's game: the host's game sends the day (CoopSession).
		return
	var start_day := maxi(Content.command_line_day(), 1)
	if GameState.start_mode == "continue":
		var saved := SaveSystem.read_save()
		if not saved.is_empty() and SaveSystem.restore(saved):
			begin_day(GameState.day, true, saved)
			return
	if GameState.start_mode == "day":
		start_day = clampi(GameState.day, 1, Content.LAST_DAY)
	GameState.reset()
	Notebook.reset()
	ThreatDirector.reset()
	if start_day > 1:
		_fast_forward_to(start_day)
	begin_day(start_day, false)


## For testing from a later day: run every earlier day's guaranteed rewards
## (task, step and end effects that are not world effects), and put up what
## Cal puts up on those days (props with "from_item", such as the day 3
## trail cameras), with their effects.
func _fast_forward_to(target: int) -> void:
	for n in range(1, target):
		var data := Content.day(n)
		for spawn: Dictionary in data.get("spawns", []):
			if spawn.has("from_item") and not GameState.is_placed(str(spawn.get("id", ""))):
				GameState.place_thing(str(spawn.get("id", "")), str(spawn.get("scene", "")), str(spawn.get("place", "")))
				GameState.apply(_state_only(spawn.get("effects", [])))
		for task: Dictionary in data.get("tasks", []):
			for step: Dictionary in task.get("steps", []):
				GameState.apply(_state_only(step.get("effects", [])))
			GameState.apply(_state_only(task.get("effects", [])))
	_queue.clear()


func _state_only(effects: Array) -> Array:
	return effects.filter(func(e: Dictionary) -> bool:
		for key: String in e:
			if key in GameState.WORLD_EFFECTS:
				return false
		return true)


# --- Days ------------------------------------------------------------------------

## Starts day `n`. `loaded`: from a save, so don't save again. `resume`: a
## save made during the day, to carry on from where Cal was.
func begin_day(n: int, loaded: bool, resume: Dictionary = {}) -> void:
	var extra: Dictionary = resume.get("extra", {})
	var mid: Dictionary = extra.get("mid_day", {})
	_busy = true
	_queue.clear()
	DialogueRunner.stop_all()
	ui.close_screens()
	ui.fade_to_black(0.0)
	var data := Content.day(n)
	if data.is_empty():
		push_error("Game: no data for day %d" % n)
		return
	GameState.day = n
	GameState.set_items(data.get("items", []))
	_stop_sleeping()
	sleepers.clear()
	set_party(Coop.count())
	# Where the quad is parked: in a mid-day save, where it was; else, a new
	# morning, at the day's "quad_place" (by the cabin unless the day says),
	# near where Cal wakes: Cal is brought there overnight, and the quad too.
	var park := "" if not mid.is_empty() else str(data.get("quad_place", QuadKeeper.DELIVERY_PLACE))
	quad_keeper.start_day(n, mid.get("quad", extra.get("quad", {})), park, str(data.get("start_place", "")))
	# How the day finds the research cabin's door (shut on day 7, with the
	# note on it); a mid-day save puts it back as it was, later.
	if data.has("cabin_door"):
		builder.set_cabin_door(str(data["cabin_door"]) != "shut", true)
	if not loaded:
		SaveSystem.save_game({"day": n, "quad": quad_keeper.to_dict()})
	TimeOfDay.running = false
	TimeOfDay.declination_deg = declination_for(str(data.get("date", "June 21")))
	TimeOfDay.set_hour(float(data.get("start_hour", 8.0)))
	_day_weather = str(data.get("weather", "clear"))
	set_weather(_day_weather, 0.0)
	AudioDirector.set_mood(str(data.get("music", "calm")))
	_set_mine(false)
	events.reset()
	ThreatDirector.reset()
	# Seeded by the day, so every co-op player's game lays the day out alike.
	seed(day_seed(n))
	spawner.spawn_day(data.get("spawns", []))
	randomize()
	hands.new_day()
	hands.set_headlamp(false)
	_checkpoint = {}
	_encounter_checked.clear()
	_ending_started = false
	_dark_hint_given = false
	_move_player_to(str(data.get("start_place", "cabin_porch")))
	TaskManager.start_day(data)
	if not mid.is_empty():
		_resume_mid_day(resume, mid)
	# The night-2 bear took the screen door off; it isn't put back.
	builder.set_screen_door_torn(n > 2 or GameState.is_set("screen_door_torn"))
	asleep = false
	if coop and Coop.is_host():
		Coop.send("day", {"day": n, "state": SaveSystem.snapshot(), "world": coop_world(),
			"opening": not loaded and data.has("prologue"),
			"near": Vector3.INF if mid.is_empty() else player.global_position, "yaw": player.view_yaw()})
	await get_tree().physics_frame
	if not loaded:
		# The story so far, before the first day's card (any key skips it).
		for card: Dictionary in data.get("prologue", []):
			var text := str(card.get("text", ""))
			ui.show_card(str(card.get("title", "")), text, reading_seconds(text), true)
	ui.show_card(str(data.get("card", "Day %d" % n)), str(data.get("subtitle", "")), 3.5)
	while ui.card.is_active():
		await ui.card.active_changed
	ui.fade_from_black(1.2)
	TimeOfDay.running = true
	_busy = false
	# Day-start saves are made before on_start, so a loaded day replays it
	# too; a mid-day save already has it.
	if mid.is_empty():
		GameState.apply(data.get("on_start", []))


static func day_seed(n: int) -> int:
	return hash("ashfall-day-%d" % n)


## How long a card of this text holds: time to read it at an easy pace.
static func reading_seconds(text: String) -> float:
	return clampf(1.8 + text.split(" ", false).size() / 3.2, 3.0, 12.0)


## Puts a mid-day save back: the story state as saved (begin_day reset the
## kit and the tasks), what was used, the cabin, where Cal stood, the hour.
func _resume_mid_day(saved: Dictionary, mid: Dictionary) -> void:
	SaveSystem.restore(saved)
	spawner.restore_used(mid.get("used", []))
	hands.sprays_left = int(mid.get("sprays", hands.sprays_left))
	builder.set_cabin_door(bool(mid.get("door_open", true)), true)
	builder.set_cabin_windows(mid.get("windows", []))
	var lights: Dictionary = mid.get("lights", {})
	for id: String in lights:
		builder.set_cabin_light(id, bool(lights[id]), true)
	_set_mine(bool(mid.get("in_mine", false)))
	var p: Array = mid.get("position", [])
	if p.size() == 3:
		_put_player(Vector3(float(p[0]), float(p[1]) + 0.1, float(p[2])), float(mid.get("yaw", 0.0)))
	TimeOfDay.set_hour(float(mid.get("hour", TimeOfDay.hour)))


## Saves the day as it stands, with where Cal is, so leaving mid-day carries
## on from here (the pause menu's Quit and Main menu buttons call it).
func save_on_exit() -> void:
	_save_mid_day(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_on_exit()


## A save of the day so far. In danger it saves the last checkpoint instead
## (and only when leaving); during a conversation or a world effect it keeps
## the last save, where the step that started it is still to do.
func _save_mid_day(leaving: bool) -> bool:
	if Coop.is_client():
		return false # Only the host's game saves a co-op game.
	if GameState.day <= 0 or _busy or _restoring or _ending_started or TaskManager.day_over:
		return false
	var data: Dictionary
	var where: Dictionary
	if ThreatDirector.level >= 2:
		if not leaving or _checkpoint.is_empty():
			return false
		data = (_checkpoint["state"] as Dictionary).duplicate(true)
		where = _where(_checkpoint["position"], float(_checkpoint["yaw"]), float(_checkpoint["hour"]),
			bool(_checkpoint["in_mine"]))
	elif _presenting or DialogueRunner.is_running():
		return false
	else:
		data = SaveSystem.snapshot()
		where = _where(quad_keeper.standing_spot(), player.view_yaw(), TimeOfDay.hour, in_mine)
	where["used"] = spawner.used_today.keys()
	where["sprays"] = hands.sprays_left
	where["door_open"] = builder.cabin_door_open()
	where["windows"] = builder.cabin_windows()
	where["lights"] = builder.cabin_lights()
	where["quad"] = quad_keeper.to_dict()
	data["extra"] = {"day": GameState.day, "mid_day": where}
	return SaveSystem.save_data(data)


static func _where(at: Vector3, yaw: float, hour: float, mine: bool) -> Dictionary:
	return {"position": [at.x, at.y, at.z], "yaw": yaw, "hour": hour, "in_mine": mine}


func _on_day_end() -> void:
	if GameState.day >= Content.LAST_DAY:
		return
	_busy = true
	var call := str(TaskManager.day_data.get("evening_call", ""))
	await _wait_for_quiet()
	if call != "" and not Content.dialogue(call).is_empty():
		DialogueRunner.start(call)
		# Waits while it (or anything queued with it) runs. Unlike waiting for
		# its finished signal, this can't hang if the call ends at once or is
		# stopped by a checkpoint.
		await _wait_for_quiet()
	await _wait_for_quiet()
	if coop:
		Coop.send("night")
	ui.fade_to_black(1.6)
	await ui.fade_finished
	ui.show_card(str(system_text.get("night_card", "Night")), "", 1.5)
	await ui.card_finished
	begin_day(GameState.day + 1, false)


## Waits for effects and conversations to finish: up to 8 s for effects
## alone (a stuck effect must not stop the night) and 4 minutes in all.
func _wait_for_quiet() -> void:
	var start := Time.get_ticks_msec()
	while _presenting or DialogueRunner.is_running():
		var waited := (Time.get_ticks_msec() - start) / 1000.0
		if waited > 240.0 or (not DialogueRunner.is_running() and waited > 8.0):
			push_warning("Game: gave up waiting for quiet after %.0f s" % waited)
			break
		await get_tree().process_frame


# --- Co-op (CoopSession, docs/coop-plan.md) -----------------------------------------

## A crew member's game starts the day the host's game is on, from the
## host's story state and world: the same spawns where the host has them,
## the cabin as it stands, the hour and the weather. Not saved, and no
## on_start (the host's game runs the story). Joining mid-day, the crew
## member appears beside Cal (`near`); at a day's start, round its start.
func begin_crew_day(n: int, state: Dictionary, world: Dictionary, opening: bool, near: Vector3, yaw: float) -> void:
	_busy = true
	_queue.clear()
	DialogueRunner.stop_all()
	ui.close_screens()
	ui.fade_to_black(0.0)
	var data := Content.day(n)
	if data.is_empty():
		push_error("Game: no data for day %d" % n)
		return
	coop.apply_state(state)
	GameState.day = n
	_stop_sleeping()
	sleepers.clear()
	set_party(int(world.get("party", Coop.count())))
	quad_keeper.start_day(n, world.get("quad", {}))
	TimeOfDay.running = false
	TimeOfDay.declination_deg = declination_for(str(data.get("date", "June 21")))
	TimeOfDay.set_hour(float(world.get("hour", data.get("start_hour", 8.0))))
	_day_weather = str(world.get("weather", data.get("weather", "clear")))
	set_weather(_day_weather, 0.0)
	AudioDirector.set_mood(str(world.get("music", data.get("music", "calm"))))
	_set_mine(false)
	events.reset()
	ThreatDirector.reset()
	seed(day_seed(n))
	spawner.spawn_day(data.get("spawns", []))
	randomize()
	var layout: Dictionary = world.get("layout", {})
	for id: String in layout:
		var node := spawner.nodes.get(id) as Node3D
		if node and is_instance_valid(node) and not node is Animal and not node is AnimalGroup:
			node.global_transform = layout[id]
	hands.new_day()
	hands.set_headlamp(false)
	_checkpoint = {}
	_encounter_checked.clear()
	_ending_started = false
	_dark_hint_given = false
	asleep = false
	builder.set_screen_door_torn(n > 2 or GameState.is_set("screen_door_torn"))
	apply_coop_world(world)
	TaskManager.day_started.emit(n)
	TaskManager.tasks_changed.emit()
	if near == Vector3.INF:
		_move_player_to(str(data.get("start_place", "cabin_porch")))
	else:
		_set_mine(bool(world.get("in_mine", false)))
		var at := near + CoopSession.slot_offset(Coop.my_slot(), yaw)
		if not in_mine:
			at.y = Places.ground(at.x, at.z)
		_put_player(at + Vector3(0.0, 0.15, 0.0), yaw)
	await get_tree().physics_frame
	if opening:
		for card: Dictionary in data.get("prologue", []):
			var text := str(card.get("text", ""))
			ui.show_card(str(card.get("title", "")), text, reading_seconds(text), true)
	ui.show_card(str(data.get("card", "Day %d" % n)), str(data.get("subtitle", "")), 3.5)
	while ui.card.is_active():
		await ui.card.active_changed
	ui.fade_from_black(1.2)
	TimeOfDay.running = true
	_busy = false


## What a crew member's game needs of the world besides the story state:
## what was used, the cabin's door, windows and lights, the hour, weather
## and music, the quad, and where each spawn stands.
func coop_world() -> Dictionary:
	var layout := {}
	for id: String in spawner.nodes:
		var node := spawner.nodes[id] as Node3D
		if node and is_instance_valid(node) and not node is Animal and not node is AnimalGroup:
			layout[id] = node.global_transform
	var world := _world_small()
	world.merge({"hour": TimeOfDay.hour, "weather": _day_weather, "music": AudioDirector.current_mood(),
		"in_mine": in_mine, "quad": quad_keeper.to_dict(), "layout": layout, "seats": quad_keeper.seats_table(),
		"sleepers": sleepers})
	return world


func _world_small() -> Dictionary:
	var used: Array = spawner.used_today.keys()
	used.sort()
	return {"used": used, "door_open": builder.cabin_door_open(), "windows": Array(builder.cabin_windows()),
		"lights": builder.cabin_lights(), "doors": builder.doors_open(), "party": party_size}


## Every quarter second: the host's game sends the world when it changed;
## a crew member's game tells the host's what this player changed in it
## (used something, opened the door).
func _check_coop_world() -> void:
	var small := _world_small()
	var now := str(small)
	if now == _world_sent:
		return
	if Coop.is_host():
		_world_sent = now
		coop.world_changed()
		return
	var known: Dictionary = coop.get_meta(&"host_world", {})
	for id: Variant in small["used"]:
		if id not in known.get("used", []):
			Coop.send("used", str(id), 1)
	if str(small["door_open"]) != str(known.get("door_open")) or str(small["windows"]) != str(known.get("windows")) \
			or str(small["lights"]) != str(known.get("lights")) or str(small["doors"]) != str(known.get("doors")):
		Coop.send("fixture", {"door_open": small["door_open"], "windows": small["windows"], "lights": small["lights"],
			"doors": small["doors"]}, 1)
	_world_sent = now


## A crew member's game: the world as the host's game has it.
func apply_coop_world(world: Dictionary) -> void:
	spawner.restore_used(world.get("used", []))
	coop_fixture(world)
	if world.has("party") and int(world["party"]) != party_size:
		set_party(int(world["party"]))
	if world.has("seats"):
		quad_keeper.apply_seats(world["seats"])
	if world.has("sleepers"):
		set_sleepers(world["sleepers"])
	# What the host's game has: what this player changes is told apart from it.
	var small := _world_small()
	for key: String in ["used", "door_open", "windows", "lights", "doors"]:
		if world.has(key):
			small[key] = world[key]
	coop.set_meta(&"host_world", small)
	_world_sent = str(_world_small())


## Puts the cabin's door, windows and lights, and the other doors (the drill
## camp's trailer), as `data` has them.
func coop_fixture(data: Dictionary) -> void:
	var doors: Dictionary = data.get("doors", {})
	var open_now := builder.doors_open()
	for id: String in doors:
		if open_now.has(id) and bool(open_now[id]) != bool(doors[id]):
			builder.set_door(id, bool(doors[id]))
	if data.has("door_open") and builder.cabin_door_open() != bool(data["door_open"]):
		builder.set_cabin_door(bool(data["door_open"]))
	if data.has("windows") and str(Array(builder.cabin_windows())) != str(data["windows"]):
		builder.set_cabin_windows(data["windows"])
	var lights: Dictionary = data.get("lights", {})
	var now := builder.cabin_lights()
	for id: String in lights:
		if bool(now.get(id, false)) != bool(lights[id]):
			builder.set_cabin_light(id, bool(lights[id]))


## Host: a crew member used a one-time thing.
func coop_mark_used(id: String) -> void:
	spawner.restore_used([id])


## Host: a crew member made a noise (a shout, the air horn, a howl).
func coop_noise(origin: Vector3, loudness: float, sound: StringName, radius: float) -> void:
	hands.make_noise(origin, loudness, sound, radius)


## A crew member's game: a world effect from the host's game.
func run_shared_effect(effect: Dictionary) -> void:
	_on_effect(effect)


## A crew member's game: someone was caught, so everyone goes back. The
## host's game sends the story state as it was; this player goes back to
## where they were at the last checkpoint, or away from the danger.
func crew_caught(kind: String) -> void:
	if _restoring:
		return
	_restoring = true
	_set_blocked(true)
	shake(0.6, 0.2)
	ui.set_hurt(1.0)
	AudioDirector.play_sfx("sfx/body_thud_01", 0.0)
	ui.fade_to_black(0.35)
	await ui.fade_finished
	var texts: Dictionary = system_text.get("caught", {})
	var text: Dictionary = system_text.get("drowned", {}) if kind == "drowned" else texts.get(kind, texts.get("default", {}))
	ui.show_card(str(text.get("card", "")), str(text.get("subtitle", "")), 4.5)
	await ui.card_finished
	if not _checkpoint.is_empty():
		_set_mine(bool(_checkpoint["in_mine"]))
		_put_player(_checkpoint["position"], float(_checkpoint["yaw"]))
	ui.set_hurt(0.0)
	_set_blocked(false)
	ui.fade_from_black(1.2)
	await ui.fade_finished
	_restoring = false


## A crew member's game: the night falls before the next day.
func crew_night() -> void:
	_busy = true
	ui.fade_to_black(1.6)
	await ui.fade_finished
	ui.show_card(str(system_text.get("night_card", "Night")), "", 1.5)


# --- Co-op: the party's size, and sleeping together -------------------------------

## Bunk beds and quads for `players`: one of each for one or two, two of
## each for three or four.
static func bunks_for(players: int) -> int:
	return 1 if players <= 2 else 2


static func quads_for(players: int) -> int:
	return 1 if players <= 2 else 2


## Sets the world up for `players`: the bunks and bedrolls, and the quads.
func set_party(players: int) -> void:
	party_size = clampi(players, 1, Coop.MAX_PLAYERS)
	builder.set_party(party_size)
	quad_keeper.set_count(quads_for(party_size))


## Someone joined or left. The host's game grows the world for a bigger
## group at once (it shrinks again only in the morning) and forgets a
## sleeper who left, which may leave everyone else asleep.
func _on_roster_changed() -> void:
	if not Coop.is_active():
		return
	quad_keeper.drop_missing_riders()
	if not Coop.is_host():
		return
	if Coop.count() > party_size:
		set_party(Coop.count())
		coop.world_changed()
	if not sleepers.is_empty():
		_sleepers_changed()


## E on a bed (WorldBuilder.set_sleep_hook). In co-op, when going to bed
## would move the story on, this player lies down and waits for the others:
## true. Solo, or when it wouldn't count yet ("Not yet: ..."), the story
## hears of it as before: false.
func _try_sleep(bed: Interactable) -> bool:
	if coop == null or Coop.count() < 2 or asleep:
		return false
	var target := bed.target_id
	if not TaskManager.would_count("interact", {"target": target}):
		return false
	var offers: Array = bed.get_meta(&"berths", [0])
	lie_down(target, free_berth(target, offers))
	return true


## The first of `offers` (berth indexes of `target`) no one else lies in,
## else any free one, else the first offered.
func free_berth(target: String, offers: Array) -> int:
	var taken := {}
	for peer: int in sleepers:
		if peer != Coop.my_id() and str((sleepers[peer] as Array)[0]) == target:
			taken[int((sleepers[peer] as Array)[1])] = true
	for i: int in offers:
		if not taken.has(i):
			return i
	for i in builder.berths(target).size():
		if not taken.has(i):
			return i
	return int(offers[0]) if not offers.is_empty() else 0


## Lies this player down in berth `index` of `target`.
func lie_down(target: String, index: int) -> void:
	var list := builder.berths(target)
	if list.is_empty():
		return
	index = clampi(index, 0, list.size() - 1)
	quad_keeper.unseat()
	arms.cancel()
	_berth = list[index].duplicate()
	_berth["target"] = target
	_berth["index"] = index
	if _berth_seat == null:
		_berth_seat = Marker3D.new()
		_berth_seat.name = "Berth"
		add_child(_berth_seat)
	var xf: Transform3D = _berth["xf"]
	# The eyes a little over the pillow, looking down the bunk.
	_berth_seat.global_transform = Transform3D(xf.basis, xf * Vector3(0.0, 0.22 - Player.SEAT_EYE, 0.72))
	player.sit(_berth_seat)
	asleep = true
	hands.set_riding(true)
	_get_up.enabled = true
	interactor.only = _get_up
	_report_sleep([target, index])
	_show_sleepers()


## Gets up beside the bunk (E, or the host's "wake" once the others are up
## too and the story has moved on).
func get_up() -> void:
	if not asleep:
		return
	_stop_sleeping()
	_report_sleep([])


## Out of the bunk, standing beside it (a caller moving the player on
## puts them where they go next).
func _stop_sleeping() -> void:
	if not asleep:
		return
	var stand: Vector3 = _berth.get("stand", player.global_position)
	var xf: Transform3D = _berth.get("xf", Transform3D.IDENTITY)
	asleep = false
	_berth = {}
	hands.set_riding(false)
	_get_up.enabled = false
	if interactor.only == _get_up:
		interactor.only = null
	ui.set_resting(false)
	if player.seat != null and player.seat == _berth_seat:
		player.stand_up(stand + Vector3(0.0, 0.05, 0.0), Player.heading_of(xf.basis))


## Where this player lies, for the others' games: [the middle of the body,
## the heading toward the feet].
func lying_pose() -> Array:
	var xf: Transform3D = _berth.get("xf", Transform3D(Basis.IDENTITY, player.global_position))
	return [xf.origin - xf.basis.y * 0.1, Player.heading_of(xf.basis)]


func _report_sleep(where: Array) -> void:
	if coop == null:
		return
	if Coop.is_host():
		set_sleeper(Coop.my_id(), where)
	else:
		Coop.send("sleep", where, 1)


## Host: `peer` lay down (`where`: [target, berth]) or got up ([]).
func set_sleeper(peer: int, where: Array) -> void:
	if where.is_empty():
		sleepers.erase(peer)
	else:
		sleepers[peer] = where
	_sleepers_changed()


## Host: tells everyone who's lying down, and once everyone is, lets the
## story hear it: the night (or what comes in it) for all of them.
func _sleepers_changed() -> void:
	if coop == null or not Coop.is_host():
		return
	for peer: int in sleepers.keys():
		if not Coop.players.has(peer):
			sleepers.erase(peer)
	Coop.send("sleepers", sleepers)
	_show_sleepers()
	_check_all_asleep()


func _check_all_asleep() -> void:
	if TaskManager.day_over or sleepers.is_empty() or sleepers.size() < Coop.count():
		return
	var target := str((sleepers.values()[0] as Array)[0])
	for where: Array in sleepers.values():
		if str(where[0]) != target:
			return
	TaskManager.notify("interact", {"target": target})
	if TaskManager.day_over:
		return # Everyone lies on through the evening call, then the night.
	sleepers.clear()
	Coop.send("sleepers", sleepers)
	Coop.send("wake")
	get_up()


## Crew member: who's lying down, from the host's game.
func set_sleepers(list: Dictionary) -> void:
	sleepers = list
	_show_sleepers()


## While lying down: who we're waiting for. Awake: a note when someone
## turns in.
func _show_sleepers() -> void:
	var waiting: Array[String] = []
	for peer: int in Coop.players:
		if not sleepers.has(peer):
			waiting.append(Coop.name_of(peer))
	var texts: Dictionary = system_text.get("sleep", {})
	if asleep:
		ui.set_resting(true, "" if waiting.is_empty() else str(texts.get("waiting", "Waiting for %s.")) % _names(waiting))
	else:
		for peer: int in sleepers:
			if not _sleepers_shown.has(peer) and peer != Coop.my_id():
				ui.show_toast(str(texts.get("lay_down", "%s lay down (%d of %d).")) % [Coop.name_of(peer), sleepers.size(), Coop.count()])
	_sleepers_shown = sleepers.duplicate()


static func _names(list: Array[String]) -> String:
	if list.size() <= 1:
		return "".join(list)
	return ", ".join(list.slice(0, list.size() - 1)) + " and " + list[-1]


## The session ended (the host left, or the connection dropped): back to
## the main menu, which says why.
func coop_ended(reason: String) -> void:
	if reason == "" or not is_inside_tree():
		return # We left ourselves; the pause menu goes to the main menu.
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


## Solar declination on a date like "July 3" or "September 27 to 28".
static func declination_for(date: String) -> float:
	var words := date.to_lower().split(" ", false)
	if words.size() < 2:
		return 23.4
	var month := MONTHS.find(words[0])
	if month < 0:
		return 23.4
	var n: int = MONTH_START[month] + int(words[1])
	return 23.44 * sin(TAU * (284.0 + n) / 365.0)


# --- Effects ---------------------------------------------------------------------

func _on_effect(effect: Dictionary) -> void:
	if coop:
		coop.share_effect(effect)
		if effect.has("dialogue"):
			# Whoever's action led here makes its choices.
			effect = effect.duplicate()
			effect["_by"] = Coop.acting_peer
	_queue.append(effect)
	if not _presenting:
		_present()


func _present() -> void:
	_presenting = true
	while not _queue.is_empty():
		var effect: Dictionary = _queue.pop_front()
		await _run(effect)
	_presenting = false


func _run(effect: Dictionary) -> void:
	if effect.has("dialogue"):
		var was := Coop.acting_peer
		Coop.acting_peer = int(effect.get("_by", was))
		DialogueRunner.start(str(effect["dialogue"]))
		Coop.acting_peer = was
	elif effect.has("event"):
		events.fire(str(effect["event"]))
	elif effect.has("hint"):
		ui.show_hint(str(effect["hint"]))
	elif effect.has("time"):
		_jump_time(float(effect["time"]))
	elif effect.has("teleport"):
		await _teleport(str(effect["teleport"]))
	elif effect.has("weather"):
		_day_weather = str(effect["weather"])
		set_weather(_day_weather, 20.0)
	elif effect.has("music"):
		AudioDirector.set_mood(str(effect["music"]))
	elif effect.has("card"):
		ui.show_card(str(effect["card"]), "", 2.6)
		await ui.card_finished
	elif effect.has("ending"):
		await _play_ending()
	elif effect.has("photo"):
		ui.show_photo(effect["photo"])


func _jump_time(hour: float) -> void:
	TimeOfDay.set_hour(fposmod(hour, 24.0))


func _teleport(place: String) -> void:
	if not Places.exists(place):
		return
	ui.fade_to_black(0.5)
	await ui.fade_finished
	_set_mine(Places.in_mine(place))
	_move_player_to(place)
	await get_tree().physics_frame
	ui.fade_from_black(0.6)
	await ui.fade_finished


func set_weather(kind: String, seconds: float) -> void:
	day_night.set_weather(kind, seconds)
	weather.set_kind(kind)
	life.weather_kind = kind
	AudioDirector.set_weather(kind)


func restore_day_weather(seconds: float) -> void:
	var base := str(TaskManager.day_data.get("weather", "clear"))
	_day_weather = base
	set_weather(base, seconds)


func _move_player_to(place: String) -> void:
	var at := Places.position(place)
	var facing := _facing_for(place, at)
	if coop:
		# The crew stand round Cal, not on top of them.
		at += CoopSession.slot_offset(Coop.my_slot(), facing)
		if not Places.in_mine(place) and not Content.place(place).has("y"):
			at.y = Places.ground(at.x, at.z)
	_put_player(at + Vector3(0.0, 0.15, 0.0), facing)


func _put_player(at: Vector3, yaw: float) -> void:
	quad_keeper.unseat()
	if asleep:
		_stop_sleeping()
		_report_sleep([])
	arms.cancel()
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.neck.rotation = Vector3(0.0, yaw, 0.0)
	player.head.rotation = Vector3.ZERO
	player.reset_physics_interpolation()
	TaskManager.update_position(at)


## Look along the trail or out of a doorway: toward the nearest other place
## that's far enough to be a destination.
func _facing_for(place: String, at: Vector3) -> float:
	var target := ""
	match place:
		"cabin_porch":
			target = "trailhead"
		"trailhead":
			target = "june_gate"
		"mine_inside":
			target = "mine_fork"
		"helipad":
			target = "cabin_porch"
	if target == "" or not Places.exists(target):
		return player.neck.rotation.y
	var to := Places.position(target) - at
	return atan2(-to.x, -to.z)


# --- The mine ----------------------------------------------------------------------

func _enter_mine() -> void:
	if GameState.day < 10 and not _step_targets("mine_entrance"):
		ui.show_toast(str(system_text.get("mine_closed", "")))
		return
	await _teleport("mine_inside")
	hands.set_headlamp(true)


func _leave_mine() -> void:
	if GameState.is_set("mine_collapsed"):
		ui.show_toast(str(system_text.get("mine_blocked", "")))
		return
	await _teleport("mine_entrance")


func _set_mine(on: bool) -> void:
	in_mine = on
	day_night.set_interior(on)
	hands.set_underground(on)
	AudioDirector.set_interior(on)
	weather.set_indoors(on)
	life.interior = on


func _step_targets(target: String) -> bool:
	for entry: Dictionary in TaskManager.current_steps():
		var trigger: Dictionary = (entry.get("step", {}) as Dictionary).get("trigger", {})
		if trigger.get("target", "") == target:
			return true
	return false


func _on_fixture_used(id: String, mattered: bool) -> void:
	if mattered:
		return
	match id:
		"cabin_radio":
			AudioDirector.play_sfx("sfx/radio_squelch_01", -6.0)
			ui.show_toast(str(system_text.get("radio_dead" if GameState.is_set("radio_dead") else "radio_idle", "")))
		"food_locker":
			if builder.storing_food:
				return
			var key := "locker_idle" if GameState.is_set("food_stored") else "locker_empty"
			ui.show_toast(str(system_text.get(key, "")))
		"cabin_basin":
			await chores.splash_face()
			ui.show_toast(_next_line("cabin_basin"))
		"cabin_shelves":
			AudioDirector.play_sfx("sfx/cloth_rustle_01", -12.0)
			ui.show_toast(_next_line("cabin_shelves"))
		"cabin_chart":
			AudioDirector.play_sfx("sfx/paper_page_02", -8.0)
			ui.show_toast(_next_line("cabin_chart"))
		"cabin_wall_map":
			AudioDirector.play_sfx("sfx/paper_page_01", -8.0)
			ui.open_map()


## E on a flagged stake without what goes up there (system text
## "put_up_without", by item).
func _on_put_up_refused(item: String) -> void:
	var texts: Dictionary = system_text.get("put_up_without", {})
	AudioDirector.play_sfx("sfx/cloth_rustle_01", -14.0)
	ui.show_toast(str(texts.get(item, texts.get("default", ""))))


## The next of a system text's lines (a list is gone through in turn).
func _next_line(key: String) -> String:
	var value: Variant = system_text.get(key, "")
	if not value is Array or (value as Array).is_empty():
		return str(value)
	var lines: Array = value
	var i: int = _line_turns.get(key, 0)
	_line_turns[key] = i + 1
	return str(lines[i % lines.size()])


# --- Encounters and checkpoints -------------------------------------------------

func _on_animal_spawned(animal: Node3D, encounter: String) -> void:
	animal.set_meta(&"home", animal.global_position)
	if animal.has_signal("player_caught"):
		animal.connect("player_caught", func(who: Node3D) -> void: caught_by(str(who.get("kind")), who))
	if animal.has_signal("encounter_ended"):
		animal.connect("encounter_ended", func(enc: String, survived: bool) -> void:
			if survived and enc != "":
				_set_once(enc + "_survived")
				TaskManager.notify("survive", {"encounter": enc}))
	if animal.has_signal("herd_refused"):
		animal.connect("herd_refused", ui.show_toast)
	if encounter != "":
		_watch_encounter(animal, encounter)
	# Herds and packs come back as a holder node: hook up their members too.
	for child in animal.find_children("*", "", true, false):
		if child.has_signal("player_caught"):
			child.connect("player_caught", func(who: Node3D) -> void: caught_by(str(who.get("kind")), who))


## What an encounter animal did, as story flags dialogue can follow:
## "<encounter>_noticed" (it noticed Cal), "<encounter>_sprayed" (the spray
## reached it) and "<encounter>_survived" (over, Cal unhurt). A bear that was
## sprayed off or survived before a save stays away when it is restored.
func _watch_encounter(animal: Node3D, encounter: String) -> void:
	if animal.has_signal("state_changed"):
		animal.connect("state_changed", func(state: StringName) -> void:
			if state in NOTICING_STATES:
				_set_once(encounter + "_noticed"))
	if animal.has_signal("sprayed"):
		animal.connect("sprayed", func() -> void: _set_once(encounter + "_sprayed"))
	if animal.has_method("stay_away") and (GameState.is_set(encounter + "_sprayed") or GameState.is_set(encounter + "_survived")):
		animal.call("stay_away")


func _set_once(flag: String) -> void:
	if not GameState.is_set(flag):
		GameState.set_flag(flag)


## Remembers where Cal is and the story state, for an encounter going wrong.
func take_checkpoint() -> void:
	_checkpoint = {
		"state": SaveSystem.snapshot(),
		"position": player.global_position,
		"yaw": player.neck.rotation.y,
		"hour": TimeOfDay.hour,
		"in_mine": in_mine,
	}


## An animal (or the flood) caught Cal: black out and put them back at the
## last checkpoint, a little later in the day, with the animal calmed.
func caught_by(kind: String, animal: Node3D) -> void:
	if _restoring:
		return
	if Coop.is_client():
		# The host's game decides: everyone goes back together.
		Coop.send("caught", kind, 1)
		return
	if coop:
		Coop.send("caught", kind)
	_restoring = true
	_set_blocked(true)
	shake(0.6, 0.2)
	ui.set_hurt(1.0)
	AudioDirector.play_sfx("sfx/body_thud_01", 0.0)
	ui.fade_to_black(0.35)
	await ui.fade_finished
	DialogueRunner.stop_all()
	var texts: Dictionary = system_text.get("caught", {})
	var text: Dictionary = system_text.get("drowned", {}) if kind == "drowned" else texts.get(kind, texts.get("default", {}))
	ui.show_card(str(text.get("card", "")), str(text.get("subtitle", "")), 4.5)
	await ui.card_finished
	if not _checkpoint.is_empty():
		SaveSystem.restore(_checkpoint["state"])
		_set_mine(bool(_checkpoint["in_mine"]))
		var back: Vector3 = _checkpoint["position"]
		# Keep clear of where the animal will be: home, if it goes back there.
		var threat_at := Vector3.INF
		if animal and is_instance_valid(animal):
			threat_at = animal.get_meta(&"home") if animal.has_meta(&"home") else animal.global_position
		if threat_at != Vector3.INF and back.distance_to(threat_at) < 40.0:
			var away := back - threat_at
			away.y = 0.0
			back += away.normalized() * 40.0
			back.y = Places.ground(back.x, back.z) + 0.2
		_put_player(back, float(_checkpoint["yaw"]))
		TimeOfDay.set_hour(float(_checkpoint["hour"]) + 0.25)
	elif animal and is_instance_valid(animal):
		var away := player.global_position - animal.global_position
		away.y = 0.0
		var back := player.global_position + away.normalized() * 50.0
		back.y = Places.ground(back.x, back.z) + 0.2
		_put_player(back, player.neck.rotation.y)
	if animal and is_instance_valid(animal):
		if animal.has_method("calm_down"):
			animal.call("calm_down")
		if animal.has_meta(&"home"):
			animal.global_position = animal.get_meta(&"home")
	ui.set_hurt(0.0)
	_set_blocked(false)
	ui.fade_from_black(1.2)
	await ui.fade_finished
	_restoring = false
	_restart_evented_encounters()


## Encounters a world event starts (the cabin raid) don't start again by
## themselves after a checkpoint, so their "survive" step could never finish:
## start them again.
func _restart_evented_encounters() -> void:
	for entry: Dictionary in TaskManager.current_steps():
		var trigger: Dictionary = (entry.get("step", {}) as Dictionary).get("trigger", {})
		if str(trigger.get("type", "")) == "survive" and str(trigger.get("encounter", "")) == "cabin_raid":
			await get_tree().create_timer(4.0).timeout
			if not _restoring:
				events.fire("black_bear_raid")
			return


## Safety net: a "survive" step whose animal is gone (freed, or the day's
## spawns changed) can't be finished by the animal, so it counts as survived.
func _check_orphan_encounters() -> void:
	if _busy or _restoring:
		return
	for entry: Dictionary in TaskManager.current_steps():
		var trigger: Dictionary = (entry.get("step", {}) as Dictionary).get("trigger", {})
		if str(trigger.get("type", "")) != "survive":
			continue
		var enc := str(trigger.get("encounter", ""))
		var found := false
		for node in get_tree().get_nodes_in_group(&"animal"):
			var holder := node.get_parent()
			if str(node.get_meta(&"encounter", "")) == enc or (holder and str(holder.get_meta(&"encounter", "")) == enc):
				found = true
				break
		if not found:
			push_warning("Game: no animal left for encounter '%s'; counting it as survived" % enc)
			TaskManager.notify("survive", {"encounter": enc})


func _process(delta: float) -> void:
	if coop:
		_world_check -= delta
		if _world_check <= 0.0:
			_world_check = 0.25
			_check_coop_world()
	if _shake_time > 0.0:
		_shake_time -= delta
		var s := _shake_strength * clampf(_shake_time, 0.0, 1.0)
		camera.h_offset = randf_range(-s, s)
		camera.v_offset = randf_range(-s, s)
	elif camera.h_offset != 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	day_night.dread_fog = grade.current()
	_orphan_check -= delta
	if _orphan_check <= 0.0 and not Coop.is_client():
		_orphan_check = 2.0
		_check_orphan_encounters()
	if player.hold_still and not DialogueRunner.is_running():
		_end_conversation() # Stopped without finishing, e.g. by a checkpoint.
	if _busy:
		return
	_autosave_in -= delta
	if _autosave_in <= 0.0:
		_autosave_in = AUTOSAVE_SECONDS if _save_mid_day(false) else 5.0
	TaskManager.update_position(player.global_position)
	_check_encounters()
	_face_npcs()
	if not _dark_hint_given and not in_mine and TimeOfDay.sun_elevation_deg() < -4.0 and GameState.has_item("headlamp"):
		_dark_hint_given = true
		if not hands.headlamp_on():
			ui.show_hint(str(system_text.get("headlamp_hint", "")))


func _check_encounters() -> void:
	for node: Node3D in spawner.nodes.values():
		if not is_instance_valid(node):
			continue
		var encounter := str(node.get_meta(&"encounter", ""))
		if encounter == "" or _encounter_checked.has(encounter):
			continue
		if node.global_position.distance_to(player.global_position) < CHECKPOINT_RANGE:
			_encounter_checked[encounter] = true
			take_checkpoint()


func _face_npcs() -> void:
	for node in get_tree().get_nodes_in_group(&"npc"):
		var figure := node as NpcFigure
		if figure and figure.global_position.distance_to(player.global_position) < 10.0:
			figure.face(camera.global_position)


func _on_line(speaker: String, _text: String, radio: bool) -> void:
	if radio:
		return
	var speaking: NpcFigure = null
	for node in get_tree().get_nodes_in_group(&"npc"):
		var figure := node as NpcFigure
		if figure:
			var is_speaker := str(figure.get_meta(&"npc_id", "")) == speaker
			figure.set_talking(is_speaker)
			if is_speaker:
				speaking = figure
	# Face to face: Cal stops and turns to whoever speaks.
	if speaking and speaking.global_position.distance_to(player.global_position) < TALK_RANGE:
		_talk_partner = speaking
		player.hold_still = true
		_turn_view_to(speaking.head_position())


func _on_dialogue_finished(_id: String) -> void:
	for node in get_tree().get_nodes_in_group(&"npc"):
		var figure := node as NpcFigure
		if figure:
			figure.set_talking(false)
	_end_conversation()


func _end_conversation() -> void:
	_talk_partner = null
	player.hold_still = false


## Eases Cal's view to look at `point` over about half a second.
func _turn_view_to(point: Vector3) -> void:
	# From the body, not the camera, which follows a frame later.
	var eye := player.global_position + Vector3.UP * player.eye_height
	var to := point - eye
	if to.length() < 0.2:
		return
	var yaw := atan2(-to.x, -to.z)
	var neck: Node3D = player.neck
	var head: Node3D = player.head
	yaw = neck.rotation.y + wrapf(yaw - neck.rotation.y, -PI, PI)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), deg_to_rad(-60.0), deg_to_rad(60.0))
	if _view_tween and _view_tween.is_valid():
		_view_tween.kill()
	_view_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_view_tween.tween_property(neck, "rotation:y", yaw, 0.55)
	_view_tween.tween_property(head, "rotation:x", pitch, 0.55)


## Shakes the camera for `seconds` by up to `strength` meters.
func shake(seconds: float, strength: float) -> void:
	_shake_time = seconds
	_shake_strength = strength


func _set_blocked(blocked: bool) -> void:
	interactor.blocked = blocked
	hands.blocked = blocked
	player.process_mode = Node.PROCESS_MODE_DISABLED if blocked else Node.PROCESS_MODE_INHERIT
	if not blocked and not get_tree().paused and not ui.is_blocking():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- First aid ----------------------------------------------------------------------

func _live_minigame() -> String:
	for entry: Dictionary in TaskManager.current_steps():
		var trigger: Dictionary = (entry.get("step", {}) as Dictionary).get("trigger", {})
		if trigger.get("type", "") == "minigame":
			return str(trigger.get("id", ""))
	return ""


func _check_minigame_step() -> void:
	if _live_minigame() == "" or _minigame_running or DialogueRunner.is_busy():
		return
	if GameState.has_item("first_aid_kit"):
		hands.select_item("first_aid_kit")
	ui.show_hint(str(system_text.get("first_aid_hint", "")))


func _on_first_aid() -> void:
	var id := _live_minigame()
	if id == "":
		ui.show_toast("Nothing to treat right now.")
		return
	_minigame_running = true
	ui.start_minigame(id)


func _on_minigame_finished(id: String, success: bool) -> void:
	_minigame_running = false
	if not success:
		return
	GameState.add_stat("supplies", -1)
	TaskManager.notify("minigame", {"id": id})


# --- The ending -----------------------------------------------------------------------

func _play_ending() -> void:
	if _ending_started:
		return
	_ending_started = true
	_busy = true
	var guard := 0
	while DialogueRunner.is_running() and guard < 20000:
		guard += 1
		await get_tree().process_frame
	var result := GameState.choose_ending()
	var ending: Dictionary = result.get("ending", {})
	var cards: Array = result.get("cards", [])
	ui.fade_to_black(2.5)
	await ui.fade_finished
	TimeOfDay.running = false
	AudioDirector.set_mood("ending")
	ui.show_ending(str(ending.get("title", "")), cards)
	await ui.ending_finished
	SaveSystem.delete_save()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


# --- Testing shortcuts (debug builds only) ------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	match key.keycode:
		KEY_F6:
			_debug_complete_step()
		KEY_F7:
			if not _busy and not Coop.is_client(): # The host's game runs the days.
				_busy = true
				begin_day(mini(GameState.day + 1, Content.LAST_DAY), false)


## Completes the current step of the first unfinished task (for testing),
## or ends the day when every task is done.
func _debug_complete_step() -> void:
	if TaskManager.all_done():
		var end: Dictionary = (TaskManager.day_data.get("end", {}) as Dictionary).get("trigger", {})
		if end.get("type", "") == "dialogue_done":
			TaskManager.notify("dialogue_done", {"id": end.get("id", "")})
		else:
			TaskManager.notify(str(end.get("type", "interact")), {"target": end.get("target", "")})
		return
	for task: Dictionary in TaskManager.tasks():
		if TaskManager.is_task_done(task) or not TaskManager.is_task_open(task):
			continue
		var index := int(TaskManager.progress[task["id"]])
		var step: Dictionary = task["steps"][index]
		var trigger: Dictionary = step.get("trigger", {})
		var place := str(trigger.get("place", ""))
		if place != "":
			_put_player(Places.position(place) + Vector3(0.0, 0.2, 0.0), player.neck.rotation.y)
			return
		match str(trigger.get("type", "")):
			"interact", "collect":
				TaskManager.notify(trigger["type"], {"target": trigger.get("target", "")})
			"talk":
				TaskManager.notify("talk", {"npc": trigger.get("npc", "")})
			"dialogue_done", "minigame":
				TaskManager.notify(trigger["type"], {"id": trigger.get("id", "")})
			"photo":
				TaskManager.notify("photo", {"subjects": [trigger.get("subject", "")]})
			"survive":
				TaskManager.notify("survive", {"encounter": trigger.get("encounter", "")})
			"flag":
				GameState.set_flag(str(trigger.get("flag", "")), true)
			"hour":
				TimeOfDay.set_hour(float(trigger.get("hour", 12.0)))
			"telemetry", "locate":
				var where: Variant = spawner.collar_position(str(trigger.get("collar", "")))
				if where is Vector3:
					_put_player(where + Vector3(0.0, 1.0, 0.0), player.neck.rotation.y)
				for i in 3:
					Notebook.add_bearing(player.global_position + Vector3(i * 50.0, 0.0, 0.0), 0.0, str(trigger.get("collar", "")), 1.0)
		return
