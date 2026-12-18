extends Node
## Frame-rate check for milestone 2: walks the camera along the test woods
## trail at four times of day with vsync off, then reports average FPS and the
## slowest 1% of frames. Saves a screenshot from each stretch.
##
## Run in a window (not headless) from the repo root:
##   godot --path . --disable-vsync res://tests/perf/walk_benchmark.tscn
## Wall-clock FPS can be capped by the display, so GPU and CPU time per frame
## are measured too: under 16.7 ms means 60 fps holds with room to spare.
## Results print to the console and go to user://benchmark/results.json.

const ZONE := preload("res://scenes/zones/test_woods/test_woods.tscn")
const HOURS: Array[float] = [6.0, 12.5, 19.75, 23.0]
const SEGMENT_SECONDS := 15.0
const WARMUP_SECONDS := 2.0
const WALK_SPEED := 5.0
const OUT_DIR := "user://benchmark/"

var _zone: Node
var _neck: Node3D
var _trail: Curve3D
var _segment: int = -1
var _segment_time: float = 0.0
var _distance: float = 0.0
var _frames: Array[PackedFloat32Array] = []
var _gpu_ms: Array[PackedFloat32Array] = []
var _slow_frames: PackedStringArray = []
var _shot_taken: bool = false
## Frames to leave out after a screenshot, which stalls the GPU.
var _skip_frames: int = 0


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_zone = ZONE.instantiate()
	add_child(_zone)
	var player: Player = _zone.get_node("Player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_neck = player.get_node("Neck")
	_neck.process_mode = Node.PROCESS_MODE_INHERIT
	_trail = (_zone.get_node("Generated/Trail") as Path3D).curve
	_zone.get_node("DebugOverlay").visible = false
	TimeOfDay.running = false
	_start_segment(0)


func _start_segment(index: int) -> void:
	_segment = index
	_segment_time = 0.0
	_shot_taken = false
	_distance = _trail.get_baked_length() * float(index) / HOURS.size()
	_frames.append(PackedFloat32Array())
	_gpu_ms.append(PackedFloat32Array())
	TimeOfDay.set_hour(HOURS[index])


func _process(delta: float) -> void:
	if _segment < 0 or _segment >= HOURS.size():
		return
	_segment_time += delta
	_distance = fmod(_distance + WALK_SPEED * delta, _trail.get_baked_length())
	var here := _trail.sample_baked(_distance)
	var ahead := _trail.sample_baked(fmod(_distance + 4.0, _trail.get_baked_length()))
	_neck.global_position = here + Vector3.UP * 1.62
	var flat := Vector3(ahead.x - here.x, 0.0, ahead.z - here.z)
	if flat.length() > 0.01:
		_neck.rotation.y = atan2(-flat.x, -flat.z)
	if _skip_frames > 0:
		_skip_frames -= 1
	elif _segment_time > WARMUP_SECONDS:
		_frames[_segment].append(delta)
		var rid := get_viewport().get_viewport_rid()
		_gpu_ms[_segment].append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		if delta > 0.02:
			_slow_frames.append("%s +%.1fs: %.1f ms" % [TimeOfDay.format_clock(HOURS[_segment]), _segment_time, delta * 1000.0])
	if not _shot_taken and _segment_time > 7.0:
		_shot_taken = true
		var path := OUT_DIR + "segment_%d_%s.png" % [_segment, TimeOfDay.format_clock(HOURS[_segment]).replace(":", "").replace(" ", "")]
		get_viewport().get_texture().get_image().save_png(path)
		_skip_frames = 2
	if _segment_time >= SEGMENT_SECONDS:
		if _segment + 1 < HOURS.size():
			_start_segment(_segment + 1)
		else:
			_segment = HOURS.size()
			_report()
			get_tree().quit()


func _report() -> void:
	var size := get_viewport().get_visible_rect().size
	var report := {
		"viewport": [size.x, size.y],
		"window": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"gpu": RenderingServer.get_video_adapter_name(),
		"render_scale": get_tree().root.scaling_3d_scale,
		"segments": [],
	}
	var all := PackedFloat32Array()
	for i in _frames.size():
		all.append_array(_frames[i])
		var stats := _stats(_frames[i])
		stats["hour"] = HOURS[i]
		stats["gpu_ms"] = _percentiles(_gpu_ms[i])
		report["segments"].append(stats)
		print("%-9s avg %5.1f fps   1%% low %5.1f fps   worst %5.1f ms | GPU avg %4.1f p99 %4.1f ms" % [
			TimeOfDay.format_clock(HOURS[i]), stats["avg_fps"], stats["low_1pct_fps"], stats["worst_ms"],
			stats["gpu_ms"]["avg"], stats["gpu_ms"]["p99"]])
	print("slow frames (over 20 ms): %d" % _slow_frames.size())
	for line in _slow_frames:
		print("  ", line)
	report["slow_frames"] = _slow_frames
	var overall := _stats(all)
	report["overall"] = overall
	print("OVERALL   avg %5.1f fps   1%% low %5.1f fps   worst frame %5.1f ms   (%dx%d at %d%% render scale on %s)" % [
		overall["avg_fps"], overall["low_1pct_fps"], overall["worst_ms"], report["window"][0], report["window"][1],
		roundi(report["render_scale"] * 100.0), report["gpu"]])
	var f := FileAccess.open(OUT_DIR + "results.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))


func _percentiles(values: PackedFloat32Array) -> Dictionary:
	if values.is_empty():
		return {"avg": 0.0, "p99": 0.0}
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for v in values:
		total += v
	return {"avg": total / values.size(), "p99": sorted[int(sorted.size() * 0.99)]}


func _stats(frames: PackedFloat32Array) -> Dictionary:
	if frames.is_empty():
		return {"avg_fps": 0.0, "low_1pct_fps": 0.0, "worst_ms": 0.0, "frames": 0}
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	for d in frames:
		total += d
	var p99 := sorted[int(sorted.size() * 0.99)]
	return {
		"avg_fps": frames.size() / total,
		"low_1pct_fps": 1.0 / p99,
		"worst_ms": sorted[sorted.size() - 1] * 1000.0,
		"frames": frames.size(),
	}
