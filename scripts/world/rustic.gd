class_name Rustic
extends RefCounted
## Weathered, hand-built pieces shared by the cabins, camps and the mine:
## round logs with checked ends, chinking, sagging shake and tin roofs with
## moss and needle litter, windows with dirty and cracked panes, strap-hinged
## plank doors, stone piers, stovepipes, rain barrels, woodpiles of split
## logs, an axe in its block, tools, traps, hides, peeling signs, cobwebs and
## scratch marks. Every helper draws into a MeshKit.

const SILVER := Color("8e897e")
const BROWN := Color("6a5642")
const DARK_WOOD := Color("443a30")
const ROT := Color("2c2a22")
const MOSS := Color("4a5a2c")
const MOSS_LIGHT := Color("66703a")
const NEEDLES := Color("7a5634")
const RUST := Color("74391f")
const RUST_LIGHT := Color("9c5a32")
const IRON := Color("2a2826")
const CHINK := Color("8e887c")
const END_GRAIN := Color("a68e6a")
const STONE := Color("77736a")
const GLASS_DIRTY := Color("56625e")
const BONE := Color("d2c6aa")


## Weathered wood: `base` bleached part-way to silver at random, darker low
## down where rain splashes back off the ground (`y` = height above it).
static func wood(k: MeshKit, base: Color, y: float = 2.0) -> Color:
	var c := base.lerp(SILVER, k.rng.randf_range(0.15, 0.7))
	c = c.darkened(k.rng.randf_range(0.0, 0.14))
	if y < 0.9:
		c = c.darkened((0.9 - y) * 0.35)
	return c


# --- Logs and boards ---------------------------------------------------------

## A round log from a to b with checked end grain at both ends.
static func round_log(k: MeshKit, a: Vector3, b: Vector3, r: float, color: Color, ends: bool = true) -> void:
	k.cyl_between(a, b, r, r * k.rng.randf_range(0.9, 1.0), 9, color, false, true)
	if not ends:
		return
	var dir := (b - a).normalized()
	log_end(k, a, -dir, r)
	log_end(k, b, dir, r)


## A round log from a to b that is weathered `outer` outside and keeps a
## warmer `inner` tone on the side facing `inward` (a cabin's interior). The
## inner tone drifts along the log, and `shade` (point -> darkening, 0 to 1)
## adds soot and grime where it says.
static func two_tone_log(k: MeshKit, a: Vector3, b: Vector3, r: float, outer: Color, inner: Color,
		inward: Vector3, shade: Callable) -> void:
	var length := a.distance_to(b)
	if length < 0.0001:
		return
	var frame := MeshKit.along(a, b)
	var steps := maxi(1, ceili(length / 0.75))
	var r1 := r * k.rng.randf_range(0.9, 1.0)
	var out_c := k.vary(outer)
	var rings: Array[Array] = []
	for j in steps + 1:
		var f := float(j) / steps
		var tone := inner.darkened(k.rng.randf_range(0.0, 0.18)).lightened(k.rng.randf_range(0.0, 0.06))
		rings.append(_log_ring(frame, f * length, lerpf(r, r1, f), out_c, tone, inward, shade))
	for j in steps:
		var lo: Array = rings[j]
		var hi: Array = rings[j + 1]
		for i in LOG_SIDES:
			var i1 := (i + 1) % LOG_SIDES
			k.tri_n(lo[0][i], lo[0][i1], hi[0][i1], lo[1][i], lo[1][i1], hi[1][i1], lo[2][i], lo[2][i1], hi[2][i1])
			k.tri_n(lo[0][i], hi[0][i1], hi[0][i], lo[1][i], hi[1][i1], hi[1][i], lo[2][i], hi[2][i1], hi[2][i])
	var dir := (b - a) / length
	log_end(k, a, -dir, r)
	log_end(k, b, dir, r1)


const LOG_SIDES := 9


## One ring of a two-tone log at `h` along `frame`'s +Y: [points, normals,
## colors], blending from outer to inner as the surface turns inward.
static func _log_ring(frame: Transform3D, h: float, r: float, outer: Color, inner: Color,
		inward: Vector3, shade: Callable) -> Array:
	var pts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in LOG_SIDES:
		var ang := TAU * i / LOG_SIDES
		var d := Vector3(cos(ang), 0, sin(ang))
		var p := frame * (d * r + Vector3(0, h, 0))
		var n := (frame.basis * d).normalized()
		var w := smoothstep(-0.3, 0.35, n.dot(inward))
		var c := inner.darkened(clampf(shade.call(p), 0.0, 0.85))
		pts.append(p)
		normals.append(n)
		colors.append(outer.lerp(c, w))
	return [pts, normals, colors]


## The cut end of a log at p facing `out`: pale rings and a dark check.
static func log_end(k: MeshKit, p: Vector3, out: Vector3, r: float) -> void:
	var grain := k.vary(END_GRAIN, 0.12).darkened(k.rng.randf_range(0.0, 0.25))
	var face := MeshKit.along(p, p + out)
	k.flat(face * MeshKit.xf(Vector3(0, 0.004, 0)), _ring(r * 0.93, 9), grain)
	k.flat(face * MeshKit.xf(Vector3(0, 0.007, 0)), _ring(r * 0.5, 7), grain.darkened(0.18))
	var ang := k.rng.randf() * TAU
	var check := PackedVector2Array([Vector2(-0.007, 0), Vector2(0.007, 0), Vector2(0.002, r * 0.85), Vector2(-0.002, r * 0.85)])
	k.flat(face * MeshKit.xf(Vector3(0, 0.009, 0), Vector3(0, rad_to_deg(ang), 0)), check, ROT)


## A regular polygon of `sides` and radius r in the XZ plane.
static func _ring(r: float, sides: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		var a := TAU * i / sides
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


## A board (plank) as a box with weathered color, slightly warped.
static func board(k: MeshKit, t: Transform3D, size: Vector3, base: Color, y: float = 2.0) -> void:
	var warp := MeshKit.xf(Vector3.ZERO, Vector3(k.rng.randf_range(-1.2, 1.2), 0, k.rng.randf_range(-0.8, 0.8)))
	k.box(t * warp, size, wood(k, base, y))


## Nail heads in a row (rusty dots) on a face at t, facing local -Z.
static func nails(k: MeshKit, t: Transform3D, points: PackedVector3Array) -> void:
	for p: Vector3 in points:
		k.box(t * MeshKit.xf(p), Vector3(0.012, 0.012, 0.012), RUST.darkened(0.2))


# --- Roofs -------------------------------------------------------------------

## Height of a sagging roof plane at fractions (u across, v along).
static func sag(u: float, v: float, amount: float) -> float:
	return -amount * sin(PI * v) * (0.35 + 0.65 * sin(PI * clampf(u, 0.0, 1.0)))


## Wooden shakes on one roof plane. `t`'s origin is the eave corner, +X runs
## up the slope (`span` long), +Z along the eave (`depth`), +Y out of the
## roof. Rows overlap, sag a little in the middle, and some shakes are gone.
static func shake_plane(k: MeshKit, t: Transform3D, span: float, depth: float, base: Color, sag_m: float, missing: float) -> void:
	var exposure := 0.27
	var rows := ceili(span / exposure)
	for i in rows:
		var u := i * exposure
		var v := 0.0
		while v < depth:
			var w := k.rng.randf_range(0.17, 0.33)
			if k.rng.randf() >= missing:
				var vm := minf(v + w * 0.5, depth - 0.01)
				var lift := sag(minf(u + 0.2, span - 0.17) / span, vm / depth, sag_m)
				var p := Vector3(minf(u + 0.2, span - 0.17), 0.03 + lift + (rows - i) * 0.0005, vm)
				var tilt := Vector3(0, k.rng.randf_range(-3.0, 3.0), -6.0 + k.rng.randf_range(-2.5, 2.5))
				k.box(t * MeshKit.xf(p, tilt), Vector3(0.42, 0.022, w - 0.012), wood(k, base))
			v += w
	_roof_litter(k, t, span, depth, sag_m)


## Moss cushions and fallen needles on a roof plane (frame as shake_plane).
static func _roof_litter(k: MeshKit, t: Transform3D, span: float, depth: float, sag_m: float) -> void:
	for i in int(depth * 2.2):
		var u := k.rng.randf_range(0.0, span) * (k.rng.randf() * 0.5 + 0.5)
		var v := k.rng.randf_range(0.2, depth - 0.2)
		var r := k.rng.randf_range(0.12, 0.38)
		var p := Vector3(u, 0.05 + sag(u / span, v / depth, sag_m), v)
		var c := MOSS if k.rng.randf() < 0.6 else MOSS_LIGHT
		k.blob(t * MeshKit.xf(p), Vector3(r * 0.9, 0.035, r), c.darkened(k.rng.randf_range(0.0, 0.2)), 1, 0.3, true)
	for i in int(depth * 3.0):
		var u := k.rng.randf_range(0.0, span)
		var v := k.rng.randf_range(0.1, depth - 0.1)
		var p := Vector3(u, 0.058 + sag(u / span, v / depth, sag_m), v)
		k.flat(t * MeshKit.xf(p, Vector3(0, k.rng.randf() * 360.0, 0)), k.splotch(k.rng.randf_range(0.08, 0.22), 7, 0.5),
			NEEDLES.darkened(k.rng.randf_range(0.0, 0.25)))


## Corrugated tin on one roof plane (frame as shake_plane): sheets with ribs,
## rust streaks running downhill, and one sheet lifting at its corner.
static func tin_plane(k: MeshKit, t: Transform3D, span: float, depth: float, paint: Color, sag_m: float) -> void:
	var sheet_w := 0.76
	var sheets := ceili(depth / sheet_w)
	for s in sheets:
		var v0 := s * sheet_w
		var lifted := s == sheets / 3
		var col := paint.lerp(RUST, k.rng.randf_range(0.1, 0.45))
		for seg in 4:
			var u0 := span * seg / 4.0
			var u1 := span * (seg + 1) / 4.0
			var vm := minf(v0 + sheet_w * 0.5, depth)
			var y0 := 0.03 + sag(u0 / span, vm / depth, sag_m)
			var y1 := 0.03 + sag(u1 / span, vm / depth, sag_m)
			if lifted and seg == 0:
				y0 += 0.12
			var a := Vector3(u0 - 0.05, y0, vm)
			var b := Vector3(u1 + 0.05, y1, vm)
			var mid := t * ((a + b) * 0.5)
			var dir := (t.basis * (b - a)).normalized()
			var up := t.basis.y.normalized()
			var across := t.basis.z.normalized()
			var basis := Basis(dir, up.slide(dir).normalized(), across)
			k.box(Transform3D(basis, mid), Vector3(a.distance_to(b), 0.012, sheet_w - 0.02), col.darkened(seg * 0.02))
			for r in 5:
				var off := (r - 2) * sheet_w / 5.0
				k.box(Transform3D(basis, mid + basis.y * 0.012 + across * off), Vector3(a.distance_to(b), 0.016, 0.03),
					col.lerp(RUST_LIGHT, 0.35 if (r + seg + s) % 4 == 0 else 0.0).darkened(0.06))
	for i in int(depth * 0.9):
		var v := k.rng.randf_range(0.2, depth - 0.2)
		var u := k.rng.randf_range(0.0, span * 0.5)
		var p := Vector3(u + 0.4, 0.06 + sag(u / span, v / depth, sag_m), v)
		k.box(t * MeshKit.xf(p), Vector3(k.rng.randf_range(0.5, 1.4), 0.005, k.rng.randf_range(0.04, 0.12)), RUST_LIGHT.darkened(k.rng.randf_range(0.0, 0.3)))
	for i in int(depth * 1.2):
		var u := k.rng.randf_range(0.0, span)
		var v := k.rng.randf_range(0.1, depth - 0.1)
		k.flat(t * MeshKit.xf(Vector3(u, 0.07 + sag(u / span, v / depth, sag_m), v)), k.splotch(k.rng.randf_range(0.06, 0.2), 7, 0.5), NEEDLES)


# --- Openings ----------------------------------------------------------------

## A window in a wall. `t` sits at the opening's bottom centre in the wall's
## middle plane with +Z pointing outdoors. Frame, casing, sloped sill, a
## mullion cross, dirty panes; `broken` knocks one pane out and leaves
## shards, `cracked` scores another, `clear` makes the panes see-through.
## Without `glazed` only the frame is built (sashes that slide are separate
## nodes: BuildingsCabins); the random stream is used up all the same, so
## the rest of the building comes out as it would with glass.
static func window(k: MeshKit, t: Transform3D, half: float, height: float, depth: float, frame: Color,
		broken: bool = false, cracked: bool = true, clear: bool = false, glazed: bool = true) -> void:
	var fc := wood(k, frame)
	k.box(t * MeshKit.xf(Vector3(-half - 0.05, height * 0.5, 0)), Vector3(0.1, height + 0.2, depth), fc)
	k.box(t * MeshKit.xf(Vector3(half + 0.05, height * 0.5, 0)), Vector3(0.1, height + 0.2, depth), fc)
	k.box(t * MeshKit.xf(Vector3(0, height + 0.05, 0)), Vector3(half * 2 + 0.2, 0.1, depth), fc)
	k.box(t * MeshKit.xf(Vector3(0, -0.04, 0.04), Vector3(-7, 0, 0)), Vector3(half * 2 + 0.34, 0.06, depth + 0.16), wood(k, frame).darkened(0.1))
	k.box(t * MeshKit.xf(Vector3(0, height + 0.13, depth * 0.5 + 0.02)), Vector3(half * 2 + 0.4, 0.08, 0.05), fc.darkened(0.05))
	for side: float in [-1.0, 1.0]:
		k.box(t * MeshKit.xf(Vector3(side * (half + 0.12), height * 0.5, depth * 0.5 + 0.015)), Vector3(0.1, height + 0.16, 0.03), fc.darkened(0.08))
	var sash := fc.darkened(0.2)
	if glazed:
		k.box(t * MeshKit.xf(Vector3(0, height * 0.5, 0)), Vector3(0.04, height, 0.05), sash)
		k.box(t * MeshKit.xf(Vector3(0, height * 0.52, 0)), Vector3(half * 2, 0.04, 0.05), sash)
	var panes := [[-1.0, 0.0], [1.0, 0.0], [-1.0, 1.0], [1.0, 1.0]]
	for i in panes.size():
		var px: float = panes[i][0]
		var py: float = panes[i][1]
		var x0 := 0.02 if px > 0.0 else -half
		var x1 := half if px > 0.0 else -0.02
		var y0 := (height * 0.52 + 0.02) if py > 0.0 else 0.0
		var y1 := height if py > 0.0 else height * 0.52 - 0.02
		if broken and i == 2:
			if glazed:
				_broken_pane(k, t, x0, x1, y0, y1)
			continue
		var c := GLASS_DIRTY.lerp(Color("7a8478"), k.rng.randf_range(0.0, 0.5)).darkened(k.rng.randf_range(0.0, 0.2))
		if clear:
			c = Color(c.darkened(0.2), 0.2)
		if glazed:
			k.use(MeshKit.CLEAR if clear else MeshKit.CLOTH)
			k.quad_facing(t * Vector3(x0, y0, 0), t * Vector3(x1, y0, 0), t * Vector3(x1, y1, 0), t * Vector3(x0, y1, 0), c, t.basis.z)
			k.use(MeshKit.SOLID)
		if cracked and i == 1:
			for j in 3:
				var a := Vector3(lerpf(x0, x1, 0.3), lerpf(y0, y1, 0.6), 0.004)
				var ang := k.rng.randf() * TAU
				var b := a + Vector3(cos(ang), sin(ang), 0) * k.rng.randf_range(0.08, 0.2)
				if glazed:
					k.cyl_between(t * a, t * b, 0.003, 0.002, 3, Color("c8ccc4"), false, false)


static func _broken_pane(k: MeshKit, t: Transform3D, x0: float, x1: float, y0: float, y1: float) -> void:
	k.use(MeshKit.CLOTH)
	var c := GLASS_DIRTY
	k.tri_facing(t * Vector3(x0, y0, 0), t * Vector3(x1, y0, 0), t * Vector3(lerpf(x0, x1, 0.35), lerpf(y0, y1, 0.45), 0), c, t.basis.z)
	k.tri_facing(t * Vector3(x1, y1, 0), t * Vector3(x1, lerpf(y0, y1, 0.5), 0), t * Vector3(lerpf(x0, x1, 0.7), y1, 0), c, t.basis.z)
	k.use(MeshKit.SOLID)


## One sash of a double-hung window, `half` wide either side of its middle
## and `tall` high: stiles, rails and a muntin in the darkened `frame` color
## round two see-through panes (which cast no shadow, so sunlight through
## the window prints the frame on the floor). Origin at the bottom middle,
## glass in z = 0, outdoors +Z. The `lower` (inner) sash has a deeper
## bottom rail with an iron lift, and the brass sash lock on top of its
## meeting rail; the upper sash has the lock's keeper.
static func sash(k: MeshKit, half: float, tall: float, frame: Color, lower: bool) -> void:
	var c := frame.darkened(0.2)
	var d := 0.035
	var stile := 0.045
	var bottom := 0.07 if lower else 0.04
	var top := 0.04 if lower else 0.05
	var t := Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		k.box_span(t, Vector3(minf(side * half, side * (half - stile)), 0.0, -d * 0.5),
			Vector3(maxf(side * half, side * (half - stile)), tall, d * 0.5), c)
	k.box_span(t, Vector3(-half + stile, 0.0, -d * 0.5), Vector3(half - stile, bottom, d * 0.5), c)
	k.box_span(t, Vector3(-half + stile, tall - top, -d * 0.5), Vector3(half - stile, tall, d * 0.5), c)
	k.box_span(t, Vector3(-0.012, bottom, -d * 0.35), Vector3(0.012, tall - top, d * 0.35), c)
	var glass := Color(GLASS_DIRTY.lerp(Color("7a8478"), 0.25).darkened(0.28), 0.2)
	k.use(MeshKit.CLEAR)
	for side: float in [-1.0, 1.0]:
		var x0 := -half + stile if side < 0.0 else 0.012
		var x1 := -0.012 if side < 0.0 else half - stile
		k.quad_facing(Vector3(x0, bottom, 0), Vector3(x1, bottom, 0), Vector3(x1, tall - top, 0), Vector3(x0, tall - top, 0),
			glass, Vector3.BACK)
	k.use(MeshKit.SOLID)
	var brass := Color("a08a52")
	if lower:
		k.box(MeshKit.xf(Vector3(0.0, 0.035, -d * 0.5 - 0.008)), Vector3(0.07, 0.014, 0.016), IRON)
		k.cyl(MeshKit.xf(Vector3(0.0, tall, -0.004)), 0.02, 0.02, 0.008, 10, brass)
		k.box(MeshKit.xf(Vector3(0.012, tall + 0.014, -0.004)), Vector3(0.008, 0.012, 0.03), brass.darkened(0.2))
	else:
		k.box(MeshKit.xf(Vector3(0.0, 0.006, -d * 0.5 - 0.006)), Vector3(0.05, 0.012, 0.012), brass.darkened(0.1))


## A plank door hinged at t's origin, opening along +X, outside face +Z:
## weathered boards, a Z brace inside, long iron strap hinges with rivets,
## a thumb latch and a pull.
static func plank_door(k: MeshKit, t: Transform3D, width: float, height: float, base: Color) -> void:
	var planks := 5
	for i in planks:
		var x := (i + 0.5) * width / planks
		board(k, t * MeshKit.xf(Vector3(x, height * 0.5, 0)), Vector3(width / planks - 0.012, height - 0.03, 0.045), base, 0.4)
	var brace := wood(k, base).darkened(0.12)
	for y: float in [0.28, height - 0.3]:
		k.box(t * MeshKit.xf(Vector3(width * 0.5, y, -0.04)), Vector3(width - 0.08, 0.13, 0.035), brace)
	var length := Vector2(width - 0.2, height - 0.58).length()
	var angle := rad_to_deg(atan2(height - 0.58, width - 0.2))
	k.box(t * MeshKit.xf(Vector3(width * 0.5, height * 0.5, -0.04), Vector3(0, 0, angle)), Vector3(length, 0.11, 0.03), brace)
	for y: float in [0.28, height - 0.3]:
		k.box(t * MeshKit.xf(Vector3(width * 0.36, y, 0.026)), Vector3(width * 0.72, 0.05, 0.008), IRON)
		k.cyl_between(t * Vector3(0, y - 0.05, 0.02), t * Vector3(0, y + 0.05, 0.02), 0.018, 0.018, 6, IRON)
		for j in 4:
			k.box(t * MeshKit.xf(Vector3(0.08 + j * width * 0.18, y, 0.032)), Vector3(0.014, 0.014, 0.01), RUST)
	k.box(t * MeshKit.xf(Vector3(width - 0.1, 1.05, 0.03)), Vector3(0.025, 0.2, 0.012), IRON)
	k.cyl_between(t * Vector3(width - 0.1, 0.98, 0.035), t * Vector3(width - 0.1, 0.98, 0.08), 0.015, 0.015, 5, IRON)
	k.cyl_between(t * Vector3(width - 0.1, 1.12, 0.035), t * Vector3(width - 0.1, 1.12, 0.08), 0.015, 0.015, 5, IRON)
	k.cyl_between(t * Vector3(width - 0.1, 0.98, 0.08), t * Vector3(width - 0.1, 1.12, 0.08), 0.013, 0.013, 5, IRON)
	k.flat(t * MeshKit.xf(Vector3(width * 0.5, 0.25, 0.026), Vector3(90, 0, 0)), k.splotch(0.22, 8), ROT)


# --- Footings, stoves and water ----------------------------------------------

## A pier of two or three stacked flat stones from the ground up to `top`.
static func stone_pier(k: MeshKit, base: Vector3, top: float) -> void:
	var y := base.y - 0.2
	var n := 0
	while y < top - 0.03 and n < 4:
		var h := minf(k.rng.randf_range(0.13, 0.22), top - y)
		var r := k.rng.randf_range(0.2, 0.28) * (1.0 - n * 0.1)
		var off := Vector3(k.rng.randf_range(-0.03, 0.03), 0, k.rng.randf_range(-0.03, 0.03))
		k.blob(MeshKit.xf(base + off + Vector3(0, y - base.y + h * 0.5, 0), Vector3(0, k.rng.randf() * 360.0, 0)),
			Vector3(r * 1.15, h * 0.6, r), STONE.darkened(k.rng.randf_range(0.0, 0.25)), 0, 0.15, true)
		y += h * 0.92
		n += 1
	k.blob(MeshKit.xf(base + Vector3(0.05, 0.02, 0.0)), Vector3(0.24, 0.05, 0.2), MOSS.darkened(0.1), 0, 0.3, true)


## A stovepipe of `height` from base, a band at each joint and a conical
## rain cap on three legs; `crook` bends it at the joints (meters of jog).
static func stovepipe(k: MeshKit, base: Vector3, height: float, crook: float = 0.0) -> Vector3:
	var segments := 3
	var p := base
	var color := Color("3e3a36")
	for i in segments:
		var jog := Vector3(k.rng.randf_range(-crook, crook), 0, k.rng.randf_range(-crook, crook)) if i > 0 else Vector3.ZERO
		var q := p + jog + Vector3(0, height / segments, 0)
		k.cyl_between(p, q, 0.075, 0.075, 10, color.lerp(RUST, k.rng.randf_range(0.1, 0.5)), false)
		k.cyl_between(p - Vector3(0, 0.02, 0), p + Vector3(0, 0.03, 0), 0.085, 0.085, 10, IRON, false)
		p = q
	for i in 3:
		var a := TAU * i / 3.0
		k.cyl_between(p + Vector3(cos(a), 0, sin(a)) * 0.07, p + Vector3(cos(a), 0, sin(a)) * 0.07 + Vector3(0, 0.1, 0), 0.008, 0.008, 3, IRON, false)
	k.cyl(MeshKit.xf(p + Vector3(0, 0.09, 0)), 0.2, 0.02, 0.1, 10, RUST.darkened(0.25))
	return p


## A rain barrel of staves and iron hoops, dark water at the top.
static func rain_barrel(k: MeshKit, pos: Vector3) -> void:
	var staves := 12
	for i in staves:
		var a := TAU * (i + 0.5) / staves
		var d := Vector3(cos(a), 0, sin(a))
		k.box(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), pos + d * 0.27 + Vector3(0, 0.42, 0)) * MeshKit.xf(Vector3.ZERO, Vector3(-3.0, 0, 0)),
			Vector3(0.15, 0.84, 0.03), wood(k, BROWN, 0.5))
	for y: float in [0.12, 0.42, 0.74]:
		k.band(MeshKit.xf(pos + Vector3(0, y, 0)), 0.29, 0.05, 14, RUST.darkened(0.15))
	k.cyl(MeshKit.xf(pos + Vector3(0, 0.02, 0)), 0.27, 0.27, 0.74, 12, DARK_WOOD, true, true)
	k.cyl(MeshKit.xf(pos + Vector3(0, 0.76, 0)), 0.26, 0.26, 0.01, 12, Color("1e2426"))


# --- Wood and tools ----------------------------------------------------------

## A woodpile along t's +X: `length` m of split rounds stacked `rows` high,
## ends facing t's -Z, between end posts; capped with a few slabs of bark.
static func woodpile(k: MeshKit, t: Transform3D, length: float, rows: int, depth: float = 0.45) -> void:
	var piece := 0.15
	for r in rows:
		var x := -length * 0.5 + k.rng.randf_range(0.0, piece * 0.5)
		while x < length * 0.5 - piece * 0.5:
			var size := k.rng.randf_range(0.11, 0.17)
			var p := Vector3(x, 0.07 + r * 0.135 + k.rng.randf_range(-0.01, 0.01), 0.0)
			_split_log(k, t * MeshKit.xf(p, Vector3(0, k.rng.randf_range(-6.0, 6.0), k.rng.randf() * 360.0)), size, depth)
			x += size * 0.95
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.15, 0.15]:
			k.cyl_between(t * Vector3(side * (length * 0.5 + 0.06), 0, z), t * Vector3(side * (length * 0.5 + 0.08), rows * 0.135 + 0.15, z), 0.045, 0.04, 6, wood(k, BROWN))
	for i in 3:
		k.box(t * MeshKit.xf(Vector3(-length * 0.33 + i * length * 0.33, rows * 0.135 + 0.1, 0), Vector3(0, k.rng.randf_range(-8, 8), k.rng.randf_range(-4, 4))),
			Vector3(length * 0.36, 0.03, depth + 0.1), wood(k, DARK_WOOD))


## One split round at t (`size` across, `depth` long along t's z).
static func split_log(k: MeshKit, t: Transform3D, size: float, depth: float) -> void:
	_split_log(k, t, size, depth)


## One split round: a wedge of log, pale split faces and bark on the round.
static func _split_log(k: MeshKit, t: Transform3D, size: float, depth: float) -> void:
	var outline := PackedVector2Array([Vector2(0, -size * 0.55), Vector2(size * 0.55, -size * 0.1), Vector2(size * 0.45, size * 0.38),
		Vector2(0, size * 0.55), Vector2(-size * 0.5, size * 0.3), Vector2(-size * 0.55, -size * 0.2)])
	var bark := BROWN.darkened(k.rng.randf_range(0.1, 0.35))
	k.prism(t, outline, depth * k.rng.randf_range(0.85, 1.05), k.vary(END_GRAIN, 0.1).darkened(k.rng.randf_range(0.0, 0.3)), bark)


## A chopping block (a big round) with an axe sunk in it and chips around.
static func chopping_block(k: MeshKit, pos: Vector3) -> void:
	k.cyl(MeshKit.xf(pos), 0.27, 0.25, 0.46, 12, wood(k, BROWN, 0.3), true, true)
	k.cyl(MeshKit.xf(pos + Vector3(0, 0.46, 0)), 0.25, 0.25, 0.005, 12, END_GRAIN.darkened(0.15))
	var head := pos + Vector3(0.04, 0.5, -0.02)
	k.box(MeshKit.xf(head, Vector3(0, 30, -12)), Vector3(0.18, 0.1, 0.035), IRON.lightened(0.1))
	k.cyl_between(head + Vector3(-0.04, 0.03, 0.03), head + Vector3(-0.42, 0.58, 0.28), 0.018, 0.016, 6, Color("9a7a52"))
	for i in 10:
		var p := pos + Vector3(k.rng.randf_range(-0.7, 0.7), 0.01, k.rng.randf_range(-0.7, 0.7))
		k.box(MeshKit.xf(p, Vector3(0, k.rng.randf() * 180.0, 0)), Vector3(0.07, 0.012, 0.03), END_GRAIN.darkened(k.rng.randf_range(0.0, 0.3)))


## A tool leaning from `foot` (on the ground) to `top` (against a wall):
## "shovel", "rake", "saw" (bow saw), "pick" or "snowshoe".
static func lean_tool(k: MeshKit, kind: String, foot: Vector3, top: Vector3) -> void:
	var handle := Color("8a6a46").darkened(k.rng.randf_range(0.0, 0.3))
	var dir := (top - foot).normalized()
	var side := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
	match kind:
		"shovel":
			k.cyl_between(foot + dir * 0.3, top, 0.017, 0.017, 6, handle)
			k.box(Transform3D(Basis(side, dir, side.cross(dir)), foot + dir * 0.16), Vector3(0.24, 0.3, 0.015), RUST)
		"rake":
			k.cyl_between(foot + dir * 0.05, top, 0.015, 0.015, 6, handle)
			k.box(Transform3D(Basis(side, dir, side.cross(dir)), foot + dir * 0.05), Vector3(0.4, 0.03, 0.03), RUST)
			for i in 8:
				k.cyl_between(foot + side * (-0.18 + i * 0.05), foot + side * (-0.18 + i * 0.05) - dir * 0.08, 0.004, 0.004, 3, RUST, false)
		"pick":
			k.cyl_between(foot, top, 0.02, 0.018, 6, handle)
			k.cyl_between(top - side * 0.28, top + side * 0.28, 0.022, 0.008, 5, RUST.darkened(0.1))
		"saw":
			k.tube(PackedVector3Array([foot, foot + dir * 0.35 + side * 0.25, top + side * 0.05, top]), 0.014, 5, handle, false)
			k.cyl_between(foot, top, 0.004, 0.004, 3, Color("8a8a84"), false)
		"snowshoe":
			var c := (foot + top) * 0.5
			k.blob(Transform3D(Basis(side, dir, side.cross(dir)), c), Vector3(0.17, (top - foot).length() * 0.5, 0.015), Color("6a5236"), 1)
			k.blob(Transform3D(Basis(side, dir, side.cross(dir)), c + side.cross(dir) * 0.01), Vector3(0.13, (top - foot).length() * 0.42, 0.012), Color("c8b48a"), 1)


## A steel leghold trap hanging from a nail at `nail` by a short chain.
static func trap(k: MeshKit, nail: Vector3) -> void:
	k.box(MeshKit.xf(nail), Vector3(0.02, 0.02, 0.06), IRON)
	var p := nail
	for i in 6:
		var q := p + Vector3(0, -0.05, 0)
		k.box(MeshKit.xf((p + q) * 0.5, Vector3(0, 90.0 * (i % 2), 0)), Vector3(0.012, 0.05, 0.03), RUST.darkened(0.2))
		p = q
	k.band(MeshKit.xf(p + Vector3(0, -0.1, 0.0), Vector3(90, 0, 0)), 0.1, 0.012, 12, RUST)
	k.band(MeshKit.xf(p + Vector3(0, -0.1, 0.0), Vector3(90, 0, 20)), 0.09, 0.012, 12, RUST.darkened(0.15))
	k.box(MeshKit.xf(p + Vector3(0, -0.21, 0)), Vector3(0.24, 0.02, 0.03), RUST.darkened(0.2))


## A stretched hide: an irregular pelt outline on t's XY plane (facing +Z).
static func hide(k: MeshKit, t: Transform3D, w: float, h: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var lobes := [0.0, 0.18, 0.25, 0.5, 0.75, 0.82, 1.0]
	for i in 16:
		var a := TAU * i / 16.0
		var r := 1.0 + 0.12 * sin(a * 3.0 + 1.0) + k.rng.randf_range(-0.06, 0.06)
		var leg := 0.0
		for lb: float in lobes:
			if absf(fmod(a / TAU + 1.0, 1.0) - lb) < 0.02:
				leg = 0.22
		pts.append(Vector2(cos(a) * w * 0.5 * (r + leg), sin(a) * h * 0.5 * (r + leg * 0.6)))
	k.use(MeshKit.CLOTH)
	k.flat(t * MeshKit.xf(Vector3.ZERO, Vector3(90, 0, 0)), pts, color)
	k.flat(t * MeshKit.xf(Vector3(0, 0, 0.004), Vector3(90, 0, 0)), k.splotch(minf(w, h) * 0.28, 9, 0.3), color.lightened(0.12))
	k.use(MeshKit.SOLID)


# --- Signs, marks and webs ---------------------------------------------------

## A painted board facing -Z at t with peeling paint: `lines` of text over a
## faded ground, flakes showing the grey wood beneath (`peel` of them per
## square metre).
static func sign_board(k: MeshKit, t: Transform3D, size: Vector2, ground: Color, lines: PackedStringArray, ink: Color, px: float,
		peel: float = 40.0) -> void:
	k.box(t, Vector3(size.x, size.y, 0.035), wood(k, SILVER))
	k.box(t * MeshKit.xf(Vector3(0, 0, -0.019)), Vector3(size.x - 0.04, size.y - 0.04, 0.004), ground)
	var face := t * MeshKit.xf(Vector3(0, 0, -0.023), Vector3(0, 180, 0))
	for i in lines.size():
		var y := (lines.size() - 1) * 0.5 * px * 7.0 - i * px * 7.0
		k.text(face * MeshKit.xf(Vector3(0, y, 0)), lines[i], px, ink)
	for i in int(size.x * size.y * peel):
		var p := Vector3(k.rng.randf_range(-size.x, size.x) * 0.46, k.rng.randf_range(-size.y, size.y) * 0.46, -0.026)
		k.box(t * MeshKit.xf(p, Vector3(0, 0, k.rng.randf() * 180.0)), Vector3(k.rng.randf_range(0.02, 0.07), k.rng.randf_range(0.01, 0.03), 0.003),
			SILVER.darkened(k.rng.randf_range(0.0, 0.3)))


## Claw marks or scratched lines on a surface at t (facing local -Z): `sets`
## groups of three or four parallel gouges.
static func scratches(k: MeshKit, t: Transform3D, sets: int, length: float, color: Color) -> void:
	for s in sets:
		var o := Vector3(k.rng.randf_range(-0.3, 0.3), k.rng.randf_range(-0.2, 0.2), -0.004)
		var ang := k.rng.randf_range(-70.0, -40.0)
		for i in 3 + (s % 2):
			k.box(t * MeshKit.xf(o + Vector3(i * 0.035, 0, 0), Vector3(0, 0, ang + k.rng.randf_range(-4, 4))),
				Vector3(length * k.rng.randf_range(0.7, 1.0), 0.01, 0.006), color)


## Tally marks scratched on a surface at t: groups of four crossed by a fifth.
static func tally(k: MeshKit, t: Transform3D, count: int, color: Color) -> void:
	for i in count:
		var group := i / 5
		var row := group / 8
		var x := (group % 8) * 0.13 + (i % 5) * 0.022
		var o := Vector3(x, -row * 0.16, -0.004)
		if i % 5 == 4:
			k.box(t * MeshKit.xf(o + Vector3(-0.045, 0, 0), Vector3(0, 0, 30)), Vector3(0.13, 0.008, 0.005), color)
		else:
			k.box(t * MeshKit.xf(o, Vector3(0, 0, 90 + k.rng.randf_range(-6, 6))), Vector3(0.1, 0.008, 0.005), color)


## A cobweb spanning a corner: a faint fan from `corner` toward a and b,
## with a few strands.
static func cobweb(k: MeshKit, corner: Vector3, a: Vector3, b: Vector3) -> void:
	k.use(MeshKit.WEB)
	var steps := 6
	for i in steps:
		if k.rng.randf() < 0.3:
			continue
		var reach := k.rng.randf_range(0.55, 1.0)
		var p0 := corner.lerp(a.lerp(b, float(i) / steps), reach)
		var p1 := corner.lerp(a.lerp(b, float(i + 1) / steps), reach)
		var sagged := (p0 + p1) * 0.5 + Vector3(0, -0.03, 0)
		var c := Color(0.62, 0.62, 0.58, k.rng.randf_range(0.06, 0.13))
		k.tri(corner, p0, sagged, c)
		k.tri(corner, sagged, p1, c)
	k.use(MeshKit.SOLID)
	for i in 4:
		var p := a.lerp(b, k.rng.randf())
		k.cyl_between(corner, p + Vector3(0, -0.05, 0), 0.0015, 0.0015, 3, Color("c8c8c0"), false, false)
