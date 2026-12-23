class_name PauseMenu
extends CanvasLayer
## Esc or Start pauses the game and shows the settings that matter so far.
## A co-op host also sees the join codes, for friends joining late.

@onready var head_bob: CheckButton = %HeadBob
@onready var minimap: CheckButton = %Minimap
@onready var sensitivity: HSlider = %Sensitivity
@onready var effects_quality: OptionButton = %EffectsQuality
@onready var render_scale: OptionButton = %RenderScale
@onready var art_style: OptionButton = %ArtStyle
@onready var resume_button: Button = %Resume
@onready var quit_button: Button = %Quit
@onready var main_menu_button: Button = %MainMenu

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

var _codes: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	effects_quality.add_item("Low", Settings.Quality.LOW)
	effects_quality.add_item("High", Settings.Quality.HIGH)
	effects_quality.add_item("Ultra", Settings.Quality.ULTRA)
	# Item IDs are percentages; 0 is automatic.
	art_style.add_item("Realistic", Settings.ArtStyle.REALISTIC)
	art_style.add_item("Painterly", Settings.ArtStyle.PAINTERLY)
	render_scale.add_item("Auto", 0)
	render_scale.add_item("100%", 100)
	render_scale.add_item("75%", 75)
	render_scale.add_item("50%", 50)
	_codes = Label.new()
	_codes.name = &"JoinCodes"
	_codes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Under the "Paused" title.
	var rows := resume_button.get_parent()
	rows.add_child(_codes)
	rows.move_child(_codes, 1)
	_refresh()
	head_bob.toggled.connect(func(on: bool) -> void: Settings.set_value(&"head_bob", on))
	minimap.toggled.connect(func(on: bool) -> void: Settings.set_value(&"minimap", on))
	sensitivity.value_changed.connect(func(value: float) -> void: Settings.set_value(&"mouse_sensitivity", value))
	art_style.item_selected.connect(func(index: int) -> void: Settings.set_value(&"art_style", art_style.get_item_id(index)))
	effects_quality.item_selected.connect(func(index: int) -> void: Settings.set_value(&"effects_quality", effects_quality.get_item_id(index)))
	render_scale.item_selected.connect(func(index: int) -> void: Settings.set_value(&"render_scale", render_scale.get_item_id(index) / 100.0))
	resume_button.pressed.connect(close)
	quit_button.pressed.connect(func() -> void:
		get_tree().call_group(&"save_on_exit", &"save_on_exit")
		get_tree().quit())
	main_menu_button.pressed.connect(func() -> void:
		get_tree().call_group(&"save_on_exit", &"save_on_exit")
		get_tree().paused = false
		# Leaving a co-op game leaves its session (the host's closes it).
		Coop.leave()
		get_tree().change_scene_to_file(MAIN_MENU))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	_refresh()
	var scene := get_tree().current_scene
	main_menu_button.visible = ResourceLoader.exists(MAIN_MENU) and scene != null and scene.scene_file_path != MAIN_MENU
	show()
	# In co-op the game goes on for everyone else: the director blocks only
	# this player while the menu is up.
	get_tree().paused = not Coop.is_active()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume_button.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## "Join code K7F2-9QXA · Internet code …" for a co-op host, else hidden.
static func codes_text(codes: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	var shown_home := false
	for entry in codes:
		var kind := str(entry["kind"])
		if kind == "home" or kind == "here":
			if shown_home:
				continue
			shown_home = true
			parts.append("Join code  " + str(entry["code"]))
		elif kind == "tailscale":
			parts.append("Tailscale  " + str(entry["code"]))
		elif kind == "internet":
			parts.append("Internet  " + str(entry["code"]))
	return "   ·   ".join(parts)


func _refresh() -> void:
	_codes.text = codes_text(Coop.join_codes())
	_codes.visible = _codes.text != ""
	head_bob.set_pressed_no_signal(Settings.get_value(&"head_bob"))
	minimap.set_pressed_no_signal(Settings.get_value(&"minimap"))
	sensitivity.set_value_no_signal(Settings.get_value(&"mouse_sensitivity"))
	effects_quality.select(effects_quality.get_item_index(Settings.get_value(&"effects_quality")))
	art_style.select(art_style.get_item_index(Settings.get_value(&"art_style")))
	var percent := roundi(float(Settings.get_value(&"render_scale")) * 100.0)
	var index := render_scale.get_item_index(percent)
	render_scale.select(index if index >= 0 else 0)
