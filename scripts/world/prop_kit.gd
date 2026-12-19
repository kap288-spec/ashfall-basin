class_name PropKit
extends RefCounted
## Node helpers shared by the prop and building builders: the mesh cache,
## mesh instances, static colliders, anchors and lights.

## Built meshes by key, so building the same kind twice reuses them.
static var _meshes: Dictionary = {}
static var _shapes: Dictionary = {}


## The cached mesh for `key`, built with `build` (a static func returning an
## ArrayMesh) the first time it is asked for.
static func mesh(key: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var built: ArrayMesh = build.call()
		_meshes[key] = built
	return _meshes[key]


## The cached shape for `key`, built with `build` the first time.
static func shape(key: String, build: Callable) -> Shape3D:
	if not _shapes.has(key):
		var built: Shape3D = build.call()
		_shapes[key] = built
	return _shapes[key]


## Empties the caches (tests use it to check meshes build from scratch).
static func clear_cache() -> void:
	_meshes.clear()
	_shapes.clear()


## A new prop root named `kind`.
static func root(kind: String) -> Node3D:
	var node := Node3D.new()
	node.name = kind
	return node


## Adds a MeshInstance3D showing `m` at `xform`.
static func add_mesh(parent: Node3D, m: Mesh, node_name: String = "Mesh",
		xform: Transform3D = Transform3D.IDENTITY, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = m
	mi.transform = xform
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Adds a StaticBody3D; `surface` names what footsteps sound like on it.
static func body(parent: Node3D, node_name: String = "Collision", surface: String = "") -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	if surface != "":
		sb.set_meta(&"surface", surface)
	parent.add_child(sb)
	return sb


## Adds a box collider of `size` centered at `xform` to `sb`.
static func box(sb: StaticBody3D, xform: Transform3D, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return _collider(sb, shape, xform)


## Adds an axis-aligned box collider spanning `lo` to `hi`.
static func box_span(sb: StaticBody3D, lo: Vector3, hi: Vector3) -> CollisionShape3D:
	return box(sb, Transform3D(Basis.IDENTITY, (lo + hi) * 0.5), (hi - lo).abs())


## Adds an upright cylinder collider standing on `base`.
static func cylinder(sb: StaticBody3D, base: Vector3, radius: float, height: float) -> CollisionShape3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return _collider(sb, shape, Transform3D(Basis.IDENTITY, base + Vector3.UP * height * 0.5))


static func _collider(sb: StaticBody3D, shape: Shape3D, xform: Transform3D) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xform
	sb.add_child(cs)
	return cs


## Adds a Marker3D anchor at `pos`; its -Z points along `yaw_deg`.
static func marker(parent: Node3D, node_name: String, pos: Vector3, yaw_deg: float = 0.0) -> Marker3D:
	var m := Marker3D.new()
	m.name = node_name
	m.position = pos
	m.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(m)
	return m


## Adds a warm OmniLight3D.
static func omni(parent: Node3D, node_name: String, pos: Vector3, color: Color, energy: float,
		light_range: float, shadows: bool = false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.shadow_enabled = shadows
	parent.add_child(light)
	return light


## Adds an instance of another prop kind under `parent` at `xform`.
static func add_prop(parent: Node3D, kind: String, xform: Transform3D) -> Node3D:
	var node := PropFactory.build(kind)
	node.transform = xform
	parent.add_child(node)
	return node


## Turns every direct child of `node` by `yaw` radians around the origin (to
## flip a building built facing +Z so it faces -Z).
static func turn_children(node: Node3D, yaw: float) -> void:
	var turn := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	for child in node.get_children():
		var n3 := child as Node3D
		if n3 != null:
			n3.transform = turn * n3.transform
