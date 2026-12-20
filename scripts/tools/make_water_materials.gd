extends SceneTree
## Writes the river and lake water materials for both art styles and sets
## them as each style's water material. Run from the repo root:
##   godot --headless --path . -s scripts/tools/make_water_materials.gd

const OUT := {
	"realistic": "res://art/models/materials/river_water.tres",
	"painterly": "res://art/models/materials/painterly_river_water.tres",
}
const SHADERS := {
	"realistic": "res://art/shaders/water/river_water.gdshader",
	"painterly": "res://art/shaders/painterly/painterly_river.gdshader",
}
const PRESETS := {
	"realistic": "res://art/styles/realistic.tres",
	"painterly": "res://art/styles/painterly.tres",
}
## Per style: colours and look. The realistic water is clearer and glossier;
## the painted water is greener, with more froth.
const LOOK := {
	"realistic": {
		"deep_color": Color(0.018, 0.05, 0.05),
		"bed_tint": Color(0.7, 0.8, 0.74),
		"foam_color": Color(0.78, 0.82, 0.79),
		"clarity": 0.6,
		"absorb": 2.2,
		"body_tint": Color(0.08, 0.17, 0.17),
		"tint_amount": 0.3,
		"streak_amount": 0.35,
		"water_roughness": 0.03,
		"sky_reflect": 0.7,
		"wave_height": 0.2,
		"wave_length": 2.2,
		"whitecaps": 0.75,
	},
	"painterly": {
		"deep_color": Color(0.05, 0.12, 0.11),
		"bed_tint": Color(0.62, 0.78, 0.7),
		"foam_color": Color(0.84, 0.88, 0.82),
		"clarity": 0.5,
		"absorb": 2.6,
		"body_tint": Color(0.1, 0.24, 0.22),
		"tint_amount": 0.4,
		"streak_amount": 0.5,
		"water_roughness": 0.08,
		"sky_reflect": 0.6,
		"wave_height": 0.22,
		"wave_length": 2.2,
		"whitecaps": 0.85,
	},
}


func _initialize() -> void:
	for style: String in OUT:
		var mat := ShaderMaterial.new()
		mat.shader = load(SHADERS[style])
		mat.set_shader_parameter(&"ripple_normal", _normal_noise(0.012, 5.0, 11))
		mat.set_shader_parameter(&"detail_normal", _normal_noise(0.03, 2.5, 23))
		mat.set_shader_parameter(&"foam_noise", _noise(0.02, 37))
		var look: Dictionary = LOOK[style]
		for key: String in look:
			mat.set_shader_parameter(StringName(key), look[key])
		var err := ResourceSaver.save(mat, OUT[style])
		if err != OK:
			push_error("Could not save %s: %s" % [OUT[style], error_string(err)])
			continue
		var preset: Resource = load(PRESETS[style])
		preset.set(&"water_material", load(OUT[style]))
		err = ResourceSaver.save(preset, PRESETS[style])
		if err != OK:
			push_error("Could not save %s: %s" % [PRESETS[style], error_string(err)])
		print("%s water: %s" % [style, OUT[style]])
	quit()


func _normal_noise(frequency: float, bump: float, seed_value: int) -> NoiseTexture2D:
	var tex := _noise(frequency, seed_value)
	tex.as_normal_map = true
	tex.bump_strength = bump
	return tex


func _noise(frequency: float, seed_value: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = noise
	return tex
