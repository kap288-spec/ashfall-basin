extends Control
## A thin stamina bar under the hotbar. It shows while stamina is being
## spent or refilling, turns rust red when Cal is exhausted, and fades away
## a moment after it is full again.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const BAR_SIZE := Vector2(260, 5)
## Seconds the full bar stays before fading.
const LINGER := 1.2

var _ratio: float = 1.0
var _shown_ratio: float = 1.0
var _exhausted: bool = false
var _alpha: float = 0.0
var _full_for: float = 99.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = BAR_SIZE


## Sets the stamina, 0..1, and whether sprinting is locked out.
func set_stamina(ratio: float, exhausted: bool) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)
	_exhausted = exhausted
	if _ratio < 0.999:
		_full_for = 0.0


func _process(delta: float) -> void:
	_shown_ratio = move_toward(_shown_ratio, _ratio, delta * 1.5)
	if _ratio >= 0.999:
		_full_for += delta
	var target := 0.0 if _full_for > LINGER else 1.0
	_alpha = move_toward(_alpha, target, delta * (4.0 if target > _alpha else 1.5))
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.0:
		return
	var rect := Rect2(Vector2.ZERO, size)
	var back := Color(0.0, 0.0, 0.0, 0.45 * _alpha)
	draw_rect(rect.grow(1.0), back)
	var fill := UIStyle.RUST if _exhausted else UIStyle.CREAM_DIM
	fill.a *= _alpha
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * _shown_ratio, rect.size.y)), fill)
