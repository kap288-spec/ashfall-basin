extends VBoxContainer
## The next objective and the clock ("Day 3 · 2:40 PM"), top left. Follows
## TaskManager and TimeOfDay by itself; glows softly when the objective changes.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const HIGHLIGHT := Color("ffd98f")

var _row: HBoxContainer
var _objective: Label
var _clock: Label
var _glow: Panel
var _suppressed: bool = false
var _last_minutes: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 3)
	custom_minimum_size = Vector2(460, 0)

	_row = HBoxContainer.new()
	_row.add_theme_constant_override(&"separation", 9)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)

	_glow = Panel.new()
	var glow_style := UIStyle.box(Color(0.1, 0.08, 0.04, 0.35), 8)
	glow_style.shadow_color = Color(1.0, 0.8, 0.45, 0.25)
	glow_style.shadow_size = 14
	_glow.add_theme_stylebox_override(&"panel", glow_style)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.show_behind_parent = true
	_glow.modulate.a = 0.0

	var marker := Control.new()
	marker.custom_minimum_size = Vector2(12, 22)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.draw.connect(func() -> void:
		var c := Vector2(6, 11)
		marker.draw_circle(c + Vector2(0, 1), 5.5, Color(0, 0, 0, 0.35))
		marker.draw_circle(c, 5.0, UIStyle.CREAM, false, 1.6, true)
		marker.draw_circle(c, 2.0, UIStyle.OCHRE, true, -1.0, true))
	_row.add_child(marker)

	_objective = UIStyle.label("", UIStyle.over_game(17, UIStyle.CREAM, 600), true)
	_objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.add_child(_objective)
	_objective.add_child(_glow)
	_objective.resized.connect(_fit_glow)

	_clock = UIStyle.label("", UIStyle.over_game(13, UIStyle.CREAM_DIM, 500))
	var clock_row := MarginContainer.new()
	clock_row.add_theme_constant_override(&"margin_left", 21)
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_row.add_child(_clock)
	add_child(clock_row)

	TaskManager.tasks_changed.connect(refresh)
	TaskManager.step_done.connect(func(_task: String, _step: int) -> void: refresh())
	TaskManager.task_done.connect(func(_task: String) -> void: refresh())
	# The day is ending (the evening call, then night): nothing left to do.
	TaskManager.day_end_requested.connect(refresh)
	TaskManager.day_started.connect(func(_day: int) -> void:
		refresh()
		_last_minutes = -1
		_on_time_changed(TimeOfDay.hour))
	TimeOfDay.time_changed.connect(_on_time_changed)
	refresh(false)
	_on_time_changed(TimeOfDay.hour)


## Reads the objective again; `highlight` glows it if it changed.
func refresh(highlight: bool = true) -> void:
	var text := TaskManager.next_objective()
	_row.visible = text != ""
	if text == _objective.text:
		return
	_objective.text = text
	if highlight and text != "":
		_highlight()


## Hides the display (while a title card is up) or fades it back in.
func set_suppressed(on: bool) -> void:
	if on == _suppressed:
		return
	_suppressed = on
	UIStyle.fade(self, 0.0 if on else 1.0, 0.2 if on else 0.8)


## The clock line, refreshed in ten-minute steps.
func clock_text() -> String:
	return _clock.text


func _on_time_changed(hour: float) -> void:
	var minutes := floori(hour * 6.0)
	if minutes == _last_minutes:
		return
	_last_minutes = minutes
	_clock.text = "Day %d  ·  %s" % [GameState.day, TimeOfDay.format_clock(minutes / 6.0)]


func _highlight() -> void:
	var settings := _objective.label_settings
	var tween := create_tween().set_parallel(true)
	settings.font_color = HIGHLIGHT
	tween.tween_property(settings, "font_color", UIStyle.CREAM, 2.4).set_trans(Tween.TRANS_SINE)
	_glow.modulate.a = 1.0
	tween.tween_property(_glow, "modulate:a", 0.0, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _fit_glow() -> void:
	_glow.position = Vector2(-30, -5)
	_glow.size = _objective.size + Vector2(42, 10)
