class_name RiverSurface
extends RefCounted
## The river's water mesh, subdivided so its surface can carry waves.
##
## The basin generator builds the river as one strip of quads, two vertices
## across every 2 m. densify() rebuilds each quad as a grid of `across` by
## `along` cells, keeping the corner positions and UVs (UV.x across the river,
## UV.y downstream), all facing up, with the downstream direction as tangent so
## the water shader can roll waves along the current.


## A copy of `strip` (triangles in groups of six per quad, as the generator
## writes them) with every quad split into across x along cells.
static func densify(strip: Mesh, across: int = 8, along: int = 2) -> ArrayMesh:
	var arrays := strip.surface_get_arrays(0)
	var src_pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	for q in range(0, src_pos.size() - 5, 6):
		var corners := _corners(src_pos, src_uv, q)
		if corners.is_empty():
			continue
		var l0: Vector3 = corners[0]
		var r0: Vector3 = corners[1]
		var l1: Vector3 = corners[2]
		var r1: Vector3 = corners[3]
		var v0: float = corners[4]
		var v1: float = corners[5]
		var down := ((l1 + r1) - (l0 + r0)) * 0.5
		down.y = 0.0
		down = down.normalized() if down.length() > 0.001 else Vector3.FORWARD
		var base := pos.size()
		for j in along + 1:
			var b := float(j) / float(along)
			var left := l0.lerp(l1, b)
			var right := r0.lerp(r1, b)
			for i in across + 1:
				var a := float(i) / float(across)
				pos.append(left.lerp(right, a))
				uv.append(Vector2(a, lerpf(v0, v1, b)))
				normals.append(Vector3.UP)
				tangents.append_array([down.x, down.y, down.z, 1.0])
		for j in along:
			for i in across:
				var k := base + j * (across + 1) + i
				var k_next := k + across + 1
				_quad(indices, k, k + 1, k_next + 1, k_next, pos)
	var out := ArrayMesh.new()
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = pos
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_TANGENT] = tangents
	surface[Mesh.ARRAY_TEX_UV] = uv
	surface[Mesh.ARRAY_INDEX] = indices
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return out


## The quad's corners from its six vertices: [left upstream, right upstream,
## left downstream, right downstream, upstream v, downstream v], or [] if the
## six don't make a quad.
static func _corners(p: PackedVector3Array, uv: PackedVector2Array, q: int) -> Array:
	var v0 := INF
	var v1 := -INF
	for k in 6:
		v0 = minf(v0, uv[q + k].y)
		v1 = maxf(v1, uv[q + k].y)
	if v1 - v0 < 0.0001:
		return []
	var found: Array = [null, null, null, null]
	for k in 6:
		var side := 0 if uv[q + k].x < 0.5 else 1
		var row := 0 if absf(uv[q + k].y - v0) < absf(uv[q + k].y - v1) else 2
		found[row + side] = p[q + k]
	if found.has(null):
		return []
	return found + [v0, v1]


## Two triangles for the quad a-b-c-d, wound to face up.
static func _quad(indices: PackedInt32Array, a: int, b: int, c: int, d: int, pos: PackedVector3Array) -> void:
	var up := (pos[b] - pos[a]).cross(pos[c] - pos[a]).y > 0.0
	if up:
		indices.append_array([a, c, b, a, d, c])
	else:
		indices.append_array([a, b, c, a, c, d])
