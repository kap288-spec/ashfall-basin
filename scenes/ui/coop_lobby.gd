extends PanelContainer
## The co-op lobby on the main menu: a name, Host, or Join with the host's
## join code (JoinCode), then the players in the game (up to four) and, for
## the host, the codes to give friends and whether to start a new game or
## continue the co-op save. The host plays Cal; everyone else is Ruth's
## field crew. Starting is the main menu's job (start_requested); the
## crew's games follow the host's.

signal back_pressed
## The host chose how to start: "new" or "continue" (day is 1 for new).
signal start_requested(mode: String, day: int)

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const SETTINGS_FILE := "user://coop.cfg"

var name_edit: LineEdit
var address_edit: LineEdit
var host_button: Button
var join_button: Button
var start_button: Button
var start_choice: OptionButton
var leave_button: Button
var back_button: Button

var _setup: VBoxContainer
var _session: VBoxContainer
var _roster: VBoxContainer
var _status: Label
var _session_status: Label
var _codes: VBoxContainer
var _has_save: Callable


func _init() -> void:
	add_theme_stylebox_override(&"panel", UIStyle.paper(12, 24))
	custom_minimum_size = Vector2(560, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	add_child(col)
	col.add_child(UIStyle.label("Co-op", UIStyle.ink(28, UIStyle.INK, "serif", 700)))
	col.add_child(UIStyle.label("Play the story together, up to four players. The host plays Cal; everyone else is Ruth's field crew.",
		UIStyle.ink(15, UIStyle.INK_SOFT, "serif", 400, true), true))
	_build_setup(col)
	_build_session(col)
	Coop.roster_changed.connect(refresh)
	Coop.joined.connect(refresh)
	Coop.join_failed.connect(func(reason: String) -> void:
		_status.text = reason
		refresh())
	Coop.session_ended.connect(func(reason: String) -> void:
		_status.text = reason
		refresh())
	Coop.router_changed.connect(refresh)


## `has_save` tells whether a co-op save exists (for "Continue").
func setup(has_save: Callable) -> void:
	_has_save = has_save


func _build_setup(col: VBoxContainer) -> void:
	_setup = VBoxContainer.new()
	_setup.add_theme_constant_override(&"separation", 10)
	col.add_child(_setup)
	_setup.add_child(UIStyle.label("Your name", UIStyle.ink(15, UIStyle.INK, "serif", 700)))
	name_edit = LineEdit.new()
	name_edit.max_length = 18
	name_edit.placeholder_text = "Name shown to the others"
	_setup.add_child(name_edit)
	host_button = Button.new()
	host_button.text = "Host a game"
	host_button.pressed.connect(_host)
	_setup.add_child(host_button)
	_setup.add_child(UIStyle.label("Or join a game", UIStyle.ink(15, UIStyle.INK, "serif", 700)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	_setup.add_child(row)
	address_edit = LineEdit.new()
	address_edit.placeholder_text = "The host's join code, like K7F2-9QXA"
	address_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address_edit.text_submitted.connect(func(_t: String) -> void: _join())
	row.add_child(address_edit)
	join_button = Button.new()
	join_button.text = "Join"
	join_button.custom_minimum_size = Vector2(100, 0)
	join_button.pressed.connect(_join)
	row.add_child(join_button)
	_status = UIStyle.label("", UIStyle.ink(15, UIStyle.RUST, "serif", 400, true), true)
	_setup.add_child(_status)
	back_button = Button.new()
	back_button.text = "Back"
	back_button.custom_minimum_size = Vector2(140, 0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	back_button.pressed.connect(func() -> void: back_pressed.emit())
	_setup.add_child(back_button)
	var saved := _load_settings()
	name_edit.text = str(saved.get("name", ""))
	address_edit.text = str(saved.get("address", ""))


func _build_session(col: VBoxContainer) -> void:
	_session = VBoxContainer.new()
	_session.add_theme_constant_override(&"separation", 10)
	col.add_child(_session)
	_session.add_child(UIStyle.label("Players", UIStyle.ink(15, UIStyle.INK, "serif", 700)))
	_roster = VBoxContainer.new()
	_roster.add_theme_constant_override(&"separation", 4)
	_session.add_child(_roster)
	_codes = VBoxContainer.new()
	_codes.add_theme_constant_override(&"separation", 4)
	_session.add_child(_codes)
	start_choice = OptionButton.new()
	_session.add_child(start_choice)
	_session_status = UIStyle.label("", UIStyle.ink(15, UIStyle.INK_SOFT, "serif", 400, true), true)
	_session.add_child(_session_status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_session.add_child(buttons)
	leave_button = Button.new()
	leave_button.text = "Leave"
	leave_button.custom_minimum_size = Vector2(120, 0)
	leave_button.pressed.connect(func() -> void:
		Coop.leave()
		_status.text = ""
		refresh())
	buttons.add_child(leave_button)
	start_button = Button.new()
	start_button.text = "Start"
	start_button.custom_minimum_size = Vector2(140, 0)
	start_button.add_theme_color_override(&"font_color", UIStyle.RUST)
	start_button.pressed.connect(_start)
	buttons.add_child(start_button)


## Shows the setup or the session, with the players as they are now.
func refresh() -> void:
	var in_session := Coop.is_active()
	_setup.visible = not in_session
	_session.visible = in_session
	host_button.disabled = Coop.is_joining()
	join_button.disabled = Coop.is_joining()
	if Coop.is_joining():
		_status.text = "Joining…"
	for box: Control in [_roster, _codes]:
		for child in box.get_children():
			child.queue_free()
	if not in_session:
		return
	var peers: Array = Coop.players.keys()
	peers.sort_custom(func(a: int, b: int) -> bool: return Coop.slot_of(a) < Coop.slot_of(b))
	for peer: int in peers:
		var role := "Cal (host)" if Coop.slot_of(peer) == 0 else "Field crew"
		var you := "  ·  you" if peer == Coop.my_id() else ""
		_roster.add_child(UIStyle.label("%s   —   %s%s" % [Coop.name_of(peer), role, you],
			UIStyle.ink(17, UIStyle.INK, "serif", 400)))
	for i in range(peers.size(), Coop.MAX_PLAYERS):
		_roster.add_child(UIStyle.label("(open)", UIStyle.ink(15, UIStyle.INK_SOFT, "serif", 400, true)))
	var hosting := Coop.is_host()
	start_choice.visible = hosting
	start_button.visible = hosting
	if hosting:
		_show_codes()
		_fill_start_choice()
		_session_status.text = "%d of %d players. The game sets itself up for however many are here." % [peers.size(), Coop.MAX_PLAYERS]
	else:
		_session_status.text = "Waiting for %s to start the game…" % Coop.name_of(1)


## The host's join codes: the Wi-Fi one first, then Tailscale's, then the
## internet one (or the button that asks the router for it).
func _show_codes() -> void:
	var codes := Coop.join_codes()
	var home: Array[String] = []
	for entry in codes:
		var code := str(entry["code"])
		match str(entry["kind"]):
			"home":
				home.append(code)
				if home.size() == 1:
					_code_row("Join code", code, "Friends on your Wi-Fi type this under Join a game.")
			"here":
				_code_row("Join code", code, "This computer isn't on a network, so only games on this computer can join.")
			"tailscale":
				_code_row("Tailscale code", code, "For friends on your Tailscale network, wherever they are.")
			"internet":
				_code_row("Internet code", code, "For friends anywhere. Your router lets them in until you leave.")
	if home.size() > 1:
		_codes.add_child(UIStyle.label("If that one doesn't work: " + ", ".join(home.slice(1)),
			UIStyle.ink(14, UIStyle.INK_FAINT, "serif", 400, true), true))
	if Coop.router.address != "":
		return
	if Coop.router.busy():
		_codes.add_child(UIStyle.label("Asking your router to let friends in…",
			UIStyle.ink(14, UIStyle.INK_SOFT, "serif", 400, true), true))
		return
	var ask := Button.new()
	ask.text = "Get a code for friends outside your Wi-Fi"
	ask.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ask.pressed.connect(Coop.open_to_internet)
	_codes.add_child(ask)
	var problem := router_problem_text(Coop.router.problem)
	if problem != "":
		_codes.add_child(UIStyle.label(problem, UIStyle.ink(14, UIStyle.RUST, "serif", 400, true), true))


func _code_row(title: String, code: String, note: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	_codes.add_child(row)
	var caption := UIStyle.label(title, UIStyle.ink(15, UIStyle.INK, "serif", 700))
	caption.custom_minimum_size = Vector2(130, 0)
	row.add_child(caption)
	var shown := UIStyle.label(code, UIStyle.ink(24, UIStyle.INK, "sans", 700))
	shown.name = &"Code"
	row.add_child(shown)
	var copy := Button.new()
	copy.text = "Copy"
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(code)
		copy.text = "Copied")
	row.add_child(copy)
	_codes.add_child(UIStyle.label(note, UIStyle.ink(14, UIStyle.INK_SOFT, "serif", 400, true), true))


## What to tell the host when the router didn't let friends in.
static func router_problem_text(problem: String) -> String:
	match problem:
		"":
			return ""
		"shared_address":
			return "Your internet provider shares one address between many homes, so friends outside can't reach you this way. Both install Tailscale (free) and use the Tailscale code."
		"refused":
			return "Your router said no. Turn on UPnP in its settings and try again, or both install Tailscale (free) and use the Tailscale code."
		_:
			return "Your router didn't answer. Turn on UPnP in its settings and try again, or both install Tailscale (free) and use the Tailscale code."


## "A new game" and, with a co-op save, "Continue" (the list hides when
## there's only the one choice).
func _fill_start_choice() -> void:
	var keep := start_choice.selected
	start_choice.clear()
	start_choice.add_item("A new game, from day 1")
	start_choice.set_item_metadata(0, ["new", 1])
	if _has_save.is_valid() and bool(_has_save.call()):
		start_choice.add_item("Continue our co-op game")
		start_choice.set_item_metadata(start_choice.item_count - 1, ["continue", 0])
	start_choice.select(clampi(keep, 0, start_choice.item_count - 1) if keep >= 0 else 0)
	start_choice.visible = start_choice.item_count > 1


## A message under the host and join buttons.
func show_status(text: String) -> void:
	_status.text = text


func _host() -> void:
	_remember()
	_status.text = ""
	var err := Coop.host(name_edit.text)
	if err != OK:
		_status.text = "Couldn't host: the port (%d) is in use. Is another game hosting on this computer?" % Coop.port
	refresh()


func _join() -> void:
	_remember()
	_status.text = ""
	if address_edit.text.strip_edges() == "":
		_status.text = "Type the join code the host gave you."
		return
	var err := Coop.join(address_edit.text, name_edit.text)
	if err == ERR_INVALID_DATA:
		_status.text = "That code doesn't look right. Check it with the host."
	elif err != OK:
		_status.text = "Couldn't join with that."
	refresh()


func _start() -> void:
	var meta: Array = start_choice.get_item_metadata(maxi(start_choice.selected, 0))
	start_requested.emit(str(meta[0]), int(meta[1]))



func _remember() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("coop", "name", name_edit.text.strip_edges())
	cfg.set_value("coop", "address", address_edit.text.strip_edges())
	cfg.save(SETTINGS_FILE)


static func _load_settings() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_FILE) != OK:
		return {}
	return {"name": cfg.get_value("coop", "name", ""), "address": cfg.get_value("coop", "address", "")}
