class_name AnimalMeshKit
extends RefCounted
## Builds one low-poly painterly mesh from simple shapes: ellipsoids, tapered
## tubes and cones. Colors go in the vertex colors, authored as sRGB like the
## other painterly models (the painterly shader converts them). Shapes are
## given in model space; `origin` is subtracted so the mesh sits in its
## joint's local space. Every triangle is wound to face outward.

## Unit icospheres by subdivision: [PackedVector3Array, PackedInt32Array].
static var _ico_cache: Dictionary = {}
static var _build_verts := PackedVector3Array()

var origin: Vector3
var _st := SurfaceTool.new()
var _triangles: int = 0


func _init(p_origin: Vector3 = Vector3.ZERO) -> void:
	origin = p_origin
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


## True when no shape was added.
func is_empty() -> bool:
	return _triangles == 0


## Finishes the mesh with the given material.
func commit(material: Material) -> ArrayMesh:
	_st.set_material(material)
	return _st.commit()


## An ellipsoid. Color runs from `bottom` (underside) to `top` by the surface
## normal, so the back reads lighter and the belly darker. `turn` rotates it.
func ellipsoid(center: Vector3, radii: Vector3, top: Color, bottom: Color,
		subdivisions: int = 2, turn: Basis = Basis.IDENTITY, lumpy: float = 0.0) -> void:
	var ico: Array = _icosphere(subdivisions)
	var verts: PackedVector3Array = ico[0]
	var faces: PackedInt32Array = ico[1]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	points.resize(verts.size())
	normals.resize(verts.size())
	for i in verts.size():
		var u: Vector3 = verts[i]
		var bump := 1.0 + lumpy * sin(u.x * 7.3 + u.z * 3.1) * cos(u.y * 5.7 - u.z * 2.3)
		points[i] = center + turn * (u * radii * bump)
		normals[i] = (turn * (u / radii)).normalized()
	for f in range(0, faces.size(), 3):
		var a := faces[f]
		var b := faces[f + 1]
		var c := faces[f + 2]
		tri(points[a], points[b], points[c], normals[a], normals[b], normals[c],
			_shade(top, bottom, normals[a]), _shade(top, bottom, normals[b]), _shade(top, bottom, normals[c]))


## A tube through `points`, with a radius and a color at each point and a
## rounded cap at both ends. Used for legs, necks, tails, muzzles and antlers.
func tube(points: PackedVector3Array, radii: PackedFloat32Array, colors: Array[Color],
		sides: int = 7, flatten: float = 1.0) -> void:
	var count := points.size()
	if count < 2:
		return
	var rings: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	var reference := Vector3.UP
	for i in count:
		var axis: Vector3
		if i == 0:
			axis = points[1] - points[0]
		elif i == count - 1:
			axis = points[i] - points[i - 1]
		else:
			axis = points[i + 1] - points[i - 1]
		axis = axis.normalized()
		if absf(axis.dot(reference)) > 0.95:
			reference = Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
		var side := axis.cross(reference).normalized()
		var up := side.cross(axis).normalized()
		var ring := PackedVector3Array()
		var normal_ring := PackedVector3Array()
		for s in sides:
			var angle := TAU * s / sides
			var dir := side * cos(angle) + up * sin(angle) * flatten
			ring.append(points[i] + dir * radii[i])
			normal_ring.append((side * cos(angle) + up * sin(angle) / maxf(flatten, 0.05)).normalized())
		rings.append(ring)
		ring_normals.append(normal_ring)
	for i in count - 1:
		var ca: Color = colors[mini(i, colors.size() - 1)]
		var cb: Color = colors[mini(i + 1, colors.size() - 1)]
		for s in sides:
			var s1 := (s + 1) % sides
			var a0 := rings[i][s]
			var a1 := rings[i][s1]
			var b0 := rings[i + 1][s]
			var b1 := rings[i + 1][s1]
			var na0 := ring_normals[i][s]
			var na1 := ring_normals[i][s1]
			var nb0 := ring_normals[i + 1][s]
			var nb1 := ring_normals[i + 1][s1]
			tri(a0, b0, b1, na0, nb0, nb1, _under(ca, na0), _under(cb, nb0), _under(cb, nb1))
			tri(a0, b1, a1, na0, nb1, na1, _under(ca, na0), _under(cb, nb1), _under(ca, na1))
	_cap(rings[0], ring_normals[0], points[0], (points[0] - points[1]).normalized(), radii[0], colors[0])
	var last: Color = colors[colors.size() - 1]
	_cap(rings[count - 1], ring_normals[count - 1], points[count - 1],
		(points[count - 1] - points[count - 2]).normalized(), radii[count - 1], last)


## A straight tapered tube from `a` to `b`.
func limb(a: Vector3, b: Vector3, ra: float, rb: float, ca: Color, cb: Color, sides: int = 7) -> void:
	tube(PackedVector3Array([a, b]), PackedFloat32Array([ra, rb]), [ca, cb], sides)


## A cone from a round base to a point (ears, horn tips, tines).
func cone(base: Vector3, tip: Vector3, radius: float, base_color: Color, tip_color: Color,
		sides: int = 6, flatten: float = 1.0) -> void:
	tube(PackedVector3Array([base, base.lerp(tip, 0.55), tip]),
		PackedFloat32Array([radius, radius * 0.55, radius * 0.06]),
		[base_color, base_color.lerp(tip_color, 0.5), tip_color], sides, flatten)


## One triangle; the winding is fixed so it faces along its normals.
func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ca: Color, cb: Color, cc: Color) -> void:
	# Godot's front faces are clockwise seen from outside: the cross product
	# then points against the outward normal.
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		_vertex(a, na, ca)
		_vertex(c, nc, cc)
		_vertex(b, nb, cb)
	else:
		_vertex(a, na, ca)
		_vertex(b, nb, cb)
		_vertex(c, nc, cc)
	_triangles += 1


func _vertex(p: Vector3, n: Vector3, c: Color) -> void:
	_st.set_color(c)
	_st.set_normal(n)
	_st.add_vertex(p - origin)


func _cap(ring: PackedVector3Array, normals: PackedVector3Array, center: Vector3, out: Vector3,
		radius: float, color: Color) -> void:
	var tip := center + out * radius * 0.6
	for s in ring.size():
		var s1 := (s + 1) % ring.size()
		var n0 := (normals[s] + out).normalized()
		var n1 := (normals[s1] + out).normalized()
		tri(ring[s], ring[s1], tip, n0, n1, out, _under(color, n0), _under(color, n1), color)


static func _shade(top: Color, bottom: Color, n: Vector3) -> Color:
	return bottom.lerp(top, clampf(0.5 + n.y * 0.75, 0.0, 1.0))


## Undersides a little darker, so limbs and tails keep their form in flat light.
static func _under(c: Color, n: Vector3) -> Color:
	return c.darkened(clampf(-n.y, 0.0, 1.0) * 0.18)


static func _icosphere(subdivisions: int) -> Array:
	if _ico_cache.has(subdivisions):
		return _ico_cache[subdivisions]
	var t := (1.0 + sqrt(5.0)) / 2.0
	_build_verts = PackedVector3Array([
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	])
	for i in _build_verts.size():
		_build_verts[i] = _build_verts[i].normalized()
	var faces := PackedInt32Array([
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
	])
	for sub in subdivisions:
		var mids: Dictionary = {}
		var next := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var a := faces[f]
			var b := faces[f + 1]
			var c := faces[f + 2]
			var ab := _mid(mids, a, b)
			var bc := _mid(mids, b, c)
			var ca := _mid(mids, c, a)
			next.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
		faces = next
	_ico_cache[subdivisions] = [_build_verts.duplicate(), faces]
	return _ico_cache[subdivisions]


static func _mid(mids: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if mids.has(key):
		return mids[key]
	_build_verts.append(((_build_verts[a] + _build_verts[b]) * 0.5).normalized())
	mids[key] = _build_verts.size() - 1
	return _build_verts.size() - 1
