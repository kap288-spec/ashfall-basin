extends Node
## Story state: the day, flags, number stats (Ruth's trust, supplies, ...)
## and the items Cal carries. Evaluates the conditions and runs the effects
## of docs/content-format.md. Effects that need the world (dialogue, events,
## cards, teleports, ...) are passed on through effect_requested.

signal flag_changed(flag: String, value: Variant)
signal stat_changed(stat: String, value: float)
signal items_changed
## An effect another system carries out: dialogue, event, hint, time,
## teleport, weather, music, card or ending.
signal effect_requested(effect: Dictionary)

const DEFAULT_STATS: Dictionary[String, float] = {
	"ruth_trust": 0.0, "rook_trust": 0.0, "june_trust": 0.0, "supplies": 3.0,
}
## Effect keys that another system carries out.
const WORLD_EFFECTS: Array[String] = ["dialogue", "event", "hint", "time", "teleport", "weather", "music", "card", "ending"]

var day: int = 1
var flags: Dictionary = {}
var stats: Dictionary = DEFAULT_STATS.duplicate()
var items: Array[String] = []
## How the game scene starts: "new" (day 1) or "continue" (from the save).
## Set by the main menu; not saved.
var start_mode: String = "new"


func reset() -> void:
	day = 1
	flags.clear()
	stats = DEFAULT_STATS.duplicate()
	items.clear()
	items_changed.emit()


# --- Flags, stats, items -----------------------------------------------------------

func set_flag(flag: String, value: Variant = true) -> void:
	if flags.get(flag) == value and flags.has(flag):
		return
	flags[flag] = value
	flag_changed.emit(flag, value)


func get_flag(flag: String, default: Variant = null) -> Variant:
	return flags.get(flag, default)


## True when the flag is set to anything but false, 0, "" or nothing.
func is_set(flag: String) -> bool:
	return truthy(flags.get(flag))


static func truthy(value: Variant) -> bool:
	if value == null:
		return false
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT, TYPE_FLOAT:
			return value != 0
		TYPE_STRING, TYPE_STRING_NAME:
			return value != ""
	return true


func get_stat(stat: String) -> float:
	return float(stats.get(stat, 0.0))


func add_stat(stat: String, amount: float) -> void:
	stats[stat] = get_stat(stat) + amount
	stat_changed.emit(stat, stats[stat])


func has_item(item: String) -> bool:
	return item in items


func give_item(item: String) -> void:
	if item not in items:
		items.append(item)
		items_changed.emit()


func remove_item(item: String) -> void:
	if item in items:
		items.erase(item)
		items_changed.emit()


## Replaces Cal's kit (each day says what Cal carries).
func set_items(list: Array) -> void:
	items.clear()
	for item: Variant in list:
		items.append(str(item))
	items_changed.emit()


# --- Conditions and effects ---------------------------------------------------------

## True when every key of the condition holds (an empty condition always holds).
func check(condition: Variant) -> bool:
	if not condition is Dictionary:
		return true
	var c: Dictionary = condition
	if c.has("flag"):
		if c.has("value"):
			if not _same(flags.get(c["flag"], false), c["value"]):
				return false
		elif not is_set(c["flag"]):
			return false
	for flag: Variant in c.get("flags", []):
		if not is_set(str(flag)):
			return false
	for flag: Variant in c.get("not_flags", []):
		if is_set(str(flag)):
			return false
	if c.has("stat"):
		var value := get_stat(c["stat"])
		if c.has("min") and value < float(c["min"]):
			return false
		if c.has("max") and value > float(c["max"]):
			return false
	if c.has("clue") and not Notebook.has_clue(str(c["clue"])):
		return false
	for clue_id: Variant in c.get("clues", []):
		if not Notebook.has_clue(str(clue_id)):
			return false
	if c.has("any"):
		var any_holds := false
		for sub: Variant in c["any"]:
			if check(sub):
				any_holds = true
				break
		if not any_holds:
			return false
	return true


static func _same(a: Variant, b: Variant) -> bool:
	var numbers := [TYPE_INT, TYPE_FLOAT]
	if typeof(a) in numbers and typeof(b) in numbers:
		return is_equal_approx(float(a), float(b))
	if typeof(a) == TYPE_BOOL or typeof(b) == TYPE_BOOL:
		return truthy(a) == truthy(b)
	return str(a) == str(b)


## Runs effects in order. State changes happen here; the rest is requested
## from the world through effect_requested.
func apply(effects: Variant) -> void:
	if not effects is Array:
		return
	for effect: Variant in effects:
		if not effect is Dictionary:
			continue
		var e: Dictionary = effect
		if e.has("set"):
			set_flag(str(e["set"]), e.get("value", true))
		if e.has("add"):
			add_stat(str(e["add"]), float(e.get("value", 1.0)))
		if e.has("clue"):
			Notebook.add_clue(str(e["clue"]))
		if e.has("item"):
			give_item(str(e["item"]))
		if e.has("remove_item"):
			remove_item(str(e["remove_item"]))
		if e.has("note"):
			Notebook.add_note(str(e["note"]))
		for key in WORLD_EFFECTS:
			if e.has(key):
				effect_requested.emit({key: e[key]})


# --- Endings -----------------------------------------------------------------------

## The ending to play: {"ending": the ending's data, "cards": every card to show}.
func choose_ending() -> Dictionary:
	var data := Content.endings()
	var chosen: Dictionary = {}
	for ending: Dictionary in data.get("endings", []):
		if check(ending.get("if", {})):
			chosen = ending
			break
	var cards: Array = []
	cards.append_array(chosen.get("cards", []))
	for card: Dictionary in data.get("epilogue", []):
		if check(card.get("if", {})):
			cards.append(card.get("card", ""))
	return {"ending": chosen, "cards": cards}


# --- Saving -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"day": day, "flags": flags.duplicate(true), "stats": stats.duplicate(), "items": items.duplicate()}


func from_dict(data: Dictionary) -> void:
	day = int(data.get("day", 1))
	flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	stats = DEFAULT_STATS.duplicate()
	var saved: Dictionary = data.get("stats", {})
	for key: String in saved:
		stats[key] = float(saved[key])
	items.clear()
	for item: Variant in data.get("items", []):
		items.append(str(item))
	items_changed.emit()
