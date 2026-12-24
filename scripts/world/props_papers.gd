class_name PropsPapers
extends RefCounted
## Papers and screens the story points at: Ridgeline's survey map pinned in
## the drill camp's office trailer (survey_map), and the laptop with the
## trail cameras' memory cards on the cabin desk (card_reader).

## The survey map's sheet, and the stretch of the basin it shows (world x
## and z, north up): the drill camp in the west to Elk Wallow in the east.
const SURVEY_SIZE := Vector2(1.3, 0.78)
const SURVEY_WEST := -760.0
const SURVEY_EAST := 320.0
const SURVEY_NORTH := -790.0
const SURVEY_SOUTH := -140.0
## Ridgeline's lease boundary (world x, z), round the drill camp and right
## across the north rim of Elk Wallow, over AF-2's den.
const LEASE := [Vector2(-720, -740), Vector2(-430, -745), Vector2(-150, -650), Vector2(240, -600),
	Vector2(275, -430), Vector2(150, -360), Vector2(-120, -420), Vector2(-430, -470), Vector2(-720, -500)]
## Drill holes, done and planned (world x, z).
const HOLES := [Vector2(-575, -650), Vector2(-548, -628), Vector2(-530, -660), Vector2(-450, -600), Vector2(-300, -560)]
const LEASE_RED := Color("c22a22")

static var _survey_texture: Texture2D


## Ridgeline's survey map pinned to a wall, facing -Z, its origin at the
## sheet's middle: the basin's field map with the lease boundary in red,
## the drill holes, a title strip and a legend.
static func survey_map() -> Node3D:
	var root := PropKit.root("survey_map")
	PropKit.add_mesh(root, PropKit.mesh("survey_map", _survey_mesh))
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	var quad := QuadMesh.new()
	quad.size = SURVEY_SIZE
	sheet.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = survey_texture()
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sheet.material_override = mat
	# A QuadMesh faces +Z: turned to face -Z, just in front of the backing.
	sheet.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -0.004))
	root.add_child(sheet)
	return root


## The pins, the backing sheet's edge and the title and legend around the map.
static func _survey_mesh() -> ArrayMesh:
	var k := MeshKit.new(91)
	var w := SURVEY_SIZE.x
	var h := SURVEY_SIZE.y
	k.box(MeshKit.xf(Vector3(0, 0.03, 0.0)), Vector3(w + 0.06, h + 0.16, 0.004), Color("ece6d2"))
	var face := MeshKit.xf(Vector3(0, 0, -0.006), Vector3(0, 180, 0))
	var top := h * 0.5 + 0.07
	var foot := -h * 0.5 - 0.03
	k.box(MeshKit.xf(Vector3(0, top, -0.003)), Vector3(w + 0.06, 0.1, 0.002), Color("2e5a8a"))
	k.text(face * MeshKit.xf(Vector3(0.06, top, 0)), "RIDGELINE MINERALS - PROPOSED LEASE AR-114", 0.0062, Color("ece6d2"))
	BuildingsCamps.ridgeline_logo(k, MeshKit.xf(_front(-w * 0.5 + 0.05, top - 0.005, -0.005)), 0.08, Color("ece6d2"))
	# The legend along the foot, read left to right.
	k.box(MeshKit.xf(_front(-w * 0.5 + 0.05, foot, -0.004)), Vector3(0.06, 0.012, 0.002), LEASE_RED)
	k.text(face * MeshKit.xf(Vector3(-w * 0.5 + 0.2, foot, 0)), "LEASE BOUNDARY", 0.005, Color("2a2a2a"))
	k.cyl_between(_front(-w * 0.5 + 0.42, foot, -0.004), _front(-w * 0.5 + 0.42, foot, -0.006), 0.008, 0.008, 6, Color("1a1a1a"))
	k.text(face * MeshKit.xf(Vector3(-w * 0.5 + 0.52, foot, 0)), "DRILL HOLE", 0.005, Color("2a2a2a"))
	k.text(face * MeshKit.xf(Vector3(w * 0.5 - 0.14, foot, 0)), "SHEET 1 OF 3", 0.005, Color("2a2a2a"))
	# Labels over the map: Elk Wallow and the drill camp.
	k.text(face * MeshKit.xf(_survey_point(Vector2(0, -300)) + Vector3(0, -0.03, 0.002)), "ELK WALLOW", 0.007, Color("1e2a3a"))
	k.text(face * MeshKit.xf(_survey_point(Vector2(-560, -640)) + Vector3(0, 0.04, 0.002)), "CAMP", 0.006, Color("1e2a3a"))
	# Push pins in the corners, one red one on the north rim.
	for c: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var at := Vector3(c.x * (w * 0.5 - 0.02), c.y * (h * 0.5 - 0.02), -0.006)
		k.cyl_between(at, at + Vector3(0, 0, -0.012), 0.009, 0.009, 8, Color("e8c23a"))
	var rim := _survey_point(Vector2(185, -470)) + Vector3(0, 0, 0.002)
	k.cyl_between(Vector3(-rim.x, rim.y, -0.006), Vector3(-rim.x, rim.y, -0.02), 0.011, 0.011, 8, LEASE_RED)
	return k.commit()


## A point on the sheet's face given as the viewer sees it (x to their
## right, y up), `z` toward them (negative).
static func _front(x: float, y: float, z: float) -> Vector3:
	return Vector3(-x, y, z)


## Where a world point (x, z) is on the sheet, in the sheet's own space seen
## from the front (x to the viewer's right, y up).
static func _survey_point(world: Vector2) -> Vector3:
	var u := inverse_lerp(SURVEY_WEST, SURVEY_EAST, world.x)
	var v := inverse_lerp(SURVEY_NORTH, SURVEY_SOUTH, world.y)
	return Vector3((u - 0.5) * SURVEY_SIZE.x, (0.5 - v) * SURVEY_SIZE.y, 0.0)


## The map's picture: the field map's piece of the basin, washed toward
## survey paper, the lease boundary hatched and outlined in red and the drill
## holes dotted. Made once; plain paper if the field map isn't there.
static func survey_texture() -> Texture2D:
	if _survey_texture != null:
		return _survey_texture
	var px := Vector2i(832, 500)
	var image := Image.create(px.x, px.y, false, Image.FORMAT_RGB8)
	image.fill(Color("ece6d2"))
	var field: Texture2D = load("res://scenes/ui/map/field_map.gd").call(&"load_texture")
	var source := field.get_image() if field != null else null
	if source != null and not source.is_empty():
		source = source.duplicate()
		if source.is_compressed():
			source.decompress()
		source.convert(Image.FORMAT_RGB8)
		var half := 1024.0
		var a := Vector2((SURVEY_WEST + half) / (half * 2.0), (SURVEY_NORTH + half) / (half * 2.0)) * Vector2(source.get_size())
		var b := Vector2((SURVEY_EAST + half) / (half * 2.0), (SURVEY_SOUTH + half) / (half * 2.0)) * Vector2(source.get_size())
		var piece := source.get_region(Rect2i(Vector2i(a), Vector2i(b - a)))
		piece.resize(px.x, px.y, Image.INTERPOLATE_BILINEAR)
		piece.convert(Image.FORMAT_RGBA8)
		var wash := Image.create(px.x, px.y, false, Image.FORMAT_RGBA8)
		wash.fill(Color("ece6d2", 0.35))
		piece.blend_rect(wash, Rect2i(Vector2i.ZERO, px), Vector2i.ZERO)
		piece.convert(Image.FORMAT_RGB8)
		image = piece
	var to_px := func(world: Vector2) -> Vector2:
		return Vector2(inverse_lerp(SURVEY_WEST, SURVEY_EAST, world.x) * px.x, inverse_lerp(SURVEY_NORTH, SURVEY_SOUTH, world.y) * px.y)
	var poly := PackedVector2Array()
	for p: Vector2 in LEASE:
		poly.append(to_px.call(p))
	# Hatching inside the boundary, then the boundary itself.
	for y in px.y:
		for x in px.x:
			if (x + y) % 14 < 2 and Geometry2D.is_point_in_polygon(Vector2(x, y), poly):
				image.set_pixel(x, y, image.get_pixel(x, y).lerp(LEASE_RED, 0.55))
	for i in poly.size():
		_line(image, poly[i], poly[(i + 1) % poly.size()], 3.0, LEASE_RED)
	for hole: Vector2 in HOLES:
		_dot(image, to_px.call(hole), 5.0, Color("1a1a1a"))
	image.generate_mipmaps()
	_survey_texture = ImageTexture.create_from_image(image)
	return _survey_texture


static func _line(image: Image, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var steps := int(a.distance_to(b))
	for s in steps + 1:
		_dot(image, a.lerp(b, float(s) / maxf(steps, 1)), width * 0.5, color)


static func _dot(image: Image, at: Vector2, radius: float, color: Color) -> void:
	var size := image.get_size()
	for y in range(int(at.y - radius), int(at.y + radius) + 1):
		for x in range(int(at.x - radius), int(at.x + radius) + 1):
			if x >= 0 and y >= 0 and x < size.x and y < size.y and Vector2(x, y).distance_to(at) <= radius:
				image.set_pixel(x, y, color)


# --- card reader ------------------------------------------------------------------

## The field laptop on the cabin desk with a card reader plugged in and the
## three trail-camera memory cards beside it, each in a little labelled
## sleeve. Its origin is on the desk under the laptop; the keyboard side
## (where Cal sits) faces -Z, the screen looks that way too.
static func card_reader() -> Node3D:
	var root := PropKit.root("card_reader")
	PropKit.add_mesh(root, PropKit.mesh("card_reader", _card_reader_mesh))
	return root


static func _card_reader_mesh() -> ArrayMesh:
	var k := MeshKit.new(93)
	var shell := Color("2e3236")
	k.box(MeshKit.xf(Vector3(0, 0.011, 0)), Vector3(0.33, 0.022, 0.23), shell)
	k.box(MeshKit.xf(Vector3(0, 0.0225, -0.02)), Vector3(0.29, 0.002, 0.11), Color("1a1c1e"))
	k.box(MeshKit.xf(Vector3(0, 0.0225, -0.09)), Vector3(0.09, 0.002, 0.045), Color("3a3e42"))
	# The lid, hinged at the back (+Z), leaning back with the screen lit.
	var lid := MeshKit.xf(Vector3(0, 0.022, 0.112), Vector3(-105, 0, 0))
	k.box(lid * MeshKit.xf(Vector3(0, 0.0, 0.112)), Vector3(0.33, 0.012, 0.225), shell)
	k.use(MeshKit.GLOW).box(lid * MeshKit.xf(Vector3(0, -0.0065, 0.112)), Vector3(0.29, 0.002, 0.185), Color("6e8aa0"))
	k.use(MeshKit.SOLID)
	# A rubber bumper on each corner: a field laptop.
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		k.box(MeshKit.xf(Vector3(c.x * 0.16, 0.012, c.y * 0.11)), Vector3(0.025, 0.026, 0.025), Color("c8642a"))
	# A card reader in the side port, and the three cards in their sleeves
	# beside it (on Cal's left, the desk's open west end, once the laptop is
	# turned to face them).
	k.box(MeshKit.xf(Vector3(0.176, 0.011, 0.02)), Vector3(0.022, 0.012, 0.03), Color("3a3a3e"))
	var colors := [Color("2a5a9a"), Color("2a2a2e"), Color("9a2a2a")]
	for i in 3:
		var at := MeshKit.xf(Vector3(0.226 + i * 0.004, 0.003 + i * 0.0035, -0.06 + i * 0.045), Vector3(0, 6.0 - i * 9.0, 0))
		k.box(at, Vector3(0.04, 0.003, 0.05), Color("e8e4da"))
		k.box(at * MeshKit.xf(Vector3(0, 0.0025, 0.004)), Vector3(0.032, 0.002, 0.024), colors[i])
		k.box(at * MeshKit.xf(Vector3(0, 0.0025, -0.017)), Vector3(0.03, 0.002, 0.008), Color("d8c87a"))
	return k.commit()
