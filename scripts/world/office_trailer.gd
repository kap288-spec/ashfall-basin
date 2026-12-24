class_name OfficeTrailer
extends RefCounted
## Ridgeline's office trailer at the drill camp, the one Cal can go into: a
## skid-mounted box 8 x 2.6 m with its door and steps on its -Z side, two
## windows beside the door and a hollow inside: a desk with a laptop and
## papers, a filing cabinet, a shelf of core boxes, a whiteboard with the
## drill schedule and a hi-vis vest on a hook, lit by two ceiling tubes. The
## back wall facing the door keeps a clear patch where the day's survey map
## goes (Anchor_lease_map). The door is a HingedDoor ("TrailerDoor") that
## swings in; WorldBuilder gives it its E (drill_trailer_door).
##
## Everything is in the trailer's own space (t): x along its length, -Z out
## of the door, y up from the ground under its skids.

const FLOOR := 0.625
const ROOF := 3.275
const HX := 4.0
const HZ := 1.3
## The walls' thickness.
const WALL := 0.07
## The door's gap along x on the -Z face, and its top.
const DOOR_X := Vector2(1.05, 1.95)
const DOOR_TOP := FLOOR + 2.0
## The windows' centers along x on the -Z face, 1.2 m wide from SILL to LINTEL.
const WINDOWS := [-2.6, -0.6]
const SILL := 1.7
const LINTEL := 2.5
## Where the survey map hangs on the back wall: its center, facing -Z.
const MAP_AT := Vector3(0.35, FLOOR + 1.15, HZ - WALL - 0.012)
## The ceiling tubes along x, each with its light.
const TUBES := [-2.0, 1.6]
const SKIN := Color("dcd6c6")
const PANEL := Color("cfc6b0")
const FLOOR_COLOR := Color("6e665a")
const STRIPE := Color("2e5a8a")


## Adds the trailer's shell and everything inside to k at t.
static func add_mesh(k: MeshKit, t: Transform3D) -> void:
	_shell(k, t)
	_front_dressing(k, t)
	_inside(k, t)


## Adds its colliders, door, light and anchors to the camp's root at t: the
## floor and walls, the steps as a ramp, the furniture; Anchor_lease_map on
## the back wall and Anchor_trailer_door in the doorway.
static func add_parts(root: Node3D, t: Transform3D) -> void:
	var floor_body := PropKit.body(root, "OfficeFloor", "wood")
	_span(floor_body, t, Vector3(-HX, -0.6, -HZ), Vector3(HX, FLOOR, HZ))
	var ramp := ConvexPolygonShape3D.new()
	var slope := FLOOR / 1.05
	var low := -0.5
	var out := HZ + 1.05 + absf(low) / slope
	var pts := PackedVector3Array()
	for p: Vector3 in [Vector3(0.95, FLOOR, -HZ), Vector3(2.05, FLOOR, -HZ), Vector3(0.95, low, -HZ), Vector3(2.05, low, -HZ),
			Vector3(0.9, low, -out), Vector3(2.1, low, -out)]:
		pts.append(t * p)
	ramp.points = pts
	var steps := CollisionShape3D.new()
	steps.name = "Steps"
	steps.shape = ramp
	floor_body.add_child(steps)
	var walls := PropKit.body(root, "OfficeWalls", "metal")
	_span(walls, t, Vector3(-HX, FLOOR, HZ - WALL), Vector3(HX, ROOF, HZ))
	_span(walls, t, Vector3(-HX, FLOOR, -HZ), Vector3(-HX + WALL, ROOF, HZ))
	_span(walls, t, Vector3(HX - WALL, FLOOR, -HZ), Vector3(HX, ROOF, HZ))
	_span(walls, t, Vector3(-HX, FLOOR, -HZ), Vector3(DOOR_X.x, ROOF, -HZ + WALL))
	_span(walls, t, Vector3(DOOR_X.y, FLOOR, -HZ), Vector3(HX, ROOF, -HZ + WALL))
	_span(walls, t, Vector3(DOOR_X.x, DOOR_TOP, -HZ), Vector3(DOOR_X.y, ROOF, -HZ + WALL))
	_span(walls, t, Vector3(-HX, ROOF - 0.05, -HZ), Vector3(HX, ROOF + 0.1, HZ))
	# The steps' rail, so nobody walks off the side of them.
	_span(walls, t, Vector3(2.07, 0.0, -HZ - 1.0), Vector3(2.13, FLOOR + 0.9, -HZ - 0.3))
	var furniture := PropKit.body(root, "OfficeFurniture", "wood")
	_span(furniture, t, Vector3(-3.2, FLOOR, 0.5), Vector3(-1.6, FLOOR + 0.8, HZ - WALL))
	_span(furniture, t, Vector3(-HX + WALL, FLOOR, 0.6), Vector3(-3.4, FLOOR + 1.32, HZ - WALL))
	_span(furniture, t, Vector3(2.3, FLOOR, 0.82), Vector3(HX - WALL, FLOOR + 1.85, HZ - WALL))
	_span(furniture, t, Vector3(-2.7, FLOOR, 0.0), Vector3(-2.1, FLOOR + 0.5, 0.42))
	var hinge := HingedDoor.make("TrailerDoor", _door_leaf_mesh(), DOOR_X.y - DOOR_X.x, 2.0, -100.0, "metal")
	root.add_child(hinge)
	hinge.transform = t * Transform3D(Basis.IDENTITY, Vector3(DOOR_X.x, FLOOR, -HZ + WALL * 0.5))
	for i in TUBES.size():
		var light := OmniLight3D.new()
		light.name = "TrailerLight%d" % i
		light.light_color = Color("eef2ff")
		light.light_energy = 1.3
		light.omni_range = 5.5
		light.omni_attenuation = 1.1
		light.shadow_enabled = false
		root.add_child(light)
		light.position = t * Vector3(float(TUBES[i]), ROOF - 0.3, 0.0)
	var map := Marker3D.new()
	map.name = "Anchor_lease_map"
	root.add_child(map)
	map.transform = t * Transform3D(Basis.IDENTITY, MAP_AT)
	var door := Marker3D.new()
	door.name = "Anchor_trailer_door"
	root.add_child(door)
	door.transform = t * Transform3D(Basis.IDENTITY, Vector3((DOOR_X.x + DOOR_X.y) * 0.5, FLOOR + 0.1, -HZ))


static func _span(sb: StaticBody3D, t: Transform3D, lo: Vector3, hi: Vector3) -> void:
	PropKit.box(sb, t * MeshKit.xf((lo + hi) * 0.5), hi - lo)


# --- shell ----------------------------------------------------------------------

static func _shell(k: MeshKit, t: Transform3D) -> void:
	for x: float in [-3.2, 0.0, 3.2]:
		for z: float in [-0.9, 0.9]:
			k.box(t * MeshKit.xf(Vector3(x, 0.25, z)), Vector3(0.4, 0.5, 0.4), Color("6a6660"))
	k.box(t * MeshKit.xf(Vector3(0, 0.55, 0)), Vector3(HX * 2, 0.15, HZ * 2), Color("3a3836"))
	# The walls: siding outside, panelling inside.
	_wall(k, t, Vector3(-HX, FLOOR, HZ - WALL), Vector3(HX, ROOF, HZ), Vector3.FORWARD)
	_wall(k, t, Vector3(-HX, FLOOR, -HZ), Vector3(-HX + WALL, ROOF, HZ), Vector3.RIGHT)
	_wall(k, t, Vector3(HX - WALL, FLOOR, -HZ), Vector3(HX, ROOF, HZ), Vector3.LEFT)
	for span: Vector2 in [Vector2(-HX, -3.2), Vector2(-2.0, -1.2), Vector2(0.0, DOOR_X.x), Vector2(DOOR_X.y, HX)]:
		_wall(k, t, Vector3(span.x, FLOOR, -HZ), Vector3(span.y, ROOF, -HZ + WALL), Vector3.BACK)
	for c: float in WINDOWS:
		_wall(k, t, Vector3(c - 0.6, FLOOR, -HZ), Vector3(c + 0.6, SILL, -HZ + WALL), Vector3.BACK)
		_wall(k, t, Vector3(c - 0.6, LINTEL, -HZ), Vector3(c + 0.6, ROOF, -HZ + WALL), Vector3.BACK)
		_window(k, t, c)
	_wall(k, t, Vector3(DOOR_X.x, DOOR_TOP, -HZ), Vector3(DOOR_X.y, ROOF, -HZ + WALL), Vector3.BACK)
	# The door frame, outside and in.
	for side: float in [-1.0, 1.0]:
		var z := -HZ - 0.012 if side < 0.0 else -HZ + WALL + 0.012
		for x: float in [DOOR_X.x - 0.03, DOOR_X.y + 0.03]:
			k.box(t * MeshKit.xf(Vector3(x, (FLOOR + DOOR_TOP) * 0.5, z)), Vector3(0.06, DOOR_TOP - FLOOR, 0.02), Color("a8a49a"))
		k.box(t * MeshKit.xf(Vector3((DOOR_X.x + DOOR_X.y) * 0.5, DOOR_TOP + 0.03, z)), Vector3(DOOR_X.y - DOOR_X.x + 0.12, 0.06, 0.02), Color("a8a49a"))
	k.box(t * MeshKit.xf(Vector3((DOOR_X.x + DOOR_X.y) * 0.5, FLOOR + 0.01, -HZ + WALL * 0.5)), Vector3(DOOR_X.y - DOOR_X.x, 0.02, WALL + 0.02), Color("8a8c88"))
	# Ceiling, roof and floor.
	k.box(t * MeshKit.xf(Vector3(0, ROOF - 0.02, 0)), Vector3(HX * 2 - WALL * 2, 0.04, HZ * 2 - WALL * 2), Color("e6e2d6"))
	k.box(t * MeshKit.xf(Vector3(0, 3.3, 0)), Vector3(HX * 2 + 0.1, 0.08, HZ * 2 + 0.1), Color("b8b4a8"))
	k.box(t * MeshKit.xf(Vector3(0, FLOOR + 0.004, 0)), Vector3(HX * 2 - WALL * 2, 0.008, HZ * 2 - WALL * 2), FLOOR_COLOR)
	for i in 9:
		k.box(t * MeshKit.xf(Vector3(-HX + 0.9 * (i + 0.5), FLOOR + 0.009, 0)), Vector3(0.008, 0.002, HZ * 2 - WALL * 2), FLOOR_COLOR.darkened(0.12))


## A wall from lo to hi: the skin's colour, with a panel on the face toward
## `inward`.
static func _wall(k: MeshKit, t: Transform3D, lo: Vector3, hi: Vector3, inward: Vector3) -> void:
	k.box(t * MeshKit.xf((lo + hi) * 0.5), hi - lo, SKIN)
	var size := hi - lo
	var mid := (lo + hi) * 0.5
	var depth := absf(size.dot(inward))
	var thin := size - inward.abs() * (depth - 0.004)
	k.box(t * MeshKit.xf(mid + inward * (depth * 0.5 + 0.002)), thin, PANEL)


static func _window(k: MeshKit, t: Transform3D, c: float) -> void:
	var mid := Vector3(c, (SILL + LINTEL) * 0.5, -HZ + WALL * 0.5)
	k.use(MeshKit.CLEAR).box(t * MeshKit.xf(mid), Vector3(1.2, LINTEL - SILL, 0.01), Color(0.55, 0.68, 0.76, 0.3))
	k.use(MeshKit.SOLID)
	for z: float in [-HZ - 0.01, -HZ + WALL + 0.01]:
		k.box(t * MeshKit.xf(Vector3(c, SILL, z)), Vector3(1.26, 0.05, 0.03), Color("a8a49a"))
		k.box(t * MeshKit.xf(Vector3(c, LINTEL, z)), Vector3(1.26, 0.05, 0.03), Color("a8a49a"))
		for x: float in [-0.61, 0.61]:
			k.box(t * MeshKit.xf(Vector3(c + x, (SILL + LINTEL) * 0.5, z)), Vector3(0.04, LINTEL - SILL, 0.03), Color("a8a49a"))
	# Blinds half down on the inside.
	for i in 4:
		k.box(t * MeshKit.xf(Vector3(c, LINTEL - 0.06 - i * 0.07, -HZ + WALL + 0.03), Vector3(-30, 0, 0)), Vector3(1.16, 0.035, 0.006), Color("d8d4c8"))


## The front's siding lines and blue stripe (round the door and windows),
## the company name, rust weeping from the roof edge, mud up the skirt.
static func _front_dressing(k: MeshKit, t: Transform3D) -> void:
	var z := -HZ - 0.005
	var spans := [Vector2(-HX, DOOR_X.x - 0.06), Vector2(DOOR_X.y + 0.06, HX)]
	for i in 9:
		var y := 0.85 + i * 0.28
		for span: Vector2 in spans:
			var a := span.x
			for c: float in WINDOWS:
				if y > SILL and y < LINTEL and c - 0.6 > a and c - 0.6 < span.y:
					k.box(t * MeshKit.xf(Vector3((a + c - 0.64) * 0.5, y, z)), Vector3(c - 0.64 - a, 0.02, 0.01), SKIN.darkened(0.12))
					a = c + 0.64
			if span.y > a:
				k.box(t * MeshKit.xf(Vector3((a + span.y) * 0.5, y, z)), Vector3(span.y - a, 0.02, 0.01), SKIN.darkened(0.12))
	for span: Vector2 in spans:
		k.box(t * MeshKit.xf(Vector3((span.x + span.y) * 0.5, 1.0, z - 0.005)), Vector3(span.y - span.x, 0.12, 0.01), STRIPE)
	k.text(t * MeshKit.xf(Vector3(-1.4, 2.92, -HZ - 0.02), Vector3(0, 180, 0)), "RIDGELINE", 0.06, STRIPE)
	BuildingsCamps.ridgeline_logo(k, t * MeshKit.xf(Vector3(-3.4, 2.9, -HZ - 0.02)), 0.55, STRIPE)
	# The door's steps and rail.
	for i in 3:
		k.box(t * MeshKit.xf(Vector3(1.5, 0.15 + i * 0.18, -HZ - 0.35 - (2 - i) * 0.25)), Vector3(1.1, 0.06, 0.3), Color("6a6c6a"))
		for x: float in [0.97, 2.03]:
			k.box(t * MeshKit.xf(Vector3(x, 0.08 + i * 0.09, -HZ - 0.35 - (2 - i) * 0.25)), Vector3(0.04, 0.16 + i * 0.18, 0.3), Color("5a5c5a"))
	k.cyl_between(t * Vector3(2.1, 0.0, -HZ - 1.0), t * Vector3(2.1, FLOOR + 0.9, -HZ - 0.3), 0.025, 0.025, 6, Color("9a9c98"))
	k.cyl_between(t * Vector3(2.1, FLOOR + 0.9, -HZ - 0.3), t * Vector3(2.1, FLOOR + 0.9, -HZ - 0.05), 0.025, 0.025, 6, Color("9a9c98"))
	for i in 18:
		var x := k.rng.randf_range(-HX + 0.2, HX - 0.2)
		if x > DOOR_X.x - 0.1 and x < DOOR_X.y + 0.1:
			continue
		var length := k.rng.randf_range(0.15, 0.9)
		k.box(t * MeshKit.xf(Vector3(x, 3.25 - length * 0.5, -HZ - 0.012)), Vector3(k.rng.randf_range(0.012, 0.035), length, 0.002), Color("a89878").darkened(k.rng.randf_range(0.0, 0.2)))
	for i in 40:
		var x := k.rng.randf_range(-HX, HX)
		if x > DOOR_X.x - 0.05 and x < DOOR_X.y + 0.05:
			continue
		var y := 0.66 + pow(k.rng.randf(), 2.0) * 0.4
		k.flat(t * MeshKit.xf(Vector3(x, y, -HZ - 0.013 - i * 0.00005), Vector3(-90, 0, 0)), k.splotch(lerpf(0.09, 0.025, (y - 0.66) / 0.4), 7, 0.5), Color("6a5a44").darkened(k.rng.randf_range(0.0, 0.25)))
	# An air conditioner on the west end, a meter box on the east.
	k.box(t * MeshKit.xf(Vector3(-HX - 0.25, 2.6, 0.3)), Vector3(0.5, 0.6, 0.9), Color("b8b4a8"))
	for i in 5:
		k.box(t * MeshKit.xf(Vector3(-HX - 0.505, 2.45 + i * 0.07, 0.3)), Vector3(0.01, 0.02, 0.8), Color("6a6860"))
	k.box(t * MeshKit.xf(Vector3(HX + 0.4, 0.5, 0.4)), Vector3(0.6, 1.0, 0.6), Color("c8c4b0"))


# --- inside ---------------------------------------------------------------------

static func _inside(k: MeshKit, t: Transform3D) -> void:
	var f := FLOOR
	# The desk along the back wall with a laptop, papers, a hard hat, a mug
	# and a satellite phone, and a rolling chair.
	BuildingsCabins.table(k, t * Vector3(-2.4, f, 0.86), Vector3(1.6, 0.76, 0.7), Color("8a8478"))
	var top := f + 0.76
	_laptop(k, t * MeshKit.xf(Vector3(-2.65, top, 0.82), Vector3(0, 8, 0)))
	for i in 4:
		k.box(t * MeshKit.xf(Vector3(-2.05 + i * 0.012, top + 0.003 + i * 0.002, 0.7), Vector3(0, -6.0 + i * 5.0, 0)), Vector3(0.22, 0.002, 0.3), Color("ece6d4").darkened(i * 0.03))
	k.text(t * MeshKit.xf(Vector3(-2.04, top + 0.012, 0.66), Vector3(-90, 0, 0)), "DH-21 LOG", 0.006, Color("3a3a3a"))
	_hard_hat(k, t * MeshKit.xf(Vector3(-1.85, top, 1.0), Vector3(0, 30, 0)))
	k.cyl(t * MeshKit.xf(Vector3(-3.0, top, 1.0)), 0.045, 0.045, 0.1, 10, Color("a83a2a"))
	k.box(t * MeshKit.xf(Vector3(-3.05, top + 0.02, 0.7), Vector3(0, -20, 0)), Vector3(0.07, 0.04, 0.17), Color("2a2a2a"))
	k.cyl_between(t * Vector3(-3.03, top + 0.04, 0.63), t * Vector3(-3.03, top + 0.14, 0.62), 0.008, 0.008, 5, Color("2a2a2a"))
	_chair(k, t * MeshKit.xf(Vector3(-2.4, f, 0.22), Vector3(0, 10, 0)))
	# A filing cabinet in the corner, a drawer ajar.
	k.box(t * MeshKit.xf(Vector3(-3.65, f + 0.66, 0.92)), Vector3(0.48, 1.32, 0.6), Color("7a8478"))
	for i in 4:
		var y := f + 0.2 + i * 0.31
		var ajar := 0.12 if i == 1 else 0.0
		k.box(t * MeshKit.xf(Vector3(-3.65, y, 0.62 - ajar * 0.5)), Vector3(0.44, 0.27, 0.01 + ajar), Color("848e82"))
		k.box(t * MeshKit.xf(Vector3(-3.65, y + 0.06, 0.61 - ajar)), Vector3(0.12, 0.02, 0.02), Color("3a3a3a"))
	# Steel shelving with core boxes on the back wall's east end.
	for x: float in [2.33, 3.88]:
		for z: float in [0.86, 1.2]:
			k.box(t * MeshKit.xf(Vector3(x, f + 0.92, z)), Vector3(0.04, 1.84, 0.04), Color("6a6c68"))
	for level in 4:
		var y := f + 0.12 + level * 0.55
		k.box(t * MeshKit.xf(Vector3(3.1, y, 1.03)), Vector3(1.6, 0.03, 0.38), Color("7a7c78"))
		if level == 3:
			continue
		for j in 3:
			var x := 2.62 + j * 0.48
			k.box(t * MeshKit.xf(Vector3(x, y + 0.065, 1.03), Vector3(0, (j + level) % 3 * 2.0, 0)), Vector3(0.44, 0.1, 0.34), Color("c09a64").darkened(0.06 * j))
			k.text(t * MeshKit.xf(Vector3(x, y + 0.07, 0.855), Vector3(0, 180, 0)), "DH-%d" % (14 + level * 3 + j), 0.006, Color("2a2a2a"))
	# The whiteboard on the east end: the drilling schedule.
	var board := t * MeshKit.xf(Vector3(HX - WALL - 0.012, f + 1.5, -0.2), Vector3(0, -90, 0))
	k.box(board, Vector3(1.4, 0.9, 0.02), Color("6a6c68"))
	k.box(board * MeshKit.xf(Vector3(0, 0, 0.012)), Vector3(1.34, 0.84, 0.004), Color("f2f2ee"))
	var lines := ["DRILL SCHEDULE", "DH-21  340 M  DONE", "DH-22  MON", "DH-23  RIM - HOLD", "CORE TO TRUCK FRI"]
	for i in lines.size():
		var ink := Color("2a4a8a") if i != 3 else Color("b03a2a")
		k.text(board * MeshKit.xf(Vector3(0, 0.3 - i * 0.14, 0.016)), str(lines[i]), 0.011 if i == 0 else 0.009, ink)
	# A hi-vis vest on a hook by the door, a heater, a bin.
	var hook := t * MeshKit.xf(Vector3(0.5, f + 1.55, -HZ + WALL + 0.03))
	k.cyl_between(hook * Vector3(0, 0, -0.02), hook * Vector3(0, 0.03, 0.06), 0.008, 0.008, 5, Color("3a3a3a"))
	k.use(MeshKit.CLOTH)
	k.quad_facing(hook * Vector3(-0.24, 0.02, 0.04), hook * Vector3(0.24, 0.02, 0.04), hook * Vector3(0.22, -0.62, 0.05),
		hook * Vector3(-0.22, -0.62, 0.05), Color("cdd83a"), t.basis * Vector3.BACK)
	k.use(MeshKit.SOLID)
	for y: float in [-0.25, -0.45]:
		k.box(hook * MeshKit.xf(Vector3(0, y, 0.055)), Vector3(0.44, 0.04, 0.004), Color("dcdcd4"))
	k.box(t * MeshKit.xf(Vector3(3.45, f + 0.3, -0.85)), Vector3(0.5, 0.6, 0.22), Color("8a3a2a"))
	k.use(MeshKit.GLOW).box(t * MeshKit.xf(Vector3(3.45, f + 0.32, -0.958)), Vector3(0.38, 0.24, 0.004), Color("ff7a3a"))
	k.use(MeshKit.SOLID)
	k.cyl(t * MeshKit.xf(Vector3(-0.3, f, -0.95)), 0.16, 0.14, 0.4, 10, Color("3a4a5a"))
	# A muddy mat inside the door and boot prints over the floor.
	k.box(t * MeshKit.xf(Vector3(1.5, f + 0.012, -0.85)), Vector3(0.8, 0.01, 0.55), Color("3a3430"))
	for i in 10:
		var p := Vector3(1.5, f + 0.011, -0.6).lerp(Vector3(-2.2, f + 0.011, 0.3), float(i) / 9.0) + Vector3(0, i * 0.0002, 0.12 * (1 if i % 2 == 0 else -1))
		k.flat(t * MeshKit.xf(p, Vector3(0, -70, 0)), k.splotch(0.07, 7, 0.3), Color("4e4436"))
	# Ceiling tubes.
	for x: float in TUBES:
		k.box(t * MeshKit.xf(Vector3(x, ROOF - 0.07, 0)), Vector3(1.25, 0.06, 0.22), Color("d8d8d0"))
		k.use(MeshKit.GLOW).box(t * MeshKit.xf(Vector3(x, ROOF - 0.102, 0)), Vector3(1.18, 0.008, 0.16), Color("f4f6ff"))
		k.use(MeshKit.SOLID)


## An open laptop (base at t's origin, screen toward -Z of t facing +Z).
static func _laptop(k: MeshKit, t: Transform3D) -> void:
	k.box(t * MeshKit.xf(Vector3(0, 0.01, 0)), Vector3(0.34, 0.02, 0.24), Color("2a2c2e"))
	k.box(t * MeshKit.xf(Vector3(0, 0.021, 0.02)), Vector3(0.3, 0.002, 0.12), Color("1a1c1e"))
	var lid := t * MeshKit.xf(Vector3(0, 0.02, -0.12), Vector3(-75, 0, 0))
	k.box(lid * MeshKit.xf(Vector3(0, 0.0, -0.115)), Vector3(0.34, 0.012, 0.23), Color("2a2c2e"))
	k.use(MeshKit.GLOW).box(lid * MeshKit.xf(Vector3(0, 0.0065, -0.115)), Vector3(0.3, 0.002, 0.19), Color("5a7a8e"))
	k.use(MeshKit.SOLID)


static func _hard_hat(k: MeshKit, t: Transform3D) -> void:
	k.blob(t * MeshKit.xf(Vector3(0, 0.02, 0)), Vector3(0.13, 0.11, 0.15), Color("eeece4"))
	k.box(t * MeshKit.xf(Vector3(0, 0.012, -0.15)), Vector3(0.2, 0.012, 0.1), Color("e4e2da"))


## A rolling office chair facing -Z at t.
static func _chair(k: MeshKit, t: Transform3D) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		k.cyl_between(t * Vector3(0, 0.08, 0), t * Vector3(cos(a) * 0.3, 0.05, sin(a) * 0.3), 0.015, 0.015, 5, Color("2a2a2a"))
		k.cyl(t * MeshKit.xf(Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3)), 0.025, 0.025, 0.05, 6, Color("1a1a1a"))
	k.cyl(t * MeshKit.xf(Vector3(0, 0.08, 0)), 0.025, 0.025, 0.36, 6, Color("4a4a4a"))
	k.box(t * MeshKit.xf(Vector3(0, 0.47, 0)), Vector3(0.46, 0.07, 0.44), Color("2e3a4a"))
	k.box(t * MeshKit.xf(Vector3(0, 0.8, 0.21), Vector3(-8, 0, 0)), Vector3(0.42, 0.55, 0.06), Color("2e3a4a"))


## The door leaf: a steel door 0.9 x 2.0 m reaching +X from its hinge, with a
## small window, a lever handle on both faces and a kick plate.
static func _door_leaf_mesh() -> ArrayMesh:
	return PropKit.mesh("office_trailer_door", func() -> ArrayMesh:
		var k := MeshKit.new(77)
		var w := DOOR_X.y - DOOR_X.x
		k.box(MeshKit.xf(Vector3(w * 0.5, 1.0, 0)), Vector3(w - 0.02, 1.98, 0.045), Color("b0aca2"))
		k.use(MeshKit.CLEAR).box(MeshKit.xf(Vector3(w * 0.5, 1.55, 0)), Vector3(0.3, 0.4, 0.05), Color(0.55, 0.68, 0.76, 0.35))
		k.use(MeshKit.SOLID)
		for z: float in [-0.03, 0.03]:
			k.box(MeshKit.xf(Vector3(w * 0.5, 1.55, z)), Vector3(0.36, 0.46, 0.008), Color("8a8880"))
			k.box(MeshKit.xf(Vector3(w - 0.12, 1.0, z * 1.6)), Vector3(0.14, 0.025, 0.025), Color("3a3a3a"))
			k.box(MeshKit.xf(Vector3(w * 0.5, 0.15, z)), Vector3(w - 0.08, 0.25, 0.006), Color("8a8c88"))
		return k.commit())
