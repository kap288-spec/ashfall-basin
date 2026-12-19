extends HBoxContainer
## The interaction prompt under the screen center. "E  Read the logbook"
## (a short key, two spaces, the action) shows the key as a keycap.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")

var _keycap: PanelContainer
var _key: Label
var _text: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override(&"separation", 10)
	_keycap = PanelContainer.new()
	var cap := UIStyle.box(UIStyle.CREAM, 5, Color(0, 0, 0, 0.25), 1, 0)
	cap.content_margin_left = 8
	cap.content_margin_right = 8
	cap.content_margin_top = 1
	cap.content_margin_bottom = 2
	cap.shadow_color = Color(0, 0, 0, 0.45)
	cap.shadow_size = 4
	cap.shadow_offset = Vector2(0, 2)
	_keycap.add_theme_stylebox_override(&"panel", cap)
	_keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keycap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_key = UIStyle.label("", UIStyle.ink(15, UIStyle.INK, "sans", 700))
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key.custom_minimum_size = Vector2(12, 0)
	_keycap.add_child(_key)
	add_child(_keycap)
	_text = UIStyle.label("", UIStyle.over_game(17, UIStyle.CREAM, 500))
	add_child(_text)
	modulate.a = 0.0
	visible = false


## Shows `text`, or hides the prompt when it is "".
func set_prompt(text: String) -> void:
	if text == "":
		if visible:
			UIStyle.fade(self, 0.0, 0.12, true)
		return
	var key := ""
	var action := text
	var split := text.find("  ")
	if split > 0 and split <= 6:
		key = text.substr(0, split).strip_edges()
		action = text.substr(split).strip_edges()
	_keycap.visible = key != ""
	_key.text = key
	_text.text = action
	if not visible or modulate.a < 1.0:
		UIStyle.fade(self, 1.0, 0.12)


## The action text shown, without the key ("" when hidden).
func shown_text() -> String:
	return _text.text if visible else ""
