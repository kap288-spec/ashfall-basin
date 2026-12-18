shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Stylized creek water: darker in the middle, lighter at the banks, with
// two scrolling ripple layers. UV.x runs across the creek, UV.y along it.

uniform vec4 deep_color : source_color = vec4(0.07, 0.15, 0.16, 0.88);
uniform vec4 shallow_color : source_color = vec4(0.32, 0.42, 0.36, 0.5);
uniform sampler2D normal_noise : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float flow_speed = 0.5;
uniform float ripple_strength = 0.45;

void fragment() {
	float flow = TIME * flow_speed;
	vec3 n1 = texture(normal_noise, UV * vec2(0.5, 0.35) - vec2(0.0, flow * 0.35)).rgb;
	vec3 n2 = texture(normal_noise, UV * vec2(1.1, 0.8) - vec2(0.13, flow * 0.6)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = ripple_strength;
	float edge = abs(UV.x - 0.5) * 2.0;
	vec4 water = mix(deep_color, shallow_color, smoothstep(0.25, 1.0, edge));
	ALBEDO = water.rgb;
	ALPHA = water.a;
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
}
