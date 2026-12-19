extends Control
## The handheld camera's viewfinder: framing corners, a center cross, a
## battery gauge and the frame counter (photos in the notebook).

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const LINE := Color(1.0, 0.98, 0.94, 0.85)

var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UIStyle.sans(600)
	Notebook.photo_added.connect(func(_photo: Dictionary) -> void: queue_redraw())
	resized.connect(queue_redraw)
	visible = false


func _draw() -> void:
	var w := size.x
	var h := size.y
	var frame := Rect2(Vector2(w, h) * 0.5 - Vector2(h * 0.78, h * 0.42), Vector2(h * 1.56, h * 0.84))
	frame.position.x = maxf(frame.position.x, 40.0)
	frame.size.x = minf(frame.size.x, w - 80.0)
	# Soft darkening outside the frame.
	var dim := Color(0, 0, 0, 0.28)
	draw_rect(Rect2(0, 0, w, frame.position.y), dim)
	draw_rect(Rect2(0, frame.end.y, w, h - frame.end.y), dim)
	draw_rect(Rect2(0, frame.position.y, frame.position.x, frame.size.y), dim)
	draw_rect(Rect2(frame.end.x, frame.position.y, w - frame.end.x, frame.size.y), dim)
	# Corners.
	var arm := 34.0
	var t := 2.5
	for corner: Vector2 in [frame.position, Vector2(frame.end.x, frame.position.y), frame.end,
			Vector2(frame.position.x, frame.end.y)]:
		var sx := 1.0 if corner.x < w * 0.5 else -1.0
		var sy := 1.0 if corner.y < h * 0.5 else -1.0
		draw_line(corner, corner + Vector2(arm * sx, 0), LINE, t, true)
		draw_line(corner, corner + Vector2(0, arm * sy), LINE, t, true)
	# Center cross and focus ring.
	var c := Vector2(w, h) * 0.5
	draw_line(c - Vector2(14, 0), c - Vector2(5, 0), LINE, 1.5, true)
	draw_line(c + Vector2(5, 0), c + Vector2(14, 0), LINE, 1.5, true)
	draw_line(c - Vector2(0, 14), c - Vector2(0, 5), LINE, 1.5, true)
	draw_line(c + Vector2(0, 5), c + Vector2(0, 14), LINE, 1.5, true)
	draw_arc(c, 46.0, 0.0, TAU, 64, Color(LINE, 0.25), 1.0, true)
	# Battery, bottom left inside the frame.
	var b := frame.position + Vector2(18, frame.size.y - 34)
	draw_rect(Rect2(b, Vector2(30, 14)), LINE, false, 1.5, true)
	draw_rect(Rect2(b + Vector2(30, 4), Vector2(3, 6)), LINE, true)
	for i in 3:
		draw_rect(Rect2(b + Vector2(3 + i * 8.5, 3), Vector2(6.5, 8)), LINE, true)
	# Frame counter, bottom right.
	var counter := "%03d" % (Notebook.photos.size() + 1)
	var font_size := 15
	var text_w := _font.get_string_size(counter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p := Vector2(frame.end.x - 18 - text_w, frame.end.y - 22)
	draw_string(_font, p + Vector2(0, 1), counter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.5))
	draw_string(_font, p, counter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, LINE)
	draw_circle(Vector2(frame.position.x + 24, frame.position.y + 24), 4.0, Color(UIStyle.RUST, 0.9), true, -1.0, true)
