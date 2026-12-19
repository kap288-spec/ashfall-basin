extends TextureRect
## A dark red vignette around the screen edges whose strength follows how
## hurt Cal is (0..1), with a slow pulse when it is strong.

var amount: float = 0.0
var _shown: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_mode = TextureRect.STRETCH_SCALE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.58, 0.86, 1.0])
	gradient.colors = PackedColorArray([Color(0.45, 0.02, 0.02, 0.0), Color(0.45, 0.02, 0.02, 0.0),
		Color(0.42, 0.02, 0.02, 0.55), Color(0.3, 0.0, 0.0, 0.92)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	texture = tex
	modulate.a = 0.0
	visible = false


## Sets the target strength, 0..1.
func set_amount(value: float) -> void:
	amount = clampf(value, 0.0, 1.0)
	if amount > 0.0:
		visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_shown = move_toward(_shown, amount, delta * 1.6)
	var pulse := 1.0 + 0.12 * sin(_time * 3.2) * _shown
	modulate.a = clampf(_shown * pulse, 0.0, 1.0)
	if _shown <= 0.0 and amount <= 0.0:
		visible = false
