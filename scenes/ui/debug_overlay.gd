class_name DebugOverlay
extends CanvasLayer
## Frames per second, time of day, the surface underfoot and other readouts.
## F3 shows or hides it. In debug builds, [ and ] move the clock an hour.

@onready var label: Label = %Readout

var _player: Player
var _surface: String = "-"
var _refresh: float = 0.0


func _ready() -> void:
	visible = OS.is_debug_build()
	_connect_player.call_deferred()


func _connect_player() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null:
		return
	_surface = Surface.name_of(_player.surface_probe.surface)
	_player.surface_probe.surface_changed.connect(_on_surface_changed)


func _on_surface_changed(surface: Surface.Type) -> void:
	_surface = Surface.name_of(surface)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		visible = not visible
	elif OS.is_debug_build() and event.is_action_pressed(&"debug_time_forward"):
		TimeOfDay.advance(1.0)
	elif OS.is_debug_build() and event.is_action_pressed(&"debug_time_back"):
		TimeOfDay.advance(-1.0)


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.25
	var fps := Engine.get_frames_per_second()
	var lines: PackedStringArray = [
		"FPS %d  (%.1f ms)" % [fps, 1000.0 / maxf(fps, 1.0)],
		"Time %s  (sun %.1f°)" % [TimeOfDay.format_clock(TimeOfDay.hour), TimeOfDay.sun_elevation_deg()],
		"Surface %s" % _surface,
	]
	if _player != null:
		var stamina := _player.stamina
		lines.append("Stamina %d / %d%s" % [stamina.value, stamina.max_value, "  (exhausted)" if stamina.is_exhausted else ""])
		lines.append("Speed %.1f m/s%s" % [_player.ground_speed, "  sprinting" if _player.is_sprinting else ""])
		var p := _player.global_position
		lines.append("Position %d, %d, %d" % [p.x, p.y, p.z])
	lines.append("F3 hide   [ ] change hour")
	label.text = "\n".join(lines)
