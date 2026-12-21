extends Node
## The markers for the day's current objectives, kept up to date for the
## minimap and the field map. Rebuilt from ObjectiveMarkers whenever the
## tasks change; follows the people and things a step names as they move;
## ticks off telemetry spots once a bearing on the step's collar was taken
## there. Views redraw when `version` changes.

signal changed

const ObjectiveMarkers := preload("res://scenes/ui/map/objective_markers.gd")
## Seconds between looks for a followed node that isn't in the world yet.
const RETRY_SECONDS := 1.0
const MAX_RETRIES := 8


class Marker:
	extends RefCounted
	## World x/z on the field map.
	var point: Vector2 = Vector2.ZERO
	## False until a place or a node says where it is.
	var known: bool = false
	## Part of the HUD's objective (the first current step).
	var primary: bool = false
	## A telemetry spot where a bearing was already taken today.
	var done: bool = false
	var target: Dictionary = {}
	## The node followed, or null.
	var node: Node3D = null


var markers: Array[Marker] = []
## Bumped when markers are rebuilt, move or change state.
var version: int = 0

var _missing: bool = false
var _retry_in: float = 0.0
var _retries: int = 0


func _ready() -> void:
	TaskManager.tasks_changed.connect(rebuild)
	TaskManager.day_started.connect(func(_day: int) -> void: rebuild())
	TaskManager.day_end_requested.connect(rebuild)
	Notebook.bearing_added.connect(func(_bearing: Dictionary) -> void: _update_done())
	rebuild()


## Reads the current steps again.
func rebuild() -> void:
	markers.clear()
	var targets := ObjectiveMarkers.current_targets(TaskManager.current_steps(), TaskManager.day_data, TaskManager.day_over)
	for target in targets:
		var marker := Marker.new()
		marker.target = target
		marker.primary = bool(target.get("primary", false))
		var place := str(target.get("place", ""))
		if place != "":
			marker.point = ObjectiveMarkers.place_point(place)
			marker.known = true
		markers.append(marker)
	_retries = 0
	_find_nodes()
	_update_done(false)
	version += 1
	changed.emit()


func count_known() -> int:
	var n := 0
	for marker in markers:
		if marker.known:
			n += 1
	return n


func _process(delta: float) -> void:
	var moved := false
	for marker in markers:
		if marker.node == null:
			continue
		if not is_instance_valid(marker.node) or marker.node.is_queued_for_deletion():
			marker.node = null
			_missing = true
			continue
		var point := ObjectiveMarkers.surface_point(marker.node.global_position)
		if point.distance_squared_to(marker.point) > 0.04:
			marker.point = point
			moved = true
	if moved:
		version += 1
	if _missing and _retries < MAX_RETRIES:
		_retry_in -= delta
		if _retry_in <= 0.0:
			_retries += 1
			_find_nodes()
			version += 1


## Looks for the live nodes markers follow (spawns can appear after the
## tasks change, and the old day's are still being freed).
func _find_nodes() -> void:
	_missing = false
	_retry_in = RETRY_SECONDS
	if not is_inside_tree():
		return
	for marker in markers:
		var group := str(marker.target.get("group", ""))
		if group == "" or marker.node != null:
			continue
		marker.node = _find(group, str(marker.target.get("id", "")))
		if marker.node == null:
			_missing = true
		else:
			marker.point = ObjectiveMarkers.surface_point(marker.node.global_position)
			marker.known = true


func _find(group: String, id: String) -> Node3D:
	var key := &"npc_id" if group == "npc" else &""
	for node in get_tree().get_nodes_in_group(group):
		if node.is_queued_for_deletion() or not node is Node3D:
			continue
		var node_id: Variant = node.get_meta(key, "") if key != &"" else node.get(&"target_id")
		if str(node_id) == id:
			return node as Node3D
	return null


## Telemetry spots count as done once one of today's bearings on the step's
## collar was taken within the bearing spacing of them.
func _update_done(notify: bool = true) -> void:
	var any := false
	for marker in markers:
		var collar := str(marker.target.get("collar", ""))
		var done := false
		if collar != "":
			for bearing in Notebook.bearings_for(collar, true):
				var at := Vector2(float(bearing["x"]), float(bearing["z"]))
				if at.distance_to(marker.point) <= TaskManager.BEARING_SPACING:
					done = true
					break
		if done != marker.done:
			marker.done = done
			any = true
	if any and notify:
		version += 1
		changed.emit()
