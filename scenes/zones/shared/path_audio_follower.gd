class_name PathAudioFollower
extends AudioStreamPlayer3D
## Keeps this sound at the point on the parent Path3D closest to the listener,
## so a long source like a creek sounds right from anywhere along it.

var _path: Path3D


func _ready() -> void:
	_path = get_parent() as Path3D
	if _path == null or _path.curve == null:
		push_warning("%s needs a Path3D parent with a curve" % name)
		set_process(false)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var local := _path.to_local(camera.global_position)
	global_position = _path.to_global(_path.curve.get_closest_point(local))
