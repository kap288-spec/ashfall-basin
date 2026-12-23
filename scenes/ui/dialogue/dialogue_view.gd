extends Control
## Shows DialogueRunner's conversations: subtitles at the bottom of the screen
## that advance by themselves after a reading time, or after the recorded voice
## when a line has one (so Cal can keep walking),
## radio static on radio lines, and the choice list. Space/Enter skips
## ahead, and so does E when there is nothing to interact with.

## Choices went up (true) or away (false).
signal choices_visible_changed(open: bool)

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const SubtitleBox := preload("res://scenes/ui/dialogue/subtitle_box.gd")
const ChoiceList := preload("res://scenes/ui/dialogue/choice_list.gd")
const RadioSounds := preload("res://scenes/ui/dialogue/radio_sounds.gd")
## Radio lines appear this long after the static starts.
const RADIO_DELAY := 0.22
## A line can be skipped only after it has been up this long.
const MIN_SKIP := 0.3

var subtitle: SubtitleBox
var choices: ChoiceList
var sounds: RadioSounds
## True while an interaction prompt is up: then E interacts instead of skipping.
var prompt_active: bool = false

var _line_left: float = 0.0
var _line_age: float = 0.0
var _pending: Dictionary = {}
var _pending_delay: float = 0.0
var _line_up: bool = false
var _line_radio: bool = false
## Plays a line's recorded voice when it has one.
var _voice: AudioStreamPlayer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.offset_bottom = -104
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override(&"separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	choices = ChoiceList.new()
	choices.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(choices)
	subtitle = SubtitleBox.new()
	subtitle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(subtitle)
	sounds = RadioSounds.new()
	add_child(sounds)
	_voice = AudioStreamPlayer.new()
	_voice.name = "Voice"
	_voice.bus = &"Voice"
	add_child(_voice)
	choices.chosen.connect(_on_chosen)
	DialogueRunner.line.connect(_on_line)
	DialogueRunner.choices_offered.connect(_on_choices)
	DialogueRunner.finished.connect(_on_finished)


## Reading time for a line: about 1.2 s plus 0.055 s a character, at least 2.2 s.
static func reading_time(text: String) -> float:
	return maxf(2.2, 1.2 + 0.055 * text.length())


## Choices this player picks from are up (watching someone else choose
## doesn't count: it blocks nothing).
func choices_open() -> bool:
	return choices.is_open() and not choices.watching


## Ends the current line now, as if its time had run out.
func skip() -> void:
	if not _pending.is_empty():
		_show_pending()
	if _line_up and _line_age >= MIN_SKIP:
		_end_line()


func _on_line(speaker: String, text: String, radio: bool) -> void:
	if choices.is_open():
		# Someone else chose (co-op): the conversation goes on.
		choices.hide_choices()
		choices_visible_changed.emit(false)
	var character := Content.character(speaker)
	var speaker_name := str(character.get("name", speaker.capitalize()))
	var color := Color.from_string(str(character.get("color", "")), UIStyle.CREAM)
	_pending = {"name": speaker_name, "color": color, "text": text, "radio": radio,
		"voice": DialogueRunner.current_voice()}
	_voice.stop()
	_line_up = false
	if radio:
		sounds.play_static()
		_pending_delay = RADIO_DELAY
	else:
		_show_pending()


func _show_pending() -> void:
	var p := _pending
	_pending = {}
	_pending_delay = 0.0
	subtitle.show_line(str(p["name"]), p["color"] as Color, str(p["text"]), bool(p["radio"]))
	_line_radio = bool(p["radio"])
	_line_left = reading_time(str(p["text"]))
	var voice := p.get("voice") as AudioStream
	if voice:
		# A voiced line stays up while it's spoken, and a beat after.
		_voice.stream = voice
		_voice.play()
		_line_left = maxf(voice.get_length() + 0.45, 1.2)
	_line_age = 0.0
	_line_up = true


func _end_line() -> void:
	_line_up = false
	_voice.stop()
	if _line_radio:
		sounds.play_click()
	if DialogueRunner.is_running() and not DialogueRunner.is_waiting_for_choice():
		DialogueRunner.advance()
	elif not DialogueRunner.is_running():
		subtitle.hide_line()


func _on_choices(offered: Array, timeout: float) -> void:
	_line_up = false
	var who := "" if DialogueRunner.chooser_is_me() else Coop.name_of(DialogueRunner.chooser)
	choices.show_choices(offered, timeout, who)
	choices_visible_changed.emit(who == "")


func _on_chosen(index: int) -> void:
	choices_visible_changed.emit(false)
	if DialogueRunner.is_waiting_for_choice():
		DialogueRunner.choose(index)


func _on_finished(_id: String) -> void:
	_line_up = false
	_voice.stop()
	_pending = {}
	if choices.is_open():
		choices.hide_choices()
		choices_visible_changed.emit(false)
	subtitle.hide_line()


func _process(delta: float) -> void:
	if not _pending.is_empty():
		_pending_delay -= delta
		if _pending_delay <= 0.0:
			_show_pending()
		return
	if not _line_up:
		return
	if not DialogueRunner.is_running():
		_line_up = false
		subtitle.hide_line()
		return
	_line_age += delta
	_line_left -= delta
	if _line_left <= 0.0:
		_end_line()


func _unhandled_input(event: InputEvent) -> void:
	if choices.is_open() or (not _line_up and _pending.is_empty()):
		return
	if event.is_action_pressed(&"advance_dialogue") or (event.is_action_pressed(&"interact") and not prompt_active):
		get_viewport().set_input_as_handled()
		skip()
