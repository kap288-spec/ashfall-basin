extends PanelContainer
## Tutorial hints near the top of the screen: a slip of paper that fades in,
## stays about six seconds and fades out. Hints arriving meanwhile wait.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const SHOW_SECONDS := 6.0
const MAX_QUEUE := 4

var _label: Label
var _queue: Array[String] = []
var _showing: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UIStyle.paper(8, 0)
	style.bg_color = Color(UIStyle.PARCHMENT, 0.94)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 9
	style.content_margin_bottom = 10
	style.border_width_left = 4
	style.border_color = UIStyle.FOREST
	add_theme_stylebox_override(&"panel", style)
	_label = UIStyle.label("", UIStyle.ink(15, UIStyle.INK, "sans", 500), true)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(0, 0)
	add_child(_label)
	modulate.a = 0.0
	visible = false


## Shows a hint now, or after the ones already queued.
func show_hint(text: String) -> void:
	if text == "" or text in _queue or (_showing and _label.text == text):
		return
	if _showing:
		if _queue.size() < MAX_QUEUE:
			_queue.append(text)
		return
	_play(text)


func current_text() -> String:
	return _label.text if _showing else ""


func _play(text: String) -> void:
	_showing = true
	_label.text = text
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var natural := _label.get_minimum_size().x
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = minf(natural, 560.0)
	reset_size()
	var tween := UIStyle.fade(self, 1.0, 0.35)
	tween.tween_interval(SHOW_SECONDS)
	tween.tween_property(self, "modulate:a", 0.0, 0.8)
	tween.tween_callback(_next)


func _next() -> void:
	_showing = false
	visible = false
	if not _queue.is_empty():
		_play(_queue.pop_front())
