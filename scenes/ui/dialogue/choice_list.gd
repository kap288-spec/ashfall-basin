extends VBoxContainer
## Dialogue choices as a numbered list. Pick with the 1-4 keys (item_1..item_4)
## or a click. Timed choices show a draining bar; when it runs out `chosen`
## fires with -1. Silent choices are in italics. In co-op, when someone
## else makes the choice, the list is only watched: dimmed, with who is
## choosing, and no key, click or timeout picks from it.

signal chosen(index: int)

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const KEY_ACTIONS: Array[StringName] = [&"item_1", &"item_2", &"item_3", &"item_4", &"item_5", &"item_6"]

var _rows: VBoxContainer
var _bar: Control
var _timeout: float = 0.0
var _left: float = 0.0
var _count: int = 0
var _open: bool = false
## Someone else's choice is up (co-op): this list only shows it.
var watching: bool = false
var _who: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 8)
	custom_minimum_size = Vector2(600, 0)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 6)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rows)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 5)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_who = UIStyle.label("", UIStyle.over_game(15, Color(UIStyle.CREAM, 0.8), 500))
	_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_who.visible = false
	add_child(_who)
	visible = false


func is_open() -> bool:
	return _open


## Shows choices [{"text", "silent"}]; `timeout` > 0 makes them timed.
## `chooser_name` set: someone else is choosing (co-op), so only watch.
func show_choices(choices: Array, timeout: float, chooser_name: String = "") -> void:
	watching = chooser_name != ""
	_who.text = "%s is choosing…" % chooser_name if watching else ""
	_who.visible = watching
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_count = choices.size()
	for i in choices.size():
		var choice: Dictionary = choices[i]
		_rows.add_child(_make_row(i, str(choice.get("text", "")), bool(choice.get("silent", false))))
	_timeout = maxf(timeout, 0.0)
	_left = _timeout
	_bar.visible = _timeout > 0.0
	_open = true
	modulate.a = 0.0
	UIStyle.fade(self, 0.6 if watching else 1.0, 0.2)


func hide_choices() -> void:
	_open = false
	visible = false


## Picks a choice as if the player did (used by tests and the 1-4 keys).
func pick(index: int) -> void:
	if not _open or watching:
		return
	hide_choices()
	chosen.emit(index)


## Seconds left on a timed choice (0 when untimed).
func time_left() -> float:
	return _left


func _process(delta: float) -> void:
	if not _open or _timeout <= 0.0:
		return
	_left = maxf(_left - delta, 0.0)
	_bar.queue_redraw()
	if _left <= 0.0 and not watching:
		pick(-1)


func _input(event: InputEvent) -> void:
	if not _open or watching:
		return
	for i in mini(_count, KEY_ACTIONS.size()):
		if event.is_action_pressed(KEY_ACTIONS[i]):
			get_viewport().set_input_as_handled()
			pick(i)
			return


func _make_row(index: int, text: String, silent: bool) -> PanelContainer:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE if watching else Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_ARROW if watching else Control.CURSOR_POINTING_HAND
	var normal := _row_style(false)
	var hover := _row_style(true)
	row.add_theme_stylebox_override(&"panel", normal)
	row.mouse_entered.connect(func() -> void: row.add_theme_stylebox_override(&"panel", hover))
	row.mouse_exited.connect(func() -> void: row.add_theme_stylebox_override(&"panel", normal))
	row.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			row.accept_event()
			pick(index))
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var cap := PanelContainer.new()
	var cap_style := UIStyle.box(Color(UIStyle.CREAM, 0.92), 5, Color.TRANSPARENT, 0, 0)
	cap_style.content_margin_left = 7
	cap_style.content_margin_right = 7
	cap_style.content_margin_top = 0
	cap_style.content_margin_bottom = 1
	cap.add_theme_stylebox_override(&"panel", cap_style)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(UIStyle.label(str(index + 1), UIStyle.ink(13, UIStyle.INK, "sans", 700)))
	line.add_child(cap)
	var settings := UIStyle.over_game(18, UIStyle.CREAM, 500)
	if silent:
		settings.font = UIStyle.sans(400, true)
		settings.font_color = Color(UIStyle.CREAM, 0.78)
	var label := UIStyle.label(text, settings, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	return row


func _row_style(hover: bool) -> StyleBoxFlat:
	var sb := UIStyle.box(Color(0.04, 0.035, 0.025, 0.58 if hover else 0.4), 9)
	sb.content_margin_left = 12
	sb.content_margin_right = 16
	sb.content_margin_top = 7
	sb.content_margin_bottom = 8
	sb.border_width_left = 3
	sb.border_color = UIStyle.OCHRE if hover else Color(UIStyle.CREAM, 0.0)
	return sb


func _draw_bar() -> void:
	var w := _bar.size.x
	var h := _bar.size.y
	var frac := _left / _timeout if _timeout > 0.0 else 0.0
	_bar.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.35))
	var col := UIStyle.CREAM.lerp(Color("e0703f"), clampf(1.0 - frac * 2.5, 0.0, 1.0))
	var fill := Rect2((w - w * frac) * 0.5, 0, w * frac, h)
	_bar.draw_rect(fill, col)
