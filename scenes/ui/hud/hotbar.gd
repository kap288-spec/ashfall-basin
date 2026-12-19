extends VBoxContainer
## Cal's carried items along the bottom of the screen: a paper slot per item
## with a drawn icon and its number key, the selected one raised and named.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const ItemIcon := preload("res://scenes/ui/hud/item_icon.gd")
const SLOT := Vector2(50, 50)

var _name: Label
var _slots: HBoxContainer
var _items: Array[String] = []
var _selected: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 6)
	_name = UIStyle.label("", UIStyle.over_game(14, UIStyle.CREAM, 600))
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_name)
	_slots = HBoxContainer.new()
	_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	_slots.add_theme_constant_override(&"separation", 7)
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slots)
	visible = false


## Shows `items` (ids from content-format "Items") with `selected` raised; -1 selects none.
func set_items(items: Array[String], selected: int) -> void:
	var same_items := items == _items
	_items = items.duplicate()
	_selected = selected
	visible = not _items.is_empty()
	if not same_items:
		_rebuild()
	_restyle()


func selected_name() -> String:
	return _name.text


func _rebuild() -> void:
	for child in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for i in _items.size():
		var slot := PanelContainer.new()
		slot.custom_minimum_size = SLOT
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon: ItemIcon = ItemIcon.new()
		icon.item_id = _items[i]
		icon.custom_minimum_size = Vector2(32, 32)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.add_child(icon)
		var number := UIStyle.label(str(i + 1) if i < 9 else "", UIStyle.ink(10, UIStyle.INK_SOFT, "sans", 700))
		number.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var corner := MarginContainer.new()
		corner.add_theme_constant_override(&"margin_left", -4)
		corner.add_theme_constant_override(&"margin_top", -6)
		corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		corner.add_child(number)
		slot.add_child(corner)
		_slots.add_child(slot)


func _restyle() -> void:
	for i in _slots.get_child_count():
		var slot := _slots.get_child(i) as PanelContainer
		var chosen := i == _selected
		var style := UIStyle.box(Color(UIStyle.PARCHMENT, 0.96 if chosen else 0.72), 9,
			UIStyle.RUST if chosen else Color(0, 0, 0, 0.18), 2 if chosen else 1, 7)
		style.shadow_color = Color(0, 0, 0, 0.35 if chosen else 0.18)
		style.shadow_size = 8 if chosen else 4
		style.shadow_offset = Vector2(0, 2)
		if chosen:
			style.expand_margin_top = 5
		slot.add_theme_stylebox_override(&"panel", style)
		slot.modulate = Color(1, 1, 1, 1.0 if chosen else 0.85)
	_name.text = ItemIcon.display_name(_items[_selected]) if _selected >= 0 and _selected < _items.size() else ""
