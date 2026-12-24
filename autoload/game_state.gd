extends Node
## Story state: the day, flags, number stats (Ruth's trust, supplies, ...),
## the items Cal carries (and how many, for things Cal carries several of)
## and the things Cal has put up in the world. Evaluates the conditions and
## runs the effects of docs/content-format.md. Effects that need the world
## (dialogue, events, cards, teleports, ...) are passed on through
## effect_requested.

signal flag_changed(flag: String, value: Variant)
signal stat_changed(stat: String, value: float)
signal items_changed
## Something Cal put up was recorded, or the record was put back from a save.
signal placed_changed
## An effect another system carries out: dialogue, event, hint, time,
## teleport, weather, music, card or ending.
signal effect_requested(effect: Dictionary)

const DEFAULT_STATS: Dictionary[String, float] = {
	"ruth_trust": 0.0, "rook_trust": 0.0, "june_trust": 0.0, "supplies": 3.0,
}
## Things there is only one of, carried in someone's arms: in co-op only the
## player who took it has it in hand (holders), not the whole crew.
const SINGLE_ITEMS: Array[String] = ["food_bag"]
## Effect keys that another system carries out.
const WORLD_EFFECTS: Array[String] = ["dialogue", "event", "hint", "time", "teleport", "weather", "music", "card", "ending",
	"photo"]

var day: int = 1
var flags: Dictionary = {}
var stats: Dictionary = DEFAULT_STATS.duplicate()
var items: Array[String] = []
## How many Cal carries of an item given with a count (item id -> count),
## such as the day 3 trail cameras. A carried item not listed here is one.
var counts: Dictionary[String, int] = {}
## What Cal has put up in the world (a prop spawn's id -> {"scene", "place"}),
## such as the trail cameras strapped up on day 3. It stays there for the
## rest of the story.
var placed: Dictionary = {}
## Co-op: who carries each of SINGLE_ITEMS (item id -> player slot, 0 for
## the host). Solo it's always slot 0.
var holders: Dictionary[String, int] = {}
## How the game scene starts: "new" (day 1), "continue" (from the save),
## "day" (the morning of GameState.day, from the command line's `--day=N`)
## or "crew" (a co-op crew member's game, which waits for the host's day).
## Set by the main menu; not saved.
var start_mode: String = "new"


func reset() -> void:
	day = 1
	flags.clear()
	stats = DEFAULT_STATS.duplicate()
	items.clear()
	counts.clear()
	holders.clear()
	placed.clear()
	items_changed.emit()
	placed_changed.emit()


# --- Flags, stats, items -----------------------------------------------------------

## In co-op a crew member's game sends each change to the host's game,
## which runs the story (Coop.forward), and makes the pure state changes at
## once too so its HUD keeps up; the host's state then comes back.
func set_flag(flag: String, value: Variant = true) -> void:
	if Coop.forwarding():
		Coop.forward(&"GameState", &"set_flag", [flag, value])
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
	if Coop.forwarding():
		Coop.forward(&"GameState", &"add_stat", [stat, amount])
	stats[stat] = get_stat(stat) + amount
	stat_changed.emit(stat, stats[stat])


func has_item(item: String) -> bool:
	return item in items


## How many of `item` Cal carries: its count if it was given with one,
## otherwise 1 while carried; 0 when Cal has none.
func item_count(item: String) -> int:
	if item not in items:
		return 0
	return counts.get(item, 1)


## Whether this player has `item` in hand: has_item, and for one of
## SINGLE_ITEMS, this player is the one carrying it (a holder who left the
## game passes it to the host).
func carries(item: String) -> bool:
	return has_item(item) and (item not in SINGLE_ITEMS or holder_slot(item) == Coop.my_slot())


## The slot of the player carrying one of SINGLE_ITEMS: whoever took it, or
## the host (0) when nobody in the game has that slot.
func holder_slot(item: String) -> int:
	var slot := int(holders.get(item, 0))
	if slot == 0 or not Coop.is_active():
		return 0
	for info: Dictionary in Coop.players.values():
		if int(info.get("slot", -1)) == slot:
			return slot
	return 0


## Gives Cal `item`; with a `count`, that many more of it. One of
## SINGLE_ITEMS goes to the player whose action gave it.
func give_item(item: String, count: int = 0) -> void:
	if Coop.forwarding():
		Coop.forward(&"GameState", &"give_item", [item, count])
	var changed := false
	if item not in items:
		items.append(item)
		if item in SINGLE_ITEMS:
			holders[item] = Coop.my_slot() if Coop.forwarding() else Coop.slot_of(Coop.acting_peer)
		changed = true
	if count > 0:
		counts[item] = counts.get(item, 0) + count
		changed = true
	if changed:
		items_changed.emit()


## Uses up one of `item`: the last one (or one of an item without a count)
## leaves Cal's kit. False if Cal has none.
func use_one(item: String) -> bool:
	var left := item_count(item) - 1
	if left < 0:
		return false
	if Coop.forwarding():
		Coop.forward(&"GameState", &"use_one", [item])
	if left > 0:
		counts[item] = left
	else:
		counts.erase(item)
		holders.erase(item)
		items.erase(item)
	items_changed.emit()
	return true


func remove_item(item: String) -> void:
	if Coop.forwarding():
		Coop.forward(&"GameState", &"remove_item", [item])
	counts.erase(item)
	holders.erase(item)
	if item in items:
		items.erase(item)
		items_changed.emit()


## Replaces Cal's kit (each day says what Cal carries).
func set_items(list: Array) -> void:
	items.clear()
	counts.clear()
	holders.clear()
	for item: Variant in list:
		items.append(str(item))
	items_changed.emit()


## Records that Cal put up the prop spawn `id` (its scene, at its place).
func place_thing(id: String, scene: String, place: String) -> void:
	if Coop.forwarding():
		Coop.forward(&"GameState", &"place_thing", [id, scene, place])
	placed[id] = {"scene": scene, "place": place}
	placed_changed.emit()


func is_placed(id: String) -> bool:
	return placed.has(id)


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
## from the world through effect_requested. In co-op only the host's game
## runs them: a crew member's game sends them there.
func apply(effects: Variant) -> void:
	if not effects is Array:
		return
	if Coop.forwarding():
		Coop.forward(&"GameState", &"apply", [effects])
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
			give_item(str(e["item"]), int(e.get("count", 0)))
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
	return {"day": day, "flags": flags.duplicate(true), "stats": stats.duplicate(), "items": items.duplicate(),
		"counts": counts.duplicate(), "holders": holders.duplicate(), "placed": placed.duplicate(true)}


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
	counts.clear()
	var saved_counts: Dictionary = data.get("counts", {})
	for item: Variant in saved_counts:
		if str(item) in items and int(saved_counts[item]) > 0:
			counts[str(item)] = int(saved_counts[item])
	holders.clear()
	var saved_holders: Dictionary = data.get("holders", {})
	for item: Variant in saved_holders:
		if str(item) in items:
			holders[str(item)] = int(saved_holders[item])
	placed.clear()
	var saved_placed: Dictionary = data.get("placed", {})
	for id: Variant in saved_placed:
		var thing: Variant = saved_placed[id]
		if thing is Dictionary:
			placed[str(id)] = {"scene": str(thing.get("scene", "")), "place": str(thing.get("place", ""))}
	items_changed.emit()
	placed_changed.emit()
