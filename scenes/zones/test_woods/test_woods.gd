extends Node3D
## The milestone 2 test zone: puts the player on the trailhead.

@onready var player: Player = $Player
@onready var spawn: Marker3D = $Generated/SpawnPoint


func _ready() -> void:
	player.global_transform = spawn.global_transform
	player.reset_physics_interpolation()
