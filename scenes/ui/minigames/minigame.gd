extends Control
## Base for the first-aid minigames. Each draws on an 800x360 canvas scaled
## to fit, works through a few steps and emits `completed` at the end. There
## is no way to fail; the host lets the player quit with Esc.

## A new step (or a new instruction within a step) for the host to show.
signal step_changed(index: int, count: int, title: String, instruction: String)
signal completed

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const CANVAS := Vector2(800.0, 360.0)

## Step titles, in order. Subclasses fill this in _init().
var step_titles: Array[String] = []
## The line the host shows when the minigame is done.
var done_text: String = "Done."
var step: int = -1
var instruction: String = ""
## Pointer position in canvas units, and whether the left button is down.
var pointer: Vector2 = Vector2(-100, -100)
var pressing: bool = false
var finished: bool = false
var time: float = 0.0

var _scale: float = 1.0
var _offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_fit)
	_fit()


## Starts at the first step.
func begin() -> void:
	step = -1
	finished = false
	next_step()


## Moves to the next step, or completes after the last one.
func next_step() -> void:
	step += 1
	if step >= step_titles.size():
		finished = true
		completed.emit()
		return
	_enter_step(step)


## Sets the instruction line for the current step.
func instruct(text: String) -> void:
	instruction = text
	step_changed.emit(step, step_titles.size(), step_titles[clampi(step, 0, step_titles.size() - 1)], text)


func to_canvas(p: Vector2) -> Vector2:
	return (p - _offset) / _scale


func _fit() -> void:
	_scale = maxf(minf(size.x / CANVAS.x, size.y / CANVAS.y), 0.01)
	_offset = (size - CANVAS * _scale) * 0.5
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or finished or step < 0:
		return
	time += delta
	_tick(delta)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if finished:
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		pointer = to_canvas(button.position)
		pressing = button.pressed
		if button.pressed:
			_press(pointer)
		else:
			_release(pointer)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		var before := pointer
		pointer = to_canvas(motion.position)
		_move(pointer, pointer - before)
		accept_event()


func _draw() -> void:
	draw_set_transform(_offset, 0.0, Vector2(_scale, _scale))
	_paint()
	draw_set_transform(Vector2.ZERO)


# --- For subclasses --------------------------------------------------------------

func _enter_step(_index: int) -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _press(_at: Vector2) -> void:
	pass


func _release(_at: Vector2) -> void:
	pass


func _move(_at: Vector2, _relative: Vector2) -> void:
	pass


func _paint() -> void:
	pass


# --- Drawing helpers ---------------------------------------------------------------

## A rounded limb from `a` to `b`.
func limb(a: Vector2, b: Vector2, width: float, color: Color, shade: Color) -> void:
	draw_line(a + Vector2(0, width * 0.12), b + Vector2(0, width * 0.12), shade, width, true)
	draw_circle(a + Vector2(0, width * 0.12), width * 0.5, shade, true, -1.0, true)
	draw_circle(b + Vector2(0, width * 0.12), width * 0.5, shade, true, -1.0, true)
	draw_line(a, b, color, width * 0.86, true)
	draw_circle(a, width * 0.43, color, true, -1.0, true)
	draw_circle(b, width * 0.43, color, true, -1.0, true)


func ellipse(center: Vector2, radii: Vector2, color: Color, rotation_rad: float = 0.0) -> void:
	draw_colored_polygon(ellipse_points(center, radii, rotation_rad), color)


static func ellipse_points(center: Vector2, radii: Vector2, rotation_rad: float = 0.0, count: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in count:
		var a := TAU * i / count
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y).rotated(rotation_rad))
	return pts


## A soft-edged blob made of a few overlapping ellipses.
func blob(center: Vector2, radius: float, color: Color, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 5:
		var off := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.3)) * radius
		ellipse(center + off, Vector2(radius * rng.randf_range(0.5, 0.8), radius * rng.randf_range(0.3, 0.5)), color)


## A band of bandage across a limb at x, `height` tall.
func band(x: float, y: float, height: float, color: Color, lean: float = 10.0) -> void:
	var w := 26.0
	var pts := PackedVector2Array([Vector2(x - w * 0.5 + lean, y - height * 0.5), Vector2(x + w * 0.5 + lean, y - height * 0.5),
		Vector2(x + w * 0.5 - lean, y + height * 0.5), Vector2(x - w * 0.5 - lean, y + height * 0.5)])
	draw_colored_polygon(pts, color)
	var shade := color.darkened(0.15)
	draw_line(pts[0].lerp(pts[3], 0.0) + Vector2(4, 0), pts[3] + Vector2(4, 0), shade, 1.0, true)
	draw_line(pts[1] - Vector2(4, 0), pts[2] - Vector2(4, 0), shade, 1.0, true)


## A labeled progress bar.
func meter(rect: Rect2, fraction: float, color: Color, caption: String) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.35)
	bg.set_corner_radius_all(int(rect.size.y * 0.5))
	draw_style_box(bg, rect)
	if fraction > 0.0:
		var fill := bg.duplicate() as StyleBoxFlat
		fill.bg_color = color
		draw_style_box(fill, Rect2(rect.position, Vector2(maxf(rect.size.x * clampf(fraction, 0.0, 1.0), rect.size.y), rect.size.y)))
	if caption != "":
		var font := UIStyle.sans(700)
		draw_string(font, rect.position + Vector2(0, -7), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
			Color(UIStyle.CREAM, 0.85))


## A pulsing ring marking somewhere to click.
func target_ring(at: Vector2, radius: float = 16.0) -> void:
	var pulse := 0.5 + 0.5 * sin(time * 5.0)
	draw_circle(at, radius + pulse * 4.0, Color(UIStyle.OCHRE, 0.25 + 0.2 * pulse), true, -1.0, true)
	draw_circle(at, radius, Color("ffe0a0"), false, 2.5, true)


func text_at(at: Vector2, text: String, size_px: int, color: Color, centered: bool = true) -> void:
	var font := UIStyle.sans(600)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x if centered else 0.0
	draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
