// Bats of a BatSwarm: one MultiMesh, wings flapping in the vertex shader.
// INSTANCE_CUSTOM.x is each bat's flap phase, .y its flap rate in Hz.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://art/shaders/painterly/painterly_light.gdshaderinc"

uniform vec4 base_color : source_color = vec4(1.0);

void vertex() {
	// Each wing swings about the body's long axis, keeping its length.
	float span = abs(VERTEX.x);
	float beat = sin(TIME * INSTANCE_CUSTOM.y * 6.2832 + INSTANCE_CUSTOM.x * 6.2832);
	float angle = beat * 0.85 + 0.1;
	float inner = min(span, 0.02);
	float outer = span - inner;
	VERTEX.x = sign(VERTEX.x) * (inner + outer * cos(angle));
	VERTEX.y += outer * sin(angle);
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	ALBEDO = srgb_to_linear(COLOR.rgb) * base_color.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
