extends Node
## Co-op for 1 to 4 players (docs/coop-plan.md): hosting and joining over
## ENet, the roster of players and their slots, and the messages between
## their games.
##
## The host runs the story and the world. A crew member's game sends its
## story calls (an effect to apply, a task trigger, a clue found) to the
## host with forward(), and shows what the host sends back. Everything goes
## through this autoload, which exists on every game from the start, so a
## message never arrives before the node it's for: game messages wait in a
## queue until the game scene's CoopSession takes them.
##
## Solo play never touches the network: is_active() is false, count() is 1
## and is_host() is true.

signal roster_changed
## This game is in a session: hosting, or connected and welcomed.
signal joined
signal join_failed(reason: String)
## The session is over (the host left, the connection dropped, or we left).
signal session_ended(reason: String)
## The host started (or is already playing): load the game.
signal game_started
## A message for the game scene from another player.
signal game_message(from: int, kind: String, data: Variant)
## The router answered (or stopped letting friends in): the internet join
## code came or went.
signal router_changed

const PORT := JoinCode.BASE_PORT
const MAX_PLAYERS := 4
## Bumped when messages change, so mismatched games refuse each other.
const PROTOCOL := 1
## Seconds a join attempt waits for the host.
const JOIN_TIMEOUT := 8.0
## The host's co-op save, kept apart from the solo save.
const SAVE_PATH := "user://coop_save.json"

## The autoloads a crew member's game may ask the host to call, and which of
## their methods. Anything else is refused.
const FORWARDABLE: Dictionary = {
	&"GameState": [&"apply", &"set_flag", &"add_stat", &"give_item", &"use_one", &"remove_item",
		&"place_thing"],
	&"Notebook": [&"add_clue", &"add_note", &"add_photo", &"add_bearing", &"add_mark", &"remove_mark_near", &"answer"],
	&"TaskManager": [&"notify", &"explain_not_yet"],
	&"DialogueRunner": [&"start", &"choose", &"advance"],
}

## The biggest photo file sent to the other games.
const PHOTO_MAX_BYTES := 4 * 1024 * 1024

## peer id -> {"name": String, "slot": int}. Slot 0 is the host (Cal).
var players: Dictionary = {}
var my_name: String = ""
## On the host, while running a call forwarded from a crew member: their
## peer id (1 when the host itself acts).
var acting_peer: int = 1
## True on a crew member's game while it applies what the host sent, so
## those changes aren't sent back.
var applying_host: bool = false
## True once the host has started the game (late joiners go straight in).
var in_game: bool = false
## Where the host's game saves (tests point it at a scratch file).
var save_path: String = SAVE_PATH
## Why the last session ended, for the main menu to say ("" when we left).
var last_reason: String = ""
## The port this game hosts on (PORT, or `-- --port=N` for testing two
## sessions on one computer).
var port: int = PORT
## Lets friends from outside the host's Wi-Fi in, for an internet code.
var router: RouterPort = RouterPort.new()

var _peer: ENetMultiplayerPeer
var _joining: bool = false
var _join_left: float = 0.0
## Game messages that came before anything listened.
var _pending: Array[Array] = []


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if arg("port").is_valid_int():
		port = clampi(int(arg("port")), 1024, 65535)
	router.finished.connect(func(_address: String, _problem: String) -> void: router_changed.emit())


func _exit_tree() -> void:
	router.shut_down()


# --- What kind of game this is ----------------------------------------------------

## Waiting to hear back from a host.
func is_joining() -> bool:
	return _joining


## In a co-op session (hosting, or joined).
func is_active() -> bool:
	return _peer != null and not _joining \
		and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Solo, or the host of a session: this game runs the story.
func is_host() -> bool:
	return not is_active() or multiplayer.is_server()


## A crew member's game in a session: it shows the host's story.
func is_client() -> bool:
	return is_active() and not multiplayer.is_server()


## How many players are in the game (1 when solo).
func count() -> int:
	return maxi(players.size(), 1) if is_active() else 1


func my_id() -> int:
	return multiplayer.get_unique_id() if is_active() else 1


## This player's slot: 0 for the host (Cal), 1 to 3 for the crew.
func my_slot() -> int:
	return slot_of(my_id())


func slot_of(peer: int) -> int:
	return int((players.get(peer, {}) as Dictionary).get("slot", 0))


func name_of(peer: int) -> String:
	return str((players.get(peer, {}) as Dictionary).get("name", "Cal" if peer == 1 else "Crew"))


## Peer ids of everyone else in the session, in slot order.
func others() -> Array[int]:
	var out: Array[int] = []
	for peer: int in players:
		if peer != my_id():
			out.append(peer)
	out.sort_custom(func(a: int, b: int) -> bool: return slot_of(a) < slot_of(b))
	return out


## True when a crew member's game should send a story call to the host
## instead of making it itself.
func forwarding() -> bool:
	return is_client() and not applying_host


# --- Hosting and joining ------------------------------------------------------------

## Opens a session on PORT for up to MAX_PLAYERS. Returns OK or an error.
func host(player_name: String) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	_peer = peer
	multiplayer.multiplayer_peer = peer
	my_name = _clean_name(player_name, "Cal")
	players = {1: {"name": my_name, "slot": 0}}
	in_game = false
	roster_changed.emit()
	joined.emit()
	return OK


## Connects to a host by join code (JoinCode) or by address (an IP or a
## name on the network, with ":port" when the host isn't on the usual one).
## ERR_INVALID_DATA: shaped like a code, but not a valid one.
func join(address: String, player_name: String) -> Error:
	leave()
	var target := split_address(address)
	if JoinCode.looks_like_code(address):
		target = JoinCode.decode(address)
		if target.is_empty():
			return ERR_INVALID_DATA
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(str(target[0]), int(target[1]))
	if err != OK:
		return err
	_peer = peer
	multiplayer.multiplayer_peer = peer
	my_name = _clean_name(player_name, "Crew")
	players = {}
	_joining = true
	_join_left = JOIN_TIMEOUT
	in_game = false
	return OK


## Leaves the session (closing it for everyone when hosting).
func leave(reason: String = "") -> void:
	if _peer == null:
		return
	# Hosting, or joined and welcomed (the connection may be gone already).
	var had_session := not _joining
	_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if router.address != "" or router.busy():
		router.close()
		router_changed.emit()
	players = {}
	_joining = false
	in_game = false
	_pending.clear()
	acting_peer = 1
	applying_host = false
	if SaveSystem.path == save_path:
		SaveSystem.path = SaveSystem.SAVE_PATH
	roster_changed.emit()
	if reason != "":
		last_reason = reason
	if had_session:
		session_ended.emit(reason)


## Host: the codes friends can join with, best first. Each is
## {"kind": "home" | "tailscale" | "internet" | "here", "code": String}:
## "home" for the Wi-Fi (the first one most likely to work), "tailscale"
## for friends on the host's Tailscale network, "internet" once the router
## lets friends in (open_to_internet), "here" for this computer only (no
## network). "code" is the address itself when a code can't hold the port.
func join_codes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_host() or not is_active():
		return out
	for a in JoinCode.home_addresses():
		out.append({"kind": "home", "code": code_for(a)})
	var tailscale := JoinCode.tailscale_address()
	if tailscale != "":
		out.append({"kind": "tailscale", "code": code_for(tailscale)})
	if router.address != "":
		out.append({"kind": "internet", "code": code_for(router.address)})
	if out.is_empty():
		out.append({"kind": "here", "code": code_for("127.0.0.1")})
	return out


func code_for(address: String) -> String:
	var code := JoinCode.encode(address, port)
	return code if code != "" else "%s:%d" % [address, port]


## Host: asks the router to let friends from outside in (router_changed
## says when it has answered).
func open_to_internet() -> void:
	if is_active() and multiplayer.is_server() and not router.busy() and router.address == "":
		router.open(port)
		router_changed.emit()


## Host: everyone into the game (late joiners are sent straight in).
func start_game() -> void:
	if not is_active() or not multiplayer.is_server():
		return
	in_game = true
	_start.rpc()
	game_started.emit()


func _process(delta: float) -> void:
	if _joining:
		_join_left -= delta
		if _join_left <= 0.0:
			leave()
			join_failed.emit("No game answered. Check the code with the host, and that they're hosting.")


## A command-line option for testing: `--key=value` or `--key value`
## after `--`; "true" for a bare `--key`, "" when it isn't there.
static func arg(key: String) -> String:
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	for i in args.size():
		var a := args[i]
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
		if a == "--" + key:
			if i + 1 < args.size() and not args[i + 1].begins_with("--"):
				return args[i + 1]
			return "true"
	return ""


## "192.168.1.20:24681" -> ["192.168.1.20", 24681]; no port -> this
## game's port; empty -> this computer.
func split_address(address: String) -> Array:
	var text := address.strip_edges()
	if text == "" or text == "true":
		return ["127.0.0.1", port]
	if text.count(":") == 1 and text.get_slice(":", 1).is_valid_int():
		return [text.get_slice(":", 0), clampi(int(text.get_slice(":", 1)), 1, 65535)]
	return [text, port]


static func _clean_name(text: String, fallback: String) -> String:
	var cleaned := text.strip_edges().replace("\n", " ").left(18)
	return cleaned if cleaned != "" else fallback


func _on_peer_connected(_peer_id: int) -> void:
	pass


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server() or not players.has(peer_id):
		return
	players.erase(peer_id)
	_roster.rpc(players)
	roster_changed.emit()


func _on_connected() -> void:
	_hello.rpc_id(1, my_name, PROTOCOL)


func _on_connection_failed() -> void:
	leave()
	join_failed.emit("Couldn't reach that game. Check the code with the host.")


func _on_server_gone() -> void:
	leave("The host left the game.")


## A crew member's game introduces itself; the host gives it a slot.
@rpc("any_peer", "call_remote", "reliable")
func _hello(player_name: String, protocol: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	if protocol != PROTOCOL:
		_refused.rpc_id(peer, "That game is a different version of Ashfall Basin.")
		_drop_later(peer)
		return
	var slot := _free_slot()
	if slot < 0:
		_refused.rpc_id(peer, "That game already has %d players." % MAX_PLAYERS)
		_drop_later(peer)
		return
	players[peer] = {"name": _unique_name(_clean_name(player_name, "Crew %d" % slot)), "slot": slot}
	_roster.rpc(players)
	roster_changed.emit()
	if in_game:
		_start.rpc_id(peer)


func _free_slot() -> int:
	for slot in range(1, MAX_PLAYERS):
		var taken := false
		for info: Dictionary in players.values():
			if int(info.get("slot", -1)) == slot:
				taken = true
		if not taken:
			return slot
	return -1


func _unique_name(wanted: String) -> String:
	var names: Array = players.values().map(func(info: Dictionary) -> String: return str(info.get("name", "")))
	var out := wanted
	var n := 2
	while out in names:
		out = "%s %d" % [wanted, n]
		n += 1
	return out


func _drop_later(peer: int) -> void:
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if _peer != null and multiplayer.is_server():
			_peer.disconnect_peer(peer))


@rpc("authority", "call_remote", "reliable")
func _refused(reason: String) -> void:
	leave()
	join_failed.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _roster(list: Dictionary) -> void:
	players = list
	if _joining:
		_joining = false
		joined.emit()
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _start() -> void:
	in_game = true
	game_started.emit()


# --- Story calls and game messages -------------------------------------------------

## A crew member's game asks the host to make a story call: `target` is an
## autoload and `method` one FORWARDABLE lets through.
func forward(target: StringName, method: StringName, args: Array = []) -> void:
	if is_client():
		_host_call.rpc_id(1, target, method, args)


@rpc("any_peer", "call_remote", "reliable")
func _host_call(target: StringName, method: StringName, args: Array) -> void:
	if not multiplayer.is_server():
		return
	if not (FORWARDABLE.get(target, []) as Array).has(method):
		push_warning("Coop: refused %s.%s from %d" % [target, method, multiplayer.get_remote_sender_id()])
		return
	var node := get_node_or_null(NodePath("/root/" + String(target)))
	if node == null:
		return
	acting_peer = multiplayer.get_remote_sender_id()
	node.callv(method, args)
	acting_peer = 1


## Sends a game message to one player (`to` > 0), to everyone else (0) or,
## from a crew member's game, to the host (1). `reliable` false for
## positions and the like, where only the latest matters.
## A photo this player took: its file goes to every other game (CoopSession
## keeps it at the same path there), so the shared notebook shows it on
## every screen. `to` sends it to one player (a late joiner).
func share_photo(file: String, to: int = 0) -> void:
	if not is_active() or not FileAccess.file_exists(file):
		return
	var bytes := FileAccess.get_file_as_bytes(file)
	if bytes.size() > PHOTO_MAX_BYTES:
		push_warning("Coop: photo %s is too big to share" % file)
		return
	send("photo_file", [file, bytes], to)


## Where another player's photo may be written: in user://photos, a plain
## file name, a picture.
static func is_photo_path(file: String) -> bool:
	if not file.begins_with("user://photos/"):
		return false
	var name := file.trim_prefix("user://photos/")
	if name.is_empty() or name.contains("/") or name.contains("\\") or name.contains(".."):
		return false
	return name.get_extension().to_lower() in ["jpg", "png"]


func send(kind: String, data: Variant = null, to: int = 0, reliable: bool = true) -> void:
	if not is_active():
		return
	if to > 0 and not multiplayer.get_peers().has(to):
		return # They left (or were never here): nothing to send.
	if reliable:
		if to > 0:
			_message.rpc_id(to, kind, data)
		else:
			_message.rpc(kind, data)
	elif to > 0:
		_fast.rpc_id(to, kind, data)
	else:
		_fast.rpc(kind, data)


@rpc("any_peer", "call_remote", "reliable")
func _message(kind: String, data: Variant) -> void:
	_deliver(multiplayer.get_remote_sender_id(), kind, data)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _fast(kind: String, data: Variant) -> void:
	# Only the latest matters, so nothing waits for a listener.
	if not game_message.get_connections().is_empty():
		game_message.emit(multiplayer.get_remote_sender_id(), kind, data)


func _deliver(from: int, kind: String, data: Variant) -> void:
	if game_message.get_connections().is_empty():
		if _pending.size() < 256:
			_pending.append([from, kind, data])
		return
	game_message.emit(from, kind, data)


## The game scene is listening: hands over what came before it was.
func flush_pending() -> void:
	var waiting := _pending.duplicate()
	_pending.clear()
	for m: Array in waiting:
		game_message.emit(m[0], m[1], m[2])
