extends Control
## A 1280x720 base canvas scaled to fit the window. Children lay out with
## anchors and containers inside it as if the screen were 1280x720 (wider or
## taller windows just get more room), so the UI keeps its proportions from
## 1280x720 to 2560x1440 and beyond.

const BASE := Vector2(1280.0, 720.0)

## The current scale from base units to window pixels.
var ui_scale: float = 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var window := get_viewport().get_visible_rect().size
	ui_scale = maxf(minf(window.x / BASE.x, window.y / BASE.y), 0.5)
	scale = Vector2(ui_scale, ui_scale)
	position = Vector2.ZERO
	size = window / ui_scale
