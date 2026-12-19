class_name MeshKit
extends RefCounted
## Builds chunky, flat-colored painterly meshes out of simple shapes (boxes,
## cylinders, blobs, lathes, extruded outlines, tubes and pixel text) at run
## time. Colors go into vertex colors, authored as sRGB like the generated
## painterly models; the painterly shaders turn them linear and light them in
## soft cel bands.
##
## Shapes are drawn into "surfaces", one per material: SOLID (closed shapes),
## CLOTH (two-sided: cloth, paper, leaves), GLOW (unshaded: flames, screens,
## daylight, the black void), CLEAR (see-through plastic), BEAM (additive light
## shafts), FENCE (chain-link) and WEB (faint matte cobwebs). commit() returns
## one ArrayMesh holding a surface for each material used, so a whole prop is
## one MeshInstance3D.
##
## Every shape takes a Transform3D that places its local space in the mesh;
## build them with MeshKit.xf(). Triangles are oriented from the normals they
## are given, so callers never have to think about winding order.

const OBJECT_SHADER: Shader = preload("res://art/shaders/painterly/painterly_object.gdshader")
const TWO_SIDED_SHADER: Shader = preload("res://art/shaders/painterly/painterly_object_two_sided.gdshader")

const SOLID := &"solid"
const CLOTH := &"cloth"
const GLOW := &"glow"
const CLEAR := &"clear"
const BEAM := &"beam"
const FENCE := &"fence"
const WEB := &"web"

## 3x5 pixel font for stenciled signs: rows top to bottom, "1" = paint.
const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011",
	"D": "110101101101110", "E": "111100110100111", "F": "111100110100100",
	"G": "011100101101011", "H": "101101111101101", "I": "111010010010111",
	"J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010",
	"P": "110101110100100", "Q": "010101101110011", "R": "110101110101101",
	"S": "011100010001110", "T": "111010010010010", "U": "101101101101111",
	"V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111", "0": "111101101101111",
	"1": "010110010010111", "2": "110001010100111", "3": "110001010001110",
	"4": "101101111001001", "5": "111100110001110", "6": "011100111101111",
	"7": "111001010010010", "8": "111101111101111", "9": "111101111001110",
	"-": "000000111000000", ".": "000000000000010", "!": "010010010000010",
	"/": "001001010100100", ":": "000010000010000", " ": "000000000000000",
}

static var _materials: Dictionary = {}
## Unit icospheres by subdivision level: [PackedVector3Array, PackedInt32Array].
static var _icospheres: Dictionary = {}

## Random source for color jitter and lumpy shapes; seeded per mesh so a mesh
## always comes out the same.
var rng := RandomNumberGenerator.new()
## How far each shape's color is randomly lightened or darkened.
var color_jitter := 0.04
var _tools: Dictionary = {}
var _surface: StringName = SOLID


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value


# --- Transforms --------------------------------------------------------------

## Transform at `pos`, rotated by `rot_deg` (Euler degrees, Godot's YXZ order)
## and scaled by `scl`.
static func xf(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	return Transform3D(basis.scaled_local(scl), pos)


## Transform whose local +Y runs from `a` toward `b`.
static func along(a: Vector3, b: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Transform3D(Basis(x, y, z), a)


# --- Materials ---------------------------------------------------------------

## The shared material for a surface name (cached: every prop uses the same
## few materials).
static func material(surface: StringName) -> Material:
	if _materials.has(surface):
		return _materials[surface]
	var mat: Material
	match surface:
		CLOTH:
			mat = _painterly(TWO_SIDED_SHADER)
		GLOW:
			mat = _unshaded(BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.BLEND_MODE_MIX)
		CLEAR:
			var clear := _unshaded(BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.BLEND_MODE_MIX)
			clear.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			clear.roughness = 0.25
			clear.metallic_specular = 0.8
			mat = clear
		BEAM:
			var beam := _unshaded(BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.BLEND_MODE_ADD)
			beam.no_depth_test = false
			beam.disable_receive_shadows = true
			mat = beam
		FENCE:
			mat = _chain_link()
		WEB:
			var web := _unshaded(BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.BLEND_MODE_MIX)
			web.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			web.roughness = 1.0
			web.metallic_specular = 0.0
			web.disable_receive_shadows = true
			mat = web
		_:
			mat = _painterly(OBJECT_SHADER)
	_materials[surface] = mat
	return mat


static func _painterly(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


static func _unshaded(transparency: BaseMaterial3D.Transparency, blend: BaseMaterial3D.BlendMode) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = transparency
	mat.blend_mode = blend
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## Chain-link fencing: a small diamond-wire texture made in code.
static func _chain_link() -> StandardMaterial3D:
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d1 := absi(((x + y) % 16) - 8)
			var d2 := absi(((x - y + 64) % 16) - 8)
			var wire := mini(d1, d2) >= 6
			img.set_pixel(x, y, Color(0.62, 0.64, 0.62, 1.0) if wire else Color(0, 0, 0, 0))
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.3
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	# Fence quads carry no UVs: map the wire in world space instead.
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(7.0, 7.0, 7.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat


# --- Building ----------------------------------------------------------------

## Draws the following shapes with `surface`'s material.
func use(surface: StringName) -> MeshKit:
	_surface = surface
	return self


## True when nothing has been drawn yet.
func is_empty() -> bool:
	return _tools.is_empty()


## The finished mesh: one surface per material used.
func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key: StringName in _tools:
		var st: SurfaceTool = _tools[key]
		st.set_material(material(key))
		st.commit(mesh)
	return mesh


func _tool() -> SurfaceTool:
	if not _tools.has(_surface):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[_surface] = st
	return _tools[_surface]


## A color lightened or darkened a little at random, for a hand-painted feel.
func vary(c: Color, amount: float = -1.0) -> Color:
	var a := color_jitter if amount < 0.0 else amount
	if a <= 0.0:
		return c
	var f := 1.0 + rng.randf_range(-a, a)
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)


func _emit(p: Vector3, n: Vector3, c: Color) -> void:
	var st := _tool()
	st.set_color(c)
	st.set_normal(n)
	st.add_vertex(p)


## Triangle with per-vertex normals and colors. It faces the side its normals
## point to, whatever order the corners come in.
func tri_n(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ca: Color, cb: Color, cc: Color) -> void:
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-14:
		return
	# Godot's front faces are clockwise: a, c, b for a counter-clockwise a, b, c.
	if g.dot(na + nb + nc) >= 0.0:
		_emit(a, na, ca)
		_emit(c, nc, cc)
		_emit(b, nb, cb)
	else:
		_emit(a, na, ca)
		_emit(b, nb, cb)
		_emit(c, nc, cc)


## Flat triangle facing `facing` (a rough outward direction).
func tri_facing(a: Vector3, b: Vector3, c: Vector3, color: Color, facing: Vector3) -> void:
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-14:
		return
	var n := g.normalized()
	if n.dot(facing) < 0.0:
		n = -n
	tri_n(a, b, c, n, n, n, color, color, color)


## Flat triangle, corners counter-clockwise seen from the side it faces.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-14:
		return
	var n := g.normalized()
	tri_n(a, b, c, n, n, n, color, color, color)


## Flat quad, corners counter-clockwise seen from the side it faces.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tri(a, b, c, color)
	tri(a, c, d, color)


## Flat quad facing `facing`.
func quad_facing(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, facing: Vector3) -> void:
	tri_facing(a, b, c, color, facing)
	tri_facing(a, c, d, color, facing)


# --- Shapes ------------------------------------------------------------------

## Box of `size` centered on t's origin.
func box(t: Transform3D, size: Vector3, color: Color) -> void:
	var c := vary(color)
	var h := size * 0.5
	var faces: Array[Array] = [
		[Vector3(h.x, 0, 0), Vector3(0, h.y, 0), Vector3(0, 0, h.z)],
		[Vector3(-h.x, 0, 0), Vector3(0, 0, h.z), Vector3(0, h.y, 0)],
		[Vector3(0, h.y, 0), Vector3(0, 0, h.z), Vector3(h.x, 0, 0)],
		[Vector3(0, -h.y, 0), Vector3(h.x, 0, 0), Vector3(0, 0, h.z)],
		[Vector3(0, 0, h.z), Vector3(h.x, 0, 0), Vector3(0, h.y, 0)],
		[Vector3(0, 0, -h.z), Vector3(0, h.y, 0), Vector3(h.x, 0, 0)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var shade := c.lightened(0.05) if n.y > 0.0 else (c.darkened(0.12) if n.y < 0.0 else c)
		quad_facing(t * (n - u - v), t * (n + u - v), t * (n + u + v), t * (n - u + v), shade, t.basis * n)


## Box from `lo` to `hi` corners (axis-aligned in t's space).
func box_span(t: Transform3D, lo: Vector3, hi: Vector3, color: Color) -> void:
	box(t * Transform3D(Basis.IDENTITY, (lo + hi) * 0.5), (hi - lo).abs(), color)


## Cylinder (or cone, with r1 = 0) along t's +Y from 0 to `h`.
func cyl(t: Transform3D, r0: float, r1: float, h: float, sides: int, color: Color,
		caps: bool = true, smooth: bool = true, top_color: Color = Color(0, 0, 0, 0)) -> void:
	var c0 := vary(color)
	var c1 := c0 if top_color.a == 0.0 else vary(top_color)
	var nb := t.basis.inverse().transposed()
	var slope := (r0 - r1) / maxf(h, 0.0001)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var b0 := t * (d0 * r0)
		var b1 := t * (d1 * r0)
		var t0 := t * (d0 * r1 + Vector3.UP * h)
		var t1 := t * (d1 * r1 + Vector3.UP * h)
		var n0 := (nb * (d0 + Vector3.UP * slope)).normalized()
		var n1 := (nb * (d1 + Vector3.UP * slope)).normalized()
		if not smooth:
			var dm := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
			n0 = (nb * (dm + Vector3.UP * slope)).normalized()
			n1 = n0
		tri_n(b0, b1, t1, n0, n1, n1, c0, c0, c1)
		if r1 > 0.0001:
			tri_n(b0, t1, t0, n0, n1, n0, c0, c1, c1)
		if caps:
			var up := (nb * Vector3.UP).normalized()
			if r1 > 0.0001:
				tri_n(t * (Vector3.UP * h), t0, t1, up, up, up, c1.lightened(0.06), c1.lightened(0.06), c1.lightened(0.06))
			if r0 > 0.0001:
				tri_n(t.origin, b1, b0, -up, -up, -up, c0.darkened(0.1), c0.darkened(0.1), c0.darkened(0.1))


## Cylinder from `a` to `b`.
func cyl_between(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, color: Color,
		caps: bool = true, smooth: bool = true) -> void:
	if a.distance_to(b) < 0.0001:
		return
	cyl(along(a, b), r0, r1, a.distance_to(b), sides, color, caps, smooth)


## Ellipsoid (an icosphere scaled to `radii`). `lump` pushes vertices in and
## out at random for rocks and heaps; `flat` gives faceted shading; `cut_y`
## drops the part below that local height (for blobs half sunk in the ground).
func blob(t: Transform3D, radii: Vector3, color: Color, subdiv: int = 1, lump: float = 0.0,
		flat: bool = false, cut_y: float = -2.0) -> void:
	var ico := icosphere(subdiv)
	var verts: PackedVector3Array = ico[0]
	var faces: PackedInt32Array = ico[1]
	var c := vary(color)
	var pts := PackedVector3Array()
	pts.resize(verts.size())
	for i in verts.size():
		var v := verts[i]
		var r := 1.0 + (rng.randf_range(-lump, lump) if lump > 0.0 else 0.0)
		var p := v * r
		if p.y < cut_y:
			p.y = cut_y
		pts[i] = p * radii
	var nb := t.basis.inverse().transposed()
	for f in range(0, faces.size(), 3):
		var ia := faces[f]
		var ib := faces[f + 1]
		var ic := faces[f + 2]
		if verts[ia].y < cut_y and verts[ib].y < cut_y and verts[ic].y < cut_y:
			continue
		var a := t * pts[ia]
		var b := t * pts[ib]
		var cc := t * pts[ic]
		if flat:
			var outward := (nb * ((pts[ia] + pts[ib] + pts[ic]) / (radii * radii))).normalized()
			tri_facing(a, b, cc, c, outward)
		else:
			var na := (nb * (pts[ia] / (radii * radii))).normalized()
			var nb2 := (nb * (pts[ib] / (radii * radii))).normalized()
			var nc := (nb * (pts[ic] / (radii * radii))).normalized()
			tri_n(a, b, cc, na, nb2, nc, c, c, c)


## Shape turned around t's +Y from a profile of (radius, height) points,
## bottom to top. `colors` (one per profile point) or `color_fn(ring, side)`
## override `color`; `smooth` blends normals between bands.
func lathe(t: Transform3D, profile: PackedVector2Array, sides: int, color: Color,
		colors: PackedColorArray = PackedColorArray(), smooth: bool = true,
		color_fn: Callable = Callable()) -> void:
	var nb := t.basis.inverse().transposed()
	var base := vary(color)
	var count := profile.size()
	var seg_normals: Array[Vector2] = []
	for k in count - 1:
		var d := profile[k + 1] - profile[k]
		seg_normals.append(Vector2(d.y, -d.x).normalized())
	for k in count - 1:
		var p0 := profile[k]
		var p1 := profile[k + 1]
		var n0 := seg_normals[k]
		var n1 := seg_normals[k]
		if smooth:
			if k > 0:
				n0 = (seg_normals[k - 1] + seg_normals[k]).normalized()
			if k < count - 2:
				n1 = (seg_normals[k] + seg_normals[k + 1]).normalized()
		var c0 := base if colors.is_empty() else colors[k]
		var c1 := base if colors.is_empty() else colors[k + 1]
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var q00 := t * (d0 * p0.x + Vector3.UP * p0.y)
			var q01 := t * (d1 * p0.x + Vector3.UP * p0.y)
			var q10 := t * (d0 * p1.x + Vector3.UP * p1.y)
			var q11 := t * (d1 * p1.x + Vector3.UP * p1.y)
			var m00 := (nb * (d0 * n0.x + Vector3.UP * n0.y)).normalized()
			var m01 := (nb * (d1 * n0.x + Vector3.UP * n0.y)).normalized()
			var m10 := (nb * (d0 * n1.x + Vector3.UP * n1.y)).normalized()
			var m11 := (nb * (d1 * n1.x + Vector3.UP * n1.y)).normalized()
			var e0 := c0
			var e1 := c1
			if color_fn.is_valid():
				e0 = color_fn.call(k, i)
				e1 = e0
			tri_n(q00, q01, q11, m00, m01, m11, e0, e0, e1)
			tri_n(q00, q11, q10, m00, m11, m10, e0, e1, e1)


## A closed outline (local x, y) extruded `depth` along t's z, centered.
func prism(t: Transform3D, outline: PackedVector2Array, depth: float, color: Color,
		side_color: Color = Color(0, 0, 0, 0)) -> void:
	var c := vary(color)
	var cs := c if side_color.a == 0.0 else vary(side_color)
	var hz := depth * 0.5
	var nb := t.basis.inverse().transposed()
	var front := (nb * Vector3.BACK).normalized()
	var idx := Geometry2D.triangulate_polygon(outline)
	for k in range(0, idx.size(), 3):
		var a := outline[idx[k]]
		var b := outline[idx[k + 1]]
		var d := outline[idx[k + 2]]
		tri_facing(t * Vector3(a.x, a.y, hz), t * Vector3(b.x, b.y, hz), t * Vector3(d.x, d.y, hz), c, front)
		tri_facing(t * Vector3(a.x, a.y, -hz), t * Vector3(b.x, b.y, -hz), t * Vector3(d.x, d.y, -hz), c.darkened(0.05), -front)
	var center := Vector2.ZERO
	for p in outline:
		center += p
	center /= float(outline.size())
	for k in outline.size():
		var p0 := outline[k]
		var p1 := outline[(k + 1) % outline.size()]
		var edge := p1 - p0
		var out := Vector2(edge.y, -edge.x).normalized()
		if out.dot((p0 + p1) * 0.5 - center) < 0.0:
			out = -out
		var facing := nb * Vector3(out.x, out.y, 0.0)
		quad_facing(t * Vector3(p0.x, p0.y, hz), t * Vector3(p1.x, p1.y, hz),
			t * Vector3(p1.x, p1.y, -hz), t * Vector3(p0.x, p0.y, -hz), cs, facing)


## Flat polygon in t's XZ plane (outline in local x, z), facing t's +Y.
func flat(t: Transform3D, outline: PackedVector2Array, color: Color) -> void:
	var c := vary(color)
	var up := (t.basis.inverse().transposed() * Vector3.UP).normalized()
	var idx := Geometry2D.triangulate_polygon(outline)
	for k in range(0, idx.size(), 3):
		var a := outline[idx[k]]
		var b := outline[idx[k + 1]]
		var d := outline[idx[k + 2]]
		tri_facing(t * Vector3(a.x, 0, a.y), t * Vector3(b.x, 0, b.y), t * Vector3(d.x, 0, d.y), c, up)


## Irregular round splotch outline (for flat stains, puddles, patches).
func splotch(radius: float, points: int = 9, jag: float = 0.35) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points:
		var a := TAU * i / points
		var r := radius * (1.0 + rng.randf_range(-jag, jag))
		out.append(Vector2(cos(a) * r, sin(a) * r))
	return out


## Tube along a path of points (ropes, cables, bent branches, antennas).
## `end_radius` >= 0 tapers it to that radius at the last point.
func tube(points: PackedVector3Array, radius: float, sides: int, color: Color, caps: bool = true,
		end_radius: float = -1.0) -> void:
	if points.size() < 2:
		return
	var c := vary(color)
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var ref := Vector3.UP
	for k in points.size():
		var tangent: Vector3
		if k == 0:
			tangent = points[1] - points[0]
		elif k == points.size() - 1:
			tangent = points[k] - points[k - 1]
		else:
			tangent = points[k + 1] - points[k - 1]
		tangent = tangent.normalized()
		if absf(tangent.dot(ref)) > 0.95:
			ref = Vector3.RIGHT if absf(tangent.dot(Vector3.RIGHT)) < 0.95 else Vector3.FORWARD
		var side := ref.cross(tangent).normalized()
		var other := tangent.cross(side).normalized()
		ref = other
		var ring := PackedVector3Array()
		var ns := PackedVector3Array()
		var r := radius
		if end_radius >= 0.0:
			r = lerpf(radius, end_radius, float(k) / float(points.size() - 1))
		for i in sides:
			var a := TAU * i / sides
			var dir := side * cos(a) + other * sin(a)
			ring.append(points[k] + dir * r)
			ns.append(dir)
		rings.append(ring)
		normals.append(ns)
	for k in points.size() - 1:
		for i in sides:
			var j := (i + 1) % sides
			tri_n(rings[k][i], rings[k][j], rings[k + 1][j], normals[k][i], normals[k][j], normals[k + 1][j], c, c, c)
			tri_n(rings[k][i], rings[k + 1][j], rings[k + 1][i], normals[k][i], normals[k + 1][j], normals[k + 1][i], c, c, c)
	if caps:
		var last := points.size() - 1
		var d0 := (points[0] - points[1]).normalized()
		var d1 := (points[last] - points[last - 1]).normalized()
		for i in sides:
			var j := (i + 1) % sides
			tri_facing(points[0], rings[0][i], rings[0][j], c, d0)
			tri_facing(points[last], rings[last][i], rings[last][j], c, d1)


## Flat open band (a strap, collar or hat band) around t's +Y axis.
func band(t: Transform3D, radius: float, width: float, sides: int, color: Color, arc: float = TAU) -> void:
	var c := vary(color)
	var nb := t.basis.inverse().transposed()
	var steps := maxi(2, int(ceil(sides * arc / TAU)))
	for i in steps:
		var a0 := arc * i / steps
		var a1 := arc * (i + 1) / steps
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var p00 := t * (d0 * radius + Vector3.UP * width * 0.5)
		var p01 := t * (d1 * radius + Vector3.UP * width * 0.5)
		var p10 := t * (d0 * radius - Vector3.UP * width * 0.5)
		var p11 := t * (d1 * radius - Vector3.UP * width * 0.5)
		var n0 := (nb * d0).normalized()
		var n1 := (nb * d1).normalized()
		tri_n(p00, p01, p11, n0, n1, n1, c, c, c)
		tri_n(p00, p11, p10, n0, n1, n0, c, c, c)


## Stenciled text in t's XY plane, facing t's +Z, centered on the origin.
## `px` is the size of one font pixel.
func text(t: Transform3D, s: String, px: float, color: Color) -> void:
	var up := s.to_upper()
	var width := (up.length() * 4 - 1) * px
	var x0 := -width * 0.5
	var y0 := 2.5 * px
	var facing := (t.basis.inverse().transposed() * Vector3.BACK).normalized()
	for k in up.length():
		var glyph: String = FONT.get(up[k], FONT[" "])
		for row in 5:
			for col in 3:
				if glyph[row * 3 + col] != "1":
					continue
				var x := x0 + (k * 4 + col) * px
				var y := y0 - (row + 1) * px
				quad_facing(t * Vector3(x, y, 0), t * Vector3(x + px, y, 0),
					t * Vector3(x + px, y + px, 0), t * Vector3(x, y + px, 0), color, facing)


# --- Icospheres --------------------------------------------------------------

## Unit icosphere: [vertices, triangle indices].
static func icosphere(subdivisions: int) -> Array:
	if _icospheres.has(subdivisions):
		return _icospheres[subdivisions]
	var g := (1.0 + sqrt(5.0)) / 2.0
	var verts := PackedVector3Array([
		Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0),
		Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g),
		Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1),
	])
	for i in verts.size():
		verts[i] = verts[i].normalized()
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
			var ab := _ico_mid(verts, mids, a, b)
			var bc := _ico_mid(verts, mids, b, c)
			var ca := _ico_mid(verts, mids, c, a)
			next.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
		faces = next
	_icospheres[subdivisions] = [verts, faces]
	return _icospheres[subdivisions]


static func _ico_mid(verts: PackedVector3Array, cache: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if cache.has(key):
		return cache[key]
	verts.append(((verts[a] + verts[b]) * 0.5).normalized())
	cache[key] = verts.size() - 1
	return verts.size() - 1
