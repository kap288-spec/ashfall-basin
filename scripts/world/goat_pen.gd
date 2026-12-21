class_name GoatPen
extends Node3D
## June's goat paddock behind her gate by the trail: a 12 x 13 m pen of
## weathered posts, a top rail and woven wire that follows the slope of the
## ground, a closed plank gate facing the trail, a lean-to goat shed in a
## back corner, a hay manger, a stock-tank trough and hay bales stacked
## outside. Built in code (MeshKit) like the other buildings; the gate side
## faces -Z. Place it with place_at() before build().
##
## The goats (FarmGoat) ask it where they may go: every spot it gives is
## inside the fence and off the manger and trough.

## Half the pen's width across the front (x) and half its depth (z).
const HALF := Vector2(6.0, 6.5)
const GATE_HALF := 0.8
const POST_GAP := 2.3
const FENCE_H := 1.15
## How far the goats keep inside the fence.
const MARGIN := 0.6
## The shed's footprint (x, z): its back wall against the back fence, open
## toward the gate.
const SHED_MIN := Vector2(-5.9, 4.0)
const SHED_MAX := Vector2(-3.1, 6.35)
## The hay manger along the left fence: centre (x, z) and size (x, z).
const MANGER := Vector2(-5.35, 0.3)
const MANGER_SIZE := Vector2(0.55, 1.8)
## The trough in the front right corner: centre (x, z) and radius.
const TROUGH := Vector2(4.6, -4.7)
const TROUGH_R := 0.5
const WOOD := Color("7a6a54")
const RAIL := Color("8a7a62")
const HAY := Color("c4aa62")
const STRAW := Color("b49a5a")

## Ground height at a world (x, z): the terrain's by default.
var ground_at: Callable
var _rng := RandomNumberGenerator.new()
var _wire_material: StandardMaterial3D


func _init() -> void:
	ground_at = func(x: float, z: float) -> float: return Places.ground(x, z)
	_rng.seed = 7311


## Stands the pen's centre on the ground at `center`, its gate toward
## `facing`.
func place_at(center: Vector3, facing: Vector3) -> void:
	var to := facing - center
	to.y = 0.0
	var basis := Basis.looking_at(to.normalized(), Vector3.UP) if to.length() > 0.1 else Basis.IDENTITY
	global_transform = Transform3D(basis, Vector3(center.x, float(ground_at.call(center.x, center.z)), center.z))


## Builds the fence, gate, shed, manger, trough and bales, with colliders.
func build() -> void:
	var k := MeshKit.new(4407)
	var wire := MeshKit.new(4408)
	var sb := PropKit.body(self, "Fence", "wood")
	var corners: Array[Vector2] = [Vector2(-HALF.x, -HALF.y), Vector2(HALF.x, -HALF.y), Vector2(HALF.x, HALF.y),
		Vector2(-HALF.x, HALF.y)]
	_fence_run(k, wire, sb, corners[0], Vector2(-GATE_HALF, -HALF.y))
	_fence_run(k, wire, sb, Vector2(GATE_HALF, -HALF.y), corners[1])
	for i in range(1, 4):
		_fence_run(k, wire, sb, corners[i], corners[(i + 1) % 4])
	_gate(k, sb)
	_shed(k, sb)
	_manger(k, sb)
	_trough(k, sb)
	_bales(k, sb)
	PropKit.add_mesh(self, k.commit(), "Mesh")
	var wire_mesh := PropKit.add_mesh(self, wire.commit(), "Wire", Transform3D.IDENTITY, false)
	wire_mesh.material_override = _woven_wire()


# --- Where the goats may go -------------------------------------------------------

## A global point in the pen's own (x, z).
func local_xz(p: Vector3) -> Vector2:
	var l := global_transform.affine_inverse() * p
	return Vector2(l.x, l.z)


## The ground point at the pen's own (x, z).
func world_at(xz: Vector2) -> Vector3:
	var p := global_transform * Vector3(xz.x, 0.0, xz.y)
	p.y = float(ground_at.call(p.x, p.z))
	return p


## True if `p` is inside the fence by at least `margin`.
func contains(p: Vector3, margin: float = 0.0) -> bool:
	var l := local_xz(p)
	return absf(l.x) <= HALF.x - margin and absf(l.y) <= HALF.y - margin


## How far `p` is outside the fence (0 inside).
func distance_outside(p: Vector3) -> float:
	var l := local_xz(p)
	var d := Vector2(maxf(absf(l.x) - HALF.x, 0.0), maxf(absf(l.y) - HALF.y, 0.0))
	return d.length()


## The nearest point to `p` that is at least `margin` inside the fence and
## off the manger and the trough.
func clamp_inside(p: Vector3, margin: float = MARGIN) -> Vector3:
	return world_at(_clamp_xz(local_xz(p), margin))


## A random free spot in the pen.
func random_spot() -> Vector3:
	var l := Vector2.ZERO
	for attempt in 16:
		l = Vector2(_rng.randf_range(-HALF.x + MARGIN, HALF.x - MARGIN), _rng.randf_range(-HALF.y + MARGIN, HALF.y - MARGIN))
		if not _blocked(l, 0.4) and not _in_shed(l, 0.3):
			break
	return world_at(_clamp_xz(l, MARGIN))


## A random free spot within `radius` of `p`.
func spot_near(p: Vector3, radius: float) -> Vector3:
	var c := local_xz(p)
	var a := _rng.randf() * TAU
	var r := sqrt(_rng.randf()) * radius
	return world_at(_clamp_xz(c + Vector2(cos(a), sin(a)) * r, MARGIN))


## The spot just inside the fence nearest `p` (Cal at the fence), moved
## `along` metres along the fence so several goats line up side by side.
func fence_spot(p: Vector3, along: float) -> Vector3:
	var l := local_xz(p)
	var inner := HALF - Vector2.ONE * (MARGIN + 0.15)
	var c := Vector2(clampf(l.x, -inner.x, inner.x), clampf(l.y, -inner.y, inner.y))
	# Which side of the fence is nearest: slide along it.
	var to_x := HALF.x - absf(c.x)
	var to_z := HALF.y - absf(c.y)
	if to_x < to_z:
		c = Vector2(signf(c.x if c.x != 0.0 else 1.0) * inner.x, c.y + along)
	else:
		c = Vector2(c.x + along, signf(c.y if c.y != 0.0 else 1.0) * inner.y)
	return world_at(_clamp_xz(c, MARGIN))


## A spot to lie in, inside the shed.
func shed_spot() -> Vector3:
	return world_at(Vector2(_rng.randf_range(SHED_MIN.x + 0.55, SHED_MAX.x - 0.55),
		_rng.randf_range(SHED_MIN.y + 0.6, SHED_MAX.y - 0.6)))


## [where to stand, what to face] to eat hay at the manger.
func manger_spot() -> Array[Vector3]:
	var z := _rng.randf_range(MANGER.y - MANGER_SIZE.y * 0.4, MANGER.y + MANGER_SIZE.y * 0.4)
	return [world_at(Vector2(MANGER.x + MANGER_SIZE.x * 0.5 + 0.55, z)), world_at(Vector2(MANGER.x, z))]


## [where to stand, what to face] to drink at the trough.
func trough_spot() -> Array[Vector3]:
	var a := _rng.randf_range(PI * 0.5, PI * 1.6)
	var dir := Vector2(cos(a), sin(a))
	return [world_at(TROUGH + dir * (TROUGH_R + 0.6)), world_at(TROUGH)]


## Where to head next on the way from `from` to `to`: into the shed only
## through its open front.
func waypoint(from: Vector3, to: Vector3) -> Vector3:
	var a := local_xz(from)
	var b := local_xz(to)
	var door := Vector2((SHED_MIN.x + SHED_MAX.x) * 0.5, SHED_MIN.y - 0.6)
	if _in_shed(b, 0.0) != _in_shed(a, 0.0) and a.distance_to(door) > 0.6 and absf(a.x - door.x) > 0.6:
		return world_at(door)
	return to


func _clamp_xz(l: Vector2, margin: float) -> Vector2:
	var c := Vector2(clampf(l.x, -HALF.x + margin, HALF.x - margin), clampf(l.y, -HALF.y + margin, HALF.y - margin))
	if c.distance_to(TROUGH) < TROUGH_R + 0.45:
		c = TROUGH + (c - TROUGH).normalized() * (TROUGH_R + 0.45) if c != TROUGH else TROUGH + Vector2(-TROUGH_R - 0.45, 0.0)
	var m := Rect2(MANGER - MANGER_SIZE * 0.5, MANGER_SIZE).grow(0.4)
	if m.has_point(c):
		c.x = m.end.x
	return c


func _blocked(l: Vector2, grow: float) -> bool:
	return l.distance_to(TROUGH) < TROUGH_R + grow or Rect2(MANGER - MANGER_SIZE * 0.5, MANGER_SIZE).grow(grow).has_point(l)


func _in_shed(l: Vector2, grow: float) -> bool:
	return Rect2(SHED_MIN, SHED_MAX - SHED_MIN).grow(grow).has_point(l)


# --- Building ---------------------------------------------------------------------

## Ground height at the pen's own (x, z), in the pen's space.
func _y(x: float, z: float) -> float:
	return world_at(Vector2(x, z)).y - global_position.y


## Posts every POST_GAP or less from a to b (x, z), a rail along their tops,
## woven wire between them, and a collider per bay down into the ground.
func _fence_run(k: MeshKit, wire: MeshKit, sb: StaticBody3D, a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	var bays := maxi(1, ceili(length / POST_GAP))
	var tops: Array[Vector3] = []
	var feet: Array[Vector3] = []
	for i in bays + 1:
		var p := a.lerp(b, float(i) / bays)
		var y := _y(p.x, p.y)
		var foot := Vector3(p.x, y, p.y)
		feet.append(foot)
		tops.append(foot + Vector3(0.0, FENCE_H + 0.06, 0.0))
		var lean := Vector3(_rng.randf_range(-2.5, 2.5), _rng.randf_range(0.0, 90.0), _rng.randf_range(-2.5, 2.5))
		k.box(MeshKit.xf(foot + Vector3(0.0, (FENCE_H + 0.1) * 0.5 - 0.05, 0.0), lean), Vector3(0.11, FENCE_H + 0.2, 0.11),
			Rustic.wood(k, WOOD, 0.6))
	for i in bays:
		var f0 := feet[i]
		var f1 := feet[i + 1]
		_board(k, tops[i] + Vector3.DOWN * 0.04, tops[i + 1] + Vector3.DOWN * 0.04, Vector2(0.1, 0.045), Rustic.wood(k, RAIL))
		_board(k, f0 + Vector3.UP * 0.12, f1 + Vector3.UP * 0.12, Vector2(0.14, 0.035), Rustic.wood(k, RAIL, 0.2))
		var lo := 0.16
		var hi := FENCE_H - 0.07
		wire.quad_facing(f0 + Vector3.UP * lo, f1 + Vector3.UP * lo, f1 + Vector3.UP * hi, f0 + Vector3.UP * hi,
			Color.WHITE, (f1 - f0).cross(Vector3.UP))
		var mid := (f0 + f1) * 0.5
		var dir := f1 - f0
		dir.y = 0.0
		var bottom := minf(f0.y, f1.y) - 0.5
		var top := maxf(f0.y, f1.y) + FENCE_H + 0.1
		var basis := Basis(Vector3.UP, atan2(-dir.z, dir.x))
		PropKit.box(sb, Transform3D(basis, Vector3(mid.x, (bottom + top) * 0.5, mid.z)), Vector3(dir.length() + 0.11, top - bottom, 0.14))


## A sawn board from a to b, `size` = (height, thickness), its face upright.
func _board(k: MeshKit, a: Vector3, b: Vector3, size: Vector2, color: Color) -> void:
	var along := (b - a)
	var x := along.normalized()
	var z := x.cross(Vector3.UP).normalized()
	var y := z.cross(x).normalized()
	k.box(Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(along.length() + 0.02, size.x, size.y), color)


## A closed plank gate between the gate posts, braced, with strap hinges and
## a chain latch.
func _gate(k: MeshKit, sb: StaticBody3D) -> void:
	var z := -HALF.y
	var y0 := _y(-GATE_HALF, z)
	var y1 := _y(GATE_HALF, z)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * (GATE_HALF + 0.07), _y(side * GATE_HALF, z), z)
		k.cyl(MeshKit.xf(foot + Vector3.DOWN * 0.1), 0.085, 0.075, FENCE_H + 0.4, 8, Rustic.wood(k, Color("6a5a46"), 0.5))
		k.cyl(MeshKit.xf(foot + Vector3(0.0, FENCE_H + 0.3, 0.0)), 0.075, 0.0, 0.08, 8, Rustic.DARK_WOOD)
	var base := minf(y0, y1) + 0.1
	var w := GATE_HALF * 2.0 - 0.06
	var t := Transform3D(Basis.IDENTITY, Vector3(0.0, base, z))
	var color := Color("9a8a70")
	for h: float in [0.08, 0.5, 0.98]:
		Rustic.board(k, t * MeshKit.xf(Vector3(0.0, h, 0.0)), Vector3(w, 0.11, 0.04), color, h)
	for x: float in [-w * 0.5 + 0.05, w * 0.5 - 0.05]:
		Rustic.board(k, t * MeshKit.xf(Vector3(x, 0.53, 0.03)), Vector3(0.09, 1.04, 0.035), color, 0.5)
	var brace := atan2(0.9, w - 0.1)
	Rustic.board(k, t * MeshKit.xf(Vector3(0.0, 0.53, 0.035), Vector3(0.0, 0.0, rad_to_deg(brace))),
		Vector3(sqrt(0.81 + (w - 0.1) * (w - 0.1)), 0.1, 0.03), color, 0.5)
	for h: float in [0.08, 0.98]:
		k.box(t * MeshKit.xf(Vector3(-w * 0.5 + 0.12, h, -0.03)), Vector3(0.26, 0.04, 0.01), Rustic.IRON)
	var latch := t * Vector3(w * 0.5, 0.78, -0.03)
	for i in 5:
		k.box(MeshKit.xf(latch + Vector3(0.04 + i * 0.03, -i * 0.012, 0.0), Vector3(0.0, 0.0, 90.0 * (i % 2))),
			Vector3(0.03, 0.012, 0.012), Rustic.IRON.lightened(0.15))
	PropKit.box(sb, Transform3D(Basis.IDENTITY, Vector3(0.0, (base + maxf(y0, y1) + FENCE_H) * 0.5 - 0.25, z)),
		Vector3(GATE_HALF * 2.0 + 0.1, maxf(y0, y1) + FENCE_H - base + 0.6, 0.14))


## A lean-to goat shed of grey planks under a rusty tin roof, open toward the
## gate, with straw bedding.
func _shed(k: MeshKit, sb: StaticBody3D) -> void:
	var c00 := _y(SHED_MIN.x, SHED_MIN.y)
	var c10 := _y(SHED_MAX.x, SHED_MIN.y)
	var c01 := _y(SHED_MIN.x, SHED_MAX.y)
	var c11 := _y(SHED_MAX.x, SHED_MAX.y)
	var floor_y := maxf(maxf(c00, c10), maxf(c01, c11))
	var low := minf(minf(c00, c10), minf(c01, c11)) - 0.3
	var front_h := floor_y + 1.65
	var back_h := floor_y + 1.3
	var plank := Color("8a8070")
	var depth := SHED_MAX.y - SHED_MIN.y
	var width := SHED_MAX.x - SHED_MIN.x
	# Back wall and the two side walls, vertical planks.
	var x := SHED_MIN.x + 0.08
	while x < SHED_MAX.x - 0.05:
		var top := back_h - 0.02
		k.box_span(Transform3D.IDENTITY, Vector3(x - 0.075, low, SHED_MAX.y - 0.05), Vector3(x + 0.075, top, SHED_MAX.y), Rustic.wood(k, plank, 0.5))
		x += 0.16
	for side_x: float in [SHED_MIN.x + 0.03, SHED_MAX.x - 0.03]:
		var z := SHED_MIN.y + 0.08
		while z < SHED_MAX.y - 0.05:
			var top := lerpf(front_h, back_h, (z - SHED_MIN.y) / depth) - 0.03
			k.box_span(Transform3D.IDENTITY, Vector3(side_x - 0.025, low, z - 0.075), Vector3(side_x + 0.025, top, z + 0.075), Rustic.wood(k, plank, 0.5))
			z += 0.16
	# Corner posts and the beam over the open front.
	for p: Vector2 in [Vector2(SHED_MIN.x, SHED_MIN.y), Vector2(SHED_MAX.x, SHED_MIN.y), Vector2(SHED_MIN.x, SHED_MAX.y), Vector2(SHED_MAX.x, SHED_MAX.y)]:
		var top := front_h if p.y < (SHED_MIN.y + SHED_MAX.y) * 0.5 else back_h
		k.box_span(Transform3D.IDENTITY, Vector3(p.x - 0.06, low, p.y - 0.06), Vector3(p.x + 0.06, top, p.y + 0.06), Rustic.wood(k, Rustic.BROWN))
	_board(k, Vector3(SHED_MIN.x - 0.05, front_h - 0.06, SHED_MIN.y), Vector3(SHED_MAX.x + 0.05, front_h - 0.06, SHED_MIN.y), Vector2(0.14, 0.06), Rustic.wood(k, Rustic.BROWN))
	# The tin roof, sloping down to the back, overhanging all round.
	var rise := atan2(front_h - back_h, depth)
	var roof := Transform3D(Basis(Vector3.RIGHT, -rise), Vector3(SHED_MIN.x - 0.25, front_h, SHED_MIN.y - 0.35))
	Rustic.tin_plane(k, roof, width + 0.5, depth + 0.6, Color("7c7a74"), 0.03)
	# Straw bedding.
	for i in 9:
		var p := Vector2(_rng.randf_range(SHED_MIN.x + 0.4, SHED_MAX.x - 0.4), _rng.randf_range(SHED_MIN.y + 0.3, SHED_MAX.y - 0.4))
		k.blob(MeshKit.xf(Vector3(p.x, _y(p.x, p.y), p.y), Vector3(0.0, _rng.randf() * 180.0, 0.0)),
			Vector3(_rng.randf_range(0.35, 0.6), 0.07, _rng.randf_range(0.3, 0.5)), STRAW.darkened(_rng.randf_range(0.0, 0.2)), 1, 0.3, false, 0.0)
	var walls: Array[Array] = [
		[Vector3(SHED_MIN.x - 0.06, low, SHED_MAX.y - 0.08), Vector3(SHED_MAX.x + 0.06, back_h, SHED_MAX.y + 0.02)],
		[Vector3(SHED_MIN.x - 0.06, low, SHED_MIN.y - 0.06), Vector3(SHED_MIN.x + 0.08, front_h, SHED_MAX.y)],
		[Vector3(SHED_MAX.x - 0.08, low, SHED_MIN.y - 0.06), Vector3(SHED_MAX.x + 0.06, front_h, SHED_MAX.y)],
	]
	for span: Array in walls:
		PropKit.box_span(sb, span[0], span[1])


## A slatted wooden hay manger on short legs, heaped with hay.
func _manger(k: MeshKit, sb: StaticBody3D) -> void:
	var y := _y(MANGER.x, MANGER.y)
	var lo := Vector3(MANGER.x - MANGER_SIZE.x * 0.5, y, MANGER.y - MANGER_SIZE.y * 0.5)
	var hi := Vector3(MANGER.x + MANGER_SIZE.x * 0.5, y + 0.55, MANGER.y + MANGER_SIZE.y * 0.5)
	var wood := Color("7a6650")
	for cx: float in [lo.x, hi.x]:
		for cz: float in [lo.z, hi.z]:
			k.box_span(Transform3D.IDENTITY, Vector3(cx - 0.04, y - 0.2, cz - 0.04), Vector3(cx + 0.04, hi.y, cz + 0.04), Rustic.wood(k, wood, 0.3))
	k.box_span(Transform3D.IDENTITY, Vector3(lo.x, y + 0.18, lo.z), Vector3(hi.x, y + 0.22, hi.z), Rustic.wood(k, wood, 0.3))
	for cz: float in [lo.z, hi.z]:
		k.box_span(Transform3D.IDENTITY, Vector3(lo.x, y + 0.2, cz - 0.02), Vector3(hi.x, hi.y, cz + 0.02), Rustic.wood(k, wood, 0.4))
	for cx: float in [lo.x, hi.x]:
		var z := lo.z + 0.12
		while z < hi.z - 0.05:
			k.box_span(Transform3D.IDENTITY, Vector3(cx - 0.02, y + 0.2, z - 0.025), Vector3(cx + 0.02, hi.y, z + 0.025), Rustic.wood(k, wood, 0.4))
			z += 0.15
		k.box_span(Transform3D.IDENTITY, Vector3(cx - 0.025, hi.y - 0.05, lo.z), Vector3(cx + 0.025, hi.y, hi.z), Rustic.wood(k, wood, 0.5))
	k.blob(MeshKit.xf(Vector3(MANGER.x, y + 0.48, MANGER.y)), Vector3(MANGER_SIZE.x * 0.5, 0.2, MANGER_SIZE.y * 0.48), HAY, 2, 0.25)
	for i in 14:
		var p := Vector3(_rng.randf_range(lo.x - 0.5, hi.x + 0.7), 0.0, _rng.randf_range(lo.z - 0.3, hi.z + 0.3))
		p.y = _y(p.x, p.z) + 0.01
		k.box(MeshKit.xf(p, Vector3(0.0, _rng.randf() * 180.0, 0.0)), Vector3(_rng.randf_range(0.15, 0.35), 0.01, 0.015), HAY.darkened(_rng.randf_range(0.0, 0.25)))
	PropKit.box_span(sb, Vector3(lo.x, y - 0.3, lo.z), hi)


## A round galvanised stock tank with water in it.
func _trough(k: MeshKit, sb: StaticBody3D) -> void:
	var y := _y(TROUGH.x, TROUGH.y)
	var base := Vector3(TROUGH.x, y - 0.08, TROUGH.y)
	k.cyl(MeshKit.xf(base), TROUGH_R, TROUGH_R + 0.02, 0.42, 16, Color("8c9290"), false, true)
	k.band(MeshKit.xf(base + Vector3(0.0, 0.42, 0.0)), TROUGH_R + 0.025, 0.03, 16, Color("9aa09c"))
	for h: float in [0.12, 0.27]:
		k.band(MeshKit.xf(base + Vector3(0.0, h, 0.0)), TROUGH_R + 0.012, 0.015, 16, Color("7a807e"))
	k.cyl(MeshKit.xf(base + Vector3(0.0, 0.34, 0.0)), TROUGH_R - 0.01, TROUGH_R - 0.01, 0.01, 16, Color("2e3a3c"))
	PropKit.cylinder(sb, base, TROUGH_R + 0.03, 0.45)


## Square hay bales stacked outside the fence by the shed.
func _bales(k: MeshKit, sb: StaticBody3D) -> void:
	var spots: Array[Vector3] = [Vector3(-HALF.x - 0.75, 0.0, 4.6), Vector3(-HALF.x - 0.75, 0.0, 5.55),
		Vector3(-HALF.x - 0.75, 0.4, 5.05), Vector3(-HALF.x - 1.55, 0.0, 4.9)]
	var ground := _y(-HALF.x - 1.0, 5.0)
	for i in spots.size():
		var p := spots[i]
		var yaw := _rng.randf_range(-6.0, 6.0) + (90.0 if i == 3 else 0.0)
		var t := MeshKit.xf(Vector3(p.x, ground + p.y + 0.2, p.z), Vector3(0.0, yaw, 0.0))
		var color := HAY.darkened(_rng.randf_range(0.05, 0.2)).lerp(Rustic.SILVER, 0.15 if i != 2 else 0.0)
		k.box(t, Vector3(0.48, 0.4, 0.92), color)
		for tie: float in [-0.22, 0.22]:
			k.box(t * MeshKit.xf(Vector3(0.0, 0.0, tie)), Vector3(0.49, 0.41, 0.015), Color("6a5a3a"))
	PropKit.box_span(sb, Vector3(-HALF.x - 1.85, ground - 0.3, 4.1), Vector3(-HALF.x - 0.45, ground + 0.85, 6.05))


## Woven wire: a square mesh of galvanised wire, mapped in world space (the
## fence quads carry no UVs), see-through between the wires.
func _woven_wire() -> StandardMaterial3D:
	if _wire_material:
		return _wire_material
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var on := x % 16 == 0 or y % 11 == 0
			img.set_pixel(x, y, Color(0.6, 0.62, 0.6, 1.0) if on else Color(0, 0, 0, 0))
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.2
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(3.2, 3.2, 3.2)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_wire_material = mat
	return mat
