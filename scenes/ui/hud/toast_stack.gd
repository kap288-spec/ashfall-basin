extends VBoxContainer
## Short notices stacked at the top right ("Clue added: ...", "Photo saved").
## Each slides in, stays a few seconds and fades.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const SHOW_SECONDS := 3.6
const MAX_TOASTS := 4


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 8)
	alignment = BoxContainer.ALIGNMENT_BEGIN


## Adds a notice to the stack.
func show_toast(text: String) -> void:
	if text == "":
		return
	while get_child_count() >= MAX_TOASTS:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_END
	var style := UIStyle.paper(7, 0)
	style.bg_color = Color(UIStyle.PARCHMENT, 0.95)
	style.content_margin_left = 14
	style.content_margin_right = 16
	style.content_margin_top = 7
	style.content_margin_bottom = 8
	style.border_width_left = 4
	style.border_color = UIStyle.RUST
	card.add_theme_stylebox_override(&"panel", style)
	var label := UIStyle.label(text, UIStyle.ink(14, UIStyle.INK, "sans", 500), true)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if label.get_minimum_size().x > 340.0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 340.0
	card.add_child(label)
	add_child(card)
	card.modulate.a = 0.0
	var tween := card.create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 0.25)
	tween.tween_interval(SHOW_SECONDS)
	tween.tween_property(card, "modulate:a", 0.0, 0.6)
	tween.tween_callback(card.queue_free)


## The texts of the notices on screen, oldest first.
func texts() -> Array[String]:
	var result: Array[String] = []
	for card in get_children():
		if card.is_queued_for_deletion():
			continue
		result.append((card.get_child(0) as Label).text)
	return result
