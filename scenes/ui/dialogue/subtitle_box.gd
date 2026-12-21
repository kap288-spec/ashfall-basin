extends PanelContainer
## One subtitle: the speaker's name in their color (with a small radio icon
## for radio lines) above the line in white with a soft shadow.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const MAX_WIDTH := 760.0
## The backing's opacity: light over the game, darker over a bright page.
const BACKING_ALPHA := 0.34
const STRONG_BACKING_ALPHA := 0.82

var _name_row: HBoxContainer
var _radio_icon: Control
var _name: Label
var _text: Label
var _radio: bool = false
var _icon_color: Color = UIStyle.CREAM
var _style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = UIStyle.box(Color(0.03, 0.03, 0.02, BACKING_ALPHA), 14)
	_style.content_margin_left = 22
	_style.content_margin_right = 22
	_style.content_margin_top = 10
	_style.content_margin_bottom = 13
	add_theme_stylebox_override(&"panel", _style)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 3)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)
	_name_row = HBoxContainer.new()
	_name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_name_row.add_theme_constant_override(&"separation", 7)
	_name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(_name_row)
	_radio_icon = Control.new()
	_radio_icon.custom_minimum_size = Vector2(16, 18)
	_radio_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_icon.draw.connect(_draw_radio_icon)
	_name_row.add_child(_radio_icon)
	_name = UIStyle.label("", UIStyle.over_game(15, UIStyle.CREAM, 700))
	_name_row.add_child(_name)
	_text = UIStyle.label("", UIStyle.over_game(21, Color("fbf8f1"), 500), true)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_text)
	modulate.a = 0.0
	visible = false


## Shows a line. `speaker_name` may be "" for narration.
func show_line(speaker_name: String, color: Color, text: String, radio: bool) -> void:
	_radio = radio
	_icon_color = color
	_name.text = speaker_name
	_name.label_settings.font_color = color
	_name_row.visible = speaker_name != ""
	_radio_icon.visible = radio
	_radio_icon.queue_redraw()
	_text.text = text
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	var natural := _text.get_minimum_size().x
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = minf(natural, MAX_WIDTH)
	reset_size()
	if not visible or modulate.a < 1.0:
		UIStyle.fade(self, 1.0, 0.18)


## A darker backing while lines show over a bright page (the logbook).
func set_strong_backing(strong: bool) -> void:
	_style.bg_color.a = STRONG_BACKING_ALPHA if strong else BACKING_ALPHA


func hide_line() -> void:
	if visible:
		UIStyle.fade(self, 0.0, 0.35, true)


func current_text() -> String:
	return _text.text if visible else ""


func current_speaker() -> String:
	return _name.text if visible else ""


func _draw_radio_icon() -> void:
	var c := _icon_color
	var s := _radio_icon
	s.draw_rect(Rect2(4, 6, 8, 11), c, false, 1.6, true)
	s.draw_line(Vector2(10, 6), Vector2(10, 1), c, 1.6, true)
	s.draw_line(Vector2(6, 10), Vector2(10, 10), c, 1.0, true)
	s.draw_line(Vector2(6, 12.5), Vector2(10, 12.5), c, 1.0, true)
	s.draw_arc(Vector2(10, 3), 4.5, -1.2, 0.2, 8, Color(c, 0.7), 1.1, true)
