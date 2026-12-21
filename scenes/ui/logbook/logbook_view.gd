extends Control
## The reading view for a book on a desk (data/logbook.json): a full-screen
## open hardback over the dimmed game, two facing pages written in their
## writers' hands. It opens on the last written spread. A / D, the arrow keys,
## the mouse's back and forward buttons, the wheel and clicking a page's
## bottom corner turn the pages; E or Esc closes it.

signal closed
## The spread on show changed (index, from 0).
signal spread_changed(index: int)

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const Hand := preload("res://scenes/ui/logbook/hand.gd")
const LogbookPage := preload("res://scenes/ui/logbook/logbook_page.gd")

## The boards' cloth, the red spine and the leather corners (matching the
## logbook prop on the cabin desk).
const CLOTH := Color("2f4f3e")
const SPINE := Color("8a2e26")
const LEATHER := Color("5a2a20")
const RIBBON := Color("a8322a")
## How far the boards stand out around the pages.
const BOARD := 14.0
## Size of a page corner that turns the page when clicked.
const CORNER := 84.0
const FLIP_SECONDS := 0.34

var book_id: String = ""
var data: Dictionary = {}
var pages: Array = []
var hands: Dictionary = {}
## The spread on show: pages 2 * spread and 2 * spread + 1.
var spread: int = 0

var _dim: ColorRect
var _book: Control
var _left: LogbookPage
var _right: LogbookPage
var _overlay: Control
var _footer: Label
## -1 / 1 while the mouse is over the left / right turning corner.
var _hover: int = 0
## 0..1 while a page is turning, and which way (1 forward, -1 back).
var _flip: float = 0.0
var _flip_dir: int = 1
var _flip_tween: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dim = ColorRect.new()
	_dim.color = Color(0.05, 0.04, 0.03, 0.68)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_book = Control.new()
	_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.draw.connect(_draw_book)
	add_child(_book)
	_left = LogbookPage.new()
	_left.name = "LeftPage"
	_book.add_child(_left)
	_right = LogbookPage.new()
	_right.name = "RightPage"
	_book.add_child(_right)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_book.add_child(_overlay)
	_footer = UIStyle.label("", UIStyle.over_game(12, Color(UIStyle.CREAM, 0.72), 500))
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_footer)
	resized.connect(_layout)
	visible = false


func is_open() -> bool:
	return visible


## Opens a book (an id from Content.BOOKS) on its last written spread.
func open(id: String = "logbook") -> void:
	var was_open := visible
	_load(id)
	if pages.is_empty():
		push_warning("LogbookView: book '%s' has no pages" % id)
		return
	visible = true
	_hover = 0
	_layout()
	_show_spread(last_written_spread())
	if not was_open:
		AudioDirector.play_sfx("sfx/paper_page_01", -8.0, 0.85)
		modulate.a = 0.0
		var tween := create_tween().set_parallel(true)
		tween.tween_property(self, "modulate:a", 1.0, 0.2)
		_book.position.y += 20.0
		tween.tween_property(_book, "position:y", _book.position.y - 20.0, 0.3) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not visible:
		return
	if _flip_tween and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip = 0.0
	visible = false
	_hover = 0
	closed.emit()


func spread_count() -> int:
	return int(ceil(pages.size() / 2.0))


## The spread holding the last page anything is written on.
func last_written_spread() -> int:
	for i in range(pages.size() - 1, -1, -1):
		if not ((pages[i] as Dictionary).get("entries", []) as Array).is_empty():
			return int(i / 2.0)
	return 0


## The page dictionaries on a spread: [left, right] (either may be {}).
func spread_pages(index: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i: int in [index * 2, index * 2 + 1]:
		result.append(pages[i] if i >= 0 and i < pages.size() else {})
	return result


## The page controls on show (for tests): [left, right].
func page_views() -> Array[Control]:
	var result: Array[Control] = [_left, _right]
	return result


## Turns to the next spread; false if this is the last.
func next_spread() -> bool:
	return _turn(1)


## Turns back a spread; false if this is the first.
func previous_spread() -> bool:
	return _turn(-1)


func _turn(direction: int) -> bool:
	var to := spread + direction
	if not visible or to < 0 or to >= spread_count():
		return false
	_show_spread(to)
	AudioDirector.play_sfx("sfx/paper_page_0%d" % (1 + to % 2), -9.0, randf_range(0.94, 1.06))
	_flip_dir = direction
	if _flip_tween and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = create_tween()
	_flip_tween.tween_method(_set_flip, 1.0, 0.0, FLIP_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return true


func _set_flip(value: float) -> void:
	_flip = value
	_overlay.queue_redraw()


func _load(id: String) -> void:
	if id == book_id and not data.is_empty():
		return
	book_id = id
	data = Content.book(id)
	pages = data.get("pages", [])
	hands.clear()
	var hand_data: Dictionary = data.get("hands", {})
	for hand_id: String in hand_data:
		hands[hand_id] = Hand.new(hand_id, hand_data[hand_id])


func _show_spread(index: int) -> void:
	spread = clampi(index, 0, maxi(spread_count() - 1, 0))
	var columns: Dictionary = data.get("columns", {})
	var both := spread_pages(spread)
	var views: Array[LogbookPage] = [_left, _right]
	for k in 2:
		var page_index := spread * 2 + k
		views[k].show_page(both[k], hands, _page_number(page_index), -1 if k == 0 else 1, columns, page_index + 1)
		views[k].visible = not both[k].is_empty()
	_update_footer()
	_book.queue_redraw()
	_overlay.queue_redraw()
	spread_changed.emit(spread)


## Ruled pages are numbered from 1; the endpaper has no number.
func _page_number(page_index: int) -> int:
	var n := 0
	for i in mini(page_index + 1, pages.size()):
		if str((pages[i] as Dictionary).get("kind", "")) != "endpaper":
			n += 1
	if page_index >= pages.size() or str((pages[page_index] as Dictionary).get("kind", "")) == "endpaper":
		return 0
	return n


func _update_footer() -> void:
	var numbers: Array[String] = []
	for i: int in [spread * 2, spread * 2 + 1]:
		var n := _page_number(i)
		if n > 0:
			numbers.append(str(n))
	var where := "–".join(numbers) if not numbers.is_empty() else "cover"
	var back := "‹  A" if spread > 0 else "     "
	var on := "D  ›" if spread < spread_count() - 1 else "     "
	_footer.text = "%s      %s      %s              E or Esc  close" % [back, where, on]


# --- Input ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		get_viewport().set_input_as_handled()
		previous_spread()
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		get_viewport().set_input_as_handled()
		next_spread()


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion:
		_set_hover(_corner_at(motion.position))
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	match click.button_index:
		MOUSE_BUTTON_LEFT:
			var corner := _corner_at(click.position)
			if corner != 0:
				_turn(corner)
				_set_hover(_corner_at(click.position))
		MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_WHEEL_UP:
			previous_spread()
		MOUSE_BUTTON_XBUTTON2, MOUSE_BUTTON_WHEEL_DOWN:
			next_spread()
	accept_event()


## -1 / 1 if `at` (in this control) is on the left / right page's bottom
## corner and the page can turn that way, else 0.
func _corner_at(at: Vector2) -> int:
	var local := at - _book.position
	var pages_rect := _pages_rect()
	if local.y < pages_rect.end.y - CORNER or local.y > pages_rect.end.y + BOARD:
		return 0
	if spread > 0 and local.x >= pages_rect.position.x - BOARD and local.x <= pages_rect.position.x + CORNER:
		return -1
	if spread < spread_count() - 1 and local.x <= pages_rect.end.x + BOARD and local.x >= pages_rect.end.x - CORNER:
		return 1
	return 0


## Where clicking turns to the previous (-1) or next (1) spread, in this control.
func corner_point(direction: int) -> Vector2:
	var r := _pages_rect()
	var p := Vector2(r.position.x + 20.0, r.end.y - 20.0) if direction < 0 else Vector2(r.end.x - 20.0, r.end.y - 20.0)
	return _book.position + p


func _set_hover(corner: int) -> void:
	if corner == _hover:
		return
	_hover = corner
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if corner != 0 else Control.CURSOR_ARROW
	_overlay.queue_redraw()


# --- Layout and drawing ----------------------------------------------------------------

func _layout() -> void:
	var area := size
	var h := clampf(area.y - 104.0, 320.0, 640.0)
	var w := minf(area.x - 90.0, h * 1.76)
	_book.size = Vector2(w, h)
	_book.position = Vector2((area.x - w) * 0.5, (area.y - h) * 0.5 - 12.0)
	var r := _pages_rect()
	var half := r.size.x * 0.5
	_left.position = r.position
	_left.size = Vector2(half, r.size.y)
	_right.position = r.position + Vector2(half, 0.0)
	_right.size = Vector2(half, r.size.y)
	_overlay.position = Vector2.ZERO
	_overlay.size = _book.size
	_footer.size = Vector2(area.x, 20.0)
	_footer.position = Vector2(0.0, _book.position.y + h + 26.0)
	_book.queue_redraw()


## The paper block inside the boards, in the book's space.
func _pages_rect() -> Rect2:
	return Rect2(BOARD, BOARD, _book.size.x - BOARD * 2.0, _book.size.y - BOARD * 2.0)


func _draw_book() -> void:
	var w := _book.size.x
	var h := _book.size.y
	# The open boards with a soft shadow under them.
	var board := StyleBoxFlat.new()
	board.bg_color = CLOTH
	board.set_corner_radius_all(5)
	board.shadow_color = Color(0, 0, 0, 0.5)
	board.shadow_size = 26
	board.shadow_offset = Vector2(0, 10)
	board.anti_aliasing = true
	_book.draw_style_box(board, Rect2(0, 0, w, h))
	# Cloth weave.
	for y in range(2, int(h) - 2, 3):
		_book.draw_line(Vector2(3, y), Vector2(w - 3, y), Color(1, 1, 1, 0.025), 1.0)
	for x in range(2, int(w) - 2, 3):
		_book.draw_line(Vector2(x, 3), Vector2(x, h - 3), Color(0, 0, 0, 0.04), 1.0)
	# Rubbed, paler cloth along the board edges.
	_book.draw_rect(Rect2(0, 0, w, h), Color(0.8, 0.85, 0.75, 0.08), false, 3.0)
	# The red spine showing between the boards above and below the pages.
	var mid := w * 0.5
	_book.draw_rect(Rect2(mid - 9.0, 0.0, 18.0, h), SPINE)
	_book.draw_line(Vector2(mid - 9.0, 0), Vector2(mid - 9.0, h), Color(0, 0, 0, 0.35), 1.0)
	_book.draw_line(Vector2(mid + 9.0, 0), Vector2(mid + 9.0, h), Color(0, 0, 0, 0.35), 1.0)
	# Leather corners, worn at the tips.
	for corner: Vector2 in [Vector2(0, 0), Vector2(w, 0), Vector2(0, h), Vector2(w, h)]:
		var sx := 1.0 if corner.x == 0.0 else -1.0
		var sy := 1.0 if corner.y == 0.0 else -1.0
		var size_c := 34.0
		var tri := PackedVector2Array([corner, corner + Vector2(size_c * sx, 0), corner + Vector2(0, size_c * sy)])
		_book.draw_colored_polygon(tri, LEATHER)
		_book.draw_line(corner + Vector2(size_c * sx, 0), corner + Vector2(0, size_c * sy), Color(0, 0, 0, 0.3), 1.2, true)
		_book.draw_circle(corner + Vector2(5 * sx, 5 * sy), 5.0, Color(0.75, 0.6, 0.45, 0.25))
	# The page block: the edges of the pages read so far stacked under the
	# left page, those still to come under the right.
	var r := _pages_rect()
	var count := maxi(spread_count() - 1, 1)
	var read := float(spread) / count
	var left_n := 1 + int(round(read * 5.0))
	var right_n := 1 + int(round((1.0 - read) * 5.0))
	for i in range(left_n, 0, -1):
		_book.draw_rect(Rect2(r.position + Vector2(-i * 1.3, i * 1.1), Vector2(r.size.x * 0.5, r.size.y)),
			Color("d9ccab").darkened(0.04 * i))
	for i in range(right_n, 0, -1):
		_book.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.5 + i * 1.3, i * 1.1), Vector2(r.size.x * 0.5, r.size.y)),
			Color("d9ccab").darkened(0.04 * i))
	# A blank backing in case a page is missing on this spread.
	_book.draw_rect(r, LogbookPage.PAPER.darkened(0.02))


func _draw_overlay() -> void:
	var r := _pages_rect()
	var mid := r.position.x + r.size.x * 0.5
	# The binding's crease down the middle.
	_overlay.draw_line(Vector2(mid, r.position.y), Vector2(mid, r.end.y), Color(0.2, 0.13, 0.06, 0.5), 1.2)
	# The red ribbon marker lying in the gutter, its cut end hanging out below.
	var rx := mid + 2.0
	var ribbon := PackedVector2Array([Vector2(rx, r.position.y + 2.0), Vector2(rx + 9.0, r.position.y + 2.0),
		Vector2(rx + 12.0, r.end.y + 26.0), Vector2(rx + 7.5, r.end.y + 20.0), Vector2(rx + 3.0, r.end.y + 27.0)])
	_overlay.draw_colored_polygon(ribbon, Color(RIBBON, 0.95))
	_overlay.draw_line(Vector2(rx + 2.0, r.position.y + 2.0), Vector2(rx + 4.5, r.end.y + 23.0), Color(1, 1, 1, 0.12), 1.0)
	_overlay.draw_line(Vector2(rx + 9.0, r.position.y + 2.0), Vector2(rx + 12.0, r.end.y + 26.0), Color(0, 0, 0, 0.25), 1.0)
	# Turning corners: a small dog-ear that lifts when the mouse is over it.
	if spread > 0:
		_dog_ear(Vector2(r.position.x, r.end.y), -1, 34.0 if _hover == -1 else 15.0)
	if spread < spread_count() - 1:
		_dog_ear(Vector2(r.end.x, r.end.y), 1, 34.0 if _hover == 1 else 15.0)
	if _flip > 0.0:
		_draw_flip(r)


## A lifted page corner at `corner` (bottom-left for side -1, bottom-right for 1).
func _dog_ear(corner: Vector2, side: int, lift: float) -> void:
	var a := corner + Vector2(-side * lift, 0.0)
	var b := corner + Vector2(0.0, -lift)
	var fold := a + b - corner
	# The next page shows where the corner lifted, a shade darker.
	_overlay.draw_colored_polygon(PackedVector2Array([corner, a, b]), LogbookPage.PAPER.darkened(0.07))
	# The flap's soft shadow on the page, then the flap: the back of the
	# page, lighter, shaded toward the fold.
	var inward := (fold - corner).normalized()
	var shadow := PackedVector2Array([a, b, fold + inward * 4.0])
	_overlay.draw_colored_polygon(shadow, Color(0.2, 0.14, 0.05, 0.14))
	_overlay.draw_colored_polygon(PackedVector2Array([a, b, fold]), Color("f5eedc"))
	var mid_fold := (a + b) * 0.5
	_overlay.draw_colored_polygon(PackedVector2Array([a, b, mid_fold + (fold - mid_fold) * 0.35]),
		Color(0.5, 0.38, 0.2, 0.1))
	_overlay.draw_polyline(PackedVector2Array([a, fold, b]), Color(0.35, 0.26, 0.14, 0.3), 1.0, true)
	_overlay.draw_line(a, b, Color(0.35, 0.26, 0.14, 0.4), 1.0, true)


## The sheet turning over the spine as the spread changes.
func _draw_flip(r: Rect2) -> void:
	var mid := r.position.x + r.size.x * 0.5
	var half := r.size.x * 0.5
	# _flip runs 1 -> 0. Going forward the sheet leaves the right page and
	# lands on the left; going back, the other way.
	var t := 1.0 - _flip
	var angle := t * PI
	var reach := cos(angle) * half * _flip_dir
	var lift := sin(angle) * 14.0
	var outer := mid + reach
	var top_outer := Vector2(outer, r.position.y - lift)
	var bottom_outer := Vector2(outer, r.end.y - lift * 0.4)
	var quad := PackedVector2Array([Vector2(mid, r.position.y), top_outer, bottom_outer, Vector2(mid, r.end.y)])
	var light := 0.8 + 0.2 * absf(cos(angle))
	_overlay.draw_colored_polygon(quad, Color(LogbookPage.PAPER.r * light, LogbookPage.PAPER.g * light, LogbookPage.PAPER.b * light))
	# A few ruled lines on the turning sheet, and its shadow on the page below.
	for k in range(1, 22):
		var y := r.position.y + LogbookPage.HEADER + k * LogbookPage.LINE_H
		if y > r.end.y - 10.0:
			break
		var f := (y - r.position.y) / r.size.y
		_overlay.draw_line(Vector2(mid, y), Vector2(outer, y - lift * (1.0 - f * 0.6)), Color(LogbookPage.RULE, 0.25), 1.0)
	_overlay.draw_polyline(PackedVector2Array([top_outer, bottom_outer]), Color(0.3, 0.22, 0.1, 0.35), 1.0)
	var shadow_w := absf(reach) * 0.25 + 6.0
	var dir := signf(reach) if absf(reach) > 0.5 else 1.0
	_overlay.draw_rect(Rect2(minf(outer, outer + dir * shadow_w), r.position.y, shadow_w, r.size.y), Color(0, 0, 0, 0.08 * sin(angle)))
