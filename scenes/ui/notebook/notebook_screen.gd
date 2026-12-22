extends Control
## Cal's field notebook: a two-page leather notebook with bookmark tabs for
## Tasks, Pack, Clues, Questions, Journal and Photos. Tab/N or Esc closes it, M
## asks for the map. Works while the game is paused.

signal closed
signal map_requested

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const TasksTab := preload("res://scenes/ui/notebook/tasks_tab.gd")
const CluesTab := preload("res://scenes/ui/notebook/clues_tab.gd")
const QuestionsTab := preload("res://scenes/ui/notebook/questions_tab.gd")
const JournalTab := preload("res://scenes/ui/notebook/journal_tab.gd")
const PhotosTab := preload("res://scenes/ui/notebook/photos_tab.gd")
const PackTab := preload("res://scenes/ui/notebook/pack_tab.gd")

const TAB_IDS: Array[String] = ["tasks", "pack", "clues", "questions", "journal", "photos"]
const TAB_TITLES: Array[String] = ["Tasks", "Pack", "Clues", "Questions", "Journal", "Photos"]
const TAB_COLORS: Array[Color] = [Color("4a6b4c"), Color("6b6f73"), Color("a5532f"), Color("b48a37"), Color("4d6a85"), Color("74506e")]
## Cover border around the pages, and the page margins around the text.
const COVER := 14.0
const PAGE_MARGIN := Vector4(40, 34, 40, 26)

var current_tab: String = "tasks"

var _dim: ColorRect
var _book: Control
var _content: Control
var _tab_bar: Control
var _tab_buttons: Array[Button] = []
var _tabs: Dictionary[String, Control] = {}
var _footer: Label
var _lightbox: Control
var _lightbox_image: TextureRect
var _refresh_queued: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dim = ColorRect.new()
	_dim.color = Color(0.06, 0.05, 0.03, 0.62)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_book = Control.new()
	_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.draw.connect(_draw_book)
	add_child(_book)
	_tab_bar = Control.new()
	_tab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_tab_bar)
	for i in TAB_IDS.size():
		var b := Button.new()
		b.text = TAB_TITLES[i]
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override(&"font", UIStyle.sans(700))
		b.add_theme_font_size_override(&"font_size", 13)
		b.pressed.connect(open_tab.bind(TAB_IDS[i]))
		_tab_bar.add_child(b)
		_tab_buttons.append(b)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_content)

	for id in TAB_IDS:
		var tab: Control
		match id:
			"tasks":
				tab = TasksTab.new()
			"pack":
				tab = PackTab.new()
			"clues":
				tab = CluesTab.new()
			"questions":
				tab = QuestionsTab.new()
			"journal":
				tab = JournalTab.new()
			_:
				var photos: PhotosTab = PhotosTab.new()
				photos.enlarge_requested.connect(_show_lightbox)
				tab = photos
		tab.visible = false
		_content.add_child(tab)
		_tabs[id] = tab

	_footer = UIStyle.label("Tab  close        M  map        Scroll  read more",
		UIStyle.over_game(12, Color(UIStyle.CREAM, 0.7), 500))
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_footer)
	_build_lightbox()
	resized.connect(_layout)

	Notebook.clue_added.connect(func(_id: String) -> void: _queue_refresh())
	Notebook.note_added.connect(func(_text: String) -> void: _queue_refresh())
	Notebook.photo_added.connect(func(_photo: Dictionary) -> void: _queue_refresh())
	Notebook.question_answered.connect(func(_q: String, _a: String, _c: bool) -> void: _queue_refresh())
	TaskManager.tasks_changed.connect(_queue_refresh)
	visible = false


func is_open() -> bool:
	return visible


## Opens the notebook at `tab` ("tasks", "clues", "questions", "journal",
## "photos"), or where it was last left when "".
func open(tab: String = "") -> void:
	var was_open := visible
	visible = true
	_layout()
	open_tab(tab.to_lower() if tab.to_lower() in TAB_IDS else current_tab)
	if not was_open:
		modulate.a = 0.0
		var tween := create_tween().set_parallel(true)
		tween.tween_property(self, "modulate:a", 1.0, 0.18)
		_book.position.y += 18.0
		tween.tween_property(_book, "position:y", _book.position.y - 18.0, 0.28) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not visible:
		return
	_lightbox.visible = false
	visible = false
	closed.emit()


## Shows a tab's spread.
func open_tab(tab: String) -> void:
	if tab not in TAB_IDS:
		return
	current_tab = tab
	for id in TAB_IDS:
		_tabs[id].visible = id == tab
	_tabs[tab].call(&"refresh")
	_style_tabs()


## The tab spread showing now (for tests).
func tab_node(tab: String) -> Control:
	return _tabs.get(tab)


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _lightbox.visible:
			_lightbox.visible = false
		else:
			close()
	elif event.is_action_pressed(&"notebook"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(&"map"):
		get_viewport().set_input_as_handled()
		map_requested.emit()


func _queue_refresh() -> void:
	if not visible or _refresh_queued:
		return
	_refresh_queued = true
	# A method, not a lambda: a deferred call to a freed notebook is dropped.
	_refresh_now.call_deferred()


func _refresh_now() -> void:
	_refresh_queued = false
	if visible and _tabs.has(current_tab):
		_tabs[current_tab].call(&"refresh")


func _layout() -> void:
	var area := size
	var h := maxf(minf(area.y - 96.0, 660.0), 320.0)
	var w := maxf(minf(area.x - 80.0, h * 1.78), 560.0)
	_book.size = Vector2(w, h)
	_book.position = Vector2((area.x - w) * 0.5, (area.y - h) * 0.5 + 12.0)
	_content.position = Vector2(COVER + PAGE_MARGIN.x, COVER + PAGE_MARGIN.y)
	_content.size = Vector2(w - COVER * 2.0 - PAGE_MARGIN.x - PAGE_MARGIN.z, h - COVER * 2.0 - PAGE_MARGIN.y - PAGE_MARGIN.w)
	_tab_bar.position = Vector2(56, -30)
	_tab_bar.size = Vector2(w - 112, 46)
	_footer.size = Vector2(area.x, 20)
	_footer.position = Vector2(0, _book.position.y + h + 10.0)
	_style_tabs()
	_book.queue_redraw()


func _style_tabs() -> void:
	var x := 0.0
	for i in _tab_buttons.size():
		var b := _tab_buttons[i]
		var active := TAB_IDS[i] == current_tab
		var color := UIStyle.PARCHMENT if active else TAB_COLORS[i]
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.corner_radius_top_left = 8
		sb.corner_radius_top_right = 8
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		sb.anti_aliasing = true
		if not active:
			sb.shadow_color = Color(0, 0, 0, 0.2)
			sb.shadow_size = 3
		var hover := sb.duplicate() as StyleBoxFlat
		hover.bg_color = color.lightened(0.12) if not active else color
		for state: StringName in [&"normal", &"focus", &"disabled"]:
			b.add_theme_stylebox_override(state, sb)
		b.add_theme_stylebox_override(&"hover", hover)
		b.add_theme_stylebox_override(&"pressed", hover)
		var ink := UIStyle.INK if active else UIStyle.CREAM
		for key: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
			b.add_theme_color_override(key, ink)
		var tab_w := b.get_combined_minimum_size().x
		b.position = Vector2(x, 0.0 if active else 6.0)
		b.size = Vector2(tab_w, 46.0 if active else 30.0)
		x += tab_w + 6.0


func _draw_book() -> void:
	var w := _book.size.x
	var h := _book.size.y
	var cover := StyleBoxFlat.new()
	cover.bg_color = UIStyle.COVER
	cover.set_corner_radius_all(16)
	cover.shadow_color = Color(0, 0, 0, 0.45)
	cover.shadow_size = 24
	cover.shadow_offset = Vector2(0, 8)
	cover.anti_aliasing = true
	_book.draw_style_box(cover, Rect2(0, 0, w, h))
	# Stitching around the cover edge.
	var stitch := Color(UIStyle.COVER.lightened(0.28), 0.8)
	var inset := 6.0
	_dashed(Vector2(inset, inset), Vector2(w - inset, inset), stitch)
	_dashed(Vector2(inset, h - inset), Vector2(w - inset, h - inset), stitch)
	_dashed(Vector2(inset, inset), Vector2(inset, h - inset), stitch)
	_dashed(Vector2(w - inset, inset), Vector2(w - inset, h - inset), stitch)
	# Page block edges (stacked paper) and the two pages.
	var pages := Rect2(COVER, COVER, w - COVER * 2.0, h - COVER * 2.0)
	for i in range(3, 0, -1):
		var edge := Rect2(pages.position + Vector2(-i * 1.5, i * 1.2), pages.size + Vector2(i * 3.0, 0))
		_book.draw_rect(edge, UIStyle.PARCHMENT_DEEP.darkened(0.05 * i), true)
	_book.draw_rect(pages, UIStyle.PARCHMENT, true)
	# Warm aging toward the outer edges.
	for i in 10:
		var a := 0.018 * (10 - i)
		_book.draw_rect(Rect2(pages.position + Vector2(i * 2.0, 0), Vector2(2.0, pages.size.y)), Color(0.55, 0.42, 0.2, a))
		_book.draw_rect(Rect2(Vector2(pages.end.x - (i + 1) * 2.0, pages.position.y), Vector2(2.0, pages.size.y)), Color(0.55, 0.42, 0.2, a))
	# Spine shading.
	var mid := w * 0.5
	for i in 18:
		var a := 0.16 * pow(1.0 - i / 18.0, 2.0)
		_book.draw_rect(Rect2(mid - (i + 1) * 1.6, pages.position.y, 1.6, pages.size.y), Color(0.3, 0.22, 0.1, a))
		_book.draw_rect(Rect2(mid + i * 1.6, pages.position.y, 1.6, pages.size.y), Color(0.3, 0.22, 0.1, a))
	_book.draw_line(Vector2(mid, pages.position.y), Vector2(mid, pages.end.y), Color(0.25, 0.18, 0.1, 0.35), 1.0)
	# Faint margin line on the left page, like a field notebook.
	_book.draw_line(Vector2(pages.position.x + 28, pages.position.y), Vector2(pages.position.x + 28, pages.end.y),
		Color(UIStyle.RUST, 0.16), 1.0)
	# Ribbon bookmark hanging out below the pages.
	var rx := w * 0.8
	var ribbon := PackedVector2Array([Vector2(rx, h - COVER - 2.0), Vector2(rx + 13, h - COVER - 2.0), Vector2(rx + 13, h + 30),
		Vector2(rx + 6.5, h + 22), Vector2(rx, h + 30)])
	_book.draw_colored_polygon(ribbon, Color("8e3b2a"))
	_book.draw_line(Vector2(rx + 2.5, h - COVER), Vector2(rx + 2.5, h + 27), Color(1, 1, 1, 0.1), 1.0)


func _dashed(a: Vector2, b: Vector2, color: Color) -> void:
	_book.draw_dashed_line(a, b, color, 1.2, 6.0, true, true)


func _build_lightbox() -> void:
	_lightbox = Control.new()
	_lightbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lightbox.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.02, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lightbox.add_child(bg)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, 48)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lightbox.add_child(pad)
	_lightbox_image = TextureRect.new()
	_lightbox_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lightbox_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lightbox_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(_lightbox_image)
	var hint := UIStyle.label("Click or Esc to close", UIStyle.over_game(12, Color(UIStyle.CREAM, 0.7)))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -30
	hint.offset_bottom = -12
	_lightbox.add_child(hint)
	_lightbox.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed:
			_lightbox.accept_event()
			_lightbox.visible = false)
	_lightbox.visible = false
	add_child(_lightbox)


func _show_lightbox(texture: Texture2D) -> void:
	_lightbox_image.texture = texture
	_lightbox.visible = true
