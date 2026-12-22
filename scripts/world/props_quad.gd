class_name PropsQuad
extends RefCounted
## The research project's forest quad, a utility ATV about 2 m long and 1.2 m
## wide, built in code from simple painterly shapes like the other vehicles
## (see PropsVehicles): sun-faded red plastics, black steel racks front and
## back, knobby tires, and an olive field crate strapped on the back rack.
## The nose points -Z and the origin is on the ground under its middle.
##
## The wheels and the handlebars are their own nodes so the Quad can turn and
## spin them: "Wheel0" to "Wheel3" (front left, front right, rear left, rear
## right) each hold a "Spin" node that rolls about X, and "Bars" turns about Y.
## "Headlight" is a SpotLight3D, off until the engine runs.

const WHEEL_R := 0.31
const WHEEL_W := 0.24
## Wheel centers: half the track, and the axles along Z.
const TRACK_HALF := 0.48
const FRONT_AXLE := -0.62
const REAR_AXLE := 0.62
## The handlebars' pivot on the steering column.
const BARS_PIVOT := Vector3(0.0, 0.97, -0.43)

const PLASTIC := Color("9b3d2b")
const PLASTIC_DARK := Color("7a3124")
const BLACK := Color("2b2a28")
const SEAT := Color("35312c")
const STEEL := Color("3a3a37")
const ENGINE := Color("57554f")
const TIRE := Color("262420")
const RIM := Color("6d6f66")
const LENS := Color("e6dcbc")
const TAIL := Color("8a2420")
const MUD := Color("5a4a36")
const CRATE := Color("5b6444")
const STRAP := Color("c78e2e")
const STENCIL := Color("e2dcc8")


## The whole quad, ready to drop in the world (no collider: the Quad body has
## its own).
static func quad() -> Node3D:
	var root := PropKit.root("quad_model")
	PropKit.add_mesh(root, PropKit.mesh("quad_body", _body_mesh), "Body")
	var bars := Node3D.new()
	bars.name = "Bars"
	bars.position = BARS_PIVOT
	root.add_child(bars)
	PropKit.add_mesh(bars, PropKit.mesh("quad_bars", _bars_mesh), "Mesh")
	var tire := PropKit.mesh("quad_wheel", _wheel_mesh)
	var spots := [Vector3(-TRACK_HALF, WHEEL_R, FRONT_AXLE), Vector3(TRACK_HALF, WHEEL_R, FRONT_AXLE),
		Vector3(-TRACK_HALF, WHEEL_R, REAR_AXLE), Vector3(TRACK_HALF, WHEEL_R, REAR_AXLE)]
	for i in 4:
		var pivot := Node3D.new()
		pivot.name = "Wheel%d" % i
		pivot.position = spots[i]
		root.add_child(pivot)
		var spin := Node3D.new()
		spin.name = "Spin"
		pivot.add_child(spin)
		var mesh := PropKit.add_mesh(spin, tire, "Tire")
		if (spots[i] as Vector3).x < 0.0:
			mesh.rotation.y = PI # Rim outward on the left side too.
	var light := SpotLight3D.new()
	light.name = "Headlight"
	light.position = Vector3(0.0, 0.64, -1.02)
	light.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
	light.light_color = Color("fff0d2")
	light.light_energy = 4.0
	light.spot_range = 42.0
	light.spot_angle = 34.0
	light.spot_attenuation = 0.7
	light.shadow_enabled = true
	light.visible = false
	root.add_child(light)
	return root


# --- body ----------------------------------------------------------------------

static func _body_mesh() -> ArrayMesh:
	var k := MeshKit.new(71)
	k.color_jitter = 0.03
	_chassis(k)
	_fenders(k)
	_hood_and_seat(k)
	_racks(k)
	_bumpers(k)
	_crate(k)
	_mud(k)
	return k.commit()


## Frame rails, the engine, footboards, the exhaust.
static func _chassis(k: MeshKit) -> void:
	for x: float in [-0.17, 0.17]:
		k.tube(PackedVector3Array([Vector3(x, 0.42, -0.98), Vector3(x, 0.3, -0.7), Vector3(x, 0.27, 0.0),
			Vector3(x, 0.3, 0.7), Vector3(x, 0.44, 0.98)]), 0.022, 6, STEEL)
	for z: float in [-0.62, -0.1, 0.4, 0.62]:
		k.cyl_between(Vector3(-0.19, 0.29, z), Vector3(0.19, 0.29, z), 0.018, 0.018, 6, STEEL)
	# Skid plate, engine and its cooling fins.
	k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.2, 0.2, -0.55), Vector3(0.2, 0.24, 0.45), BLACK)
	k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.17, 0.26, -0.32), Vector3(0.17, 0.56, 0.18), ENGINE)
	for i in 5:
		var y := 0.34 + i * 0.045
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.2, y, -0.3), Vector3(0.2, y + 0.018, -0.02), ENGINE.lightened(0.08))
	# Axle housings and drive shafts.
	for z: float in [FRONT_AXLE, REAR_AXLE]:
		k.cyl_between(Vector3(-TRACK_HALF + 0.1, WHEEL_R, z), Vector3(TRACK_HALF - 0.1, WHEEL_R, z), 0.035, 0.035, 8, STEEL)
		k.box(MeshKit.xf(Vector3(0, WHEEL_R, z)), Vector3(0.16, 0.14, 0.14), ENGINE.darkened(0.1))
	k.cyl_between(Vector3(0, 0.3, -0.3), Vector3(0, WHEEL_R, FRONT_AXLE + 0.07), 0.025, 0.025, 6, STEEL)
	k.cyl_between(Vector3(0, 0.3, 0.18), Vector3(0, WHEEL_R, REAR_AXLE - 0.07), 0.03, 0.03, 6, STEEL)
	# Footboards with a raised lip and a tread of ribs.
	for sx: float in [-1.0, 1.0]:
		var x0 := sx * 0.2
		var x1 := sx * 0.47
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(minf(x0, x1), 0.3, -0.24), Vector3(maxf(x0, x1), 0.33, 0.27), BLACK)
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(minf(x1, sx * 0.44), 0.33, -0.24), Vector3(maxf(x1, sx * 0.44), 0.38, 0.27), BLACK.lightened(0.04))
		for i in 6:
			var z := -0.18 + i * 0.08
			k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(minf(x0, x1) + 0.02, 0.33, z), Vector3(maxf(x0, x1) - 0.02, 0.345, z + 0.025), STEEL)
	# Exhaust: down pipe to a muffler under the back right of the rack.
	var pipe := Color("4c4640")
	k.tube(PackedVector3Array([Vector3(0.12, 0.5, -0.05), Vector3(0.2, 0.46, 0.2), Vector3(0.27, 0.54, 0.5)]), 0.025, 6, pipe)
	k.cyl_between(Vector3(0.28, 0.56, 0.48), Vector3(0.28, 0.6, 0.98), 0.06, 0.05, 10, pipe)
	k.cyl_between(Vector3(0.28, 0.6, 0.98), Vector3(0.28, 0.61, 1.02), 0.022, 0.022, 6, BLACK)


## Side outline (z, y) of a fender over the wheel on the axle at `axle`: a
## flat top from z0 to z1 at `top` with a turned-down lip in front, the ends
## dropping to `low`, and the wheel's arch (radius `r`) cut from beneath.
static func _fender_outline(z0: float, z1: float, top: float, low: float, axle: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(Vector2(z0, low))
	out.append(Vector2(z0 - 0.025, top - 0.07))
	out.append(Vector2(z0 + 0.05, top))
	out.append(Vector2(z1 - 0.07, top))
	out.append(Vector2(z1 + 0.01, top - 0.08))
	out.append(Vector2(z1, low))
	var a0 := asin(clampf((low - WHEEL_R) / r, -1.0, 1.0))
	for i in 15:
		var t := lerpf(a0, PI - a0, i / 14.0)
		out.append(Vector2(axle + cos(t) * r, WHEEL_R + sin(t) * r))
	return out


## Fenders over all four wheels, each a band of plastic extruded across X.
static func _fenders(k: MeshKit) -> void:
	var side := MeshKit.xf(Vector3.ZERO, Vector3(0, -90, 0))
	var front := _fender_outline(-1.0, -0.24, 0.75, 0.54, FRONT_AXLE, 0.385)
	var rear := _fender_outline(0.2, 1.0, 0.77, 0.55, REAR_AXLE, 0.385)
	for sx: float in [-1.0, 1.0]:
		k.prism(MeshKit.xf(Vector3(sx * 0.485, 0, 0)) * side, front, 0.3, PLASTIC, PLASTIC_DARK)
		k.prism(MeshKit.xf(Vector3(sx * 0.485, 0, 0)) * side, rear, 0.3, PLASTIC, PLASTIC_DARK)
		# Mud flaps behind each wheel.
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(sx * 0.38 - 0.1, 0.36, -0.235), Vector3(sx * 0.38 + 0.1, 0.55, -0.225), BLACK)
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(sx * 0.48 - 0.11, 0.3, 0.995), Vector3(sx * 0.48 + 0.11, 0.55, 1.005), BLACK)
	# Black trim along the fenders' outer edges.
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.638
		k.tube(PackedVector3Array([Vector3(x, 0.56, -1.0), Vector3(x, 0.7, -0.99), Vector3(x, 0.752, -0.9),
			Vector3(x, 0.752, -0.32), Vector3(x, 0.68, -0.23)]), 0.012, 5, BLACK)
		k.tube(PackedVector3Array([Vector3(x, 0.7, 0.22), Vector3(x, 0.772, 0.3), Vector3(x, 0.772, 0.92),
			Vector3(x, 0.7, 1.01), Vector3(x, 0.56, 1.0)]), 0.012, 5, BLACK)


## Nose, headlights, fuel tank, side panels and the seat.
static func _hood_and_seat(k: MeshKit) -> void:
	var side := MeshKit.xf(Vector3.ZERO, Vector3(0, -90, 0))
	# The nose between the front fenders, sloping back to the tank.
	var nose := PackedVector2Array([Vector2(-1.0, 0.46), Vector2(-1.03, 0.6), Vector2(-0.97, 0.7),
		Vector2(-0.6, 0.735), Vector2(-0.3, 0.75), Vector2(-0.26, 0.5)])
	k.prism(side, nose, 0.68, PLASTIC, PLASTIC_DARK)
	# Grille and headlights on the nose.
	k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.2, 0.48, -1.025), Vector3(0.2, 0.56, -1.012), BLACK)
	for i in 3:
		var y := 0.495 + i * 0.022
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.18, y, -1.03), Vector3(0.18, y + 0.008, -1.024), STEEL)
	for x: float in [-0.21, 0.21]:
		k.cyl_between(Vector3(x, 0.63, -1.0), Vector3(x, 0.63, -1.04), 0.06, 0.06, 12, BLACK)
		k.cyl_between(Vector3(x, 0.63, -1.04), Vector3(x, 0.63, -1.046), 0.047, 0.047, 12, LENS)
	# Tank and console ahead of the seat, with the fuel cap.
	var tank := PackedVector2Array([Vector2(-0.38, 0.7), Vector2(-0.3, 0.84), Vector2(-0.1, 0.88),
		Vector2(0.0, 0.86), Vector2(0.02, 0.7)])
	k.prism(side, tank, 0.4, PLASTIC, PLASTIC_DARK)
	k.cyl_between(Vector3(0.0, 0.87, -0.18), Vector3(0.0, 0.905, -0.18), 0.04, 0.036, 10, BLACK)
	# Side panels under the seat.
	for sx: float in [-1.0, 1.0]:
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(sx * 0.2 - 0.03, 0.42, -0.02), Vector3(sx * 0.2 + 0.03, 0.79, 0.52), PLASTIC_DARK)
	# The seat: a padded slab, rounded at both ends, on a black base.
	k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.19, 0.76, -0.06), Vector3(0.19, 0.8, 0.62), BLACK)
	k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.17, 0.8, -0.02), Vector3(0.17, 0.89, 0.56), SEAT)
	k.blob(MeshKit.xf(Vector3(0, 0.845, -0.02)), Vector3(0.17, 0.045, 0.06), SEAT, 2)
	k.blob(MeshKit.xf(Vector3(0, 0.845, 0.56)), Vector3(0.17, 0.045, 0.06), SEAT, 2)
	k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.16, 0.888, 0.05), Vector3(0.16, 0.893, 0.5), SEAT.lightened(0.06))
	# Steering column up to the bars.
	k.cyl_between(Vector3(0, 0.72, -0.36), BARS_PIVOT + Vector3(0, -0.02, 0.01), 0.028, 0.028, 8, STEEL)
	# Tail lights under the back rack.
	for x: float in [-0.25, 0.25]:
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(x - 0.05, 0.64, 1.0), Vector3(x + 0.05, 0.68, 1.012), TAIL)


## A rack: a steel rim tube round a rectangle at height y, cross bars, and
## legs down to the fenders.
static func _rack(k: MeshKit, x: float, z0: float, z1: float, y: float, legs_y: float) -> void:
	var r := 0.013
	k.tube(PackedVector3Array([Vector3(-x, y, z0), Vector3(x, y, z0), Vector3(x, y, z1), Vector3(-x, y, z1),
		Vector3(-x, y, z0)]), r, 6, STEEL)
	var bars := 5
	for i in range(1, bars):
		var z := lerpf(z0, z1, float(i) / bars)
		k.cyl_between(Vector3(-x, y - 0.004, z), Vector3(x, y - 0.004, z), r * 0.8, r * 0.8, 5, STEEL)
	for xx: float in [-x * 0.35, x * 0.35]:
		k.cyl_between(Vector3(xx, y - 0.008, z0), Vector3(xx, y - 0.008, z1), r * 0.8, r * 0.8, 5, STEEL)
	for corner: Vector2 in [Vector2(-x * 0.92, z0 + 0.04), Vector2(x * 0.92, z0 + 0.04),
			Vector2(-x * 0.92, z1 - 0.04), Vector2(x * 0.92, z1 - 0.04)]:
		k.cyl_between(Vector3(corner.x, legs_y, corner.y), Vector3(corner.x, y, corner.y), r, r, 5, STEEL)


static func _racks(k: MeshKit) -> void:
	_rack(k, 0.44, -1.0, -0.42, 0.81, 0.73)
	_rack(k, 0.47, 0.4, 1.0, 0.85, 0.75)


## Brush guard on the nose and a hitch bar behind.
static func _bumpers(k: MeshKit) -> void:
	k.tube(PackedVector3Array([Vector3(-0.3, 0.38, -0.98), Vector3(-0.3, 0.4, -1.1), Vector3(-0.27, 0.66, -1.11),
		Vector3(0.27, 0.66, -1.11), Vector3(0.3, 0.4, -1.1), Vector3(0.3, 0.38, -0.98)]), 0.02, 6, STEEL)
	k.cyl_between(Vector3(-0.3, 0.46, -1.105), Vector3(0.3, 0.46, -1.105), 0.016, 0.016, 6, STEEL)
	k.tube(PackedVector3Array([Vector3(-0.42, 0.44, 0.9), Vector3(-0.42, 0.42, 1.05), Vector3(0.42, 0.42, 1.05),
		Vector3(0.42, 0.44, 0.9)]), 0.02, 6, STEEL)
	k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(-0.04, 0.36, 1.0), Vector3(0.04, 0.42, 1.1), BLACK)


## The field crate strapped on the back rack, stenciled for the project.
static func _crate(k: MeshKit) -> void:
	var c := Vector3(0.0, 0.86, 0.7)
	var size := Vector3(0.58, 0.3, 0.46)
	k.box(MeshKit.xf(c + Vector3(0, size.y * 0.5, 0)), size, CRATE)
	k.box(MeshKit.xf(c + Vector3(0, size.y - 0.01, 0)), Vector3(size.x + 0.02, 0.03, size.z + 0.02), CRATE.darkened(0.12))
	for sx: float in [-1.0, 1.0]:
		k.box(MeshKit.xf(c + Vector3(sx * (size.x * 0.5 + 0.004), size.y * 0.55, 0)), Vector3(0.012, 0.06, 0.18), BLACK)
	k.text(MeshKit.xf(c + Vector3(0, 0.17, size.z * 0.5 + 0.003)), "WOLF PROJECT", 0.0095, STENCIL)
	k.text(MeshKit.xf(c + Vector3(0, 0.1, size.z * 0.5 + 0.003)), "ASHFALL 03", 0.008, STENCIL)
	# Two ratchet straps over the top, down to the rack's rails.
	for x: float in [-0.15, 0.15]:
		k.tube(PackedVector3Array([Vector3(x, 0.85, c.z - size.z * 0.5 - 0.06), Vector3(x, c.y + size.y + 0.012, c.z - size.z * 0.5 + 0.01),
			Vector3(x, c.y + size.y + 0.012, c.z + size.z * 0.5 - 0.01), Vector3(x, 0.85, c.z + size.z * 0.5 + 0.06)]), 0.008, 4, STRAP)
		k.box(MeshKit.xf(Vector3(x, c.y + size.y + 0.02, c.z - 0.05)), Vector3(0.04, 0.02, 0.07), STEEL.lightened(0.2))


## Dried mud thrown up on the fenders' flanks and the lower body.
static func _mud(k: MeshKit) -> void:
	for sx: float in [-1.0, 1.0]:
		for i in 26:
			var z := k.rng.randf_range(-0.98, 0.98)
			var y := 0.56 + pow(k.rng.randf(), 2.0) * 0.17
			var near_arch := absf(absf(z) - 0.62) < 0.33
			if near_arch:
				continue
			var r := lerpf(0.05, 0.015, (y - 0.56) / 0.17)
			k.flat(MeshKit.xf(Vector3(sx * (0.637 + i * 0.00004), y, z), Vector3(0, 0, sx * -90)), k.splotch(r, 7, 0.5),
				MUD.lerp(Color("7a6a50"), k.rng.randf() * 0.5))
	for i in 10:
		var x := k.rng.randf_range(-0.28, 0.28)
		k.flat(MeshKit.xf(Vector3(x, 0.52 + k.rng.randf() * 0.12, -1.036 - i * 0.00005), Vector3(-90, 0, 0)),
			k.splotch(k.rng.randf_range(0.015, 0.04), 7, 0.5), MUD)


# --- handlebars ------------------------------------------------------------------

## Bars, grips, levers and the little headlight pod, around BARS_PIVOT.
static func _bars_mesh() -> ArrayMesh:
	var k := MeshKit.new(72)
	k.tube(PackedVector3Array([Vector3(-0.44, 0.06, 0.06), Vector3(-0.3, 0.05, 0.03), Vector3(-0.12, 0.02, 0.0),
		Vector3(0.12, 0.02, 0.0), Vector3(0.3, 0.05, 0.03), Vector3(0.44, 0.06, 0.06)]), 0.013, 6, STEEL)
	k.box(MeshKit.xf(Vector3(0, 0.02, 0)), Vector3(0.12, 0.05, 0.06), BLACK)
	for sx: float in [-1.0, 1.0]:
		k.cyl_between(Vector3(sx * 0.33, 0.052, 0.035), Vector3(sx * 0.45, 0.062, 0.062), 0.019, 0.019, 8, BLACK)
		k.cyl_between(Vector3(sx * 0.45, 0.062, 0.062), Vector3(sx * 0.46, 0.063, 0.064), 0.021, 0.021, 8, BLACK.lightened(0.05))
		# Brake lever ahead of the grip, and a switch block.
		k.tube(PackedVector3Array([Vector3(sx * 0.28, 0.06, 0.02), Vector3(sx * 0.33, 0.05, -0.04),
			Vector3(sx * 0.43, 0.05, -0.03)]), 0.007, 4, STEEL.lightened(0.15))
		k.box(MeshKit.xf(Vector3(sx * 0.29, 0.06, 0.035)), Vector3(0.05, 0.04, 0.05), BLACK)
	# Thumb throttle on the right grip.
	k.box(MeshKit.xf(Vector3(0.31, 0.05, 0.075), Vector3(0, 0, -20)), Vector3(0.03, 0.012, 0.035), BLACK.lightened(0.08))
	# Pod with a small headlight and the instrument face.
	k.box(MeshKit.xf(Vector3(0, 0.1, -0.01)), Vector3(0.2, 0.09, 0.1), PLASTIC)
	k.cyl_between(Vector3(0, 0.1, -0.06), Vector3(0, 0.1, -0.075), 0.032, 0.032, 10, LENS)
	k.box(MeshKit.xf(Vector3(0, 0.147, 0.02), Vector3(-30, 0, 0)), Vector3(0.12, 0.004, 0.05), Color("1d2422"))
	k.box(MeshKit.xf(Vector3(-0.03, 0.149, 0.018), Vector3(-30, 0, 0)), Vector3(0.03, 0.002, 0.022), Color("a9b8a2"))
	return k.commit()


# --- wheel ---------------------------------------------------------------------

## One knobby tire on a steel rim, rolling about X, centered; the rim faces +X.
static func _wheel_mesh() -> ArrayMesh:
	var k := MeshKit.new(73)
	k.color_jitter = 0.02
	var hw := WHEEL_W * 0.5
	k.cyl_between(Vector3(-hw, 0, 0), Vector3(hw, 0, 0), WHEEL_R - 0.015, WHEEL_R - 0.015, 20, TIRE)
	for sx: float in [-1.0, 1.0]:
		k.cyl_between(Vector3(sx * hw, 0, 0), Vector3(sx * (hw + 0.012), 0, 0), WHEEL_R - 0.03, WHEEL_R - 0.07, 20, TIRE.lightened(0.03))
	var knobs := 22
	for i in knobs:
		var a := TAU * i / knobs
		var x := hw * 0.45 * (1.0 if i % 2 == 0 else -1.0)
		var at := Vector3(x, cos(a) * (WHEEL_R - 0.01), sin(a) * (WHEEL_R - 0.01))
		k.box(Transform3D(Basis(Vector3.RIGHT, a), at), Vector3(hw * 1.05, 0.03, 0.055), TIRE.lightened(0.02))
	# Rim, its lip, the hub and four lug nuts.
	k.cyl_between(Vector3(hw - 0.01, 0, 0), Vector3(hw + 0.01, 0, 0), 0.18, 0.18, 16, RIM)
	k.cyl_between(Vector3(hw + 0.01, 0, 0), Vector3(hw + 0.015, 0, 0), 0.18, 0.165, 16, RIM.darkened(0.15))
	k.cyl_between(Vector3(hw + 0.005, 0, 0), Vector3(hw + 0.035, 0, 0), 0.055, 0.045, 10, RIM.lightened(0.1))
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		k.box(MeshKit.xf(Vector3(hw + 0.02, cos(a) * 0.085, sin(a) * 0.085)), Vector3(0.02, 0.022, 0.022), STEEL.lightened(0.3))
	return k.commit()
