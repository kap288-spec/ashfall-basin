extends PanelContainer
## The co-op lobby on the main menu: a name, Host or Join by address, then
## the players in the game (up to four) and, for the host, where to start.
## The host plays Cal; everyone else is Ruth's field crew. Starting is the
## main menu's job (start_requested); the crew's games follow the host's.

signal back_pressed
## The host chose where to start: "new", "continue" or "chapter" (with day).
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
var _address_note: Label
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
	_setup.add_child(UIStyle.label("Or join one", UIStyle.ink(15, UIStyle.INK, "serif", 700)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	_setup.add_child(row)
	address_edit = LineEdit.new()
	address_edit.placeholder_text = "The host's address, like 192.168.1.20"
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
	_address_note = UIStyle.label("", UIStyle.ink(14, UIStyle.INK_SOFT, "serif", 400, true), true)
	_session.add_child(_address_note)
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
	for child in _roster.get_children():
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
		var addresses := local_addresses()
		if Coop.port != Coop.PORT:
			for i in addresses.size():
				addresses[i] += ":%d" % Coop.port
		_address_note.text = ("Friends join with this address: " + ", ".join(addresses)) if not addresses.is_empty() \
			else "Friends on this computer join with 127.0.0.1%s." % ("" if Coop.port == Coop.PORT else ":%d" % Coop.port)
		_fill_start_choice()
		_session_status.text = "%d of %d players. The game sets itself up for however many are here." % [peers.size(), Coop.MAX_PLAYERS]
	else:
		_address_note.text = ""
		_session_status.text = "Waiting for %s to start the game…" % Coop.name_of(1)


func _fill_start_choice() -> void:
	var keep := start_choice.selected
	start_choice.clear()
	start_choice.add_item("A new game, from day 1")
	start_choice.set_item_metadata(0, ["new", 1])
	if _has_save.is_valid() and bool(_has_save.call()):
		start_choice.add_item("Continue our co-op game")
		start_choice.set_item_metadata(start_choice.item_count - 1, ["continue", 0])
	for n in range(2, Content.LAST_DAY + 1):
		var data := Content.day(n)
		if data.is_empty():
			continue
		start_choice.add_item("From %s" % str(data.get("card", "Day %d" % n)))
		start_choice.set_item_metadata(start_choice.item_count - 1, ["chapter", n])
	start_choice.select(clampi(keep, 0, start_choice.item_count - 1) if keep >= 0 else 0)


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
	var err := Coop.join(address_edit.text, name_edit.text)
	if err != OK:
		_status.text = "Couldn't join that address."
	refresh()


func _start() -> void:
	var meta: Array = start_choice.get_item_metadata(maxi(start_choice.selected, 0))
	start_requested.emit(str(meta[0]), int(meta[1]))


## This computer's addresses on the local network (IPv4, not loopback).
static func local_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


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
