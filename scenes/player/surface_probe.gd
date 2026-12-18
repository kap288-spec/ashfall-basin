class_name SurfaceProbe
extends RayCast3D
## Works out what the player is standing on. Objects can name their surface
## with "surface" metadata (the footbridge says "wood"); otherwise the terrain's
## painted texture decides.

signal surface_changed(surface: Surface.Type)

var surface: Surface.Type = Surface.Type.GRASS
var _terrain: Terrain3D


func _ready() -> void:
	_terrain = get_tree().get_first_node_in_group(&"terrain") as Terrain3D


func _physics_process(_delta: float) -> void:
	if not is_colliding():
		return # Airborne: keep the last surface for the landing.
	var found := surface
	var collider := get_collider()
	if collider != null and collider.has_meta(&"surface"):
		found = Surface.from_name(String(collider.get_meta(&"surface")))
	elif _terrain != null and _terrain.data != null:
		found = Surface.from_terrain_texture(_terrain.data.get_texture_id(get_collision_point()))
	if found != surface:
		surface = found
		surface_changed.emit(surface)
