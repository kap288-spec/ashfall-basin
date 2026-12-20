extends RefCounted
## Shared building blocks for the painterly model generators
## (generate_wild_trees.gd, generate_wild_ground.gd): flat-colored triangles,
## tubes, cones, lumpy blobs, faceted stones, the shared materials, and saving
## a model as a scene of detail levels for Terrain3D.
##
## Colors are written as sRGB vertex colors; the painterly shaders multiply
## them by the instance color and light them in soft bands. Most models use
## the two-sided material, so winding only matters for the rock material.

const OBJECT_SHADER := "res://art/shaders/painterly/painterly_object.gdshader"
const TWO_SIDED_SHADER := "res://art/shaders/painterly/painterly_object_two_sided.gdshader"
const MATERIAL_DIR := "res://art/models/materials/"
const OUT_DIR := "res://art/models/painterly/"

var rng := RandomNumberGenerator.new()
## Unit icospheres by subdivision: [vertices, clockwise triangle indices].
var _ico_cache: Dictionary[int, Array] = {}
var _ico_verts := PackedVector3Array()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MATERIAL_DIR))


# --- Materials and saving -----------------------------------------------------------

## A painterly material saved as MATERIAL_DIR/<name>.tres, with shader params.
func material(material_name: String, two_sided: bool, params: Dictionary = {}) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = material_name
	mat.shader = load(TWO_SIDED_SHADER if two_sided else OBJECT_SHADER)
	for key: String in params:
		mat.set_shader_parameter(key, params[key])
	var path := MATERIAL_DIR + material_name + ".tres"
	ResourceSaver.save(mat, path)
	mat.take_over_path(path)
	return mat


## Saves meshes as OUT_DIR/<name>.tscn with children <prefix>0, <prefix>1, ...
## (the detail levels Terrain3D reads, nearest first). `meta` is stored on
## the scene's root: the wild generators put their collider shapes there
## ("boxes": [[center, size, yaw], ...], "cylinders": [[center, radius,
## height], ...], in model space) for generate_basin.gd to place.
func save_lods(model_name: String, prefix: String, meshes: Array, meta: Dictionary = {}) -> void:
	var root := Node3D.new()
	root.name = model_name
	for key: String in meta:
		root.set_meta(key, meta[key])
	for i in meshes.size():
		var mi := MeshInstance3D.new()
		mi.name = "%s%d" % [prefix, i]
		mi.mesh = meshes[i]
		root.add_child(mi)
		mi.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	var err := ResourceSaver.save(packed, OUT_DIR + model_name + ".tscn")
	var tris := 0
	for m: ArrayMesh in meshes:
		for s in m.get_surface_count():
			tris += m.surface_get_array_len(s) / 3
	print("%-24s %s  %d lods, %d triangles in all" % [model_name, error_string(err), meshes.size(), tris])


## A new SurfaceTool for triangles.
static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool, mat: Material) -> ArrayMesh:
	st.set_material(mat)
	return st.commit()


# --- Primitives ---------------------------------------------------------------------

static func vtx(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.add_vertex(p)


## A flat triangle turned so its front looks toward `outward`.
static func face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3) -> void:
	if (c - a).cross(b - a).dot(outward) < 0.0:
		flat_tri(st, a, c, b, color)
	else:
		flat_tri(st, a, b, c, color)


## One triangle in one flat color with one normal.
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, color: Color) -> void:
	vtx(st, a, n, color)
	vtx(st, b, n, color)
	vtx(st, c, n, color)


## A triangle with its own face normal (clockwise seen from the side it faces).
static func flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a)
	tri(st, a, b, c, n.normalized() if n.length_squared() > 1e-12 else Vector3.UP, color)


static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color) -> void:
	tri(st, a, b, c, n, color)
	tri(st, a, c, d, n, color)


## Two vectors across `axis`, perpendicular to it and to each other.
static func basis_across(axis: Vector3) -> Array[Vector3]:
	var helper := Vector3.UP if absf(axis.normalized().dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var side := axis.cross(helper).normalized()
	var other := side.cross(axis).normalized()
	return [side, other]


## Ring of `sides` points around `center` across `axis`.
static func ring(center: Vector3, axis: Vector3, radius: float, sides: int, turn: float = 0.0) -> Array[Vector3]:
	var b := basis_across(axis)
	var pts: Array[Vector3] = []
	for i in sides:
		var a := turn + TAU * i / sides
		pts.append(center + (b[0] * cos(a) + b[1] * sin(a)) * radius)
	return pts


## Wall between two rings of the same size. `color_at` is called with the
## quad's side index, ring index and outward normal and returns its flat color.
static func tube_wall(st: SurfaceTool, a: Array[Vector3], ca: Vector3, b: Array[Vector3], cb: Vector3,
		ring_index: int, color_at: Callable) -> void:
	var n := a.size()
	for i in n:
		var j := (i + 1) % n
		var na0 := (a[i] - ca).normalized()
		var na1 := (a[j] - ca).normalized()
		var nb0 := (b[i] - cb).normalized()
		var nb1 := (b[j] - cb).normalized()
		var c: Color = color_at.call(i, ring_index, (na0 + na1 + nb0 + nb1).normalized())
		vtx(st, a[i], na0, c)
		vtx(st, b[j], nb1, c)
		vtx(st, b[i], nb0, c)
		vtx(st, a[i], na0, c)
		vtx(st, a[j], na1, c)
		vtx(st, b[j], nb1, c)


## A tube through `centers` with `radii`, `sides` around. Rings are turned
## to follow the line, so bends stay round. Returns the rings.
static func tube(st: SurfaceTool, centers: Array[Vector3], radii: Array[float], sides: int,
		color_at: Callable, turn: float = 0.0) -> Array:
	var rings: Array = []
	for k in centers.size():
		var dir: Vector3
		if k == 0:
			dir = centers[1] - centers[0]
		elif k == centers.size() - 1:
			dir = centers[k] - centers[k - 1]
		else:
			dir = centers[k + 1] - centers[k - 1]
		rings.append(ring(centers[k], dir.normalized(), radii[k], sides, turn))
	for k in range(1, centers.size()):
		tube_wall(st, rings[k - 1], centers[k - 1], rings[k], centers[k], k - 1, color_at)
	return rings


## Flat cap over a ring, facing `normal`.
static func cap(st: SurfaceTool, pts: Array[Vector3], center: Vector3, normal: Vector3, color: Color) -> void:
	for i in pts.size():
		tri(st, center, pts[i], pts[(i + 1) % pts.size()], normal, color)


## A thin pointed cone (branch, stub, root, spine) from `base` along `dir`.
static func spike(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, radius: float, color: Color,
		sides: int = 4, tip_color: Color = Color(-1, 0, 0), lift: float = 0.0) -> void:
	var b := basis_across(dir)
	var tip := base + dir.normalized() * length
	var tc := color if tip_color.r < 0.0 else tip_color
	# `lift` tips the normals up, so thin stems take the light like the grass.
	var up := Vector3.UP * lift
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var o0 := b[0] * cos(a0) + b[1] * sin(a0)
		var o1 := b[0] * cos(a1) + b[1] * sin(a1)
		vtx(st, base + o0 * radius, (o0 + up).normalized(), color)
		vtx(st, base + o1 * radius, (o1 + up).normalized(), color)
		vtx(st, tip, ((o0 + o1).normalized() + up).normalized(), tc)


## A bent branch: a thin tapering tube through `points`.
static func limb(st: SurfaceTool, points: Array[Vector3], r0: float, r1: float, sides: int, color: Color) -> void:
	var radii: Array[float] = []
	for k in points.size():
		radii.append(lerpf(r0, r1, float(k) / maxf(points.size() - 1, 1)))
	tube(st, points, radii, sides, func(_i: int, _r: int, _n: Vector3) -> Color: return color)


# --- Blobs and stones -----------------------------------------------------------------

## Unit icosphere, cached: [vertices, triangle indices], clockwise from outside.
func icosphere(subdivisions: int) -> Array:
	if _ico_cache.has(subdivisions):
		return _ico_cache[subdivisions]
	var t := (1.0 + sqrt(5.0)) / 2.0
	_ico_verts = PackedVector3Array([
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	])
	for i in _ico_verts.size():
		_ico_verts[i] = _ico_verts[i].normalized()
	var faces := PackedInt32Array([
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
	])
	for sub in subdivisions:
		var mids := {}
		var next := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var a := faces[f]
			var b := faces[f + 1]
			var c := faces[f + 2]
			var ab := _ico_mid(mids, a, b)
			var bc := _ico_mid(mids, b, c)
			var ca := _ico_mid(mids, c, a)
			next.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
		faces = next
	for f in range(0, faces.size(), 3):
		var tmp := faces[f + 1]
		faces[f + 1] = faces[f + 2]
		faces[f + 2] = tmp
	_ico_cache[subdivisions] = [_ico_verts.duplicate(), faces]
	return _ico_cache[subdivisions]


func _ico_mid(cache: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if cache.has(key):
		return cache[key]
	_ico_verts.append(((_ico_verts[a] + _ico_verts[b]) * 0.5).normalized())
	cache[key] = _ico_verts.size() - 1
	return _ico_verts.size() - 1


## A lumpy blob (leaves, moss). Normals lean out from `light_center` so a
## cluster shades as one mass, and up by `lift`; color runs from `low` to
## `high` with height, the underside darkened by `under_dark`. Faces below
## `floor_y` are flattened onto it.
func blob(st: SurfaceTool, center: Vector3, radii: Vector3, subdivisions: int, low: Color, high: Color,
		light_center: Vector3, y_low: float, y_high: float, floor_y: float = -INF, bumpiness: float = 0.13,
		lift: float = 0.0, under_dark: float = 0.22) -> void:
	var ico: Array = icosphere(subdivisions)
	var verts: PackedVector3Array = ico[0]
	var faces: PackedInt32Array = ico[1]
	var phase := rng.randf() * 100.0
	for idx in faces:
		var v := verts[idx]
		var bump := 1.0 + bumpiness * sin(v.x * 5.1 + phase) * cos(v.z * 4.3 + phase * 0.7)
		var p := center + v * radii * bump
		p.y = maxf(p.y, floor_y)
		var n := (v * 0.45 + (p - light_center).normalized() * 0.55 + Vector3.UP * lift).normalized()
		var c := low.lerp(high, clampf((p.y - y_low) / maxf(y_high - y_low, 0.01), 0.0, 1.0))
		if v.y < -0.35:
			c = c.darkened(under_dark)
		vtx(st, p, n, c)


## A faceted stone: a sphere cut by `cuts` random planes, roughened, squashed
## by `scale`, flat-shaded. `face_color` is called with each face's normal and
## center (in the stone's frame) and returns its color. The base is flattened
## at -0.35 * scale.y so it sits in the ground.
func stone(st: SurfaceTool, center: Vector3, scale: Vector3, yaw: float, subdivisions: int, cuts: int,
		face_color: Callable, roughness: float = 0.12) -> void:
	var planes: Array[Plane] = []
	for i in cuts:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		planes.append(Plane(n, rng.randf_range(0.7, 0.92)))
	var phase := Vector3(rng.randf() * 10.0, rng.randf() * 10.0, rng.randf() * 10.0)
	var ico: Array = icosphere(subdivisions)
	var verts: PackedVector3Array = ico[0]
	var faces: PackedInt32Array = ico[1]
	var shaped := PackedVector3Array()
	for v in verts:
		var r := 1.0
		for p in planes:
			var facing := v.dot(p.normal)
			if facing > 0.05:
				r = minf(r, p.d / facing)
		var w := v * 2.1 + phase
		r *= 1.0 + roughness * sin(w.x) * cos(w.y * 1.3) * sin(w.z * 0.9 + 1.0)
		var q := v * r * scale
		q.y = maxf(q.y, -0.35 * scale.y)
		shaped.append(q)
	var turn := Basis(Vector3.UP, yaw)
	for f in range(0, faces.size(), 3):
		var a := shaped[faces[f]]
		var b := shaped[faces[f + 1]]
		var c := shaped[faces[f + 2]]
		var n := (c - a).cross(b - a)
		if n.length_squared() < 1e-12:
			continue
		n = n.normalized()
		var color: Color = face_color.call(n, (a + b + c) / 3.0)
		tri(st, center + turn * a, center + turn * b, center + turn * c, turn * n, color)


# --- Color helpers ---------------------------------------------------------------------

## `c` with its brightness scaled by `v`, keeping alpha.
static func shade(c: Color, v: float) -> Color:
	return Color(c.r * v, c.g * v, c.b * v, c.a)


## A random brightness jitter of `c` by up to `amount`.
func jitter(c: Color, amount: float) -> Color:
	return shade(c, 1.0 + rng.randf_range(-amount, amount))
