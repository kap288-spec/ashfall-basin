// River and lake water for the painterly style: the shared water body with
// banded depth and froth, painted two-tone light on the froth, and a hard
// sun glint instead of a soft highlight.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx;

#define PAINTED_WATER
#include "res://art/shaders/water/river_water.gdshaderinc"

global uniform float paint_band_softness;

void light() {
	float soft = max(paint_band_softness, 0.001);
	float ndl = dot(NORMAL, LIGHT);
	float shadow = smoothstep(0.5 - soft * 3.0, 0.5 + soft * 3.0, ATTENUATION);
	float lit = smoothstep(-soft, soft, ndl) * shadow;
	DIFFUSE_LIGHT += LIGHT_COLOR * lit * mix(0.62, 1.0, smoothstep(0.38 - soft, 0.38 + soft, ndl)) / PI;
	float glint = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 300.0);
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.3, 0.36, glint) * 0.8 * shadow;
}
