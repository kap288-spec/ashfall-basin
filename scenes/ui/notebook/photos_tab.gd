extends "res://scenes/ui/notebook/notebook_tab.gd"
## Photos taken with the handheld camera: thumbnails on the left, the chosen
## one large on the right with its caption and what was in frame. Clicking
## the large photo asks the notebook to show it full screen.

## The player clicked the large photo.
signal enlarge_requested(texture: Texture2D)

const COLUMNS := 3

static var _textures: Dictionary = {}

var selected: int = -1


## The photo's image as a texture, loaded once (null if the file is gone).
static func texture_for(file: String) -> Texture2D:
	if _textures.has(file):
		return _textures[file]
	var tex: Texture2D = null
	if file != "" and FileAccess.file_exists(file):
		var image := Image.load_from_file(file)
		if image != null and not image.is_empty():
			tex = ImageTexture.create_from_image(image)
	# A photo not here yet (another player's, still on its way) is looked for
	# again next time.
	if tex != null:
		_textures[file] = tex
	return tex


func refresh() -> void:
	_clear()
	var photos := Notebook.photos
	if selected < 0 or selected >= photos.size():
		selected = photos.size() - 1
	left.add_child(PageKit.heading("Photos"))
	left.add_child(PageKit.subheading("%d taken" % photos.size()))
	left.add_child(PageKit.rule())
	if photos.is_empty():
		left.add_child(PageKit.note("No photos yet. Use the camera to keep evidence."))
		return
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 12)
	left.add_child(grid)
	for i in photos.size():
		grid.add_child(_thumbnail(i, photos[i]))
	_show_large(photos[selected])


func _thumbnail(index: int, photo: Dictionary) -> Control:
	var frame := PanelContainer.new()
	var chosen := index == selected
	var style := UIStyle.box(Color("fbf7ee"), 3, UIStyle.FOREST if chosen else Color(0, 0, 0, 0.12), 2 if chosen else 1, 5)
	style.content_margin_bottom = 4
	style.shadow_color = Color(0, 0, 0, 0.18)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 1.5)
	frame.add_theme_stylebox_override(&"panel", style)
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	frame.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			frame.accept_event()
			selected = index
			refresh.call_deferred())
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(col)
	col.add_child(_picture(str(photo.get("file", "")), Vector2(124, 70)))
	var day := UIStyle.label("Day %d" % int(photo.get("day", 1)), UIStyle.ink(11, UIStyle.INK_SOFT, "hand"))
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(day)
	return frame


func _show_large(photo: Dictionary) -> void:
	var frame := PanelContainer.new()
	var style := UIStyle.box(Color("fbf7ee"), 3, Color(0, 0, 0, 0.12), 1, 9)
	style.content_margin_bottom = 12
	style.shadow_color = Color(0, 0, 0, 0.22)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 2)
	frame.add_theme_stylebox_override(&"panel", style)
	var file := str(photo.get("file", ""))
	var picture := _picture(file, Vector2(0, 260))
	frame.add_child(picture)
	var tex := texture_for(file)
	if tex != null:
		frame.mouse_filter = Control.MOUSE_FILTER_STOP
		frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		frame.tooltip_text = "Click to enlarge"
		frame.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				frame.accept_event()
				enlarge_requested.emit(tex))
	right.add_child(frame)
	right.add_child(PageKit.gap(4))
	var caption := str(photo.get("caption", ""))
	if caption == "":
		caption = "Day %d, %s" % [int(photo.get("day", 1)), TimeOfDay.format_clock(float(photo.get("hour", 12.0)))]
	right.add_child(UIStyle.label(caption, UIStyle.ink(18, Color("2b3a55"), "hand"), true))
	var subjects: Array = photo.get("subjects", [])
	if not subjects.is_empty():
		var names: PackedStringArray = []
		for s: Variant in subjects:
			names.append(str(s).replace("_", " ").capitalize())
		right.add_child(PageKit.body("In frame: " + ", ".join(names), 15, UIStyle.INK_SOFT))


func _picture(file: String, min_size: Vector2) -> Control:
	var tex := texture_for(file)
	if tex == null:
		var missing := ColorRect.new()
		missing.color = Color(UIStyle.INK, 0.12)
		missing.custom_minimum_size = Vector2(maxf(min_size.x, 60.0), maxf(min_size.y, 40.0))
		missing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var q := UIStyle.label("?", UIStyle.ink(20, UIStyle.INK_FAINT, "serif"))
		q.set_anchors_preset(Control.PRESET_CENTER)
		missing.add_child(q)
		return missing
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = min_size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
