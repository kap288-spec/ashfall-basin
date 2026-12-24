extends Control
## The minimap in the bottom-left corner: a zoomed-in piece of the field map
## (the map screen's image and world transform) around Cal, north up, with
## their heading, a north mark, the day's objective markers from the
## ObjectiveTracker and where the quad is parked. Objectives off its edge are
## pins on the rim pointing the way, the HUD objective's with its distance;
## a parked quad off the edge is a quad tag on the rim with its distance. In
## the mine, where the map has nothing to show, it dims and says so.
##
## Shows while the "minimap" setting is on and Cal carries the map. Hides
## while the game is paused (the pause menu) or GameUI suppresses it (a
## title card, a choice, the camera's viewfinder); full-screen UI hides the
## whole HUD. It only redraws when Cal moves or turns, a marker changes or a
## quad is parked or taken.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const FieldMap := preload("res://scenes/ui/map/field_map.gd")
const MapGlyphs := preload("res://scenes/ui/map/map_glyphs.gd")
const ObjectiveTracker := preload("res://scenes/ui/map/objective_tracker.gd")
const CompassStrip := preload("res://scenes/ui/hud/compass_strip.gd")
const SHEET_SHADER := preload("res://art/shaders/ui/minimap_sheet.gdshader")
const SIZE := Vector2(196, 196)
## Paper border around the map.
const FRAME := 6.0
const CORNER := 9
## Meters of the basin across the minimap.
const METERS_ACROSS := 200.0
## Markers closer than this to the edge are shown as rim pins.
const RIM_INSET := 13.0
const GLYPH_SCALE := 0.9
## How far the minimap dims (all colors times this) at night and underground,
## so it doesn't glare against a dark screen.
const NIGHT_SHADE := 0.6
const UNDERGROUND_SHADE := 0.75
## The rust point above the north tab.
static var _north_tick := PackedVector2Array([Vector2(0, -14.5), Vector2(3.4, -9.0), Vector2(-3.4, -9.0)])

## Set by GameUI before the minimap enters the tree.
var objectives: ObjectiveTracker

var _sheet: ColorRect
var _overlay: Control
var _material: ShaderMaterial
var _frame_style: StyleBoxFlat
var _player: Node3D
var _center: Vector2 = Vector2.ZERO
var _team_in: float = 0.0
var _heading: float = 0.0
var _underground: bool = false
var _seen_version: int = -1
var _suppressed: bool = false
var _paused: bool = false
var _shade: float = 1.0
var _label_font: Font
var _north_font: Font
var _note_font: Font
## Last distance shown per marker (meters) and its text, so text is only
## made when the shown number changes.
## Where the parked quads were at the last redraw (a quad parked or taken
## redraws the map even while Cal stands still).
var _parked: Vector3 = Vector3.ZERO
var _distance_m: PackedInt32Array = PackedInt32Array()
var _distance_text: PackedStringArray = PackedStringArray()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	_label_font = UIStyle.sans(700)
	_north_font = UIStyle.serif(700)
	_note_font = UIStyle.serif(400, true)
	_frame_style = UIStyle.paper(CORNER, 0)
	_frame_style.bg_color = Color("e9dcbd")
	_frame_style.shadow_size = 8
	_frame_style.shadow_color = Color(0, 0, 0, 0.35)

	_material = ShaderMaterial.new()
	_material.shader = SHEET_SHADER
	var texture := FieldMap.load_texture()
	_material.set_shader_parameter(&"has_map", texture != null)
	if texture != null:
		_material.set_shader_parameter(&"map_image", texture)
	_material.set_shader_parameter(&"span_uv", METERS_ACROSS / (FieldMap.HALF * 2.0))
	_material.set_shader_parameter(&"corner_px", float(CORNER) - FRAME * 0.5)
	_material.set_shader_parameter(&"paper", UIStyle.PARCHMENT_DEEP)
	_material.set_shader_parameter(&"ink", UIStyle.INK)

	_sheet = ColorRect.new()
	_sheet.name = "Sheet"
	_sheet.material = _material
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_overlay = Control.new()
	_overlay.name = "Marks"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	resized.connect(_layout)
	_layout()

	Settings.changed.connect(func(key: StringName, _value: Variant) -> void:
		if key == &"minimap":
			_refresh_visibility())
	GameState.items_changed.connect(_refresh_visibility)
	TimeOfDay.time_changed.connect(func(_hour: float) -> void: _update_shade())
	_refresh_visibility()
	_update_shade()


## Hides the minimap (title cards, choices, the viewfinder) or brings it back.
func set_suppressed(on: bool) -> void:
	if on == _suppressed:
		return
	_suppressed = on
	_refresh_visibility()


## True while the minimap is meant to be on screen.
func is_showing() -> bool:
	return _wanted()


## True while Cal is somewhere the map doesn't cover (the mine).
func is_underground() -> bool:
	return _underground


func _wanted() -> bool:
	return bool(Settings.get_value(&"minimap")) and GameState.has_item("map") and not _suppressed and not _paused


func _refresh_visibility() -> void:
	var on := _wanted()
	if on == visible:
		return
	visible = on
	if on:
		_seen_version = -1
		_overlay.queue_redraw()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			_paused = true
			_refresh_visibility()
		NOTIFICATION_UNPAUSED:
			_paused = false
			_refresh_visibility()


func _layout() -> void:
	var inner := Rect2(Vector2(FRAME, FRAME), size - Vector2(FRAME, FRAME) * 2.0)
	_sheet.position = inner.position
	_sheet.size = inner.size
	_overlay.position = inner.position
	_overlay.size = inner.size
	_material.set_shader_parameter(&"size_px", inner.size)
	_overlay.queue_redraw()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
		if _player == null:
			return
	var at := _player.global_position
	var underground := not FieldMap.covers(at)
	var center := Vector2(at.x, at.z)
	var heading := _heading
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		heading = deg_to_rad(CompassStrip.heading_of(camera.global_basis))
	var version := objectives.version if objectives != null else 0
	# Co-op: the others move while this player stands still.
	_team_in -= delta
	if _team_in <= 0.0 and get_tree().has_group(&"crew_avatar"):
		_team_in = 0.1
		_overlay.queue_redraw()
	var parked := _parked_signature()
	if underground == _underground and version == _seen_version and center.distance_squared_to(_center) < 0.0025 \
			and absf(angle_difference(heading, _heading)) < 0.004 and parked == _parked:
		return
	_parked = parked
	if underground != _underground:
		_underground = underground
		_material.set_shader_parameter(&"dim", 1.0 if underground else 0.0)
		_update_shade()
	if version != _seen_version:
		_seen_version = version
		var n := objectives.markers.size() if objectives != null else 0
		if _distance_m.size() != n:
			_distance_m.resize(n)
			_distance_text.resize(n)
			_distance_m.fill(-1)
	_heading = heading
	if not underground:
		_center = center
		_material.set_shader_parameter(&"center_uv", FieldMap.uv_of(center))
	_overlay.queue_redraw()


func _parked_signature() -> Vector3:
	var sum := Vector3.ZERO
	for quad in MapGlyphs.parked_quads(get_tree()):
		sum += quad.global_position.snapped(Vector3.ONE * 0.5) + Vector3(0, 1000.0, 0)
	return sum


## Dims the whole minimap after dusk and underground.
func _update_shade() -> void:
	var night := 1.0 - smoothstep(-8.0, 2.0, TimeOfDay.sun_elevation_deg())
	var shade := UNDERGROUND_SHADE if _underground else lerpf(1.0, NIGHT_SHADE, night)
	if absf(shade - _shade) < 0.005:
		return
	_shade = shade
	modulate = Color(shade, shade, shade, modulate.a)


func _draw() -> void:
	draw_style_box(_frame_style, Rect2(Vector2.ZERO, size))


## Co-op: the other players; one off the map is a dot on its rim, in their
## colour, the way to them.
func _draw_crew(mid: Vector2, ppm: float, rect: Rect2, inner: Rect2) -> void:
	for avatar in MapGlyphs.teammates(get_tree()):
		var slot := Coop.slot_of(avatar.peer)
		var at := mid + (Vector2(avatar.global_position.x, avatar.global_position.z) - _center) * ppm
		if inner.has_point(at):
			MapGlyphs.draw_teammate(_overlay, at, deg_to_rad(CompassStrip.heading_of(avatar.global_basis)), slot, GLYPH_SCALE)
			continue
		var pin := MapGlyphs.rim_point(rect, mid, (at - mid).normalized(), RIM_INSET)
		_overlay.draw_circle(pin, 5.5 * GLYPH_SCALE, UIStyle.CREAM, true, -1.0, true)
		_overlay.draw_circle(pin, 4.0 * GLYPH_SCALE, MapGlyphs.team_color(slot), true, -1.0, true)


## Where the quad is parked, so Cal can find their way back to it: a small
## quad on the map, or a tag on the rim pointing to it with how far it is.
func _draw_quads(mid: Vector2, ppm: float, rect: Rect2, inner: Rect2) -> void:
	for quad in MapGlyphs.parked_quads(get_tree()):
		var flat := Vector2(quad.global_position.x, quad.global_position.z)
		var at := mid + (flat - _center) * ppm
		if inner.has_point(at):
			MapGlyphs.draw_quad(_overlay, at, quad.yaw, 0.7)
			continue
		var direction := (at - mid).normalized()
		var pin := MapGlyphs.rim_point(rect, mid, direction, RIM_INSET)
		MapGlyphs.draw_quad_pin(_overlay, pin, direction.angle(), GLYPH_SCALE)
		var meters := (flat - _center).length()
		var shown := ("%d m" % (roundi(meters / 10.0) * 10)) if meters < 995.0 else ("%.1f km" % (meters / 1000.0))
		MapGlyphs.draw_pin_label(_overlay, _label_font, pin, direction, shown, 10)


func _draw_overlay() -> void:
	var area := _overlay.size
	var mid := area * 0.5
	if _underground:
		_draw_underground(mid)
		_draw_north(mid)
		return
	var ppm := area.x / METERS_ACROSS
	var rect := Rect2(Vector2.ZERO, area)
	var inner := rect.grow(-RIM_INSET)
	if objectives != null:
		# The other tasks' markers first, the HUD objective's on top.
		for layer in 2:
			for marker in objectives.markers:
				if not marker.known or marker.primary != (layer == 1):
					continue
				var at := mid + (marker.point - _center) * ppm
				if inner.has_point(at):
					MapGlyphs.draw_objective(_overlay, at, marker.primary, marker.done, GLYPH_SCALE)
	_draw_quads(mid, ppm, rect, inner)
	_draw_crew(mid, ppm, rect, inner)
	MapGlyphs.draw_player(_overlay, mid, _heading, GLYPH_SCALE, true)
	_draw_north(mid)
	if objectives != null:
		for layer in 2:
			for i in objectives.markers.size():
				var marker := objectives.markers[i]
				if not marker.known or marker.done or marker.primary != (layer == 1):
					continue
				var at := mid + (marker.point - _center) * ppm
				if inner.has_point(at):
					continue
				var direction := (at - mid).normalized()
				var pin := MapGlyphs.rim_point(rect, mid, direction, RIM_INSET)
				MapGlyphs.draw_rim_pin(_overlay, pin, direction.angle(), marker.primary, GLYPH_SCALE)
				if marker.primary and i < _distance_m.size():
					MapGlyphs.draw_pin_label(_overlay, _label_font, pin, direction,
						_distance_label(i, (marker.point - _center).length()), 11)


## "340 m" or "1.2 km", made again only when the rounded number changes.
func _distance_label(index: int, meters: float) -> String:
	var shown := roundi(meters / 10.0) * 10 if meters < 1000.0 else roundi(meters / 100.0) * 100
	if shown != _distance_m[index]:
		_distance_m[index] = shown
		_distance_text[index] = ("%d m" % shown) if shown < 1000 else ("%.1f km" % (shown / 1000.0))
	return _distance_text[index]


## A small north tab standing on the frame's top edge, clear of the map so
## it never hides a rim pin.
func _draw_north(mid: Vector2) -> void:
	var at := Vector2(mid.x, -FRAME - 2.5)
	_overlay.draw_circle(at, 9.0, Color("e9dcbd"), true, -1.0, true)
	_overlay.draw_circle(at, 9.0, UIStyle.PARCHMENT_EDGE, false, 1.0, true)
	var w := _north_font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_overlay.draw_string(_north_font, at + Vector2(-w * 0.5, 4.4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.INK)
	_overlay.draw_set_transform(at)
	_overlay.draw_colored_polygon(_north_tick, UIStyle.RUST)
	_overlay.draw_set_transform(Vector2.ZERO)


func _draw_underground(mid: Vector2) -> void:
	var color := Color(UIStyle.CREAM, 0.85)
	_draw_centered(_note_font, mid + Vector2(0, -6), "No map", 17, color)
	_draw_centered(_note_font, mid + Vector2(0, 14), "underground", 14, color)


func _draw_centered(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_overlay.draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
