extends RefCounted
## Building blocks for notebook pages: scrolling page columns, headings,
## body text, small tags and clickable list rows.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")


## A scrolling column for one page. Returns the VBox to fill; add
## `column_of(box)` to the spread.
static func page_column() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 8)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override(&"margin_right", 12)
	pad.add_child(box)
	scroll.add_child(pad)
	return box


## The ScrollContainer holding a column made by page_column().
static func column_of(box: VBoxContainer) -> Control:
	return box.get_parent().get_parent() as Control


static func clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


static func heading(text: String, size: int = 26) -> Label:
	var l := UIStyle.label(text, UIStyle.ink(size, UIStyle.INK, "serif", 700), true)
	return l


static func subheading(text: String) -> Label:
	return UIStyle.label(text, UIStyle.ink(15, UIStyle.INK_SOFT, "serif", 400, true), true)


## A short small-caps style tag, e.g. the kind of a clue.
static func tag(text: String, color: Color = UIStyle.RUST) -> Label:
	var s := UIStyle.ink(11, color, "sans", 700)
	return UIStyle.label(text.to_upper(), s)


static func body(text: String, size: int = 16, color: Color = UIStyle.INK) -> Label:
	return UIStyle.label(text, UIStyle.ink(size, color, "serif"), true)


static func note(text: String) -> Label:
	return UIStyle.label(text, UIStyle.ink(15, UIStyle.INK_FAINT, "serif", 400, true), true)


## A thin pencil rule.
static func rule(width: float = 0.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(UIStyle.INK, 0.16)
	r.custom_minimum_size = Vector2(width, 1)
	if width > 0.0:
		r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func gap(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A clickable row: `title` (wraps) with an optional `tag_text` on the right.
## `on_click` is called with no arguments.
static func list_row(title: String, tag_text: String, tag_color: Color, selected: bool, on_click: Callable,
		title_size: int = 16) -> PanelContainer:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := _row_style(Color(UIStyle.FOREST, 0.16) if selected else Color(0, 0, 0, 0), selected)
	var hover := _row_style(Color(UIStyle.FOREST, 0.22 if selected else 0.09), selected)
	row.add_theme_stylebox_override(&"panel", normal)
	row.mouse_entered.connect(func() -> void: row.add_theme_stylebox_override(&"panel", hover))
	row.mouse_exited.connect(func() -> void: row.add_theme_stylebox_override(&"panel", normal))
	row.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			row.accept_event()
			on_click.call())
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var label := UIStyle.label(title, UIStyle.ink(title_size, UIStyle.INK, "serif", 700 if selected else 400), true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	if tag_text != "":
		var t := tag(tag_text, tag_color)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(t)
	return row


static func _row_style(fill: Color, selected: bool) -> StyleBoxFlat:
	var sb := UIStyle.box(fill, 6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 7
	if selected:
		sb.border_width_left = 3
		sb.border_color = UIStyle.FOREST
	return sb


## A two-page spread: an HBox with a left and right column and the spine gap.
## Returns [spread, left_box, right_box].
static func spread() -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 0)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	var left := page_column()
	var right := page_column()
	h.add_child(column_of(left))
	var spine := Control.new()
	spine.custom_minimum_size = Vector2(76, 0)
	spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spine)
	h.add_child(column_of(right))
	return [h, left, right]
