extends Node
## Checkpoint saves to JSON: the story state, the notebook and the day's task
## progress. The game saves at the start of each day, and during the day
## (now and then, and on the way out) with where Cal is in "extra"; snapshot() and
## restore() also keep an in-memory checkpoint before each climax, so a
## failed encounter restarts just before it.

signal saved(path: String)

const SAVE_PATH := "user://save.json"
const VERSION := 1

var path: String = SAVE_PATH


## The whole game state as one dictionary.
func snapshot(extra: Dictionary = {}) -> Dictionary:
	return {
		"version": VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"game_state": GameState.to_dict(),
		"notebook": Notebook.to_dict(),
		"tasks": TaskManager.to_dict(),
		"extra": extra.duplicate(true),
	}


## Puts a snapshot back. Returns false if it is not a usable save.
func restore(data: Dictionary) -> bool:
	if int(data.get("version", -1)) != VERSION or not data.has("game_state"):
		return false
	GameState.from_dict(data["game_state"])
	Notebook.from_dict(data.get("notebook", {}))
	TaskManager.from_dict(data.get("tasks", {}))
	return true


func save_game(extra: Dictionary = {}) -> bool:
	return save_data(snapshot(extra))


## Writes `data` (a snapshot, perhaps an earlier one) as the save.
func save_data(data: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: can't write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	saved.emit(path)
	return true


func has_save() -> bool:
	return not read_save().is_empty()


## The saved data, or an empty dictionary if there is none or it is unusable.
func read_save() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("SaveSystem: %s is damaged" % path)
		return {}
	var data: Dictionary = json.data
	if int(data.get("version", -1)) != VERSION:
		return {}
	return data


func load_game() -> bool:
	var data := read_save()
	return not data.is_empty() and restore(data)


func delete_save() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
