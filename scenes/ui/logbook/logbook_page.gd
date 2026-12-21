extends Control
## One page of a book in the reading view: aged ruled paper with a printed
## date column, column headings and page number, wear (foxing, coffee rings,
## water marks), and the entries written on it, each in its writer's hand
## (see hand.gd). A page of kind "endpaper" is the inside of the front cover
## with a pasted label. The page format is in docs/content-format.md, "Books".

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const Hand := preload("res://scenes/ui/logbook/hand.gd")

const PAPER := Color("f1e8d1")
const ENDPAPER := Color("b9b08c")
const RULE := Color(0.34, 0.48, 0.68, 0.4)
const MARGIN_RULE := Color(0.74, 0.27, 0.23, 0.48)
const PRINTED := Color(0.27, 0.35, 0.5, 0.78)
const STAIN := Color(0.46, 0.29, 0.11)
## Page top to the header rule, the ruled line height, and the margins.
const HEADER := 54.0
const LINE_H := 24.0
const BOTTOM := 24.0
const OUTER := 22.0
const GUTTER := 34.0
const DATE_W := 56.0
const TEXT_GAP := 9.0
## How far a baseline sits above its rule.
const BASELINE_UP := 5.0
## Hands are scaled down by these steps until a full page fits.
const FITS: Array[float] = [1.0, 0.94, 0.88, 0.82, 0.76, 0.7]

var page: Dictionary = {}
## Hand id -> hand (hand.gd).
var hands: Dictionary = {}
## The printed page number (0 prints none).
var number: int = 0
## -1 for a left page (gutter on its right), 1 for a right page.
var side: int = 1
## Printed column headings: {"date": ..., "notes": ...}.
var columns: Dictionary = {}
var seed_value: int = 0
## The laid-out entries, in order: {"entry", "hand", "lines", "origin", "date_at"}.
var placed: Array[Dictionary] = []
## How much the hands were scaled down for the page to fit (1 = not at all).
var fit: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_relayout)


## Shows a page from the book data.
func show_page(page_data: Dictionary, book_hands: Dictionary, page_number: int, page_side: int,
		book_columns: Dictionary, page_seed: int) -> void:
	page = page_data
	hands = book_hands
	number = page_number
	side = page_side
	columns = book_columns
	seed_value = page_seed
	_relayout()


func is_endpaper() -> bool:
	return str(page.get("kind", "")) == "endpaper"


## Ruled lines on the page.
func capacity() -> int:
	return int(floor((size.y - HEADER - BOTTOM) / LINE_H))


## The writing area's left edge, the date rule and the text column.
func _left_edge() -> float:
	return OUTER if side < 0 else GUTTER


func _text_left() -> float:
	return _left_edge() + DATE_W + TEXT_GAP


func _text_right() -> float:
	return size.x - (GUTTER if side < 0 else OUTER)


func _baseline(line: int) -> float:
	return HEADER + (line + 1) * LINE_H - BASELINE_UP


func _relayout() -> void:
	placed.clear()
	fit = 1.0
	if size.x <= 0.0 or page.is_empty():
		queue_redraw()
		return
	if is_endpaper():
		_place_endpaper()
	else:
		for f in FITS:
			fit = f
			if _place_entries() <= capacity():
				break
	queue_redraw()


## Lays the entries on the ruled lines; returns how many lines they take.
func _place_entries() -> int:
	placed.clear()
	var cursor := 0
	var width := _text_right() - _text_left()
	var entries: Array = page.get("entries", [])
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var hand: Hand = hands.get(str(entry.get("hand", "")))
		if hand == null:
			continue
		cursor += int(entry.get("skip", 0))
		var indent := float(entry.get("indent", 0.0))
		var lines := hand.layout(str(entry.get("text", "")), width - maxf(indent, 0.0), fit, seed_value * 31 + i)
		var y := _baseline(cursor) - float(entry.get("lift", 0.0)) * LINE_H
		placed.append({
			"entry": entry, "hand": hand, "lines": lines,
			"origin": Vector2(_text_left() + indent, y),
			"date_at": Vector2(_left_edge() + 5.0, y),
		})
		cursor += maxi(lines.size(), 1)
	return cursor


## On the endpaper the entries go under the pasted label, unruled.
func _place_endpaper() -> void:
	var label := _label_rect()
	var y := label.end.y + 40.0
	var entries: Array = page.get("entries", [])
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var hand: Hand = hands.get(str(entry.get("hand", "")))
		if hand == null:
			continue
		y += float(entry.get("skip", 0)) * LINE_H
		var indent := float(entry.get("indent", 0.0))
		var lines := hand.layout(str(entry.get("text", "")), label.size.x - indent, 1.0, seed_value * 31 + i)
		placed.append({"entry": entry, "hand": hand, "lines": lines,
			"origin": Vector2(label.position.x + indent, y - float(entry.get("lift", 0.0)) * LINE_H),
			"date_at": Vector2(label.position.x - DATE_W, y)})
		y += LINE_H * 1.15 * maxi(lines.size(), 1)


func _label_rect() -> Rect2:
	var w := minf(size.x * 0.62, 330.0)
	return Rect2((size.x - w) * 0.5, size.y * 0.2, w, 150.0)


# --- Drawing -------------------------------------------------------------------------

func _draw() -> void:
	if page.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["page", seed_value])
	if is_endpaper():
		_draw_endpaper(rng)
	else:
		_draw_paper()
		_draw_tone(rng)
		_draw_ruling()
		_draw_foxing(rng, 10)
	_draw_stains(rng)
	_draw_entries()
	_draw_gutter()


func _draw_paper() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	# Yellowed toward the outer edge, the top and the bottom.
	var outer_x := 0.0 if side < 0 else size.x
	for i in 14:
		var a := 0.022 * (14 - i) / 14.0
		var x := outer_x + (i * 2.0 if side < 0 else -(i + 1) * 2.0)
		draw_rect(Rect2(x, 0.0, 2.0, size.y), Color(0.62, 0.46, 0.2, a))
		draw_rect(Rect2(0.0, i * 1.5, size.x, 1.5), Color(0.62, 0.46, 0.2, a * 0.7))
		draw_rect(Rect2(0.0, size.y - (i + 1) * 1.5, size.x, 1.5), Color(0.62, 0.46, 0.2, a * 0.8))


## Paper is never one even colour: a few large, faint patches of tone.
func _draw_tone(rng: RandomNumberGenerator) -> void:
	for i in 5:
		var c := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var r := rng.randf_range(60.0, 160.0)
		for k in 4:
			draw_circle(c, r * (1.0 - k * 0.22), Color(0.6, 0.47, 0.25, 0.012))


func _draw_ruling() -> void:
	var left := _left_edge()
	var right := size.x - (GUTTER if side < 0 else OUTER) + 6.0
	var top_rule := HEADER
	# Ruled lines across the page, the header rule doubled.
	draw_line(Vector2(left - 6.0, top_rule - 3.0), Vector2(right, top_rule - 3.0), RULE, 1.0)
	draw_line(Vector2(left - 6.0, top_rule), Vector2(right, top_rule), Color(RULE, RULE.a * 1.5), 1.4)
	for line in capacity():
		var y := HEADER + (line + 1) * LINE_H
		draw_line(Vector2(left - 6.0, y), Vector2(right, y), RULE, 1.0)
	# The date column's red double rule runs the height of the page.
	var x := left + DATE_W
	draw_line(Vector2(x, 14.0), Vector2(x, size.y - 10.0), MARGIN_RULE, 1.0)
	draw_line(Vector2(x + 3.0, 14.0), Vector2(x + 3.0, size.y - 10.0), MARGIN_RULE, 1.0)
	# Printed headings and the page number.
	var font := UIStyle.sans(600)
	var head_y := HEADER - 12.0
	var date_text := str(columns.get("date", "")).to_upper()
	var notes_text := str(columns.get("notes", "")).to_upper()
	if date_text != "":
		draw_string(font, Vector2(left, head_y), date_text, HORIZONTAL_ALIGNMENT_CENTER, DATE_W, 10, PRINTED)
	if notes_text != "":
		draw_string(font, Vector2(_text_left(), head_y), notes_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PRINTED)
	if number > 0:
		var serif := UIStyle.serif()
		var num := str(number)
		var w := serif.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var nx := (size.x - OUTER - w) if side > 0 else OUTER
		draw_string(serif, Vector2(nx, 26.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PRINTED)


func _draw_endpaper(rng: RandomNumberGenerator) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), ENDPAPER)
	# A fine printed pattern of short strokes, like a cheap patterned endpaper.
	for i in 900:
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var d := Vector2(3.0, -2.0).rotated(rng.randf_range(-0.3, 0.3))
		draw_line(p, p + d, Color(0.35, 0.32, 0.2, 0.09), 1.0)
	# The cover cloth turned in over the board's edges.
	var turn := 12.0
	var cloth := Color("2a4637")
	draw_rect(Rect2(0, 0, size.x, turn), cloth)
	draw_rect(Rect2(0, size.y - turn, size.x, turn), cloth)
	var outer := Rect2(0, 0, turn, size.y) if side < 0 else Rect2(size.x - turn, 0, turn, size.y)
	draw_rect(outer, cloth)
	var inner := Rect2(turn, turn, size.x - turn, size.y - turn * 2.0) if side < 0 \
		else Rect2(0, turn, size.x - turn, size.y - turn * 2.0)
	draw_rect(inner, Color(0, 0, 0, 0.0))
	for i in 4:
		draw_rect(inner.grow(-i), Color(0, 0, 0, 0.05), false, 1.0)
	# The pasted label: cream card, printed double border and lines.
	var label := _label_rect()
	draw_rect(Rect2(label.position + Vector2(3, 4), label.size), Color(0, 0, 0, 0.18))
	draw_rect(label, Color("efe6cc"))
	draw_rect(label.grow(-6.0), PRINTED, false, 1.4)
	draw_rect(label.grow(-9.0), Color(PRINTED, PRINTED.a * 0.6), false, 0.8)
	var lines: Array = page.get("label", [])
	var y := label.position.y + 34.0
	for i in lines.size():
		var text := str(lines[i])
		var last := i == lines.size() - 1 and lines.size() > 1
		var first := i == 0 and lines.size() > 1
		var font := UIStyle.serif(700) if last else (UIStyle.sans(600) if first else UIStyle.serif(400, true))
		var font_size := 26 if last else (11 if first else 15)
		if last:
			y += 12.0
		draw_string(font, Vector2(label.position.x, y), text, HORIZONTAL_ALIGNMENT_CENTER, label.size.x, font_size, PRINTED)
		y += font_size + 12.0
	_draw_foxing(rng, 18)


## Small brown spots of age, more toward the edges.
func _draw_foxing(rng: RandomNumberGenerator, count: int) -> void:
	for i in count:
		var edge := rng.randf() < 0.6
		var x := rng.randf() * size.x
		var y := rng.randf() * size.y
		if edge:
			if rng.randf() < 0.5:
				y = rng.randf_range(0.0, 40.0) if rng.randf() < 0.5 else size.y - rng.randf_range(0.0, 40.0)
			else:
				x = rng.randf_range(0.0, 40.0) if side < 0 else size.x - rng.randf_range(0.0, 40.0)
		var r := rng.randf_range(0.6, 2.1)
		draw_circle(Vector2(x, y), r, Color(STAIN, rng.randf_range(0.05, 0.15)))


## The page's "stains": coffee rings, water marks and heavy foxing.
func _draw_stains(rng: RandomNumberGenerator) -> void:
	for stain: Dictionary in page.get("stains", []):
		var at := Vector2(float(stain.get("x", 0.5)) * size.x, float(stain.get("y", 0.5)) * size.y)
		var scale_by := float(stain.get("size", 1.0))
		match str(stain.get("kind", "")):
			"coffee":
				_coffee_ring(at, 38.0 * scale_by, rng)
			"water":
				_water_mark(at, 70.0 * scale_by, rng)
			"foxing":
				for i in 26:
					var p := at + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 40.0 * scale_by
					draw_circle(p, rng.randf_range(0.6, 2.6), Color(STAIN, rng.randf_range(0.06, 0.2)))


## The ring a wet mug leaves: a dark, uneven rim, a faint wash inside and a
## second partial ring where it was set down again.
func _coffee_ring(c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var tint := Color(0.5, 0.31, 0.12)
	draw_circle(c, r, Color(tint, 0.05))
	var phase := rng.randf() * TAU
	var segments := 72
	for k in segments:
		var a0 := TAU * k / segments
		var a1 := TAU * (k + 1) / segments
		var rr := r + sin(a0 * 3.0 + phase) * r * 0.02 + rng.randf_range(-0.4, 0.4)
		var strength := 0.5 + 0.5 * sin(a0 * 2.0 + phase * 1.7)
		draw_arc(c, rr, a0, a1 + 0.012, 3, Color(tint, 0.1 + 0.2 * strength), 1.2 + 2.2 * strength * rng.randf_range(0.7, 1.0), true)
	draw_arc(c, r + 1.8, 0.0, TAU, 64, Color(tint, 0.12), 0.8, true)
	var c2 := c + Vector2(r * 0.32, -r * 0.18).rotated(phase)
	var start := phase + 0.8
	for k in 30:
		var a0 := start + 3.6 * k / 30.0
		draw_arc(c2, r * 0.97, a0, a0 + 0.13, 3, Color(tint, 0.05 + 0.08 * sin(PI * k / 30.0)), 1.6, true)


## A dried water mark: a faint wash with a darker tide line.
func _water_mark(c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var points := PackedVector2Array()
	var phase := rng.randf() * TAU
	for k in 40:
		var a := TAU * k / 40.0
		var rr := r * (0.78 + 0.16 * sin(a * 3.0 + phase) + 0.08 * sin(a * 7.0 + phase * 2.0))
		points.append(c + Vector2(cos(a), sin(a) * 0.8) * rr)
	draw_colored_polygon(points, Color(0.55, 0.44, 0.26, 0.06))
	points.append(points[0])
	draw_polyline(points, Color(0.48, 0.36, 0.2, 0.16), 1.6, true)


func _draw_entries() -> void:
	for i in placed.size():
		var p := placed[i]
		var hand: Hand = p["hand"]
		var entry: Dictionary = p["entry"]
		var lines: Array[Hand.Line] = []
		lines.assign(p["lines"])
		hand.draw_lines(self, lines, p["origin"], LINE_H, fit, seed_value * 31 + i)
		var date := str(entry.get("date", ""))
		if date != "":
			hand.draw_text(self, date, p["date_at"], fit, seed_value * 31 + i + 500)


## The page curves down into the binding: shade along the gutter.
func _draw_gutter() -> void:
	var gutter_x := size.x if side < 0 else 0.0
	for i in 22:
		var a := 0.2 * pow(1.0 - i / 22.0, 2.2)
		var x := gutter_x - (i + 1) * 1.5 if side < 0 else gutter_x + i * 1.5
		draw_rect(Rect2(x, 0.0, 1.5, size.y), Color(0.28, 0.2, 0.09, a))
