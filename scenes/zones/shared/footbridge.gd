@tool
class_name Footbridge
extends StaticBody3D
## A plank footbridge with a ramp at each end and handrails. Its geometry and
## collision are built from the exported sizes, so one scene fits any crossing.
## The span runs along local X. Footsteps on it sound like wood.

@export var deck_length: float = 10.0:
	set(value):
		deck_length = value
		_rebuild()
@export var width: float = 1.6:
	set(value):
		width = value
		_rebuild()
@export var ramp_length: float = 2.4:
	set(value):
		ramp_length = value
		_rebuild()
## How far each ramp drops from the deck to the ground.
@export var ramp_drop: float = 0.5:
	set(value):
		ramp_drop = value
		_rebuild()

const PLANK_WIDTH := 0.24
const PLANK_GAP := 0.03
const PLANK_THICKNESS := 0.07
const RAIL_HEIGHT := 1.0

var _built: Array[Node] = []


func _ready() -> void:
	set_meta(&"surface", "wood")
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for node in _built:
		node.queue_free()
	_built.clear()

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("7a5a3c")
	wood.roughness = 0.9
	var dark_wood := StandardMaterial3D.new()
	dark_wood.albedo_color = Color("553f2b")
	dark_wood.roughness = 0.9

	var half := deck_length * 0.5
	var ramp_angle := atan2(ramp_drop, ramp_length)
	var ramp_run := sqrt(ramp_length * ramp_length + ramp_drop * ramp_drop)

	# Deck and ramps: planks across the span, and one collision box each.
	var plank_xforms: Array[Transform3D] = []
	_add_planks(plank_xforms, Transform3D(Basis(), Vector3(-half, 0, 0)), deck_length)
	var right := Transform3D(Basis(Vector3.BACK, -ramp_angle), Vector3(half, 0, 0))
	var left := Transform3D(Basis(Vector3.BACK, ramp_angle), Vector3(-half, 0, 0))
	_add_planks(plank_xforms, right, ramp_run)
	_add_planks(plank_xforms, left.translated_local(Vector3(-ramp_run, 0, 0)), ramp_run)
	_add_multimesh(plank_xforms, Vector3(PLANK_WIDTH, PLANK_THICKNESS, width), wood)

	_add_box_collision(Transform3D(Basis(), Vector3(0, -PLANK_THICKNESS * 0.5, 0)), Vector3(deck_length, PLANK_THICKNESS, width))
	_add_box_collision(right.translated_local(Vector3(ramp_run * 0.5, -PLANK_THICKNESS * 0.5, 0)), Vector3(ramp_run, PLANK_THICKNESS, width))
	_add_box_collision(left.translated_local(Vector3(-ramp_run * 0.5, -PLANK_THICKNESS * 0.5, 0)), Vector3(ramp_run, PLANK_THICKNESS, width))

	# Stringers under the deck, posts and rails along both sides.
	var frame_xforms: Array[Transform3D] = []
	var frame_sizes: Array[Vector3] = []
	for side in [-1.0, 1.0]:
		var z: float = side * (width * 0.5 - 0.1)
		frame_xforms.append(Transform3D(Basis(), Vector3(0, -0.2, z)))
		frame_sizes.append(Vector3(deck_length + 0.6, 0.25, 0.14))
		var posts := int(deck_length / 2.0) + 1
		for i in posts:
			var x := -half + deck_length * float(i) / float(posts - 1)
			frame_xforms.append(Transform3D(Basis(), Vector3(x, RAIL_HEIGHT * 0.5, side * width * 0.5)))
			frame_sizes.append(Vector3(0.1, RAIL_HEIGHT, 0.1))
		frame_xforms.append(Transform3D(Basis(), Vector3(0, RAIL_HEIGHT, side * width * 0.5)))
		frame_sizes.append(Vector3(deck_length, 0.08, 0.08))
		_add_box_collision(Transform3D(Basis(), Vector3(0, RAIL_HEIGHT * 0.5, side * width * 0.5)), Vector3(deck_length, RAIL_HEIGHT, 0.1))
	for i in frame_xforms.size():
		var mesh := BoxMesh.new()
		mesh.size = frame_sizes[i]
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = dark_wood
		part.transform = frame_xforms[i]
		_keep(part)


func _add_planks(out: Array[Transform3D], start: Transform3D, length: float) -> void:
	var count := int(length / (PLANK_WIDTH + PLANK_GAP))
	var step := length / count
	for i in count:
		out.append(start.translated_local(Vector3(step * (i + 0.5), -PLANK_THICKNESS * 0.5, 0)))


func _add_multimesh(xforms: Array[Transform3D], size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	_keep(node)


func _add_box_collision(xform: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xform
	_keep(col)


## Generated children are not saved with the scene: they are rebuilt on load.
func _keep(node: Node) -> void:
	add_child(node, false, Node.INTERNAL_MODE_FRONT)
	_built.append(node)
