extends Control
## A small line-drawn icon for one of Cal's items (docs/content-format.md
## "Items"), in ink on paper, about 32x32 base units.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")

const NAMES: Dictionary[String, String] = {
	"radio": "Radio", "map": "Map", "compass": "Compass", "telemetry": "Telemetry receiver",
	"camera": "Camera", "bear_spray": "Bear spray", "headlamp": "Headlamp",
	"first_aid_kit": "First aid kit", "sample_kit": "Sample kit", "air_horn": "Air horn",
	"satellite_messenger": "Satellite messenger", "food_bag": "Food bag",
	"trail_cameras": "Trail cameras",
}

@export var item_id: String = "":
	set(value):
		item_id = value
		queue_redraw()
@export var ink: Color = UIStyle.INK
@export var accent: Color = UIStyle.RUST


static func display_name(id: String) -> String:
	return NAMES.get(id, id.capitalize())


## The name with how many are left, for an item given with a count
## ("Trail cameras ×3"); `count` 0 means the item has no count.
static func display_name_with_count(id: String, count: int) -> String:
	return display_name(id) if count <= 0 else "%s ×%d" % [display_name(id), count]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(32, 32)


func _draw() -> void:
	var s := minf(size.x, size.y) / 32.0
	draw_set_transform((size - Vector2(32, 32) * s) * 0.5, 0.0, Vector2(s, s))
	var w := 1.8
	match item_id:
		"food_bag":
			var sack := PackedVector2Array([Vector2(13, 9), Vector2(8, 14), Vector2(7, 22), Vector2(9, 28),
				Vector2(23, 28), Vector2(25, 22), Vector2(24, 14), Vector2(19, 9)])
			draw_colored_polygon(sack, accent.lerp(UIStyle.PARCHMENT, 0.55))
			sack.append(sack[0])
			draw_polyline(sack, ink, w, true)
			draw_polyline(PackedVector2Array([Vector2(13, 9), Vector2(14, 5), Vector2(16, 4), Vector2(18, 5), Vector2(19, 9)]), ink, w, true)
			draw_line(Vector2(12.5, 9), Vector2(19.5, 9), ink, w + 0.6, true)
			draw_polyline(PackedVector2Array([Vector2(18, 9), Vector2(22, 12), Vector2(23, 16)]), ink, 1.2, true)
			draw_rect(Rect2(12, 17, 8, 5), UIStyle.PARCHMENT, true)
			_rect(Rect2(12, 17, 8, 5), 1.2)
		"radio":
			draw_line(Vector2(20, 4), Vector2(20, 11), ink, w, true)
			draw_circle(Vector2(20, 4), 1.4, ink, true, -1.0, true)
			_rect(Rect2(10, 10, 13, 19), w)
			for y: float in [14.0, 17.0, 20.0]:
				draw_line(Vector2(13, y), Vector2(20, y), ink, 1.2, true)
			draw_circle(Vector2(16.5, 25), 1.6, accent, true, -1.0, true)
		"map":
			var pts := PackedVector2Array([Vector2(4, 8), Vector2(12, 5), Vector2(20, 8), Vector2(28, 5),
				Vector2(28, 24), Vector2(20, 27), Vector2(12, 24), Vector2(4, 27), Vector2(4, 8)])
			draw_polyline(pts, ink, w, true)
			draw_line(Vector2(12, 5), Vector2(12, 24), ink, 1.2, true)
			draw_line(Vector2(20, 8), Vector2(20, 27), ink, 1.2, true)
			_dashes(PackedVector2Array([Vector2(7, 22), Vector2(11, 16), Vector2(17, 18), Vector2(21, 12), Vector2(25, 10)]))
			_cross(Vector2(25, 10), 2.2)
		"compass":
			draw_circle(Vector2(16, 16), 11.5, ink, false, w, true)
			draw_colored_polygon(PackedVector2Array([Vector2(16, 6.5), Vector2(19, 16), Vector2(13, 16)]), accent)
			draw_colored_polygon(PackedVector2Array([Vector2(16, 25.5), Vector2(19, 16), Vector2(13, 16)]), ink)
			draw_circle(Vector2(16, 16), 1.3, UIStyle.PARCHMENT, true, -1.0, true)
		"telemetry":
			draw_line(Vector2(4, 16), Vector2(28, 16), ink, w, true)
			for x: float in [8.0, 15.0, 22.0]:
				var half := 9.0 - (x - 8.0) * 0.25
				draw_line(Vector2(x, 16 - half), Vector2(x, 16 + half), ink, w, true)
			draw_line(Vector2(14, 16), Vector2(11, 28), ink, w + 0.8, true)
			_arc(Vector2(28, 16), 3.5, -0.9, 0.9)
		"camera":
			_rect(Rect2(4, 10, 24, 16), w)
			draw_polyline(PackedVector2Array([Vector2(10, 10), Vector2(12, 6), Vector2(19, 6), Vector2(21, 10)]), ink, w, true)
			draw_circle(Vector2(16, 18), 5.0, ink, false, w, true)
			draw_circle(Vector2(16, 18), 2.0, accent, true, -1.0, true)
			draw_circle(Vector2(24.5, 13.5), 1.1, ink, true, -1.0, true)
		"bear_spray":
			_rect(Rect2(11, 9, 10, 20), w)
			draw_rect(Rect2(11, 15, 10, 6), accent, true)
			_rect(Rect2(12.5, 5, 7, 4), w)
			draw_line(Vector2(19.5, 6.5), Vector2(24, 6.5), ink, w, true)
		"headlamp":
			_arc(Vector2(16, 20), 11, PI * 1.05, PI * 1.95)
			draw_circle(Vector2(16, 12), 5.0, ink, false, w, true)
			draw_circle(Vector2(16, 12), 2.2, UIStyle.OCHRE, true, -1.0, true)
			for a: float in [-0.5, 0.0, 0.5]:
				var d := Vector2(sin(a), -cos(a))
				draw_line(Vector2(16, 12) + d * 7.5, Vector2(16, 12) + d * 11.0, accent, 1.4, true)
		"first_aid_kit":
			_rect(Rect2(4, 9, 24, 18), w)
			draw_polyline(PackedVector2Array([Vector2(12, 9), Vector2(12, 6), Vector2(20, 6), Vector2(20, 9)]), ink, w, true)
			draw_rect(Rect2(14.5, 12, 3, 12), accent, true)
			draw_rect(Rect2(10, 16.5, 12, 3), accent, true)
		"sample_kit":
			draw_polyline(PackedVector2Array([Vector2(5, 10), Vector2(5, 28), Vector2(19, 28), Vector2(19, 10)]), ink, w, true)
			draw_line(Vector2(4, 10), Vector2(20, 10), ink, w, true)
			draw_line(Vector2(8, 19), Vector2(16, 19), ink, 1.2, true)
			draw_line(Vector2(8, 22.5), Vector2(14, 22.5), ink, 1.2, true)
			_rect(Rect2(22, 6, 5, 20), w)
			draw_rect(Rect2(22.8, 17, 3.4, 8.2), accent, true)
		"air_horn":
			_rect(Rect2(5, 14, 9, 14), w)
			_rect(Rect2(7, 10, 5, 4), w)
			draw_polyline(PackedVector2Array([Vector2(12, 11), Vector2(17, 11), Vector2(28, 5), Vector2(28, 17),
				Vector2(17, 13)]), ink, w, true)
			draw_rect(Rect2(5.8, 19, 7.4, 4), accent, true)
		"trail_cameras":
			# A second camera behind the first: Cal carries several.
			draw_polyline(PackedVector2Array([Vector2(12, 9), Vector2(12, 5), Vector2(26, 5), Vector2(26, 24),
				Vector2(20, 24)]), ink, w, true)
			draw_circle(Vector2(23, 10), 1.6, ink, false, 1.2, true)
			var body := Rect2(6, 9, 14, 19)
			draw_rect(body, UIStyle.PARCHMENT, true)
			draw_circle(Vector2(9, 24.5), 1.8, Color(UIStyle.FOREST, 0.5), true, -1.0, true)
			draw_circle(Vector2(17, 11.5), 1.5, Color(UIStyle.FOREST, 0.5), true, -1.0, true)
			_rect(body, w)
			draw_circle(Vector2(13, 15), 3.2, ink, false, w, true)
			draw_circle(Vector2(13, 15), 1.3, accent, true, -1.0, true)
			draw_rect(Rect2(10, 20.5, 6, 3.5), Color(ink, 0.65), true)
			# The strap that goes round the tree or stake.
			draw_line(Vector2(2.5, 12), Vector2(6, 12), ink, w, true)
			draw_line(Vector2(2.5, 18), Vector2(6, 18), ink, w, true)
			draw_line(Vector2(2.5, 12), Vector2(2.5, 18), ink, 1.2, true)
		"satellite_messenger":
			_rect(Rect2(8, 9, 16, 20), w)
			draw_rect(Rect2(11, 12, 10, 7), Color(UIStyle.FOREST, 0.55), true)
			draw_line(Vector2(19, 9), Vector2(19, 3), ink, w + 0.6, true)
			draw_circle(Vector2(13, 24), 1.4, accent, true, -1.0, true)
			draw_circle(Vector2(19, 24), 1.4, ink, true, -1.0, true)
		_:
			draw_circle(Vector2(16, 16), 9.0, ink, false, w, true)
	draw_set_transform(Vector2.ZERO)


func _rect(r: Rect2, w: float) -> void:
	draw_rect(r, ink, false, w, true)


func _arc(center: Vector2, radius: float, from: float, to: float) -> void:
	draw_arc(center, radius, from, to, 16, ink, 1.8, true)


func _cross(at: Vector2, r: float) -> void:
	draw_line(at - Vector2(r, r), at + Vector2(r, r), accent, 1.8, true)
	draw_line(at + Vector2(-r, r), at + Vector2(r, -r), accent, 1.8, true)


func _dashes(points: PackedVector2Array) -> void:
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		draw_line(a, a.lerp(b, 0.6), accent, 1.3, true)
