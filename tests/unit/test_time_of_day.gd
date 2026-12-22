extends GutTest

const TimeOfDayScript := preload("res://autoload/time_of_day.gd")
const JUNE := 23.4

var clock: Node


func before_each() -> void:
	clock = autofree(TimeOfDayScript.new())


func test_format_clock() -> void:
	assert_eq(TimeOfDayScript.format_clock(0.0), "12:00 AM")
	assert_eq(TimeOfDayScript.format_clock(6.5), "6:30 AM")
	assert_eq(TimeOfDayScript.format_clock(12.0), "12:00 PM")
	assert_eq(TimeOfDayScript.format_clock(13.75), "1:45 PM")
	assert_eq(TimeOfDayScript.format_clock(23.999), "11:59 PM")
	assert_eq(TimeOfDayScript.format_clock(24.0), "12:00 AM")


func test_set_hour_wraps_around_midnight() -> void:
	clock.set_hour(25.5)
	assert_almost_eq(clock.hour, 1.5, 0.0001)
	clock.set_hour(-1.0)
	assert_almost_eq(clock.hour, 23.0, 0.0001)


func test_time_advances_with_real_time() -> void:
	clock.hour = 9.0
	clock.seconds_per_hour = 60.0
	clock._process(30.0)
	assert_almost_eq(clock.hour, 9.5, 0.0001)


func test_paused_clock_does_not_advance() -> void:
	clock.hour = 9.0
	clock.running = false
	clock._process(600.0)
	assert_eq(clock.hour, 9.0)


func test_running_clock_stops_at_stop_hour_and_waits() -> void:
	clock.hour = 19.0
	clock.seconds_per_hour = 60.0
	clock.stop_hour = 19.5
	clock._process(20.0)
	assert_almost_eq(clock.hour, 19.0 + 1.0 / 3.0, 0.0001)
	clock._process(60.0)
	assert_almost_eq(clock.hour, 19.5, 0.0001, "stops on the hour, not past it")
	clock._process(600.0)
	assert_almost_eq(clock.hour, 19.5, 0.0001, "and waits there")
	clock.set_hour(21.0)
	clock._process(30.0)
	assert_almost_eq(clock.hour, 21.5, 0.0001, "a jump past it lets it run on")
	clock.stop_hour = -1.0
	clock.hour = 19.5
	clock._process(30.0)
	assert_almost_eq(clock.hour, 20.0, 0.0001, "with no stop it runs")


func test_stop_hour_after_midnight() -> void:
	clock.hour = 23.5
	clock.seconds_per_hour = 60.0
	clock.stop_hour = 0.5
	clock._process(600.0)
	assert_almost_eq(clock.hour, 0.5, 0.0001)


func test_hour_passed_fires_on_the_hour() -> void:
	clock.hour = 9.9
	watch_signals(clock)
	clock.advance(0.05)
	assert_signal_not_emitted(clock, "hour_passed")
	clock.advance(0.1)
	assert_signal_emitted_with_parameters(clock, "hour_passed", [10])


func test_noon_sun_height_matches_latitude() -> void:
	# Highest sun on June 20 at 46°N: 90 - 46 + 23.4 = 67.4 degrees.
	var noon := TimeOfDayScript.sun_elevation_at(TimeOfDayScript.SOLAR_NOON_HOUR, JUNE)
	assert_almost_eq(noon, 67.4, 0.1)


func test_sun_is_down_at_midnight() -> void:
	assert_lt(TimeOfDayScript.sun_elevation_at(0.0, JUNE), -15.0)


func test_june_sunrise_and_sunset_times() -> void:
	var sunrise := _crossing(3.0, 9.0)
	var sunset := _crossing(19.0, 23.0)
	assert_between(sunrise, 5.5, 6.25, "sunrise around 5:50 AM")
	assert_between(sunset, 21.0, 21.75, "sunset around 9:20 PM")


func test_sun_rises_east_peaks_south_sets_west() -> void:
	assert_gt(TimeOfDayScript.sun_direction_at(8.0, JUNE).x, 0.0, "morning sun in the east")
	assert_gt(TimeOfDayScript.sun_direction_at(TimeOfDayScript.SOLAR_NOON_HOUR, JUNE).z, 0.0, "noon sun in the south (+z)")
	assert_lt(TimeOfDayScript.sun_direction_at(19.0, JUNE).x, 0.0, "evening sun in the west")


func test_sun_direction_is_normalized() -> void:
	for h in [0.0, 5.0, 9.5, 13.6, 18.0, 22.0]:
		assert_almost_eq(TimeOfDayScript.sun_direction_at(h, JUNE).length(), 1.0, 0.0001)


## Hour, within [from, to], where the sun crosses the horizon.
func _crossing(from: float, to: float) -> float:
	var step := 1.0 / 60.0
	var h := from
	var was_up := TimeOfDayScript.sun_elevation_at(h, JUNE) > 0.0
	while h < to:
		h += step
		var up := TimeOfDayScript.sun_elevation_at(h, JUNE) > 0.0
		if up != was_up:
			return h
	return -1.0
