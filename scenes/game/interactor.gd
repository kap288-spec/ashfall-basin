class_name Interactor
extends Node
## Finds the Interactable Cal is looking at within reach, shows its prompt and
## uses it on E.

signal focus_changed(target: Interactable, prompt: String)

var camera: Camera3D
var focused: Interactable
## Set while menus, cards or choices are up.
var blocked: bool = false
## Nothing can be used while this player's hands are busy (Player.busy).
var player: Player
## While set (Cal rides the quad), this is the only thing E can use, wherever
## Cal looks: unless they look right at one of `also` (the quad's headlight
## switch on the handlebars, for its driver).
var only: Interactable
var also: Array[Interactable] = []
var _prompt: String = ""


func _physics_process(_delta: float) -> void:
	if camera == null:
		camera = get_viewport().get_camera_3d()
		if camera == null:
			return
	var best: Interactable = null
	if not blocked and not _hands_busy():
		best = _find()
	var text := ""
	if best:
		text = best.current_prompt()
	if best != focused or text != _prompt:
		focused = best
		_prompt = text
		focus_changed.emit(focused, text)


func _find() -> Interactable:
	if only != null:
		var aimed := _aimed_at(also)
		if aimed:
			return aimed
		return only if is_instance_valid(only) and only.enabled else null
	return _aimed_at(get_tree().get_nodes_in_group(&"interactable"))


## The one of `candidates` Cal looks at within its reach, or null.
func _aimed_at(candidates: Array) -> Interactable:
	if candidates.is_empty() or camera == null:
		return null
	var eye := camera.global_position
	var forward := -camera.global_basis.z
	var best: Interactable = null
	var best_score := INF
	for node: Variant in candidates:
		var it := node as Interactable
		if it == null or not is_instance_valid(it) or not it.enabled or not it.is_visible_in_tree():
			continue
		# While a conversation runs E skips its lines, so no "Talk to" prompt.
		if it.trigger_type == "talk" and DialogueRunner.is_running():
			continue
		var to := it.global_position - eye
		var distance := to.length()
		if distance > it.reach:
			continue
		var angle := 0.0 if distance < 0.05 else forward.angle_to(to / distance)
		# Near things may be off-center; far ones must be looked at.
		if angle > atan2(it.aim_radius, distance) + deg_to_rad(10.0):
			continue
		var score := angle + distance * 0.08
		if score < best_score:
			best_score = score
			best = it
	return best


func _hands_busy() -> bool:
	return player != null and player.busy


func _unhandled_input(event: InputEvent) -> void:
	if blocked or _hands_busy() or focused == null or not event.is_action_pressed(&"interact"):
		return
	if focused.trigger_type == "talk" and DialogueRunner.is_running():
		return
	get_viewport().set_input_as_handled()
	focused.use()
