extends Node3D
## Style test: starts the test woods in the Burn at sunset, facing the sun,
## with the painterly art style on. Switch styles from the pause menu (Esc) to
## compare. Play it with F6 (Run Current Scene) in the editor.

const BURN_SPOT := Vector2(200.0, -40.0)
const SUNSET_HOUR := 21.0

@export var style: Settings.ArtStyle = Settings.ArtStyle.PAINTERLY

@onready var zone: Node3D = $TestWoods


func _ready() -> void:
	Settings.set_value(&"art_style", style)
	TimeOfDay.set_hour(SUNSET_HOUR)
	var terrain := get_tree().get_first_node_in_group(&"terrain") as Terrain3D
	var player: Player = zone.get_node("Player")
	var ground := terrain.data.get_height(Vector3(BURN_SPOT.x, 0.0, BURN_SPOT.y))
	var sun := TimeOfDay.sun_direction()
	var facing := atan2(-sun.x, -sun.z)
	player.global_position = Vector3(BURN_SPOT.x, ground + 0.2, BURN_SPOT.y)
	player.neck.rotation.y = facing
	player.reset_physics_interpolation()
