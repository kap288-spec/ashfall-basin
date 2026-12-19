extends Control
## The ending: the ending's title, then each epilogue card in turn over
## black (each holds for a reading time; a click or Space moves on), then
## "The End" and a button back to the main menu. Runs while paused.

## The player pressed the button to go back to the main menu.
signal done

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const MIN_SHOW := 0.8

var _bg: ColorRect
var _card: Label
var _end_box: VBoxContainer
var _hint: Label
var _menu_button: Button
var _cards: Array[String] = []
var _index: int = -1
var _left: float = 0.0
var _age: float = 0.0
var _active: bool = false
var _fading: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = ColorRect.new()
	_bg.color = Color("0b0a08")
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = UIStyle.label("", UIStyle.ink(24, UIStyle.CREAM, "serif"), true)
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.custom_minimum_size = Vector2(780, 0)
	center.add_child(_card)
	_hint = UIStyle.label("Click or Space to continue", UIStyle.over_game(12, Color(UIStyle.CREAM, 0.35), 500))
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_top = -44
	_hint.offset_bottom = -24
	add_child(_hint)
	_end_box = VBoxContainer.new()
	_end_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_box.add_theme_constant_override(&"separation", 34)
	center.add_child(_end_box)
	var the_end := UIStyle.label("The End", UIStyle.ink(46, UIStyle.CREAM, "serif", 400, true))
	the_end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_box.add_child(the_end)
	_menu_button = Button.new()
	_menu_button.text = "Main menu"
	_menu_button.theme_type_variation = &"DarkButton"
	_menu_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_button.custom_minimum_size = Vector2(220, 0)
	_menu_button.pressed.connect(func() -> void: done.emit())
	_end_box.add_child(_menu_button)
	visible = false


func is_active() -> bool:
	return _active


## Whether "The End" and the menu button are showing.
func at_end() -> bool:
	return _active and _end_box.visible


## Plays the ending: `title` first, then every card.
func play(title: String, cards: Array) -> void:
	_cards.clear()
	if title != "":
		_cards.append(title)
	for c: Variant in cards:
		if str(c) != "":
			_cards.append(str(c))
	_active = true
	visible = true
	_end_box.visible = false
	_hint.visible = true
	_card.visible = true
	_card.text = ""
	_bg.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_bg, "modulate:a", 1.0, 1.2)
	tween.tween_callback(func() -> void:
		_index = -1
		_next())


## Moves to the next card now.
func advance() -> void:
	if _active and not _fading and _card.visible and _index >= 0 and _age >= MIN_SHOW:
		_next()


func _next() -> void:
	_index += 1
	_fading = true
	var tween := create_tween()
	if _card.modulate.a > 0.0 and _card.text != "":
		tween.tween_property(_card, "modulate:a", 0.0, 0.6)
	tween.tween_callback(func() -> void:
		if _index >= _cards.size():
			_show_end()
			return
		_card.text = _cards[_index]
		var settings := _card.label_settings
		settings.font_size = 40 if _index == 0 and _cards.size() > 1 else 24
		_left = maxf(4.0, 2.0 + 0.06 * _cards[_index].length())
		_age = 0.0)
	tween.tween_property(_card, "modulate:a", 1.0, 0.9)
	tween.tween_callback(func() -> void: _fading = false)


func _show_end() -> void:
	_card.visible = false
	_hint.visible = false
	_end_box.visible = true
	_end_box.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_end_box, "modulate:a", 1.0, 1.4)
	_menu_button.grab_focus.call_deferred()


func _process(delta: float) -> void:
	if not _active or _fading or not _card.visible or _index < 0:
		return
	_age += delta
	_left -= delta
	if _left <= 0.0:
		_next()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed(&"advance_dialogue") or event.is_action_pressed(&"interact"):
		if not _end_box.visible:
			advance()
			get_viewport().set_input_as_handled()
