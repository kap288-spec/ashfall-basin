class_name InstanceCollisionData
extends Resource
## Collision for objects drawn by the Terrain3D instancer, which has no
## collision of its own. One entry per object: an upright cylinder or a box
## turned around the vertical axis.

enum ShapeKind { CYLINDER, BOX }

@export var shape_kind: ShapeKind = ShapeKind.CYLINDER
## Center of each shape in world space.
@export var positions: PackedVector3Array = PackedVector3Array()
## Cylinder: x = radius, y = height. Box: full size.
@export var sizes: PackedVector3Array = PackedVector3Array()
## Rotation around the vertical axis, in radians (boxes only).
@export var yaws: PackedFloat32Array = PackedFloat32Array()


func add(position: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	positions.append(position)
	sizes.append(size)
	yaws.append(yaw)


func count() -> int:
	return positions.size()
