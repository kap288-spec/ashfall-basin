extends Node
## The clock, and where the sun is. The sun follows the real path for the
## basin's latitude on the current date, so dawn, dusk and shadows line up
## with the season. Scenes that draw the sky listen to `time_changed`.

signal time_changed(hour: float)
signal hour_passed(hour: int)

## Real seconds per in-game hour. 60 means a full day takes 24 minutes.
@export var seconds_per_hour: float = 60.0
@export var running: bool = true

## The northern Rockies.
const LATITUDE_DEG := 46.0
## Local clock time when the sun is highest (daylight saving time).
const SOLAR_NOON_HOUR := 13.6

## 0 to 24.
var hour: float = 9.0
## Sun's declination for the current date in degrees: +23.4 on June 20.
var declination_deg: float = 23.4
## While 0 or more, the running clock stops when it reaches this hour and
## waits there: TaskManager holds back an evening the story isn't ready for.
## set_hour() and advance() still jump anywhere.
var stop_hour: float = -1.0


func _process(delta: float) -> void:
	if running and seconds_per_hour > 0.0:
		run(delta / seconds_per_hour)


## Lets the clock run on by `hours`, up to `stop_hour` if one is set.
func run(hours: float) -> void:
	if stop_hour >= 0.0:
		var left := fposmod(stop_hour - hour, 24.0)
		if left > 24.0 - 0.001:
			return # A hair past it: it stopped there.
		if hours >= left:
			if left > 0.0:
				set_hour(stop_hour)
			return
	advance(hours)


func advance(hours: float) -> void:
	set_hour(hour + hours)


func set_hour(value: float) -> void:
	var previous := floori(hour)
	hour = wrapf(value, 0.0, 24.0)
	time_changed.emit(hour)
	if floori(hour) != previous:
		hour_passed.emit(floori(hour))


func sun_direction() -> Vector3:
	return sun_direction_at(hour, declination_deg)


func sun_elevation_deg() -> float:
	return sun_elevation_at(hour, declination_deg)


## Direction toward the sun in world space (x east, y up, -z north).
static func sun_direction_at(at_hour: float, declination: float) -> Vector3:
	var lat := deg_to_rad(LATITUDE_DEG)
	var dec := deg_to_rad(declination)
	var hour_angle := deg_to_rad((at_hour - SOLAR_NOON_HOUR) * 15.0)
	var sin_elev := sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(hour_angle)
	var elev := asin(clampf(sin_elev, -1.0, 1.0))
	var cos_az := (sin(dec) - sin_elev * sin(lat)) / maxf(cos(elev) * cos(lat), 0.0001)
	var azimuth := acos(clampf(cos_az, -1.0, 1.0)) # From north, toward east.
	if hour_angle > 0.0:
		azimuth = TAU - azimuth
	return Vector3(cos(elev) * sin(azimuth), sin(elev), -cos(elev) * cos(azimuth))


static func sun_elevation_at(at_hour: float, declination: float) -> float:
	return rad_to_deg(asin(sun_direction_at(at_hour, declination).y))


## "6:05 AM" style clock text.
static func format_clock(at_hour: float) -> String:
	var total_minutes := floori(wrapf(at_hour, 0.0, 24.0) * 60.0)
	var h := total_minutes / 60
	var m := total_minutes % 60
	var suffix := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, suffix]
