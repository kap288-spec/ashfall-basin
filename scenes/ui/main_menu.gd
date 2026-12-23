extends Control
## The title screen: "ASHFALL BASIN" over a painted dusk, with New Game,
## Continue (only with a save), Chapters, Co-op, Settings and Quit. Starting
## sets GameState.start_mode and loads the game scene. In co-op the host's
## start loads every player's game (CoopLobby, Coop).

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const UIScaler := preload("res://scenes/ui/common/ui_scaler.gd")
const MenuBackdrop := preload("res://scenes/ui/common/menu_backdrop.gd")
const SettingsPanel := preload("res://scenes/ui/common/settings_panel.gd")
const CoopLobby := preload("res://scenes/ui/coop_lobby.gd")
const GAME_SCENE := "res://scenes/game/game.tscn"

var new_game_button: Button
var continue_button: Button
var chapters_button: Button
var coop_button: Button
var settings_button: Button
var quit_button: Button

var _root: UIScaler
var _menu: VBoxContainer
var _modal: Control
var _settings: SettingsPanel
var _confirm: PanelContainer
var _confirm_action: Callable
var _chapters: PanelContainer
var _lobby: CoopLobby
var _status: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var backdrop := MenuBackdrop.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_root = UIScaler.new()
	_root.theme = UIStyle.theme()
	add_child(_root)
	_build_title()
	_build_menu()
	_build_modal()
	_refresh()
	_focus_first()
	Coop.game_started.connect(_enter_coop_game)
	if Coop.last_reason != "":
		_status.text = Coop.last_reason
		Coop.last_reason = ""
	if Coop.is_active():
		# Back from a co-op game that is still going: show the session.
		open_coop()
	_start_from_command_line()


## `godot --path ~/ashfall-basin -- --day=N` skips the menu once and starts
## day N (see Content.command_line_day).
static var _command_line_used: bool = false

func _start_from_command_line() -> void:
	if _command_line_used:
		return
	_command_line_used = true
	if _coop_from_command_line():
		return
	var day := Content.command_line_day()
	if day > 0:
		_begin_chapter.call_deferred(day)


## For testing co-op on one computer: `-- --host` (with `--players=N` it
## starts once N are in, on `--day=N` if given) or `-- --join=ADDRESS`, and
## `--name=NAME`.
func _coop_from_command_line() -> bool:
	var player_name := Coop.arg("name")
	if Coop.arg("host") != "":
		open_coop()
		_lobby.name_edit.text = player_name if player_name != "" else "Cal"
		if Coop.host(_lobby.name_edit.text) != OK:
			_lobby.show_status("Couldn't host: the port (%d) is in use. Is another game hosting on this computer?" % Coop.port)
			return true
		var wanted := maxi(int(Coop.arg("players")), 1)
		var day := Content.command_line_day()
		var start := func() -> void:
			if Coop.players.size() >= wanted and not Coop.in_game:
				_start_coop("chapter" if day > 1 else "new", maxi(day, 1))
		Coop.roster_changed.connect(start)
		start.call_deferred()
		return true
	var address := Coop.arg("join")
	if address != "":
		open_coop()
		Coop.join(address, player_name if player_name != "" else "Crew")
		_lobby.refresh()
		return true
	return false


## Solo play leaves any co-op session first.
func _leave_coop() -> void:
	if Coop.is_active() or Coop.is_joining():
		Coop.leave()


## Starts a new game (after confirming if a save would be lost).
func new_game() -> void:
	if SaveSystem.has_save():
		_ask(_start_new)
	else:
		_start_new()


## Continues from the save.
func continue_game() -> void:
	_leave_coop()
	if not SaveSystem.has_save():
		return
	GameState.start_mode = "continue"
	_go()


func open_settings() -> void:
	_settings.refresh()
	_show_modal(_settings)
	_settings.back_button.grab_focus()


func open_chapters() -> void:
	_show_modal(_chapters)


func open_coop() -> void:
	_lobby.refresh()
	_show_modal(_lobby)


## The host's choice in the lobby: saves go to the co-op save, then everyone
## loads the game.
func _start_coop(mode: String, day: int) -> void:
	SaveSystem.path = Coop.save_path
	if mode == "new":
		SaveSystem.delete_save()
	GameState.start_mode = mode
	GameState.day = day
	Coop.start_game()


## The host started (or a crew member joined a game under way).
func _enter_coop_game() -> void:
	if Coop.is_client():
		GameState.start_mode = "crew"
	_go()


func _coop_has_save() -> bool:
	var solo := SaveSystem.path
	SaveSystem.path = Coop.save_path
	var has := SaveSystem.has_save()
	SaveSystem.path = solo
	return has


func _start_new() -> void:
	_leave_coop()
	SaveSystem.delete_save()
	GameState.start_mode = "new"
	_go()


func _start_chapter(day: int) -> void:
	if SaveSystem.has_save():
		_ask(func() -> void: _begin_chapter(day))
	else:
		_begin_chapter(day)


func _begin_chapter(day: int) -> void:
	_leave_coop()
	GameState.day = day
	GameState.start_mode = "chapter"
	_go()


func _go() -> void:
	if not ResourceLoader.exists(GAME_SCENE):
		_status.text = "The game scene is missing."
		_close_modal()
		return
	get_tree().change_scene_to_file(GAME_SCENE)


func _refresh() -> void:
	continue_button.disabled = not SaveSystem.has_save()


func _focus_first() -> void:
	(continue_button if not continue_button.disabled else new_game_button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _modal.visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_close_modal()


# --- Building ---------------------------------------------------------------------

func _build_title() -> void:
	var block := VBoxContainer.new()
	block.set_anchors_preset(Control.PRESET_TOP_LEFT)
	block.position = Vector2(96, 120)
	block.add_theme_constant_override(&"separation", 6)
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(block)
	var spaced := FontVariation.new()
	spaced.base_font = UIStyle.serif(400)
	spaced.spacing_glyph = 9
	var title_settings := LabelSettings.new()
	title_settings.font = spaced
	title_settings.font_size = 70
	title_settings.font_color = Color("dcdcd4")
	title_settings.shadow_color = Color(0.0, 0.0, 0.0, 0.7)
	title_settings.shadow_size = 14
	title_settings.shadow_offset = Vector2(0, 4)
	block.add_child(UIStyle.label("ASHFALL BASIN", title_settings))
	var rule := ColorRect.new()
	rule.color = Color("7d2a24", 0.9)
	rule.custom_minimum_size = Vector2(120, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	block.add_child(rule)
	var tagline := str(ProjectSettings.get_setting("application/config/description", ""))
	if tagline != "":
		var tag_settings := UIStyle.ink(20, Color("b9bdb8", 0.85), "serif", 400, true)
		tag_settings.shadow_color = Color(0, 0, 0, 0.35)
		tag_settings.shadow_size = 6
		block.add_child(UIStyle.label(tagline, tag_settings))


func _build_menu() -> void:
	_menu = VBoxContainer.new()
	_menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_menu.position = Vector2(86, 330)
	_menu.custom_minimum_size = Vector2(260, 0)
	_menu.add_theme_constant_override(&"separation", 2)
	_root.add_child(_menu)
	new_game_button = _menu_button("New Game", new_game)
	continue_button = _menu_button("Continue", continue_game)
	chapters_button = _menu_button("Chapters", open_chapters)
	coop_button = _menu_button("Co-op", open_coop)
	settings_button = _menu_button("Settings", open_settings)
	quit_button = _menu_button("Quit", func() -> void: get_tree().quit())
	_status = UIStyle.label("", UIStyle.over_game(14, Color("ffcf9e"), 500))
	_menu.add_child(_status)


func _menu_button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = &"DarkButton"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(action)
	_menu.add_child(b)
	return b


func _build_modal() -> void:
	_modal = Control.new()
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_modal)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.02, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(center)

	_settings = SettingsPanel.new()
	_settings.back_pressed.connect(_close_modal)
	center.add_child(_settings)

	_confirm = PanelContainer.new()
	_confirm.add_theme_stylebox_override(&"panel", UIStyle.paper(12, 26))
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 18)
	_confirm.add_child(col)
	col.add_child(UIStyle.label("Start over?", UIStyle.ink(26, UIStyle.INK, "serif", 700)))
	col.add_child(UIStyle.label("Your saved game will be lost.", UIStyle.ink(17, UIStyle.INK_SOFT, "serif")))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(buttons)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(120, 0)
	cancel.pressed.connect(_close_modal)
	buttons.add_child(cancel)
	var ok := Button.new()
	ok.text = "Start over"
	ok.custom_minimum_size = Vector2(140, 0)
	ok.add_theme_color_override(&"font_color", UIStyle.RUST)
	ok.pressed.connect(func() -> void:
		var action := _confirm_action
		_close_modal()
		if action.is_valid():
			action.call())
	buttons.add_child(ok)
	_confirm.set_meta(&"cancel", cancel)
	center.add_child(_confirm)

	_chapters = PanelContainer.new()
	_chapters.add_theme_stylebox_override(&"panel", UIStyle.paper(12, 24))
	var ch_col := VBoxContainer.new()
	ch_col.add_theme_constant_override(&"separation", 10)
	_chapters.add_child(ch_col)
	ch_col.add_child(UIStyle.label("Chapters", UIStyle.ink(28, UIStyle.INK, "serif", 700)))
	ch_col.add_child(UIStyle.label("Start from the morning of any day.", UIStyle.ink(15, UIStyle.INK_SOFT, "serif", 400, true)))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 6)
	ch_col.add_child(grid)
	for n in range(1, Content.LAST_DAY + 1):
		var data := Content.day(n)
		if data.is_empty():
			continue
		var b := Button.new()
		var label := str(data.get("card", "Day %d" % n))
		var sub := str(data.get("subtitle", ""))
		b.text = label + ("  ·  " + sub if sub != "" else "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(330, 0)
		b.pressed.connect(_start_chapter.bind(n))
		grid.add_child(b)
	var close := Button.new()
	close.text = "Back"
	close.custom_minimum_size = Vector2(140, 0)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(_close_modal)
	ch_col.add_child(close)
	center.add_child(_chapters)
	_chapters.set_meta(&"cancel", close)

	_lobby = CoopLobby.new()
	_lobby.setup(_coop_has_save)
	_lobby.back_pressed.connect(_close_modal)
	_lobby.start_requested.connect(_start_coop)
	center.add_child(_lobby)
	_lobby.set_meta(&"cancel", _lobby.back_button)
	_close_modal()


func _show_modal(panel: Control) -> void:
	for p: Control in [_settings, _confirm, _chapters, _lobby]:
		p.visible = p == panel
	_modal.visible = true
	_modal.modulate.a = 0.0
	create_tween().tween_property(_modal, "modulate:a", 1.0, 0.15)


func _ask(action: Callable) -> void:
	_confirm_action = action
	_show_modal(_confirm)
	(_confirm.get_meta(&"cancel") as Button).grab_focus()


func _close_modal() -> void:
	_modal.visible = false
	_confirm_action = Callable()
	if is_inside_tree() and new_game_button != null:
		_focus_first()
