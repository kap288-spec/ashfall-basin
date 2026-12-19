extends RefCounted
## The field-notebook look shared by every screen: palette, system fonts
## (no bundled font files), box styles and the Theme the UI roots use.
## Fonts are multichannel signed distance fields so text stays sharp when
## UIScaler scales the 1280x720 base canvas up to the window.

const PARCHMENT := Color("efe5cf")
const PARCHMENT_DEEP := Color("e2d3b1")
const PARCHMENT_EDGE := Color("bfa97f")
const INK := Color("2f2a23")
const INK_SOFT := Color("5a5144")
const INK_FAINT := Color("8d8370")
const FOREST := Color("4a6b4c")
const FOREST_DEEP := Color("2c3f31")
const RUST := Color("b0552f")
const OCHRE := Color("c2913c")
const SLATE := Color("4d6a85")
const CREAM := Color("f6f0e2")
const CREAM_DIM := Color(0.965, 0.94, 0.886, 0.72)
const SHADOW := Color(0.04, 0.03, 0.02, 0.7)
const COVER := Color("34402f")
const BLOOD := Color("6b1a17")
const SKIN := Color("c99a78")
const SKIN_SHADE := Color("a97b5c")

## Collar colors on the map, in order of first appearance.
const COLLAR_COLORS: Array[Color] = [
	Color("b0552f"), Color("3f7a52"), Color("b8862a"), Color("3f6a91"), Color("7d4a74"), Color("2f8580"),
]

const SERIF_NAMES: PackedStringArray = ["Georgia", "Palatino", "Palatino Linotype", "Book Antiqua",
	"Times New Roman", "Liberation Serif", "DejaVu Serif", "Noto Serif", "serif"]
const SANS_NAMES: PackedStringArray = ["Avenir Next", "Helvetica Neue", "Segoe UI", "Arial",
	"Liberation Sans", "DejaVu Sans", "Noto Sans", "sans-serif"]
const HAND_NAMES: PackedStringArray = ["Noteworthy", "Bradley Hand", "Segoe Print", "Georgia",
	"Times New Roman", "serif"]

static var _fonts: Dictionary = {}
static var _theme: Theme


## A cached system font. `family` is "serif", "sans" or "hand".
static func font(family: String = "sans", weight: int = 400, italic: bool = false) -> Font:
	var key := "%s/%d/%s" % [family, weight, italic]
	if _fonts.has(key):
		return _fonts[key]
	var f := SystemFont.new()
	match family:
		"serif":
			f.font_names = SERIF_NAMES
		"hand":
			f.font_names = HAND_NAMES
		_:
			f.font_names = SANS_NAMES
	f.font_weight = weight
	f.font_italic = italic
	f.multichannel_signed_distance_field = true
	f.msdf_pixel_range = 12
	f.msdf_size = 48
	_fonts[key] = f
	return f


static func serif(weight: int = 400, italic: bool = false) -> Font:
	return font("serif", weight, italic)


static func sans(weight: int = 400, italic: bool = false) -> Font:
	return font("sans", weight, italic)


## Label settings for text drawn straight over the game: cream with a soft shadow.
static func over_game(size: int, color: Color = CREAM, weight: int = 500, family: String = "sans") -> LabelSettings:
	var s := LabelSettings.new()
	s.font = font(family, weight)
	s.font_size = size
	s.font_color = color
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 1.5)
	s.outline_size = 0
	return s


## Label settings for ink on paper.
static func ink(size: int, color: Color = INK, family: String = "serif", weight: int = 400, italic: bool = false) -> LabelSettings:
	var s := LabelSettings.new()
	s.font = font(family, weight, italic)
	s.font_size = size
	s.font_color = color
	return s


static func label(text: String, settings: LabelSettings, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = settings
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A RichTextLabel with the notebook's serif fonts that grows to fit its text.
static func rich(size: int = 15, color: Color = INK, family: String = "serif") -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override(&"normal_font", font(family))
	r.add_theme_font_override(&"bold_font", font(family, 700))
	r.add_theme_font_override(&"italics_font", font(family, 400, true))
	r.add_theme_font_override(&"bold_italics_font", font(family, 700, true))
	for key: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size"]:
		r.add_theme_font_size_override(key, size)
	r.add_theme_color_override(&"default_color", color)
	r.add_theme_constant_override(&"line_separation", 3)
	return r


## Text made safe to put inside BBCode.
static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


static func box(color: Color, radius: int = 8, border: Color = Color.TRANSPARENT, border_width: int = 0,
		margin: float = 10.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border_width > 0:
		sb.border_color = border
		sb.set_border_width_all(border_width)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	return sb


## A parchment card with a soft drop shadow.
static func paper(radius: int = 10, margin: float = 14.0) -> StyleBoxFlat:
	var sb := box(PARCHMENT, radius, PARCHMENT_EDGE, 1, margin)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func empty() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()


## The Theme every UI root uses: ink-on-parchment buttons and controls, plus
## variations "DarkButton" (cream text over dark backgrounds) and
## "ListButton" (flat rows in the notebook).
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = sans()
	t.default_font_size = 15

	# Buttons on paper.
	t.set_stylebox(&"normal", &"Button", box(PARCHMENT_DEEP, 7, PARCHMENT_EDGE, 1, 8))
	t.set_stylebox(&"hover", &"Button", box(Color("d9e0c9"), 7, FOREST, 1, 8))
	t.set_stylebox(&"pressed", &"Button", box(Color("c7d3b5"), 7, FOREST, 1, 8))
	t.set_stylebox(&"disabled", &"Button", box(Color(PARCHMENT_DEEP, 0.5), 7, Color(PARCHMENT_EDGE, 0.5), 1, 8))
	t.set_stylebox(&"focus", &"Button", box(Color.TRANSPARENT, 7, Color(FOREST, 0.7), 2, 8))
	t.set_color(&"font_color", &"Button", INK)
	t.set_color(&"font_hover_color", &"Button", FOREST_DEEP)
	t.set_color(&"font_pressed_color", &"Button", FOREST_DEEP)
	t.set_color(&"font_focus_color", &"Button", INK)
	t.set_color(&"font_hover_pressed_color", &"Button", FOREST_DEEP)
	t.set_color(&"font_disabled_color", &"Button", INK_FAINT)
	t.set_font(&"font", &"Button", sans(500))

	# Cream text buttons over the dark menu backdrop.
	t.set_type_variation(&"DarkButton", &"Button")
	t.set_stylebox(&"normal", &"DarkButton", box(Color(0, 0, 0, 0), 6, Color.TRANSPARENT, 0, 10))
	t.set_stylebox(&"hover", &"DarkButton", _left_bar(Color(1, 0.96, 0.88, 0.1), RUST))
	t.set_stylebox(&"pressed", &"DarkButton", _left_bar(Color(1, 0.96, 0.88, 0.18), RUST))
	t.set_stylebox(&"focus", &"DarkButton", _left_bar(Color(1, 0.96, 0.88, 0.06), Color(RUST, 0.8)))
	t.set_stylebox(&"disabled", &"DarkButton", box(Color(0, 0, 0, 0), 6, Color.TRANSPARENT, 0, 10))
	t.set_color(&"font_color", &"DarkButton", CREAM)
	t.set_color(&"font_hover_color", &"DarkButton", Color("fff6e4"))
	t.set_color(&"font_pressed_color", &"DarkButton", Color("ffd9b8"))
	t.set_color(&"font_focus_color", &"DarkButton", CREAM)
	t.set_color(&"font_hover_pressed_color", &"DarkButton", Color("ffd9b8"))
	t.set_color(&"font_disabled_color", &"DarkButton", Color(CREAM, 0.32))
	t.set_font(&"font", &"DarkButton", serif())
	t.set_font_size(&"font_size", &"DarkButton", 24)

	# Flat rows in the notebook's lists.
	t.set_type_variation(&"ListButton", &"Button")
	t.set_stylebox(&"normal", &"ListButton", box(Color(0, 0, 0, 0), 5, Color.TRANSPARENT, 0, 6))
	t.set_stylebox(&"hover", &"ListButton", box(Color(FOREST, 0.1), 5, Color.TRANSPARENT, 0, 6))
	t.set_stylebox(&"pressed", &"ListButton", box(Color(FOREST, 0.18), 5, Color.TRANSPARENT, 0, 6))
	t.set_stylebox(&"focus", &"ListButton", box(Color(0, 0, 0, 0), 5, Color(FOREST, 0.5), 1, 6))
	t.set_stylebox(&"disabled", &"ListButton", box(Color(0, 0, 0, 0), 5, Color.TRANSPARENT, 0, 6))
	t.set_color(&"font_color", &"ListButton", INK)
	t.set_color(&"font_hover_color", &"ListButton", FOREST_DEEP)
	t.set_color(&"font_pressed_color", &"ListButton", FOREST_DEEP)
	t.set_color(&"font_focus_color", &"ListButton", INK)
	t.set_color(&"font_disabled_color", &"ListButton", INK_FAINT)
	t.set_font(&"font", &"ListButton", serif())
	t.set_font_size(&"font_size", &"ListButton", 15)

	# Labels default to ink.
	t.set_color(&"font_color", &"Label", INK)

	# Panels are paper.
	t.set_stylebox(&"panel", &"PanelContainer", paper())
	t.set_stylebox(&"panel", &"Panel", paper())

	# Slim scroll bars.
	var grabber := box(Color(INK_SOFT, 0.45), 4, Color.TRANSPARENT, 0, 0)
	var grabber_hi := box(Color(FOREST, 0.7), 4, Color.TRANSPARENT, 0, 0)
	var track := box(Color(INK, 0.06), 4, Color.TRANSPARENT, 0, 0)
	track.content_margin_left = 3
	track.content_margin_right = 3
	t.set_stylebox(&"scroll", &"VScrollBar", track)
	t.set_stylebox(&"grabber", &"VScrollBar", grabber)
	t.set_stylebox(&"grabber_highlight", &"VScrollBar", grabber_hi)
	t.set_stylebox(&"grabber_pressed", &"VScrollBar", grabber_hi)

	# Options, check buttons and sliders for the settings panel.
	t.set_stylebox(&"normal", &"OptionButton", box(PARCHMENT_DEEP, 6, PARCHMENT_EDGE, 1, 7))
	t.set_stylebox(&"hover", &"OptionButton", box(Color("d9e0c9"), 6, FOREST, 1, 7))
	t.set_stylebox(&"pressed", &"OptionButton", box(Color("c7d3b5"), 6, FOREST, 1, 7))
	t.set_stylebox(&"focus", &"OptionButton", box(Color.TRANSPARENT, 6, Color(FOREST, 0.7), 2, 7))
	t.set_color(&"font_color", &"OptionButton", INK)
	t.set_color(&"font_hover_color", &"OptionButton", FOREST_DEEP)
	t.set_color(&"font_pressed_color", &"OptionButton", FOREST_DEEP)
	t.set_color(&"font_focus_color", &"OptionButton", INK)
	t.set_stylebox(&"panel", &"PopupMenu", box(PARCHMENT, 6, PARCHMENT_EDGE, 1, 6))
	t.set_stylebox(&"hover", &"PopupMenu", box(Color(FOREST, 0.18), 4, Color.TRANSPARENT, 0, 4))
	t.set_color(&"font_color", &"PopupMenu", INK)
	t.set_color(&"font_hover_color", &"PopupMenu", FOREST_DEEP)
	t.set_font(&"font", &"PopupMenu", sans())
	t.set_color(&"font_color", &"CheckButton", INK)
	t.set_color(&"font_hover_color", &"CheckButton", FOREST_DEEP)
	t.set_color(&"font_pressed_color", &"CheckButton", INK)
	t.set_color(&"font_hover_pressed_color", &"CheckButton", FOREST_DEEP)
	t.set_color(&"font_focus_color", &"CheckButton", INK)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		t.set_stylebox(state, &"CheckButton", empty())
	t.set_stylebox(&"focus", &"CheckButton", box(Color.TRANSPARENT, 6, Color(FOREST, 0.6), 1, 4))
	var slider := box(Color(INK, 0.18), 3, Color.TRANSPARENT, 0, 0)
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	t.set_stylebox(&"slider", &"HSlider", slider)
	var area := box(FOREST, 3, Color.TRANSPARENT, 0, 0)
	area.content_margin_top = 3
	area.content_margin_bottom = 3
	t.set_stylebox(&"grabber_area", &"HSlider", area)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", area)
	t.set_stylebox(&"focus", &"HSlider", empty())
	_theme = t
	return t


static func _left_bar(fill: Color, bar: Color) -> StyleBoxFlat:
	var sb := box(fill, 6, bar, 0, 10)
	sb.border_width_left = 3
	sb.border_color = bar
	return sb


## Plays a short fade on a CanvasItem's alpha, replacing any fade already running.
static func fade(item: CanvasItem, to_alpha: float, seconds: float, hide_at_end: bool = false) -> Tween:
	if item.has_meta(&"_fade_tween"):
		var old: Tween = item.get_meta(&"_fade_tween")
		if old != null and old.is_valid():
			old.kill()
	if to_alpha > 0.0:
		item.visible = true
	var tween := item.create_tween()
	tween.tween_property(item, "modulate:a", to_alpha, seconds)
	if hide_at_end:
		tween.tween_callback(func() -> void: item.visible = false)
	item.set_meta(&"_fade_tween", tween)
	return tween
