extends PanelContainer
## The telemetry receiver's readout: an LCD with the collar channel, a signal
## meter and a blinking MORTALITY warning when the collar has gone still.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const LCD := Color("b4c49a")
const LCD_INK := Color("23301f")
const BARS := 12

var collar: String = ""
var strength: float = 0.0
var mortality: bool = false

var _channel: Label
var _meter: Control
var _warning: Label
var _blink: float = 0.0
var _shown_strength: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var casing := UIStyle.box(Color("2d3327"), 12, Color("161a13"), 2, 8)
	casing.shadow_color = Color(0, 0, 0, 0.4)
	casing.shadow_size = 10
	casing.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override(&"panel", casing)
	custom_minimum_size = Vector2(212, 0)

	var screen := PanelContainer.new()
	var lcd := UIStyle.box(LCD, 6, Color("6f7d5c"), 2, 8)
	lcd.content_margin_top = 6
	lcd.content_margin_bottom = 7
	screen.add_theme_stylebox_override(&"panel", lcd)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 4)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(rows)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(top)
	var ch := UIStyle.label("CH", UIStyle.ink(11, Color(LCD_INK, 0.65), "sans", 700))
	ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(ch)
	_channel = UIStyle.label("", UIStyle.ink(20, LCD_INK, "sans", 700))
	_channel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_channel)
	_warning = UIStyle.label("MORTALITY", UIStyle.ink(11, Color("9b2a17"), "sans", 800))
	_warning.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_warning)

	_meter = Control.new()
	_meter.custom_minimum_size = Vector2(0, 30)
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.draw.connect(_draw_meter)
	rows.add_child(_meter)
	visible = false


## Shows the readout for `collar_id` with a signal of 0..1.
func show_reading(collar_id: String, signal_strength: float, is_mortality: bool) -> void:
	collar = collar_id
	strength = clampf(signal_strength, 0.0, 1.0)
	if is_mortality and not mortality:
		_blink = 0.0
	mortality = is_mortality
	_channel.text = collar_id
	visible = true
	_meter.queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_shown_strength = move_toward(_shown_strength, strength, delta * 4.0)
	_blink += delta
	_warning.modulate.a = (1.0 if fmod(_blink, 0.7) < 0.42 else 0.08) if mortality else 0.0
	_meter.queue_redraw()


func _draw_meter() -> void:
	var w := _meter.size.x
	var h := _meter.size.y
	var gap := 3.0
	var bar_w := (w - gap * (BARS - 1)) / BARS
	var lit := roundi(_shown_strength * BARS)
	for i in BARS:
		var bar_h := h * (0.28 + 0.72 * float(i + 1) / BARS)
		var rect := Rect2(i * (bar_w + gap), h - bar_h, bar_w, bar_h)
		var color := LCD_INK if i < lit else Color(LCD_INK, 0.13)
		_meter.draw_rect(rect, color, true)
