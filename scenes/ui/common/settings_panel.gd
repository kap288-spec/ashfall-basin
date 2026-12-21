extends PanelContainer
## The same settings as the pause menu, bound to the Settings autoload, on a
## paper card with a Back button. Used by the main menu.

signal back_pressed

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")

var head_bob: CheckButton
var minimap: CheckButton
var sensitivity: HSlider
var effects_quality: OptionButton
var art_style: OptionButton
var render_scale: OptionButton
var back_button: Button


func _ready() -> void:
	add_theme_stylebox_override(&"panel", UIStyle.paper(12, 26))
	custom_minimum_size = Vector2(440, 0)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 14)
	add_child(rows)
	var title := UIStyle.label("Settings", UIStyle.ink(28, UIStyle.INK, "serif", 700))
	rows.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(UIStyle.INK, 0.16)
	rule.custom_minimum_size = Vector2(0, 1)
	rows.add_child(rule)

	head_bob = CheckButton.new()
	rows.add_child(_row("Head bob", head_bob))
	minimap = CheckButton.new()
	rows.add_child(_row("Minimap", minimap))
	sensitivity = HSlider.new()
	sensitivity.min_value = 0.03
	sensitivity.max_value = 0.4
	sensitivity.step = 0.01
	sensitivity.custom_minimum_size = Vector2(170, 20)
	sensitivity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rows.add_child(_row("Mouse sensitivity", sensitivity))
	effects_quality = OptionButton.new()
	effects_quality.add_item("Low", Settings.Quality.LOW)
	effects_quality.add_item("High", Settings.Quality.HIGH)
	effects_quality.add_item("Ultra", Settings.Quality.ULTRA)
	rows.add_child(_row("Effects quality", effects_quality))
	art_style = OptionButton.new()
	art_style.add_item("Realistic", Settings.ArtStyle.REALISTIC)
	art_style.add_item("Painterly", Settings.ArtStyle.PAINTERLY)
	rows.add_child(_row("Art style", art_style))
	render_scale = OptionButton.new()
	# Item ids are percentages; 0 is automatic.
	render_scale.add_item("Auto", 0)
	render_scale.add_item("100%", 100)
	render_scale.add_item("75%", 75)
	render_scale.add_item("50%", 50)
	rows.add_child(_row("Render scale", render_scale))

	back_button = Button.new()
	back_button.text = "Back"
	back_button.custom_minimum_size = Vector2(140, 0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	back_button.pressed.connect(func() -> void: back_pressed.emit())
	rows.add_child(back_button)

	refresh()
	head_bob.toggled.connect(func(on: bool) -> void: Settings.set_value(&"head_bob", on))
	minimap.toggled.connect(func(on: bool) -> void: Settings.set_value(&"minimap", on))
	sensitivity.value_changed.connect(func(value: float) -> void: Settings.set_value(&"mouse_sensitivity", value))
	effects_quality.item_selected.connect(func(index: int) -> void:
		Settings.set_value(&"effects_quality", effects_quality.get_item_id(index)))
	art_style.item_selected.connect(func(index: int) -> void: Settings.set_value(&"art_style", art_style.get_item_id(index)))
	render_scale.item_selected.connect(func(index: int) -> void:
		Settings.set_value(&"render_scale", render_scale.get_item_id(index) / 100.0))


## Reads the current values from Settings.
func refresh() -> void:
	head_bob.set_pressed_no_signal(Settings.get_value(&"head_bob"))
	minimap.set_pressed_no_signal(Settings.get_value(&"minimap"))
	sensitivity.set_value_no_signal(Settings.get_value(&"mouse_sensitivity"))
	effects_quality.select(effects_quality.get_item_index(Settings.get_value(&"effects_quality")))
	art_style.select(art_style.get_item_index(Settings.get_value(&"art_style")))
	var percent := roundi(float(Settings.get_value(&"render_scale")) * 100.0)
	var index := render_scale.get_item_index(percent)
	render_scale.select(index if index >= 0 else 0)


func _row(text: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	var label := UIStyle.label(text, UIStyle.ink(17, UIStyle.INK, "sans", 500))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	if control is OptionButton:
		control.custom_minimum_size = Vector2(150, 0)
	row.add_child(control)
	return row
