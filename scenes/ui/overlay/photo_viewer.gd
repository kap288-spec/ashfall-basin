extends Control
## A trail camera's picture on the cabin laptop's screen, one at a time, while
## Cal talks through a card (the "photo" effect: day 5's cards). It sits over
## the game above the subtitles, with the card's name over the picture and
## the camera's own date strip along its foot. Each new picture replaces the
## last; it goes when the conversation ends or on {"photo": ""}.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const PHOTO_SIZE := Vector2(640, 360)
const BEZEL := Color("15171a")
const MONO_NAMES: PackedStringArray = ["Menlo", "Consolas", "DejaVu Sans Mono", "Courier New", "monospace"]

var _frame: PanelContainer
var _title: Label
var _picture: TextureRect
var _stamp: Label
var _tween: Tween
var _image_id: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_frame = PanelContainer.new()
	_frame.name = "Screen"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override(&"panel", UIStyle.box(BEZEL, 12, Color("2c3036"), 2, 14.0))
	_frame.anchor_left = 0.5
	_frame.anchor_right = 0.5
	_frame.offset_left = -PHOTO_SIZE.x * 0.5 - 16.0
	_frame.offset_right = PHOTO_SIZE.x * 0.5 + 16.0
	_frame.offset_top = 64.0
	add_child(_frame)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 8)
	_frame.add_child(column)
	_title = UIStyle.label("", UIStyle.over_game(15, Color(UIStyle.CREAM, 0.86), 500))
	column.add_child(_title)
	var holder := Control.new()
	holder.custom_minimum_size = PHOTO_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	column.add_child(holder)
	_picture = TextureRect.new()
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_picture)
	var strip := ColorRect.new()
	strip.color = Color(0, 0, 0, 0.82)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.anchor_top = 1.0
	strip.anchor_right = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_top = -24.0
	holder.add_child(strip)
	var mono := SystemFont.new()
	mono.font_names = MONO_NAMES
	var stamp_settings := LabelSettings.new()
	stamp_settings.font = mono
	stamp_settings.font_size = 14
	stamp_settings.font_color = Color("e8e8e8")
	_stamp = Label.new()
	_stamp.label_settings = stamp_settings
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stamp.offset_left = 10.0
	_stamp.offset_right = -10.0
	_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	strip.add_child(_stamp)
	DialogueRunner.finished.connect(func(_id: String) -> void: close())
	DialogueRunner.stopped.connect(close)


## Shows `photo` ({"image", "title", "stamp"}); "" or {} puts it away.
func show_photo(photo: Variant) -> void:
	if not photo is Dictionary or not (photo as Dictionary).has("image"):
		close()
		return
	var spec: Dictionary = photo
	var path: String = Content.PHOTO_DIR + str(spec["image"]) + ".png"
	if not ResourceLoader.exists(path):
		push_warning("PhotoViewer: no picture %s" % path)
		close()
		return
	var was_open := visible and modulate.a > 0.5
	_image_id = str(spec["image"])
	_picture.texture = load(path) as Texture2D
	_title.text = str(spec.get("title", ""))
	_stamp.text = str(spec.get("stamp", ""))
	_stamp.get_parent().visible = _stamp.text != ""
	if _tween and _tween.is_valid():
		_tween.kill()
	if was_open:
		# The next picture on the card: a quick blink, like the laptop's viewer.
		_picture.modulate = Color(0.2, 0.2, 0.2)
		_tween = create_tween()
		_tween.tween_property(_picture, "modulate", Color.WHITE, 0.25)
		return
	visible = true
	_picture.modulate = Color.WHITE
	modulate.a = 0.0
	_tween = UIStyle.fade(self, 1.0, 0.3)


func close() -> void:
	_image_id = ""
	if not visible:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = UIStyle.fade(self, 0.0, 0.35, true)


func is_open() -> bool:
	return visible and _image_id != ""


## The picture on screen, or "" (for tests).
func showing() -> String:
	return _image_id
