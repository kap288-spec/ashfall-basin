extends SceneTree
## Generates the placeholder ground textures for Terrain3D: flat painted colors
## with a little variation, to match the stylized look in docs/design.md.
## Each surface gets two seamless 512 px files, as Terrain3D expects:
##   <name>_alb_ht.png   RGB albedo, A height (for height blending)
##   <name>_nrm_rgh.png  RGB OpenGL normal, A roughness
##
## Run from the repo root, then import:
##   godot --headless --path . -s scripts/tools/generate_terrain_textures.gd
##   godot --headless --path . --import
##
## The order of TEXTURES is the Terrain3D texture ID order and must match
## Surface.TERRAIN_TEXTURE_SURFACES in scripts/surface.gd.

const SIZE := 512
const OUT_DIR := "res://art/textures/terrain/"
const TEXTURES: Array[String] = ["grass", "dirt", "gravel", "rock", "ash", "snow", "creek_bed"]

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for i in TEXTURES.size():
		rng.seed = 1000 + i
		var name := TEXTURES[i]
		var maps: Array = call("_make_" + name)
		var albedo: Image = maps[0]
		var height: PackedFloat32Array = maps[1]
		var roughness: float = maps[2]
		_save_pair(name, albedo, height, roughness)
	quit()


# --- Seamless noise ----------------------------------------------------------

## Value noise that tiles every `period` cells across the whole texture.
func _value_noise(period: int, seed_offset: int) -> PackedFloat32Array:
	var lattice := PackedFloat32Array()
	lattice.resize(period * period)
	var r := RandomNumberGenerator.new()
	r.seed = rng.seed * 31 + seed_offset
	for i in lattice.size():
		lattice[i] = r.randf()
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	var cell := float(SIZE) / period
	for y in SIZE:
		var fy := y / cell
		var y0 := int(fy) % period
		var y1 := (y0 + 1) % period
		var ty := fy - floorf(fy)
		ty = ty * ty * (3.0 - 2.0 * ty)
		for x in SIZE:
			var fx := x / cell
			var x0 := int(fx) % period
			var x1 := (x0 + 1) % period
			var tx := fx - floorf(fx)
			tx = tx * tx * (3.0 - 2.0 * tx)
			var a := lerpf(lattice[y0 * period + x0], lattice[y0 * period + x1], tx)
			var b := lerpf(lattice[y1 * period + x0], lattice[y1 * period + x1], tx)
			out[y * SIZE + x] = lerpf(a, b, ty)
	return out


func _fbm(base_period: int, octaves: int, seed_offset: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	var amp := 0.5
	var total := 0.0
	var period := base_period
	for o in octaves:
		var layer := _value_noise(period, seed_offset + o * 17)
		for i in out.size():
			out[i] += layer[i] * amp
		total += amp
		amp *= 0.5
		period *= 2
	for i in out.size():
		out[i] /= total
	return out


# --- Painting helpers --------------------------------------------------------

func _blank(color: Color) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return img


func _tint(img: Image, field: PackedFloat32Array, low: Color, high: Color, contrast: float = 1.0) -> void:
	for y in SIZE:
		for x in SIZE:
			var t := clampf((field[y * SIZE + x] - 0.5) * contrast + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, low.lerp(high, t))


## Stamps round stones with wraparound so the texture stays seamless.
## Each stone gets a dome in the height map.
func _stones(img: Image, height: PackedFloat32Array, count: int, r_min: float, r_max: float,
		colors: Array[Color], squash: float = 1.0) -> void:
	for s in count:
		var cx := rng.randf() * SIZE
		var cy := rng.randf() * SIZE
		var r := rng.randf_range(r_min, r_max)
		var color: Color = colors[rng.randi() % colors.size()]
		color = color.lightened(rng.randf_range(-0.08, 0.08))
		var ir := int(ceil(r)) + 1
		for dy in range(-ir, ir + 1):
			for dx in range(-ir, ir + 1):
				var d := sqrt(float(dx * dx) + float(dy * dy) * squash) / r
				if d > 1.0:
					continue
				var px := posmod(int(cx) + dx, SIZE)
				var py := posmod(int(cy) + dy, SIZE)
				var dome := sqrt(1.0 - d * d)
				var idx := py * SIZE + px
				if dome * 0.6 + 0.4 > height[idx]:
					height[idx] = dome * 0.6 + 0.4
					# Light from the top-left: shade each stone a little.
					var shade := 1.0 + (-dx - dy) / (r * 6.0)
					img.set_pixel(px, py, color * Color(shade, shade, shade, 1.0))


func _speckle(img: Image, count: int, colors: Array[Color], r_max: int) -> void:
	for s in count:
		var cx := rng.randi_range(0, SIZE - 1)
		var cy := rng.randi_range(0, SIZE - 1)
		var r := rng.randi_range(0, r_max)
		var color: Color = colors[rng.randi() % colors.size()]
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if dx * dx + dy * dy <= r * r:
					img.set_pixel(posmod(cx + dx, SIZE), posmod(cy + dy, SIZE), color)


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, weight_b: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(a.size())
	for i in a.size():
		out[i] = lerpf(a[i], b[i], weight_b)
	return out


# --- Surfaces -----------------------------------------------------------------

func _make_grass() -> Array:
	var patches := _fbm(4, 3, 1)
	var blades := _fbm(64, 2, 2)
	var field := _mix(patches, blades, 0.35)
	var img := _blank(Color.BLACK)
	_tint(img, field, Color("4a6a2c"), Color("7d9442"), 2.2)
	_speckle(img, 320, [Color("e3c84a"), Color("8a6bb5"), Color("e8e4d8"), Color("d9774a")], 1)
	return [img, blades, 0.85]


func _make_dirt() -> Array:
	var field := _mix(_fbm(4, 4, 1), _fbm(48, 2, 2), 0.4)
	var img := _blank(Color.BLACK)
	_tint(img, field, Color("5e4630"), Color("8a6a4b"), 1.8)
	var height := field.duplicate()
	_stones(img, height, 260, 1.0, 3.0, [Color("4d3a28"), Color("7a6a58"), Color("5a4a3a")])
	return [img, height, 0.9]


func _make_gravel() -> Array:
	var img := _blank(Color("4f4b44"))
	var height := PackedFloat32Array()
	height.resize(SIZE * SIZE)
	height.fill(0.2)
	var greys: Array[Color] = [Color("6a665e"), Color("8b867b"), Color("a39d90"), Color("7d7060"), Color("5f5a52")]
	_stones(img, height, 2600, 2.0, 6.0, greys, 1.3)
	return [img, height, 0.8]


func _make_rock() -> Array:
	var base := _fbm(4, 5, 1)
	var ridges := _fbm(16, 3, 2)
	var height := PackedFloat32Array()
	height.resize(SIZE * SIZE)
	var img := _blank(Color.BLACK)
	for i in height.size():
		var crack := 1.0 - absf(ridges[i] * 2.0 - 1.0)
		crack = pow(crack, 8.0)
		height[i] = clampf(base[i] - crack * 0.5, 0.0, 1.0)
	_tint(img, height, Color("5d5b58"), Color("918d87"), 1.6)
	_speckle(img, 90, [Color("9a9a5a"), Color("b0a868")], 2)
	return [img, height, 0.75]


func _make_ash() -> Array:
	var field := _mix(_fbm(4, 4, 1), _fbm(64, 2, 2), 0.3)
	var img := _blank(Color.BLACK)
	_tint(img, field, Color("2f2c29"), Color("4b4741"), 1.8)
	_speckle(img, 900, [Color("8a8783"), Color("a5a29c")], 1)
	var height := field.duplicate()
	_stones(img, height, 160, 1.5, 4.0, [Color("1b1917"), Color("24211e")])
	return [img, height, 0.95]


func _make_snow() -> Array:
	var field := _fbm(4, 4, 1)
	var img := _blank(Color.BLACK)
	_tint(img, field, Color("cdd8e6"), Color("f5f8fc"), 1.4)
	return [img, field, 0.55]


func _make_creek_bed() -> Array:
	var img := _blank(Color("34352a"))
	var height := PackedFloat32Array()
	height.resize(SIZE * SIZE)
	height.fill(0.15)
	var olive: Array[Color] = [Color("5d5a45"), Color("6e6852"), Color("4b4a3a"), Color("7b6f57"), Color("55584a")]
	_stones(img, height, 1100, 4.0, 10.0, olive, 1.6)
	return [img, height, 0.3]


# --- Output -----------------------------------------------------------------------

func _save_pair(name: String, albedo: Image, height: PackedFloat32Array, roughness: float) -> void:
	var alb := albedo.duplicate() as Image
	var nrm := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var strength := 3.0
	for y in SIZE:
		for x in SIZE:
			var idx := y * SIZE + x
			var c := alb.get_pixel(x, y)
			c.a = height[idx]
			alb.set_pixel(x, y, c)
			var dx := height[y * SIZE + posmod(x + 1, SIZE)] - height[y * SIZE + posmod(x - 1, SIZE)]
			var dy := height[posmod(y + 1, SIZE) * SIZE + x] - height[posmod(y - 1, SIZE) * SIZE + x]
			var n := Vector3(-dx * strength, dy * strength, 1.0).normalized()
			nrm.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, roughness))
	for pair in [[alb, "_alb_ht"], [nrm, "_nrm_rgh"]]:
		var path: String = OUT_DIR + name + pair[1] + ".png"
		(pair[0] as Image).save_png(path)
		_write_import(path)
		print("wrote ", path)


## Terrain3D needs VRAM-compressed textures with mipmaps and no normal-map
## conversion, so set those import options before Godot first imports the file.
func _write_import(png_path: String) -> void:
	var import_path := ProjectSettings.globalize_path(png_path + ".import")
	if FileAccess.file_exists(import_path):
		return
	var f := FileAccess.open(import_path, FileAccess.WRITE)
	f.store_string("""[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map=2
mipmaps/generate=true
detect_3d/compress_to=0
""")
