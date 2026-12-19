class_name CollapseBlocker
extends StaticBody3D
## The rubble that falls across the mine tunnel when it collapses behind Cal.
## Starts hidden with its collision off; set_active(true) drops it in place.


## Shows the rubble and turns its collision on (or hides it and turns it off).
func set_active(on: bool) -> void:
	visible = on
	for child in get_children():
		var cs := child as CollisionShape3D
		if cs != null:
			cs.set_deferred(&"disabled", not on)
