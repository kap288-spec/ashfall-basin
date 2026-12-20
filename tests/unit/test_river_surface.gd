extends GutTest
## RiverSurface.densify: splits the generator's river strip into a grid.


## A strip of two quads running +Z, six vertices a quad as the generator
## writes them (UV.x across, UV.y along).
func _strip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in 2:
		var z0 := float(q) * 2.0
		var z1 := z0 + 2.0
		var l0 := Vector3(-4, 1, z0)
		var r0 := Vector3(4, 1, z0)
		var l1 := Vector3(-4, 1, z1)
		var r1 := Vector3(4, 1, z1)
		for pair in [[l0, 0.0, z0], [r1, 1.0, z1], [r0, 1.0, z0], [l0, 0.0, z0], [l1, 0.0, z1], [r1, 1.0, z1]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(pair[1], pair[2] / 8.0))
			st.add_vertex(pair[0])
	return st.commit()


func test_grid_size_and_corners_kept() -> void:
	var mesh := RiverSurface.densify(_strip(), 4, 2)
	var arrays := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert_eq(pos.size(), 2 * 5 * 3, "a 5 x 3 grid of vertices per quad")
	assert_eq(idx.size(), 2 * 4 * 2 * 6, "two triangles per cell")
	assert_true(pos.has(Vector3(-4, 1, 0)) and pos.has(Vector3(4, 1, 4)), "the strip's corners stay put")


func test_faces_up_and_tangent_downstream() -> void:
	var mesh := RiverSurface.densify(_strip(), 4, 2)
	var arrays := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for t in range(0, idx.size(), 3):
		# Godot's front faces wind clockwise, so their right-hand normal points down.
		var n := (pos[idx[t + 1]] - pos[idx[t]]).cross(pos[idx[t + 2]] - pos[idx[t]])
		assert_lt(n.y, 0.0, "triangle %d faces up" % (t / 3))
	assert_almost_eq(Vector3(tangents[0], tangents[1], tangents[2]), Vector3(0, 0, 1), Vector3.ONE * 0.001, "tangent points downstream")
