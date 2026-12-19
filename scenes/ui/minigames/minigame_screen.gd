extends Control
## Hosts a first-aid minigame in a field-kit panel: title, step pips, the
## current instruction and the play area. Esc stops it (a failure). Emits
## `finished` when done. Works while the game is paused.

signal finished(id: String, success: bool)

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const Minigame := preload("res://scenes/ui/minigames/minigame.gd")
const GAMES: Dictionary[String, Script] = {
	"first_aid_theo": preload("res://scenes/ui/minigames/first_aid_theo.gd"),
	"clean_danny_wound": preload("res://scenes/ui/minigames/clean_danny_wound.gd"),
}
const TITLES: Dictionary[String, String] = {"first_aid_theo": "theo", "clean_danny_wound": "danny"}

var id: String = ""
var game: Minigame

var _panel: PanelContainer
var _title: Label
var _pips: HBoxContainer
var _step_name: Label
var _instruction: Label
var _play: Control
var _done: Label
var _done_box: ColorRect
var _ending: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override(&"panel", UIStyle.paper(14, 22))
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	_panel.add_child(col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 14)
	col.add_child(header)
	_title = UIStyle.label("", UIStyle.ink(24, UIStyle.INK, "serif", 700))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_step_name = UIStyle.label("", UIStyle.ink(12, UIStyle.RUST, "sans", 700))
	_step_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_step_name)
	_pips = HBoxContainer.new()
	_pips.add_theme_constant_override(&"separation", 5)
	_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_pips)

	_instruction = UIStyle.label("", UIStyle.ink(17, UIStyle.INK, "sans", 500), true)
	_instruction.custom_minimum_size = Vector2(0, 26)
	col.add_child(_instruction)

	_play = Control.new()
	_play.custom_minimum_size = Vector2(880, 396)
	_play.clip_contents = true
	col.add_child(_play)
	_done = UIStyle.label("", UIStyle.ink(26, UIStyle.CREAM, "serif", 400, true), true)
	_done.label_settings.shadow_color = Color(0, 0, 0, 0.6)
	_done.label_settings.shadow_size = 8
	_done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_done.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_done.set_anchors_preset(Control.PRESET_FULL_RECT)
	_done_box = ColorRect.new()
	_done_box.color = Color(0.05, 0.05, 0.03, 0.5)
	_done_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_done_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_done_box.add_child(_done)
	_done_box.visible = false
	_play.add_child(_done_box)

	var footer := HBoxContainer.new()
	col.add_child(footer)
	footer.add_child(UIStyle.label("Esc  stop", UIStyle.ink(12, UIStyle.INK_FAINT, "sans", 600)))
	visible = false


func is_active() -> bool:
	return visible


## Whether `minigame_id` is a minigame this screen knows.
static func knows(minigame_id: String) -> bool:
	return GAMES.has(minigame_id)


## Starts a minigame by id.
func start(minigame_id: String) -> void:
	if game != null:
		game.queue_free()
		game = null
	id = minigame_id
	_ending = false
	game = (GAMES[minigame_id] as Script).new() as Minigame
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play.add_child(game)
	_play.move_child(_done_box, -1)
	_done_box.visible = false
	var who := str(Content.character(TITLES.get(minigame_id, "")).get("name", ""))
	_title.text = "First aid" + ("  ·  " + who if who != "" else "")
	game.step_changed.connect(_on_step)
	game.completed.connect(_on_completed)
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	game.begin()


## Stops the minigame without finishing it.
func quit() -> void:
	if not visible or _ending:
		return
	_close(false)


func _on_step(index: int, count: int, step_title: String, text: String) -> void:
	_step_name.text = "STEP %d OF %d  ·  %s" % [index + 1, count, step_title.to_upper()]
	_instruction.text = text
	for child in _pips.get_children():
		_pips.remove_child(child)
		child.queue_free()
	for i in count:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(18, 5)
		pip.color = UIStyle.FOREST if i < index else (UIStyle.RUST if i == index else Color(UIStyle.INK, 0.15))
		_pips.add_child(pip)


func _on_completed() -> void:
	_ending = true
	for child in _pips.get_children():
		(child as ColorRect).color = UIStyle.FOREST
	_instruction.text = ""
	_step_name.text = "DONE"
	_done.text = game.done_text
	_done_box.visible = true
	_done_box.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_done_box, "modulate:a", 1.0, 0.4)
	tween.tween_interval(1.6)
	tween.tween_callback(_close.bind(true))


func _close(success: bool) -> void:
	visible = false
	if game != null:
		game.queue_free()
		game = null
	finished.emit(id, success)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		quit()
