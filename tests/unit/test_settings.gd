extends GutTest

const SettingsScript := preload("res://autoload/settings.gd")
const TEST_PATH := "user://test_settings.cfg"

var settings: Node


func before_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	settings = autofree(SettingsScript.new())
	settings.path = TEST_PATH


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_defaults() -> void:
	assert_eq(settings.get_value(&"head_bob"), true)
	assert_eq(settings.get_value(&"effects_quality"), SettingsScript.Quality.HIGH)
	assert_eq(settings.get_value(&"minimap"), true, "the minimap is on by default")


func test_set_value_emits_changed() -> void:
	watch_signals(settings)
	settings.set_value(&"head_bob", false)
	assert_eq(settings.get_value(&"head_bob"), false)
	assert_signal_emitted_with_parameters(settings, "changed", [&"head_bob", false])


func test_same_value_does_not_emit() -> void:
	watch_signals(settings)
	settings.set_value(&"head_bob", true)
	assert_signal_not_emitted(settings, "changed")


func test_wrong_type_is_rejected() -> void:
	settings.set_value(&"mouse_sensitivity", "fast")
	assert_eq(settings.get_value(&"mouse_sensitivity"), SettingsScript.DEFAULTS[&"mouse_sensitivity"])


func test_values_survive_a_restart() -> void:
	settings.set_value(&"head_bob", false)
	settings.set_value(&"mouse_sensitivity", 0.3)
	var reloaded: Node = autofree(SettingsScript.new())
	reloaded.path = TEST_PATH
	reloaded.load_settings()
	assert_eq(reloaded.get_value(&"head_bob"), false)
	assert_almost_eq(reloaded.get_value(&"mouse_sensitivity"), 0.3, 0.0001)


func test_reset_to_defaults() -> void:
	settings.set_value(&"head_bob", false)
	settings.reset_to_defaults()
	assert_eq(settings.get_value(&"head_bob"), true)


func test_auto_render_scale_caps_3d_pixels() -> void:
	assert_eq(SettingsScript.auto_render_scale(Vector2i(1600, 900)), 1.0, "small windows render at full size")
	assert_almost_eq(SettingsScript.auto_render_scale(Vector2i(2940, 1838)), 0.54, 0.01, "MacBook Air fullscreen")
	assert_eq(SettingsScript.auto_render_scale(Vector2i(7680, 4320)), 0.5, "never below half")
