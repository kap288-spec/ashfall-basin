class_name GameUI
extends CanvasLayer
## Everything drawn over the game: the HUD (objective and clock, minimap,
## prompt, hints, toasts, hotbar, telemetry receiver, compass, camera
## viewfinder, hurt vignette), subtitles and dialogue choices, the notebook
## and map screens, the logbook reading view, trail-camera pictures,
## first-aid minigames, title cards, fades and the ending.
##
## It follows DialogueRunner, TaskManager and Notebook by itself; the game
## director calls the functions below. Layout is on a 1280x720 base canvas
## scaled to the window (see UIScaler), so it holds up at any resolution.
##
## While a screen needs the mouse (notebook, map, logbook, choices, minigame,
## ending) the mouse is shown; when the last one closes it is captured again.
## blocking_changed tells the director when to freeze the player.

signal card_finished
signal fade_finished
signal minigame_finished(id: String, success: bool)
## The player pressed the button to leave the ending for the main menu.
signal ending_finished
## True while the notebook, map, logbook, choices, a minigame, a title card
## or the ending is up: the player should not move or use items.
signal blocking_changed(blocking: bool)

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
## How dark the view gets while lying down waiting for the others (co-op).
const REST_DIM := 0.55
const UIScaler := preload("res://scenes/ui/common/ui_scaler.gd")
const ObjectiveDisplay := preload("res://scenes/ui/hud/objective_display.gd")
const InteractionPrompt := preload("res://scenes/ui/hud/interaction_prompt.gd")
const HintBanner := preload("res://scenes/ui/hud/hint_banner.gd")
const ToastStack := preload("res://scenes/ui/hud/toast_stack.gd")
const Hotbar := preload("res://scenes/ui/hud/hotbar.gd")
const StaminaBar := preload("res://scenes/ui/hud/stamina_bar.gd")
const ReceiverDisplay := preload("res://scenes/ui/hud/receiver_display.gd")
const Viewfinder := preload("res://scenes/ui/hud/viewfinder.gd")
const CompassStrip := preload("res://scenes/ui/hud/compass_strip.gd")
const HurtVignette := preload("res://scenes/ui/hud/hurt_vignette.gd")
const Minimap := preload("res://scenes/ui/hud/minimap.gd")
const ObjectiveTracker := preload("res://scenes/ui/map/objective_tracker.gd")
const DialogueView := preload("res://scenes/ui/dialogue/dialogue_view.gd")
const NotebookScreen := preload("res://scenes/ui/notebook/notebook_screen.gd")
const MapScreen := preload("res://scenes/ui/map/map_screen.gd")
const MinigameScreen := preload("res://scenes/ui/minigames/minigame_screen.gd")
const ScreenFader := preload("res://scenes/ui/overlay/screen_fader.gd")
const TitleCard := preload("res://scenes/ui/overlay/title_card.gd")
const EndingScreen := preload("res://scenes/ui/overlay/ending_screen.gd")
const LogbookView := preload("res://scenes/ui/logbook/logbook_view.gd")
const PhotoViewer := preload("res://scenes/ui/overlay/photo_viewer.gd")

var root: UIScaler
var hud: Control
var objective: ObjectiveDisplay
var prompt: InteractionPrompt
var hint: HintBanner
var toasts: ToastStack
var hotbar: Hotbar
var stamina_bar: StaminaBar
var receiver: ReceiverDisplay
var viewfinder: Viewfinder
var compass: CompassStrip
var hurt: HurtVignette
var minimap: Minimap
## The day's objective markers, shared by the minimap and the map screen.
var objectives: ObjectiveTracker
var dialogue: DialogueView
var notebook: NotebookScreen
var map: MapScreen
var minigame: MinigameScreen
## The reading view for the cabin logbook (and any other book in data/).
var logbook: LogbookView
## A trail camera's picture while Cal talks through a card (the "photo" effect).
var photo: PhotoViewer
var fader: ScreenFader
var card: TitleCard
var ending: EndingScreen

var _flash: ColorRect
## Co-op: the view dims while this player lies in a bunk waiting for the
## others, with who they're waiting for.
var _rest_dim: ColorRect
var _rest_status: Label
var _rest_tween: Tween
var _blocking: bool = false
var _had_mouse: bool = false


func _ready() -> void:
	layer = 5
	root = UIScaler.new()
	root.name = "Root"
	root.theme = UIStyle.theme()
	add_child(root)
	objectives = ObjectiveTracker.new()
	objectives.name = "Objectives"
	add_child(objectives)
	_build_hud()
	_flash = _full_rect(ColorRect.new()) as ColorRect
	_flash.color = Color(1, 1, 1, 1)
	_flash.modulate.a = 0.0
	_flash.visible = false
	root.add_child(_flash)
	notebook = _add(NotebookScreen.new(), "Notebook") as NotebookScreen
	map = _add(MapScreen.new(), "Map") as MapScreen
	map.view.objectives = objectives
	minigame = _add(MinigameScreen.new(), "Minigame") as MinigameScreen
	logbook = _add(LogbookView.new(), "Logbook") as LogbookView
	photo = _add(PhotoViewer.new(), "Photo") as PhotoViewer
	# Notices ("Clue added") stay readable over the logbook: they sit just
	# above it, still under fades, title cards and subtitles.
	toasts.reparent(root, false)
	root.move_child(toasts, logbook.get_index() + 1)
	fader = _add(ScreenFader.new(), "Fade") as ScreenFader
	card = _add(TitleCard.new(), "Card") as TitleCard
	dialogue = _add(DialogueView.new(), "Dialogue") as DialogueView
	ending = _add(EndingScreen.new(), "Ending") as EndingScreen

	notebook.closed.connect(_update_blocking)
	notebook.map_requested.connect(_toggle_to_map)
	map.closed.connect(_update_blocking)
	map.notebook_requested.connect(open_notebook.bind(""))
	logbook.closed.connect(_update_blocking)
	minigame.finished.connect(_on_minigame_finished)
	fader.fade_done.connect(func() -> void: fade_finished.emit())
	card.card_finished.connect(func() -> void: card_finished.emit())
	card.active_changed.connect(_on_card_active)
	dialogue.choices_visible_changed.connect(func(_open: bool) -> void: _update_blocking())
	ending.done.connect(func() -> void: ending_finished.emit())
	TaskManager.end_blocked.connect(show_toast)
	Notebook.clue_added.connect(_on_clue_added)
	Notebook.note_added.connect(func(_text: String) -> void: show_toast("Note added to the journal"))


# --- Public API ----------------------------------------------------------------------

## True while something on screen needs the player frozen (see blocking_changed).
func is_blocking() -> bool:
	return notebook.is_open() or map.is_open() or logbook.is_open() or dialogue.choices_open() \
		or minigame.is_active() or card.is_active() or ending.is_active()


## A full-black title card that fades in, holds `seconds` and fades out;
## emits card_finished. Cards asked for while one is up play in turn.
func show_card(text: String, subtitle: String = "", seconds: float = 3.0, skippable: bool = false) -> void:
	card.show_card(text, subtitle, seconds, skippable)


## Fades the screen to black; emits fade_finished.
func fade_to_black(seconds: float = 0.6) -> void:
	fader.fade_to(1.0, seconds)


## Fades from black back to the game; emits fade_finished.
func fade_from_black(seconds: float = 0.6) -> void:
	fader.fade_to(0.0, seconds)


## The interaction prompt under the screen center ("E  Read the logbook");
## "" hides it.
func set_prompt(text: String) -> void:
	prompt.set_prompt(text)
	dialogue.prompt_active = text != ""


## A trail camera's picture ({"image", "title", "stamp"}) on screen until the
## conversation ends; "" puts it away.
func show_photo(spec: Variant) -> void:
	photo.show_photo(spec)


## A tutorial hint near the top that fades after about six seconds.
func show_hint(text: String) -> void:
	hint.show_hint(text)


## A short notice at the top right ("Photo saved").
func show_toast(text: String) -> void:
	toasts.show_toast(text)


## Cal's items along the bottom (ids from content-format "Items"); `selected`
## is highlighted and named.
## Shows the stamina bar (0..1); it fades away once full.
func set_stamina(ratio: float, exhausted: bool) -> void:
	stamina_bar.set_stamina(ratio, exhausted)


func set_hotbar(items: Array[String], selected: int, counts: Dictionary = {}) -> void:
	hotbar.set_items(items, selected, counts)


## The telemetry receiver readout: channel, signal meter 0..1 and a blinking
## MORTALITY warning.
func show_receiver(collar: String, strength: float, mortality: bool) -> void:
	receiver.show_reading(collar, strength, mortality)


func hide_receiver() -> void:
	receiver.visible = false


## The camera viewfinder frame.
func show_viewfinder(on: bool) -> void:
	viewfinder.visible = on
	if on:
		viewfinder.queue_redraw()
	_update_minimap()


## A white camera flash.
func flash() -> void:
	_flash.visible = true
	_flash.modulate.a = 0.85
	var tween := _flash.create_tween()
	tween.tween_property(_flash, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _flash.visible = false)


## The compass strip along the top; it reads the camera's heading itself.
func show_compass(on: bool) -> void:
	compass.visible = on


## Red vignette at the screen edges, 0..1.
func set_hurt(amount: float) -> void:
	hurt.set_amount(amount)


## Starts a first-aid minigame ("first_aid_theo", "clean_danny_wound");
## emits minigame_finished(id, success). Esc stops it (success false).
func start_minigame(id: String) -> void:
	if not MinigameScreen.knows(id):
		push_warning("GameUI: unknown minigame '%s', counting it as done" % id)
		(func() -> void: minigame_finished.emit(id, true)).call_deferred()
		return
	close_screens()
	minigame.start(id)
	_update_blocking()


## The ending: `title`, then each card over black, then "The End" and a
## button back to the main menu, which emits ending_finished.
func show_ending(title: String, cards: Array) -> void:
	close_screens()
	ending.play(title, cards)
	_update_blocking()


## Opens the notebook at a tab ("tasks", "clues", "questions", "journal",
## "photos"), or where it was left.
func open_notebook(tab: String = "") -> void:
	if map.is_open():
		map.close()
	logbook.close()
	notebook.open(tab)
	_update_blocking()


## Opens the basin map.
func open_map() -> void:
	if notebook.is_open():
		notebook.close()
	logbook.close()
	map.open()
	_update_blocking()


## Opens a book from data/ in the reading view (the cabin logbook) on its
## last written pages. E or Esc closes it.
func open_logbook(book: String = "logbook") -> void:
	notebook.close()
	map.close()
	logbook.open(book)
	_update_blocking()


## Closes the notebook, the map and the logbook.
func close_screens() -> void:
	notebook.close()
	map.close()
	logbook.close()
	_update_blocking()


# --- Input and state -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not _can_open_screen():
		return
	if event.is_action_pressed(&"notebook"):
		get_viewport().set_input_as_handled()
		open_notebook()
	elif event.is_action_pressed(&"map"):
		get_viewport().set_input_as_handled()
		_toggle_to_map()


func _process(_delta: float) -> void:
	# The pause menu captures the mouse when it closes; take it back if a
	# screen here still needs it.
	if _wants_mouse() and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _can_open_screen() -> bool:
	return not (card.is_active() or ending.is_active() or minigame.is_active() or dialogue.choices_open())


func _wants_mouse() -> bool:
	return notebook.is_open() or map.is_open() or logbook.is_open() or dialogue.choices_open() \
		or minigame.is_active() or ending.is_active()


func _update_blocking() -> void:
	var screen := notebook.is_open() or map.is_open() or minigame.is_active() or ending.is_active()
	hud.visible = not (screen or logbook.is_open())
	toasts.visible = not screen
	dialogue.subtitle.set_strong_backing(logbook.is_open())
	_update_minimap()
	var mouse := _wants_mouse()
	if mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _had_mouse and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_had_mouse = mouse
	var now := is_blocking()
	if now != _blocking:
		_blocking = now
		blocking_changed.emit(now)


## The minimap steps aside for title cards, choices and the viewfinder.
func _update_minimap() -> void:
	minimap.set_suppressed(card.is_active() or dialogue.choices_open() or viewfinder.visible)


func _toggle_to_map() -> void:
	if GameState.has_item("map"):
		open_map()
	else:
		show_toast("You don't have the map with you.")


func _on_card_active(active: bool) -> void:
	objective.set_suppressed(active)
	_update_blocking()


func _on_minigame_finished(id: String, success: bool) -> void:
	_update_blocking()
	minigame_finished.emit(id, success)


func _on_clue_added(id: String) -> void:
	var clue := Content.clue(id)
	show_toast("Clue added: " + str(clue.get("title", id)))


# --- Building ----------------------------------------------------------------------

func _build_hud() -> void:
	_rest_dim = _add(ColorRect.new(), "RestDim") as ColorRect
	_rest_dim.color = Color(0.01, 0.012, 0.02, REST_DIM)
	_rest_dim.modulate.a = 0.0
	_rest_dim.visible = false
	hurt = _add(HurtVignette.new(), "Hurt") as HurtVignette
	viewfinder = _add(Viewfinder.new(), "Viewfinder") as Viewfinder
	hud = _add(Control.new(), "HUD")
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE

	compass = CompassStrip.new()
	compass.name = "Compass"
	compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass.offset_left = -230
	compass.offset_right = 230
	compass.offset_top = 16
	compass.offset_bottom = 46
	hud.add_child(compass)

	objective = ObjectiveDisplay.new()
	objective.name = "Objective"
	objective.position = Vector2(30, 24)
	hud.add_child(objective)

	var hint_row := CenterContainer.new()
	hint_row.name = "HintRow"
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hint_row.offset_top = 78
	hint_row.offset_bottom = 78
	hud.add_child(hint_row)
	hint = HintBanner.new()
	hint.name = "Hint"
	hint_row.add_child(hint)

	toasts = ToastStack.new()
	toasts.name = "Toasts"
	toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toasts.offset_right = -26
	toasts.offset_top = 24
	hud.add_child(toasts)

	prompt = InteractionPrompt.new()
	prompt.name = "Prompt"
	prompt.anchor_left = 0.0
	prompt.anchor_right = 1.0
	prompt.anchor_top = 0.5
	prompt.anchor_bottom = 0.5
	prompt.offset_top = 52
	prompt.offset_bottom = 84
	hud.add_child(prompt)

	hotbar = Hotbar.new()
	hotbar.name = "Hotbar"
	hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hotbar.offset_bottom = -20
	hud.add_child(hotbar)

	stamina_bar = StaminaBar.new()
	stamina_bar.name = "StaminaBar"
	stamina_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stamina_bar.offset_left = -StaminaBar.BAR_SIZE.x * 0.5
	stamina_bar.offset_right = StaminaBar.BAR_SIZE.x * 0.5
	stamina_bar.offset_top = -12.0
	stamina_bar.offset_bottom = -12.0 + StaminaBar.BAR_SIZE.y
	hud.add_child(stamina_bar)

	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.objectives = objectives
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	minimap.offset_left = 26
	minimap.offset_right = 26 + Minimap.SIZE.x
	minimap.offset_top = -26 - Minimap.SIZE.y
	minimap.offset_bottom = -26
	hud.add_child(minimap)

	receiver = ReceiverDisplay.new()
	receiver.name = "Receiver"
	receiver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	receiver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	receiver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	receiver.offset_right = -26
	receiver.offset_bottom = -26
	hud.add_child(receiver)

	_rest_status = UIStyle.label("", UIStyle.over_game(20, Color("e8e2d2"), 500))
	_rest_status.name = "RestStatus"
	_rest_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rest_status.anchor_left = 0.0
	_rest_status.anchor_right = 1.0
	_rest_status.anchor_top = 0.5
	_rest_status.anchor_bottom = 0.5
	_rest_status.offset_top = 96
	_rest_status.offset_bottom = 126
	_rest_status.visible = false
	hud.add_child(_rest_status)


## Co-op: dims the view while this player lies down waiting for the others,
## and says who they're waiting for (`status`); off brings the view back.
func set_resting(on: bool, status: String = "") -> void:
	_rest_status.text = status
	_rest_status.visible = on and status != ""
	if on == _rest_dim.visible and (_rest_tween == null or not _rest_tween.is_running()):
		return
	if _rest_tween:
		_rest_tween.kill()
	_rest_dim.visible = true
	_rest_tween = create_tween()
	_rest_tween.tween_property(_rest_dim, ^"modulate:a", 1.0 if on else 0.0, 1.2 if on else 0.5)
	if not on:
		_rest_tween.tween_callback(func() -> void: _rest_dim.visible = false)



func _add(node: Control, node_name: String) -> Control:
	node.name = node_name
	_full_rect(node)
	root.add_child(node)
	return node


func _full_rect(node: Control) -> Control:
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node
