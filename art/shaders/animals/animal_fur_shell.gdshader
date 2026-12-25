// One layer of fur over a baked animal's coat, realistic style only (BakedAnimalBody draws the
// layers on a second, shadowless copy of the skinned mesh, near the camera). Each layer is the
// skin pushed out along its normal to a height in the hair (shell_h 0 at the coat's surface .. 1
// at the hair tips) and keeps only the tufts that reach that height, so the coat's outline breaks
// into tufts and grazing views show depth. Tufts are hashed from the rest pose, so they stay on
// the skin; their size follows the hair length. Layers fade out with distance.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/animals/animal_coat_detail.gdshaderinc"

uniform float shell_h = 0.5;
uniform vec3 mark_color = vec3(0.016, 0.0105, 0.0075);
// Must match the coat's fur_volume: where the coat surface already sits in the hair.
uniform float fur_volume = 0.55;
uniform float fade_near = 7.0;
uniform float fade_far = 11.0;
// Hair shorter than this (m) grows no layers.
uniform float min_hair = 0.006;
// Overall brightness, matched to the coat's tone (a dead animal's matted coat runs darker).
uniform float tone = 1.0;

varying vec3 v_rest;
varying vec3 v_comb_rest;
varying vec3 v_nrm_rest;
varying vec4 v_pat;
varying float v_mat;
varying float v_fur;
varying float v_fade;
varying float l_wrap;

void vertex() {
	v_rest = CUSTOM2.xyz;
	v_comb_rest = CUSTOM3.xyz;
	v_nrm_rest = oct_decode(vec2(CUSTOM2.w, CUSTOM3.w));
	v_pat = CUSTOM0;
	v_mat = UV2.y;
	v_fur = UV2.x;
	float lift = UV2.x * mix(fur_volume, 1.15, shell_h);
	VERTEX += NORMAL * lift;
	// Long hair hangs: the tips droop and lean back along the comb.
	VERTEX.y -= UV2.x * shell_h * shell_h * 0.35;
	VERTEX += TANGENT * UV2.x * shell_h * 0.4;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_fade = 1.0 - smoothstep(fade_near, fade_far, distance(world, CAMERA_POSITION_WORLD));
}

void fragment() {
	if (round(v_mat) != 0.0 || v_fur < min_hair || v_fade <= 0.0) {
		discard;
	}
	vec3 nr = abs(normalize(v_nrm_rest));
	vec3 tr = normalize(v_comb_rest + 1e-6);
	// Tufts laid out on the rest axis plane nearest the skin, stretched along the comb.
	vec2 uv = nr.x > nr.y && nr.x > nr.z ? v_rest.yz : (nr.y > nr.z ? v_rest.xz : v_rest.xy);
	vec2 t2 = nr.x > nr.y && nr.x > nr.z ? tr.yz : (nr.y > nr.z ? tr.xz : tr.xy);
	t2 = length(t2) > 1e-3 ? normalize(t2) : vec2(1.0, 0.0);
	vec2 q = vec2(dot(uv, t2), dot(uv, vec2(-t2.y, t2.x)));
	float cell = clamp(v_fur * 0.45, 0.006, 0.02);
	q /= cell * vec2(1.6, 1.0);
	vec2 id = floor(q);
	vec2 f = fract(q) - 0.5;
	float r1 = hash13(vec3(id, 1.7));
	float r2 = hash13(vec3(id, 5.3));
	float r3 = hash13(vec3(id, 9.1));
	vec2 c = (vec2(r1, r2) - 0.5) * 0.4;
	float d = length(f - c);
	// Each tuft has its own length and tapers to its tip.
	float len = 0.55 + 0.45 * r3;
	float h = shell_h / len;
	float radius = 0.62 * pow(max(1.0 - h, 0.0), 0.6);
	if (h >= 1.0 || d > radius || r1 > v_fade * 1.02) {
		discard;
	}
	float pw = max(fwidth(UV.x), 0.0011);
	float spot = smoothstep(pw, -pw, UV.x) * max(COLOR.a, 0.0);
	vec3 alb = mix(COLOR.rgb, v_pat.rgb, spot);
	float mw = max(fwidth(UV.y), 0.0007);
	alb = mix(alb, mark_color, smoothstep(mw, -mw, UV.y));
	// Dark roots, light tips; a little shade per tuft.
	alb *= mix(0.55, 1.08, pow(clamp(shell_h, 0.0, 1.0), 0.6)) * (0.85 + 0.3 * r2) * tone;
	ALBEDO = clamp(alb, 0.0, 1.0);
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	AO = mix(0.75, 1.0, shell_h);
	AO_LIGHT_AFFECT = 0.0;
	l_wrap = 0.5;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float d = max((ndl + l_wrap) / (1.0 + l_wrap), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * d / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float back = clamp(dot(-VIEW, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * rim * back * 0.35 / PI;
}
