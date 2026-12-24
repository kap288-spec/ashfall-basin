class_name NpcHair
extends RefCounted
## Hair, beards and hats (see NpcFace): a hair cap grown from the hairline
## over the skull, sculpted chunks and strands for shaggy, loose or matted
## hair, buns, beards as lofted volumes with clumps hanging from them, and
## hats with proper brims and crowns. Everything is in Skull space (unscaled),
## facing -Z.

const COLS := 36


## Adds the hair, mustache, hat and head bandage to the skull mesh.
static func add(m: NpcMesh, l: Dictionary) -> void:
	var style := str(l["hair_style"])
	if style != "":
		_cap(m, l, style)
		match style:
			"shaggy":
				_chunks(m, l, 18, 0.05, 0.075, 0.011, 2.75, true)
			"messy":
				_chunks(m, l, 14, 0.035, 0.055, 0.009, 2.55, not NpcLooks.has(l, "bandage_head"))
			"long_matted":
				_ropes(m, l)
			"bun_grey":
				_bun(m, l, Vector3(0, 0.138, 0.07), 0.034, true)
			"bun_low":
				_bun(m, l, Vector3(0, 0.035, 0.1), 0.03, false)
			"ponytail":
				_ponytail(m, l)
			"short", "crop", "receding":
				_sideburns(m, l)
	if bool(l["mustache"]):
		_mustache(m, l)
	match str(l["hat"]):
		"campaign": _campaign(m, l)
		"cowboy": _cowboy(m, l)
		"fur": _fur_hat(m, l)
		"hard_hat": _hard_hat(m, l)
		"cap_back": _cap_back(m, l)
		"beanie": _beanie(m, l)
		"headset": _headset(m, l)
	if NpcLooks.has(l, "bandage_head"):
		_bandage(m, l)


# --- Hair ----------------------------------------------------------------------

static func _thickness(style: String) -> float:
	match style:
		"shaggy": return 0.016
		"messy": return 0.013
		"long_matted": return 0.012
		"slick": return 0.007
		"bun_grey", "bun_low", "ponytail": return 0.006
		"crop", "receding": return 0.0045
	return 0.0065


## A point on the scalp pushed out from the head's center by `out`.
static func scalp(l: Dictionary, theta: float, phi: float, out: float) -> Vector3:
	var p := NpcFace.head_point(l, theta, phi)
	return p + (p - NpcFace.O).normalized() * out


## The lowest angle phi on a column theta that is above the hairline.
static func _hairline_phi(l: Dictionary, theta: float) -> float:
	var lo := -1.2
	var hi := 1.45
	for i in 18:
		var mid := (lo + hi) * 0.5
		var p := NpcFace.head_point(l, theta, mid)
		if p.y > NpcFace.hairline(l, p):
			hi = mid
		else:
			lo = mid
	return hi


## The hair cap: grown from the hairline to the crown, thin at its edge, with
## strand streaks and lumps; a side part for slicked hair.
static func _cap(m: NpcMesh, l: Dictionary, style: String) -> void:
	var hair: Color = l["hair"]
	var h := _thickness(style)
	var rows: Array[PackedVector3Array] = []
	# Under a crowned hat only the edge of the hair shows.
	var steps := 7 if str(l["hat"]) in ["campaign", "cowboy", "fur", "hard_hat", "beanie"] else 12
	var starts := PackedFloat32Array()
	var thetas := PackedFloat32Array()
	for i in COLS:
		var u := -1.0 + 2.0 * float(i) / float(COLS)
		var theta := PI * (0.5 * u + 0.5 * u * absf(u))
		thetas.append(theta)
		starts.append(_hairline_phi(l, theta) - 0.03)
	var lumpy := style in ["shaggy", "messy", "long_matted"]
	for j in steps + 1:
		var f := float(j) / float(steps)
		var row := PackedVector3Array()
		for i in COLS:
			var phi := lerpf(starts[i], PI * 0.5, pow(f, 0.85))
			var edge := smoothstep(0.0, 0.18, f)
			var top := 1.0 + 0.6 * smoothstep(0.3, 1.0, f)
			var out := h * edge * top
			var p := scalp(l, thetas[i], phi, out + 0.0015)
			if lumpy:
				p += (p - NpcFace.O).normalized() * (NpcMesh.noise3(p * 55.0) - 0.4) * h * 0.9 * edge
			if style == "slick":
				p += (p - NpcFace.O).normalized() * 0.006 * smoothstep(0.5, 0.0, absf(thetas[i])) * smoothstep(0.2, 0.6, f) * (1.0 - f)
			row.append(p)
		rows.append(row)
	var streak := func(p: Vector3, u: float, v: float) -> Color:
		var n := NpcMesh.noise3(Vector3(v * 24.0, p.y * 9.0, p.z * 9.0))
		var c := hair.lerp(hair.lightened(0.18), smoothstep(0.55, 0.9, n))
		c = c.lerp(hair.darkened(0.22), smoothstep(0.45, 0.1, n) * 0.6)
		# Darker at the roots by the hairline, catching light on top.
		c = c.darkened(0.12 * smoothstep(0.25, 0.0, u)).lightened(0.05 * smoothstep(0.6, 1.0, u))
		if style == "slick" and p.x < -0.027 and p.x > -0.035 and p.y > 0.11:
			c = hair.darkened(0.4)
		return c
	m.grid(rows, streak, true, false, false, true)


## Sideburns in front of the ears for short hair.
static func _sideburns(m: NpcMesh, l: Dictionary) -> void:
	var hair: Color = l["hair"]
	for side: float in [-1.0, 1.0]:
		var top := scalp(l, side * 1.38, 0.05, 0.002)
		var low := scalp(l, side * 1.33, -0.18, 0.0015)
		m.tube(PackedVector3Array([top, top.lerp(low, 0.5), low]), PackedFloat32Array([0.007, 0.006, 0.003]), 6,
			hair.darkened(0.1), true, true, 0.55, Vector3(side, 0, 0))


## Loose chunks of hair hanging below the cap round the sides and back (and
## over the forehead): tapered, curling a little outward.
static func _chunks(m: NpcMesh, l: Dictionary, count: int, min_len: float, max_len: float, r: float, spread: float,
		fringe: bool) -> void:
	var hair: Color = l["hair"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var h := _thickness(str(l["hair_style"]))
	for i in count:
		var theta := lerpf(-spread, spread, (float(i) + rng.randf_range(-0.3, 0.3)) / float(count - 1))
		if absf(theta) < 0.9:
			theta = signf(theta + 0.001) * lerpf(2.0, spread, rng.randf())
		var phi := _hairline_phi(l, theta) + rng.randf_range(0.08, 0.25)
		var root := scalp(l, theta, phi, h * 0.6)
		var out := (root - NpcFace.O)
		out.y = 0.0
		out = out.normalized()
		var length := rng.randf_range(min_len, max_len)
		var p1 := root + out * 0.012 + Vector3(0, -length * 0.45, 0)
		var p2 := root + out * (0.02 + rng.randf() * 0.012) + Vector3(rng.randf_range(-0.01, 0.01), -length, 0)
		var c := hair.lerp(hair.lightened(0.2), rng.randf() * 0.6).darkened(rng.randf() * 0.15)
		# Flat locks lying against the head, blunt-ended.
		var w := r * 1.45
		m.tube(NpcMesh.spline(PackedVector3Array([root, p1, p2]), 2), PackedFloat32Array([w, w * 0.95, w * 0.8, w * 0.55, w * 0.22]),
			7, c, true, false, 0.62, out)
	if fringe:
		for j in 4:
			var x := lerpf(-0.036, 0.036, float(j) / 3.0) + rng.randf_range(-0.006, 0.006)
			var root := NpcFace.surface_at(l, x, 0.112)
			root += (root - NpcFace.O).normalized() * (h + 0.002)
			var tip := root + Vector3(rng.randf_range(-0.014, 0.014), -rng.randf_range(0.025, 0.04), -0.01)
			var w := r * 1.5
			m.tube(PackedVector3Array([root, root.lerp(tip, 0.5) + Vector3(0, 0, -0.006), tip]),
				PackedFloat32Array([w, w * 0.75, w * 0.25]), 6, hair.lerp(hair.lightened(0.15), rng.randf()), true, false, 0.62,
				Vector3.FORWARD)


## Rook's long matted hair: grey ropes hanging from under the hat to the
## shoulders.
static func _ropes(m: NpcMesh, l: Dictionary) -> void:
	var hair: Color = l["hair"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in 12:
		var theta := lerpf(1.05, PI, float(i) / 11.0) * (1.0 if i % 2 == 0 else -1.0)
		var root := scalp(l, theta, 0.0 + rng.randf_range(-0.05, 0.1), 0.01)
		var out := root - NpcFace.O
		out.y = 0.0
		out = out.normalized()
		var length := rng.randf_range(0.16, 0.26) * (1.0 if absf(theta) > 1.6 else 0.75)
		var pts := PackedVector3Array([root])
		for k in 4:
			var f := float(k + 1) / 4.0
			pts.append(root + out * (0.012 + f * 0.035) + Vector3(sin(f * 5.0 + i) * 0.008, -length * f, cos(f * 4.0 + i) * 0.006))
		var c := hair.lerp(hair.darkened(0.3), rng.randf() * 0.7)
		m.tube(NpcMesh.spline(pts, 2), NpcMesh.spline_radii(PackedFloat32Array([0.014, 0.013, 0.011, 0.007, 0.0]), 2), 5,
			func(p: Vector3, _u: float, _v: float) -> Color:
				return c.darkened(0.2 * smoothstep(0.5, 0.75, NpcMesh.noise3(p * 60.0))), true, false, 0.3, out)


## A bun with wrapped strands and loose wisps (June's is grey and pinned
## high; Ruth's is low at the nape).
static func _bun(m: NpcMesh, l: Dictionary, at: Vector3, r: float, wisps: bool) -> void:
	var hair: Color = l["hair"]
	var wrap := func(p: Vector3, _u: float, v: float) -> Color:
		var band := fposmod(v * 7.0 + (p.y - at.y) * 60.0, 1.0)
		return hair.darkened(0.22) if band < 0.25 else hair.lerp(hair.lightened(0.15), band)
	m.ellipsoid(Transform3D(Basis.from_euler(Vector3(0.5, 0, 0)), at), Vector3(r * 1.1, r * 0.85, r), wrap, 7, 14, true)
	m.ellipsoid(Transform3D(Basis.from_euler(Vector3(0.5, 0.4, 0)), at + Vector3(0.004, 0.004, 0.006)), Vector3(r * 0.8, r * 0.7, r * 0.75),
		hair.lightened(0.08), 5, 10, true)
	if wisps:
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		# Loose strands at the temples and the nape.
		for spec: Array in [[-1.25, 0.15, 0.07], [1.3, 0.12, 0.06], [-1.6, 0.0, 0.05], [2.6, -0.05, 0.05], [-2.4, 0.02, 0.045]]:
			var root := scalp(l, float(spec[0]), float(spec[1]), 0.004)
			var out := root - NpcFace.O
			out.y = 0.0
			out = out.normalized()
			var len := float(spec[2])
			var pts := PackedVector3Array([root, root + out * 0.008 + Vector3(0.004, -len * 0.5, 0), root + out * 0.014 + Vector3(-0.004, -len, 0.004)])
			m.tube(NpcMesh.spline(pts, 2), PackedFloat32Array([0.0028, 0.0024, 0.002, 0.0015, 0.0]), 4, hair.lightened(0.1), true)
		# Two hairpins.
		m.tube(PackedVector3Array([at + Vector3(-0.03, 0.01, -0.01), at + Vector3(0.025, 0.02, 0.0)]), PackedFloat32Array([0.0018]), 4,
			Color("3a3a40"))


## Hair gathered high at the back of the head and hanging to the shoulder
## blades (Mara): a tie, then a tail that swells and tapers, with a few
## strands along it.
static func _ponytail(m: NpcMesh, l: Dictionary) -> void:
	var hair: Color = l["hair"]
	var tie := Vector3(0, 0.07, 0.1)
	m.ellipsoid(Transform3D(Basis.from_euler(Vector3(0.9, 0, 0)), tie), Vector3(0.024, 0.02, 0.022), hair.darkened(0.05), 5, 10, true)
	m.tube(PackedVector3Array([tie + Vector3(0, -0.004, 0.012), tie + Vector3(0, -0.008, 0.02)]), PackedFloat32Array([0.016]), 8,
		Color("2a2a30"))
	var path := NpcMesh.spline(PackedVector3Array([tie + Vector3(0, -0.006, 0.02), Vector3(0.0, 0.02, 0.142), Vector3(0.006, -0.07, 0.15),
		Vector3(0.012, -0.16, 0.13), Vector3(0.016, -0.215, 0.112)]), 3)
	var radii := NpcMesh.spline_radii(PackedFloat32Array([0.017, 0.024, 0.022, 0.014, 0.0]), 3)
	var strand := func(p: Vector3, _u: float, v: float) -> Color:
		var band := fposmod(v * 9.0 + p.y * 40.0, 1.0)
		return hair.darkened(0.18) if band < 0.2 else hair.lerp(hair.lightened(0.12), band)
	m.tube(path, radii, 10, strand, true)
	for side: float in [-1.0, 1.0]:
		var loose := NpcMesh.spline(PackedVector3Array([tie + Vector3(side * 0.008, -0.004, 0.018), Vector3(side * 0.012, -0.05, 0.155),
			Vector3(side * 0.01, -0.13, 0.142)]), 3)
		m.tube(loose, PackedFloat32Array([0.0035, 0.003, 0.0025, 0.002, 0.0015, 0.001, 0.0]), 4, hair.lightened(0.06), true)


## A mustache over the upper lip (full and drooping on Hollis and Rook).
static func _mustache(m: NpcMesh, l: Dictionary) -> void:
	var c: Color = l["beard_color"]
	var full := str(l["beard"]) != ""
	var thick := 0.0062 if full else 0.005
	# One sweep across the upper lip, fullest under the nose, the ends
	# drooping past the corners of the mouth.
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 11:
		var f := float(i) / 10.0 * 2.0 - 1.0
		var x := f * 0.031
		var y := NpcFace.MOUTH_Y + 0.0095 - f * f * (0.013 if full else 0.007)
		var s := NpcFace.surface_at(l, x, y)
		pts.append(s + Vector3(0, 0, -0.0045 + absf(f) * 0.0015))
		radii.append(thick * lerpf(1.0, 0.35, pow(absf(f), 2.5)) * (1.0 - 0.15 * exp(-f * f / 0.01)))
	m.normal_bend = func(p: Vector3, n: Vector3) -> Vector3: return n.lerp(NpcFace.head_normal(p), 0.4).normalized()
	m.tube(pts, radii, 7, func(p: Vector3, _u: float, v: float) -> Color:
		var n := NpcMesh.noise3(Vector3(p.x * 160.0, v * 3.0, 0.0))
		return c.lerp(c.lightened(0.15), n * 0.6).darkened(0.12 * smoothstep(0.4, 0.0, absf(v - 0.5))), true, false, 0.4, Vector3.FORWARD)
	m.normal_bend = Callable()


# --- Beards --------------------------------------------------------------------

## A beard on the jaw: a lofted volume over the jaw, chin and cheeks that
## leaves the lips clear, clumps along its edge, and for Rook long matted
## ropes with beads.
static func beard(m: NpcMesh, l: Dictionary) -> void:
	var kind := str(l["beard"])
	if kind == "":
		return
	var c: Color = l["beard_color"]
	var thick := 0.012 if kind == "full" else (0.014 if kind == "long" else 0.0045)
	var rows: Array[PackedVector3Array] = []
	var cols := 26
	var phis := [-1.52, -1.35, -1.15, -0.95, -0.78, -0.64, -0.52, -0.42, -0.33, -0.25, -0.18, -0.11]
	# The top edge of the beard: up the cheeks to the sideburns, except Rook's,
	# which grows from the jaw and leaves his hollow cheeks bare.
	var cheek_line := func(x: float) -> float:
		if kind == "long":
			return lerpf(NpcFace.MOUTH_Y + 0.012, NpcFace.MOUTH_Y + 0.006, smoothstep(0.02, 0.066, x))
		return lerpf(NpcFace.MOUTH_Y + 0.014, NpcFace.EYE_Y - 0.026, smoothstep(0.02, 0.066, x))
	for phi: float in phis:
		var row := PackedVector3Array()
		for i in cols:
			var theta := lerpf(-1.55, 1.55, float(i) / float(cols - 1))
			var p := NpcFace.head_point(l, theta, phi)
			var x := absf(p.x)
			# Thin out toward the cheek line and the sideburns; thick at the chin.
			var cheek: float = cheek_line.call(x)
			var edge := smoothstep(cheek + 0.008, cheek - 0.008, p.y)
			var chin := 1.0 + 0.6 * exp(-x * x / 0.0006) * smoothstep(NpcFace.MOUTH_Y - 0.008, NpcFace.CHIN_Y - 0.005, p.y)
			var t := thick * edge * chin
			var lump := (NpcMesh.noise3(p * 70.0) - 0.45) * thick * 0.5 * edge
			var q := p + (p - NpcFace.O).normalized() * (t + lump + 0.0008)
			if kind != "scruff":
				q.y -= edge * 0.004 * smoothstep(NpcFace.MOUTH_Y - 0.015, NpcFace.CHIN_Y - 0.01, p.y)
			row.append(q)
		rows.append(row)
	var mouth_hole := func(p: Vector3, _u: float, _v: float) -> bool:
		if p.y > float(cheek_line.call(absf(p.x))) + 0.01:
			return true
		var dx := p.x / 0.03
		var dy := (p.y - (NpcFace.MOUTH_Y - 0.002)) / 0.012
		return dx * dx + dy * dy < 1.0 and p.z < -0.05
	var hair_color := func(p: Vector3, _u: float, v: float) -> Color:
		var n := NpcMesh.noise3(Vector3(v * 16.0, p.y * 22.0, 0.0))
		var cc := c.lerp(c.lightened(0.16), smoothstep(0.55, 0.9, n)).lerp(c.darkened(0.25), smoothstep(0.4, 0.1, n) * 0.6)
		if kind == "long" or float(l["age"]) > 0.5:
			cc = cc.lerp(Color("d8d4cc"), smoothstep(0.55, 0.8, NpcMesh.noise3(p * 70.0)) * 0.45)
		# Darker where it meets the skin, lighter at the tips.
		return cc.darkened(0.12 * smoothstep(0.02, 0.0, p.y - NpcFace.MOUTH_Y))
	m.grid(rows, hair_color, false, false, false, false, mouth_hole)
	if kind == "scruff":
		return
	# Clumps along the bottom edge break up the silhouette.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var bottom := rows[1]
	for i in range(2, cols - 2):
		var p := bottom[i]
		if absf(p.x) > 0.05:
			continue
		var size := rng.randf_range(0.8, 1.2) * (1.4 if kind == "long" else 1.0)
		m.ellipsoid(Transform3D(Basis.from_euler(Vector3(0.3, rng.randf_range(-0.3, 0.3), 0)), p + Vector3(0, -0.006, -0.004)),
			Vector3(0.01, 0.016, 0.009) * size, c.lerp(c.darkened(0.2), rng.randf()), 3, 6)
	if kind == "full":
		for i in 7:
			var x := lerpf(-0.03, 0.03, float(i) / 6.0)
			var p := NpcFace.surface_at(l, x, NpcFace.CHIN_Y - 0.004) + Vector3(0, -0.004, -0.01)
			var tip := p + Vector3(x * 0.3, -0.035 - rng.randf() * 0.015, 0.006)
			m.tube(PackedVector3Array([p + Vector3(0, 0.01, 0.0), p, tip]), PackedFloat32Array([0.011, 0.01, 0.0]), 7,
				c.lerp(c.darkened(0.25), rng.randf()), true, false, 0.3, Vector3.FORWARD)
		return
	# Rook: long matted ropes hanging to the chest, beads woven in.
	var beads: Array[Color] = [Color("a83a2a"), Color("3a8a8a"), Color("d8ccb0"), Color("2a2a2a")]
	for i in 9:
		var x := lerpf(-0.045, 0.045, float(i) / 8.0)
		var top := NpcFace.surface_at(l, x * 0.9, NpcFace.CHIN_Y + 0.006) + Vector3(0, 0.0, -0.012)
		var length := 0.2 - absf(x) * 1.6 + rng.randf_range(-0.03, 0.03)
		var pts := PackedVector3Array([top])
		for k in 4:
			var f := float(k + 1) / 4.0
			pts.append(top + Vector3(x * 0.35 * f + sin(f * 6.0 + i) * 0.006, -length * f, 0.025 * f * f + 0.012 * f))
		var cc := c.lerp(c.darkened(0.3), rng.randf() * 0.8)
		var path := NpcMesh.spline(pts, 2)
		m.tube(path, NpcMesh.spline_radii(PackedFloat32Array([0.013, 0.012, 0.01, 0.006, 0.0]), 2), 5,
			func(p: Vector3, _u: float, _v: float) -> Color:
				return cc.darkened(0.25 * smoothstep(0.5, 0.75, NpcMesh.noise3(p * 60.0))), true, false, 0.25, Vector3.FORWARD)
		if i % 3 == 1:
			var at := path[int(path.size() * 0.6)]
			m.ellipsoid(Transform3D(Basis.IDENTITY, at), Vector3(0.0075, 0.007, 0.0075), beads[(i / 3) % beads.size()], 3, 8)
			m.ellipsoid(Transform3D(Basis.IDENTITY, path[int(path.size() * 0.75)]), Vector3(0.006, 0.006, 0.006),
				beads[(i / 3 + 2) % beads.size()], 3, 8)


# --- Hats --------------------------------------------------------------------

## Rings turned round a hat's axis from a (radius, height) profile, placed by
## `t`, oval front to back. `shape` (local point, angle) -> local point bends
## it.
static func _lathe(m: NpcMesh, t: Transform3D, profile: PackedVector2Array, n: int, color: Variant,
		shape: Callable = Callable(), oval: Vector2 = Vector2(0.93, 1.05), closed_profile: bool = false, flat: bool = true) -> void:
	var rows: Array[PackedVector3Array] = []
	var count := profile.size() + (1 if closed_profile else 0)
	for j in count:
		var pr := profile[j % profile.size()]
		var row := PackedVector3Array()
		row.resize(n)
		for i in n:
			var a := TAU * float(i) / float(n)
			var q := Vector3(cos(a) * pr.x * oval.x, pr.y, -sin(a) * pr.x * oval.y)
			if shape.is_valid():
				q = shape.call(q, a)
			row[i] = t * q
		rows.append(row)
	m.grid(rows, color, true, flat, false, not closed_profile and profile[profile.size() - 1].x > 0.001)


## Where hats sit: on the head above the brow, tipped `pitch` radians forward.
static func _hat_xf(pitch: float, y: float = 0.112) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, pitch), Vector3(0, y, -0.004))


## The ranger's campaign hat: a stiff flat brim and a high crown pinched
## into a four-dent peak, with a leather band.
static func _campaign(m: NpcMesh, l: Dictionary) -> void:
	var c: Color = l["hat_color"]
	var t := _hat_xf(-0.04)
	var crown := PackedVector2Array([Vector2(0.087, -0.004), Vector2(0.088, 0.03), Vector2(0.085, 0.07), Vector2(0.074, 0.105),
		Vector2(0.05, 0.13), Vector2(0.022, 0.142), Vector2(0.0, 0.145)])
	var pinch := func(q: Vector3, a: float) -> Vector3:
		var dent := pow(maxf(cos(4.0 * a), 0.0), 2.0) * smoothstep(0.05, 0.12, q.y)
		return Vector3(q.x * (1.0 - 0.3 * dent), q.y - dent * 0.012, q.z * (1.0 - 0.3 * dent))
	var felt := func(p: Vector3, _u: float, _v: float) -> Color:
		return c.lerp(c.darkened(0.12), NpcMesh.noise3(p * 40.0) * 0.6)
	_lathe(m, t, crown, 28, felt, pinch)
	var brim := PackedVector2Array([Vector2(0.084, 0.004), Vector2(0.2, -0.002), Vector2(0.205, -0.004), Vector2(0.2, -0.008),
		Vector2(0.084, -0.003)])
	_lathe(m, t, brim, 36, func(p: Vector3, u: float, _v: float) -> Color:
		return c.darkened(0.15) if u > 0.5 else c, Callable(), Vector2(0.95, 1.0), true)
	var band := PackedVector2Array([Vector2(0.0895, -0.002), Vector2(0.0905, 0.002), Vector2(0.0905, 0.022), Vector2(0.089, 0.026)])
	_lathe(m, t, band, 28, Color("3a2618"), Callable(), Vector2(0.93, 1.05))
	# Chin strap round the back of the head.
	var strap := PackedVector3Array()
	for i in 9:
		var a := lerpf(-0.4, PI + 0.4, float(i) / 8.0)
		strap.append(t * Vector3(cos(a) * 0.08, -0.02 - sin(a) * 0.05, sin(a) * 0.09 + 0.005))
	m.tube(strap, PackedFloat32Array([0.0028]), 4, Color("3a2618"), true, false, 0.5)
	m.ellipsoid(t * Transform3D(Basis.IDENTITY, Vector3(-0.0, 0.006, -0.098)), Vector3(0.006, 0.006, 0.003), Color("c8a850"), 3, 6)


## Hollis's sweat-stained cowboy hat: a creased crown, the brim curled up at
## the sides and dipping front and back.
static func _cowboy(m: NpcMesh, l: Dictionary) -> void:
	var c: Color = l["hat_color"]
	var t := _hat_xf(-0.07, 0.108)
	var crown := PackedVector2Array([Vector2(0.086, -0.004), Vector2(0.088, 0.04), Vector2(0.083, 0.088), Vector2(0.068, 0.112),
		Vector2(0.035, 0.118), Vector2(0.0, 0.116)])
	var crease := func(q: Vector3, a: float) -> Vector3:
		var top := smoothstep(0.07, 0.115, q.y)
		var center := exp(-q.x * q.x / 0.0005)
		var front_pinch := pow(maxf(sin(a), 0.0), 3.0) * smoothstep(0.05, 0.11, q.y) * absf(cos(a)) * 2.0
		var r := 1.0 - 0.18 * front_pinch
		return Vector3(q.x * r, q.y - top * center * 0.03, q.z * r)
	var stained := func(p: Vector3, _u: float, _v: float) -> Color:
		var local := t.affine_inverse() * p
		var cc := c.lerp(c.darkened(0.2), NpcMesh.noise3(p * 35.0) * 0.7)
		if local.y < 0.045 and local.y > 0.018:
			cc = cc.darkened(0.25 * smoothstep(0.018, 0.03, local.y) * (0.6 + NpcMesh.noise3(p * 90.0) * 0.6))
		return cc
	_lathe(m, t, crown, 28, stained, crease)
	var brim := PackedVector2Array([Vector2(0.085, 0.004), Vector2(0.19, -0.002), Vector2(0.194, -0.004), Vector2(0.19, -0.008),
		Vector2(0.085, -0.003)])
	var curl := func(q: Vector3, a: float) -> Vector3:
		var r := Vector2(q.x, q.z).length()
		var f := smoothstep(0.09, 0.19, r)
		var side := cos(a) * cos(a)
		return q + Vector3(0, side * f * f * 0.06 - (1.0 - side) * f * 0.012, 0)
	_lathe(m, t, brim, 36, func(p: Vector3, u: float, _v: float) -> Color:
		var cc := stained.call(p, u, 0.0) as Color
		return cc.darkened(0.15) if u > 0.5 else cc, curl, Vector2(0.92, 1.05), true)
	var band := PackedVector2Array([Vector2(0.0875, -0.002), Vector2(0.0885, 0.002), Vector2(0.0885, 0.016), Vector2(0.087, 0.019)])
	_lathe(m, t, band, 28, Color("2a1c14"), Callable(), Vector2(0.92, 1.05))
	m.ellipsoid(t * Transform3D(Basis.IDENTITY, Vector3(0.08, 0.009, -0.03)), Vector3(0.004, 0.008, 0.008), Color("c8c0b0"), 3, 6)


## Rook's fur trapper hat: a shaggy crown, the front flap turned up, ear
## flaps hanging with their ties.
static func _fur_hat(m: NpcMesh, l: Dictionary) -> void:
	var c: Color = l["hat_color"]
	var t := _hat_xf(-0.02, 0.1)
	var fur := func(p: Vector3, _u: float, _v: float) -> Color:
		var n := NpcMesh.noise3(Vector3(p.x * 60.0, p.y * 25.0, p.z * 60.0))
		return c.lerp(c.lightened(0.2), smoothstep(0.5, 0.9, n)).lerp(c.darkened(0.3), smoothstep(0.35, 0.05, n))
	var shaggy := func(q: Vector3, a: float) -> Vector3:
		# Matted clumps: lumpy all over, with streaks running down.
		var n := NpcMesh.noise3(q * 28.0) - 0.5
		var streak := NpcMesh.noise3(Vector3(a * 3.0, q.y * 12.0, 0.0)) - 0.5
		var out := Vector3(q.x, 0, q.z).normalized() if Vector2(q.x, q.z).length() > 0.001 else Vector3.ZERO
		return q + out * (n * 0.02 + streak * 0.012) + Vector3(0, n * 0.008, 0)
	var crown := PackedVector2Array([Vector2(0.094, -0.012), Vector2(0.097, 0.015), Vector2(0.096, 0.04), Vector2(0.088, 0.068),
		Vector2(0.072, 0.092), Vector2(0.05, 0.108), Vector2(0.025, 0.116), Vector2(0.0, 0.118)])
	_lathe(m, t, crown, 22, fur, shaggy, Vector2(0.93, 1.05), false, false)
	# Tufts of fur sticking out of the crown and round the roll.
	var rng := RandomNumberGenerator.new()
	rng.seed = 919
	for i in 13:
		var a := TAU * float(i) / 13.0 + rng.randf_range(-0.15, 0.15)
		var y := rng.randf_range(0.0, 0.09)
		var r := 0.096 - y * y * 3.0
		var root := t * Vector3(cos(a) * r * 0.93, y, -sin(a) * r * 1.05)
		var out := (root - t.origin)
		out.y = 0.0
		out = out.normalized()
		var tip := root + out * rng.randf_range(0.016, 0.028) + Vector3(0, -rng.randf_range(0.012, 0.028), 0)
		m.tube(PackedVector3Array([root - out * 0.006, root.lerp(tip, 0.5) + Vector3(0, 0.003, 0), tip]),
			PackedFloat32Array([0.01, 0.006, 0.0]), 4, c.lerp(c.lightened(0.12), rng.randf()), true)
	# Front flap rolled up over the forehead.
	var roll := PackedVector3Array()
	for i in 9:
		var a := lerpf(PI * 0.5 - 1.1, PI * 0.5 + 1.1, float(i) / 8.0)
		roll.append(t * Vector3(cos(a) * 0.094, 0.012, -sin(a) * 0.1))
	m.tube(roll, PackedFloat32Array([0.017]), 8, fur, true)
	# Ear flaps and the back flap.
	for side: float in [-1.0, 1.0]:
		var top := t * Vector3(side * 0.094, -0.005, 0.01)
		var rows: Array[PackedVector3Array] = []
		for j in 6:
			var f := float(j) / 5.0
			var row := PackedVector3Array()
			for i in 6:
				var g := float(i) / 5.0
				var z := lerpf(-0.035, 0.045, g) * (1.0 - f * 0.35)
				var thick := 0.016 * (1.0 - f * 0.5)
				var shag := (NpcMesh.noise3(Vector3(g * 5.0, f * 6.0, side)) - 0.5) * 0.008
				row.append(top + Vector3(side * (0.004 + f * 0.012 + sin(g * PI) * thick + shag), -f * 0.085 - (0.008 * sin(g * 9.0) if j == 5 else 0.0), z))
			rows.append(row)
		m.grid(rows, fur, false, false)
		var tip := top + Vector3(side * 0.02, -0.085, 0.004)
		m.tube(PackedVector3Array([tip, tip + Vector3(side * 0.004, -0.05, -0.006), tip + Vector3(side * 0.002, -0.09, -0.002)]),
			PackedFloat32Array([0.0025]), 4, Color("3a2e22"), true)
	var back := PackedVector3Array()
	for i in 7:
		var a := lerpf(-PI * 0.5 - 0.9, -PI * 0.5 + 0.9, float(i) / 6.0)
		back.append(t * Vector3(cos(a) * 0.094, -0.035, -sin(a) * 0.104))
	m.tube(back, PackedFloat32Array([0.024]), 8, fur, true, true, 0.4)


## The geologist's hard hat: a ridged shell with a short peak and a company
## sticker.
static func _hard_hat(m: NpcMesh, l: Dictionary) -> void:
	var c: Color = l["hat_color"]
	var t := _hat_xf(-0.03, 0.105)
	var ridge := func(q: Vector3, _a: float) -> Vector3:
		return q + Vector3(0, exp(-q.x * q.x / 0.00012) * 0.008 * smoothstep(0.02, 0.08, q.y), 0)
	var sticker := func(p: Vector3, _u: float, _v: float) -> Color:
		var local := t.affine_inverse() * p
		if local.z < -0.07 and absf(local.x - 0.0) < 0.016 and absf(local.y - 0.05) < 0.014:
			return Color("2a6a4a") if absf(local.x) + absf(local.y - 0.05) < 0.016 else Color("e8e4d8")
		return c.darkened(0.06 * NpcMesh.noise3(p * 50.0))
	var shell := PackedVector2Array([Vector2(0.1, -0.004), Vector2(0.101, 0.02), Vector2(0.096, 0.06), Vector2(0.078, 0.095),
		Vector2(0.045, 0.115), Vector2(0.0, 0.12)])
	_lathe(m, t, shell, 30, sticker, ridge, Vector2(0.93, 1.1))
	var rim := PackedVector2Array([Vector2(0.098, -0.004), Vector2(0.112, -0.008), Vector2(0.113, -0.012), Vector2(0.098, -0.01)])
	_lathe(m, t, rim, 30, c.darkened(0.08), Callable(), Vector2(0.93, 1.1), true)
	# Front peak.
	var rows: Array[PackedVector3Array] = []
	for j in 4:
		var f := float(j) / 3.0
		var row := PackedVector3Array()
		for i in 9:
			var a := lerpf(PI * 0.5 - 0.75, PI * 0.5 + 0.75, float(i) / 8.0)
			var r := lerpf(0.1, 0.15 - absf(a - PI * 0.5) * 0.04, f)
			row.append(t * Vector3(cos(a) * r * 0.93, -0.006 - f * f * 0.012, -sin(a) * r * 1.1))
		rows.append(row)
	m.use(MeshKit.CLOTH)
	m.grid(rows, c.darkened(0.04), false, true)
	m.use(MeshKit.SOLID)
	var inside := PackedVector2Array([Vector2(0.09, -0.012), Vector2(0.09, 0.006)])
	_lathe(m, t, inside, 24, Color("2a2a2a"), Callable(), Vector2(0.93, 1.05))


## Jesse's baseball cap turned backwards: six panels, a button, the bill at
## the back and hair poking out of the strap gap over his forehead.
static func _cap_back(m: NpcMesh, l: Dictionary) -> void:
	var c: Color = l["hat_color"]
	var t := Transform3D(Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.UP, PI), Vector3(0, 0.11, 0.0))
	var dome := PackedVector2Array([Vector2(0.088, -0.006), Vector2(0.089, 0.028), Vector2(0.078, 0.066), Vector2(0.05, 0.088),
		Vector2(0.0, 0.094)])
	var panels := func(p: Vector3, _u: float, v: float) -> Color:
		var local := t.affine_inverse() * p
		var a := fposmod(v * 6.0, 1.0)
		var cc := c.lerp(c.darkened(0.15), NpcMesh.noise3(p * 30.0) * 0.5)
		if a < 0.06:
			cc = cc.darkened(0.25)
		# The strap gap (at the cap's back, now over the forehead).
		if local.z > 0.05 and absf(local.x) < 0.03 and local.y < 0.028:
			cc = Color(l["hair"]).darkened(0.1)
		return cc
	_lathe(m, t, dome, 30, panels, Callable(), Vector2(0.94, 1.04))
	m.ellipsoid(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.095, 0)), Vector3(0.008, 0.004, 0.008), c.darkened(0.2), 3, 8)
	var rows: Array[PackedVector3Array] = []
	for j in 4:
		var f := float(j) / 3.0
		var row := PackedVector3Array()
		for i in 11:
			var g := float(i) / 10.0
			var a := lerpf(PI * 0.5 - 0.95, PI * 0.5 + 0.95, g)
			var r := lerpf(0.086, 0.158 - pow(absf(g - 0.5) * 2.0, 2.0) * 0.05, f)
			var curve := pow(absf(g - 0.5) * 2.0, 2.0) * 0.012 * f
			row.append(t * Vector3(cos(a) * r * 0.94, -0.004 - curve - f * 0.006, -sin(a) * r * 1.04))
		rows.append(row)
	m.use(MeshKit.CLOTH)
	m.grid(rows, func(_p: Vector3, u: float, _v: float) -> Color:
		return c.darkened(0.12) if u > 0.85 else c.darkened(0.05), false, true)
	m.use(MeshKit.SOLID)
	var tuft := NpcFace.surface_at(l, 0.0, 0.12) + Vector3(0, 0.004, -0.012)
	var hair: Color = l["hair"]
	for i in 4:
		var x := (float(i) - 1.5) * 0.012
		m.tube(PackedVector3Array([tuft + Vector3(x, 0, 0.004), tuft + Vector3(x * 1.3, 0.008, -0.012), tuft + Vector3(x * 1.6, -0.006, -0.02)]),
			PackedFloat32Array([0.007, 0.005, 0.0]), 6, hair.lightened(0.05 * i), true, false, 0.3, Vector3.FORWARD)


## The hiker's knit beanie: ribbed folded cuff, slouching back.
static func _beanie(m: NpcMesh, l: Dictionary) -> void:
	var c: Color = l["hat_color"]
	var t := _hat_xf(-0.08, 0.1)
	var knit := PackedVector2Array([Vector2(0.088, -0.006), Vector2(0.091, 0.012), Vector2(0.091, 0.034), Vector2(0.087, 0.04),
		Vector2(0.087, 0.07), Vector2(0.077, 0.1), Vector2(0.05, 0.122), Vector2(0.0, 0.128)])
	var slouch := func(q: Vector3, _a: float) -> Vector3:
		return q + Vector3(0, 0, smoothstep(0.06, 0.125, q.y) * 0.022)
	_lathe(m, t, knit, 30, func(p: Vector3, _u: float, v: float) -> Color:
		var local := t.affine_inverse() * p
		var rib := fposmod(v * 60.0, 1.0) < 0.5
		if local.y < 0.038:
			return c.darkened(0.14) if rib else c
		return c.darkened(0.08) if fposmod(local.y * 160.0, 1.0) < 0.3 else c, slouch)


## Silo's headset: padded band over the head, green ear cups, boom mic.
static func _headset(m: NpcMesh, l: Dictionary) -> void:
	var band_c: Color = l["hat_color"]
	var cup_c := Color("4e5a3a")
	var arc := PackedVector3Array()
	for i in 13:
		var a := PI * float(i) / 12.0
		arc.append(Vector3(-cos(a) * 0.094, 0.06 + sin(a) * 0.128, 0.012))
	m.tube(arc, PackedFloat32Array([0.009]), 8, band_c, true, true, 0.4, Vector3.FORWARD)
	var pad := PackedVector3Array()
	for i in 5:
		var a := lerpf(PI * 0.3, PI * 0.7, float(i) / 4.0)
		pad.append(Vector3(-cos(a) * 0.09, 0.06 + sin(a) * 0.124, 0.012))
	m.tube(pad, PackedFloat32Array([0.012]), 8, Color("1e1e1e"), true, true, 0.3, Vector3.FORWARD)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.084, NpcFace.EYE_Y - 0.012, 0.012)
		m.tube(PackedVector3Array([at, at + Vector3(side * 0.03, 0, 0)]), PackedFloat32Array([0.036, 0.033]), 16, cup_c, true)
		m.tube(PackedVector3Array([at - Vector3(side * 0.004, 0, 0), at + Vector3(side * 0.004, 0, 0)]), PackedFloat32Array([0.036]),
			14, Color("1a1a1a"), false)
		m.tube(PackedVector3Array([at + Vector3(side * 0.03, 0.03, 0), at + Vector3(side * 0.016, 0.06, 0)]),
			PackedFloat32Array([0.006]), 6, Color("8a8a84"), true)
	var mic_root := Vector3(-0.112, NpcFace.EYE_Y - 0.02, 0.0)
	var mic := NpcFace.surface_at(l, -0.026, NpcFace.MOUTH_Y + 0.002) + Vector3(-0.006, 0, -0.014)
	m.tube(NpcMesh.spline(PackedVector3Array([mic_root, mic_root + Vector3(0.0, -0.03, -0.05), mic + Vector3(-0.015, 0, 0)]), 3),
		PackedFloat32Array([0.0032]), 5, Color("1a1a1a"))
	m.ellipsoid(Transform3D(Basis.IDENTITY, mic), Vector3(0.013, 0.009, 0.009), Color("2a2a2a"), 4, 8)


## A gauze bandage wrapped round the head, blood seeping through.
static func _bandage(m: NpcMesh, l: Dictionary) -> void:
	var gauze := Color("e6e0d2")
	var h := _thickness(str(l["hair_style"]))
	for wrap: Array in [[0.11, 0.0, 0.016], [0.125, 0.12, 0.013]]:
		var y0 := float(wrap[0])
		var tilt := float(wrap[1])
		var rows: Array[PackedVector3Array] = []
		for dy: float in [-1.0, -0.8, 0.8, 1.0]:
			var row := PackedVector3Array()
			for i in 30:
				var theta := TAU * float(i) / 30.0 - PI
				var y := y0 + sin(theta) * tilt * 0.08 + dy * float(wrap[2])
				var phi := asin(clampf((y - NpcFace.O.y) / NpcFace.RY_UP, -0.95, 0.95))
				var grow := (h + 0.009) if absf(dy) < 0.9 else (h + 0.004)
				row.append(scalp(l, theta, phi, grow))
			rows.append(row)
		m.grid(rows, func(p: Vector3, u: float, _v: float) -> Color:
			var cc := gauze.darkened(0.1 * NpcMesh.noise3(p * 25.0) + (0.1 if u < 0.2 or u > 0.8 else 0.0))
			var blood := exp(-pow((p.x + 0.055) / 0.03, 2.0) - pow((p.z + 0.04) / 0.05, 2.0))
			cc = cc.lerp(Color("7a1a14"), smoothstep(0.25, 0.7, blood + NpcMesh.noise3(p * 30.0) * 0.3))
			return cc, true, false)
	var knot := scalp(l, PI * 0.85, 0.35, h + 0.008)
	m.ellipsoid(Transform3D(Basis.IDENTITY, knot), Vector3(0.012, 0.009, 0.01), gauze.darkened(0.06), 4, 8)
