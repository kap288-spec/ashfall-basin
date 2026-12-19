// Painted creek water: flat deep and shallow colors, light streaks drifting
// downstream, and wobbling foam lines along the banks. UV.x runs across the
// creek, UV.y along it (about one unit per creek width).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;
#include "res://art/shaders/painterly/painterly_light.gdshaderinc"

uniform vec3 deep_color : source_color = vec3(0.12, 0.3, 0.33);
uniform vec3 shallow_color : source_color = vec3(0.3, 0.5, 0.47);
uniform vec3 streak_color : source_color = vec3(0.55, 0.72, 0.68);
uniform vec3 foam_color : source_color = vec3(0.86, 0.92, 0.88);
uniform sampler2D flow_noise : filter_linear_mipmap, repeat_enable;
uniform float flow_speed = 0.35;

void fragment() {
	float edge = abs(UV.x - 0.5) * 2.0;
	vec3 col = mix(deep_color, shallow_color, smoothstep(0.35, 0.95, edge));
	float flow = TIME * flow_speed;
	float n1 = texture(flow_noise, vec2(UV.x * 0.6, UV.y * 0.12 - flow * 0.15)).r;
	float n2 = texture(flow_noise, vec2(UV.x * 1.3 + 0.37, UV.y * 0.25 - flow * 0.27)).r;
	float streak = smoothstep(0.6, 0.63, n1 * 0.6 + n2 * 0.4);
	col = mix(col, streak_color, streak * 0.7);
	float foam_edge = 0.84 + (n2 - 0.5) * 0.14;
	float foam = smoothstep(foam_edge, foam_edge + 0.03, edge);
	col = mix(col, foam_color, foam);
	ALBEDO = col;
	ALPHA = mix(0.88, 1.0, max(foam, streak * 0.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
