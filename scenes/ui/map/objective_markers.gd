extends RefCounted
## Where the day's objectives are on the field map. Turns a task step (its
## "markers" list if it has one, see docs/content-format.md, otherwise its
## trigger) into targets, and targets into map points: world x/z, the same
## coordinates the map image uses. The map only shows the surface, so
## anything in the mine is marked at the mine entrance.
##
## A target is a Dictionary:
##   "place"   place id to mark ("" if only a live node can say where it is),
##   "group"   group of a live node to follow instead, if one is found:
##             "npc" (meta npc_id) or "interactable" (target_id); "" for none,
##   "id"      the id that node carries,
##   "collar"  for telemetry steps, the collar whose bearings tick a spot off,
##   "primary" true for the first current step (the HUD's objective).

const FieldMap := preload("res://scenes/ui/map/field_map.gd")
const MINE_ENTRANCE := "mine_entrance"


## Targets for everything Cal can do now: each current step (entries from
## TaskManager.current_steps(), {"task", "step", "text"}), or the day's end
## trigger once no step is left and the day isn't over.
static func current_targets(entries: Array, day_data: Dictionary, day_over: bool) -> Array[Dictionary]:
	var spawns: Array = day_data.get("spawns", [])
	var result: Array[Dictionary] = []
	if entries.is_empty():
		var end: Dictionary = day_data.get("end", {})
		if day_over or end.is_empty():
			return result
		for target in step_targets(end, spawns):
			target["primary"] = true
			result.append(target)
		return result
	for i in entries.size():
		var step: Dictionary = (entries[i] as Dictionary).get("step", {})
		for target in step_targets(step, spawns):
			target["primary"] = i == 0
			result.append(target)
	return result


## What one step (or the day's end) points at: its "markers" places if it
## lists any (they replace what the trigger would mark; [] marks nothing),
## otherwise what its trigger names. `spawns` is the day's spawn list.
static func step_targets(step: Dictionary, spawns: Array) -> Array[Dictionary]:
	var trigger: Dictionary = step.get("trigger", {})
	var collar := str(trigger.get("collar", "")) if trigger.get("type", "") == "telemetry" else ""
	var result: Array[Dictionary] = []
	if step.has("markers"):
		var places: Variant = step["markers"]
		if places is Array:
			for place: Variant in places:
				if Places.exists(str(place)):
					result.append(_target(str(place), "", "", collar))
		return result
	match str(trigger.get("type", "")):
		"reach":
			var place := str(trigger.get("place", ""))
			if Places.exists(place):
				result.append(_target(place, "", "", ""))
		"interact", "collect":
			_add_thing(result, "interactable", str(trigger.get("target", "")), spawns)
		"talk":
			_add_thing(result, "npc", str(trigger.get("npc", "")), spawns)
		"photo":
			# Only a subject with a known place: following the node could give
			# away something Cal is meant to spot.
			_add_thing(result, "", str(trigger.get("subject", "")), spawns)
	return result


## Map points for a step from places alone (no live nodes).
static func step_points(step: Dictionary, spawns: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for target in step_targets(step, spawns):
		var place := str(target["place"])
		if place != "":
			points.append(place_point(place))
	return points


## A place's point on the map; places in the mine are marked at its entrance.
static func place_point(place: String) -> Vector2:
	if Places.in_mine(place):
		place = MINE_ENTRANCE
	return Content.place_xz(place)


## A world position's point on the map; off the map (the mine's tunnels sit
## far outside it) it is the mine entrance.
static func surface_point(world: Vector3) -> Vector2:
	if not FieldMap.covers(world):
		return place_point(MINE_ENTRANCE)
	return Vector2(world.x, world.z)


## Where a spawn or a fixed object is expected: the spawn's place, else a
## place with the same id (fixed objects like cabin_radio have one).
static func _add_thing(result: Array[Dictionary], group: String, id: String, spawns: Array) -> void:
	if id == "":
		return
	var place := ""
	for spawn: Dictionary in spawns:
		if str(spawn.get("id", "")) == id:
			place = str(spawn.get("place", ""))
			break
	if place == "" and Places.exists(id):
		place = id
	if not Places.exists(place):
		place = ""
	if place == "" and group == "":
		return
	result.append(_target(place, group, id, ""))


static func _target(place: String, group: String, id: String, collar: String) -> Dictionary:
	return {"place": place, "group": group, "id": id, "collar": collar, "primary": false}
