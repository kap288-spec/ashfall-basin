class_name ContentValidator
extends RefCounted
## Checks the story data against docs/content-format.md: every reference
## resolves (dialogue ids, nodes, places, clues, items, events, books), every
## flag that is read is set somewhere, and the books' pages are well formed. Run it with
## scripts/tools/validate_content.gd, or through the unit tests.

var errors: PackedStringArray = []
var warnings: PackedStringArray = []
var _flags_set: Dictionary = {}
var _flags_read: Dictionary = {} ## flag -> where it is read
var _dialogues_used: Dictionary = {}
var _clue_ids: Dictionary = {}
var _characters: Dictionary = {}
## Prop scene -> the names of its anchors ("feed" for its Anchor_feed).
var _anchors: Dictionary = {}


func run() -> bool:
	Content.clear_cache()
	errors.clear()
	warnings.clear()
	_characters = Content.characters()
	if _characters.is_empty():
		errors.append("data/characters.json: missing or empty")
	for c: Dictionary in Content.clues().get("clues", []):
		_clue_ids[c.get("id", "")] = true
	if _clue_ids.is_empty():
		errors.append("data/clues.json: no clues")
	for day in range(1, Content.LAST_DAY + 1):
		_check_day(day)
	for id: String in _dialogues_used.keys():
		_check_dialogue(id)
	_check_questions()
	_check_endings()
	_check_pack()
	for id in Content.BOOKS:
		check_book(id, Content.book(id))
	if FileAccess.file_exists(Content.VOICE_DIRECTION_PATH):
		check_voice_direction(Content.voice_direction())
	for flag: String in _flags_read:
		if not _flags_set.has(flag) and flag not in Content.CODE_FLAGS:
			errors.append("flag '%s' is read (%s) but never set" % [flag, _flags_read[flag]])
	return errors.is_empty()


func _check_day(day: int) -> void:
	var where := "day%02d" % day
	var data := Content.day(day)
	if data.is_empty():
		errors.append("%s: missing %s" % [where, Content.day_path(day)])
		return
	if int(data.get("day", -1)) != day:
		errors.append("%s: \"day\" should be %d" % [where, day])
	_check_place(data.get("start_place", ""), where + ".start_place")
	if data.has("quad_place"):
		_check_place(data["quad_place"], where + ".quad_place")
	if data.has("cabin_door") and str(data["cabin_door"]) not in ["open", "shut"]:
		errors.append("%s.cabin_door: '%s' is not open or shut" % [where, data["cabin_door"]])
	for item: String in data.get("items", []):
		if item not in Content.ITEMS:
			errors.append("%s: unknown item '%s'" % [where, item])
	if data.get("weather", "clear") not in Content.WEATHER:
		errors.append("%s: unknown weather '%s'" % [where, data.get("weather")])
	if data.get("music", "calm") not in Content.MUSIC:
		errors.append("%s: unknown music '%s'" % [where, data.get("music")])
	_check_effects(data.get("on_start", []), where + ".on_start")
	if data.has("prologue"):
		var cards: Variant = data["prologue"]
		if not cards is Array or (cards as Array).is_empty():
			errors.append(where + ".prologue: must be a list of cards")
		else:
			for card: Variant in cards:
				if not card is Dictionary or str((card as Dictionary).get("title", "")) == "" or str((card as Dictionary).get("text", "")) == "":
					errors.append(where + ".prologue: every card needs a \"title\" and a \"text\"")
	var spawn_ids := {}
	for spawn: Dictionary in data.get("spawns", []):
		_check_spawn(spawn, where)
		_check_spawn_spot(spawn, where, spawn_ids)
		spawn_ids[spawn.get("id", "")] = spawn
	# Who arrives aboard the day's helicopter: it must be one of its spawns.
	for spawn: Dictionary in data.get("spawns", []):
		if spawn.has("aboard"):
			var vehicle: Dictionary = spawn_ids.get(spawn["aboard"], {})
			if str(vehicle.get("scene", "")) != "helicopter":
				errors.append("%s.spawn %s: aboard '%s', which is not a helicopter spawned that day" % [where, spawn.get("id", "?"), spawn["aboard"]])
	# The logbook lies on the cabin desk every day (Content.standing_logbook).
	var desk := Content.standing_logbook()
	if not desk.is_empty() and not spawn_ids.has(desk["id"]):
		spawn_ids[desk["id"]] = desk
	var earlier_tasks: Array[String] = []
	for task: Dictionary in data.get("tasks", []):
		var tw := "%s.task %s" % [where, task.get("id", "?")]
		if (task.get("steps", []) as Array).is_empty():
			errors.append(tw + ": no steps")
		_check_after(task, tw, earlier_tasks)
		earlier_tasks.append(str(task.get("id", "")))
		for step: Dictionary in task.get("steps", []):
			_check_trigger(step.get("trigger", {}), tw, spawn_ids)
			_check_effects(step.get("effects", []), tw)
			_check_markers(step, tw)
		_check_effects(task.get("effects", []), tw)
	for event: Dictionary in data.get("events", []):
		var ew := "%s.event %s" % [where, event.get("id", "?")]
		_check_trigger(event.get("trigger", {}), ew, spawn_ids)
		_check_condition(event.get("if", {}), ew)
		_check_effects(event.get("effects", []), ew)
	if data.has("evening_call"):
		_use_dialogue(data["evening_call"], where + ".evening_call")
	var end: Dictionary = data.get("end", {})
	if end.is_empty():
		errors.append(where + ": no \"end\"")
	else:
		_check_trigger(end.get("trigger", {}), where + ".end", spawn_ids)
		_check_effects(end.get("effects", []), where + ".end")
		_check_markers(end, where + ".end")


## A task's optional "after": ids of tasks listed before it, which must be
## done before it starts.
func _check_after(task: Dictionary, where: String, earlier: Array[String]) -> void:
	if not task.has("after"):
		return
	var after: Variant = task["after"]
	if not after is Array:
		errors.append(where + ": \"after\" must be a list of task ids")
		return
	for id: Variant in after:
		if str(id) not in earlier:
			errors.append("%s: \"after\" names '%s', which is not a task listed before it" % [where, id])


## A step's (or the end's) optional "markers": a list of place ids.
func _check_markers(owner: Dictionary, where: String) -> void:
	if not owner.has("markers"):
		return
	var markers: Variant = owner["markers"]
	if not markers is Array:
		errors.append(where + ": \"markers\" must be a list of place ids")
		return
	for place: Variant in markers:
		_check_place(place, where + ".markers")


func _check_spawn(spawn: Dictionary, where: String) -> void:
	var type: String = spawn.get("type", "")
	var sw := "%s.spawn %s" % [where, spawn.get("id", type)]
	if type not in Content.SPAWN_TYPES:
		errors.append("%s: unknown spawn type '%s'" % [sw, type])
	_check_place(spawn.get("place", ""), sw)
	if spawn.has("scene") and spawn["scene"] not in Content.PROPS:
		errors.append("%s: unknown prop scene '%s'" % [sw, spawn["scene"]])
	if type == "prop" and not spawn.has("scene"):
		errors.append(sw + ": prop without scene")
	if spawn.has("mount"):
		if type != "prop":
			errors.append(sw + ": only a prop can be mounted")
		if str(spawn["mount"]) not in Content.MOUNTS:
			errors.append("%s: unknown mount '%s'" % [sw, spawn["mount"]])
	if type == "animal" and spawn.get("kind", "") not in Content.ANIMAL_KINDS:
		errors.append("%s: unknown animal kind '%s'" % [sw, spawn.get("kind")])
	if type == "npc":
		if spawn.get("look", "hiker") not in Content.NPC_LOOKS:
			errors.append("%s: unknown npc look '%s'" % [sw, spawn.get("look")])
		if not _characters.has(spawn.get("id", "")):
			warnings.append("%s: npc id '%s' is not in characters.json" % [sw, spawn.get("id")])
		if spawn.has("talk"):
			_use_dialogue(spawn["talk"], sw)
	if spawn.has("clue"):
		_check_clue(spawn["clue"], sw)
	if spawn.has("read"):
		if type != "prop":
			errors.append(sw + ": only a prop can be read")
		if str(spawn["read"]) not in Content.BOOKS:
			errors.append("%s: unknown book '%s'" % [sw, spawn["read"]])
		if spawn.has("once"):
			warnings.append(sw + ": a book can always be read again, so \"once\" is ignored")
	if spawn.has("from_item"):
		if type != "prop":
			errors.append(sw + ": only a prop can be put up from an item")
		if str(spawn["from_item"]) not in Content.ITEMS:
			errors.append("%s: unknown item '%s'" % [sw, spawn["from_item"]])
		if spawn.has("read"):
			errors.append(sw + ": a book can't be put up from an item")
		if spawn.has("once"):
			warnings.append(sw + ": a stake is done with once its thing is up, so \"once\" is ignored")
	_check_effects(spawn.get("effects", []), sw)
	_check_condition(spawn.get("if", {}), sw)


## Where a spawn goes: "center", "near" an earlier spawn (on one of its
## "anchor"s), "facing" a place. `earlier` holds the spawns listed before it.
func _check_spawn_spot(spawn: Dictionary, where: String, earlier: Dictionary) -> void:
	var sw := "%s.spawn %s" % [where, spawn.get("id", spawn.get("type", ""))]
	if spawn.has("center") and not spawn["center"] is bool:
		errors.append(sw + ": \"center\" must be true or false")
	if spawn.has("facing"):
		_check_place(spawn["facing"], sw + ".facing")
	if spawn.has("anchor") and not spawn.has("near"):
		errors.append(sw + ": \"anchor\" goes with \"near\"")
	if not spawn.has("near"):
		return
	var near := str(spawn["near"])
	if spawn.has("from_item"):
		errors.append(sw + ": a stake stands where it's put, so it can't be \"near\" something")
	if bool(spawn.get("center", false)):
		errors.append(sw + ": \"near\" and \"center\" both say where it goes")
	if not earlier.has(near):
		errors.append("%s: near '%s', which isn't spawned before it this day" % [sw, near])
		return
	var target: Dictionary = earlier[near]
	if str(target.get("place", "")) != str(spawn.get("place", "")):
		warnings.append("%s: near '%s', which is at another place" % [sw, near])
	if spawn.has("anchor"):
		var anchor := str(spawn["anchor"])
		var scene := str(target.get("scene", ""))
		if anchor not in anchors_of(scene):
			errors.append("%s: '%s' has no anchor '%s'" % [sw, near, anchor])


## The anchors a prop scene has (its "Anchor_<name>" markers), by name.
func anchors_of(scene: String) -> PackedStringArray:
	if scene == "" or scene not in Content.PROPS:
		return PackedStringArray()
	if not _anchors.has(scene):
		var names := PackedStringArray()
		var prop := PropFactory.build(scene)
		for child in prop.get_children():
			if child.name.begins_with("Anchor_"):
				names.append(child.name.trim_prefix("Anchor_"))
		prop.free()
		_anchors[scene] = names
	return _anchors[scene]


func _check_trigger(trigger: Dictionary, where: String, spawn_ids: Dictionary) -> void:
	var type: String = trigger.get("type", "")
	if type not in Content.TRIGGER_TYPES:
		errors.append("%s: unknown trigger type '%s'" % [where, type])
		return
	match type:
		"reach":
			_check_place(trigger.get("place", ""), where)
		"interact", "collect":
			var target: String = trigger.get("target", "")
			if not spawn_ids.has(target) and target not in FIXED_TARGETS:
				errors.append("%s: %s target '%s' is not spawned this day" % [where, type, target])
		"talk":
			if not spawn_ids.has(trigger.get("npc", "")):
				errors.append("%s: talk npc '%s' is not spawned this day" % [where, trigger.get("npc")])
		"dialogue_done":
			_use_dialogue(trigger.get("id", ""), where)
		"flag":
			_read_flag(trigger.get("flag", ""), where)
		"telemetry", "locate":
			var collar: String = trigger.get("collar", "")
			if not spawn_ids.has(collar):
				errors.append("%s: collar '%s' is not spawned this day" % [where, collar])
		"photo":
			var subject: String = trigger.get("subject", "")
			if not spawn_ids.has(subject):
				warnings.append("%s: photo subject '%s' is not a spawn id this day" % [where, subject])
		"minigame":
			if trigger.get("id", "") not in Content.MINIGAMES:
				errors.append("%s: unknown minigame '%s'" % [where, trigger.get("id")])


## Objects that are always in the world, so days can use them without a spawn.
const FIXED_TARGETS: Array[String] = ["cabin_radio", "cabin_bed", "cabin_door", "food_locker", "june_cabin_bed",
	"rook_cabin_bed", "mine_entrance", "quad"]


func _check_effects(effects: Variant, where: String) -> void:
	if not effects is Array:
		errors.append(where + ": effects must be a list")
		return
	for effect: Variant in effects:
		if not effect is Dictionary:
			errors.append(where + ": effect is not an object")
			continue
		var e: Dictionary = effect
		var known := false
		for key: String in e:
			if key in Content.EFFECT_KEYS:
				known = true
		if not known:
			errors.append("%s: unknown effect %s" % [where, JSON.stringify(e)])
		if e.has("set"):
			_flags_set[str(e["set"])] = true
		if e.has("clue"):
			_check_clue(e["clue"], where)
		if e.has("item") and e["item"] not in Content.ITEMS:
			errors.append("%s: unknown item '%s'" % [where, e["item"]])
		if e.has("count"):
			var count: Variant = e["count"]
			if not e.has("item"):
				errors.append("%s: \"count\" goes with \"item\" %s" % [where, JSON.stringify(e)])
			elif not (count is float or count is int) or float(count) < 1.0 or float(count) != floorf(float(count)):
				errors.append("%s: \"count\" must be a whole number, 1 or more %s" % [where, JSON.stringify(e)])
		if e.has("remove_item") and e["remove_item"] not in Content.ITEMS:
			errors.append("%s: unknown item '%s'" % [where, e["remove_item"]])
		if e.has("event") and e["event"] not in Content.EVENTS:
			errors.append("%s: unknown event '%s'" % [where, e["event"]])
		if e.has("dialogue"):
			_use_dialogue(e["dialogue"], where)
		if e.has("teleport"):
			_check_place(e["teleport"], where)
		if e.has("weather") and e["weather"] not in Content.WEATHER:
			errors.append("%s: unknown weather '%s'" % [where, e["weather"]])
		if e.has("music") and e["music"] not in Content.MUSIC:
			errors.append("%s: unknown music '%s'" % [where, e["music"]])
		if e.has("photo"):
			_check_photo(e["photo"], where)


## A "photo" effect: {"image": id, "title": ..., "stamp": ...}, or "" to put
## the picture away. The image must be rendered.
func _check_photo(photo: Variant, where: String) -> void:
	if photo is String and photo == "":
		return
	if not photo is Dictionary or not (photo as Dictionary).has("image"):
		errors.append("%s: a photo is {\"image\": ..., \"title\": ..., \"stamp\": ...} or \"\"" % where)
		return
	var path: String = Content.PHOTO_DIR + str(photo["image"]) + ".png"
	if not ResourceLoader.exists(path):
		errors.append("%s: no picture %s (run scripts/tools/render_trail_cam_photos.gd)" % [where, path])


func _check_condition(condition: Variant, where: String) -> void:
	if not condition is Dictionary:
		errors.append(where + ": condition must be an object")
		return
	var c: Dictionary = condition
	if c.has("flag"):
		_read_flag(c["flag"], where)
	for f: Variant in c.get("flags", []):
		_read_flag(f, where)
	if c.has("clue"):
		_check_clue(c["clue"], where)
	for clue_id: Variant in c.get("clues", []):
		_check_clue(clue_id, where)
	for sub: Variant in c.get("any", []):
		_check_condition(sub, where)


func _check_dialogue(id: String) -> void:
	var where := "dialogue %s" % id
	var data := Content.dialogue(id)
	if data.is_empty():
		errors.append("%s: missing %s (used by %s)" % [where, Content.dialogue_path(id), _dialogues_used[id]])
		return
	var nodes: Dictionary = data.get("nodes", {})
	if not nodes.has(data.get("start", "")):
		errors.append("%s: start node '%s' does not exist" % [where, data.get("start")])
	var reached := {}
	var ends := 0
	for node_id: String in nodes:
		var node: Dictionary = nodes[node_id]
		var nw := "%s.%s" % [where, node_id]
		if node.has("speaker") and not _characters.has(node["speaker"]):
			errors.append("%s: unknown speaker '%s'" % [nw, node["speaker"]])
		for key in ["next", "timeout_next", "else"]:
			if node.has(key):
				reached[node[key]] = true
				if not nodes.has(node[key]):
					errors.append("%s: %s '%s' does not exist" % [nw, key, node[key]])
		if node.has("radio") and not node["radio"] is bool:
			errors.append(nw + ": radio must be true or false")
		if node.get("end", false):
			ends += 1
		if not node.has("next") and not node.has("choices") and not node.get("end", false):
			errors.append(nw + ": no next, choices or end")
		_check_effects(node.get("effects", []), nw)
		_check_condition(node.get("if", {}), nw)
		for choice: Dictionary in node.get("choices", []):
			if not nodes.has(choice.get("next", "")):
				errors.append("%s: choice '%s' goes to missing node '%s'" % [nw, choice.get("text", ""), choice.get("next")])
			reached[choice.get("next", "")] = true
			_check_effects(choice.get("effects", []), nw)
			_check_condition(choice.get("if", {}), nw)
	if ends == 0:
		errors.append(where + ": no node ends the conversation")
	for node_id: String in nodes:
		if node_id != data.get("start", "") and not reached.has(node_id):
			warnings.append("%s: node '%s' is never reached" % [where, node_id])


func _check_questions() -> void:
	for q: Dictionary in Content.questions():
		var qw := "question %s" % q.get("id", "?")
		var ids := []
		for a: Dictionary in q.get("answers", []):
			ids.append(a.get("id", ""))
			for clue_id: Variant in a.get("needs", []):
				_check_clue(clue_id, qw)
		if q.get("correct", "") not in ids:
			errors.append(qw + ": correct answer is not one of the answers")
		_check_effects(q.get("effects", []), qw)


func _check_pack() -> void:
	var wolves: Array = Content.pack().get("wolves", [])
	if wolves.is_empty():
		errors.append("data/pack.json: no wolves")
	for wolf: Variant in wolves:
		if not wolf is Dictionary:
			errors.append("data/pack.json: every wolf must be an object")
			continue
		var w: Dictionary = wolf
		var where := "data/pack.json " + str(w.get("id", "?"))
		for key: String in ["id", "role", "about"]:
			if str(w.get(key, "")) == "":
				errors.append("%s: missing \"%s\"" % [where, key])
		var status: Array = w.get("status", [])
		if status.is_empty() or (status[0] as Dictionary).has("if"):
			errors.append(where + ": the first status must have no \"if\" (it is the fallback)")
		for entry: Dictionary in status:
			if str(entry.get("tag", "")) == "" or str(entry.get("text", "")) == "":
				errors.append(where + ": every status needs a \"tag\" and a \"text\"")
			_check_condition(entry.get("if", {}), where + " status")


func _check_endings() -> void:
	var data := Content.endings()
	var endings: Array = data.get("endings", [])
	if endings.is_empty():
		errors.append("data/endings.json: no endings")
		return
	if (endings.back() as Dictionary).has("if"):
		errors.append("data/endings.json: the last ending must have no \"if\" (it is the fallback)")
	for ending: Dictionary in endings:
		_check_condition(ending.get("if", {}), "ending " + str(ending.get("id", "?")))
	for card: Dictionary in data.get("epilogue", []):
		_check_condition(card.get("if", {}), "epilogue card")


const VOICE_FILE := "data/voice_direction.json"
const VOICE_KEYS: Array[String] = ["intensity", "pace", "style", "say", "note"]
static var _voice_tag := RegEx.create_from_string("\\[[^\\]]*\\]")


## The optional voice direction file (docs/content-format.md, "Voice
## direction"): every entry names a dialogue line with text and holds values
## the speech tools know. A line in use without an entry is only a warning.
func check_voice_direction(data: Variant) -> void:
	if not data is Dictionary or not (data as Dictionary).get("lines") is Dictionary:
		errors.append(VOICE_FILE + ": must be an object with \"lines\"")
		return
	var version: Variant = (data as Dictionary).get("version")
	if not ((version is int or version is float) and int(version) == 1):
		errors.append(VOICE_FILE + ": \"version\" should be 1")
	var lines: Dictionary = data["lines"]
	for id: Variant in lines:
		var nodes: Dictionary = Content.dialogue(str(id)).get("nodes", {})
		if nodes.is_empty():
			errors.append("%s: no dialogue '%s'" % [VOICE_FILE, id])
			continue
		if not lines[id] is Dictionary:
			errors.append("%s: %s must be an object of node ids" % [VOICE_FILE, id])
			continue
		for node_id: Variant in lines[id]:
			var where := "%s: %s.%s" % [VOICE_FILE, id, node_id]
			if str((nodes.get(node_id, {}) as Dictionary).get("text", "")).is_empty():
				errors.append(where + ": no line with text")
				continue
			_check_voice_entry(lines[id][node_id], where)
	for id: String in _dialogues_used:
		var given: Variant = lines.get(id, {})
		var nodes: Dictionary = Content.dialogue(id).get("nodes", {})
		for node_id: String in nodes:
			var has_text := not str((nodes[node_id] as Dictionary).get("text", "")).is_empty()
			if has_text and not (given is Dictionary and (given as Dictionary).has(node_id)):
				warnings.append("%s: no direction for %s.%s" % [VOICE_FILE, id, node_id])


func _check_voice_entry(entry: Variant, where: String) -> void:
	if not entry is Dictionary:
		errors.append(where + ": must be an object")
		return
	var e: Dictionary = entry
	var intensity: Variant = e.get("intensity")
	if not (intensity is float or intensity is int) or float(intensity) < 0.0 or float(intensity) > 1.0:
		errors.append(where + ": \"intensity\" must be a number from 0 to 1")
	var pace: Variant = e.get("pace")
	if not (pace is String and pace in Content.VOICE_PACES):
		errors.append("%s: \"pace\" must be one of %s" % [where, ", ".join(Content.VOICE_PACES)])
	var style: Variant = e.get("style")
	if not (style is String and style in Content.VOICE_STYLES):
		errors.append("%s: \"style\" must be one of %s" % [where, ", ".join(Content.VOICE_STYLES)])
	if e.has("say"):
		var say: Variant = e["say"]
		if not say is String or (say as String).strip_edges().is_empty():
			errors.append(where + ": \"say\" must be text")
		else:
			var tags := _voice_tag.search_all(say)
			for tag: RegExMatch in tags:
				if tag.get_string() not in Content.VOICE_TAGS:
					errors.append("%s: unknown sound tag %s in \"say\"" % [where, tag.get_string()])
			if tags.size() > 1:
				errors.append(where + ": more than one sound tag in \"say\"")
	if e.has("note") and not e["note"] is String:
		errors.append(where + ": \"note\" must be text")
	for key: Variant in e:
		if str(key) not in VOICE_KEYS:
			warnings.append("%s: unknown field '%s'" % [where, key])


const BOOK_KEYS: Array[String] = ["_about", "title", "desk", "columns", "hands", "pages"]
const HAND_KEYS: Array[String] = ["who", "style", "ink", "size", "slant", "narrow", "spacing", "wobble", "pressure"]
## Each number a hand can set, and the range it must be in.
const HAND_RANGES: Dictionary = {
	"size": Vector2(8.0, 40.0), "slant": Vector2(-30.0, 30.0), "narrow": Vector2(0.5, 1.5),
	"spacing": Vector2(-3.0, 3.0), "wobble": Vector2(0.0, 1.0), "pressure": Vector2(0.0, 1.0),
}
const PAGE_KEYS: Array[String] = ["kind", "label", "entries", "stains"]
const PAGE_KINDS: Array[String] = ["", "endpaper"]
const ENTRY_KEYS: Array[String] = ["date", "hand", "text", "skip", "indent", "lift"]
const STAIN_KEYS: Array[String] = ["kind", "x", "y", "size"]


## A book (docs/content-format.md, "Books"): its desk place, its hands and
## its pages, every entry in a known hand with text, every stain known.
func check_book(id: String, data: Dictionary) -> void:
	var where := "data/%s.json" % id
	if data.is_empty():
		errors.append(where + ": missing or empty")
		return
	for key: Variant in data:
		if str(key) not in BOOK_KEYS:
			warnings.append("%s: unknown field '%s'" % [where, key])
	if data.has("desk"):
		var desk: Variant = data["desk"]
		if not desk is Dictionary:
			errors.append(where + ": \"desk\" must be an object")
		else:
			_check_place((desk as Dictionary).get("place", ""), where + ".desk")
			if str((desk as Dictionary).get("interact", "")).strip_edges().is_empty():
				errors.append(where + ".desk: needs \"interact\" (the prompt)")
	var hands: Variant = data.get("hands")
	if not hands is Dictionary or (hands as Dictionary).is_empty():
		errors.append(where + ": \"hands\" must be an object of writers' hands")
		hands = {}
	for hand_id: Variant in hands:
		_check_hand(hands[hand_id], "%s.hands.%s" % [where, hand_id])
	var pages: Variant = data.get("pages")
	if not pages is Array or (pages as Array).is_empty():
		errors.append(where + ": \"pages\" must be a list of pages")
		return
	var written := 0
	for i in (pages as Array).size():
		var pw := "%s.pages[%d]" % [where, i]
		var page: Variant = pages[i]
		if not page is Dictionary:
			errors.append(pw + ": must be an object")
			continue
		for key: Variant in page:
			if str(key) not in PAGE_KEYS:
				warnings.append("%s: unknown field '%s'" % [pw, key])
		if str(page.get("kind", "")) not in PAGE_KINDS:
			errors.append("%s: unknown kind '%s'" % [pw, page.get("kind")])
		var label: Variant = page.get("label", [])
		if not label is Array:
			errors.append(pw + ": \"label\" must be a list of lines")
		var entries: Variant = page.get("entries", [])
		if not entries is Array:
			errors.append(pw + ": \"entries\" must be a list")
			continue
		for k in (entries as Array).size():
			if _check_entry(entries[k], hands, "%s.entries[%d]" % [pw, k]):
				written += 1
		var stains: Variant = page.get("stains", [])
		if not stains is Array:
			errors.append(pw + ": \"stains\" must be a list")
			continue
		for stain: Variant in stains:
			_check_stain(stain, pw + ".stains")
	if written == 0:
		errors.append(where + ": nothing is written in it")


func _check_hand(hand: Variant, where: String) -> void:
	if not hand is Dictionary:
		errors.append(where + ": must be an object")
		return
	var h: Dictionary = hand
	if str(h.get("style", "")) not in Content.BOOK_STYLES:
		errors.append("%s: \"style\" must be one of %s" % [where, ", ".join(Content.BOOK_STYLES)])
	if str(h.get("ink", "")) not in Content.BOOK_INKS:
		errors.append("%s: \"ink\" must be one of %s" % [where, ", ".join(Content.BOOK_INKS)])
	for key: String in HAND_RANGES:
		if not h.has(key):
			continue
		var value: Variant = h[key]
		var range_ok: Vector2 = HAND_RANGES[key]
		if not (value is float or value is int) or float(value) < range_ok.x or float(value) > range_ok.y:
			errors.append("%s: \"%s\" must be a number from %s to %s" % [where, key, range_ok.x, range_ok.y])
	for key: Variant in h:
		if str(key) not in HAND_KEYS:
			warnings.append("%s: unknown field '%s'" % [where, key])


## Returns whether the entry is something written.
func _check_entry(entry: Variant, hands: Variant, where: String) -> bool:
	if not entry is Dictionary:
		errors.append(where + ": must be an object")
		return false
	var e: Dictionary = entry
	if not (hands as Dictionary).has(str(e.get("hand", ""))):
		errors.append("%s: unknown hand '%s'" % [where, e.get("hand", "")])
	if not e.get("text") is String or str(e.get("text")).strip_edges().is_empty():
		errors.append(where + ": needs \"text\"")
		return false
	if e.has("date") and not e["date"] is String:
		errors.append(where + ": \"date\" must be text")
	if e.has("skip") and not ((e["skip"] is int or e["skip"] is float) and float(e["skip"]) >= 0.0):
		errors.append(where + ": \"skip\" must be a number of lines, 0 or more")
	if e.has("indent") and not (e["indent"] is int or e["indent"] is float):
		errors.append(where + ": \"indent\" must be a number")
	if e.has("lift") and not ((e["lift"] is int or e["lift"] is float) and absf(float(e["lift"])) <= 1.0):
		errors.append(where + ": \"lift\" must be a number from -1 to 1")
	for key: Variant in e:
		if str(key) not in ENTRY_KEYS:
			warnings.append("%s: unknown field '%s'" % [where, key])
	return true


func _check_stain(stain: Variant, where: String) -> void:
	if not stain is Dictionary:
		errors.append(where + ": a stain must be an object")
		return
	var s: Dictionary = stain
	if str(s.get("kind", "")) not in Content.BOOK_STAINS:
		errors.append("%s: unknown stain '%s'" % [where, s.get("kind", "")])
	for key in ["x", "y"]:
		var v: Variant = s.get(key, 0.5)
		if not (v is float or v is int) or float(v) < 0.0 or float(v) > 1.0:
			errors.append("%s: \"%s\" must be from 0 to 1 (across the page)" % [where, key])
	var sz: Variant = s.get("size", 1.0)
	if not (sz is float or sz is int) or float(sz) <= 0.0:
		errors.append(where + ": \"size\" must be more than 0")
	for key: Variant in s:
		if str(key) not in STAIN_KEYS:
			warnings.append("%s: unknown field '%s'" % [where, key])


func _check_place(place_name: Variant, where: String) -> void:
	if Content.place(str(place_name)).is_empty():
		errors.append("%s: unknown place '%s'" % [where, place_name])


func _check_clue(clue_id: Variant, where: String) -> void:
	if not _clue_ids.has(str(clue_id)):
		errors.append("%s: unknown clue '%s'" % [where, clue_id])


func _use_dialogue(id: Variant, where: String) -> void:
	if not _dialogues_used.has(str(id)):
		_dialogues_used[str(id)] = where


func _read_flag(flag: Variant, where: String) -> void:
	if not _flags_read.has(str(flag)):
		_flags_read[str(flag)] = where
