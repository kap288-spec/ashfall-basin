extends GutTest
## The headlamp in the mine (Hands.set_underground, DayNight.set_interior):
## brighter, wider and reaching down the tunnel, where the painterly shaders
## would otherwise cut it off a few meters out, and the mine is not buried
## in the valley's ground fog.

const GAME_UI := preload("res://scenes/ui/game_ui.tscn")
const DAY_NIGHT := preload("res://scenes/zones/shared/day_night.tscn")
const SCRATCH_SAVE := "user://test_headlamp_save.json"

var hands: Hands
var _save_path: String


func before_each() -> void:
	_save_path = SaveSystem.path
	SaveSystem.path = SCRATCH_SAVE
	GameState.reset()
	var gui := GAME_UI.instantiate() as GameUI
	add_child_autofree(gui)
	var world := Node3D.new()
	add_child_autofree(world)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	world.add_child(player)
	var camera := player.get_node("Neck/Bob/Head/Camera3D") as Camera3D
	hands = Hands.new()
	player.add_child(hands)
	hands.setup(gui, player, camera)


func after_each() -> void:
	SaveSystem.path = _save_path
	GameState.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _lamp() -> SpotLight3D:
	return hands.get("_headlamp") as SpotLight3D


## A light's attenuation at `distance` (Godot's: a smooth window to its
## range, over distance to the power of its falloff), which the painterly
## light function reads as lit only above one half.
static func _attenuation(light: SpotLight3D, distance: float) -> float:
	var nd := pow(distance / light.spot_range, 4.0)
	var window := pow(maxf(1.0 - nd, 0.0), 2.0)
	return window * pow(maxf(distance, 0.0001), -light.spot_attenuation)


func test_in_the_mine_the_lamp_is_brighter_and_wider() -> void:
	var lamp := _lamp()
	var energy := lamp.light_energy
	var angle := lamp.spot_angle
	hands.set_underground(true)
	assert_gt(lamp.light_energy, energy, "brighter underground")
	assert_gt(lamp.spot_angle, angle, "and a wider beam")
	hands.set_underground(false)
	assert_eq(lamp.light_energy, energy, "back to the outdoor brightness")
	assert_eq(lamp.spot_angle, angle, "and beam")
	assert_eq(lamp.spot_range, Hands.LAMP_RANGE, "and reach")
	assert_almost_eq(lamp.spot_attenuation, Hands.LAMP_FALLOFF, 0.0001, "and falloff")


func test_in_the_mine_the_beam_reaches_down_the_tunnel() -> void:
	var lamp := _lamp()
	assert_lt(_attenuation(lamp, 5.0), 0.5, "outdoors' falloff would end the painterly beam within 5 m")
	hands.set_underground(true)
	for d: float in [1.0, 5.0, 10.0, 20.0]:
		assert_gt(_attenuation(lamp, d), 0.5, "lit %.0f m down the tunnel" % d)
	assert_lt(DayNight.MINE_FOG_END, lamp.spot_range, "the fog has faded it out before the beam ends")


func test_the_mine_has_no_ground_fog() -> void:
	var day_night := DAY_NIGHT.instantiate() as DayNight
	add_child_autofree(day_night)
	day_night.set_interior(true)
	var env := day_night.world_environment.environment
	assert_eq(env.fog_height_density, 0.0, "the valley's ground fog doesn't reach 300 m down")
	if env.fog_mode == Environment.FOG_MODE_DEPTH:
		assert_eq(env.fog_depth_end, DayNight.MINE_FOG_END, "the tunnel's own fog")
	else:
		assert_eq(env.fog_density, DayNight.MINE_FOG_DENSITY, "the tunnel's own fog")
	day_night.set_interior(false)
	assert_false(day_night.interior, "and outside again")
