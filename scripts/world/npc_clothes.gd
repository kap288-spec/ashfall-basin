class_name NpcClothes
extends RefCounted
## What people wear (see NpcLooks): the colors and patterns of shirts,
## sleeves and trousers (folds and wrinkles as darker bands), the garment
## shells worn over the shirt (open jackets, vests, coats, cardigans), with
## real hems, collars and lapels, and everything strapped, buckled or hung
## on a person: belts, pockets, knives, the ranger's radio, the hiker's pack,
## Rook's teeth and bones. NpcBody calls in here while it builds each part.

const SHELL_RING := 30


# --- Garment facts -------------------------------------------------------------

## True if the shirt hangs loose over the belt.
static func untucked(l: Dictionary) -> bool:
	return str(l["shirt_style"]) in ["hoodie", "fleece", "plain", "henley"]


## Points per torso ring: more for plaid so the checks stay crisp.
static func ring_points(l: Dictionary) -> int:
	return 36 if str(l["shirt_style"]) == "plaid" else 30


## True if the jacket has sleeves (so the arms wear it).
static func sleeved_jacket(l: Dictionary) -> bool:
	return str(l["jacket"]) in ["open", "flight", "suit", "coat", "cardigan", "canvas"]


## How much thicker than the bare arm the outer sleeve is.
static func sleeve_extra(l: Dictionary) -> float:
	match str(l["jacket"]):
		"flight": return 0.015
		"coat": return 0.02
		"canvas": return 0.015
		"cardigan": return 0.013
		"suit": return 0.011
		"open": return 0.01
	return 0.008 if str(l["shirt_style"]) in ["hoodie", "fleece"] else 0.005


## Where the sleeve ends down the forearm (1 = at the wrist).
static func sleeve_end(l: Dictionary) -> float:
	if not sleeved_jacket(l) and str(l["sleeves"]) == "rolled":
		return 0.42
	if NpcLooks.has(l, "bandage_arm") or str(l["sleeves"]) == "rolled":
		return 0.4
	return 0.97 if str(l["jacket"]) == "flight" else 0.93


static func _outer_sleeve(l: Dictionary) -> Color:
	return l["jacket_color"] if sleeved_jacket(l) else l["shirt"]


static func _thickness(kind: String) -> float:
	match kind:
		"vest": return 0.017
		"hivis": return 0.012
		"open": return 0.011
		"flight": return 0.022
		"suit": return 0.012
		"coat": return 0.03
		"cardigan": return 0.015
		"canvas": return 0.02
	return 0.012


static func _hem_y(kind: String) -> float:
	match kind:
		"vest": return 0.95
		"hivis": return 0.98
		"open": return 0.89
		"flight": return 1.0
		"suit": return 0.83
		"coat": return 0.47
		"cardigan": return 0.86
		"canvas": return 0.92
	return 0.95


## Half the front opening of a jacket at height `y` (radians around the
## front; 0 is closed).
static func _opening(kind: String, y: float, s: float) -> float:
	var top := smoothstep(1.3 * s, 1.5 * s, y)
	match kind:
		"vest": return lerpf(0.32, 0.78, top)
		"hivis": return lerpf(0.26, 0.8, top)
		"open": return lerpf(0.36, 0.62, top)
		"canvas": return lerpf(0.42, 0.66, top)
		"cardigan": return lerpf(0.3, 0.8, smoothstep(1.15 * s, 1.5 * s, y))
		"flight": return lerpf(0.0, 0.42, smoothstep(1.36 * s, 1.5 * s, y))
		"suit": return lerpf(0.0, 0.78, smoothstep(1.1 * s, 1.47 * s, y))
		"coat": return 0.0 if y > 1.0 * s else 0.12 + (1.0 * s - y) * 0.75
	return 0.3


# --- Patterns and folds --------------------------------------------------------

## Buffalo/flannel check: `around` and `p.y` in meters on the cloth.
static func plaid(p: Vector3, around: float, base: Color, dark: Color, line: Color, period: float = 0.085) -> Color:
	var hu := fposmod(around / period, 1.0)
	var vu := fposmod(p.y / period, 1.0)
	var h := hu < 0.42
	var v := vu < 0.42
	var c := base
	if h and v:
		c = dark
	elif h or v:
		c = base.lerp(dark, 0.5)
	if line.a > 0.0 and ((hu > 0.7 and hu < 0.76) or (vu > 0.7 and vu < 0.76)):
		c = c.lerp(line, 0.55)
	return c


## Darkening for creases: thin noisy bands along a direction, 0..1.
static func crease(p: Vector3, along: Vector3, freq: float, width: float) -> float:
	var n := NpcMesh.noise3(p * freq * 0.35)
	var x := p.dot(along) * freq + n * 2.2
	var band := absf(fposmod(x, 1.0) - 0.5) * 2.0
	return smoothstep(1.0 - width, 1.0, band)


## The angle (0 right, PI/2 front) of a torso point around the spine.
static func torso_angle(p: Vector3, sk: Dictionary) -> float:
	var cz := NpcBody.hunch_z(sk, p.y)
	return atan2(-(p.z - cz), p.x)


## Worn spots, blood and dirt common to every garment.
static func _wear(c: Color, p: Vector3, l: Dictionary) -> Color:
	var dirt: float = l["dirt"]
	if dirt > 0.0:
		var n := NpcMesh.noise3(p * 6.0)
		c = c.lerp(Color("4a3e30"), smoothstep(0.5, 0.85, n) * dirt * 0.45)
	return c


# --- Shirt -------------------------------------------------------------------

## Per-quad color of the torso (the shirt): pattern, placket, pockets,
## creases at the waist and under the arms, tears and blood.
static func shirt_color(l: Dictionary, sk: Dictionary) -> Callable:
	var style := str(l["shirt_style"])
	var base: Color = l["shirt"]
	var dark: Color = l["plaid_dark"]
	var line: Color = l["plaid_line"]
	var s: float = sk["s"]
	var waist: float = sk["waist_y"]
	var torn := NpcLooks.has(l, "torn")
	var tucked := not untucked(l)
	return func(p: Vector3, _u: float, _v: float) -> Color:
		var a := torso_angle(p, sk)
		var front := sin(a)
		var c := base
		if style == "plaid":
			c = plaid(p, a * 0.16, base, dark, line)
		elif style == "fleece":
			c = base.lerp(base.lightened(0.06), NpcMesh.noise3(p * 9.0) * 0.5)
		if front > 0.97 and style in ["uniform", "dress", "chambray", "blouse", "plaid", "henley"]:
			# Button placket down the front.
			if style != "henley" or p.y > 1.36 * s:
				c = c.darkened(0.12)
		if style == "hoodie" and front > 0.4 and p.y > 1.04 * s and p.y < 1.2 * s:
			# Kangaroo pocket.
			var half := 0.11 - (p.y - 1.04 * s) * 0.35
			var x := absf(p.x)
			if x < half:
				c = c.darkened(0.06)
				if x > half - 0.008 or p.y > 1.19 * s:
					c = c.darkened(0.18)
		if style in ["hoodie", "fleece", "plain", "henley"] and p.y < 0.955 * s:
			c = c.darkened(0.1)
		# Bunching over the belt and creases under the arms.
		if tucked and p.y > waist - 0.06 and p.y < waist + 0.06:
			c = c.darkened(0.16 * crease(p, Vector3(1, 0.2, 0).normalized(), 22.0, 0.3))
		if absf(cos(a)) > 0.7 and p.y > 1.22 * s and p.y < 1.4 * s:
			c = c.darkened(0.14 * crease(p, Vector3(0, 1, 0.6).normalized(), 30.0, 0.35))
		if front < -0.5 and p.y > 1.12 * s and p.y < 1.3 * s:
			c = c.darkened(0.08 * crease(p, Vector3(0.3, 1, 0).normalized(), 18.0, 0.3))
		if torn:
			c = _torn(c, p, a, l, s)
		return _wear(c, p, l)


## Torn and bloodied cloth over the ribs (the injured look).
static func _torn(c: Color, p: Vector3, a: float, l: Dictionary, s: float) -> Color:
	var center := Vector3(0.07, 1.2 * s, 0.0)
	var d := Vector2((p.x - center.x) * 1.2, (p.y - center.y) * 0.9).length() + NpcMesh.noise3(p * 40.0) * 0.03
	if sin(a) > 0.0:
		if d < 0.045:
			return NpcFace.skin_color(l).lerp(Color("7a1a16"), 0.55 + NpcMesh.noise3(p * 80.0) * 0.4)
		if d < 0.06:
			return Color("4a1410")
		if d < 0.12:
			return c.lerp(Color("6e1a14"), smoothstep(0.12, 0.06, d) * 0.85)
	var drip := NpcMesh.noise3(Vector3(p.x * 30.0, p.y * 6.0, p.z * 30.0))
	if p.y < 1.15 * s and drip > 0.72 and sin(a) > 0.2:
		return c.lerp(Color("7a2018"), 0.6)
	return c


# --- Sleeves -------------------------------------------------------------------

## Whether the sleeves show the shirt's check (painted crisp, per quad).
static func plaid_sleeves(l: Dictionary) -> bool:
	return not sleeved_jacket(l) and str(l["shirt_style"]) == "plaid"


## Per-quad color of a sleeve: the outer garment's color or check, elbow
## creases, a ranger's shoulder patch, blood on the cuffs.
static func sleeve_color(l: Dictionary, sk: Dictionary, side: float, upper: bool) -> Callable:
	var base := _outer_sleeve(l)
	var jacket := str(l["jacket"]) if sleeved_jacket(l) else ""
	var plaid_arm := jacket == "" and str(l["shirt_style"]) == "plaid"
	var dark: Color = l["plaid_dark"]
	var line: Color = l["plaid_line"]
	var n := "_l" if side < 0.0 else "_r"
	var top: Vector3 = sk["shoulder" + n] if upper else sk["elbow" + n]
	var elbow: Vector3 = sk["elbow" + n]
	var wrist: Vector3 = sk["wrist" + n]
	var patch := upper and side < 0.0 and NpcLooks.has(l, "patches") and str(l["name"]) == "ranger"
	var blood := not upper and NpcLooks.has(l, "blood_cuffs")
	var coat := jacket == "coat"
	return func(p: Vector3, _u: float, v: float) -> Color:
		var a := v * TAU
		var c := base
		if plaid_arm:
			c = plaid(p, a * 0.05, base, dark, line)
		elif coat:
			c = _hide(p, a * 0.05, base)
		elif jacket == "cardigan":
			c = base.lerp(base.darkened(0.08), NpcMesh.noise3(p * Vector3(14, 3, 14)) * 0.6)
		# Creases on the inside of the elbow.
		var de := p.y - elbow.y
		if absf(de) < 0.07 and sin(a) > -0.2:
			c = c.darkened(0.18 * crease(p, Vector3(0.2, 1, 0).normalized(), 40.0, 0.4) * (1.0 - absf(de) / 0.07))
		# Bunching just above the cuff.
		if not upper and p.y < wrist.y + 0.09:
			c = c.darkened(0.12 * crease(p, Vector3(0.1, 1, 0.3).normalized(), 45.0, 0.3))
		if patch and absf(p.y - (top.y - 0.07)) < 0.032 and cos(a) * side > 0.55:
			c = Color("5a5a3a") if absf(p.y - (top.y - 0.07)) < 0.022 else Color("c8a850")
		if blood and p.y < wrist.y + 0.07:
			var spot := NpcMesh.noise3(p * 70.0)
			if spot > 0.5:
				c = c.lerp(Color("5a1210"), smoothstep(0.5, 0.75, spot) * 0.9)
		return _wear(c, p, l)


## The cuff at the end of a sleeve: a band (ribbed on knits and the flight
## jacket), a shirt cuff peeking out of a suit, or a thick rolled sleeve.
static func cuff(m: NpcMesh, l: Dictionary, sk: Dictionary, side: float, top: Vector3, length: float, end: float,
		last: Array) -> void:
	var y := top.y - end * length
	var w := float(last[1]) + 0.004
	var f := float(last[2]) + 0.004
	var b := float(last[3]) + 0.004
	var c := _outer_sleeve(l)
	var jacket := str(l["jacket"])
	if end < 0.6:
		# Rolled sleeve: a fat roll of cloth.
		var roll: Array[Dictionary] = [
			NpcMesh.key(Vector3(top.x, y + 0.026, top.z), w - 0.004, f - 0.004, b - 0.004),
			NpcMesh.key(Vector3(top.x, y + 0.016, top.z), w + 0.006, f + 0.006, b + 0.006),
			NpcMesh.key(Vector3(top.x, y - 0.006, top.z), w + 0.008, f + 0.008, b + 0.008),
			NpcMesh.key(Vector3(top.x, y - 0.022, top.z), w + 0.002, f + 0.002, b + 0.002),
			NpcMesh.key(Vector3(top.x, y - 0.03, top.z), w - 0.008, f - 0.008, b - 0.008),
		]
		var inner: Color = l["shirt"]
		m.grid(NpcMesh.loft_keys(roll, 2, NpcBody.LIMB_RING), func(p: Vector3, _u: float, _v: float) -> Color:
			return inner.darkened(0.14 * smoothstep(0.0, 0.02, absf(p.y - y + 0.004))), true, false, true, true)
		return
	var rib := jacket in ["flight", "cardigan"] or str(l["shirt_style"]) in ["hoodie", "fleece"]
	var cuff_c := c.darkened(0.1)
	if jacket == "flight":
		cuff_c = Color("3a2a22")
	var keys: Array[Dictionary] = [
		NpcMesh.key(Vector3(top.x, y + 0.04, top.z), w - 0.002, f - 0.002, b - 0.002),
		NpcMesh.key(Vector3(top.x, y + 0.035, top.z), w + 0.002, f + 0.002, b + 0.002),
		NpcMesh.key(Vector3(top.x, y, top.z), w + 0.002, f + 0.002, b + 0.002),
		NpcMesh.key(Vector3(top.x, y - 0.004, top.z), w - 0.01, f - 0.01, b - 0.01),
	]
	var blood := NpcLooks.has(l, "blood_cuffs")
	m.grid(NpcMesh.loft_keys(keys, 1, NpcBody.LIMB_RING), func(p: Vector3, _u: float, v: float) -> Color:
		var cc := cuff_c
		if rib and fposmod(v * NpcBody.LIMB_RING, 1.0) < 0.5:
			cc = cc.darkened(0.12)
		if blood and NpcMesh.noise3(p * 60.0) > 0.45:
			cc = cc.lerp(Color("4a100e"), 0.85)
		return cc, true, true, false, false)
	if jacket == "suit":
		# White shirt cuff showing below the jacket sleeve.
		var shirt: Color = l["shirt"]
		var sc: Array[Dictionary] = [
			NpcMesh.key(Vector3(top.x, y + 0.01, top.z), w - 0.012, f - 0.012, b - 0.012),
			NpcMesh.key(Vector3(top.x, y - 0.014, top.z), w - 0.011, f - 0.011, b - 0.011),
			NpcMesh.key(Vector3(top.x, y - 0.018, top.z), w - 0.018, f - 0.018, b - 0.018),
		]
		m.grid(NpcMesh.loft_keys(sc, 1, NpcBody.LIMB_RING), shirt, true, true, false, false)


# --- Trousers ------------------------------------------------------------------

static func pants_extra(l: Dictionary) -> float:
	match str(l["pants_style"]):
		"cargo": return 0.01
		"patched": return 0.012
		"slacks": return 0.006
	return 0.004


## Height of the trouser hem above the ground.
static func pants_hem(l: Dictionary, sk: Dictionary) -> float:
	if Color(l["skirt"]).a > 0.0:
		return 0.2
	match str(l["boot_style"]):
		"wrapped": return 0.27
		"dress": return 0.045
		"hiking", "work": return 0.1
	return 0.08


## Per-quad color of the trousers (or the stockings under a skirt): denim
## wear, seams, creases behind the knee and stacked at the hem.
static func pants_color(l: Dictionary, sk: Dictionary, seat: bool, side: float = 0.0) -> Callable:
	var base: Color = l["pants"]
	var style := str(l["pants_style"])
	var s: float = sk["s"]
	var skirt := Color(l["skirt"]).a > 0.0
	var n := "_l" if side < 0.0 else "_r"
	var knee_y: float = (sk["knee" + n] as Vector3).y if not seat else 0.0
	var hem := pants_hem(l, sk)
	return func(p: Vector3, _u: float, v: float) -> Color:
		var a := v * TAU
		var c := base
		if skirt:
			return base.darkened(0.08) if fposmod(p.y * 40.0, 1.0) < 0.2 else base
		if style == "jeans":
			# Worn paler down the front of the thigh and over the knee.
			if not seat and sin(a) > 0.0:
				var fade := smoothstep(0.0, 0.9, sin(a)) * exp(-pow((p.y - knee_y - 0.08) / 0.2, 2.0))
				c = c.lerp(base.lightened(0.22), fade * (0.55 + 0.25 * NpcMesh.noise3(p * 6.0)))
			if absf(cos(a) - side) < 0.06 and not seat:
				c = c.lightened(0.12)
		elif style == "slacks" and not seat and sin(a) > 0.985:
			c = c.lightened(0.14)
		elif style == "patched":
			c = _hide(p, a * 0.07, base)
		if seat:
			var front := sin(torso_angle(p, sk))
			if front > 0.97 and p.y > 0.86 * s:
				c = c.darkened(0.22)
			if absf(cos(torso_angle(p, sk))) > 0.55 and front > 0.1 and p.y > 0.95 * s and p.y < 1.03 * s:
				var slant := (p.y - 0.95 * s) - (absf(p.x) - 0.11) * 0.9
				if absf(slant) < 0.006:
					c = c.darkened(0.3)
		else:
			if sin(a) < -0.3 and absf(p.y - knee_y) < 0.06:
				c = c.darkened(0.2 * crease(p, Vector3(0.1, 1, 0), 45.0, 0.45))
			if sin(a) > 0.3 and p.y > knee_y + 0.06 and p.y < knee_y + 0.3:
				c = c.darkened(0.1 * crease(p, Vector3(0.5, 1, 0).normalized(), 25.0, 0.3))
			if p.y < hem + 0.1:
				c = c.darkened(0.16 * crease(p, Vector3(0.15, 1, 0.2).normalized(), 50.0, 0.35))
		return _wear(c, p, l)


## A hide coat or patched trousers: patches in other skins and dark
## stitching round them.
static func _hide(p: Vector3, around: float, base: Color) -> Color:
	var cw := 0.15
	var ch := 0.2
	var cell := Vector2(floorf(around / cw), floorf(p.y / ch))
	var h := fposmod(sin(cell.x * 12.9898 + cell.y * 78.233) * 43758.5453, 1.0)
	var c := base.lerp(base.darkened(0.2), NpcMesh.noise3(p * 5.0) * 0.6)
	if h > 0.68:
		var fx := fposmod(around / cw, 1.0)
		var fy := fposmod(p.y / ch, 1.0)
		var inset := minf(minf(fx, 1.0 - fx), minf(fy, 1.0 - fy))
		if inset > 0.1:
			var tones: Array[Color] = [Color("7a5e40"), Color("4a3a2a"), Color("8a765a"), Color("5e4630")]
			c = tones[int(h * 97.0) % tones.size()]
			c = c.lerp(c.darkened(0.15), NpcMesh.noise3(p * 7.0))
		elif inset > 0.05:
			c = Color("2a1e14")
	return c


# --- Garment shells ------------------------------------------------------------

## The torso's extras: collars, the jacket or vest worn over the shirt, and
## what hangs on the chest and back.
static func torso_details(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var kind := str(l["jacket"])
	var style := str(l["shirt_style"])
	_shirt_collar(m, l, sk, style, kind)
	if kind != "":
		_shell(m, l, sk, kind)
	if NpcLooks.has(l, "tie"):
		_tie(m, l, sk)
	if NpcLooks.has(l, "badge"):
		_badge(m, l, sk)
	if NpcLooks.has(l, "radio"):
		_radio(m, l, sk)
	if NpcLooks.has(l, "scarf"):
		_scarf(m, l, sk)
	if NpcLooks.has(l, "pack"):
		_pack(m, l, sk)
	if NpcLooks.has(l, "teeth"):
		_teeth(m, l, sk)
	if NpcLooks.has(l, "bones"):
		_bones(m, l, sk)
	if NpcLooks.has(l, "notebook"):
		_notebook(m, l, sk)


## A jacket, vest or coat over the shirt: an open-fronted shell from its hem
## to the neck with a thickened edge, plus its collar, pockets and trim.
static func _shell(m: NpcMesh, l: Dictionary, sk: Dictionary, kind: String) -> void:
	var s: float = sk["s"]
	var t := _thickness(kind)
	var hem := _hem_y(kind) * s
	var hp: float = sk["hp"]
	var belly: float = l["belly"]
	var hipw := 0.168 * hp + t + 0.006
	var keys: Array[Dictionary] = []
	if kind == "coat":
		keys.append(NpcMesh.key(Vector3(0, hem, 0.012), hipw + 0.08, 0.16, 0.17))
		keys.append(NpcMesh.key(Vector3(0, 0.66 * s, 0.012), hipw + 0.055, 0.14, 0.155))
		keys.append(NpcMesh.key(Vector3(0, 0.85 * s, 0.01), hipw + 0.025, 0.112 + t, 0.13 + t))
	elif hem < 0.97 * s:
		var flare := 0.014 if kind != "suit" else 0.006
		keys.append(NpcMesh.key(Vector3(0, hem, 0.008), hipw + flare, 0.094 + belly * 0.6 + t + flare, 0.108 + t + flare))
		if hem < 0.9 * s:
			keys.append(NpcMesh.key(Vector3(0, 0.92 * s, 0.008), hipw + 0.004, 0.096 + belly * 0.6 + t, 0.108 + t))
	for k: Dictionary in NpcBody.torso_keys(l, sk, t, false):
		var y: float = (k["p"] as Vector3).y
		if y >= maxf(hem, 0.99 * s) - 0.001:
			if kind in ["vest", "hivis"] and y > 1.49 * s:
				continue
			keys.append(k)
	var shape := NpcBody.torso_shape(l, sk)
	var rows: Array[PackedVector3Array] = []
	var left_edge := PackedVector3Array()
	var right_edge := PackedVector3Array()
	var ks := NpcMesh.interp_keys(keys, 2 if kind == "coat" else 3)
	for k: Dictionary in ks:
		var y: float = (k["p"] as Vector3).y
		var h := _opening(kind, y, s)
		var a0 := PI * 0.5 + h
		var a1 := PI * 0.5 - h + TAU
		var row := NpcMesh.ring_arc(k, SHELL_RING, a0, a1)
		var u: float = k["u"]
		for i in row.size():
			var a := lerpf(a0, a1, float(i) / float(SHELL_RING - 1))
			var q: Vector3 = shape.call(row[i], a, u)
			# Hems ripple a little; long coats hang in loose folds.
			var ripple := (1.0 - u) * (1.0 - u)
			if kind == "coat":
				ripple = smoothstep(0.55, 0.0, u) * 2.2
			var out := Vector3(q.x, 0, q.z - (k["p"] as Vector3).z).normalized()
			q += out * sin(a * 7.0 + y * 9.0) * 0.006 * ripple
			row[i] = q
		left_edge.append(row[0])
		right_edge.append(row[row.size() - 1])
		rows.append(row)
	m.use(MeshKit.CLOTH)
	m.grid(rows, _shell_color(l, sk, kind), false, kind == "hivis")
	m.use(MeshKit.SOLID)
	var trim := _trim_color(l, kind)
	var edge_r := 0.0055 if kind != "coat" else 0.008
	m.tube(_every_other(left_edge), PackedFloat32Array([edge_r]), 6, trim, true, true, 0.3)
	m.tube(_every_other(right_edge), PackedFloat32Array([edge_r]), 6, trim, true, true, 0.3)
	m.tube(_every_other(rows[0]), PackedFloat32Array([edge_r]), 6, trim.darkened(0.05), true, true, 0.3)
	match kind:
		"suit":
			_lapels(m, l, sk, ks, t)
			_pocket_flap(m, l, sk, keys, 0.1, 0.9 * s, 0.13, 0.03, l["jacket_color"])
			_pocket_flap(m, l, sk, keys, -0.1, 0.9 * s, 0.13, 0.03, l["jacket_color"])
			if NpcLooks.has(l, "pocket_square"):
				_pocket_square(m, l, sk, keys)
			_button(m, l, sk, keys, 1.1 * s, Color("1a1a1e"))
		"flight":
			_fur_collar(m, l, sk, t)
			_zip(m, l, sk, keys)
		"coat":
			_mantle(m, l, sk, t)
			_rope_belt(m, l, sk, keys)
			if NpcLooks.has(l, "fringe"):
				_fringe(m, rows[0], Color(l["jacket_color"]).darkened(0.15), 0.09)
		"vest":
			_pocket_flap(m, l, sk, keys, 0.1, 1.04 * s, 0.1, 0.035, Color(l["jacket_color"]).darkened(0.08))
			_pocket_flap(m, l, sk, keys, -0.1, 1.04 * s, 0.1, 0.035, Color(l["jacket_color"]).darkened(0.08))
			_pocket_flap(m, l, sk, keys, -0.085, 1.3 * s, 0.07, 0.03, Color(l["jacket_color"]).darkened(0.08))
			_stand_collar(m, l, sk, t, Color(l["jacket_color"]).darkened(0.1), 0.028)
		"hivis":
			_pocket_flap(m, l, sk, keys, -0.085, 1.3 * s, 0.08, 0.05, Color(l["jacket_color"]).darkened(0.12))
		"canvas":
			_pocket_flap(m, l, sk, keys, 0.1, 1.31 * s, 0.075, 0.03, Color(l["jacket_color"]).darkened(0.1))
			_spread_collar(m, l, sk, t + 0.006, Color("5a3a22"), 0.05)
		"open":
			_spread_collar(m, l, sk, t + 0.004, l["jacket_color"], 0.042)
			_pocket_flap(m, l, sk, keys, 0.085, 1.31 * s, 0.065, 0.025, Color(l["jacket_color"]).darkened(0.12))
			_pocket_flap(m, l, sk, keys, -0.085, 1.31 * s, 0.065, 0.025, Color(l["jacket_color"]).darkened(0.12))
		"cardigan":
			_buttons_down(m, l, sk, ks)
			_pocket_flap(m, l, sk, keys, 0.1, 0.95 * s, 0.09, 0.09, Color(l["jacket_color"]).darkened(0.05))
			_pocket_flap(m, l, sk, keys, -0.1, 0.95 * s, 0.09, 0.09, Color(l["jacket_color"]).darkened(0.05))


## Every other point of a path, keeping both ends (trims need fewer rings).
static func _every_other(path: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, path.size(), 2):
		out.append(path[i])
	if path.size() % 2 == 0:
		out.append(path[path.size() - 1])
	return out


static func _trim_color(l: Dictionary, kind: String) -> Color:
	var c: Color = l["jacket_color"]
	match kind:
		"hivis": return Color("e8862a")
		"cardigan": return c.darkened(0.1)
		"coat": return c.darkened(0.22)
		"suit": return c.lightened(0.04)
		"flight": return Color("3a2a22")
	return c.darkened(0.14)


## Per-quad color of a garment shell.
static func _shell_color(l: Dictionary, sk: Dictionary, kind: String) -> Callable:
	var base: Color = l["jacket_color"]
	var trim: Color = l["jacket_trim"]
	var s: float = sk["s"]
	var waist: float = sk["waist_y"]
	var hem := _hem_y(kind) * s
	return func(p: Vector3, _u: float, _v: float) -> Color:
		var a := torso_angle(p, sk)
		var around := a * 0.17
		var c := base
		match kind:
			"coat":
				c = _hide(p, around, base)
			"cardigan":
				c = base.lerp(base.darkened(0.08), NpcMesh.noise3(p * Vector3(14, 3, 14)) * 0.6)
				if p.y < hem + 0.05:
					c = base.darkened(0.1)
			"hivis":
				var band := absf(p.y - 1.06 * s) < 0.022 or absf(p.y - 1.17 * s) < 0.022
				var strap := sin(a) > 0.3 and absf(absf(p.x) - 0.085) < 0.022 and p.y > 1.17 * s
				if band or strap:
					c = trim
			"flight":
				var sheen := NpcMesh.noise3(p * Vector3(5, 9, 5))
				c = base.lerp(base.lightened(0.14), smoothstep(0.55, 0.85, sheen) * 0.6)
				if p.y < hem + 0.05:
					c = Color("342620")
			"canvas":
				c = base.lerp(base.darkened(0.15), smoothstep(0.5, 0.9, NpcMesh.noise3(p * 7.0)) * 0.6)
			"vest":
				# Waxed canvas: darker, shinier wear.
				c = base.lerp(base.lightened(0.1), smoothstep(0.6, 0.9, NpcMesh.noise3(p * 7.0)) * 0.6)
			"suit":
				c = base.lerp(base.lightened(0.05), smoothstep(0.6, 0.9, NpcMesh.noise3(p * Vector3(4, 10, 4))))
		if kind == "suit" and sin(a) > 0.99 and p.y < 1.1 * s:
			c = c.darkened(0.25)
		# Folds: at the waist, under the arms, across the back.
		if kind not in ["hivis"]:
			if p.y > waist - 0.05 and p.y < waist + 0.1:
				c = c.darkened(0.14 * crease(p, Vector3(1, 0.25, 0).normalized(), 18.0, 0.3))
			if absf(cos(a)) > 0.7 and p.y > 1.2 * s and p.y < 1.4 * s:
				c = c.darkened(0.16 * crease(p, Vector3(0, 1, 0.5).normalized(), 24.0, 0.35))
			if sin(a) < -0.6 and p.y > 1.28 * s and p.y < 1.42 * s:
				c = c.darkened(0.08 * crease(p, Vector3(0.6, 1, 0).normalized(), 16.0, 0.3))
		if kind == "coat" and p.y < 1.0 * s:
			c = c.darkened(0.16 * crease(p, Vector3(1, 0.05, 0).normalized(), 12.0, 0.4))
		if p.y < hem + 0.012:
			c = c.darkened(0.12)
		return _wear(c, p, l)


## A rounded rectangle of cloth lying on a run of keys: pockets and flaps.
## (x, y) is its center on the front (+x is the figure's right).
static func _pocket_flap(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary], x: float, y: float,
		w: float, h: float, color: Color) -> void:
	var k := NpcMesh.key_at(keys, y)
	var a := acos(clampf(x / maxf(float(k["w"]), 0.01), -1.0, 1.0))
	var p := NpcMesh.key_point(k, a, 0.004)
	var n := (NpcMesh.key_point(k, a, 0.01) - NpcMesh.key_point(k, a, 0.0)).normalized()
	var basis := Basis.looking_at(-n, Vector3.UP)
	m.rbox(Transform3D(basis, p), Vector3(w, h, 0.008), color, 0.2, 4, 8, true)
	m.rbox(Transform3D(basis, p + Vector3(0, h * 0.5 - 0.004, 0) - n * 0.0005), Vector3(w + 0.004, 0.008, 0.01),
		color.darkened(0.2), 0.3, 3, 8, true)


## A small button at the front center at height `y`.
static func _button(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary], y: float, color: Color) -> void:
	var k := NpcMesh.key_at(keys, y)
	var p := NpcMesh.key_point(k, PI * 0.5, 0.004)
	m.ellipsoid(Transform3D(Basis.IDENTITY, p), Vector3(0.008, 0.008, 0.004), color, 4, 8)


## Buttons down the cardigan's left edge.
static func _buttons_down(m: NpcMesh, l: Dictionary, sk: Dictionary, ks: Array[Dictionary]) -> void:
	var s: float = sk["s"]
	for y: float in [0.95, 1.05, 1.15, 1.25]:
		var k := NpcMesh.key_at(ks, y * s)
		var h := _opening("cardigan", y * s, s)
		var p := NpcMesh.key_point(k, PI * 0.5 + h + 0.08, 0.005)
		m.ellipsoid(Transform3D(Basis.IDENTITY, p), Vector3(0.007, 0.007, 0.004), Color("d8ccb0"), 3, 6)


## The zip down the front of the flight jacket, with its pull.
static func _zip(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary]) -> void:
	var s: float = sk["s"]
	var k := NpcMesh.key_at(keys, 1.36 * s)
	var p := NpcMesh.key_point(k, PI * 0.5, 0.006)
	m.rbox(Transform3D(Basis.IDENTITY, p + Vector3(0, -0.012, 0)), Vector3(0.012, 0.026, 0.006), Color("b8b0a0"), 0.4, 3, 6)


## Notched suit lapels folded back over the chest.
static func _lapels(m: NpcMesh, l: Dictionary, sk: Dictionary, ks: Array[Dictionary], t: float) -> void:
	var s: float = sk["s"]
	var c := Color(l["jacket_color"]).lightened(0.06)
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for k: Dictionary in ks:
			var y: float = (k["p"] as Vector3).y
			if y < 1.1 * s or y > 1.49 * s:
				continue
			var h := _opening("suit", y, s)
			var width := lerpf(0.0, 0.42, smoothstep(1.1 * s, 1.4 * s, y)) * (1.0 - smoothstep(1.43 * s, 1.49 * s, y) * 0.6)
			if absf(y - 1.415 * s) < 0.012:
				width *= 0.45
			var edge := PI * 0.5 + side * -h
			if side < 0.0:
				rows.append(NpcMesh.ring_arc(k, 5, edge, edge + width + 0.001, 0.005))
			else:
				rows.append(NpcMesh.ring_arc(k, 5, edge - width - 0.001, edge, 0.005))
		m.use(MeshKit.CLOTH)
		m.grid(rows, c, false, true)
		m.use(MeshKit.SOLID)


## A white pocket square peeking from the left breast pocket.
static func _pocket_square(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary]) -> void:
	var s: float = sk["s"]
	_pocket_flap(m, l, sk, keys, -0.09, 1.31 * s, 0.075, 0.012, Color(l["jacket_color"]).darkened(0.1))
	var k := NpcMesh.key_at(keys, 1.325 * s)
	var a := acos(clampf(-0.09 / float(k["w"]), -1.0, 1.0))
	var p := NpcMesh.key_point(k, a, 0.006)
	m.use(MeshKit.CLOTH)
	for off: float in [-0.015, 0.0, 0.015]:
		m.tri(p + Vector3(off - 0.012, 0, 0), p + Vector3(off + 0.012, 0, 0), p + Vector3(off * 1.3, 0.022 - absf(off), -0.002),
			Color("f2f0ea"), Vector3.FORWARD)
	m.use(MeshKit.SOLID)


## A shirt's own collar, or a hood, zip collar or crew neck, by style; hidden
## under some jackets' collars.
static func _shirt_collar(m: NpcMesh, l: Dictionary, sk: Dictionary, style: String, kind: String) -> void:
	var c: Color = l["shirt"]
	match style:
		"plaid", "uniform", "dress", "chambray", "blouse":
			if kind not in ["flight"]:
				_spread_collar(m, l, sk, 0.004, c if style != "plaid" else c.darkened(0.2), 0.038)
		"hoodie":
			_hood(m, l, sk)
		"fleece":
			_stand_collar(m, l, sk, 0.006, c.darkened(0.05), 0.045, true)
		"henley", "plain":
			_stand_collar(m, l, sk, 0.002, c.darkened(0.1), 0.012)


## A collar band standing up round the neck (zip-neck fleece, vests).
static func _stand_collar(m: NpcMesh, l: Dictionary, sk: Dictionary, t: float, c: Color, height: float,
		zip: bool = false) -> void:
	var neck: Vector3 = sk["neck"]
	var keys: Array[Dictionary] = [
		NpcMesh.key(neck + Vector3(0, -0.02, -0.006), 0.068 + t, 0.064 + t, 0.064 + t),
		NpcMesh.key(neck + Vector3(0, -0.02 + height, -0.004), 0.062 + t, 0.058 + t, 0.06 + t),
		NpcMesh.key(neck + Vector3(0, -0.017 + height, -0.004), 0.054 + t, 0.05 + t, 0.052 + t),
	]
	m.grid(NpcMesh.loft_keys(keys, 1, 22), func(p: Vector3, _u: float, v: float) -> Color:
		if zip and absf(v - 0.25) < 0.02:
			return Color("2a2a2a")
		return c, true, true)


## A folded shirt or jacket collar: a band round the neck folded down, its
## points lying on the chest, open at the throat.
static func _spread_collar(m: NpcMesh, l: Dictionary, sk: Dictionary, t: float, c: Color, depth: float) -> void:
	var neck: Vector3 = sk["neck"]
	var rows: Array[PackedVector3Array] = []
	var spec := [[-0.025, 0.068, 0.0], [0.012, 0.064, 0.0], [0.016, 0.072, 0.004], [-0.004, 0.084, 0.012],
		[-depth, 0.1, 0.022]]
	for r: Array in spec:
		var w := float(r[1]) + t
		var k := NpcMesh.key(neck + Vector3(0, float(r[0]), -0.004), w, w - 0.004, w - 0.002)
		var row := NpcMesh.ring_arc(k, 22, PI * 0.5 + 0.22, PI * 0.5 - 0.22 + TAU, float(r[2]))
		for i in row.size():
			var a := lerpf(PI * 0.5 + 0.22, PI * 0.5 - 0.22 + TAU, float(i) / 21.0)
			var front := maxf(sin(a), 0.0)
			# Points drop lower at the front.
			if float(r[0]) < 0.0:
				row[i].y -= front * front * depth * 0.9
		rows.append(row)
	m.use(MeshKit.CLOTH)
	m.grid(rows, func(_p: Vector3, u: float, _v: float) -> Color:
		return c.darkened(0.12) if u < 0.4 else c, false, true)
	m.use(MeshKit.SOLID)


## A hoodie's hood lying bunched on the upper back, its drawstrings hanging.
static func _hood(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var neck: Vector3 = sk["neck"]
	var c: Color = l["shirt"]
	var over := 0.022 if str(l["jacket"]) != "" else 0.0
	m.ellipsoid(Transform3D(Basis.from_euler(Vector3(-0.5, 0, 0)), neck + Vector3(0, -0.035, 0.09 + over)),
		Vector3(0.12, 0.06, 0.05), func(p: Vector3, _u: float, v: float) -> Color:
			return c.darkened(0.25) if p.y > neck.y - 0.01 and absf(p.x) < 0.07 else c, 7, 14, true,
		func(d: Vector3) -> Vector3: return d + Vector3(0, -0.3 * d.x * d.x, 0.15 * NpcMesh.noise3(d * 3.0)))
	m.tube(PackedVector3Array([neck + Vector3(-0.04, -0.01, 0.07), neck + Vector3(-0.07, -0.0, 0.0),
		neck + Vector3(-0.062, -0.03, -0.07)]), PackedFloat32Array([0.022, 0.018, 0.016]), 8, c.darkened(0.05))
	m.tube(PackedVector3Array([neck + Vector3(0.04, -0.01, 0.07), neck + Vector3(0.07, -0.0, 0.0),
		neck + Vector3(0.062, -0.03, -0.07)]), PackedFloat32Array([0.022, 0.018, 0.016]), 8, c.darkened(0.05))
	for side: float in [-1.0, 1.0]:
		var top := neck + Vector3(side * 0.03, -0.045, -0.072 - over)
		m.tube(PackedVector3Array([top, top + Vector3(side * 0.004, -0.06, -0.012), top + Vector3(side * 0.008, -0.13, -0.012)]),
			PackedFloat32Array([0.0028]), 4, Color("d8d4cc"), true)


## The flight jacket's big shearling collar.
static func _fur_collar(m: NpcMesh, l: Dictionary, sk: Dictionary, t: float) -> void:
	var neck: Vector3 = sk["neck"]
	var fur: Color = l["jacket_trim"]
	var path := PackedVector3Array()
	for i in 15:
		var a := lerpf(PI * 0.5 + 0.45, PI * 0.5 - 0.45 + TAU, float(i) / 14.0)
		var front := maxf(sin(a), 0.0)
		path.append(neck + Vector3(cos(a) * (0.088 + t), -0.012 - front * 0.07, -sin(a) * (0.082 + t) - 0.004))
	var radii := PackedFloat32Array()
	for i in 15:
		radii.append(0.026 - absf(float(i) / 14.0 - 0.5) * 0.012)
	m.tube(path, radii, 10, func(p: Vector3, _u: float, _v: float) -> Color:
		return fur.lerp(fur.darkened(0.2), NpcMesh.noise3(p * 80.0)), true, false)


## Rook's mantle: a short fur cape over the shoulders with a ragged edge.
static func _mantle(m: NpcMesh, l: Dictionary, sk: Dictionary, t: float) -> void:
	var s: float = sk["s"]
	var fur := Color("5e4a36")
	var keys: Array[Dictionary] = []
	for k: Dictionary in NpcBody.torso_keys(l, sk, t + 0.022, false):
		if (k["p"] as Vector3).y >= 1.23 * s:
			keys.append(k)
	keys[0] = keys[0].duplicate()
	keys[0]["w"] = float(keys[0]["w"]) + 0.03
	var rows: Array[PackedVector3Array] = []
	var ks := NpcMesh.interp_keys(keys, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var jag := PackedFloat32Array()
	for i in SHELL_RING:
		jag.append(rng.randf_range(0.0, 0.06))
	for k: Dictionary in ks:
		var row := NpcMesh.ring_arc(k, SHELL_RING, PI * 0.5 + 0.35, PI * 0.5 - 0.35 + TAU)
		var u: float = k["u"]
		for i in row.size():
			var lump := (NpcMesh.noise3(row[i] * 40.0) - 0.5) * 0.012
			var out := Vector3(row[i].x, 0, row[i].z - (k["p"] as Vector3).z).normalized()
			row[i] += out * lump
			if u < 0.01:
				row[i].y -= jag[i]
		rows.append(row)
	m.use(MeshKit.CLOTH)
	m.grid(rows, func(p: Vector3, _u: float, _v: float) -> Color:
		var n := NpcMesh.noise3(Vector3(p.x * 40.0, p.y * 12.0, p.z * 40.0))
		return fur.lerp(Color("8a745a"), n * 0.6).darkened(0.15 * NpcMesh.noise3(p * 12.0)), false, false)
	m.use(MeshKit.SOLID)


## A rope tied round Rook's coat at the waist, its ends hanging.
static func _rope_belt(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary]) -> void:
	var s: float = sk["s"]
	var k := NpcMesh.key_at(keys, 1.04 * s)
	var path := PackedVector3Array()
	for i in 25:
		path.append(NpcMesh.key_point(k, PI * 0.5 + TAU * float(i) / 24.0, 0.006))
	var rope := Color("8a7a58")
	m.tube(path, PackedFloat32Array([0.009]), 6, func(_p: Vector3, _u: float, v: float) -> Color:
		return rope.darkened(0.2) if fposmod(v * 6.0, 1.0) < 0.3 else rope, false)
	var knot := NpcMesh.key_point(k, PI * 0.5 + 0.35, 0.012)
	m.ellipsoid(Transform3D(Basis.IDENTITY, knot), Vector3(0.018, 0.016, 0.012), rope.darkened(0.08), 4, 8)
	m.tube(PackedVector3Array([knot, knot + Vector3(-0.01, -0.08, -0.01), knot + Vector3(-0.005, -0.17, 0.0)]),
		PackedFloat32Array([0.008, 0.007, 0.005]), 6, rope)
	m.tube(PackedVector3Array([knot, knot + Vector3(0.012, -0.07, -0.012), knot + Vector3(0.02, -0.14, -0.004)]),
		PackedFloat32Array([0.008, 0.007, 0.005]), 6, rope)


## Leather fringe hanging from an edge.
static func _fringe(m: NpcMesh, edge: PackedVector3Array, c: Color, length: float) -> void:
	m.use(MeshKit.CLOTH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in range(0, edge.size() - 1):
		var a := edge[i]
		var b := edge[i + 1]
		var mid := (a + b) * 0.5
		var out := Vector3(mid.x, 0, mid.z).normalized()
		var len := length * rng.randf_range(0.6, 1.1)
		var tip := mid + Vector3(0, -len, 0) + out * 0.01
		m.quad(a.lerp(b, 0.15), a.lerp(b, 0.45), tip + (b - a) * 0.05, tip - (b - a) * 0.05, c.darkened(rng.randf_range(0.0, 0.2)), out)
		m.quad(a.lerp(b, 0.55), a.lerp(b, 0.85), tip + (b - a) * 0.4 + Vector3(0, len * 0.2, 0), tip + (b - a) * 0.3 + Vector3(0, len * 0.2, 0),
			c.darkened(rng.randf_range(0.05, 0.25)), out)
	m.use(MeshKit.SOLID)


## A suit tie from the knot at the collar down to the belt.
static func _tie(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var keys := NpcBody.torso_keys(l, sk, 0.004, false)
	var c := Color("6a1a24")
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for y: float in [1.48, 1.44, 1.38, 1.3, 1.22, 1.15, 1.11]:
		var k := NpcMesh.key_at(keys, y * s)
		pts.append(NpcMesh.key_point(k, PI * 0.5, 0.004))
		radii.append(lerpf(0.016, 0.034, smoothstep(1.46, 1.13, y)) if y < 1.46 else 0.014)
	radii[radii.size() - 1] = 0.004
	var stripe := func(p: Vector3, _u: float, _v: float) -> Color:
		return c.lightened(0.15) if fposmod((p.y - p.x) * 40.0, 1.0) < 0.18 else c
	m.tube(pts, radii, 8, stripe, true, true, 0.75, Vector3.FORWARD)
	m.ellipsoid(Transform3D(Basis.IDENTITY, pts[0] + Vector3(0, 0.004, -0.004)), Vector3(0.018, 0.016, 0.01), c.darkened(0.1), 4, 8)


## The ranger's badge, a gold shield on the left chest, and a name bar.
static func _badge(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var keys := NpcBody.torso_keys(l, sk, 0.0, false)
	_pocket_flap(m, l, sk, keys, -0.085, 1.27 * s, 0.075, 0.08, Color(l["shirt"]).darkened(0.06))
	_pocket_flap(m, l, sk, keys, 0.085, 1.27 * s, 0.075, 0.08, Color(l["shirt"]).darkened(0.06))
	var k := NpcMesh.key_at(keys, 1.345 * s)
	var a := acos(clampf(-0.085 / float(k["w"]), -1.0, 1.0))
	var p := NpcMesh.key_point(k, a, 0.008)
	var n := (NpcMesh.key_point(k, a, 0.02) - NpcMesh.key_point(k, a, 0.0)).normalized()
	var gold := Color("d8b448")
	var outline := PackedVector2Array([Vector2(-0.016, 0.016), Vector2(0.016, 0.016), Vector2(0.015, -0.004), Vector2(0.0, -0.022),
		Vector2(-0.015, -0.004)])
	var basis := Basis.looking_at(-n, Vector3.UP)
	var rows: Array[PackedVector3Array] = []
	for depth: float in [0.0, 0.004]:
		var r := PackedVector3Array()
		for q in outline:
			r.append(p + basis * Vector3(q.x, q.y, depth))
		rows.append(r)
	m.grid(rows, gold, true, true, false, true)
	var k2 := NpcMesh.key_at(keys, 1.335 * s)
	var a2 := acos(clampf(0.085 / float(k2["w"]), -1.0, 1.0))
	var p2 := NpcMesh.key_point(k2, a2, 0.006)
	m.rbox(Transform3D(Basis.looking_at(-n * Vector3(-1, 1, 1), Vector3.UP), p2), Vector3(0.05, 0.012, 0.004), Color("2a2a26"), 0.3, 3, 6, true)


## A radio in a chest harness with a shoulder mic (the ranger).
static func _radio(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var keys := NpcBody.torso_keys(l, sk, 0.006, false)
	var strap := Color("26262a")
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for y: float in [1.18, 1.26, 1.36, 1.44]:
			var k := NpcMesh.key_at(keys, y * s)
			var x := side * lerpf(0.05, 0.11, smoothstep(1.18, 1.44, y))
			pts.append(NpcMesh.key_point(k, acos(clampf(x / float(k["w"]), -1.0, 1.0)), 0.003))
		var shoulder: Vector3 = sk["shoulder" + ("_l" if side < 0.0 else "_r")]
		pts.append(Vector3(side * 0.12, shoulder.y + 0.045, shoulder.z + 0.01))
		var back := NpcMesh.key_at(keys, 1.3 * s)
		pts.append(NpcMesh.key_point(back, -PI * 0.5 + side * 0.3, 0.003))
		m.tube(NpcMesh.spline(pts, 2), PackedFloat32Array([0.016]), 6, strap, true, true, 0.75)
	var k := NpcMesh.key_at(keys, 1.16 * s)
	var p := NpcMesh.key_point(k, PI * 0.5, 0.02)
	m.rbox(Transform3D(Basis.IDENTITY, p), Vector3(0.11, 0.08, 0.035), strap.lightened(0.05), 0.3, 4, 10, true)
	var radio := p + Vector3(0.015, 0.03, -0.022)
	m.rbox(Transform3D(Basis.IDENTITY, radio), Vector3(0.05, 0.08, 0.03), Color("1c1e20"), 0.3, 4, 8, true)
	m.rbox(Transform3D(Basis.IDENTITY, radio + Vector3(0, 0.01, -0.016)), Vector3(0.032, 0.022, 0.004), Color("6a7a6a"), 0.3, 2, 6, true)
	m.tube(PackedVector3Array([radio + Vector3(-0.012, 0.04, 0), radio + Vector3(-0.012, 0.13, 0.004)]),
		PackedFloat32Array([0.0045, 0.0035]), 6, Color("1a1a1a"))
	m.ellipsoid(Transform3D(Basis.IDENTITY, radio + Vector3(0.012, 0.045, 0)), Vector3(0.006, 0.006, 0.006), Color("c83a2a"), 3, 6)
	# Shoulder mic on the left strap, its coiled cord down to the radio.
	var mic := Vector3(-0.1, 1.41 * s, NpcBody.hunch_z(sk, 1.41 * s) - 0.075)
	m.rbox(Transform3D(Basis.IDENTITY, mic), Vector3(0.035, 0.05, 0.022), Color("1e1e20"), 0.3, 3, 6, true)
	m.tube(NpcMesh.spline(PackedVector3Array([mic + Vector3(0.01, -0.025, 0), mic + Vector3(0.04, -0.09, -0.02),
		radio + Vector3(-0.02, 0.03, -0.004)]), 3), PackedFloat32Array([0.004]), 5, Color("1a1a1a"))


## A bandana tied round the neck, its knot and point at the front.
static func _scarf(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var neck: Vector3 = sk["neck"]
	var c: Color = l["scarf_color"]
	var path := PackedVector3Array()
	for i in 19:
		var a := TAU * float(i) / 18.0 + PI * 0.5
		var front := maxf(sin(a), 0.0)
		path.append(neck + Vector3(cos(a) * 0.07, -0.022 - front * 0.02, -sin(a) * 0.066 - 0.004))
	var pattern := func(p: Vector3, _u: float, _v: float) -> Color:
		return c.lightened(0.3) if NpcMesh.noise3(p * 140.0) > 0.7 else c
	m.tube(path, PackedFloat32Array([0.017]), 8, pattern, false)
	m.use(MeshKit.CLOTH)
	var knot := neck + Vector3(0.0, -0.05, -0.08)
	m.tri(knot + Vector3(-0.045, 0.012, 0.006), knot + Vector3(0.045, 0.012, 0.006), knot + Vector3(0.006, -0.075, -0.006),
		c.darkened(0.06), Vector3.FORWARD)
	m.use(MeshKit.SOLID)
	m.ellipsoid(Transform3D(Basis.IDENTITY, knot + Vector3(0, 0.006, 0)), Vector3(0.018, 0.014, 0.013), c.darkened(0.1), 4, 8)


## A big frame pack: main bag, lid, side pockets with a bottle, a bedroll on
## top, shoulder straps, sternum strap and padded hip belt.
static func _pack(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var c: Color = l["pack_color"]
	var webbing := Color("2a2a2c")
	var back_z := 0.1 + float(sk["hunch"]) * 0.3
	var hz := NpcBody.hunch_z(sk, 1.3 * s)
	var bag: Array[Dictionary] = [
		NpcMesh.key(Vector3(0, 1.0 * s, back_z + 0.1 + hz * 0.5), 0.13, 0.09, 0.1, 3.0),
		NpcMesh.key(Vector3(0, 1.03 * s, back_z + 0.12 + hz * 0.5), 0.16, 0.11, 0.12, 3.2),
		NpcMesh.key(Vector3(0, 1.25 * s, back_z + 0.13 + hz), 0.175, 0.12, 0.13, 3.2),
		NpcMesh.key(Vector3(0, 1.5 * s, back_z + 0.12 + hz), 0.16, 0.11, 0.115, 3.0),
		NpcMesh.key(Vector3(0, 1.58 * s, back_z + 0.115 + hz), 0.13, 0.09, 0.09, 2.8),
		NpcMesh.key(Vector3(0, 1.6 * s, back_z + 0.115 + hz), 0.07, 0.04, 0.04, 2.4),
	]
	var color := func(p: Vector3, _u: float, v: float) -> Color:
		var cc := c
		var a := v * TAU
		if absf(p.y - 1.18 * s) < 0.012 or absf(p.y - 1.4 * s) < 0.012:
			cc = webbing
		if sin(a) < -0.85 and p.y > 1.08 * s and p.y < 1.42 * s:
			cc = c.darkened(0.15)
		if absf(cos(a)) > 0.92:
			cc = cc.darkened(0.1)
		return cc.darkened(0.12 * crease(p, Vector3(1, 0.3, 0).normalized(), 14.0, 0.3))
	m.grid(NpcMesh.loft_keys(bag, 2, 20), color, true, true, true, true)
	# Lid pocket.
	m.rbox(Transform3D(Basis.from_euler(Vector3(0.2, 0, 0)), Vector3(0, 1.6 * s, back_z + 0.13 + hz)), Vector3(0.3, 0.07, 0.24),
		c.darkened(0.08), 0.45, 5, 12, true)
	# Front pocket.
	m.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 1.2 * s, back_z + 0.245 + hz)), Vector3(0.22, 0.26, 0.05), c.darkened(0.06), 0.4, 5, 10, true)
	# Bedroll strapped across the top.
	var roll_c := Color("4a5a3a")
	var roll_y := 1.68 * s
	var roll := PackedVector3Array([Vector3(-0.21, roll_y, back_z + 0.12 + hz), Vector3(0.21, roll_y, back_z + 0.12 + hz)])
	m.tube(roll, PackedFloat32Array([0.065]), 14, func(p: Vector3, _u: float, _v: float) -> Color:
		return roll_c.darkened(0.25) if fposmod(p.x * 30.0, 1.0) < 0.12 else roll_c, true)
	for x: float in [-0.12, 0.12]:
		m.tube(PackedVector3Array([Vector3(x, roll_y, back_z + 0.12 + hz)]) + PackedVector3Array([Vector3(x + 0.001, roll_y, back_z + 0.12 + hz)]),
			PackedFloat32Array([0.069]), 14, webbing, false)
	# Side pocket with a bottle.
	var bottle := Vector3(0.19, 1.12 * s, back_z + 0.1 + hz)
	m.tube(PackedVector3Array([bottle, bottle + Vector3(0, 0.2, 0)]), PackedFloat32Array([0.036, 0.036]), 10, Color("3a7aa8"), true)
	m.tube(PackedVector3Array([bottle + Vector3(0, 0.2, 0), bottle + Vector3(0, 0.23, 0)]), PackedFloat32Array([0.022]), 8, Color("2a2a2a"), true)
	m.rbox(Transform3D(Basis.IDENTITY, bottle + Vector3(0.002, 0.05, 0)), Vector3(0.08, 0.11, 0.08), c.darkened(0.12), 0.5, 4, 10, true)
	# Shoulder straps from the top of the pack over the shoulders to its bottom.
	var keys := NpcBody.torso_keys(l, sk, 0.014, false)
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		pts.append(Vector3(side * 0.07, 1.47 * s, back_z + hz + 0.02))
		pts.append(Vector3(side * 0.1, 1.5 * s, NpcBody.hunch_z(sk, 1.5 * s) + 0.0))
		for y: float in [1.44, 1.36, 1.27, 1.19]:
			var k := NpcMesh.key_at(keys, y * s)
			var x := side * lerpf(0.11, 0.135, smoothstep(1.44, 1.19, y))
			pts.append(NpcMesh.key_point(k, acos(clampf(x / float(k["w"]), -1.0, 1.0)), 0.004))
		var k2 := NpcMesh.key_at(keys, 1.1 * s)
		pts.append(NpcMesh.key_point(k2, PI * 0.5 - side * 1.25, 0.006))
		pts.append(Vector3(side * 0.16, 1.06 * s, back_z + hz * 0.5 + 0.05))
		m.tube(NpcMesh.spline(pts, 2), PackedFloat32Array([0.026]), 8, webbing.lightened(0.06), true, true, 0.6)
	# Sternum strap and buckle.
	var ks := NpcMesh.key_at(keys, 1.3 * s)
	var l_pt := NpcMesh.key_point(ks, acos(clampf(-0.12 / float(ks["w"]), -1.0, 1.0)), 0.012)
	var r_pt := NpcMesh.key_point(ks, acos(clampf(0.12 / float(ks["w"]), -1.0, 1.0)), 0.012)
	var mid := (l_pt + r_pt) * 0.5 + Vector3(0, 0, -0.012)
	m.tube(PackedVector3Array([l_pt, mid, r_pt]), PackedFloat32Array([0.008]), 5, webbing, true, true, 0.5)
	m.rbox(Transform3D(Basis.IDENTITY, mid), Vector3(0.03, 0.022, 0.01), Color("1a1a1a"), 0.3, 3, 6, true)
	# Hip belt with padded wings and a buckle.
	var hips := NpcBody.pelvis_keys(l, sk, 0.018)
	var hb := NpcMesh.key_at(hips, 1.0 * s)
	var rows: Array[PackedVector3Array] = []
	for dy: float in [-0.035, -0.03, 0.03, 0.035]:
		var k3 := hb.duplicate()
		k3["p"] = (hb["p"] as Vector3) + Vector3(0, dy, 0)
		var grow := 0.006 if absf(dy) < 0.033 else 0.0
		k3["w"] = float(hb["w"]) + grow
		k3["f"] = float(hb["f"]) + grow
		k3["b"] = float(hb["b"]) + grow
		rows.append(NpcMesh.ring(k3["p"], Vector3.RIGHT, Vector3.FORWARD, k3["w"], k3["f"], k3["b"], 26, k3["sq"]))
	m.grid(rows, func(p: Vector3, _u: float, v: float) -> Color:
		var a := v * TAU
		return webbing if sin(a) > 0.7 else c.darkened(0.2), true, true)
	m.rbox(Transform3D(Basis.IDENTITY, NpcMesh.key_point(hb, PI * 0.5, 0.012)), Vector3(0.045, 0.03, 0.012), Color("1a1a1a"), 0.3, 3, 6, true)


## Rook's necklace: a cord of animal teeth hanging on the chest.
static func _teeth(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var t := _thickness(str(l["jacket"])) + 0.03
	var keys := NpcBody.torso_keys(l, sk, t, false)
	var cord := PackedVector3Array()
	for i in 15:
		var f := float(i) / 14.0
		var a := lerpf(PI * 0.5 - 1.25, PI * 0.5 + 1.25, f)
		var y := lerpf(1.47, 1.33, sin(f * PI)) * s
		cord.append(NpcMesh.key_point(NpcMesh.key_at(keys, y), a, 0.004))
	m.tube(cord, PackedFloat32Array([0.0028]), 4, Color("3a2a1a"), true)
	var ivory := Color("d8ccb0")
	for i in range(2, 13):
		var p := cord[i]
		var tilt := (float(i) - 7.0) * 0.06
		var tooth := PackedVector3Array([p, p + Vector3(tilt * 0.04, -0.018, -0.004), p + Vector3(tilt * 0.06 + 0.004, -0.034, -0.002)])
		var big := 1.0 if i % 3 != 0 else 1.35
		m.tube(tooth, PackedFloat32Array([0.0055 * big, 0.0045 * big, 0.0]), 6,
			ivory.darkened(0.15) if i % 2 == 0 else ivory, true)


## Small bones and a bird skull hung on cords from Rook's coat.
static func _bones(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var t := _thickness(str(l["jacket"])) + 0.002
	var keys := NpcBody.torso_keys(l, sk, t, false)
	var bone := Color("cfc2a4")
	var spots := [[0.13, 1.26, 0.07], [0.15, 1.18, 0.1], [-0.15, 1.2, 0.09], [0.11, 1.1, 0.06]]
	for sp: Array in spots:
		var k := NpcMesh.key_at(keys, float(sp[1]) * s)
		var x := float(sp[0])
		var top := NpcMesh.key_point(k, acos(clampf(x / float(k["w"]), -1.0, 1.0)), 0.006)
		var low := top + Vector3(0, -float(sp[2]), -0.006)
		m.tube(PackedVector3Array([top, low]), PackedFloat32Array([0.0018]), 4, Color("2a2018"), false)
		var b0 := low
		var b1 := low + Vector3(0.006, -0.05, -0.004)
		m.tube(PackedVector3Array([b0, b0.lerp(b1, 0.5), b1]), PackedFloat32Array([0.006, 0.0042, 0.006]), 6, bone, true)
		m.ellipsoid(Transform3D(Basis.IDENTITY, b0), Vector3(0.008, 0.007, 0.007), bone.darkened(0.05), 3, 6)
		m.ellipsoid(Transform3D(Basis.IDENTITY, b1), Vector3(0.008, 0.007, 0.007), bone.darkened(0.05), 3, 6)
	# A raven skull on the left breast.
	var k := NpcMesh.key_at(keys, 1.3 * s)
	var p := NpcMesh.key_point(k, acos(clampf(-0.1 / float(k["w"]), -1.0, 1.0)), 0.016)
	m.ellipsoid(Transform3D(Basis.IDENTITY, p), Vector3(0.016, 0.014, 0.018), bone, 4, 8)
	m.ellipsoid(Transform3D(Basis.IDENTITY, p + Vector3(-0.007, 0.002, -0.012)), Vector3(0.004, 0.004, 0.003), Color("1a1410"), 3, 5)
	m.ellipsoid(Transform3D(Basis.IDENTITY, p + Vector3(0.007, 0.002, -0.012)), Vector3(0.004, 0.004, 0.003), Color("1a1410"), 3, 5)
	m.tube(PackedVector3Array([p + Vector3(0, -0.006, -0.012), p + Vector3(0.0, -0.045, -0.02)]), PackedFloat32Array([0.006, 0.0]), 6,
		Color("3a342a"), true)


## A field notebook in the hi-vis vest's chest pocket.
static func _notebook(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var keys := NpcBody.torso_keys(l, sk, _thickness(str(l["jacket"])) + 0.008, false)
	var k := NpcMesh.key_at(keys, 1.34 * s)
	var p := NpcMesh.key_point(k, acos(clampf(-0.085 / float(k["w"]), -1.0, 1.0)), 0.0)
	m.rbox(Transform3D(Basis.IDENTITY, p), Vector3(0.07, 0.05, 0.012), Color("e8d84a"), 0.2, 3, 6, true)
	m.tube(PackedVector3Array([p + Vector3(0.022, -0.01, -0.006), p + Vector3(0.024, 0.045, -0.006)]), PackedFloat32Array([0.0035]),
		5, Color("2a3a8a"))


# --- Hips, legs, arms -----------------------------------------------------------

## The belt and what hangs from it, fly and pockets, a skirt and apron.
static func pelvis_details(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var keys := NpcBody.pelvis_keys(l, sk)
	var skirt: Color = l["skirt"]
	if skirt.a > 0.0:
		_skirt(m, l, sk, keys)
	var belt: Color = l["belt"]
	if belt.a > 0.0 and skirt.a == 0.0:
		var by := 1.035 * s
		var bk := NpcMesh.key_at(keys, by)
		var rows: Array[PackedVector3Array] = []
		for r: Array in [[-0.019, 0.002], [-0.016, 0.007], [0.016, 0.007], [0.019, 0.002]]:
			var k := bk.duplicate()
			k["p"] = (bk["p"] as Vector3) + Vector3(0, r[0], 0)
			for key_name: String in ["w", "f", "b"]:
				k[key_name] = float(bk[key_name]) + float(r[1])
			rows.append(NpcMesh.ring(k["p"], Vector3.RIGHT, Vector3.FORWARD, k["w"], k["f"], k["b"], 30, k["sq"]))
		m.grid(rows, func(_p: Vector3, _u: float, v: float) -> Color:
			return belt.darkened(0.25) if fposmod(v * 10.0, 1.0) < 0.06 else belt, true, true)
		var big := 1.4 if str(l["name"]) == "outfitter" else 1.0
		var buckle := NpcMesh.key_point(bk, PI * 0.5, 0.012)
		m.rbox(Transform3D(Basis.IDENTITY, buckle), Vector3(0.05 * big, 0.04 * big, 0.01), l["buckle"], 0.3, 4, 8, true)
		if big > 1.0:
			m.rbox(Transform3D(Basis.IDENTITY, buckle + Vector3(0, 0, -0.005)), Vector3(0.035, 0.026, 0.006), Color("8a6a3a"), 0.4, 3, 6, true)
	if NpcLooks.has(l, "knife"):
		_knife(m, l, sk, keys, 1.0 if str(l["name"]) == "outfitter" else -1.0)
	if NpcLooks.has(l, "spray"):
		_spray(m, l, sk, keys)
	if NpcLooks.has(l, "hammer"):
		_hammer(m, l, sk, keys)
	if NpcLooks.has(l, "apron"):
		_apron(m, l, sk)


## June's long skirt with soft pleats.
static func _skirt(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary]) -> void:
	var s: float = sk["s"]
	var c: Color = l["skirt"]
	var top := NpcMesh.key_at(keys, 1.04 * s)
	var skeys: Array[Dictionary] = [
		NpcMesh.key(Vector3(0, 0.27 * s, 0.01), 0.24, 0.2, 0.22),
		NpcMesh.key(Vector3(0, 0.55 * s, 0.01), 0.215, 0.17, 0.19),
		NpcMesh.key(Vector3(0, 0.85 * s, 0.008), float(top["w"]) + 0.03, float(top["f"]) + 0.03, float(top["b"]) + 0.04),
		NpcMesh.key(Vector3(0, 1.04 * s, 0.0), float(top["w"]) + 0.006, float(top["f"]) + 0.006, float(top["b"]) + 0.006),
	]
	var shape := func(p: Vector3, a: float, u: float) -> Vector3:
		var out := Vector3(p.x, 0, p.z).normalized()
		return p + out * sin(a * 11.0) * 0.012 * (1.0 - u)
	var rows := NpcMesh.loft_keys(skeys, 4, 40, shape)
	m.use(MeshKit.CLOTH)
	m.grid(rows, func(p: Vector3, u: float, v: float) -> Color:
		var fold := 0.5 + 0.5 * sin(v * TAU * 11.0)
		var cc := c.darkened(0.16 * (1.0 - fold) * (1.0 - u))
		if u < 0.04:
			cc = cc.darkened(0.1)
		return _wear(cc, p, l), true, false)
	m.use(MeshKit.SOLID)
	m.tube(rows[0], PackedFloat32Array([0.006]), 5, c.darkened(0.15), false)


## A work apron over the skirt, tied at the waist, with a pocket.
static func _apron(m: NpcMesh, l: Dictionary, sk: Dictionary) -> void:
	var s: float = sk["s"]
	var c := Color("c8b48a")
	var rows: Array[PackedVector3Array] = []
	var spec := [[0.5, 0.215, 0.18], [0.7, 0.2, 0.16], [0.88, 0.175, 0.13], [1.03, 0.17, 0.12]]
	var keys: Array[Dictionary] = []
	for r: Array in spec:
		keys.append(NpcMesh.key(Vector3(0, float(r[0]) * s, 0.008), float(r[1]), float(r[2]) + 0.012, float(r[2])))
	for k: Dictionary in NpcMesh.interp_keys(keys, 3):
		rows.append(NpcMesh.ring_arc(k, 14, PI * 0.5 - 0.95, PI * 0.5 + 0.95, 0.0))
	m.use(MeshKit.CLOTH)
	m.grid(rows, func(p: Vector3, _u: float, _v: float) -> Color:
		var cc := c.darkened(0.1 * crease(p, Vector3(1, 0.1, 0), 12.0, 0.4))
		# The pocket across the front, and old stains.
		if absf(p.x) < 0.08 and p.y > 0.76 * s and p.y < 0.86 * s:
			cc = cc.darkened(0.08)
		cc = cc.lerp(Color("6a5a40"), smoothstep(0.65, 0.85, NpcMesh.noise3(p * 12.0)) * 0.4)
		return cc, false, false)
	m.use(MeshKit.SOLID)
	var tie := PackedVector3Array()
	for i in 21:
		var a := PI * 0.5 + TAU * float(i) / 20.0
		tie.append(Vector3(cos(a) * 0.16, 1.03 * s, -sin(a) * 0.12 + 0.004))
	m.tube(tie, PackedFloat32Array([0.007]), 5, c.darkened(0.08), false, true, 0.5)
	var bow := Vector3(0, 1.03 * s, 0.13)
	m.ellipsoid(Transform3D(Basis.IDENTITY, bow + Vector3(-0.025, 0, 0)), Vector3(0.025, 0.014, 0.008), c.darkened(0.06), 4, 8)
	m.ellipsoid(Transform3D(Basis.IDENTITY, bow + Vector3(0.025, 0, 0)), Vector3(0.025, 0.014, 0.008), c.darkened(0.06), 4, 8)
	m.tube(PackedVector3Array([bow, bow + Vector3(-0.015, -0.1, 0.01)]), PackedFloat32Array([0.008, 0.006]), 5, c.darkened(0.1), true, true, 0.6)
	m.tube(PackedVector3Array([bow, bow + Vector3(0.02, -0.09, 0.012)]), PackedFloat32Array([0.008, 0.006]), 5, c.darkened(0.1), true, true, 0.6)


## A hunting knife in a leather sheath on the belt (side +1 is the right hip).
static func _knife(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary], side: float) -> void:
	var s: float = sk["s"]
	var bk := NpcMesh.key_at(keys, 1.035 * s)
	var top := NpcMesh.key_point(bk, PI * 0.5 - side * 1.25, 0.02)
	var leather := Color("6a4426")
	var down := Vector3(side * 0.03, -1.0, -0.12).normalized()
	var sheath := PackedVector3Array([top + Vector3(0, 0.01, 0), top + down * 0.08, top + down * 0.16, top + down * 0.205])
	m.tube(sheath, PackedFloat32Array([0.022, 0.02, 0.014, 0.0]), 8, func(p: Vector3, u: float, _v: float) -> Color:
		return leather.darkened(0.3) if fposmod(u * 12.0, 1.0) < 0.12 else leather, true, true, 0.55,
		Vector3(side, 0, 0))
	m.tube(PackedVector3Array([top + Vector3(0, 0.002, 0), top - down * 0.012]), PackedFloat32Array([0.016, 0.012]), 8,
		Color("3a3a38"), true, false, 0.3)
	var handle := PackedVector3Array([top - down * 0.012, top - down * 0.06, top - down * 0.1])
	m.tube(handle, PackedFloat32Array([0.012, 0.013, 0.014]), 8, func(p: Vector3, _u: float, _v: float) -> Color:
		return Color("cdbf9c").darkened(0.25 * NpcMesh.noise3(p * 200.0)), true)


## Bear spray in a holster on the left hip.
static func _spray(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary]) -> void:
	var s: float = sk["s"]
	var bk := NpcMesh.key_at(keys, 1.035 * s)
	var top := NpcMesh.key_point(bk, PI * 0.5 + 1.3, 0.034)
	m.tube(PackedVector3Array([top + Vector3(0, -0.13, 0.0), top + Vector3(0, 0.0, 0.0)]), PackedFloat32Array([0.03, 0.03]), 12,
		Color("1e1e20"), true)
	m.tube(PackedVector3Array([top, top + Vector3(0, 0.05, 0)]), PackedFloat32Array([0.026, 0.026]), 12, Color("d8582a"), true)
	m.rbox(Transform3D(Basis.IDENTITY, top + Vector3(0, 0.065, -0.006)), Vector3(0.03, 0.025, 0.04), Color("1a1a1a"), 0.4, 3, 6, true)


## A rock hammer through a belt loop on the right hip.
static func _hammer(m: NpcMesh, l: Dictionary, sk: Dictionary, keys: Array[Dictionary]) -> void:
	var s: float = sk["s"]
	var bk := NpcMesh.key_at(keys, 1.035 * s)
	var top := NpcMesh.key_point(bk, PI * 0.5 - 1.2, 0.02)
	m.tube(PackedVector3Array([top + Vector3(0.005, 0.03, 0), top + Vector3(0.012, -0.24, 0.01)]), PackedFloat32Array([0.011, 0.012]),
		8, Color("2a4a8a"), true)
	m.rbox(Transform3D(Basis.IDENTITY, top + Vector3(0.005, 0.045, 0)), Vector3(0.026, 0.022, 0.16), Color("8a8a8a"), 0.4, 3, 8, true)


## Cargo pockets on the thighs, patches on Rook's trousers.
static func thigh_details(m: NpcMesh, l: Dictionary, sk: Dictionary, side: float) -> void:
	var n := "_l" if side < 0.0 else "_r"
	var hip: Vector3 = sk["leg" + n]
	var knee: Vector3 = sk["knee" + n]
	if str(l["pants_style"]) == "cargo" and Color(l["skirt"]).a == 0.0:
		var y := lerpf(hip.y, knee.y, 0.5)
		var g: float = sk["g"]
		var r := 0.072 * g + pants_extra(l)
		var p := Vector3(hip.x + side * (r + 0.006), y, hip.z - 0.01)
		var basis := Basis.looking_at(Vector3(side, 0, 0), Vector3.UP)
		var c := Color(l["pants"]).darkened(0.05)
		m.rbox(Transform3D(basis, p), Vector3(0.1, 0.13, 0.025), c, 0.3, 4, 8, true)
		m.rbox(Transform3D(basis, p + Vector3(side * 0.006, 0.06, 0)), Vector3(0.105, 0.03, 0.022), c.darkened(0.15), 0.3, 3, 8, true)


## Stacked folds at the hem, the hem itself.
static func shin_details(m: NpcMesh, l: Dictionary, sk: Dictionary, side: float, top: Vector3, length: float, t_hem: float) -> void:
	if Color(l["skirt"]).a > 0.0:
		return
	var g: float = sk["g"]
	var y := top.y - t_hem * length
	var r := 0.052 * g + pants_extra(l) + 0.004
	var path := PackedVector3Array()
	for i in 17:
		var a := TAU * float(i) / 16.0
		path.append(Vector3(top.x + cos(a) * r, y + 0.002, top.z - sin(a) * r))
	m.tube(path, PackedFloat32Array([0.0045]), 5, Color(l["pants"]).darkened(0.18), false)


## Details on the upper sleeves: fringe on Rook's coat.
static func upper_arm_details(m: NpcMesh, l: Dictionary, sk: Dictionary, side: float) -> void:
	if not NpcLooks.has(l, "fringe"):
		return
	var n := "_l" if side < 0.0 else "_r"
	var top: Vector3 = sk["shoulder" + n]
	var elbow: Vector3 = sk["elbow" + n]
	var r := 0.05 * float(sk["g"]) + sleeve_extra(l)
	var edge := PackedVector3Array()
	for i in 6:
		var y := lerpf(top.y - 0.06, elbow.y + 0.03, float(i) / 5.0)
		edge.append(Vector3(top.x + side * r * 0.95, y, top.z + 0.01))
	m.use(MeshKit.CLOTH)
	for i in edge.size() - 1:
		var a := edge[i]
		var b := edge[i + 1]
		for j in 3:
			var f := float(j) / 3.0
			var p := a.lerp(b, f)
			var tip := p + Vector3(side * 0.045, -0.03, 0.0)
			m.quad(p, p + (b - a) / 3.0 * 0.6, tip + (b - a) / 3.0 * 0.5, tip, Color(l["jacket_color"]).darkened(0.18 + 0.05 * j), Vector3(side, 0, 0))
	m.use(MeshKit.SOLID)


## A gauze bandage wound round the bare left forearm, blood soaking through.
static func forearm_details(m: NpcMesh, l: Dictionary, sk: Dictionary, side: float, top: Vector3, length: float) -> void:
	if side > 0.0 or not NpcLooks.has(l, "bandage_arm"):
		return
	var g: float = sk["g"]
	var gauze := Color("e4ded0")
	var keys: Array[Dictionary] = []
	for t: float in [0.45, 0.47, 0.55, 0.65, 0.75, 0.85, 0.87]:
		var r := lerpf(0.041, 0.03, t) * g + (0.004 if t > 0.46 and t < 0.86 else 0.0)
		keys.append(NpcMesh.key(top + Vector3(0, -t * length, -0.002), r, r * 0.92, r * 0.95))
	m.grid(NpcMesh.loft_keys(keys, 1, NpcBody.LIMB_RING), func(p: Vector3, _u: float, v: float) -> Color:
		var wrap := fposmod((p.y - top.y) * 70.0 + v * 1.0, 1.0)
		var c := gauze.darkened(0.12) if wrap < 0.15 else gauze
		var blood := exp(-pow((p.y - (top.y - 0.62 * length)) / 0.03, 2.0)) * maxf(sin(v * TAU), 0.0)
		return c.lerp(Color("7a1a14"), smoothstep(0.2, 0.6, blood + NpcMesh.noise3(p * 70.0) * 0.35)), true, true, false, false)


## Watches, bandages and a walking stick on the hands.
static func hand_details(m: NpcMesh, l: Dictionary, sk: Dictionary, side: float, wrist: Vector3, k: float) -> void:
	if side < 0.0 and NpcLooks.has(l, "watch") and sleeve_end(l) < 0.95:
		m.tube(PackedVector3Array([wrist + Vector3(0, 0.02, -0.003), wrist + Vector3(0, 0.006, -0.003)]),
			PackedFloat32Array([0.028 * k / float(sk["s"]) * float(sk["s"])]), 12, Color("2a2a2a"), true)
		m.rbox(Transform3D(Basis.IDENTITY, wrist + Vector3(0.022 * -side * -1.0, 0.013, -0.003)), Vector3(0.008, 0.024, 0.024),
			Color("c8c8c0"), 0.5, 3, 6, true)
