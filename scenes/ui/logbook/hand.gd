extends RefCounted
## One writer's handwriting in a book (a "hands" entry in data/logbook.json):
## a system handwriting font if one is installed, an ink, a size, a slant, a
## width and how unsteady the hand is. Text is laid out word by word and drawn
## glyph by glyph with small seeded wobbles in position, angle, size and ink,
## so it reads as handwriting, and still does in the plain default font
## (there are no font files in the project).

## Handwriting families for each style, best first (macOS, then Windows).
## When none is installed the default font is used with a stronger wobble.
const STYLES: Dictionary = {
	"print": ["Noteworthy", "Segoe Print", "Comic Sans MS"],
	"felt": ["Marker Felt", "Ink Free", "Chalkboard SE", "Comic Sans MS"],
	"scrawl": ["Bradley Hand", "Segoe Script", "Bradley Hand ITC", "Ink Free"],
}
## The weight asked of each style's font (felt is Marker Felt's thin cut).
const WEIGHTS: Dictionary = {"print": 400, "felt": 200, "scrawl": 400}
## Inks: color, the alpha range a glyph's ink varies in, and the second stroke
## drawn a little to the side (ink spreading under pressure, graphite grain).
const INKS: Dictionary = {
	"blue_ballpoint": {"color": Color("1c2b6e"), "alpha": Vector2(0.7, 0.96), "spread": 0.32, "second": 0.42},
	"black_ballpoint": {"color": Color("141317"), "alpha": Vector2(0.84, 1.0), "spread": 0.42, "second": 0.62},
	"red_ballpoint": {"color": Color("9a2a22"), "alpha": Vector2(0.72, 0.95), "spread": 0.32, "second": 0.4},
	"green_felt": {"color": Color("1d4b37"), "alpha": Vector2(0.84, 0.97), "spread": 0.75, "second": 0.8},
	"pencil": {"color": Color("44444c"), "alpha": Vector2(0.42, 0.74), "spread": 0.55, "second": 0.3},
}
## How much more a hand wobbles, and leans, in the plain default font.
const PLAIN_WOBBLE := 0.55
const PLAIN_SLANT_DEG := 5.0

## Use only the default font, as on a machine with no handwriting fonts
## (for checking the fallback look).
static var plain_only: bool = false
static var _fonts: Dictionary = {}

var id: String
var style: String
var font: Font
## True when no handwriting font was found and the default font stands in.
var plain: bool
var size: float
var ink: Dictionary
var color: Color
## Lean of the letters (radians, positive leans right).
var slant: float
## Horizontal squeeze of every letter (1 = the font's own width).
var narrow: float
## Extra space between letters (negative crams them together).
var spacing: float
## 0 to 1: how much glyphs wander, tilt and change size.
var wobble: float
## 0 to 1: how hard the pen is pressed (darker, heavier strokes).
var pressure: float


func _init(hand_id: String, data: Dictionary) -> void:
	id = hand_id
	style = str(data.get("style", "print"))
	ink = INKS.get(str(data.get("ink", "blue_ballpoint")), INKS["blue_ballpoint"])
	color = ink["color"]
	font = font_for(style)
	plain = not is_handwriting_font(font, style)
	size = float(data.get("size", 16.0))
	slant = deg_to_rad(float(data.get("slant", 0.0)))
	narrow = float(data.get("narrow", 1.0))
	spacing = float(data.get("spacing", 0.0))
	wobble = clampf(float(data.get("wobble", 0.4)), 0.0, 1.0)
	pressure = clampf(float(data.get("pressure", 0.6)), 0.0, 1.0)
	if plain:
		# A plain font needs more help to look written: thinner strokes (a
		# pen line, heavier for a hard hand), a bigger wobble, more lean, and
		# a little smaller since its letters are wide and even.
		var thin := FontVariation.new()
		thin.base_font = font
		thin.variation_embolden = lerpf(-0.6, 0.15, pressure)
		font = thin
		wobble = clampf(wobble + PLAIN_WOBBLE, 0.0, 1.0)
		slant += deg_to_rad(PLAIN_SLANT_DEG) * (signf(slant) if absf(slant) > 0.01 else 1.0)
		size *= 0.86
		narrow *= 0.94


## The cached font for a handwriting style ("print", "felt", "scrawl").
static func font_for(hand_style: String) -> Font:
	var key := "plain" if plain_only else hand_style
	if _fonts.has(key):
		return _fonts[key]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["__none__"] if plain_only else STYLES.get(hand_style, STYLES["print"]))
	f.font_weight = int(WEIGHTS.get(hand_style, 400))
	f.multichannel_signed_distance_field = true
	f.msdf_pixel_range = 12
	f.msdf_size = 48
	_fonts[key] = f
	return f


## Whether `f` really is one of the style's handwriting fonts (a SystemFont
## falls back to the default font when none of its names is installed).
static func is_handwriting_font(f: Font, hand_style: String) -> bool:
	var system := f as SystemFont
	if system == null:
		return false
	return system.get_font_name() in (STYLES.get(hand_style, []) as Array)


## Forgets the cached fonts (after changing plain_only).
static func clear_fonts() -> void:
	_fonts.clear()


## One laid-out line of text: its characters, where each starts, and which
## are struck through (1) or underlined (2).
class Line:
	var chars: PackedStringArray = []
	var xs: PackedFloat32Array = []
	var advances: PackedFloat32Array = []
	var marks: PackedByteArray = []
	var width: float = 0.0


## Lays `text` out in lines no wider than `width`. `fit` scales the hand down
## when a page is too full. "~~words~~" are struck through, "__words__"
## underlined.
func layout(text: String, width: float, fit: float = 1.0, seed: int = 0) -> Array[Line]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, text, seed])
	var words := _words(text)
	var lines: Array[Line] = []
	var line := Line.new()
	var space := _advance(" ", fit) + 1.5
	for word: Array in words:
		var advances: PackedFloat32Array = []
		var word_w := 0.0
		for c: Array in word:
			var a := _advance(c[0], fit) + rng.randf_range(-0.35, 0.35) * wobble
			advances.append(a)
			word_w += a
		var gap := 0.0 if line.chars.is_empty() else space * rng.randf_range(0.85, 1.25)
		if not line.chars.is_empty() and line.width + gap + word_w > width:
			lines.append(line)
			line = Line.new()
			gap = 0.0
		var x := line.width + gap
		if gap > 0.0:
			# The space keeps the mark of the words around it, so a strike
			# runs on through it.
			var prev_mark := line.marks[line.marks.size() - 1]
			line.chars.append(" ")
			line.xs.append(line.width)
			line.advances.append(gap)
			line.marks.append(prev_mark if prev_mark == int(word[0][1]) else 0)
		for i in word.size():
			line.chars.append(word[i][0])
			line.xs.append(x)
			line.advances.append(advances[i])
			line.marks.append(int(word[i][1]))
			x += advances[i]
		line.width = x
	if not line.chars.is_empty():
		lines.append(line)
	return lines


## The width `text` takes on one line.
func measure(text: String, fit: float = 1.0) -> float:
	var w := 0.0
	for c in text:
		w += _advance(c, fit)
	return w


## Draws laid-out lines with their first baseline at `origin`, one ruled line
## (`line_h`) apart. Each line slopes a little and starts a little off.
func draw_lines(canvas: CanvasItem, lines: Array[Line], origin: Vector2, line_h: float, fit: float = 1.0,
		seed: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, seed, lines.size()])
	for i in lines.size():
		var start := origin + Vector2(rng.randf_range(-1.5, 1.5) * wobble, i * line_h + rng.randf_range(-1.0, 1.0) * wobble)
		var slope := rng.randf_range(-1.0, 1.0) * 0.012 * (0.35 + wobble)
		_draw_line(canvas, lines[i], start, slope, fit, rng)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## Draws a single short piece of text (a date) with its baseline at `origin`.
func draw_text(canvas: CanvasItem, text: String, origin: Vector2, fit: float = 1.0, seed: int = 0) -> void:
	var lines := layout(text, INF, fit, seed)
	draw_lines(canvas, lines, origin, 0.0, fit, seed + 7)


func scaled_size(fit: float) -> int:
	return maxi(int(round(size * fit)), 6)


func _advance(c: String, fit: float) -> float:
	var s := scaled_size(fit)
	return font.get_char_size(c.unicode_at(0), s).x * narrow + spacing * fit


func _draw_line(canvas: CanvasItem, line: Line, start: Vector2, slope: float, fit: float,
		rng: RandomNumberGenerator) -> void:
	var font_size := scaled_size(fit)
	var spread: float = ink["spread"]
	var second: float = ink["second"]
	var alpha_range: Vector2 = ink["alpha"]
	# A hand drifts as it goes: the baseline wanders slowly along the line.
	var drift_phase := rng.randf() * TAU
	var drift_len := rng.randf_range(40.0, 90.0)
	var drift := 0.8 + 1.4 * wobble
	# Each word is written as one movement: it sits a little high or low,
	# tilts a little and comes out a little bigger or smaller.
	var word_y := 0.0
	var word_turn := 0.0
	var word_grow := 1.0
	var new_word := true
	for i in line.chars.size():
		var c := line.chars[i]
		var x := line.xs[i]
		if c == " ":
			new_word = true
			continue
		if new_word:
			new_word = false
			word_y = rng.randf_range(-1.0, 1.0) * 1.1 * wobble
			word_turn = rng.randf_range(-1.0, 1.0) * deg_to_rad(1.6) * wobble
			word_grow = 1.0 + rng.randf_range(-0.05, 0.05) * wobble
		var y := x * slope + sin(drift_phase + x / drift_len) * drift + word_y \
			+ rng.randf_range(-1.0, 1.0) * 0.9 * wobble
		var turn := word_turn + rng.randf_range(-1.0, 1.0) * deg_to_rad(2.6) * wobble
		var grow := word_grow + rng.randf_range(-0.06, 0.06) * wobble
		var lean := slant + rng.randf_range(-1.0, 1.0) * deg_to_rad(2.5) * wobble
		var at := start + Vector2(x, y)
		var x_axis := Vector2(narrow * grow, 0.0).rotated(turn)
		var y_axis := Vector2(-tan(lean), 1.0).rotated(turn) * grow
		canvas.draw_set_transform_matrix(Transform2D(x_axis, y_axis, at))
		# Pressure: darker ink, and a heavier second stroke.
		var a := lerpf(alpha_range.x, alpha_range.y, clampf(rng.randf() * 0.7 + pressure * 0.5, 0.0, 1.0))
		var ink_color := Color(color, a)
		canvas.draw_char(font, Vector2.ZERO, c, font_size, ink_color)
		var offset := Vector2(spread * (0.6 + pressure * 0.6), rng.randf_range(-0.2, 0.25))
		canvas.draw_char(font, offset, c, font_size, Color(color, a * second * (0.5 + pressure * 0.5)))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_marks(canvas, line, start, slope, fit, rng)


## Strike-throughs and underlines, drawn as slightly wavy pen strokes.
func _draw_marks(canvas: CanvasItem, line: Line, start: Vector2, slope: float, fit: float,
		rng: RandomNumberGenerator) -> void:
	var i := 0
	var n := line.chars.size()
	while i < n:
		var mark := line.marks[i]
		if mark == 0:
			i += 1
			continue
		var j := i
		while j + 1 < n and line.marks[j + 1] == mark:
			j += 1
		var x0 := line.xs[i] - 1.0
		var x1 := line.xs[j] + line.advances[j] + 1.0
		var y := -scaled_size(fit) * 0.3 if mark == 1 else 3.0
		var points := PackedVector2Array()
		var steps := maxi(int((x1 - x0) / 6.0), 2)
		for k in steps + 1:
			var x := lerpf(x0, x1, float(k) / steps)
			points.append(start + Vector2(x, y + x * slope + rng.randf_range(-0.6, 0.6)))
		var width := 1.3 + pressure * 0.6
		canvas.draw_polyline(points, Color(color, (ink["alpha"] as Vector2).y * 0.9), width, true)
		if mark == 1:
			# Scored twice, the way people cross things out.
			for k in points.size():
				points[k] += Vector2(0.0, rng.randf_range(1.2, 2.0))
			canvas.draw_polyline(points, Color(color, (ink["alpha"] as Vector2).y * 0.7), width * 0.8, true)
		i = j + 1


## Splits text into words of [character, mark] pairs, reading the markup.
static func _words(text: String) -> Array:
	var words: Array = []
	var word: Array = []
	var mark := 0
	var i := 0
	while i < text.length():
		var two := text.substr(i, 2)
		if two == "~~" or two == "__":
			var m := 1 if two == "~~" else 2
			mark = 0 if mark == m else m
			i += 2
			continue
		var c := text[i]
		if c == " " or c == "\n":
			if not word.is_empty():
				words.append(word)
				word = []
		else:
			word.append([c, mark])
		i += 1
	if not word.is_empty():
		words.append(word)
	return words


## The text without its markup.
static func plain_text(text: String) -> String:
	return text.replace("~~", "").replace("__", "")
