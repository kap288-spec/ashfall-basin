extends SceneTree
## Channel-packs photo-scanned ambientCG materials (CC0) into two files, the
## layout a Terrain3D texture set needs (also used for tree bark):
##   <id>_alb_ht.png   RGB albedo, A height
##   <id>_nrm_rgh.png  RGB OpenGL normal, A roughness
## and writes import settings for them (VRAM compressed, mipmaps, no normal-map
## conversion, as Terrain3D's texture_prep doc asks).
##
## Download each material's 1K-PNG zip from ambientcg.com, unzip each into its
## own folder named after the asset ID (Grass003/, Rock030/, ...), then run:
##   godot --headless --path . -s scripts/tools/pack_terrain_textures.gd -- --source=/path/to/folders
##
## Output: res://art/textures/terrain/ambientcg/ and res://art/textures/trees/

const SIZE := 1024

## ambientCG asset ID -> output folder. Sources are listed in art/CREDITS.md.
const ASSETS: Dictionary[String, String] = {
	"Grass003": "res://art/textures/terrain/ambientcg/",
	"Ground071": "res://art/textures/terrain/ambientcg/",
	"Gravel022": "res://art/textures/terrain/ambientcg/",
	"Rock030": "res://art/textures/terrain/ambientcg/",
	"Ground038": "res://art/textures/terrain/ambientcg/",
	"Snow010A": "res://art/textures/terrain/ambientcg/",
	"Gravel020": "res://art/textures/terrain/ambientcg/",
	"Ground082S": "res://art/textures/terrain/ambientcg/",
	"Bark014": "res://art/textures/trees/",
	"Bark001": "res://art/textures/trees/",
}


func _initialize() -> void:
	var source := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source="):
			source = arg.trim_prefix("--source=")
	if source.is_empty():
		push_error("Pass --source=<folder holding one unzipped folder per asset>")
		quit(1)
		return
	var failed := false
	for id in ASSETS:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ASSETS[id]))
		if not _pack(source.path_join(id), id, ASSETS[id]):
			failed = true
	quit(1 if failed else 0)


func _pack(folder: String, id: String, out_dir: String) -> bool:
	var prefix := folder.path_join("%s_1K-PNG_" % id)
	var color := _load(prefix + "Color.png")
	var height := _load(prefix + "Displacement.png")
	var normal := _load(prefix + "NormalGL.png")
	var rough := _load(prefix + "Roughness.png")
	if color == null or height == null or normal == null or rough == null:
		push_error("%s: missing maps in %s" % [id, folder])
		return false
	var lo := 1.0
	var hi := 0.0
	for y in SIZE:
		for x in SIZE:
			var v := height.get_pixel(x, y).r
			lo = minf(lo, v)
			hi = maxf(hi, v)
	var span := maxf(hi - lo, 0.001)
	var alb := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var nrm := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var c := color.get_pixel(x, y)
			# Stretch height to use the full range, as Terrain3D's height blending expects.
			c.a = lerpf(0.02, 0.98, (height.get_pixel(x, y).r - lo) / span)
			alb.set_pixel(x, y, c)
			var n := normal.get_pixel(x, y)
			n.a = rough.get_pixel(x, y).r
			nrm.set_pixel(x, y, n)
	var ok := true
	for pair in [[alb, "alb_ht"], [nrm, "nrm_rgh"]]:
		var path := out_dir + "%s_%s.png" % [id, pair[1]]
		ok = ok and (pair[0] as Image).save_png(ProjectSettings.globalize_path(path)) == OK
		_write_import(path)
	print("%s: height range %.2f-%.2f, saved %s" % [id, lo, hi, "OK" if ok else "FAILED"])
	return ok


func _load(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null:
		return null
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != SIZE or img.get_height() != SIZE:
		img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return img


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
compress/high_quality=true
compress/normal_map=2
mipmaps/generate=true
detect_3d/compress_to=0
""")
