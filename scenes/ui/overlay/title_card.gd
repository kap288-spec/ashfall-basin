extends Control
## Full-black title cards ("Day 3 · June 22" / "Smoke on the ridge") that
## fade in, hold and fade out. Cards asked for while one is up wait their
## turn. Runs while the game is paused. Skippable cards (the opening's story
## so far) all go at once on any key or click.

## One card has faded out.
signal card_finished
## The first card started (true) or the last one ended (false).
signal active_changed(active: bool)

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const FADE_IN := 0.7
const FADE_OUT := 0.8

var _bg: ColorRect
var _title: Label
var _rule: ColorRect
var _subtitle: Label
var _text_box: VBoxContainer
var _queue: Array[Dictionary] = []
var _active: bool = false
var _skippable: bool = false
var _tween: Tween
var _hint: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = ColorRect.new()
	_bg.color = Color("0b0a08")
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_text_box = VBoxContainer.new()
	_text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_text_box.add_theme_constant_override(&"separation", 14)
	_text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_text_box)
	var title_settings := UIStyle.ink(40, UIStyle.CREAM, "serif", 400)
	title_settings.shadow_color = Color(0, 0, 0, 0.6)
	title_settings.shadow_size = 8
	_title = UIStyle.label("", title_settings, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.custom_minimum_size = Vector2(900, 0)
	_text_box.add_child(_title)
	_rule = ColorRect.new()
	_rule.color = Color(UIStyle.OCHRE, 0.75)
	_rule.custom_minimum_size = Vector2(70, 2)
	_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_box.add_child(_rule)
	_subtitle = UIStyle.label("", UIStyle.ink(21, Color(UIStyle.CREAM, 0.78), "serif", 400, true), true)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.custom_minimum_size = Vector2(760, 0)
	_text_box.add_child(_subtitle)
	_hint = UIStyle.label("Any key to skip", UIStyle.ink(14, Color(UIStyle.CREAM, 0.45), "sans", 500))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_top = -56.0
	_hint.offset_bottom = -32.0
	_hint.offset_left = -200.0
	_hint.offset_right = 200.0
	_hint.visible = false
	add_child(_hint)
	visible = false


func is_active() -> bool:
	return _active


## The card on screen now ("" if none).
func current_text() -> String:
	return _title.text if _active else ""


## Queues a card; `seconds` is how long it holds between the fades.
func show_card(text: String, subtitle: String = "", seconds: float = 3.0, skippable: bool = false) -> void:
	_queue.append({"text": text, "subtitle": subtitle, "seconds": seconds, "skippable": skippable})
	if not _active:
		_active = true
		active_changed.emit(true)
		_play_next()


func _play_next() -> void:
	var card: Dictionary = _queue.pop_front()
	_skippable = bool(card.get("skippable", false))
	_hint.visible = _skippable
	_title.text = str(card["text"])
	_subtitle.text = str(card["subtitle"])
	_subtitle.visible = _subtitle.text != ""
	_rule.visible = _subtitle.visible
	visible = true
	modulate.a = 1.0
	_bg.modulate.a = 0.0
	_text_box.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_bg, "modulate:a", 1.0, FADE_IN * 0.6)
	_tween.tween_property(_text_box, "modulate:a", 1.0, FADE_IN).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(maxf(float(card["seconds"]), 0.5))
	_tween.tween_property(_text_box, "modulate:a", 0.0, FADE_OUT * 0.6)
	_tween.tween_property(_bg, "modulate:a", 0.0, FADE_OUT).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(_card_done)


func _input(event: InputEvent) -> void:
	if not _active or not _skippable or event.is_echo():
		return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed():
		get_viewport().set_input_as_handled()
		skip()


## Drops every skippable card: the one up now and those waiting.
func skip() -> void:
	if not _active or not _skippable:
		return
	_queue = _queue.filter(func(c: Dictionary) -> bool: return not bool(c.get("skippable", false)))
	if _tween:
		_tween.kill()
	_text_box.modulate.a = 0.0
	_card_done()


func _card_done() -> void:
	card_finished.emit()
	if not _queue.is_empty():
		_play_next()
		return
	visible = false
	_active = false
	active_changed.emit(false)
