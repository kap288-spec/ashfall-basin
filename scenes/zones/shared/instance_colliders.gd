class_name InstanceColliders
extends Node3D
## Builds static collision for instanced trees or rocks from an
## InstanceCollisionData resource. Shapes are grouped into one physics body per
## grid cell, created directly on the physics server so thousands of objects
## don't need thousands of nodes. Ray hits on these bodies report this node as
## the collider, so its "surface" metadata sets the footstep sound.

@export var data: InstanceCollisionData
## Footstep surface when standing on these shapes. See Surface.from_name().
@export var surface: String = "rock"
@export var cell_size: float = 64.0

var _bodies: Array[RID] = []
var _shapes: Array[RID] = []


func _ready() -> void:
	set_meta(&"surface", surface)
	if data == null:
		push_warning("%s has no collision data" % name)
		return
	var cells: Dictionary[Vector2i, RID] = {}
	var space := get_world_3d().space
	for i in data.count():
		var pos := data.positions[i]
		var cell := Vector2i(floori(pos.x / cell_size), floori(pos.z / cell_size))
		if not cells.has(cell):
			var body := PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_space(body, space)
			PhysicsServer3D.body_attach_object_instance_id(body, get_instance_id())
			cells[cell] = body
			_bodies.append(body)
		var shape := _make_shape(data.sizes[i])
		var xform := Transform3D(Basis(Vector3.UP, data.yaws[i]), pos)
		PhysicsServer3D.body_add_shape(cells[cell], shape, xform)


func _exit_tree() -> void:
	for body in _bodies:
		PhysicsServer3D.free_rid(body)
	for shape in _shapes:
		PhysicsServer3D.free_rid(shape)
	_bodies.clear()
	_shapes.clear()


func _make_shape(size: Vector3) -> RID:
	var shape: RID
	if data.shape_kind == InstanceCollisionData.ShapeKind.CYLINDER:
		shape = PhysicsServer3D.cylinder_shape_create()
		PhysicsServer3D.shape_set_data(shape, {"radius": size.x, "height": size.y})
	else:
		shape = PhysicsServer3D.box_shape_create()
		PhysicsServer3D.shape_set_data(shape, size * 0.5)
	_shapes.append(shape)
	return shape
