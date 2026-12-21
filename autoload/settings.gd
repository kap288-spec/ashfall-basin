extends Node
## Player preferences, saved to user://settings.cfg. Other systems read values
## with get_value() and listen to `changed` instead of polling. Settings with
## no scene to own them, such as render scale, are applied here.

signal changed(key: StringName, value: Variant)

enum Quality { LOW, HIGH, ULTRA }
enum ArtStyle { REALISTIC, PAINTERLY }

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "settings"
const DEFAULTS: Dictionary[StringName, Variant] = {
	&"head_bob": true,
	## Degrees of turn per pixel of mouse movement.
	&"mouse_sensitivity": 0.12,
	## Degrees per second at full stick.
	&"controller_look_speed": 150.0,
	&"invert_y": false,
	## HIGH adds volumetric fog; ULTRA also adds ambient occlusion (SSAO),
	## which costs about 3 ms a frame because the terrain shader runs twice.
	&"effects_quality": Quality.HIGH,
	## Fraction of the window resolution the 3D world renders at. Below 1 it is
	## upscaled with MetalFX on Macs (Godot uses FSR 1 elsewhere). 0 means
	## automatic: see auto_render_scale().
	&"render_scale": 0.0,
	## Which StylePreset the world uses (art/styles/).
	&"art_style": ArtStyle.PAINTERLY,
	## The zoomed-in map in the HUD's bottom-left corner.
	&"minimap": true,
}
## Pixel count the automatic render scale aims for, about 1600 x 1000. More
## than this costs too much on a MacBook Air's GPU to hold 60 fps.
const AUTO_SCALE_TARGET_PIXELS := 1_600_000.0

var path: String = DEFAULT_PATH
var _values: Dictionary[StringName, Variant] = DEFAULTS.duplicate()


func _ready() -> void:
	load_settings()
	get_tree().root.size_changed.connect(_apply_render_scale)
	changed.connect(func(key: StringName, _value: Variant) -> void:
		if key == &"render_scale":
			_apply_render_scale())
	_apply_render_scale()


## Render scale that keeps the 3D resolution near AUTO_SCALE_TARGET_PIXELS.
static func auto_render_scale(window_size: Vector2i) -> float:
	var pixels := float(maxi(window_size.x * window_size.y, 1))
	return clampf(sqrt(AUTO_SCALE_TARGET_PIXELS / pixels), 0.5, 1.0)


func _apply_render_scale() -> void:
	var root := get_tree().root
	var scale: float = get_value(&"render_scale")
	if scale <= 0.0:
		scale = auto_render_scale(root.size)
	# Spatial upscalers are cheap; temporal ones (FSR 2) cost more than they save
	# on Apple GPUs. At full size, skip upscaling entirely.
	if scale >= 0.99:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		root.scaling_3d_scale = 1.0
	else:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL
		root.scaling_3d_scale = scale


func get_value(key: StringName) -> Variant:
	assert(DEFAULTS.has(key), "Unknown setting: %s" % key)
	return _values[key]


func set_value(key: StringName, value: Variant) -> void:
	assert(DEFAULTS.has(key), "Unknown setting: %s" % key)
	if typeof(value) != typeof(DEFAULTS[key]):
		push_warning("Setting %s expects %s, got %s" % [key, type_string(typeof(DEFAULTS[key])), type_string(typeof(value))])
		return
	if _values[key] == value:
		return
	_values[key] = value
	changed.emit(key, value)
	save_settings()


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key in DEFAULTS:
		var stored: Variant = file.get_value(SECTION, String(key), DEFAULTS[key])
		# Ignore stored values of the wrong type, such as from an older version.
		if typeof(stored) == typeof(DEFAULTS[key]):
			_values[key] = stored


func save_settings() -> void:
	var file := ConfigFile.new()
	for key in _values:
		file.set_value(SECTION, String(key), _values[key])
	var err := file.save(path)
	if err != OK:
		push_warning("Could not save settings to %s: %s" % [path, error_string(err)])


func reset_to_defaults() -> void:
	for key in DEFAULTS:
		set_value(key, DEFAULTS[key])
