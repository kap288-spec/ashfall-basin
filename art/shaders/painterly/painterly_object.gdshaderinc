// Body of the painterly object shaders (see painterly_object.gdshader and
// painterly_object_two_sided.gdshader): flat color from the mesh's vertex
// colors times base_color, optional wind sway that grows with height, and
// the painterly light bands.

#include "res://art/shaders/painterly/painterly_light.gdshaderinc"

uniform vec4 base_color : source_color = vec4(1.0);
// Sideways sway at the top of a tree of sway_height meters, in meters.
uniform float wind_sway = 0.0;
uniform float wind_speed = 0.6;
uniform float sway_height = 18.0;
// Thin open shapes (leaves, blades) light the back face like the front by
// default. Grass and ferns turn this off: their normals point up, like the
// ground under them, so they shade as one with it.
uniform bool flip_back_normals = true;
// Moss on upward faces, scaled by the vertex/instance color alpha (rocks
// placed in the forest get a high alpha, rocks on bare talus zero).
uniform vec4 moss_color : source_color = vec4(0.37, 0.5, 0.23, 1.0);
uniform float moss_strength = 0.0;
// Back faces of open shapes (the undersides of branches and leaves) are this
// much darker, so a single sheet reads as lit on top and shaded below.
uniform float back_shade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	if (wind_sway > 0.0) {
		vec3 origin = MODEL_MATRIX[3].xyz;
		float phase = origin.x * 0.13 + origin.z * 0.11;
		float h = max(VERTEX.y, 0.0) / sway_height;
		float bend = h * h * wind_sway;
		VERTEX.x += bend * sin(TIME * wind_speed + phase);
		VERTEX.z += bend * 0.6 * sin(TIME * wind_speed * 0.77 + phase * 1.7);
	}
}

// Vertex colors are authored as sRGB; lighting needs linear values.
vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	ALBEDO = srgb_to_linear(COLOR.rgb) * base_color.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING) {
		ALBEDO *= back_shade;
		if (flip_back_normals) {
			NORMAL = -NORMAL;
		}
	}
	if (moss_strength > 0.0) {
		vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		float moss = smoothstep(0.4, 0.7, world_normal.y) * COLOR.a * moss_strength;
		ALBEDO = mix(ALBEDO, moss_color.rgb, moss);
	}
}
