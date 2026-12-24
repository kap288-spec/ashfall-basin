extends RefCounted
## The marks drawn on the field map and the minimap, so both look the same:
## Cal's arrow, objective markers (filled for the HUD's objective, open for
## the other tasks, ticked once done), parked quads, and the pins on a
## view's rim that point toward objectives and quads out of sight. Shapes are built once and drawn
## with a transform, so drawing allocates nothing.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const OBJECTIVE := Color("d9a13a")
const OBJECTIVE_DEEP := Color("8a5a12")
const HALO := Color(0.937, 0.898, 0.812, 0.92)
## Co-op: each slot's colour on the maps (Cal, then the field crew).
const TEAM_COLORS: Array[Color] = [Color("6f7d3c"), Color("3f6f9a"), Color("8a4a78"), Color("2f8a84")]

static var _arrow: PackedVector2Array
static var _arrow_outline: PackedVector2Array
static var _cone: PackedVector2Array
static var _pin: PackedVector2Array
static var _pin_halo: PackedVector2Array
static var _pin_fill: PackedVector2Array


## Cal as an arrow pointing along `heading` (radians clockwise from north,
## which is up), `s` times the field map's size.
static func draw_player(ci: CanvasItem, at: Vector2, heading: float, s: float = 1.0, cone: bool = false) -> void:
	_build()
	ci.draw_set_transform(at, heading, Vector2(s, s))
	if cone:
		ci.draw_colored_polygon(_cone, Color(UIStyle.RUST, 0.16))
	ci.draw_circle(Vector2.ZERO, 15.0, Color(UIStyle.RUST, 0.14), true, -1.0, true)
	ci.draw_polyline(_arrow_outline, UIStyle.CREAM, 4.5, true)
	ci.draw_colored_polygon(_arrow, UIStyle.RUST)
	ci.draw_polyline(_arrow_outline, UIStyle.INK, 1.2, true)
	ci.draw_set_transform(Vector2.ZERO)


## Co-op: another player, a smaller arrow in their slot's colour.
static func draw_teammate(ci: CanvasItem, at: Vector2, heading: float, slot: int, s: float = 1.0) -> void:
	_build()
	ci.draw_set_transform(at, heading, Vector2(s, s) * 0.78)
	ci.draw_polyline(_arrow_outline, UIStyle.CREAM, 4.5, true)
	ci.draw_colored_polygon(_arrow, team_color(slot))
	ci.draw_polyline(_arrow_outline, UIStyle.INK, 1.2, true)
	ci.draw_set_transform(Vector2.ZERO)


static func team_color(slot: int) -> Color:
	return TEAM_COLORS[clampi(slot, 0, TEAM_COLORS.size() - 1)]


## Co-op: the other players to draw (their avatars, once they have a pose).
static func teammates(tree: SceneTree) -> Array[CrewAvatar]:
	var out: Array[CrewAvatar] = []
	for node in tree.get_nodes_in_group(&"crew_avatar"):
		var avatar := node as CrewAvatar
		if avatar and avatar.visible and avatar.is_inside_tree():
			out.append(avatar)
	return out


## An objective marker. `primary` ones (the HUD's objective) are filled
## ochre; the other tasks' are open rings; `done` ones are a faint tick.
static func draw_objective(ci: CanvasItem, at: Vector2, primary: bool, done: bool, s: float = 1.0) -> void:
	if done:
		ci.draw_circle(at, 6.5 * s, Color(HALO, 0.6), true, -1.0, true)
		ci.draw_circle(at, 5.0 * s, Color(UIStyle.INK, 0.45), false, 1.4 * s, true)
		ci.draw_line(at + Vector2(-2.6, 0.2) * s, at + Vector2(-0.6, 2.2) * s, Color(UIStyle.INK, 0.6), 1.6 * s, true)
		ci.draw_line(at + Vector2(-0.6, 2.2) * s, at + Vector2(3.0, -2.4) * s, Color(UIStyle.INK, 0.6), 1.6 * s, true)
		return
	if primary:
		ci.draw_circle(at, 10.0 * s, HALO, true, -1.0, true)
		ci.draw_circle(at, 7.5 * s, UIStyle.INK, true, -1.0, true)
		ci.draw_circle(at, 6.0 * s, OBJECTIVE, true, -1.0, true)
		ci.draw_circle(at, 2.2 * s, UIStyle.INK, true, -1.0, true)
	else:
		ci.draw_circle(at, 8.0 * s, Color(HALO, 0.85), true, -1.0, true)
		ci.draw_circle(at, 5.2 * s, OBJECTIVE_DEEP, false, 2.4 * s, true)


## A pin on a view's rim pointing along `direction` (radians, 0 = right,
## clockwise on screen) toward an objective out of sight.
static func draw_rim_pin(ci: CanvasItem, at: Vector2, direction: float, primary: bool, s: float = 1.0) -> void:
	_build()
	var k := s if primary else s * 0.8
	ci.draw_set_transform(at, direction, Vector2(k, k))
	ci.draw_colored_polygon(_pin_halo, HALO if primary else Color(HALO, 0.85))
	ci.draw_colored_polygon(_pin, UIStyle.INK if primary else OBJECTIVE_DEEP)
	ci.draw_colored_polygon(_pin_fill, OBJECTIVE if primary else HALO)
	if primary:
		ci.draw_circle(Vector2.ZERO, 2.0, UIStyle.INK, true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)


## A parked quad seen from above, nose along `yaw` (the quad's own yaw:
## radians, 0 facing north).
static func draw_quad(ci: CanvasItem, at: Vector2, yaw: float, s: float = 1.0) -> void:
	ci.draw_set_transform(at, -yaw, Vector2(s, s))
	ci.draw_rect(Rect2(-8.5, -11.5, 17.0, 23.0), HALO)
	for x: float in [-6.0, 6.0]:
		for y: float in [-6.5, 6.5]:
			ci.draw_rect(Rect2(x - 2.0, y - 3.0, 4.0, 6.0), UIStyle.INK)
	ci.draw_rect(Rect2(-4.0, -9.0, 8.0, 18.0), UIStyle.RUST)
	ci.draw_rect(Rect2(-2.5, -2.0, 5.0, 6.0), UIStyle.INK)
	ci.draw_set_transform(Vector2.ZERO)


## A parked quad out of sight: a round tag on the view's rim with a tiny
## quad in it and a notch pointing along `direction` (radians, 0 = right).
static func draw_quad_pin(ci: CanvasItem, at: Vector2, direction: float, s: float = 1.0) -> void:
	var tip := at + Vector2.from_angle(direction) * 10.5 * s
	var side := Vector2.from_angle(direction + PI * 0.5) * 4.5 * s
	var notch := at + Vector2.from_angle(direction) * 6.0 * s
	ci.draw_colored_polygon(PackedVector2Array([notch + side, tip, notch - side]), UIStyle.INK)
	ci.draw_circle(at, 8.5 * s, HALO, true, -1.0, true)
	ci.draw_circle(at, 8.5 * s, UIStyle.INK, false, 1.3 * s, true)
	ci.draw_rect(Rect2(at + Vector2(-3.0, -4.5) * s, Vector2(6.0, 9.0) * s), UIStyle.RUST)
	for x: float in [-4.2, 4.2]:
		for y: float in [-2.6, 2.6]:
			ci.draw_rect(Rect2(at + Vector2(x - 1.2, y - 1.6) * s, Vector2(2.4, 3.2) * s), UIStyle.INK)


## Every quad standing parked (nobody on it).
static func parked_quads(tree: SceneTree) -> Array[Quad]:
	var out: Array[Quad] = []
	for node in tree.get_nodes_in_group(&"quad"):
		var quad := node as Quad
		if quad and not quad.ridden and not quad.is_queued_for_deletion() and quad.is_inside_tree():
			out.append(quad)
	return out


## Text in ink with a paper halo, centered on `at`.
static func draw_label(ci: CanvasItem, font: Font, at: Vector2, text: String, size: int, color: Color = UIStyle.INK) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var base := at + Vector2(-w * 0.5, size * 0.36)
	ci.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, HALO)
	ci.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## A label for a rim pin, set in from it toward the middle so it clears the
## pin whichever edge it is on. `direction` points from the middle to the pin.
static func draw_pin_label(ci: CanvasItem, font: Font, pin: Vector2, direction: Vector2, text: String, size: int) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var reach := 15.0 + absf(direction.x) * w * 0.5 + absf(direction.y) * size * 0.6
	draw_label(ci, font, pin - direction * reach, text, size)


## The point where a ray from `center` along `direction` leaves `rect` shrunk
## by `inset`.
static func rim_point(rect: Rect2, center: Vector2, direction: Vector2, inset: float) -> Vector2:
	var half := rect.size * 0.5 - Vector2(inset, inset)
	var mid := rect.get_center()
	var from := center - mid
	var t := INF
	if absf(direction.x) > 0.0001:
		t = minf(t, ((half.x if direction.x > 0.0 else -half.x) - from.x) / direction.x)
	if absf(direction.y) > 0.0001:
		t = minf(t, ((half.y if direction.y > 0.0 else -half.y) - from.y) / direction.y)
	if t == INF:
		return center
	return center + direction * maxf(t, 0.0)


static func _build() -> void:
	if not _arrow.is_empty():
		return
	# Arrow pointing up (north) at heading 0.
	_arrow = PackedVector2Array([Vector2(0, -12), Vector2(7.5, 7), Vector2(0, 3.5), Vector2(-7.5, 7)])
	_arrow_outline = _arrow.duplicate()
	_arrow_outline.append(_arrow[0])
	_cone = PackedVector2Array([Vector2.ZERO])
	for i in 7:
		var a := deg_to_rad(-90.0 - 24.0 + 8.0 * i)
		_cone.append(Vector2(cos(a), sin(a)) * 44.0)
	# Pin pointing right: a disc with a point on its outer side.
	_pin = _teardrop(7.6, 15.0)
	_pin_halo = _teardrop(9.8, 17.6)
	_pin_fill = _teardrop(6.0, 12.6)


static func _teardrop(radius: float, tip: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(tip, 0)])
	# Start the arc where the edge from the tip touches the disc.
	var start := rad_to_deg(acos(radius / tip))
	var steps := 14
	for i in steps + 1:
		var a := deg_to_rad(start + (360.0 - 2.0 * start) * float(i) / float(steps))
		points.append(Vector2(cos(a), sin(a)) * radius)
	return points
