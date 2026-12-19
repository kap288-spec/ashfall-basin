// Needle-branch cards for the generated conifers.
// Vertex colors carry baked shading (darker inside and low in the crown) and
// species tint; Terrain3D's per-instance color multiplies on top.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D branch_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cutoff : hint_range(0.0, 1.0) = 0.45;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;
// Sunlight glowing through the needles when the sun is behind the tree.
uniform vec3 backlight_color : source_color = vec3(0.16, 0.2, 0.07);
// Sway, in meters at the top of a 20 m tree.
uniform float wind_sway = 0.18;
uniform float wind_speed = 0.7;
// Branch-tip flutter, in meters.
uniform float flutter = 0.025;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.031 + origin.z * 0.047;
	float t = TIME * wind_speed + phase;
	float bend = max(VERTEX.y, 0.0) / 20.0;
	bend *= bend;
	vec2 gust = vec2(sin(t) + 0.4 * sin(t * 2.7 + 1.3), 0.5 * cos(t * 0.8 + 0.6)) * wind_sway * bend;
	VERTEX.xz += gust;
	// UV.x runs from the trunk (0) to the branch tip (1).
	VERTEX.y += sin(TIME * 2.9 + phase * 9.0 + VERTEX.x * 1.7 + VERTEX.z * 1.3) * flutter * UV.x;
}

void fragment() {
	vec4 tex = texture(branch_texture, UV);
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
	// Keep the baked, rounded crown normals on both sides of each card.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = roughness_value;
	SPECULAR = 0.25;
	BACKLIGHT = backlight_color * COLOR.rgb;
}
