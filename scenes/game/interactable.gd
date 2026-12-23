class_name Interactable
extends Node3D
## Something Cal can use with E when they are close and looking at it: a prop,
## a person to talk to, a sample to collect or one of the cabin's fixtures.
## Using it emits `used` (the owner reacts: effects, dialogue) and then tells
## TaskManager, so a step's trigger sees the reaction's results.

signal used
## After TaskManager heard about the use; `mattered` is false if nothing
## advanced, so the owner can say so ("Only static.").
signal use_finished(mattered: bool)
## E was pressed but the use was refused (see `refusal`): why, for a toast.
signal refused(reason: String)

## TaskManager trigger type sent on use: "interact", "talk" or "collect".
@export var trigger_type: String = "interact"
## The spawn or fixed-object id the trigger names.
@export var target_id: String = ""
@export var prompt: String = "Use"
## Meters from Cal's eyes to this node within which E works.
@export var reach: float = 2.6
## How far off this node (in meters, at its distance) Cal can look and still
## pick it; small for things with others close by.
@export var aim_radius: float = 0.7
@export var enabled: bool = true
## Turn off after the first use.
@export var once: bool = false
## Show the text of a live task step that targets this object as the prompt.
@export var prompt_from_step: bool = false

## Whether the last use advanced a task, fired an event or ended the day.
var last_use_mattered: bool = false
## Optional: returns why using this is refused right now, or "" when it's
## allowed (the bed while the cabin door stands open). A refused use does
## nothing, not even tell TaskManager.
var refusal: Callable = Callable()
## Optional: takes over a use, given this Interactable; true when it did, and
## then TaskManager doesn't hear of it (co-op: lying down in a bunk waits for
## everyone before the story moves on).
var intercept: Callable = Callable()


func _ready() -> void:
	add_to_group(&"interactable")


## The prompt to show right now.
func current_prompt() -> String:
	if prompt_from_step:
		for entry: Dictionary in TaskManager.current_steps():
			var trigger: Dictionary = (entry.get("step", {}) as Dictionary).get("trigger", {})
			if trigger.get("type", "") == trigger_type and trigger.get("target", "") == target_id:
				return str(entry.get("text", prompt))
	return prompt


func use() -> void:
	if not enabled:
		return
	if refusal.is_valid():
		var reason := str(refusal.call())
		if reason != "":
			refused.emit(reason)
			return
	if intercept.is_valid() and bool(intercept.call(self)):
		last_use_mattered = true
		use_finished.emit(true)
		return
	if once:
		enabled = false
	used.emit()
	var key := "npc" if trigger_type == "talk" else "target"
	last_use_mattered = TaskManager.notify(trigger_type, {key: target_id, "once": once})
	if trigger_type == "collect":
		# A pickup can also be named by an interact trigger.
		last_use_mattered = TaskManager.notify("interact", {"target": target_id, "once": once}) or last_use_mattered
	use_finished.emit(last_use_mattered)
