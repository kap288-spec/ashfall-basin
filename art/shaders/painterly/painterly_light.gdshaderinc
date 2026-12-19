// Painterly lighting shared by every painterly shader: soft cel bands instead
// of smooth shading, and no specular shine. Shadows are not darkened here:
// they take the environment's ambient color, which each palette tints
// (teal at night, violet at sunset), so they are never plain grey.
//
// Two lit bands: a half-lit band where light grazes the surface, and full
// light where it faces the sun. The softness of each edge comes from the
// global shader parameter paint_band_softness (project settings).

// A shader can widen its band edges by defining PAINT_SOFTNESS_SCALE before
// including this file: bumpy terrain needs wider edges, or the band boundary
// traces every bump as a thin stripe.
#ifndef PAINT_SOFTNESS_SCALE
#define PAINT_SOFTNESS_SCALE 1.0
#endif

global uniform float paint_band_softness;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float soft = max(paint_band_softness * PAINT_SOFTNESS_SCALE, 0.001);
	float shadow = smoothstep(0.5 - soft * 3.0, 0.5 + soft * 3.0, ATTENUATION);
	float lit = smoothstep(-soft, soft, ndl) * shadow;
	float band = lit * mix(0.62, 1.0, smoothstep(0.38 - soft, 0.38 + soft, ndl));
	DIFFUSE_LIGHT += LIGHT_COLOR * band / PI;
}
