extends Node
## Runs one story day's tasks and events (data/days/dayNN.json): watches for
## each live trigger, advances task steps in order, fires one-shot events, and
## lets the day end once every task is done.
##
## The world reports what happens through notify() ("interact", "talk",
## "photo", "collect", "survive", "minigame") and update_position(); flags,
## dialogue endings, the clock and telemetry bearings are watched directly.
##
## A task with an "after" list only starts once those tasks are done (the
## night after the day's work). And the clock waits for the story: it stops
## at the hour of an "hour" step that isn't live yet, or of a step's cut to a
## time ({"time": h}) that hasn't happened, so dusk can't come before Cal has
## done what leads to it (TimeOfDay.stop_hour).

signal day_started(day: int)
signal tasks_changed
signal step_done(task_id: String, step: int)
signal task_done(task_id: String)
signal event_fired(event_id: String)
## The end trigger fired with every task done: the day is over.
signal day_end_requested
## The end trigger fired too early; `reason` says what is left.
signal end_blocked(reason: String)

const DEFAULT_REACH_RADIUS := 6.0
const DEFAULT_LOCATE_RADIUS := 40.0
## Telemetry bearings only count when taken from spots this far apart.
const BEARING_SPACING := 40.0
## Hours the clock may sit past a hold and still count as held there.
const CLOCK_SLACK := 0.001

var day_data: Dictionary = {}
## Task id -> index of its current step (== step count when done).
var progress: Dictionary = {}
var fired_events: Dictionary = {}
var day_over: bool = false
## What already happened today that a later step still counts, since steps
## go in order and doing something early must not lose it: an encounter
## survived ("survive:<encounter>"), a photo's subjects ("photo:<subject>")
## and one-time things used ("interact:<target>", "collect:<target>"). Only
## task steps look here; events and the day's end don't.
var happened: Dictionary = {}
## Where a spawned thing is now, by id (collars move): Callable(id) -> Variant
## (a Vector3, or null if unknown). Set by the world.
var locate_provider: Callable
## Hours since midnight of the day's first morning; goes past 24 after midnight.
var clock: float = 0.0
var _last_hour: float = -1.0
var _player_position: Vector3 = Vector3.INF
## Co-op, on the host: where each of the field crew stands (peer id ->
## Vector3). Reach and locate steps count anyone who is there.
var crew_positions: Dictionary = {}


func _ready() -> void:
	GameState.flag_changed.connect(func(_flag: String, _value: Variant) -> void: _check_state())
	DialogueRunner.finished.connect(func(id: String) -> void:
		# A crew member's game only shows conversations: the host's hears them end.
		if not Coop.is_client():
			notify("dialogue_done", {"id": id}))
	Notebook.bearing_added.connect(func(_b: Dictionary) -> void: _check_state())
	TimeOfDay.time_changed.connect(_on_time_changed)


func start_day(data: Dictionary) -> void:
	day_data = data
	progress.clear()
	fired_events.clear()
	happened.clear()
	day_over = false
	for task: Dictionary in data.get("tasks", []):
		progress[task.get("id", "")] = 0
	clock = float(data.get("start_hour", 8.0))
	_last_hour = -1.0
	day_started.emit(int(data.get("day", 0)))
	tasks_changed.emit()
	_check_state()


func tasks() -> Array:
	return day_data.get("tasks", [])


func is_task_done(task: Dictionary) -> bool:
	return int(progress.get(task.get("id", ""), 0)) >= (task.get("steps", []) as Array).size()


## Whether a task has begun: every task named in its "after" list is done.
## Until then none of its steps is live.
func is_task_open(task: Dictionary) -> bool:
	var after: Variant = task.get("after", [])
	if not after is Array:
		return true
	for other: Dictionary in tasks():
		if str(other.get("id", "")) in after and not is_task_done(other):
			return false
	return true


func all_done() -> bool:
	for task: Dictionary in tasks():
		if not is_task_done(task):
			return false
	return true


## The step each unfinished task is waiting on: [{"task", "step", "text"}].
func current_steps() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for task: Dictionary in tasks():
		if is_task_done(task) or not is_task_open(task):
			continue
		var step: Dictionary = task["steps"][int(progress[task["id"]])]
		result.append({"task": task, "step": step, "text": step.get("text", task.get("text", ""))})
	return result


## True if a step today waits for E on the thing called `target`.
func names_target(target: String) -> bool:
	for task: Dictionary in tasks():
		for step: Dictionary in task.get("steps", []):
			var trigger: Dictionary = step.get("trigger", {})
			if trigger.get("type", "") == "interact" and trigger.get("target", "") == target:
				return true
	return false


## Where today's tasks are with talking to `npc`: "live" (a current step
## asks for it), "waiting" (only a later step does), "done" (every step that
## asks for it is behind) or "none".
func talk_state(npc: String) -> String:
	var waiting := false
	var done := false
	for task: Dictionary in tasks():
		var steps: Array = task.get("steps", [])
		var reached := int(progress.get(task["id"], 0))
		for i in steps.size():
			var trigger: Dictionary = (steps[i] as Dictionary).get("trigger", {})
			if trigger.get("type", "") != "talk" or trigger.get("npc", "") != npc:
				continue
			if i < reached:
				done = true
			elif i == reached and is_task_open(task):
				return "live"
			else:
				waiting = true
	if waiting:
		return "waiting"
	return "done" if done else "none"


## Cal used something that only counts later: says what comes first.
func explain_not_yet() -> void:
	var next := next_objective()
	if next != "":
		end_blocked.emit("Not yet: " + next)


## The first unfinished step's text, for the HUD.
func next_objective() -> String:
	var steps := current_steps()
	if not steps.is_empty():
		return steps[0]["text"]
	if not day_over and day_data.has("end"):
		return str(day_data["end"].get("text", ""))
	return ""


## Something happened in the world. `info` holds what the matching trigger
## type needs: {"target"}, {"npc"}, {"id"}, {"subjects"}, {"encounter"}.
## Reports something Cal did. True if it advanced a task, fired an event or
## ended the day.
## In co-op a crew member's game sends it to the host's game, which runs the
## tasks, and answers with whether it will count there.
func notify(type: String, info: Dictionary) -> bool:
	if Coop.forwarding():
		Coop.forward(&"TaskManager", &"notify", [type, info])
		return would_count(type, info)
	_remember(type, info)
	var mattered := _fire_matching(func(trigger: Dictionary) -> bool: return _matches(trigger, type, info))
	_update_clock_limit()
	return mattered


func update_position(position: Vector3) -> void:
	_player_position = position
	_check_state()


func _on_time_changed(hour: float) -> void:
	if _last_hour >= 0.0 and hour < _last_hour - 12.0:
		clock += 24.0 - _last_hour + hour
	elif _last_hour >= 0.0:
		clock += hour - _last_hour
	else:
		clock = hour if hour >= float(day_data.get("start_hour", 0.0)) - 0.01 else hour + 24.0
	_last_hour = hour
	_check_state()


## Triggers that depend on state, not a single happening: reach, locate,
## flag, telemetry, hour. Only the game running the story checks them.
func _check_state() -> void:
	if Coop.is_client():
		return
	if not day_data.is_empty():
		_fire_matching(_state_holds)
	_update_clock_limit()


## The latest point on `clock` the clock may run to by itself, or INF: the
## earliest hour that a step still to come needs to come first, that is the
## hour of an "hour" step that isn't live yet and the hour of a step's cut to
## a time ({"time": h}) until that step is done.
func clock_limit() -> float:
	if day_data.is_empty() or day_over:
		return INF
	var limit := INF
	for task: Dictionary in tasks():
		var steps: Array = task.get("steps", [])
		var open := is_task_open(task)
		var at := int(progress.get(task.get("id", ""), 0))
		for i in range(at, steps.size()):
			var step: Dictionary = steps[i]
			var trigger: Dictionary = step.get("trigger", {})
			if trigger.get("type", "") == "hour" and (i > at or not open):
				limit = minf(limit, _day_hour(float(trigger.get("hour", 0.0))))
			for effect: Variant in step.get("effects", []):
				if effect is Dictionary and (effect as Dictionary).has("time"):
					limit = minf(limit, _day_hour(float(effect["time"])))
	# Already past it (a jump, an old save): there is nothing to hold back.
	return limit if limit + CLOCK_SLACK >= clock else INF


## An hour of the day as a point on `clock`: hours before the day's first
## hour are the next morning's.
func _day_hour(hour: float) -> float:
	return hour + 24.0 if hour < float(day_data.get("start_hour", 0.0)) - 0.01 else hour


func _update_clock_limit() -> void:
	var limit := clock_limit()
	TimeOfDay.stop_hour = -1.0 if limit == INF else fposmod(limit, 24.0)


## Whether a happening would advance a live step, fire an event or end the
## day, without doing it (a crew member's game, guessing what the host's
## will make of it).
func would_count(type: String, info: Dictionary) -> bool:
	if day_data.is_empty() or day_over:
		return false
	for entry: Dictionary in current_steps():
		if _matches((entry["step"] as Dictionary).get("trigger", {}), type, info):
			return true
	for event: Dictionary in day_data.get("events", []):
		if not fired_events.has(str(event.get("id", ""))) and _matches(event.get("trigger", {}), type, info) \
				and GameState.check(event.get("if", {})):
			return true
	return all_done() and _matches((day_data.get("end", {}) as Dictionary).get("trigger", {}), type, info)


## Everyone whose position counts: Cal, and in co-op the field crew.
func _positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _player_position != Vector3.INF:
		out.append(_player_position)
	for at: Variant in crew_positions.values():
		if at is Vector3:
			out.append(at)
	return out


func _state_holds(trigger: Dictionary) -> bool:
	match trigger.get("type", ""):
		"reach":
			var p := Content.place_xz(str(trigger.get("place", "")))
			var r := float(trigger.get("radius", DEFAULT_REACH_RADIUS))
			for at in _positions():
				if Vector2(at.x, at.z).distance_to(p) <= r:
					return true
			return false
		"locate":
			if not locate_provider.is_valid():
				return false
			var where: Variant = locate_provider.call(str(trigger.get("collar", "")))
			if not where is Vector3:
				return false
			var r := float(trigger.get("radius", DEFAULT_LOCATE_RADIUS))
			for at in _positions():
				if Vector2(at.x - where.x, at.z - where.z).length() <= r:
					return true
			return false
		"flag":
			return GameState.is_set(str(trigger.get("flag", "")))
		"telemetry":
			return Notebook.spread_bearings(str(trigger.get("collar", "")), BEARING_SPACING) >= int(trigger.get("bearings", 2))
		"hour":
			return clock >= _day_hour(float(trigger.get("hour", 0.0)))
	return false


func _remember(type: String, info: Dictionary) -> void:
	match type:
		"survive":
			happened["survive:" + str(info.get("encounter", ""))] = true
		"photo":
			for subject: Variant in info.get("subjects", []):
				happened["photo:" + str(subject)] = true
		"interact", "collect":
			# Only one-time things: anything else can simply be used again.
			if bool(info.get("once", false)):
				happened[type + ":" + str(info.get("target", ""))] = true


## Whether a step's happening already took place today (see `happened`).
func _happened_already(trigger: Dictionary) -> bool:
	var type := str(trigger.get("type", ""))
	match type:
		"survive":
			return happened.has("survive:" + str(trigger.get("encounter", "")))
		"photo":
			return happened.has("photo:" + str(trigger.get("subject", "")))
		"interact", "collect":
			return happened.has(type + ":" + str(trigger.get("target", "")))
	return false


static func _matches(trigger: Dictionary, type: String, info: Dictionary) -> bool:
	if trigger.get("type", "") != type:
		return false
	match type:
		"interact", "collect":
			return trigger.get("target", "") == info.get("target", "")
		"talk":
			return trigger.get("npc", "") == info.get("npc", "")
		"dialogue_done", "minigame":
			return trigger.get("id", "") == info.get("id", "")
		"photo":
			return trigger.get("subject", "") in info.get("subjects", [])
		"survive":
			return trigger.get("encounter", "") == info.get("encounter", "")
	return false


## Advances every task whose current step's trigger passes `test`, fires
## every live event whose trigger passes, then tries the end trigger.
## Repeats while something changed, since one step can enable the next.
func _fire_matching(test: Callable) -> bool:
	if day_data.is_empty() or day_over:
		return false
	var any := false
	var changed := true
	var guard := 0
	while changed and guard < 32:
		changed = false
		guard += 1
		for task: Dictionary in tasks():
			if is_task_done(task) or not is_task_open(task):
				continue
			var index := int(progress[task["id"]])
			var step: Dictionary = task["steps"][index]
			var trigger: Dictionary = step.get("trigger", {})
			if not test.call(trigger) and not _happened_already(trigger):
				continue
			progress[task["id"]] = index + 1
			step_done.emit(task["id"], index)
			GameState.apply(step.get("effects", []))
			if is_task_done(task):
				GameState.apply(task.get("effects", []))
				task_done.emit(task["id"])
			tasks_changed.emit()
			changed = true
			any = true
			test = _either(test)
		for event: Dictionary in day_data.get("events", []):
			var id: String = event.get("id", "")
			if fired_events.has(id) or not test.call(event.get("trigger", {})):
				continue
			if not GameState.check(event.get("if", {})):
				continue
			fired_events[id] = true
			event_fired.emit(id)
			GameState.apply(event.get("effects", []))
			changed = true
			any = true
	var end: Dictionary = day_data.get("end", {})
	if not end.is_empty() and test.call(end.get("trigger", {})):
		if all_done():
			day_over = true
			GameState.apply(end.get("effects", []))
			day_end_requested.emit()
			return true
		elif not any and end.get("trigger", {}).get("type", "") != "reach":
			# Only when nothing else came of it: turning in for the night
			# with the bed is not a try at ending the day.
			end_blocked.emit("Not yet: " + next_objective())
			return true
	return any


## After a step advances, newly current steps may already hold by state, so
## later passes test both the happening and the state.
func _either(test: Callable) -> Callable:
	if test == _state_holds:
		return test
	return func(trigger: Dictionary) -> bool: return test.call(trigger) or _state_holds(trigger)


func to_dict() -> Dictionary:
	return {"day": int(day_data.get("day", 0)), "progress": progress.duplicate(),
		"fired_events": fired_events.duplicate(), "happened": happened.duplicate(),
		"day_over": day_over, "clock": clock}


## Restores progress on the day saved (loads that day's data).
func from_dict(data: Dictionary) -> void:
	var day := int(data.get("day", 0))
	if day <= 0:
		return
	day_data = Content.day(day)
	progress = (data.get("progress", {}) as Dictionary).duplicate()
	for task: Dictionary in tasks():
		if not progress.has(task.get("id", "")):
			progress[task.get("id", "")] = 0
		else:
			progress[task["id"]] = int(progress[task["id"]])
	fired_events = (data.get("fired_events", {}) as Dictionary).duplicate()
	happened = (data.get("happened", {}) as Dictionary).duplicate()
	day_over = bool(data.get("day_over", false))
	clock = float(data.get("clock", day_data.get("start_hour", 8.0)))
	_last_hour = -1.0
	tasks_changed.emit()
	_update_clock_limit()
