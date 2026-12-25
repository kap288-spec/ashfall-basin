class_name Content
extends RefCounted
## Reads the story data under data/ (see docs/content-format.md) and caches
## it. Everything is loaded on first use; nothing is compiled in.

const DATA_DIR := "res://data/"

## The vocabulary docs/content-format.md allows. The validator checks the
## story files against these lists, and the game ignores anything else.
const TRIGGER_TYPES: Array[String] = [
	"reach", "interact", "talk", "dialogue_done", "flag", "photo", "collect",
	"telemetry", "locate", "hour", "survive", "minigame",
]
const EFFECT_KEYS: Array[String] = [
	"set", "add", "clue", "item", "remove_item", "event", "dialogue", "note", "hint",
	"time", "teleport", "weather", "music", "card", "ending", "photo",
]
## Pictures the "photo" effect can show (art/textures/ui/trail_cam/<id>.png,
## rendered by scripts/tools/render_trail_cam_photos.gd).
const PHOTO_DIR := "res://art/textures/ui/trail_cam/"
const SPAWN_TYPES: Array[String] = ["npc", "prop", "collar", "animal", "sample", "subject", "pickup"]
const PROPS: Array[String] = [
	"logbook", "cabin_radio", "bed", "notebook", "trail_camera", "bait_pile", "elk_carcass",
	"deer_cache", "wolf_carcasses", "collar_sack", "cut_collar", "paw_bag", "tent", "torn_tent",
	"campfire", "food_cache", "blood_trail", "skeleton", "letter", "raven_skull_note",
	"supply_crate", "helicopter", "truck", "drill_rig", "totem", "wind_chimes", "rifle_shell",
	"sign", "lantern", "snowed_elk", "food_bag", "log_seat", "survey_map", "card_reader",
	"look_spot", "raven_skull_door", "wolf_den", "totem_ring",
]
## Where a spawn's "mount" can hang a prop: a marker that moves with what it
## is on (the research cabin's door: the prop swings with it).
const MOUNTS: Array[String] = ["cabin_door"]
const ITEMS: Array[String] = [
	"radio", "map", "compass", "telemetry", "camera", "bear_spray", "headlamp",
	"first_aid_kit", "sample_kit", "air_horn", "satellite_messenger", "food_bag", "trail_cameras",
]
## Flags the game's code sets, not the story data (see docs/story-flags.md).
## The game also sets "<encounter>_noticed", "_sprayed" and "_survived" for
## every encounter animal; those the story reads are listed here.
const CODE_FLAGS: Array[String] = [
	"food_stored", "screen_door_torn",
	"bait_pile_bear_noticed", "bait_pile_bear_sprayed", "bait_pile_bear_survived",
]
const ANIMAL_KINDS: Array[String] = [
	"grizzly", "black_bear", "cougar", "wolf", "wolf_pack", "elk", "moose", "raven_flock",
	"mule_deer", "wolverine", "rattlesnake", "mountain_goat",
]
const NPC_LOOKS: Array[String] = [
	"ranger", "outfitter", "old_woman", "hermit", "hiker", "backpacker", "pilot", "geologist", "suit",
	"young_man", "injured",
]
const EVENTS: Array[String] = [
	"wolves_howl", "watcher_appears", "black_bear_raid", "lightning_storm", "helicopter_arrives",
	"helicopter_leaves", "widowmakers", "cougar_stalk", "wolverine_charge", "bats_swarm",
	"mine_collapse", "gunshot", "hollis_mauled", "flash_flood", "radio_dies", "cornice_break",
	"rook_draws_bear", "vomit", "bear_moves_off",
]
const MINIGAMES: Array[String] = ["first_aid_theo", "clean_danny_wound"]
const WEATHER: Array[String] = ["clear", "haze", "storm", "snow", "blizzard"]
const MUSIC: Array[String] = ["calm", "uneasy", "tense", "threat", "silent"]
const LAST_DAY := 13


## The day asked for on the command line, clamped to the story's days, or 0
## when none was. Takes `-- --day=N` (the documented form), and also `--day=N`
## or `--day N` without the `--`, since Godot passes those through as well.
static func command_line_day() -> int:
	return day_from_args(OS.get_cmdline_user_args() + OS.get_cmdline_args())


static func day_from_args(args: PackedStringArray) -> int:
	for i in args.size():
		var arg := args[i].strip_edges()
		var value := ""
		if arg.begins_with("--day="):
			value = arg.trim_prefix("--day=")
		elif arg == "--day" and i + 1 < args.size():
			value = args[i + 1]
		value = value.strip_edges()
		if value.is_valid_int():
			return clampi(value.to_int(), 1, LAST_DAY)
	return 0

## Books read in the reading view: data/<id>.json (docs/content-format.md,
## "Books"). A prop spawn's "read" names one.
const BOOKS: Array[String] = ["logbook"]
## The handwriting styles, inks and page stains a book can use.
const BOOK_STYLES: Array[String] = ["print", "felt", "scrawl"]
const BOOK_INKS: Array[String] = ["blue_ballpoint", "black_ballpoint", "red_ballpoint", "green_felt", "pencil"]
const BOOK_STAINS: Array[String] = ["coffee", "water", "foxing"]

## Voice direction (data/voice_direction.json): how each line is to be recorded.
const VOICE_DIRECTION_PATH := DATA_DIR + "voice_direction.json"
const VOICE_PACES: Array[String] = ["slow", "normal", "fast"]
const VOICE_STYLES: Array[String] = ["normal", "soft", "whisper", "shout"]
## The sound tags the speech engine understands inside "say".
const VOICE_TAGS: Array[String] = [
	"[laugh]", "[chuckle]", "[sigh]", "[cough]", "[gasp]", "[groan]", "[sniff]",
	"[clear throat]", "[crying]", "[shush]",
]

static var _cache: Dictionary = {}


static func load_json(path: String) -> Variant:
	if _cache.has(path):
		return _cache[path]
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		push_error("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	_cache[path] = json.data
	return json.data


## Forget cached files, so edited data is read again.
static func clear_cache() -> void:
	_cache.clear()


static func places() -> Dictionary:
	var data: Variant = load_json(DATA_DIR + "places.json")
	return data.get("places", {}) if data is Dictionary else {}


## A place's ground position (y = 0) and zone, or an empty dictionary.
static func place(place_name: String) -> Dictionary:
	return places().get(place_name, {})


static func place_xz(place_name: String) -> Vector2:
	var p := place(place_name)
	return Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0)))


static func day_path(day: int) -> String:
	return DATA_DIR + "days/day%02d.json" % day


static func day(number: int) -> Dictionary:
	var data: Variant = load_json(day_path(number))
	return data if data is Dictionary else {}


static func dialogue_path(id: String) -> String:
	return DATA_DIR + "dialogue/%s.json" % id


static func dialogue(id: String) -> Dictionary:
	var data: Variant = load_json(dialogue_path(id))
	return data if data is Dictionary else {}


static func clues() -> Dictionary:
	var data: Variant = load_json(DATA_DIR + "clues.json")
	return data if data is Dictionary else {}


static func clue(id: String) -> Dictionary:
	for c: Dictionary in clues().get("clues", []):
		if c.get("id", "") == id:
			return c
	return {}


static func questions() -> Array:
	return clues().get("questions", [])


static func characters() -> Dictionary:
	var result := {}
	var data: Variant = load_json(DATA_DIR + "characters.json")
	if data is Dictionary:
		for c: Dictionary in data.get("characters", []):
			result[c.get("id", "")] = c
	return result


static func character(id: String) -> Dictionary:
	return characters().get(id, {})


static func endings() -> Dictionary:
	var data: Variant = load_json(DATA_DIR + "endings.json")
	return data if data is Dictionary else {}


## The Ashfall pack for the notebook's Pack tab (data/pack.json).
static func pack() -> Dictionary:
	var data: Variant = load_json(DATA_DIR + "pack.json")
	return data if data is Dictionary else {}


## A wolf's status now: the last entry of its "status" list whose "if"
## holds ({"tag", "text"}), or an empty dictionary.
static func wolf_status(wolf: Dictionary) -> Dictionary:
	# GameState by lookup: this class is also compiled by -s tools, which
	# can't name autoloads.
	var tree := Engine.get_main_loop() as SceneTree
	var state: Node = tree.root.get_node_or_null(^"/root/GameState") if tree else null
	var chosen: Dictionary = {}
	for entry: Variant in wolf.get("status", []):
		if entry is Dictionary and (state == null or state.call(&"check", (entry as Dictionary).get("if", {}))):
			chosen = entry
	return chosen


## The voice direction file, or null if there is none.
static func voice_direction() -> Variant:
	return load_json(VOICE_DIRECTION_PATH)


static func book_path(id: String) -> String:
	return DATA_DIR + "%s.json" % id


## A book (an id from BOOKS), or an empty dictionary.
static func book(id: String) -> Dictionary:
	if id not in BOOKS:
		return {}
	var data: Variant = load_json(book_path(id))
	return data if data is Dictionary else {}


## The spawn that keeps the logbook on the cabin desk every day, from
## data/logbook.json "desk": a prop that opens the book and does nothing
## else. Empty if the book names no desk.
static func standing_logbook() -> Dictionary:
	var desk: Dictionary = book("logbook").get("desk", {})
	if desk.is_empty():
		return {}
	return {"type": "prop", "scene": "logbook", "id": "logbook", "place": str(desk.get("place", "")),
		"interact": str(desk.get("interact", "")), "read": "logbook"}
