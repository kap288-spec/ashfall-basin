class_name AnimalSounds
extends RefCounted
## Finds animal sounds by the words in their file names, so new files dropped
## into audio/animals/ (or audio/sfx/) are picked up without code changes.
##
## A cue such as grizzly:huff lists keyword sets, tried in order; a set
## matches a file when every one of its words is a word of the file name
## ("grizzly_huff_01.ogg" has the words grizzly, huff). A word starting with
## "!" must not appear. A missing sound just means silence.

const DIRS: Array[String] = ["res://audio/animals/", "res://audio/sfx/"]
const EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
## The folders are listed again after this many seconds, for new files.
const RESCAN_SECONDS := 30.0

## kind:cue -> keyword sets, best first.
const CUES: Dictionary = {
	"grizzly:huff": ["grizzly huff", "bear huff", "huff"],
	"grizzly:growl": ["grizzly growl", "bear growl", "growl !cougar !wolverine !wolf"],
	"grizzly:roar": ["grizzly roar", "bear roar", "grizzly growl"],
	"grizzly:jaw_pop": ["grizzly jaw", "bear jaw pop", "jaw pop", "jaw"],
	"grizzly:sniff": ["grizzly sniff", "bear sniff", "sniff"],
	"grizzly:swat": ["bear swat", "swat", "ground thump", "grizzly huff"],
	"black_bear:huff": ["black bear huff", "bear huff", "grizzly huff"],
	"black_bear:growl": ["black bear growl", "bear growl", "grizzly growl"],
	"black_bear:roar": ["black bear roar", "black bear growl", "grizzly growl"],
	"black_bear:jaw_pop": ["black bear jaw", "bear jaw pop", "jaw pop"],
	"black_bear:sniff": ["black bear sniff", "bear sniff", "sniff"],
	"black_bear:swat": ["bear swat", "swat", "black bear huff", "bear huff"],
	"black_bear:scratch": ["bear scratch", "scratch door", "scratch"],
	"cougar:growl": ["cougar growl", "puma growl", "mountain lion growl", "cougar hiss"],
	"cougar:hiss": ["cougar hiss", "puma hiss", "cougar growl"],
	"cougar:scream": ["cougar scream", "puma scream", "mountain lion scream", "cougar"],
	"cougar:snap": ["branch snap", "twig snap", "stick snap", "branch crack", "twig"],
	"wolf:howl": ["wolf howl !pack", "wolf howl"],
	"wolf:chorus": ["wolf pack howl", "pack howl", "wolf howl"],
	"wolf:bark": ["wolf bark", "wolf woof"],
	"wolf:growl": ["wolf growl", "wolf snarl"],
	"elk:bugle": ["elk bugle", "bugle"],
	"elk:bark": ["elk bark", "elk alarm", "elk call"],
	"moose:grunt": ["moose grunt", "moose call", "moose"],
	"moose:snort": ["moose snort", "moose huff", "moose grunt"],
	"mule_deer:snort": ["deer snort", "deer blow", "deer alarm", "deer"],
	"mountain_goat:bleat": ["mountain goat", "goat bleat !kid", "goat !kid"],
	"mountain_goat:stamp": ["goat stamp", "hoof stamp", "stamp"],
	"farm_goat:bleat": ["goat bleat !mountain !kid", "goat !mountain !kid"],
	"farm_goat:bleat_kid": ["goat kid bleat", "goat bleat !mountain"],
	# No wolverine recordings yet: a cougar growl, played higher (see
	# Wolverine), stands in.
	"wolverine:growl": ["wolverine growl", "wolverine snarl", "wolverine", "cougar growl"],
	"wolverine:hiss": ["wolverine hiss", "wolverine growl", "wolverine", "cougar growl"],
	"rattlesnake:rattle": ["rattlesnake rattle", "snake rattle", "rattle"],
	"rattlesnake:hiss": ["rattlesnake hiss", "snake hiss"],
	"raven:call": ["raven call", "raven", "kraa", "crow call"],
	"raven:wings": ["raven wings", "wing flap", "wings flap", "flap"],
	"bats:swarm": ["bats swarm", "bat swarm", "bat squeak", "bats"],
}

static var _files: PackedStringArray = PackedStringArray()
static var _scanned_at: float = -1000.0
static var _matches: Dictionary = {}
static var _streams: Dictionary = {}


## Every sound file for a cue (paths), or an empty list.
static func paths(kind: String, cue: StringName) -> PackedStringArray:
	_rescan_if_stale()
	var key := "%s:%s" % [kind, cue]
	if _matches.has(key):
		return _matches[key]
	var found := PackedStringArray()
	for keywords: String in CUES.get(key, []):
		found = _find(keywords)
		if not found.is_empty():
			break
	_matches[key] = found
	return found


## A random stream for the cue, or null if no file matches.
static func pick(kind: String, cue: StringName) -> AudioStream:
	var options := paths(kind, cue)
	if options.is_empty():
		return null
	return stream(options[randi() % options.size()])


## Loads a sound: imported if the project has imported it, otherwise read
## straight from the file (a file still being added), or null.
static func stream(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var result: AudioStream = null
	if ResourceLoader.exists(path):
		result = load(path) as AudioStream
	elif FileAccess.file_exists(path):
		match path.get_extension():
			"ogg":
				result = AudioStreamOggVorbis.load_from_file(path)
			"wav":
				result = AudioStreamWAV.load_from_file(path)
			"mp3":
				result = AudioStreamMP3.load_from_file(path)
	_streams[path] = result
	return result


static func _rescan_if_stale() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _scanned_at < RESCAN_SECONDS and not _files.is_empty():
		return
	_scanned_at = now
	var seen: Dictionary = {}
	var files := PackedStringArray()
	for dir in DIRS:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file_name in DirAccess.get_files_at(dir):
			var name := file_name.trim_suffix(".import").trim_suffix(".remap")
			if name.get_extension().to_lower() not in EXTENSIONS:
				continue
			var path := dir + name
			if not seen.has(path):
				seen[path] = true
				files.append(path)
	if files != _files:
		_files = files
		_matches.clear()


static func _find(keywords: String) -> PackedStringArray:
	var need: PackedStringArray = []
	var avoid: PackedStringArray = []
	for word in keywords.split(" ", false):
		if word.begins_with("!"):
			avoid.append(word.substr(1))
		else:
			need.append(word)
	var found := PackedStringArray()
	for path in _files:
		var words := _words(path.get_file().get_basename())
		var ok := true
		for w in need:
			if not (w in words or (w + "s") in words):
				ok = false
				break
		for w in avoid:
			if w in words:
				ok = false
		if ok:
			found.append(path)
	return found


static func _words(file_name: String) -> PackedStringArray:
	var words := PackedStringArray()
	var current := ""
	for ch in file_name.to_lower():
		if (ch >= "a" and ch <= "z"):
			current += ch
		elif current != "":
			words.append(current)
			current = ""
	if current != "":
		words.append(current)
	return words
