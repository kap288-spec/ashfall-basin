extends ColorRect
## A full-screen black layer for fades to and from black. Runs while paused.

## A fade reached its end.
signal fade_done

var _tween: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color("0b0a08")
	modulate.a = 0.0
	visible = false


## Fades to `alpha` (1 = black) over `seconds`; emits fade_done at the end,
## always after this call returns so callers can await it.
func fade_to(alpha: float, seconds: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	visible = true
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", alpha, maxf(seconds, 0.0))
	_tween.tween_callback(func() -> void:
		visible = modulate.a > 0.001
		fade_done.emit())


func is_black() -> bool:
	return visible and modulate.a >= 0.999
