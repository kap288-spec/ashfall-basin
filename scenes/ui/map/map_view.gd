extends Control
## The basin map: the painted map sheet (or plain parchment if the image is
## missing), named places, today's telemetry bearings, Cal's pencil marks,
## the day's objective markers and Cal himself as an arrow. Objectives out
## of view are pins on the edge pointing the way. Wheel or pinch zooms, drag
## pans, a click pencils a mark and a right-click erases the nearest one.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const CompassStrip := preload("res://scenes/ui/hud/compass_strip.gd")
const MapGlyphs := preload("res://scenes/ui/map/map_glyphs.gd")
const FieldMap := preload("res://scenes/ui/map/field_map.gd")
const ObjectiveTracker := preload("res://scenes/ui/map/objective_tracker.gd")
const MAP_PATH := FieldMap.MAP_PATH
## The map image covers world x and z from -HALF to +HALF meters.
const HALF := FieldMap.HALF
const BEARING_LENGTH := 1200.0
const MAX_ZOOM_FACTOR := 8.0
## Objectives closer than this to the view's edge are shown as edge pins.
const PIN_INSET := 18.0
## [place id, label, flag that must be set ("" = always shown)].
const LABELS: Array = [
	["trailhead", "Trailhead", ""], ["cabin_porch", "Cabin", ""], ["june_cabin", "June's", ""],
	["helipad", "Helipad", ""], ["outfitter_camp", "Hollis's camp", ""], ["gorge_mouth", "Hollow River Gorge", ""],
	["waterfall", "Waterfall", ""], ["burn_edge", "The Burn", ""], ["deeps_edge", "Lodgepole Deeps", ""],
	["elk_wallow", "Elk Wallow", ""], ["talus_foot", "Talus Fields", ""], ["glass_lake", "Glass Lakes", ""],
	["drill_camp", "Drill camp", "knows_drill_camp"], ["mine_entrance", "Silver Hollow Mine", "knows_mine"],
	["pass_top", "Widow's Pass", ""],
]

## The day's objective markers; set by GameUI.
var objectives: ObjectiveTracker
## World x/z at the middle of the view.
var center: Vector2 = Vector2.ZERO
## Pixels (base units) per meter.
var zoom: float = 0.3

var _texture: Texture2D
var _fitted: bool = false
var _pressing: bool = false
var _dragging: bool = false
var _press_at: Vector2 = Vector2.ZERO
var _label_font: Font
var _small_font: Font


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	focus_mode = Control.FOCUS_NONE
	_label_font = UIStyle.serif(400, true)
	_small_font = UIStyle.sans(600)
	Notebook.marks_changed.connect(queue_redraw)
	Notebook.bearing_added.connect(func(_b: Dictionary) -> void: queue_redraw())
	resized.connect(func() -> void:
		if not _fitted:
			fit()
		queue_redraw())


## Loads the map image if it exists (it is looked for again on every open).
func reload_texture() -> void:
	if _texture != null:
		return
	_texture = FieldMap.load_texture()
	queue_redraw()


func has_map_image() -> bool:
	return _texture != null


## Zoom so the whole basin fits.
func fit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	zoom = _fit_zoom()
	center = Vector2.ZERO
	_fitted = true
	queue_redraw()


func world_to_view(p: Vector2) -> Vector2:
	return size * 0.5 + (p - center) * zoom


func view_to_world(v: Vector2) -> Vector2:
	return (v - size * 0.5) / zoom + center


## Collar ids with bearings today, in a stable order.
static func collars_today() -> Array[String]:
	var result: Array[String] = []
	for b in Notebook.bearings:
		var collar := str(b.get("collar", ""))
		if int(b.get("day", 0)) == GameState.day and collar not in result:
			result.append(collar)
	return result


## The color for a collar, stable across days (by first appearance).
static func collar_color(collar: String) -> Color:
	var seen: Array[String] = []
	for b in Notebook.bearings:
		var c := str(b.get("collar", ""))
		if c not in seen:
			seen.append(c)
	var index := seen.find(collar)
	return UIStyle.COLLAR_COLORS[maxi(index, 0) % UIStyle.COLLAR_COLORS.size()]


func _fit_zoom() -> float:
	return maxf(minf(size.x, size.y) / (HALF * 2.0) * 0.98, 0.05)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if button.pressed:
					_zoom_at(button.position, 1.15)
			MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					_zoom_at(button.position, 1.0 / 1.15)
			MOUSE_BUTTON_LEFT:
				if button.pressed:
					_pressing = true
					_dragging = false
					_press_at = button.position
				else:
					if _pressing and not _dragging:
						var w := view_to_world(button.position)
						if absf(w.x) <= HALF and absf(w.y) <= HALF:
							Notebook.add_mark(w.x, w.y)
					_pressing = false
					_dragging = false
					mouse_default_cursor_shape = Control.CURSOR_CROSS
			MOUSE_BUTTON_RIGHT:
				if button.pressed:
					var w := view_to_world(button.position)
					Notebook.remove_mark_near(w.x, w.y, maxf(16.0 / zoom, 8.0))
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _pressing:
		if not _dragging and motion.position.distance_to(_press_at) > 5.0:
			_dragging = true
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		if _dragging:
			center -= motion.relative / zoom
			_clamp_center()
		accept_event()
		return
	var magnify := event as InputEventMagnifyGesture
	if magnify != null:
		_zoom_at(magnify.position, magnify.factor)
		accept_event()
		return
	var pan := event as InputEventPanGesture
	if pan != null:
		center += pan.delta * 8.0 / zoom
		_clamp_center()
		accept_event()


func _zoom_at(at: Vector2, factor: float) -> void:
	var before := view_to_world(at)
	var fit_zoom := _fit_zoom()
	zoom = clampf(zoom * factor, fit_zoom * 0.9, fit_zoom * MAX_ZOOM_FACTOR)
	center = before - (at - size * 0.5) / zoom
	_clamp_center()
	queue_redraw()


func _clamp_center() -> void:
	center = center.clamp(Vector2(-HALF, -HALF), Vector2(HALF, HALF))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UIStyle.PARCHMENT_DEEP)
	var top_left := world_to_view(Vector2(-HALF, -HALF))
	var sheet := Rect2(top_left, Vector2(HALF, HALF) * 2.0 * zoom)
	if _texture != null:
		draw_texture_rect(_texture, sheet, false)
	else:
		_draw_plain_sheet(sheet)
	draw_rect(sheet, Color(UIStyle.INK, 0.35), false, 1.5)
	_draw_places()
	_draw_bearings()
	_draw_marks()
	_draw_objectives()
	_draw_quad()
	_draw_crew()
	_draw_player()
	_draw_objective_pins()
	_draw_scale_bar()
	_draw_north()


func _draw_plain_sheet(sheet: Rect2) -> void:
	draw_rect(sheet, UIStyle.PARCHMENT)
	var step := 256.0
	var v := -HALF + step
	while v < HALF:
		var a := world_to_view(Vector2(v, -HALF))
		var b := world_to_view(Vector2(v, HALF))
		draw_line(a, b, Color(UIStyle.FOREST, 0.14), 1.0)
		a = world_to_view(Vector2(-HALF, v))
		b = world_to_view(Vector2(HALF, v))
		draw_line(a, b, Color(UIStyle.FOREST, 0.14), 1.0)
		v += step


func _draw_places() -> void:
	var places := Content.places()
	for entry: Array in LABELS:
		var id: String = entry[0]
		var flag: String = entry[2]
		if not places.has(id) or (flag != "" and not GameState.is_set(flag)):
			continue
		var p := world_to_view(Content.place_xz(id))
		if not Rect2(Vector2(-200, -40), size + Vector2(400, 80)).has_point(p):
			continue
		draw_circle(p, 4.2, Color(UIStyle.PARCHMENT, 0.9), true, -1.0, true)
		draw_circle(p, 3.0, UIStyle.INK, true, -1.0, true)
		var text: String = entry[1]
		var font_size := 14
		var at := p + Vector2(8, 5)
		draw_string_outline(_label_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(UIStyle.PARCHMENT, 0.85))
		draw_string(_label_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UIStyle.INK)


func _draw_bearings() -> void:
	for collar in collars_today():
		var color := collar_color(collar)
		for b in Notebook.bearings_for(collar, true):
			var start := Vector2(float(b["x"]), float(b["z"]))
			var angle := deg_to_rad(float(b["angle"]))
			var dir := Vector2(sin(angle), -cos(angle))
			var a := world_to_view(start)
			var e := world_to_view(start + dir * BEARING_LENGTH)
			var strength := clampf(float(b.get("strength", 1.0)), 0.0, 1.0)
			draw_line(a, e, Color(UIStyle.PARCHMENT, 0.7), 4.5, true)
			draw_line(a, e, Color(color, 0.55 + 0.4 * strength), 2.4, true)
			draw_circle(a, 5.0, UIStyle.PARCHMENT, true, -1.0, true)
			draw_circle(a, 3.6, color, true, -1.0, true)


func _draw_marks() -> void:
	var graphite := Color("3a3a3c")
	for m in Notebook.marks:
		var p := world_to_view(Vector2(float(m["x"]), float(m["z"])))
		var r := 6.5
		draw_line(p - Vector2(r, r), p + Vector2(r, r), Color(UIStyle.PARCHMENT, 0.8), 4.0, true)
		draw_line(p + Vector2(-r, r), p + Vector2(r, -r), Color(UIStyle.PARCHMENT, 0.8), 4.0, true)
		draw_line(p - Vector2(r, r), p + Vector2(r, r), graphite, 2.2, true)
		draw_line(p + Vector2(-r, r), p + Vector2(r, -r), graphite, 2.2, true)
		var label := str(m.get("label", ""))
		if label != "":
			draw_string(_label_font, p + Vector2(9, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, graphite)


## Objective markers in view: the other tasks' first, the HUD objective's on top.
func _draw_objectives() -> void:
	if objectives == null:
		return
	var inner := Rect2(Vector2.ZERO, size).grow(-PIN_INSET)
	for layer in 2:
		for marker in objectives.markers:
			if not marker.known or marker.primary != (layer == 1):
				continue
			var at := world_to_view(marker.point)
			if inner.has_point(at):
				MapGlyphs.draw_objective(self, at, marker.primary, marker.done)


## Objectives out of view: pins on the edge pointing toward them.
func _draw_objective_pins() -> void:
	if objectives == null:
		return
	var rect := Rect2(Vector2.ZERO, size)
	var inner := rect.grow(-PIN_INSET)
	var mid := size * 0.5
	for marker in objectives.markers:
		if not marker.known or marker.done:
			continue
		var at := world_to_view(marker.point)
		if inner.has_point(at):
			continue
		var direction := (at - mid).normalized()
		MapGlyphs.draw_rim_pin(self, MapGlyphs.rim_point(rect, mid, direction, PIN_INSET), direction.angle(), marker.primary)


## Where Cal's quad is parked (not while someone rides it), and the second
## one in co-op: a small top view of each, nose along its heading, and its
## label.
func _draw_quad() -> void:
	for node in get_tree().get_nodes_in_group(&"quad"):
		var quad := node as Quad
		if quad and not quad.ridden and not quad.is_queued_for_deletion() and FieldMap.covers(quad.global_position):
			_draw_one_quad(quad)


func _draw_one_quad(quad: Quad) -> void:
	var at := world_to_view(Vector2(quad.global_position.x, quad.global_position.z))
	if not Rect2(Vector2.ZERO, size).grow(20.0).has_point(at):
		return
	draw_set_transform(at, -quad.yaw, Vector2.ONE)
	draw_rect(Rect2(-7.5, -10.5, 15.0, 21.0), Color(UIStyle.PARCHMENT, 0.9))
	for x: float in [-6.0, 6.0]:
		for y: float in [-6.5, 6.5]:
			draw_rect(Rect2(x - 2.0, y - 3.0, 4.0, 6.0), UIStyle.INK)
	draw_rect(Rect2(-4.0, -9.0, 8.0, 18.0), UIStyle.RUST)
	draw_rect(Rect2(-2.5, -2.0, 5.0, 6.0), UIStyle.INK)
	draw_set_transform(Vector2.ZERO)
	MapGlyphs.draw_label(self, _small_font, at + Vector2(0.0, 19.0), quad.map_label, 12)


## Co-op: the other players, each in their colour with their name.
func _draw_crew() -> void:
	var labels: Array[Vector2] = []
	for avatar in MapGlyphs.teammates(get_tree()):
		if not FieldMap.covers(avatar.global_position):
			continue
		var at := world_to_view(Vector2(avatar.global_position.x, avatar.global_position.z))
		if not Rect2(Vector2.ZERO, size).grow(20.0).has_point(at):
			continue
		var slot := Coop.slot_of(avatar.peer)
		MapGlyphs.draw_teammate(self, at, deg_to_rad(CompassStrip.heading_of(avatar.global_basis)), slot)
		# Players standing together: their names stack instead of overlapping.
		var label_at := at + Vector2(0.0, 20.0)
		var moved := true
		while moved:
			moved = false
			for other in labels:
				if absf(other.x - label_at.x) < 44.0 and absf(other.y - label_at.y) < 14.0:
					label_at.y = other.y + 14.0
					moved = true
		labels.append(label_at)
		MapGlyphs.draw_label(self, _small_font, label_at, avatar.player_name, 12,
			MapGlyphs.team_color(slot).darkened(0.35))


func _draw_player() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null or not FieldMap.covers(player.global_position):
		return
	var pos := world_to_view(Vector2(player.global_position.x, player.global_position.z))
	var heading := 0.0
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		heading = CompassStrip.heading_of(camera.global_basis)
	MapGlyphs.draw_player(self, pos, deg_to_rad(heading))


func _draw_scale_bar() -> void:
	var target_px := 120.0
	var meters := 100.0
	for m: float in [50.0, 100.0, 250.0, 500.0, 1000.0]:
		meters = m
		if m * zoom >= target_px * 0.6:
			break
	var length := meters * zoom
	var origin := Vector2(18, size.y - 22)
	draw_rect(Rect2(origin - Vector2(8, 22), Vector2(length + 16, 32)), Color(UIStyle.PARCHMENT, 0.8))
	draw_line(origin, origin + Vector2(length, 0), UIStyle.INK, 2.0)
	draw_line(origin + Vector2(0, -5), origin + Vector2(0, 3), UIStyle.INK, 2.0)
	draw_line(origin + Vector2(length, -5), origin + Vector2(length, 3), UIStyle.INK, 2.0)
	draw_line(origin + Vector2(length * 0.5, -3), origin + Vector2(length * 0.5, 2), UIStyle.INK, 1.0)
	var text := "%d m" % roundi(meters) if meters < 1000.0 else "1 km"
	draw_string(_small_font, origin + Vector2(0, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UIStyle.INK)


func _draw_north() -> void:
	var c := Vector2(size.x - 30, 40)
	draw_circle(c, 17.0, Color(UIStyle.PARCHMENT, 0.85), true, -1.0, true)
	draw_circle(c, 17.0, Color(UIStyle.INK, 0.5), false, 1.0, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13), c + Vector2(5, 3), c + Vector2(0, 0), c + Vector2(-5, 3)]), UIStyle.RUST)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, 13), c + Vector2(5, 3), c + Vector2(0, 0), c + Vector2(-5, 3)]), Color(UIStyle.INK, 0.6))
	var n_w := _small_font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(_small_font, c + Vector2(-n_w * 0.5, -21), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.INK)
