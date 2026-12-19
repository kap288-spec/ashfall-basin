class_name MineTunnels
extends RefCounted
## The Silver Hollow Mine's tunnels: a closed network of rock drifts and
## chambers, built from a 2D distance field (drifts are thick polylines, rooms
## are circles) traced with marching squares. The floor is flat at y = 0, the
## walls rise to a ceiling height field, and the shell is one closed trimesh
## collider. Timber sets stand every 3 m along the drifts; rusted rails run
## along the main ones.
##
## Layout (x, z), north is -z:
##   entrance (0, 9) - daylight behind - south to the fork room (0, -40)
##   east: low side drift to the wolverine pocket (25, -55), dead end
##   west: to the tall bat chamber (-30, -60), then south to the collapse
##         junction (-45, -95); CollapseBlocker sits on this stretch
##   from the junction: a half-collapsed side tunnel to the skeleton room
##         (-52, -104), dead end; and the main drift east to Danny's room
##         (10, -120) and on to the air shaft (40, -140), lit from above.

const ROCK := Color("4e4740")
const ROCK_DARK := Color("3b3631")
const ROCK_LIGHT := Color("5e554b")
const FLOOR := Color("433b33")
const TIMBER := Color("5e4832")
const RUST := Color("6e3c22")
const TIE := Color("43362a")
const SKY := Color("dfe7ec")
const DAYLIGHT := Color("f4eedf")

const SHAFT_CENTER := Vector2(40.0, -140.0)
const SHAFT_RADIUS := 2.3
const SHAFT_TOP := 28.0
const SET_SPACING := 3.0
## Wall rows as fractions of the floor-to-ceiling height.
const LEVELS: Array[float] = [0.0, 0.12, 0.3, 0.5, 0.7, 0.88, 1.0]
const WALL_WOBBLE := 0.34
const MARGIN := 4.0

## Drifts: [points (x, z), half width, ceiling height, timbered, railed].
const DRIFTS: Array = [
	[[Vector2(0, 9), Vector2(0, -40)], 1.5, 2.6, true, true],
	[[Vector2(0, -40), Vector2(12, -46), Vector2(23, -54), Vector2(25.5, -55.5)], 1.2, 2.2, true, false],
	[[Vector2(0, -40), Vector2(-14, -50), Vector2(-30, -60)], 1.5, 2.6, true, true],
	[[Vector2(-30, -60), Vector2(-38, -72), Vector2(-43, -86), Vector2(-45, -95)], 1.5, 2.6, true, true],
	[[Vector2(-45, -95), Vector2(-50, -101), Vector2(-53, -105)], 1.2, 2.2, true, false],
	[[Vector2(-45, -95), Vector2(-28, -104), Vector2(-8, -114), Vector2(10, -120)], 1.5, 2.6, true, true],
	[[Vector2(10, -120), Vector2(24, -130), Vector2(40, -140)], 1.4, 2.5, true, false],
]
## Rooms: [center (x, z), radius, ceiling at the edge, ceiling at the middle].
const ROOMS: Array = [
	[Vector2(0, -40), 3.8, 3.0, 3.6],
	[Vector2(25.5, -55.5), 2.6, 2.2, 2.5],
	[Vector2(-30, -60), 6.5, 3.4, 8.5],
	[Vector2(-45, -95), 2.8, 2.8, 3.2],
	[Vector2(-53, -105), 2.6, 2.3, 2.6],
	[Vector2(10, -120), 3.8, 2.8, 3.3],
	[Vector2(40, -140), 4.5, 3.2, 4.2],
]
## Where the collapse comes down: on the bat chamber - junction stretch.
const BLOCKER_FROM := Vector2(-38, -72)
const BLOCKER_TO := Vector2(-43, -86)
const BLOCKER_AT := 0.5

const ANCHORS: Dictionary = {
	"Anchor_mine_inside": Vector2(0, 0),
	"Anchor_mine_fork": Vector2(0, -40),
	"Anchor_mine_bats": Vector2(-30, -60),
	"Anchor_mine_wolverine": Vector2(25, -55),
	"Anchor_mine_collapse": Vector2(-45, -95),
	"Anchor_mine_skeleton": Vector2(-52, -104),
	"Anchor_mine_danny": Vector2(10, -120),
	"Anchor_mine_air_shaft": Vector2(40, -140),
}


## Signed distance (negative inside) and ceiling height on a 1 m grid.
class Field extends RefCounted:
	var x0: int
	var z0: int
	var nx: int
	var nz: int
	var d := PackedFloat32Array()
	var c := PackedFloat32Array()

	func _init(lo: Vector2, hi: Vector2) -> void:
		x0 = floori(lo.x)
		z0 = floori(lo.y)
		nx = ceili(hi.x) - x0 + 1
		nz = ceili(hi.y) - z0 + 1
		d.resize(nx * nz)
		d.fill(99.0)
		c.resize(nx * nz)
		c.fill(0.0)

	func point(i: int) -> Vector2:
		return Vector2(x0 + i % nx, z0 + i / nx)

	func col(x: float) -> int:
		return clampi(floori(x) - x0, 0, nx - 1)

	func row(z: float) -> int:
		return clampi(floori(z) - z0, 0, nz - 1)

	func add(i: int, dist: float, ceiling: float) -> void:
		d[i] = minf(d[i], dist)
		c[i] = maxf(c[i], ceiling)

	## Where the surface crosses the grid edge between points ia and ib, as
	## (x, ceiling, z). Always computed from the lower index so both cells
	## sharing the edge get bit-identical points.
	func crossing(ia: int, ib: int) -> Vector3:
		var lo := mini(ia, ib)
		var hi := maxi(ia, ib)
		var t := d[lo] / (d[lo] - d[hi])
		var p := point(lo).lerp(point(hi), t)
		return Vector3(p.x, lerpf(c[lo], c[hi], t), p.y)


## Builds the network: the rock shell with its collider, timbers, rails,
## the things left in each chamber, the shaft light, the hidden
## CollapseBlocker and the Anchor_mine_* markers (on the floor, y = 0).
static func build() -> Node3D:
	var root := PropKit.root("mine_tunnels")
	var shell := PropKit.mesh("mine_shell", _shell_mesh)
	PropKit.add_mesh(root, shell, "Shell", Transform3D.IDENTITY, false)
	PropKit.add_mesh(root, PropKit.mesh("mine_details", _details_mesh), "Details", Transform3D.IDENTITY, false)
	var rock := PropKit.body(root, "Rock", "rock")
	var cs := CollisionShape3D.new()
	cs.shape = PropKit.shape("mine_shell", _shell_shape)
	rock.add_child(cs)
	_prop_colliders(root)
	_daylight_stop(root)
	_shaft_light(root)
	root.add_child(_collapse_blocker())
	for anchor: String in ANCHORS:
		var p: Vector2 = ANCHORS[anchor]
		PropKit.marker(root, anchor, Vector3(p.x, 0.0, p.y))
	return root


static func _shell_shape() -> Shape3D:
	var shape := PropKit.mesh("mine_shell", _shell_mesh).create_trimesh_shape()
	shape.backface_collision = true
	return shape


# --- The field ---------------------------------------------------------------

static func _field() -> Field:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for drift: Array in DRIFTS:
		for p: Vector2 in drift[0]:
			lo = lo.min(p)
			hi = hi.max(p)
	for room: Array in ROOMS:
		var center: Vector2 = room[0]
		var r: float = room[1]
		lo = lo.min(center - Vector2(r, r))
		hi = hi.max(center + Vector2(r, r))
	var f := Field.new(lo - Vector2.ONE * MARGIN, hi + Vector2.ONE * MARGIN)
	for drift: Array in DRIFTS:
		var pts: Array = drift[0]
		for i in pts.size() - 1:
			_stamp_drift(f, pts[i], pts[i + 1], drift[1], drift[2])
	for room: Array in ROOMS:
		_stamp_room(f, room[0], room[1], room[2], room[3])
	_finish_field(f)
	return f


## How much of a shape's ceiling reaches a point `dist` outside it: all of it
## inside and just beyond the wall, fading out over a couple of meters.
static func _falloff(dist: float) -> float:
	return 1.0 - smoothstep(0.8, 2.5, dist)


static func _stamp_drift(f: Field, a: Vector2, b: Vector2, w: float, h: float) -> void:
	var reach := Vector2.ONE * (w + MARGIN)
	var lo := a.min(b) - reach
	var hi := a.max(b) + reach
	for j in range(f.row(lo.y), f.row(hi.y) + 1):
		for i in range(f.col(lo.x), f.col(hi.x) + 1):
			var idx := j * f.nx + i
			var p := f.point(idx)
			var dist := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) - w
			f.add(idx, dist, h * _falloff(dist))


static func _stamp_room(f: Field, center: Vector2, r: float, edge_h: float, top_h: float) -> void:
	var reach := Vector2.ONE * (r + MARGIN)
	for j in range(f.row(center.y - reach.y), f.row(center.y + reach.y) + 1):
		for i in range(f.col(center.x - reach.x), f.col(center.x + reach.x) + 1):
			var idx := j * f.nx + i
			var from_center := f.point(idx).distance_to(center)
			var dist := from_center - r
			var dome := edge_h + (top_h - edge_h) * clampf(1.0 - pow(from_center / r, 2.0), 0.0, 1.0)
			f.add(idx, dist, dome * _falloff(dist))


## Roughens the ceiling, opens the air shaft and keeps grid points off the
## surface itself.
static func _finish_field(f: Field) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 0.25
	for i in f.d.size():
		var p := f.point(i)
		f.c[i] += noise.get_noise_2d(p.x, p.y) * 0.22
		if p.distance_to(SHAFT_CENTER) <= SHAFT_RADIUS:
			f.c[i] = SHAFT_TOP
		if absf(f.d[i]) < 0.001:
			f.d[i] = 0.001


# --- The shell ---------------------------------------------------------------

static func _shell_mesh() -> ArrayMesh:
	var f := _field()
	var k := MeshKit.new(91)
	k.color_jitter = 0.0
	var noise := FastNoiseLite.new()
	noise.seed = 17
	noise.frequency = 0.45
	for j in f.nz - 1:
		for i in f.nx - 1:
			var a := j * f.nx + i
			var ids := PackedInt32Array([a, a + 1, a + f.nx + 1, a + f.nx])
			if f.d[ids[0]] >= 0.0 and f.d[ids[1]] >= 0.0 and f.d[ids[2]] >= 0.0 and f.d[ids[3]] >= 0.0:
				continue
			_cell(k, f, ids, noise)
	_timbers(k, false)
	return k.commit()


## One marching-squares cell: its inside polygon (convex) becomes floor and
## ceiling, and each stretch of contour inside it becomes a wall.
static func _cell(k: MeshKit, f: Field, ids: PackedInt32Array, noise: FastNoiseLite) -> void:
	var poly: Array[Vector3] = []
	var crossings: Array[bool] = []
	for n in 4:
		var ia := ids[n]
		var ib := ids[(n + 1) % 4]
		var inside_a := f.d[ia] < 0.0
		if inside_a:
			var p := f.point(ia)
			poly.append(Vector3(p.x, f.c[ia], p.y))
			crossings.append(false)
		if inside_a != (f.d[ib] < 0.0):
			poly.append(f.crossing(ia, ib))
			crossings.append(true)
	var centroid := Vector3.ZERO
	for v: Vector3 in poly:
		centroid += v
	centroid /= poly.size()
	for m in range(1, poly.size() - 1):
		_floor_tri(k, poly[0], poly[m], poly[m + 1], noise)
		_ceiling_tri(k, poly[0], poly[m], poly[m + 1], noise)
	for m in poly.size():
		var nxt := (m + 1) % poly.size()
		if crossings[m] and crossings[nxt]:
			_wall(k, f, poly[m], poly[nxt], Vector3(centroid.x, 0.0, centroid.z), noise)


static func _floor_tri(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, noise: FastNoiseLite) -> void:
	var fa := Vector3(a.x, 0.0, a.z)
	var fb := Vector3(b.x, 0.0, b.z)
	var fc := Vector3(c.x, 0.0, c.z)
	k.tri_n(fa, fb, fc, Vector3.UP, Vector3.UP, Vector3.UP,
		_floor_color(fa, noise), _floor_color(fb, noise), _floor_color(fc, noise))


static func _ceiling_tri(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, noise: FastNoiseLite) -> void:
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-10:
		return
	var n := g.normalized()
	if n.y > 0.0:
		n = -n
	var sky := minf(a.y, minf(b.y, c.y)) >= SHAFT_TOP - 0.01
	if sky:
		k.use(MeshKit.GLOW)
		k.tri_n(a, b, c, n, n, n, SKY, SKY, SKY)
		k.use(MeshKit.SOLID)
		return
	k.tri_n(a, b, c, n, n, n, _rock_color(a, noise, 0.1), _rock_color(b, noise, 0.1), _rock_color(c, noise, 0.1))


## A wall from contour point a to b (each carrying its ceiling height in y),
## in rows whose middle points wobble so the rock isn't a flat curtain.
static func _wall(k: MeshKit, f: Field, a: Vector3, b: Vector3, inside: Vector3, noise: FastNoiseLite) -> void:
	var col_a := _wall_column(a, _outward(f, a), noise)
	var col_b := _wall_column(b, _outward(f, b), noise)
	var mid := (a + b) * 0.5
	var inward := inside - Vector3(mid.x, 0.0, mid.z)
	for r in LEVELS.size() - 1:
		_wall_tri(k, col_a[r], col_b[r], col_b[r + 1], inward, noise)
		_wall_tri(k, col_a[r], col_b[r + 1], col_a[r + 1], inward, noise)


## The points of a wall column at contour point p: floor to ceiling, the
## middle rows pushed about by two octaves of noise and mostly back into the
## rock along `out`, so the walls bulge, overhang and recess like hacked
## stone (the same for every cell sharing p).
static func _wall_column(p: Vector3, out: Vector3, noise: FastNoiseLite) -> PackedVector3Array:
	var col := PackedVector3Array()
	for r in LEVELS.size():
		var y := p.y * LEVELS[r]
		var q := Vector3(p.x, y, p.z)
		if r > 0 and r < LEVELS.size() - 1:
			var n1 := noise.get_noise_3d(p.x, r * 9.0, p.z)
			var n2 := noise.get_noise_3d(p.x + 71.0, r * 9.0, p.z)
			var fine := noise.get_noise_3d(p.x * 3.1 + 13.0, r * 17.0, p.z * 3.1)
			q.x += n1 * WALL_WOBBLE
			q.z += n2 * WALL_WOBBLE
			q += out * (0.14 + noise.get_noise_3d(p.x * 0.6 + 40.0, r * 3.0, p.z * 0.6) * 0.32 + fine * 0.12)
			q.y += fine * 0.1 * p.y * 0.3
		col.append(q)
	return col


## The direction out of the tunnel into the rock at p: the gradient of the
## distance field, interpolated over the grid cell holding p.
static func _outward(f: Field, p: Vector3) -> Vector3:
	var gx := floorf(p.x)
	var gz := floorf(p.z)
	var i := f.col(gx)
	var j := f.row(gz)
	i = mini(i, f.nx - 2)
	j = mini(j, f.nz - 2)
	var d00 := f.d[j * f.nx + i]
	var d10 := f.d[j * f.nx + i + 1]
	var d01 := f.d[(j + 1) * f.nx + i]
	var d11 := f.d[(j + 1) * f.nx + i + 1]
	var u := clampf(p.x - (f.x0 + i), 0.0, 1.0)
	var v := clampf(p.z - (f.z0 + j), 0.0, 1.0)
	var g := Vector3(lerpf(d10 - d00, d11 - d01, v), 0.0, lerpf(d01 - d00, d11 - d10, u))
	return g.normalized() if g.length_squared() > 1e-8 else Vector3.ZERO


static func _wall_tri(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, inward: Vector3, noise: FastNoiseLite) -> void:
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-10:
		return
	var n := g.normalized()
	if n.dot(inward) < 0.0:
		n = -n
	k.tri_n(a, b, c, n, n, n, _rock_color(a, noise, 0.0), _rock_color(b, noise, 0.0), _rock_color(c, noise, 0.0))


## Rock in wobbly horizontal strata of three tones.
static func _rock_color(p: Vector3, noise: FastNoiseLite, darken: float) -> Color:
	var n := noise.get_noise_3d(p.x * 0.4, p.y * 0.8, p.z * 0.4)
	var band := posmod(floori(p.y * 1.4 + n * 3.0), 4)
	var tones: Array[Color] = [ROCK, ROCK_DARK, ROCK_LIGHT, ROCK]
	var c := tones[band]
	return c.darkened(darken + maxf(-n, 0.0) * 0.15).lightened(maxf(n, 0.0) * 0.08)


static func _floor_color(p: Vector3, noise: FastNoiseLite) -> Color:
	var n := noise.get_noise_2d(p.x * 0.7, p.z * 0.7)
	return FLOOR.lightened(maxf(n, 0.0) * 0.12).darkened(maxf(-n, 0.0) * 0.18)


# --- Timber sets -------------------------------------------------------------

## Timber sets every 3 m along each timbered drift, kept out of rooms. The
## posts and caps (`decor` false) go in the shell and its collider; lagging,
## cobwebs and fallen pieces (`decor` true) go in the details mesh.
static func _timbers(k: MeshKit, decor: bool) -> void:
	k.color_jitter = 0.08
	for drift: Array in DRIFTS:
		if not drift[3]:
			continue
		var pts: Array = drift[0]
		for i in pts.size() - 1:
			_timber_piece(k, pts[i], pts[i + 1], drift[1], drift[2], decor)
	if not decor:
		_daylight_frame(k)
	k.color_jitter = 0.0


static func _timber_piece(k: MeshKit, a: Vector2, b: Vector2, w: float, h: float, decor: bool) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var count := floori(length / SET_SPACING)
	for s in range(1, count + 1):
		var p := a + dir * (s * SET_SPACING)
		if length - s * SET_SPACING < 1.0 or _near_room(p, 1.0) or _near_blocker(p):
			continue
		_timber_set(k, p, dir, w, h, s, decor)


## One timber set: two rough round posts and a cap, lagging boards over the
## 3 m back to the previous set, wedges at the joints. Every fifth set has a
## post snapped and its cap sagging on that side, every seventh a cracked cap;
## some carry cobwebs in the corners.
static func _timber_set(k: MeshKit, p: Vector2, dir: Vector2, w: float, h: float, s: int, decor: bool) -> void:
	var basis := _drift_basis(dir)
	var side := basis.x
	var center := Vector3(p.x, 0.0, p.y)
	var top := h - 0.32
	var lean := 3.0 if s % 2 == 0 else -2.0
	var snapped := 1.0 if s % 10 == 2 else (-1.0 if s % 10 == 7 else 0.0)
	var col := TIMBER.darkened(k.rng.randf_range(0.0, 0.25))
	for sgn: float in [-1.0, 1.0]:
		var foot := center + side * sgn * (w - 0.2)
		var head := foot + Vector3(0, top, 0) + side * sgn * -0.02 * lean
		if sgn == snapped:
			var brk := foot + Vector3(0, top * 0.45, 0)
			if decor:
				k.cyl_between(brk + Vector3(0, -0.02, 0), brk + Vector3(0, 0.18, 0) + basis.z * 0.04, 0.06, 0.01, 4, col.lightened(0.15))
				var lie := foot - side * sgn * 0.15 + basis.z * 0.5
				k.cyl_between(lie + Vector3(0, 0.11, 0), lie + Vector3(0, 0.11, 0) + basis.z * 1.3 + side * sgn * 0.15, 0.11, 0.1, 7, col.darkened(0.1))
			else:
				k.cyl_between(foot, brk, 0.12, 0.11, 7, col)
			continue
		if not decor:
			k.cyl_between(foot, head, 0.12, 0.105, 7, col)
			k.box(Transform3D(basis, head + Vector3(0, -0.02, 0) - side * sgn * 0.13), Vector3(0.08, 0.12, 0.16), col.darkened(0.2))
	var cap := Transform3D(basis, center + Vector3(0, top + 0.1, 0))
	if snapped != 0.0:
		cap = cap * MeshKit.xf(Vector3(0, -0.12, 0), Vector3(0, 0, -snapped * 9.0))
		if decor:
			_rubble(k, center + side * snapped * (w - 0.45) + basis.z * 0.3, 0.4, 0.5, 4)
	if decor:
		if s > 1 and not _near_room(p - dir * SET_SPACING, 1.0) and not _near_blocker(p - dir * SET_SPACING):
			_lagging(k, cap, w)
		if s % 3 == 0:
			var sgn := 1.0 if s % 2 == 0 else -1.0
			var corner := center + side * sgn * (w - 0.32) + Vector3(0, top - 0.02, 0)
			Rustic.cobweb(k, corner, corner + basis.z * -0.5 + Vector3(0, 0.02, 0), corner + Vector3(0, -0.45, 0) - side * sgn * 0.05)
		return
	if s % 7 == 3:
		for sgn: float in [-1.0, 1.0]:
			k.box(cap * MeshKit.xf(Vector3(sgn * w * 0.48, -0.08, 0), Vector3(0, 0, -sgn * 7.0)), Vector3(w * 0.98, 0.2, 0.22), col.darkened(0.1))
	else:
		k.box(cap, Vector3(w * 2.0 - 0.1, 0.2, 0.24), col)


## Lagging boards from a cap back to the previous set: some gone, one
## hanging down where its nails gave.
static func _lagging(k: MeshKit, cap: Transform3D, w: float) -> void:
	var n := 5
	for i in n:
		var x := -w + 0.35 + i * (w * 2.0 - 0.7) / (n - 1)
		var roll := k.rng.randf()
		if roll < 0.18:
			continue
		var c := TIMBER.darkened(k.rng.randf_range(0.05, 0.35))
		if roll > 0.93:
			k.box(cap * MeshKit.xf(Vector3(x, -0.3, -0.9), Vector3(-38, 0, 0)), Vector3(0.18, 0.035, 1.9), c)
			continue
		k.box(cap * MeshKit.xf(Vector3(x, 0.12, -SET_SPACING * 0.5), Vector3(k.rng.randf_range(-1.5, 1.5), 0, 0)), Vector3(0.17, 0.04, SET_SPACING + 0.2), c)


## A frame of old timbers just in front of the daylight at the entrance.
static func _daylight_frame(k: MeshKit) -> void:
	for x: float in [-1.35, 1.35]:
		k.box(MeshKit.xf(Vector3(x, 1.2, 6.8)), Vector3(0.26, 2.4, 0.26), TIMBER.lightened(0.05))
	k.box(MeshKit.xf(Vector3(0, 2.5, 6.8)), Vector3(3.2, 0.26, 0.3), TIMBER.lightened(0.05))


static func _drift_basis(dir: Vector2) -> Basis:
	var forward := Vector3(dir.x, 0.0, dir.y).normalized()
	return Basis(Vector3.UP.cross(forward), Vector3.UP, forward)


static func _near_room(p: Vector2, margin: float) -> bool:
	for room: Array in ROOMS:
		var center: Vector2 = room[0]
		var r: float = room[1]
		if p.distance_to(center) < r + margin:
			return true
	return false


static func _blocker_point() -> Vector2:
	return BLOCKER_FROM.lerp(BLOCKER_TO, BLOCKER_AT)


static func _near_blocker(p: Vector2) -> bool:
	return p.distance_to(_blocker_point()) < 2.0


# --- Details -----------------------------------------------------------------

static func _details_mesh() -> ArrayMesh:
	var k := MeshKit.new(93)
	for drift: Array in DRIFTS:
		if not drift[4]:
			continue
		var pts: Array = drift[0]
		for i in pts.size() - 1:
			_rails(k, pts[i], pts[i + 1])
	_timbers(k, true)
	_entrance(k)
	_fork(k)
	_wolverine_pocket(k)
	_bat_chamber(k)
	_collapse_junction(k)
	_skeleton_room(k)
	_danny_room(k)
	_air_shaft(k)
	_mine_signs(k)
	_puddles(k)
	_old_tools(k)
	_claw_marks(k)
	_skeleton_dressing(k)
	return k.commit()


## Centre and basis of timber set `s` on the drift segment a -> b.
static func _set_frame(a: Vector2, b: Vector2, s: int) -> Transform3D:
	var dir := (b - a).normalized()
	var p := a + dir * (s * SET_SPACING)
	return Transform3D(_drift_basis(dir), Vector3(p.x, 0.0, p.y))


## Warning boards nailed to the timber posts, facing whoever comes from the
## entrance; old planks broken off a barricade across the side tunnel.
static func _mine_signs(k: MeshKit) -> void:
	var red := Color("8a2a1e")
	var white := Color("b8b0a0")
	var signs := [[Vector2(0, 9), Vector2(0, -40), 2, -1.0, ["DANGER", "KEEP OUT"]],
		[Vector2(0, -40), Vector2(-14, -50), 2, 1.0, ["BAD AIR"]],
		[Vector2(-30, -60), Vector2(-38, -72), 3, -1.0, ["UNSAFE", "NO ENTRY"]],
		[Vector2(0, 9), Vector2(0, -40), 9, 1.0, ["NO", "LIGHT", "BEYOND"]]]
	for sg: Array in signs:
		var frame := _set_frame(sg[0], sg[1], int(sg[2]))
		var post := frame.origin + frame.basis.x * float(sg[3]) * 1.18 + Vector3(0, 1.45, 0) - frame.basis.z * 0.14
		var lines := PackedStringArray(sg[4])
		var t := Transform3D(frame.basis, post) * MeshKit.xf(Vector3.ZERO, Vector3(0, 0, k.rng.randf_range(-6, 6)))
		Rustic.sign_board(k, t, Vector2(0.72, 0.16 + lines.size() * 0.1), white, lines, red, 0.013)
		Rustic.nails(k, t * MeshKit.xf(Vector3(0, 0, -0.02)), PackedVector3Array([Vector3(-0.25, 0.08, 0), Vector3(0.25, -0.06, 0)]))
	# A barricade on the skeleton's side tunnel, kicked through long ago.
	var bar := _set_frame(Vector2(-45, -95), Vector2(-50, -101), 2)
	var side := bar.basis.x
	var post := bar.origin - side * 1.0
	for i in 3:
		var y := 0.6 + i * 0.55
		var hang := post + Vector3(0, y, 0) - bar.basis.z * 0.14
		var end := hang + side * 0.95 * cos(deg_to_rad(55.0 + i * 12.0)) + Vector3(0, -0.95 * sin(deg_to_rad(55.0 + i * 12.0)), 0)
		k.box(Transform3D(Basis.looking_at(end - hang, bar.basis.z), (hang + end) * 0.5), Vector3(0.18, 0.03, 1.0), Rustic.wood(k, TIMBER.lightened(0.15)))
	for i in 2:
		var p := bar.origin + side * k.rng.randf_range(-0.5, 0.5) + bar.basis.z * k.rng.randf_range(0.3, 1.0) + Vector3(0, 0.03, 0)
		k.box(MeshKit.xf(p, Vector3(0, k.rng.randf() * 180.0, 0)), Vector3(0.18, 0.03, k.rng.randf_range(0.6, 1.1)), Rustic.wood(k, TIMBER.lightened(0.1)))


## Standing water, dripped from the roof, in low spots along the drifts.
static func _puddles(k: MeshKit) -> void:
	var spots := [Vector3(0.3, 0, -14.0), Vector3(-0.5, 0, -27.5), Vector3(-8.0, 0, -46.0), Vector3(-41.0, 0, -80.0),
		Vector3(-36.0, 0, -100.5), Vector3(-15.0, 0, -110.5), Vector3(4.0, 0, -118.0), Vector3(18.0, 0, -126.0), Vector3(14.0, 0, -49.0)]
	for p: Vector3 in spots:
		var r := k.rng.randf_range(0.5, 1.0)
		k.flat(MeshKit.xf(p + Vector3(0, 0.006, 0)), k.splotch(r * 1.2, 10, 0.3), Color("2a2622"))
		k.flat(MeshKit.xf(p + Vector3(0, 0.009, 0)), k.splotch(r, 10, 0.3), Color("141818"))


## Rusted leftovers: a bucket, a pick head, a shovel against a post, a coil
## of cable, a smashed crate, a carbide lamp on its side.
static func _old_tools(k: MeshKit) -> void:
	k.cyl(MeshKit.xf(Vector3(1.0, 0, -19.6), Vector3(8, 0, 0)), 0.15, 0.13, 0.3, 10, RUST, true, true)
	k.band(MeshKit.xf(Vector3(1.0, 0.31, -19.6)), 0.155, 0.015, 10, RUST.darkened(0.3))
	k.box(MeshKit.xf(Vector3(-0.9, 0.03, -31.0), Vector3(0, 60, 0)), Vector3(0.5, 0.04, 0.05), RUST.darkened(0.2))
	var sf := _set_frame(Vector2(-30, -60), Vector2(-38, -72), 3)
	Rustic.lean_tool(k, "shovel", sf.origin + sf.basis.x * 1.0 + sf.basis.z * 0.35, sf.origin + sf.basis.x * 1.22 + sf.basis.z * 0.15 + Vector3(0, 1.3, 0))
	var coil := Vector3(-20.0, 0.04, -112.0)
	for i in 5:
		k.band(MeshKit.xf(coil + Vector3(0, i * 0.03, 0), Vector3(0, 0, k.rng.randf_range(-6, 6))), 0.3 - i * 0.015, 0.02, 12, Color("2a2622"))
	var crate := MeshKit.xf(Vector3(-27.0, 0, -102.6), Vector3(0, 25, 0))
	for i in 5:
		Rustic.board(k, crate * MeshKit.xf(Vector3(k.rng.randf_range(-0.5, 0.5), 0.03 + i * 0.035, k.rng.randf_range(-0.4, 0.4)), Vector3(0, k.rng.randf() * 180.0, k.rng.randf_range(-8, 8))),
			Vector3(0.6, 0.025, 0.12), Color("6a5a44"), 0.0)
	k.box(crate * MeshKit.xf(Vector3(0.1, 0.2, 0.0), Vector3(0, 0, 0)), Vector3(0.5, 0.4, 0.45), Color("4e4032"))
	k.cyl(MeshKit.xf(Vector3(1.4, 0.05, -42.0), Vector3(0, 0, 80)), 0.04, 0.035, 0.12, 8, Color("6a6a5a"))
	k.cyl(MeshKit.xf(Vector3(1.3, 0.06, -42.0), Vector3(0, 0, 80)), 0.06, 0.06, 0.02, 8, Color("8a8a7a"))


## The wolverine's mark: a board torn from the lagging, gouged with claws,
## and claw rakes dug into the floor at the pocket's mouth.
static func _claw_marks(k: MeshKit) -> void:
	var board := MeshKit.xf(Vector3(24.4, 0.55, -57.6), Vector3(-15, 25, 0))
	Rustic.board(k, board, Vector3(0.3, 1.1, 0.04), TIMBER.lightened(0.1))
	for i in 3:
		Rustic.scratches(k, board * MeshKit.xf(Vector3(0.0, 0.2 - i * 0.25, -0.022), Vector3(0, 0, 70)), 1, 0.2, Color("b8a080"))
	for i in 3:
		var p := Vector3(23.6 + i * 0.6, 0.012, -54.8 + i * 0.3)
		for j in 4:
			k.box(MeshKit.xf(p + Vector3(j * 0.05, 0, 0), Vector3(0, 30 + k.rng.randf_range(-5, 5), 0)), Vector3(0.018, 0.008, 0.32), Color("1e1a16"))


## The dead end where the miner lies: a board scratched with tally marks,
## fingernail gouges in the plank wedged against the rubble, a candle stub,
## a tin cup, an empty bottle, rat bones, cobwebs over the fallen timbers.
static func _skeleton_dressing(k: MeshKit) -> void:
	var tally := MeshKit.xf(Vector3(-55.0, 0.75, -103.4), Vector3(-12, 70, 0))
	Rustic.board(k, tally, Vector3(0.9, 1.4, 0.05), TIMBER.darkened(0.05), 0.0)
	Rustic.tally(k, tally * MeshKit.xf(Vector3(-0.38, 0.5, -0.03)), 47, Color("a8987a"))
	var plank := MeshKit.xf(Vector3(-54.2, 0.6, -106.0), Vector3(-25, -30, 0))
	Rustic.board(k, plank, Vector3(0.35, 1.2, 0.04), TIMBER, 0.0)
	for i in 4:
		Rustic.scratches(k, plank * MeshKit.xf(Vector3(0, 0.3 - i * 0.18, -0.022), Vector3(0, 0, 90)), 1, 0.16, Color("b8a888"))
	k.cyl(MeshKit.xf(Vector3(-51.6, 0, -103.0)), 0.02, 0.02, 0.05, 6, Color("d8ccb0"))
	k.flat(MeshKit.xf(Vector3(-51.6, 0.004, -103.0)), k.splotch(0.06, 7), Color("d8ccb0"))
	k.cyl(MeshKit.xf(Vector3(-51.3, 0.04, -102.7), Vector3(90, 40, 0)), 0.04, 0.035, 0.08, 8, Color("6a6a62"))
	k.cyl(MeshKit.xf(Vector3(-52.8, 0.04, -102.7), Vector3(0, 0, 87)), 0.035, 0.035, 0.2, 8, Color("2e3a2a"))
	k.cyl(MeshKit.xf(Vector3(-52.65, 0.04, -102.7), Vector3(0, 0, 87)), 0.012, 0.012, 0.07, 6, Color("2e3a2a"))
	var bone := Rustic.BONE.darkened(0.2)
	for i in 6:
		var p := Vector3(-53.4 + k.rng.randf_range(-0.8, 0.8), 0.02, -105.6 + k.rng.randf_range(-0.6, 0.6))
		var d := Vector3(k.rng.randf_range(-1, 1), 0, k.rng.randf_range(-1, 1)).normalized() * 0.06
		PropsRemains.add_bone(k, p - d, p + d, 0.006, bone)
	Rustic.cobweb(k, Vector3(-54.6, 1.95, -107.0), Vector3(-53.8, 1.85, -107.1), Vector3(-54.5, 1.2, -106.5))
	Rustic.cobweb(k, Vector3(-50.6, 0.55, -103.8), Vector3(-51.4, 0.95, -103.6), Vector3(-50.8, 0.1, -103.5))
	Rustic.cobweb(k, Vector3(-55.2, 2.1, -104.0), Vector3(-54.6, 2.2, -103.2), Vector3(-55.1, 1.4, -103.8))


static func _rails(k: MeshKit, a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var basis := _drift_basis(dir)
	var mid := (a + b) * 0.5
	for sgn: float in [-1.0, 1.0]:
		var at := Vector3(mid.x, 0.1, mid.y) + basis.x * sgn * 0.3
		k.box(Transform3D(basis, at), Vector3(0.05, 0.06, length), RUST)
	var ties := floori(length / 0.75)
	for i in ties:
		if k.rng.randf() < 0.1:
			continue
		var p := a + dir * (i + 0.5) * 0.75
		var t := Transform3D(basis, Vector3(p.x, 0.035, p.y)) * MeshKit.xf(Vector3.ZERO, Vector3(0, k.rng.randf_range(-6.0, 6.0), 0))
		k.box(t, Vector3(1.0, 0.07, 0.16), TIE)


static func _rubble(k: MeshKit, at: Vector3, radius: float, height: float, count: int) -> void:
	for i in count:
		var ang := k.rng.randf() * TAU
		var r := k.rng.randf() * radius
		var s := k.rng.randf_range(0.25, 0.6) * (1.0 - r / radius * 0.5)
		var p := at + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		k.blob(MeshKit.xf(p, Vector3(0, k.rng.randf() * 360.0, 0)), Vector3(s * 1.2, s * height, s),
			ROCK_LIGHT.darkened(k.rng.randf_range(0.0, 0.25)), 0, 0.3, true)


## Daylight at the end of the entrance drift: the way out.
static func _entrance(k: MeshKit) -> void:
	k.use(MeshKit.GLOW)
	k.quad_facing(Vector3(-2.6, -0.1, 7.0), Vector3(2.6, -0.1, 7.0), Vector3(2.6, 3.4, 7.0), Vector3(-2.6, 3.4, 7.0),
		DAYLIGHT, Vector3.FORWARD)
	k.use(MeshKit.SOLID)
	_rubble(k, Vector3(1.1, 0, 4.5), 0.5, 0.6, 4)
	k.flat(MeshKit.xf(Vector3(0, 0.01, 5.8)), k.splotch(1.6, 9), Color("6a5e4a"))


## The fork: an ore cart left on the west rails, a broken shovel.
static func _fork(k: MeshKit) -> void:
	var dir := (Vector2(-14, -50) - Vector2(0, -40)).normalized()
	var p := Vector2(0, -40) + dir * 2.4
	var t := Transform3D(_drift_basis(dir), Vector3(p.x, 0.12, p.y)) * MeshKit.xf(Vector3.ZERO, Vector3(0, 90, 0))
	_ore_cart(k, t)
	k.cyl_between(Vector3(2.2, 0.05, -38.5), Vector3(3.0, 0.08, -39.6), 0.025, 0.025, 5, TIMBER)
	k.box(MeshKit.xf(Vector3(3.08, 0.05, -39.72), Vector3(0, 35, 0)), Vector3(0.24, 0.03, 0.28), RUST.darkened(0.2))
	_rubble(k, Vector3(-2.6, 0, -37.8), 0.6, 0.5, 5)


## A rusted ore cart on its wheels, local +X along the rails.
static func _ore_cart(k: MeshKit, t: Transform3D) -> void:
	var hopper := PackedVector2Array([Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(0.62, 0.6), Vector2(-0.62, 0.6)])
	k.prism(t * MeshKit.xf(Vector3(0, 0.3, 0), Vector3(0, 90, 0)), hopper, 1.1, RUST, RUST.darkened(0.15))
	k.box(t * MeshKit.xf(Vector3(0, 0.88, 0)), Vector3(1.16, 0.06, 1.3), RUST.darkened(0.3))
	k.box(t * MeshKit.xf(Vector3(0, 0.22, 0)), Vector3(1.1, 0.1, 0.7), Color("2e2a26"))
	for x: float in [-0.38, 0.38]:
		for z: float in [-0.3, 0.3]:
			k.cyl(t * MeshKit.xf(Vector3(x, 0.04, z), Vector3(90, 0, 0)), 0.14, 0.14, 0.07, 10, Color("2e2a26"))
	k.blob(t * MeshKit.xf(Vector3(0, 0.86, 0)), Vector3(0.4, 0.14, 0.5), Color("5a524a"), 1, 0.3, true)


## The wolverine's pocket: gnawed bones and a hollow under fallen rock.
static func _wolverine_pocket(k: MeshKit) -> void:
	var bone := Color("cfc2a4")
	PropsRemains.add_bone(k, Vector3(26.2, 0.05, -56.6), Vector3(27.0, 0.07, -56.1), 0.035, bone)
	PropsRemains.add_bone(k, Vector3(24.1, 0.04, -56.9), Vector3(24.6, 0.05, -57.5), 0.03, bone.darkened(0.1))
	PropsRemains.add_bone(k, Vector3(26.9, 0.04, -54.2), Vector3(27.3, 0.04, -54.9), 0.025, bone)
	_rubble(k, Vector3(27.2, 0, -57.0), 0.7, 0.6, 6)
	k.flat(MeshKit.xf(Vector3(25.6, 0.01, -55.8)), k.splotch(1.3, 9), Color("2e2822"))


## The bat chamber: a tall dome over guano-streaked floor and fallen slabs.
static func _bat_chamber(k: MeshKit) -> void:
	var guano := Color("7a7264")
	for i in 9:
		var ang := k.rng.randf() * TAU
		var r := k.rng.randf_range(0.0, 4.5)
		var p := Vector3(-30.0 + cos(ang) * r, 0.012 + i * 0.001, -60.0 + sin(ang) * r)
		k.flat(MeshKit.xf(p), k.splotch(k.rng.randf_range(0.5, 1.4), 9), guano.darkened(k.rng.randf_range(0.0, 0.2)))
	_rubble(k, Vector3(-34.5, 0, -57.0), 1.2, 0.55, 8)
	_rubble(k, Vector3(-25.5, 0, -64.0), 0.9, 0.55, 6)
	k.blob(MeshKit.xf(Vector3(-33.5, 0.3, -63.8), Vector3(0, 30, 8)), Vector3(1.3, 0.55, 0.9), ROCK_LIGHT, 1, 0.2, true)


## The collapse point: the mouth of the skeleton's side tunnel half choked
## with rubble and broken timbers.
static func _collapse_junction(k: MeshKit) -> void:
	_rubble(k, Vector3(-47.9, 0, -97.4), 0.9, 0.8, 9)
	k.blob(MeshKit.xf(Vector3(-48.2, 0.35, -97.7), Vector3(0, 40, 0)), Vector3(0.9, 0.6, 0.7), ROCK_LIGHT.darkened(0.1), 1, 0.2, true)
	k.cyl_between(Vector3(-46.3, 0.1, -96.2), Vector3(-48.6, 1.6, -98.4), 0.11, 0.1, 6, TIMBER.darkened(0.1))
	k.cyl_between(Vector3(-47.0, 0.15, -99.2), Vector3(-48.4, 0.9, -96.8), 0.1, 0.1, 6, TIMBER.darkened(0.2))
	_rubble(k, Vector3(-42.8, 0, -94.0), 0.6, 0.5, 5)


## The dead-end room past the collapse: timbers down across the floor where
## the 1931 miner lies.
static func _skeleton_room(k: MeshKit) -> void:
	var t := TIMBER.darkened(0.15)
	k.cyl_between(Vector3(-53.7, 0.28, -103.5), Vector3(-50.6, 0.5, -103.8), 0.13, 0.12, 7, t)
	k.cyl_between(Vector3(-54.6, 0.05, -106.4), Vector3(-53.6, 2.0, -107.2), 0.12, 0.11, 7, t)
	k.cyl_between(Vector3(-51.2, 0.1, -106.8), Vector3(-55.0, 0.4, -105.0), 0.11, 0.11, 7, t.darkened(0.1))
	_rubble(k, Vector3(-50.4, 0, -103.9), 0.5, 0.6, 5)
	_rubble(k, Vector3(-54.8, 0, -104.6), 0.8, 0.7, 7)
	# His pick, rusted to the floor.
	k.cyl_between(Vector3(-51.3, 0.04, -105.4), Vector3(-50.6, 0.05, -106.2), 0.02, 0.02, 5, TIMBER.darkened(0.3))
	k.box(MeshKit.xf(Vector3(-50.55, 0.05, -106.25), Vector3(0, 40, 0)), Vector3(0.5, 0.04, 0.05), RUST.darkened(0.3))


## Danny's hideout: a bedroll, cans, an unlit lamp and his pack.
static func _danny_room(k: MeshKit) -> void:
	k.use(MeshKit.CLOTH)
	k.box(MeshKit.xf(Vector3(12.0, 0.06, -118.2), Vector3(0, 20, 0)), Vector3(0.75, 0.12, 1.9), Color("3e5a46"))
	k.use(MeshKit.SOLID)
	k.cyl(MeshKit.xf(Vector3(12.25, 0.12, -117.4), Vector3(90, 20, 0)), 0.16, 0.16, 0.7, 8, Color("3e5a46").darkened(0.1))
	for i in 6:
		var p := Vector3(8.4 + k.rng.randf_range(-0.6, 0.6), 0.0, -121.6 + k.rng.randf_range(-0.5, 0.5))
		if i % 2 == 0:
			k.cyl(MeshKit.xf(p), 0.04, 0.04, 0.11, 8, Color("a8a49a"), true, true, Color("c8402a"))
		else:
			k.cyl(MeshKit.xf(p + Vector3(0, 0.04, 0), Vector3(90, k.rng.randf() * 180.0, 0)), 0.04, 0.04, 0.11, 8, Color("8a867c"))
	# The lamp, out of fuel.
	k.cyl(MeshKit.xf(Vector3(11.0, 0, -121.8)), 0.09, 0.09, 0.06, 10, Color("2a4a3a"))
	k.cyl(MeshKit.xf(Vector3(11.0, 0.06, -121.8)), 0.07, 0.07, 0.16, 10, Color("9aa4a0"), false)
	k.cyl(MeshKit.xf(Vector3(11.0, 0.22, -121.8)), 0.09, 0.04, 0.07, 10, Color("2a4a3a"))
	# Pack against the wall.
	k.blob(MeshKit.xf(Vector3(13.2, 0.3, -120.6), Vector3(0, -30, -10)), Vector3(0.28, 0.32, 0.18), Color("8a3a2a"), 1, 0.08)
	k.box(MeshKit.xf(Vector3(9.0, 0.15, -118.0)), Vector3(0.3, 0.3, 0.3), Color("8a6a44"))


## The air shaft: an old ladder up the shaft, a cone of fallen debris and a
## faint shaft of daylight.
static func _air_shaft(k: MeshKit) -> void:
	var foot := Vector3(41.2, 0.0, -140.0)
	var head := Vector3(41.75, SHAFT_TOP - 0.5, -140.0)
	for z: float in [-0.25, 0.25]:
		k.cyl_between(foot + Vector3(0, 0, z), head + Vector3(0, 0, z), 0.035, 0.035, 5, TIMBER.darkened(0.2), false)
	var rungs := floori((head.y - foot.y) / 0.35)
	for i in rungs:
		if i % 11 == 6:
			continue
		var p := foot.lerp(head, (i + 0.5) / rungs)
		k.cyl_between(p + Vector3(0, 0, -0.25), p + Vector3(0, 0, 0.25), 0.022, 0.022, 4, TIMBER.darkened(0.25), false)
	_rubble(k, Vector3(39.6, 0, -140.4), 1.1, 0.5, 9)
	k.flat(MeshKit.xf(Vector3(40.0, 0.01, -140.0)), k.splotch(1.8, 10), Color("5a5246"))
	k.use(MeshKit.BEAM)
	var beam := Color(0.62, 0.74, 0.86, 0.045)
	k.cyl(MeshKit.xf(Vector3(40.0, 0.0, -140.0)), 2.0, 1.6, SHAFT_TOP - 0.3, 12, beam, false)
	k.use(MeshKit.SOLID)


# --- Nodes -------------------------------------------------------------------

## Colliders for the things in the tunnels the player shouldn't walk through.
static func _prop_colliders(root: Node3D) -> void:
	var sb := PropKit.body(root, "Props", "rock")
	var dir := (Vector2(-14, -50) - Vector2(0, -40)).normalized()
	var p := Vector2(0, -40) + dir * 2.4
	PropKit.box(sb, Transform3D(_drift_basis(dir), Vector3(p.x, 0.5, p.y)), Vector3(0.8, 1.0, 1.3))
	PropKit.box(sb, MeshKit.xf(Vector3(-48.1, 0.4, -97.6), Vector3(0, 40, 0)), Vector3(1.4, 0.8, 1.1))
	PropKit.box(sb, MeshKit.xf(Vector3(-33.5, 0.3, -63.8), Vector3(0, 30, 0)), Vector3(2.4, 0.6, 1.6))


## A stop just in front of the daylight quad at the entrance.
static func _daylight_stop(root: Node3D) -> void:
	var sb := PropKit.body(root, "DaylightStop", "rock")
	PropKit.box_span(sb, Vector3(-3.0, 0.0, 6.9), Vector3(3.0, 3.5, 7.4))


## The cool daylight falling down the air shaft: the mine's only light.
static func _shaft_light(root: Node3D) -> void:
	var light := SpotLight3D.new()
	light.name = "ShaftLight"
	light.position = Vector3(SHAFT_CENTER.x, SHAFT_TOP - 1.0, SHAFT_CENTER.y)
	light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	light.light_color = Color("cddbe8")
	light.light_energy = 6.0
	light.spot_range = SHAFT_TOP + 4.0
	light.spot_angle = 14.0
	light.spot_attenuation = 0.4
	light.shadow_enabled = false
	root.add_child(light)


## The rubble that comes down between the bat chamber and the collapse point
## (hidden, collision off, until CollapseBlocker.set_active(true)).
static func _collapse_blocker() -> CollapseBlocker:
	var blocker := CollapseBlocker.new()
	blocker.name = "CollapseBlocker"
	blocker.set_meta(&"surface", "rock")
	var p := _blocker_point()
	var dir := (BLOCKER_TO - BLOCKER_FROM).normalized()
	blocker.transform = Transform3D(_drift_basis(dir), Vector3(p.x, 0.0, p.y))
	PropKit.add_mesh(blocker, PropKit.mesh("mine_collapse_rubble", _blocker_mesh), "Rubble", Transform3D.IDENTITY, false)
	var cs := PropKit.box(blocker, MeshKit.xf(Vector3(0, 1.7, 0)), Vector3(4.4, 3.4, 2.2))
	cs.disabled = true
	blocker.visible = false
	return blocker


## A wall of rock and snapped timbers filling the drift (local +Z along it).
static func _blocker_mesh() -> ArrayMesh:
	var k := MeshKit.new(97)
	for i in 22:
		var x := k.rng.randf_range(-1.8, 1.8)
		var y := k.rng.randf_range(0.2, 2.6) * (1.0 - absf(x) * 0.12)
		var z := k.rng.randf_range(-1.0, 1.0)
		var s := k.rng.randf_range(0.5, 0.95)
		k.blob(MeshKit.xf(Vector3(x, y, z), Vector3(k.rng.randf() * 360.0, k.rng.randf() * 360.0, 0)), Vector3(s * 1.2, s * 0.8, s),
			ROCK_LIGHT.darkened(k.rng.randf_range(0.0, 0.3)), 1, 0.25, true)
	k.blob(MeshKit.xf(Vector3(0, 0.9, 0)), Vector3(2.2, 1.6, 1.3), ROCK.darkened(0.1), 1, 0.2, true)
	k.cyl_between(Vector3(-1.5, 0.3, -1.1), Vector3(1.3, 2.4, -0.7), 0.12, 0.11, 6, TIMBER.darkened(0.1))
	k.cyl_between(Vector3(1.4, 0.2, -1.2), Vector3(-0.4, 2.0, -0.9), 0.11, 0.1, 6, TIMBER.darkened(0.2))
	return k.commit()
