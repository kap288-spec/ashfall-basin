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
##
## The lights (see light_up): two headlights on the nose ("LampL", "LampR",
## their lenses, and "BeamL", "BeamR", their SpotLight3Ds), a small lamp on
## the bars' pod ("Bars/PodLamp") and the tail lamps ("TailLamps"). The pod's
## instrument panel faces the rider: a gauge ("Bars/Dial", backlit while the
## engine runs, with "Bars/DashLight" on the panel), the headlight switch
## ("Bars/Switch/Lever", a toggle that flips about its X axis, see
## lever_angle) and a green lamp beside it ("Bars/Indicator").

const WHEEL_R := 0.31
const WHEEL_W := 0.24
## Wheel centers: half the track, and the axles along Z.
const TRACK_HALF := 0.48
const FRONT_AXLE := -0.62
const REAR_AXLE := 0.62
## The handlebars' pivot on the steering column.
const BARS_PIVOT := Vector3(0.0, 0.97, -0.43)
## The headlights' lens centers (x to either side) on the nose.
const LAMP := Vector3(0.21, 0.63, -1.042)
## The beams: warm halogen white, each aimed this far down and this far out
## to its own side. A spot's brightness falls off with distance as
## (1 - (d / range)^4)^2 * d^-attenuation; the painterly shaders light a
## surface fully where that is over one half, so this range and the low
## attenuation light trunks fully out to about 45 m along the beam, and the
## ground fading out by about 60 m.
const BEAM_COLOR := Color("ffe9c4")
const BEAM_ENERGY := 3.2
const BEAM_RANGE := 70.0
const BEAM_ATTENUATION := 0.08
const BEAM_ANGLE := 34.0
const BEAM_PITCH_DEG := -4.0
const BEAM_TOE_DEG := 7.0
## The pod's instrument panel, in the bars' space: its center on the pod's
## back, tilted 45° toward the rider's eyes. In the panel's own space X runs
## across, +Y faces the rider and -Z runs up the panel, away from them.
const PANEL := Vector3(0.0, 0.129, 0.025)
const PANEL_TILT_DEG := 45.0
## The headlight switch on the panel, and how far its lever leans either way:
## up the panel (toward "ON") when on, down it when off.
const SWITCH := Vector3(0.045, 0.006, 0.0)
const SWITCH_THROW_DEG := 26.0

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
const CHROME := Color("b4b6ae")
const DIAL := Color("d9d3bf")
const NEEDLE := Color("c8402c")
const INDICATOR := Color("2c4a30")
## Lit lamps: (color, glow). Over 1 they are brighter than white.
const HEAD_GLOW := [Color("fff3dc"), 6.0]
const TAIL_GLOW := [Color("ff3020"), 2.6]
const INDICATOR_GLOW := [Color("54ff6a"), 3.0]
const DIAL_GLOW := [Color("e8f0d6"), 0.55]
## The glow round a lit lamp seen from in front of it (see FLARE_SHADER):
## node, where, size, color, strength. The headlights' and the pod lamp's
## face ahead, the tail lamps' behind.
const FLARES := [
	["FlareL", Vector3(-0.21, 0.63, -1.05), 0.6, Color("fff0d8"), 0.9],
	["FlareR", Vector3(0.21, 0.63, -1.05), 0.6, Color("fff0d8"), 0.9],
	["Bars/FlarePod", Vector3(0.0, 0.1, -0.085), 0.45, Color("fff0d8"), 0.6],
	["FlareTailL", Vector3(-0.25, 0.66, 1.015), 0.3, Color("ff3020"), 0.7],
	["FlareTailR", Vector3(0.25, 0.66, 1.015), 0.3, Color("ff3020"), 0.7],
]
## A soft glow drawn facing the camera and a little toward it (so the lamp's
## own housing doesn't cut it), added to what is behind; it fades out as the
## lamp turns away from the camera, so a rider never sees their own.
const FLARE_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;
uniform float lift = 0.2;
varying float facing;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 forward = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	vec3 to_eye = normalize(-center);
	facing = dot(forward, to_eye);
	vec3 corner = center + to_eye * lift + vec3(VERTEX.xy, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(corner, 1.0);
}

void fragment() {
	float d = clamp(1.0 - length(UV - vec2(0.5)) * 2.0, 0.0, 1.0);
	float glow = d * d * d + d * 0.12;
	ALBEDO = tint.rgb * glow * strength * smoothstep(0.1, 0.75, facing);
}
"""

static var _glows: Dictionary = {}
static var _flare_shader: Shader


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
	_add_lamps(root)
	_add_dash(bars)
	light_up(root, false, false)
	return root


## Lights the headlights (`lit`: the lenses, the beams, the tail lamps and
## the green indicator) and the dashboard (`running`: the gauge's backlight).
static func light_up(model: Node3D, lit: bool, running: bool) -> void:
	for beam: String in ["BeamL", "BeamR"]:
		(model.get_node(beam) as Light3D).visible = lit
	for lamp: String in ["LampL", "LampR", "Bars/PodLamp"]:
		_set_glow(model.get_node(lamp), HEAD_GLOW if lit else [])
	_set_glow(model.get_node("TailLamps"), TAIL_GLOW if lit else [])
	for flare: Array in FLARES:
		(model.get_node(str(flare[0])) as Node3D).visible = lit
	_set_glow(model.get_node("Bars/Indicator"), INDICATOR_GLOW if lit else [])
	_set_glow(model.get_node("Bars/Dial"), DIAL_GLOW if running else [])
	(model.get_node("Bars/DashLight") as Light3D).visible = running


## Whether the beams cast shadows (trunks in front shade what's behind them).
static func shadow_beams(model: Node3D, on: bool) -> void:
	for beam: String in ["BeamL", "BeamR"]:
		(model.get_node(beam) as Light3D).shadow_enabled = on


## The switch lever's tilt about its X axis, in radians, for the switch `on`.
static func lever_angle(on: bool) -> float:
	return deg_to_rad(-SWITCH_THROW_DEG if on else SWITCH_THROW_DEG)


## The glowing look of a lit lamp: `glow` is [color, strength] (see
## HEAD_GLOW), or empty for the lamp's own unlit colors.
static func _set_glow(node: Node, glow: Array) -> void:
	(node as GeometryInstance3D).material_override = null if glow.is_empty() else glow_material(glow[0], glow[1])


## An emissive material glowing `color` `strength` times over (cached).
static func glow_material(color: Color, strength: float) -> StandardMaterial3D:
	var key := "%s %s" % [color.to_html(), strength]
	if not _glows.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = strength
		mat.roughness = 0.35
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_glows[key] = mat
	return _glows[key]


# --- lamps -----------------------------------------------------------------------

## The headlight lenses and their beams, the tail lamps, and the pod's lamp.
static func _add_lamps(root: Node3D) -> void:
	var lens := PropKit.mesh("quad_lens", func() -> ArrayMesh: return _lens_mesh(0.047))
	for side: int in [-1, 1]:
		var at := Vector3(LAMP.x * side, LAMP.y, LAMP.z)
		var suffix := "L" if side < 0 else "R"
		PropKit.add_mesh(root, lens, "Lamp" + suffix, MeshKit.xf(at), false)
		var beam := SpotLight3D.new()
		beam.name = "Beam" + suffix
		beam.position = at + Vector3(0.0, 0.0, -0.02)
		beam.rotation_degrees = Vector3(BEAM_PITCH_DEG, -BEAM_TOE_DEG * side, 0.0)
		beam.light_color = BEAM_COLOR
		beam.light_energy = BEAM_ENERGY
		beam.spot_range = BEAM_RANGE
		beam.spot_attenuation = BEAM_ATTENUATION
		beam.spot_angle = BEAM_ANGLE
		beam.spot_angle_attenuation = 1.8
		beam.shadow_enabled = true
		beam.shadow_bias = 0.04
		beam.light_specular = 0.2
		root.add_child(beam)
	PropKit.add_mesh(root, PropKit.mesh("quad_tail_lamps", _tail_lamps_mesh), "TailLamps", Transform3D.IDENTITY, false)
	for flare: Array in FLARES:
		var path := str(flare[0])
		var parent: Node3D = (root.get_node(path.get_base_dir()) as Node3D) if path.contains("/") else root
		var at: Vector3 = flare[1]
		var quad_mesh := QuadMesh.new()
		quad_mesh.size = Vector2.ONE * float(flare[2])
		var mi := PropKit.add_mesh(parent, quad_mesh, path.get_file(), MeshKit.xf(at, Vector3(0, 180 if at.z > 0.5 else 0, 0)), false)
		mi.material_override = _flare_material(flare[3], flare[4])
		mi.extra_cull_margin = 0.5
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


static func _flare_material(tint: Color, strength: float) -> ShaderMaterial:
	if _flare_shader == null:
		_flare_shader = Shader.new()
		_flare_shader.code = FLARE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _flare_shader
	mat.set_shader_parameter(&"tint", tint)
	mat.set_shader_parameter(&"strength", strength)
	return mat


## A headlight lens of radius `r`: a shallow domed disc facing -Z, its back
## on the origin.
static func _lens_mesh(r: float) -> ArrayMesh:
	var k := MeshKit.new(74)
	k.color_jitter = 0.0
	k.cyl_between(Vector3(0, 0, 0.004), Vector3(0, 0, -0.004), r, r, 16, LENS)
	k.blob(MeshKit.xf(Vector3(0, 0, -0.004), Vector3(-90, 0, 0)), Vector3(r * 0.92, 0.006, r * 0.92), LENS, 2, 0.0, false, 0.0)
	return k.commit()


static func _tail_lamps_mesh() -> ArrayMesh:
	var k := MeshKit.new(75)
	k.color_jitter = 0.0
	for x: float in [-0.25, 0.25]:
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(x - 0.05, 0.64, 1.0), Vector3(x + 0.05, 0.68, 1.013), TAIL)
	return k.commit()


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
	# Headlight housings with a steel bezel round each lens (the lenses are
	# their own nodes, to light up).
	for x: float in [-LAMP.x, LAMP.x]:
		k.cyl_between(Vector3(x, LAMP.y, -1.0), Vector3(x, LAMP.y, -1.038), 0.06, 0.06, 14, BLACK)
		k.cyl_between(Vector3(x, LAMP.y, -1.036), Vector3(x, LAMP.y, -1.044), 0.057, 0.055, 14, STEEL.lightened(0.25), false)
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
	# Black surrounds for the tail lamps under the back rack (the lamps are
	# their own node, to light up).
	for x: float in [-0.25, 0.25]:
		k.box_span(MeshKit.xf(Vector3.ZERO), Vector3(x - 0.06, 0.63, 0.99), Vector3(x + 0.06, 0.69, 1.006), BLACK)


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

## The instrument panel's transform in the bars' space (see PANEL).
static func panel_xf() -> Transform3D:
	return MeshKit.xf(PANEL, Vector3(PANEL_TILT_DEG, 0.0, 0.0))


## Shapes on the panel's face: `at` in the panel's space, standing on its
## face (y = 0).
static func _on_panel(at: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return panel_xf() * MeshKit.xf(at, rot_deg)


## The pod's parts that move or light up, under the bars: the gauge's face,
## the switch's lever on its pivot, the green lamp, the pod's own lamp and the
## light over the panel.
static func _add_dash(bars: Node3D) -> void:
	PropKit.add_mesh(bars, PropKit.mesh("quad_dial", _dial_mesh), "Dial", _on_panel(Vector3(-0.068, 0.004, 0.0)), false)
	var pivot := Node3D.new()
	pivot.name = "Switch"
	pivot.transform = _on_panel(SWITCH)
	bars.add_child(pivot)
	var lever := PropKit.add_mesh(pivot, PropKit.mesh("quad_lever", _lever_mesh), "Lever", Transform3D.IDENTITY, false)
	lever.rotation.x = lever_angle(false)
	PropKit.add_mesh(bars, PropKit.mesh("quad_indicator", func() -> ArrayMesh:
		var k := MeshKit.new(76)
		k.color_jitter = 0.0
		k.blob(MeshKit.xf(Vector3.ZERO), Vector3(0.0075, 0.005, 0.0075), INDICATOR, 2, 0.0, false, 0.0)
		return k.commit()), "Indicator", _on_panel(Vector3(0.104, 0.003, -0.004)), false)
	var pod_lens := PropKit.mesh("quad_pod_lens", func() -> ArrayMesh: return _lens_mesh(0.032))
	PropKit.add_mesh(bars, pod_lens, "PodLamp", MeshKit.xf(Vector3(0.0, 0.1, -0.078)), false)
	# A faint light over the panel while the engine runs, so the switch reads
	# at night. Short, so it lights the panel and nothing past the pod.
	var dash := OmniLight3D.new()
	dash.name = "DashLight"
	dash.transform = _on_panel(Vector3(0.0, 0.05, -0.05))
	dash.light_color = Color("d8f0d0")
	dash.light_energy = 0.35
	dash.omni_range = 0.24
	dash.omni_attenuation = 0.0
	dash.light_specular = 0.0
	dash.shadow_enabled = false
	bars.add_child(dash)


## The gauge's face: a pale disc, on the panel's face (its +Y faces out).
static func _dial_mesh() -> ArrayMesh:
	var k := MeshKit.new(77)
	k.color_jitter = 0.0
	k.cyl(MeshKit.xf(Vector3.ZERO), 0.031, 0.031, 0.002, 20, DIAL)
	return k.commit()


## The toggle's bat lever, standing up +Y from its pivot, with a pale tip.
static func _lever_mesh() -> ArrayMesh:
	var k := MeshKit.new(78)
	k.color_jitter = 0.0
	k.cyl(MeshKit.xf(Vector3.ZERO), 0.0042, 0.0034, 0.03, 8, CHROME)
	k.blob(MeshKit.xf(Vector3(0, 0.031, 0)), Vector3(0.0058, 0.0062, 0.0058), STENCIL, 1)
	return k.commit()


## Bars, grips, levers and the instrument pod, around BARS_PIVOT.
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
	_pod(k)
	return k.commit()


## The instrument pod on the bars: a plastic housing with a visor, a small
## lamp in front, and behind, the panel facing the rider: a gauge on the
## left, the headlight switch ("ON" above it, "LIGHTS" below) and its green
## lamp on the right. The dial's face, the lever, both lamps' lenses and
## the light over the panel are their own nodes (_add_dash).
static func _pod(k: MeshKit) -> void:
	# Side outline (z, y): the front, the visor over the panel, the sloping
	# panel face, the back.
	var outline := PackedVector2Array([Vector2(-0.06, 0.035), Vector2(-0.068, 0.155), Vector2(-0.042, 0.182),
		Vector2(-0.012, 0.176), Vector2(-0.01, 0.164), Vector2(0.06, 0.094), Vector2(0.06, 0.035)])
	k.prism(MeshKit.xf(Vector3.ZERO, Vector3(0, -90, 0)), outline, 0.28, PLASTIC, PLASTIC_DARK)
	# The pod lamp's housing on the front.
	k.cyl_between(Vector3(0, 0.1, -0.058), Vector3(0, 0.1, -0.076), 0.042, 0.04, 12, BLACK)
	k.cyl_between(Vector3(0, 0.1, -0.074), Vector3(0, 0.1, -0.08), 0.04, 0.039, 12, STEEL.lightened(0.25), false)
	# The panel: a black bezel over the face.
	k.box(_on_panel(Vector3(0, 0.0015, 0)), Vector3(0.262, 0.003, 0.094), Color("1a1c1b"))
	# The fuel gauge: a chrome rim, ticks from E round to F, and the needle at
	# three quarters full (the face itself is the "Dial" node).
	var dial := Vector3(-0.068, 0.003, 0.0)
	k.cyl(_on_panel(dial), 0.036, 0.034, 0.008, 20, CHROME, false)
	for i in 5:
		var a := deg_to_rad(-120.0 + i * 60.0)
		var tick := dial + Vector3(sin(a), 0.0, -cos(a)) * 0.024 + Vector3(0, 0.0035, 0)
		k.box(_on_panel(tick, Vector3(0, -rad_to_deg(a), 0)), Vector3(0.0026, 0.001, 0.009 if i % 2 == 0 else 0.006), BLACK)
	for mark: Array in [["E", -120.0], ["F", 120.0]]:
		var a := deg_to_rad(mark[1])
		var at := dial + Vector3(sin(a), 0.0, -cos(a)) * 0.012 + Vector3(0, 0.0035, 0.004)
		k.text(_on_panel(at, Vector3(-90, 0, 0)), mark[0], 0.0024, BLACK)
	var needle := deg_to_rad(60.0)
	var dir := Vector3(sin(needle), 0.0, -cos(needle))
	k.box(_on_panel(dial + dir * 0.011 + Vector3(0, 0.0045, 0), Vector3(0, -rad_to_deg(needle), 0)), Vector3(0.0024, 0.0012, 0.027), NEEDLE)
	k.cyl(_on_panel(dial + Vector3(0, 0.0035, 0)), 0.0045, 0.0045, 0.0025, 8, BLACK)
	# The switch: a square base with a chrome nut, legends above and below.
	k.box(_on_panel(Vector3(SWITCH.x, 0.003, SWITCH.z)), Vector3(0.026, 0.004, 0.03), BLACK.lightened(0.05))
	k.cyl(_on_panel(Vector3(SWITCH.x, 0.004, SWITCH.z)), 0.0085, 0.0085, 0.004, 6, CHROME, true, false)
	k.text(_on_panel(Vector3(SWITCH.x, 0.0035, -0.035), Vector3(-90, 0, 0)), "ON", 0.0036, STENCIL)
	k.text(_on_panel(Vector3(SWITCH.x, 0.0035, 0.033), Vector3(-90, 0, 0)), "LIGHTS", 0.0024, STENCIL)
	# The green lamp's chrome bezel.
	k.cyl(_on_panel(Vector3(0.104, 0.002, -0.004)), 0.0105, 0.0095, 0.004, 12, CHROME, false)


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
