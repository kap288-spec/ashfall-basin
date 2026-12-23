extends Node
## Plays conversations from data/dialogue/<id>.json (see
## docs/content-format.md). It only walks the graph and runs effects; the
## dialogue box shows the lines, times them and calls advance() and choose().
## A conversation started while another runs waits its turn, and so does one
## started while another is ending (from a `finished` handler, such as a
## dialogue_done event): it begins once everyone has heard that the other one
## ended, so no listener mistakes the new one's first line for the old one's.
##
## Co-op: only the host's game walks the graph. A crew member's game sends
## its starts and choices there and shows what the host's game sends back
## through the mirror_* calls (CoopSession), which emit the same signals, so
## the dialogue box and voices work the same. Choices belong to `chooser`:
## the player whose action started the conversation (Cal for calls).

signal started(id: String)
## A line to show. `radio` lines get static and a short delay.
signal line(speaker: String, text: String, radio: bool)
## Choices to offer: [{"text", "silent"}]. `timeout` > 0 means timed.
signal choices_offered(choices: Array, timeout: float)
signal finished(id: String)
## Everything was stopped (a load or a checkpoint), with no `finished`.
signal stopped

var current_id: String = ""
## The node of the line on screen.
var current_node: String = ""
var _data: Dictionary = {}
var _node: Dictionary = {}
var _offered: Array[Dictionary] = []
var _waiting_choice: bool = false
var _queue: Array[String] = []
## True while `finished` is being sent.
var _ending: bool = false
## Co-op: the peer id of the player who makes this conversation's choices
## (1 is the host, Cal).
var chooser: int = 1


func is_running() -> bool:
	return current_id != ""


## Running, or another conversation is waiting to start.
func is_busy() -> bool:
	return is_running() or not _queue.is_empty()


func is_waiting_for_choice() -> bool:
	return _waiting_choice


## Starts a conversation, or queues it behind the one running.
func start(id: String) -> void:
	if id == "":
		return
	if Coop.forwarding():
		Coop.forward(&"DialogueRunner", &"start", [id])
		return
	if is_running() or _ending:
		if id != current_id and id not in _queue:
			_queue.append(id)
		return
	_data = Content.dialogue(id)
	current_id = id
	chooser = Coop.acting_peer
	started.emit(id)
	var nodes: Dictionary = _data.get("nodes", {})
	if nodes.is_empty() or not nodes.has(_data.get("start", "")):
		push_warning("DialogueRunner: missing or empty dialogue '%s'" % id)
		_finish()
		return
	_enter(_data["start"])


## Stops everything, including queued conversations (used when loading).
func stop_all() -> void:
	_queue.clear()
	if is_running():
		current_id = ""
		_data = {}
		_node = {}
		_waiting_choice = false
		stopped.emit()


## True when this player makes the current conversation's choices (always,
## out of co-op; and when whoever should has left the game).
func chooser_is_me() -> bool:
	return not Coop.is_active() or chooser == Coop.my_id() \
		or (Coop.is_host() and not Coop.players.has(chooser))


## The recorded voice of the line on screen, or null if it has none yet:
## audio/voice/<dialogue id>/<node id>.ogg (docs/content-format.md, "Voice").
func current_voice() -> AudioStream:
	return voice_for(current_id, current_node)


static func voice_for(dialogue_id: String, node_id: String) -> AudioStream:
	var path := "res://audio/voice/%s/%s.ogg" % [dialogue_id, node_id]
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


## Whether the current line comes over the radio. A line's own "radio" wins
## over its dialogue's (someone standing beside Cal during a radio call).
func is_radio(speaker: String) -> bool:
	if _node.has("radio"):
		return bool(_node["radio"]) and speaker != "cal"
	if _data.has("radio"):
		return bool(_data["radio"]) and speaker != "cal"
	return bool(Content.character(speaker).get("radio", false))


## The dialogue box is done showing the current line.
func advance() -> void:
	if not is_running() or _waiting_choice or Coop.is_client():
		# In co-op the host's game paces the lines.
		return
	_after_line()


## Picks a choice by its index in the offered list; -1 means time ran out.
func choose(index: int) -> void:
	if not _waiting_choice:
		return
	if Coop.forwarding():
		Coop.forward(&"DialogueRunner", &"choose", [index])
		return
	if Coop.is_active() and Coop.acting_peer != chooser and Coop.players.has(chooser):
		return
	_waiting_choice = false
	var next: String = ""
	if index < 0 or index >= _offered.size():
		next = str(_node.get("timeout_next", ""))
		if next == "":
			for c in _offered:
				if c.get("silent", false):
					GameState.apply(c.get("effects", []))
					next = str(c.get("next", ""))
					break
	else:
		var choice := _offered[index]
		GameState.apply(choice.get("effects", []))
		next = str(choice.get("next", ""))
	if next == "" or not (_data.get("nodes", {}) as Dictionary).has(next):
		_finish()
	else:
		_enter(next)


# --- Co-op: showing the host's conversation ----------------------------------------

func mirror_start(id: String, by: int) -> void:
	_queue.clear()
	current_id = id
	current_node = ""
	chooser = by
	_waiting_choice = false
	started.emit(id)


func mirror_line(id: String, node_id: String, speaker: String, text: String, radio: bool) -> void:
	if current_id != id:
		mirror_start(id, chooser)
	current_node = node_id
	_waiting_choice = false
	line.emit(speaker, text, radio)


func mirror_choices(id: String, choices: Array, timeout: float, by: int) -> void:
	if current_id != id:
		mirror_start(id, by)
	chooser = by
	_waiting_choice = true
	choices_offered.emit(choices, timeout)


func mirror_finish(id: String) -> void:
	if current_id == "":
		return
	current_id = ""
	current_node = ""
	_waiting_choice = false
	_ending = true
	finished.emit(id)
	_ending = false


func mirror_stop() -> void:
	stop_all()
	current_node = ""


func _enter(node_id: String) -> void:
	var nodes: Dictionary = _data.get("nodes", {})
	var guard := 0
	while guard < 64:
		guard += 1
		if not nodes.has(node_id):
			_finish()
			return
		_node = nodes[node_id]
		if _node.has("if") and not GameState.check(_node["if"]):
			if not _node.has("else") and not _node.has("next"):
				_finish()
				return
			node_id = str(_node.get("else", _node.get("next", "")))
			continue
		break
	GameState.apply(_node.get("effects", []))
	if not is_running():
		return
	if _node.has("text") and str(_node["text"]) != "":
		current_node = node_id
		var speaker := str(_node.get("speaker", ""))
		line.emit(speaker, str(_node["text"]), is_radio(speaker))
	else:
		_after_line()


func _after_line() -> void:
	if _node.has("choices"):
		_offered.clear()
		for c: Dictionary in _node["choices"]:
			if GameState.check(c.get("if", {})):
				_offered.append(c)
		if _offered.is_empty():
			_finish()
			return
		_waiting_choice = true
		var shown: Array = []
		for c in _offered:
			shown.append({"text": c.get("text", ""), "silent": c.get("silent", false)})
		choices_offered.emit(shown, float(_node.get("timeout", 0.0)))
	elif _node.get("end", false) or not _node.has("next"):
		_finish()
	else:
		_enter(str(_node["next"]))


func _finish() -> void:
	var id := current_id
	current_id = ""
	_data = {}
	_node = {}
	_waiting_choice = false
	_ending = true
	finished.emit(id)
	_ending = false
	if not _queue.is_empty() and not is_running():
		start(_queue.pop_front())
