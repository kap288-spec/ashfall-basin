class_name WetFace
extends CanvasLayer
## Water on Cal's face, seen as water on the view: splash() throws a wet
## sheet over the screen that blurs it for a moment, then drops of every
## size cling, bend the view behind them and run down, leaving faint trails,
## and fade within about three seconds. Runs on the game clock, so it holds
## still while the game is paused.

## Seconds from the splash until the drops are gone.
const LASTS := 3.0

var _rect: ColorRect
var _material: ShaderMaterial
var _age: float = LASTS


func _ready() -> void:
	layer = 2
	_material = ShaderMaterial.new()
	_material.shader = _shader()
	_rect = ColorRect.new()
	_rect.name = "Drops"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _material
	_rect.visible = false
	add_child(_rect)


## Water hits the face now.
func splash() -> void:
	_age = 0.0
	_material.set_shader_parameter(&"seed", randf() * 100.0)
	_material.set_shader_parameter(&"age", 0.0)
	_rect.visible = true


## True while drops are still on the view.
func is_wet() -> bool:
	return _rect.visible


func _process(delta: float) -> void:
	if not _rect.visible:
		return
	_age += delta
	_material.set_shader_parameter(&"age", _age)
	if _age >= LASTS:
		_rect.visible = false


func _shader() -> Shader:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float age = 10.0;
uniform float seed = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = vec2(SCREEN_UV.x * aspect, SCREEN_UV.y);
	float fade = 1.0 - smoothstep(1.6, 3.0, age);
	// The sheet of water right at the splash.
	float sheet = 1.0 - smoothstep(0.0, 0.45, age);
	vec2 offset = vec2(sin(p.y * 37.0 + age * 18.0), cos(p.x * 31.0 - age * 15.0)) * 0.007 * sheet;
	float wet = sheet * 0.9;
	float shine = 0.0;
	float rim = 0.0;
	float width = 1.0 / 9.0;
	float column = floor(p.x / width);
	for (int dc = -1; dc <= 1; dc++) {
		float c = column + float(dc);
		for (int k = 0; k < 3; k++) {
			float id = c * 7.31 + float(k) * 19.17;
			float h1 = hash(id);
			float h2 = hash(id + 1.7);
			float h3 = hash(id + 3.1);
			float h4 = hash(id + 5.3);
			float r = width * (0.07 + 0.2 * h3 * h3);
			float delay = 0.15 + h2 * 0.6;
			float slide = pow(max(age - delay, 0.0), 1.6) * (0.04 + 0.5 * h4) * (r / width) * 2.2;
			float y0 = h1 * 1.1 - 0.1;
			vec2 center = vec2((c + 0.2 + 0.6 * h2) * width, y0 + slide);
			center.x += sin(center.y * 23.0 + h1 * 6.0) * width * 0.06;
			vec2 d = p - center;
			// Sliding drops stretch, rounder at the bottom.
			vec2 q = d / r;
			q.y *= d.y < 0.0 ? 0.75 : 1.05;
			float dist = length(q);
			if (dist < 1.0) {
				float bulge = sqrt(1.0 - dist * dist);
				offset -= q * bulge * r * 0.9;
				wet = max(wet, smoothstep(1.0, 0.8, dist));
				rim = max(rim, smoothstep(0.7, 0.95, dist) * smoothstep(1.0, 0.95, dist));
				shine = max(shine, smoothstep(0.32, 0.0, length(q - vec2(-0.35, -0.42))));
			}
			// The wet trail it leaves above it, beaded.
			float above = center.y - p.y;
			if (above > 0.0 && above < slide) {
				float tw = r * 0.3 * (1.0 - above / max(slide, 0.001) * 0.5);
				float beads = smoothstep(0.55, 0.9, sin(above * 140.0 + h3 * 9.0));
				float trail = smoothstep(tw, tw * 0.4, abs(d.x)) * (0.35 + 0.5 * beads);
				offset -= vec2(d.x, 0.0) * trail * 0.5;
				wet = max(wet, trail * 0.6);
			}
		}
	}
	vec2 uv = SCREEN_UV + vec2(offset.x / aspect, offset.y);
	vec3 col = textureLod(screen_tex, uv, sheet * 2.5).rgb;
	col = mix(col, col * 1.08 + vec3(0.015, 0.02, 0.025), wet);
	col *= 1.0 - rim * 0.2;
	col += vec3(shine * 0.45);
	COLOR = vec4(col, clamp(wet * fade, 0.0, 1.0));
}
"""
	return shader
