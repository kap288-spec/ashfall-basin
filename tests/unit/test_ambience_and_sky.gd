extends GutTest

const AudioDirectorScript := preload("res://autoload/audio_director.gd")


func test_night_has_insects_and_owls_but_no_birds() -> void:
	var levels := AudioDirectorScript.layer_levels(0.5)
	assert_almost_eq(levels[&"insects"], 1.0, 0.01)
	assert_almost_eq(levels[&"owls"], 1.0, 0.01)
	assert_almost_eq(levels[&"birds"], 0.0, 0.01)


func test_dawn_chorus_is_loudest_birdsong() -> void:
	var dawn := AudioDirectorScript.layer_levels(6.5)[&"birds"]
	var midday := AudioDirectorScript.layer_levels(12.0)[&"birds"]
	assert_gt(dawn, 0.9)
	assert_between(midday, 0.3, 0.6)


func test_midday_is_quiet_of_insects_and_owls() -> void:
	var levels := AudioDirectorScript.layer_levels(12.0)
	assert_almost_eq(levels[&"insects"], 0.0, 0.01)
	assert_almost_eq(levels[&"owls"], 0.0, 0.01)


func test_wind_always_plays() -> void:
	for h in range(0, 24):
		assert_gt(AudioDirectorScript.layer_levels(float(h))[&"wind"], 0.2)


func test_sky_sample_clamps_and_interpolates() -> void:
	var values: Array[float] = [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0]
	assert_eq(DayNight.sample(values, -90.0), 0.0)
	assert_eq(DayNight.sample(values, 90.0), 6.0)
	# 2° is 80% of the way from the -2° key (value 2) to the 3° key (value 3).
	assert_almost_eq(DayNight.sample(values, 2.0), 2.8, 0.0001)
	var colors: Array[Color] = [Color.BLACK, Color.BLACK, Color.BLACK, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
	var mid: Color = DayNight.sample(colors, 0.5)
	assert_almost_eq(mid.r, 0.5, 0.001)
