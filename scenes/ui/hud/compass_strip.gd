extends Control
## A compass strip along the top of the screen. Reads the heading from the
## active 3D camera each frame while visible (degrees clockwise from north,
## north being -z).

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
## Degrees shown either side of the heading.
const SPAN := 75.0
const CARDINALS: Dictionary[int, String] = {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}

## Current heading, 0..360.
var heading: float = 0.0
var _font: Font
var _bold: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UIStyle.sans(500)
	_bold = UIStyle.sans(700)
	visible = false


## Heading of a camera basis: degrees clockwise from north (-z) toward east (+x).
static func heading_of(basis: Basis) -> float:
	var forward := -basis.z
	return fposmod(rad_to_deg(atan2(forward.x, -forward.z)), 360.0)


func _process(_delta: float) -> void:
	if not visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		heading = heading_of(camera.global_basis)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var mid := w * 0.5
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.07, 0.05, 0.38)
	bg.set_corner_radius_all(int(h * 0.5))
	bg.anti_aliasing = true
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	var px_per_deg := w / (SPAN * 2.0)
	var first := ceili((heading - SPAN) / 5.0) * 5
	var d := first
	while d <= heading + SPAN:
		var x := mid + (d - heading) * px_per_deg
		var fade := clampf(1.0 - absf(d - heading) / SPAN, 0.0, 1.0)
		fade = smoothstep(0.0, 0.45, fade)
		var deg := posmod(d, 360)
		var col := Color(UIStyle.CREAM, 0.85 * fade)
		if CARDINALS.has(deg):
			var text: String = CARDINALS[deg]
			var is_north := deg == 0
			var f := _bold if text.length() == 1 else _font
			var fs := 16 if text.length() == 1 else 12
			var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var text_col := Color(Color("ff9c6e") if is_north else UIStyle.CREAM, fade)
			draw_string(f, Vector2(x - tw * 0.5, h * 0.5 + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
		elif deg % 15 == 0:
			draw_line(Vector2(x, h * 0.3), Vector2(x, h * 0.7), col, 1.5, true)
		else:
			draw_line(Vector2(x, h * 0.4), Vector2(x, h * 0.6), Color(col, col.a * 0.6), 1.0, true)
		d += 5
	# Center pointer.
	var tri := PackedVector2Array([Vector2(mid - 6, h + 7), Vector2(mid + 6, h + 7), Vector2(mid, h + 1)])
	draw_colored_polygon(tri, Color(UIStyle.CREAM, 0.95))
	var readout := "%03d°" % roundi(heading)
	readout = readout.replace("360", "000")
	var rw := _font.get_string_size(readout, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(_font, Vector2(mid - rw * 0.5 + 1, h + 21), readout, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.5))
	draw_string(_font, Vector2(mid - rw * 0.5, h + 20), readout, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(UIStyle.CREAM, 0.85))
