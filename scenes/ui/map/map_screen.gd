extends Control
## The map screen: the basin map sheet with a side panel listing what is
## left to do (keyed to the map's objective markers), today's bearings and
## the controls. M or Esc closes it; Tab/N asks for the notebook. Works
## while the game is paused.

signal closed
signal notebook_requested

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const MapView := preload("res://scenes/ui/map/map_view.gd")
const MapGlyphs := preload("res://scenes/ui/map/map_glyphs.gd")
const ObjectiveMarkers := preload("res://scenes/ui/map/objective_markers.gd")
const SIDE_WIDTH := 250.0

var view: MapView

var _sheet: PanelContainer
var _side: PanelContainer
var _legend: VBoxContainer
var _todo: VBoxContainer
var _marks_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.03, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_sheet = PanelContainer.new()
	var sheet_style := UIStyle.paper(6, 10)
	sheet_style.bg_color = Color("e9dcbd")
	sheet_style.shadow_size = 22
	sheet_style.shadow_color = Color(0, 0, 0, 0.45)
	_sheet.add_theme_stylebox_override(&"panel", sheet_style)
	add_child(_sheet)
	view = MapView.new()
	_sheet.add_child(view)

	_side = PanelContainer.new()
	_side.add_theme_stylebox_override(&"panel", UIStyle.paper(10, 20))
	add_child(_side)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	_side.add_child(col)
	col.add_child(UIStyle.label("Ashfall Basin", UIStyle.ink(24, UIStyle.INK, "serif", 700)))
	col.add_child(UIStyle.label("Field map", UIStyle.ink(15, UIStyle.INK_SOFT, "serif", 400, true)))
	col.add_child(_rule())
	col.add_child(UIStyle.label("TO DO", UIStyle.ink(11, UIStyle.RUST, "sans", 700)))
	_todo = VBoxContainer.new()
	_todo.add_theme_constant_override(&"separation", 6)
	col.add_child(_todo)
	col.add_child(_rule())
	col.add_child(UIStyle.label("BEARINGS TODAY", UIStyle.ink(11, UIStyle.RUST, "sans", 700)))
	_legend = VBoxContainer.new()
	_legend.add_theme_constant_override(&"separation", 5)
	col.add_child(_legend)
	_marks_label = UIStyle.label("", UIStyle.ink(14, UIStyle.INK_SOFT, "serif", 400, true), true)
	col.add_child(_marks_label)
	col.add_child(_rule())
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	for pair: Array in [["Click", "pencil a mark"], ["Right-click", "erase a mark"], ["Wheel", "zoom"],
			["Drag", "move the map"], ["M / Esc", "close"]]:
		col.add_child(_help_row(str(pair[0]), str(pair[1])))
	resized.connect(_layout)
	Notebook.marks_changed.connect(_refresh_side)
	Notebook.bearing_added.connect(func(_b: Dictionary) -> void: _refresh_side())
	TaskManager.tasks_changed.connect(_refresh_side)
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	var was_open := visible
	visible = true
	view.reload_texture()
	_layout()
	_refresh_side()
	if not was_open:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"map"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(&"notebook"):
		get_viewport().set_input_as_handled()
		notebook_requested.emit()


func _layout() -> void:
	var area := size
	var side := maxf(minf(area.y - 56.0, area.x - SIDE_WIDTH - 90.0), 240.0)
	var total := side + 24.0 + SIDE_WIDTH
	var x := (area.x - total) * 0.5
	var y := (area.y - side) * 0.5
	_sheet.position = Vector2(x, y)
	_sheet.size = Vector2(side, side)
	_side.position = Vector2(x + side + 24.0, y)
	_side.size = Vector2(SIDE_WIDTH, side)


func _refresh_side() -> void:
	if not visible:
		return
	_refresh_todo()
	for child in _legend.get_children():
		_legend.remove_child(child)
		child.queue_free()
	var collars := MapView.collars_today()
	if collars.is_empty():
		_legend.add_child(UIStyle.label("None yet. Take bearings with the telemetry receiver.",
			UIStyle.ink(14, UIStyle.INK_FAINT, "serif", 400, true), true))
	for collar in collars:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 9)
		var swatch := ColorRect.new()
		swatch.color = MapView.collar_color(collar)
		swatch.custom_minimum_size = Vector2(22, 4)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var name_label := UIStyle.label(collar, UIStyle.ink(16, UIStyle.INK, "serif", 700))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var n := Notebook.bearings_for(collar, true).size()
		row.add_child(UIStyle.label("%d bearing%s" % [n, "" if n == 1 else "s"], UIStyle.ink(13, UIStyle.INK_SOFT, "serif", 400, true)))
		_legend.add_child(row)
	var marks := Notebook.marks.size()
	_marks_label.text = "%d pencil mark%s" % [marks, "" if marks == 1 else "s"]


## The steps left today, each with the mark it has on the map: filled for
## the HUD's objective, a ring for the other tasks, a dash if it has none.
func _refresh_todo() -> void:
	for child in _todo.get_children():
		_todo.remove_child(child)
		child.queue_free()
	var spawns: Array = TaskManager.day_data.get("spawns", [])
	var rows: Array[Dictionary] = []
	for entry in TaskManager.current_steps():
		rows.append({"text": str(entry["text"]), "step": entry["step"]})
	var end: Dictionary = TaskManager.day_data.get("end", {})
	if rows.is_empty() and not TaskManager.day_over and not end.is_empty():
		rows.append({"text": str(end.get("text", "")), "step": end})
	if rows.is_empty():
		_todo.add_child(UIStyle.label("Nothing left today.", UIStyle.ink(14, UIStyle.INK_FAINT, "serif", 400, true), true))
	for i in rows.size():
		var marked := not ObjectiveMarkers.step_targets(rows[i]["step"], spawns).is_empty()
		_todo.add_child(_todo_row(str(rows[i]["text"]), i == 0, marked))


func _todo_row(text: String, primary: bool, marked: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var glyph := Control.new()
	glyph.custom_minimum_size = Vector2(20, 20)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	glyph.draw.connect(func() -> void:
		if marked:
			MapGlyphs.draw_objective(glyph, Vector2(10, 10), primary, false, 0.8)
		else:
			glyph.draw_line(Vector2(5, 10), Vector2(15, 10), Color(UIStyle.INK, 0.35), 1.5, true))
	row.add_child(glyph)
	var color := UIStyle.INK if primary else UIStyle.INK_SOFT
	var label := UIStyle.label(text, UIStyle.ink(14, color, "serif", 700 if primary else 400), true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(UIStyle.INK, 0.16)
	r.custom_minimum_size = Vector2(0, 1)
	return r


func _help_row(key: String, action: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var k := UIStyle.label(key, UIStyle.ink(12, UIStyle.INK, "sans", 700))
	k.custom_minimum_size = Vector2(80, 0)
	row.add_child(k)
	row.add_child(UIStyle.label(action, UIStyle.ink(13, UIStyle.INK_SOFT, "sans", 500)))
	return row
