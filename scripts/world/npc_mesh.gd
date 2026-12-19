class_name NpcMesh
extends RefCounted
## Builds the smooth, sculpted meshes of the basin's people (see NpcFigure):
## lofted grids of rings, ellipsoids and swept tubes, colored per vertex (soft
## skin tones) or per quad (crisp plaid, seams and bands). Colors are authored
## as sRGB like every painterly model, and the surfaces use MeshKit's painterly
## materials (SOLID for closed shapes, CLOTH for open, two-sided cloth).
##
## Parts are modeled in the figure's bind pose (standing straight, arms down,
## facing -Z, feet on y = 0) and stored relative to their joint: set `origin`
## to the joint's bind position and every point is moved by -origin.
##
## Ring convention: a ring's points run counter-clockwise seen from above,
## starting on the figure's right (+X) and passing the front (-Z) at a quarter
## turn. `angle_of(v)` turns a column fraction back into that angle.

## Subtracted from every point: the bind position of the part's joint.
var origin := Vector3.ZERO
## Every point is scaled by this about `origin` (head parts use the look's
## head size).
var scale_by := 1.0
## Random source for lumps and color jitter; seeded so a part always comes out
## the same.
var rng := RandomNumberGenerator.new()
## Optional (p: Vector3) -> Vector3: where a bind-space point goes in the
## mesh's single blend shape. Points added while it is unset do not move.
var blend_fn := Callable()
## Optional (p: Vector3, n: Vector3) -> Vector3: bends the normals of points
## added while set (to shade a part like the smoother form it sits on).
var normal_bend := Callable()
var _has_blend := false
var _surfaces: Dictionary = {}
var _surface: StringName = MeshKit.SOLID


## One material's worth of geometry.
class Surf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	var bv := PackedVector3Array()


func _init(seed_value: int = 1, joint: Vector3 = Vector3.ZERO) -> void:
	rng.seed = seed_value
	origin = joint


## Draws the following shapes with `surface`'s material.
func use(surface: StringName) -> NpcMesh:
	_surface = surface
	return self


## Gives the mesh a blend shape: `fn(p) -> Vector3` says where each bind-space
## point moves to. Pass an invalid Callable to stop moving new points.
func set_blend(fn: Callable) -> void:
	blend_fn = fn
	if fn.is_valid():
		_has_blend = true


## The number of triangles drawn so far.
func tri_count() -> int:
	var total := 0
	for key: StringName in _surfaces:
		var s: Surf = _surfaces[key]
		total += s.i.size() / 3
	return total


## The column angle (radians, 0 = right side, PI/2 = front) for a column
## fraction `v` of a closed ring.
static func angle_of(v: float) -> float:
	return v * TAU


## How much a ring angle faces the front: 1 at the front, 0 at the sides, -1
## at the back.
static func frontness(angle: float) -> float:
	return sin(angle)


## The finished mesh: one surface per material, plus the blend shape if one
## was set.
func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _has_blend:
		mesh.add_blend_shape(&"open")
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for key: StringName in _surfaces:
		var s: Surf = _surfaces[key]
		if s.i.is_empty():
			continue
		var tangents := _tangents(s.n)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.v
		arrays[Mesh.ARRAY_NORMAL] = s.n
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_COLOR] = s.c
		arrays[Mesh.ARRAY_INDEX] = s.i
		var blends: Array[Array] = []
		if _has_blend:
			var b := []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = s.bv
			b[Mesh.ARRAY_NORMAL] = s.n
			b[Mesh.ARRAY_TANGENT] = tangents
			blends.append(b)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blends)
		mesh.surface_set_material(mesh.get_surface_count() - 1, MeshKit.material(key))
	return mesh


static func _tangents(normals: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(normals.size() * 4)
	for k in normals.size():
		var n := normals[k]
		var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		out[k * 4] = t.x
		out[k * 4 + 1] = t.y
		out[k * 4 + 2] = t.z
		out[k * 4 + 3] = 1.0
	return out


func _s() -> Surf:
	if not _surfaces.has(_surface):
		_surfaces[_surface] = Surf.new()
	return _surfaces[_surface]


## Adds one vertex (bind-space point, normal, sRGB color); returns its index.
func vert(p: Vector3, n: Vector3, c: Color) -> int:
	var s := _s()
	s.v.append((p - origin) * scale_by)
	s.n.append(n if not normal_bend.is_valid() else normal_bend.call(p, n))
	s.c.append(c)
	var moved := p
	if blend_fn.is_valid():
		moved = blend_fn.call(p)
	s.bv.append((moved - origin) * scale_by)
	return s.v.size() - 1


## A triangle of existing vertices, wound to face the side `facing` points to.
func tri_idx(a: int, b: int, c: int, facing: Vector3) -> void:
	var s := _s()
	var g := (s.v[b] - s.v[a]).cross(s.v[c] - s.v[a])
	if g.length_squared() < 1e-16:
		return
	# Godot's front faces are clockwise.
	if g.dot(facing) >= 0.0:
		s.i.append_array([a, c, b])
	else:
		s.i.append_array([a, b, c])


## A flat triangle facing `facing`.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-16:
		return
	n = n.normalized()
	if n.dot(facing) < 0.0:
		n = -n
	tri_idx(vert(a, n, color), vert(b, n, color), vert(c, n, color), n)


## A flat quad facing `facing`.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, facing: Vector3) -> void:
	tri(a, b, c, color, facing)
	tri(a, c, d, color, facing)


# --- Grids -------------------------------------------------------------------

## A smooth surface through `rows` of points (each row the same length).
## `color` is a Color or a Callable (p: Vector3, u: float, v: float) -> Color,
## where u runs 0..1 along the rows and v 0..1 around them. With `flat`, each
## quad takes one color (crisp patterns); otherwise colors blend between
## vertices. `closed` wraps each row into a ring; `cap_start`/`cap_end` close
## the ends with a fan. `mask` (p, u, v) -> bool, if valid, leaves out quads
## it returns true for (open fronts, torn holes; p is the quad's center). Normals point away from the
## ring centers unless `inward`.
func grid(rows: Array[PackedVector3Array], color: Variant, closed: bool = true, flat: bool = false,
		cap_start: bool = false, cap_end: bool = false, mask: Callable = Callable(), inward: bool = false) -> void:
	var nr := rows.size()
	if nr < 2:
		return
	var m := rows[0].size()
	var cols := m if closed else m - 1
	var centers: Array[Vector3] = []
	for r in nr:
		centers.append(_centroid(rows[r]))
	var normals: Array[PackedVector3Array] = []
	var vote := 0.0
	for r in nr:
		var row_n := PackedVector3Array()
		row_n.resize(m)
		var rp := mini(r + 1, nr - 1)
		var rm := maxi(r - 1, 0)
		for i in m:
			var ip := (i + 1) % m if closed else mini(i + 1, m - 1)
			var im := (i - 1 + m) % m if closed else maxi(i - 1, 0)
			var du := rows[r][ip] - rows[r][im]
			var dv := rows[rp][i] - rows[rm][i]
			var n := du.cross(dv)
			if n.length_squared() < 1e-14:
				var other := centers[1] if r == 0 else centers[r - 1]
				n = rows[r][i] - other
			else:
				vote += signf(n.dot(rows[r][i] - centers[r]))
			row_n[i] = n.normalized()
		normals.append(row_n)
	# Pole rows were set facing away from their neighbors already; flip the rest
	# if the parameterization winds inward.
	var flip := (vote < 0.0) != inward
	if flip:
		for r in nr:
			var du0 := rows[r][1 % m] - rows[r][0]
			if du0.length_squared() < 1e-14:
				continue
			var row_n := normals[r]
			for i in m:
				row_n[i] = -row_n[i]
	var has_fn := color is Callable
	var fixed: Color = color if not has_fn else Color.WHITE
	var fn: Callable = color if has_fn else Callable()
	var ids: Array[PackedInt32Array] = []
	if not flat:
		for r in nr:
			var row_i := PackedInt32Array()
			row_i.resize(m)
			var u := float(r) / float(nr - 1)
			for i in m:
				var c: Color = fixed if not has_fn else fn.call(rows[r][i], u, float(i) / float(m if closed else m - 1))
				row_i[i] = vert(rows[r][i], normals[r][i], c)
			ids.append(row_i)
	for r in nr - 1:
		for i in cols:
			var j := (i + 1) % m
			var u := (float(r) + 0.5) / float(nr - 1)
			var v := (float(i) + 0.5) / float(cols)
			if mask.is_valid() and mask.call((rows[r][i] + rows[r][j] + rows[r + 1][j] + rows[r + 1][i]) * 0.25, u, v):
				continue
			var a: int
			var b: int
			var c2: int
			var d: int
			if flat:
				var center := (rows[r][i] + rows[r][j] + rows[r + 1][j] + rows[r + 1][i]) * 0.25
				var qc: Color = fixed if not has_fn else fn.call(center, u, v)
				a = vert(rows[r][i], normals[r][i], qc)
				b = vert(rows[r][j], normals[r][j], qc)
				c2 = vert(rows[r + 1][j], normals[r + 1][j], qc)
				d = vert(rows[r + 1][i], normals[r + 1][i], qc)
			else:
				a = ids[r][i]
				b = ids[r][j]
				c2 = ids[r + 1][j]
				d = ids[r + 1][i]
			var facing := normals[r][i] + normals[r][j] + normals[r + 1][j] + normals[r + 1][i]
			tri_idx(a, b, c2, facing)
			tri_idx(a, c2, d, facing)
	if cap_start:
		_cap(rows[0], centers[0], (centers[0] - centers[1]).normalized() * (-1.0 if inward else 1.0), fixed if not has_fn else fn.call(centers[0], 0.0, 0.0))
	if cap_end:
		_cap(rows[nr - 1], centers[nr - 1], (centers[nr - 1] - centers[nr - 2]).normalized() * (-1.0 if inward else 1.0),
			fixed if not has_fn else fn.call(centers[nr - 1], 1.0, 0.0))


func _cap(ring: PackedVector3Array, center: Vector3, n: Vector3, c: Color) -> void:
	var ci := vert(center, n, c)
	var m := ring.size()
	var first := vert(ring[0], n, c)
	var prev := first
	for i in range(1, m + 1):
		var cur := first if i == m else vert(ring[i], n, c)
		tri_idx(ci, prev, cur, n)
		prev = cur


static func _centroid(ring: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in ring:
		c += p
	return c / float(maxi(ring.size(), 1))


# --- Rings and lofts -----------------------------------------------------------

## A ring of `n` points around `center` in the plane of `side` (unit, the
## figure's right) and `fwd` (unit, the front): half width `w`, depth `f` to
## the front and `b` to the back. `sq` above 2 squares it off (2 is an
## ellipse).
static func ring(center: Vector3, side: Vector3, fwd: Vector3, w: float, f: float, b: float, n: int,
		sq: float = 2.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(n)
	var e := 2.0 / sq
	for i in n:
		var a := TAU * float(i) / float(n)
		var c := cos(a)
		var s := sin(a)
		var x := w * signf(c) * pow(absf(c), e)
		var y := (f if s > 0.0 else b) * signf(s) * pow(absf(s), e)
		out[i] = center + side * x + fwd * y
	return out


## Keys interpolated smoothly through `keys` (each a Dictionary {p: Vector3
## center, w, f, b: half width and front/back depth, sq: squareness, default
## 2}), `steps` per gap; each result also carries "u", 0..1 along the run.
static func interp_keys(keys: Array[Dictionary], steps: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count := keys.size()
	var total := (count - 1) * steps
	for k in count - 1:
		var last := k == count - 2
		for s in (steps + 1 if last else steps):
			var t := float(s) / float(steps)
			var k0 := keys[maxi(k - 1, 0)]
			var k1 := keys[k]
			var k2 := keys[k + 1]
			var k3 := keys[mini(k + 2, count - 1)]
			out.append({
				"p": _cr3(k0["p"], k1["p"], k2["p"], k3["p"], t),
				"w": maxf(_cr(k0["w"], k1["w"], k2["w"], k3["w"], t), 0.0),
				"f": maxf(_cr(k0["f"], k1["f"], k2["f"], k3["f"], t), 0.0),
				"b": maxf(_cr(k0["b"], k1["b"], k2["b"], k3["b"], t), 0.0),
				"sq": lerpf(float(k1.get("sq", 2.0)), float(k2.get("sq", 2.0)), t),
				"u": float(k * steps + s) / float(total),
			})
	return out


## Horizontal cross-sections through `keys` (see interp_keys), `steps` rings
## between keys and `n` points per ring. `shape` (p, angle, u) -> Vector3, if
## valid, moves each point (u runs 0..1 along the loft).
static func loft_keys(keys: Array[Dictionary], steps: int, n: int, shape: Callable = Callable(),
		side: Vector3 = Vector3.RIGHT, fwd: Vector3 = Vector3.FORWARD) -> Array[PackedVector3Array]:
	var rows: Array[PackedVector3Array] = []
	for k: Dictionary in interp_keys(keys, steps):
		var r := ring(k["p"], side, fwd, k["w"], k["f"], k["b"], n, k["sq"])
		if shape.is_valid():
			for i in n:
				r[i] = shape.call(r[i], TAU * float(i) / float(n), k["u"])
		rows.append(r)
	return rows


## One point of a key's ring at angle `a` (0 right, PI/2 front), pushed
## `out` along the outward normal.
static func key_point(k: Dictionary, a: float, out: float = 0.0) -> Vector3:
	var sq := float(k.get("sq", 2.0))
	var e := 2.0 / sq
	var c := cos(a)
	var s := sin(a)
	var w: float = k["w"]
	var d: float = k["f"] if s > 0.0 else k["b"]
	var x := w * signf(c) * pow(absf(c), e)
	var y := d * signf(s) * pow(absf(s), e)
	var p: Vector3 = k["p"] + Vector3(x, 0, -y)
	if out != 0.0:
		var nx := signf(x) * pow(absf(x) / maxf(w, 1e-4), sq - 1.0) / maxf(w, 1e-4)
		var ny := signf(y) * pow(absf(y) / maxf(d, 1e-4), sq - 1.0) / maxf(d, 1e-4)
		var n := Vector3(nx, 0, -ny)
		if n.length_squared() > 1e-10:
			p += n.normalized() * out
	return p


## An open ring of `n` points from angle `a0` to `a1` (see ring()).
static func ring_arc(k: Dictionary, n: int, a0: float, a1: float, out: float = 0.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	pts.resize(n)
	for i in n:
		pts[i] = key_point(k, lerpf(a0, a1, float(i) / float(n - 1)), out)
	return pts


## The key at height `y` on a run of keys sorted bottom to top (linear).
static func key_at(keys: Array[Dictionary], y: float) -> Dictionary:
	if y <= float(keys[0]["p"].y):
		return keys[0]
	for i in keys.size() - 1:
		var a := keys[i]
		var b := keys[i + 1]
		var ya: float = a["p"].y
		var yb: float = b["p"].y
		if y <= yb:
			var t := (y - ya) / maxf(yb - ya, 1e-5)
			return {"p": (a["p"] as Vector3).lerp(b["p"], t), "w": lerpf(a["w"], b["w"], t), "f": lerpf(a["f"], b["f"], t),
				"b": lerpf(a["b"], b["b"], t), "sq": lerpf(float(a.get("sq", 2.0)), float(b.get("sq", 2.0)), t)}
	return keys[keys.size() - 1]


## A loft key: center, half width, front and back depth, squareness.
static func key(p: Vector3, w: float, f: float, b: float, sq: float = 2.0) -> Dictionary:
	return {"p": p, "w": w, "f": f, "b": b, "sq": sq}


## The same keys made bigger by `by` all round (clothing over a body).
static func inflate(keys: Array[Dictionary], by: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in keys:
		var c := k.duplicate()
		c["w"] = float(k["w"]) + by
		c["f"] = float(k["f"]) + by
		c["b"] = float(k["b"]) + by
		out.append(c)
	return out


static func _cr(a: float, b: float, c: float, d: float, t: float) -> float:
	# Centripetal-ish Catmull-Rom without overshoot past the neighbors.
	var v := 0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t
		+ (-a + 3.0 * b - 3.0 * c + d) * t * t * t)
	return clampf(v, minf(b, c) - absf(c - b) * 0.25, maxf(b, c) + absf(c - b) * 0.25) if absf(c - b) > 1e-5 else lerpf(b, c, t)


static func _cr3(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	return Vector3(_cr_free(a.x, b.x, c.x, d.x, t), _cr_free(a.y, b.y, c.y, d.y, t), _cr_free(a.z, b.z, c.z, d.z, t))


static func _cr_free(a: float, b: float, c: float, d: float, t: float) -> float:
	return 0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t
		+ (-a + 3.0 * b - 3.0 * c + d) * t * t * t)


# --- Shapes ------------------------------------------------------------------

## An ellipsoid of `radii` placed by `t`, `rows` x `cols`. `shape` (p: unit
## sphere point) -> Vector3, if valid, sculpts each unit point before it is
## scaled and placed.
func ellipsoid(t: Transform3D, radii: Vector3, color: Variant, rows: int = 8, cols: int = 12,
		flat: bool = false, shape: Callable = Callable()) -> void:
	var grid_rows: Array[PackedVector3Array] = []
	for r in rows + 1:
		var phi := PI * float(r) / float(rows) - PI * 0.5
		var ring_pts := PackedVector3Array()
		ring_pts.resize(cols)
		for i in cols:
			var a := TAU * float(i) / float(cols)
			var d := Vector3(cos(phi) * cos(a), sin(phi), -cos(phi) * sin(a))
			if shape.is_valid():
				d = shape.call(d)
			ring_pts[i] = t * (d * radii)
		grid_rows.append(ring_pts)
	grid(grid_rows, color, true, flat)


## A tube along `path` with a radius per point (`radii`, or one radius
## repeated), `sides` around. Ends taper shut where the radius is 0; `caps`
## closes open ends. `flatten` squashes the tube across (0 round, 0.6 a strap).
func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides: int, color: Variant,
		caps: bool = true, flat: bool = false, flatten: float = 0.0, up_hint: Vector3 = Vector3.UP) -> void:
	if path.size() < 2:
		return
	var rows: Array[PackedVector3Array] = []
	var ref := up_hint
	for k in path.size():
		var tangent: Vector3
		if k == 0:
			tangent = path[1] - path[0]
		elif k == path.size() - 1:
			tangent = path[k] - path[k - 1]
		else:
			tangent = path[k + 1] - path[k - 1]
		tangent = tangent.normalized()
		var side := tangent.cross(ref)
		if side.length_squared() < 1e-6:
			side = tangent.cross(Vector3.RIGHT if absf(tangent.x) < 0.9 else Vector3.FORWARD)
		side = side.normalized()
		var other := side.cross(tangent).normalized()
		ref = other
		var r := radii[mini(k, radii.size() - 1)]
		var ring_pts := PackedVector3Array()
		ring_pts.resize(sides)
		for i in sides:
			var a := TAU * float(i) / float(sides)
			ring_pts[i] = path[k] + side * cos(a) * r + other * sin(a) * r * (1.0 - flatten)
		rows.append(ring_pts)
	var r0 := radii[0]
	var r1 := radii[mini(path.size() - 1, radii.size() - 1)]
	grid(rows, color, true, flat, caps and r0 > 0.0005, caps and r1 > 0.0005)


## A smooth path through `points` with `per` samples between each pair.
static func spline(points: PackedVector3Array, per: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := points.size()
	for k in n - 1:
		var p0 := points[maxi(k - 1, 0)]
		var p1 := points[k]
		var p2 := points[k + 1]
		var p3 := points[mini(k + 2, n - 1)]
		for s in per:
			out.append(_cr3(p0, p1, p2, p3, float(s) / float(per)))
	out.append(points[n - 1])
	return out


## Radii for a spline from `spline(points, per)`, interpolating one radius per
## control point.
static func spline_radii(radii: PackedFloat32Array, per: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := radii.size()
	for k in n - 1:
		for s in per:
			out.append(lerpf(radii[k], radii[k + 1], smoothstep(0.0, 1.0, float(s) / float(per))))
	out.append(radii[n - 1])
	return out


## A small rounded box (pockets, buckles, radios): an ellipsoid squared off.
func rbox(t: Transform3D, size: Vector3, color: Variant, round: float = 0.35, rows: int = 6, cols: int = 12,
		flat: bool = false) -> void:
	var e := clampf(round, 0.05, 1.0)
	ellipsoid(t, size * 0.5, color, rows, cols, flat, func(d: Vector3) -> Vector3:
		return Vector3(signf(d.x) * pow(absf(d.x), e), signf(d.y) * pow(absf(d.y), e), signf(d.z) * pow(absf(d.z), e)))


# --- Color helpers -----------------------------------------------------------

## `c` lightened or darkened a little at random (hand-painted variation).
func vary(c: Color, amount: float = 0.04) -> Color:
	var f := 1.0 + rng.randf_range(-amount, amount)
	return Color(clampf(c.r * f, 0.0, 1.0), clampf(c.g * f, 0.0, 1.0), clampf(c.b * f, 0.0, 1.0), c.a)


## Smooth value noise in 3D (0..1), for mottled skin, stains and fur.
static func noise3(p: Vector3) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector3.ONE * 3.0 - f * 2.0)
	var n000 := _hash(i)
	var n100 := _hash(i + Vector3(1, 0, 0))
	var n010 := _hash(i + Vector3(0, 1, 0))
	var n110 := _hash(i + Vector3(1, 1, 0))
	var n001 := _hash(i + Vector3(0, 0, 1))
	var n101 := _hash(i + Vector3(1, 0, 1))
	var n011 := _hash(i + Vector3(0, 1, 1))
	var n111 := _hash(i + Vector3(1, 1, 1))
	var x00 := lerpf(n000, n100, u.x)
	var x10 := lerpf(n010, n110, u.x)
	var x01 := lerpf(n001, n101, u.x)
	var x11 := lerpf(n011, n111, u.x)
	return lerpf(lerpf(x00, x10, u.y), lerpf(x01, x11, u.y), u.z)


static func _hash(p: Vector3) -> float:
	var h := sin(p.x * 127.1 + p.y * 311.7 + p.z * 74.7) * 43758.5453
	return h - floorf(h)
