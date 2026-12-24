class_name PhotoCamera
extends Node
## Cal's camera: right mouse raises it (zoomed viewfinder), left mouse takes
## a picture. A photo records which subjects (group "photo_subject", and
## animals) are in frame, in range and not hidden behind something, saves the
## image to user://photos and tells the Notebook and TaskManager. A subject
## is looked for 0.6 m above its origin, or at its meta "photo_point" (a
## point in its own space), such as a bag lying on a bait pile.

signal photo_taken(photo: Dictionary)

const ZOOM_FOV := 38.0
const SUBJECT_RANGE := 160.0

var camera: Camera3D
var ui: GameUI
var raised: bool = false
var _normal_fov: float = 75.0
var _count: int = 0


func set_raised(on: bool) -> void:
	if camera == null or on == raised:
		return
	raised = on
	if on:
		_normal_fov = camera.fov
	var tween := create_tween()
	tween.tween_property(camera, "fov", ZOOM_FOV if on else _normal_fov, 0.18)
	ui.show_viewfinder(on)


func take_photo() -> void:
	if camera == null:
		return
	var subjects := subjects_in_view()
	AudioDirector.play_sfx("sfx/camera_shutter_01", -2.0)
	var file := await _capture()
	ui.flash()
	var names: Array[String] = []
	for node: Node3D in subjects:
		for subject: String in _subject_names(node):
			if not names.has(subject):
				names.append(subject)
		var clue := str(node.get_meta(&"clue", ""))
		if clue != "":
			GameState.apply([{"clue": clue}])
	var photo := Notebook.add_photo(file, names, TimeOfDay.hour, _caption(names))
	ui.show_toast("Photo saved." if names.is_empty() else "Photo saved: " + ", ".join(names.map(func(n: String) -> String: return n.replace("_", " "))))
	TaskManager.notify("photo", {"subjects": names})
	photo_taken.emit(photo)


## Subjects visible in the frame right now.
func subjects_in_view() -> Array[Node3D]:
	var found: Array[Node3D] = []
	var candidates: Array[Node] = get_tree().get_nodes_in_group(&"photo_subject")
	candidates.append_array(get_tree().get_nodes_in_group(&"animal"))
	var eye := camera.global_position
	var space := camera.get_world_3d().direct_space_state
	for node in candidates:
		var target := node as Node3D
		if target == null or not target.is_visible_in_tree():
			continue
		var point := check_point(target)
		if point.distance_to(eye) > SUBJECT_RANGE or not camera.is_position_in_frustum(point):
			continue
		var query := PhysicsRayQueryParameters3D.create(eye, point)
		var player := get_tree().get_first_node_in_group(&"player") as CollisionObject3D
		if player:
			query.exclude = [player.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var collider: Object = hit["collider"]
			if hit_pos.distance_to(point) > 2.5 and not (collider is Node and target.is_ancestor_of(collider)) and collider != target:
				continue
		found.append(target)
	return found


## Where a photo looks for `target`: its meta "photo_point" (in its own
## space), or 0.6 m above its origin.
static func check_point(target: Node3D) -> Vector3:
	if target.has_meta(&"photo_point"):
		return target.global_transform * (target.get_meta(&"photo_point") as Vector3)
	return target.global_position + Vector3(0.0, 0.6, 0.0)


func _subject_names(node: Node3D) -> PackedStringArray:
	if node.has_method("photo_subjects"):
		return node.call("photo_subjects")
	return node.get_meta(&"subjects", PackedStringArray())


func _caption(names: Array[String]) -> String:
	var clock := TimeOfDay.format_clock(TimeOfDay.hour)
	return "Day %d, %s" % [GameState.day, clock] + ("" if names.is_empty() else ": " + ", ".join(names))


func _capture() -> String:
	ui.visible = false
	await RenderingServer.frame_post_draw
	var image := camera.get_viewport().get_texture().get_image()
	ui.visible = true
	image.resize(960, int(960.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_BILINEAR)
	DirAccess.make_dir_recursive_absolute("user://photos")
	_count += 1
	# In co-op each player's photos are named apart (their slot), as every
	# game keeps every photo at the same path.
	var who := ("s%d_" % Coop.my_slot()) if Coop.is_active() else ""
	var file := "user://photos/day%02d_%s%d_%03d.jpg" % [GameState.day, who, int(Time.get_unix_time_from_system()) % 100000, _count]
	image.save_jpg(file, 0.88)
	Coop.share_photo(file)
	return file
