// Coat of the baked animals (art/models/animals/*.glb, made by scripts/tools/animal_bake): fur,
// nose leather, bare and dark skin, mouth, keratin (hooves, horns, claws, beaks), scales and
// feathers, one material id per vertex. The pattern and marks are signed distances baked per
// vertex (UV), so they stay crisp at any distance. Hair, scale and feather detail is hashed from
// the rest-pose position (CUSTOM2), so it sticks to the skin as the animal moves.
//
// Two looks, picked by `realistic` (BakedAnimalLibrary sets it from the art_style setting):
// - painterly: the painterly light bands (see painterly_light.gdshaderinc), broad hair strokes,
//   no shine;
// - realistic: fine hair-flow streaks, wrapped diffuse light through the coat, a two-lobe hair
//   sheen along the comb, back-lit rims, glossy keratin and scales.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/animals/animal_coat_detail.gdshaderinc"
#include "res://art/shaders/animals/animal_coat_recolor.gdshaderinc"

global uniform float paint_band_softness;

uniform bool realistic = false;
// Linear colour of crisp marks (eye rims, lips, tail tips).
uniform vec3 mark_color = vec3(0.016, 0.0105, 0.0075);
// Albedo of the nose leather, and how much it takes the coat's tint instead.
uniform vec3 nose_color = vec3(0.05, 0.042, 0.04);
uniform float nose_tint = 0.0;
// Overall coat brightness per style (painterly palettes run lighter).
uniform float painterly_tone = 1.0;
uniform float realistic_tone = 1.0;
// Strength of the hair streaks, 0..1.
uniform float hair_detail = 1.0;
// The coat's volume: the skin is pushed out along its normal by this share of the hair length,
// so long coats (bears, manes, a goat's skirt) fill out the silhouette.
uniform float fur_volume = 0.55;
// Raised hackles (piloerection), 0..1, set per animal through instance shader parameters.
instance uniform float fur_raise = 0.0;

varying vec3 v_rest;
varying vec3 v_comb_rest;
varying vec3 v_nrm_rest;
varying vec4 v_pat;
varying vec4 v_surf;
varying vec4 v_mat_w;
varying float v_mat;
varying float v_fur;
// Fragment-to-light values.
varying float l_hair;
varying float l_wrap;
varying float l_gloss;
varying vec3 l_tangent;
varying vec3 l_albedo;

void vertex() {
	v_rest = CUSTOM2.xyz;
	v_comb_rest = CUSTOM3.xyz;
	v_nrm_rest = oct_decode(vec2(CUSTOM2.w, CUSTOM3.w));
	v_pat = CUSTOM0;
	v_surf = CUSTOM1;
	v_mat = UV2.y;
	v_mat_w = vec4(equal(vec4(round(UV2.y)), vec4(0.0, 1.0, 2.0, 3.0)));
	v_fur = UV2.x;
	VERTEX += NORMAL * UV2.x * fur_volume;
}

// The material id: ids 0..3 from their interpolated one-hot weights, the rest from the
// interpolated id with those weights taken out (a fur-to-keratin edge passes through no other ids).
float material_id() {
	vec4 w = v_mat_w;
	float sum = w.x + w.y + w.z + w.w;
	float rest = 1.0 - sum;
	float best = w.x;
	float id = 0.0;
	if (w.y > best) { best = w.y; id = 1.0; }
	if (w.z > best) { best = w.z; id = 2.0; }
	if (w.w > best) { best = w.w; id = 3.0; }
	if (rest > best) {
		id = round((v_mat - (w.y + 2.0 * w.z + 3.0 * w.w)) / max(rest, 1e-3));
	}
	return id;
}

void fragment() {
	float mat = material_id();
	vec3 tr = normalize(v_comb_rest + 1e-6);
	vec3 nr = normalize(v_nrm_rest);
	vec3 br = cross(nr, tr);

	// Base colour, pattern (spots, saddle, mask) and marks.
	float jit = 0.0;
	if (mat < 0.5) {
		float st = streak(v_rest, tr, 900.0, 6.0) * 0.6 + streak(v_rest + 7.1, tr, 300.0, 4.0) * 0.4;
		jit = (st - 0.5) * 0.014 * detail_fade(v_rest, 300.0);
	}
	float pw = max(fwidth(UV.x), 0.0011);
	float spot = smoothstep(pw, -pw, UV.x + jit) * max(COLOR.a, 0.0);
	float mw = max(fwidth(UV.y), 0.0007);
	float mark = smoothstep(mw, -mw, UV.y + jit * 0.08);
	vec3 alb = mix(COLOR.rgb, v_pat.rgb, spot);
	if (recolor) {
		// A coat of its own over the baked one (FarmGoatLook).
		alb = recolor_part(alb, mat, v_rest);
	}
	alb = mix(alb, mark_color, mark);

	float rough = 0.8;
	float spec = 0.25;
	float hair = 0.0;
	float wrap = 0.1;
	float gloss = 0.0;
	float ao = 1.0;
	vec3 pert = vec3(0.0);
	if (mat < 0.5) {
		// Fur: hair-flow streaks, locks and tufts, agouti speckle; root shade where the coat is long.
		hair = 1.0;
		wrap = 0.45;
		float fine = realistic ? 1.0 : 0.0;
		float fd = detail_fade(v_rest, 1200.0) * fine;
		float fd2 = detail_fade(v_rest, 450.0);
		float fd3 = detail_fade(v_rest, 140.0);
		float s1 = streak(v_rest, tr, 1200.0, 8.0);
		float s2 = streak(v_rest + 3.7, tr, 450.0, 5.0);
		float s3 = streak(v_rest + 9.2, tr, 140.0, 3.0);
		float k = hair_detail * (realistic ? 1.0 : 0.55);
		alb *= mix(1.0, 0.62 + 0.76 * s1, fd * k);
		alb *= mix(1.0, 0.72 + 0.56 * s2, fd2 * k);
		alb *= mix(1.0, 0.8 + 0.4 * s3, fd3 * k);
		alb *= mix(1.0, 1.0 - 0.6 * smoothstep(0.5, 0.75, s2), v_surf.z * fd2 * k);
		pert = vec3(0.0, ((s2 - 0.5) * 0.6 + (s3 - 0.5) * 0.5) * fd2 * k, 0.0);
		ao = mix(1.0, 0.85, smoothstep(0.01, 0.06, v_fur));
		rough = 0.85;
		spec = 0.15;
		// Raised hackles: the long hair of the neck and back stands, darker between the tufts.
		float raise = fur_raise * smoothstep(0.02, 0.05, v_fur);
		alb *= mix(1.0, 0.75 + 0.5 * s3, raise);
	} else if (mat < 1.5) {
		// Nose leather: pebbled, satin.
		float k = 1.0 / 0.0007;
		float fd = detail_fade(v_rest, k);
		float n = vnoise(v_rest * k);
		alb = mix(nose_color, COLOR.rgb, nose_tint) * (1.0 - 0.35 * smoothstep(0.55, 0.8, n) * fd);
		rough = 0.42;
		spec = 0.35;
		gloss = 0.5;
		wrap = 0.2;
	} else if (mat < 2.5) {
		// Dark skin: lids, lips.
		alb = vec3(0.012, 0.01, 0.01);
		rough = 0.32;
		spec = 0.35;
		gloss = 0.6;
		wrap = 0.25;
	} else if (mat < 3.5) {
		// Mouth: wet pink mucosa.
		alb = vec3(0.25, 0.08, 0.08);
		rough = 0.22;
		spec = 0.5;
		gloss = 0.8;
		wrap = 0.6;
	} else if (mat < 4.5) {
		// Bare skin: pores and fine creases.
		float k = 1.0 / 0.0009;
		float fd = detail_fade(v_rest, k);
		float n1 = vnoise(v_rest * k);
		float n2 = vnoise(v_rest * k * 0.23 + 5.1);
		alb *= (1.0 - 0.25 * smoothstep(0.72, 0.9, n1) * fd) * (0.92 + 0.16 * n2);
		rough = mix(0.62, 0.3, v_surf.x);
		spec = 0.3;
		wrap = 0.5;
	} else if (mat < 5.5) {
		// Keratin: hooves, horns, antlers, claws, beaks. Growth striations along the comb.
		float k = 1.0 / 0.0006;
		float fd = detail_fade(v_rest, k);
		float fd2 = detail_fade(v_rest, k * 0.2);
		float s1 = streak(v_rest, tr, k, 14.0);
		float s2 = streak(v_rest + 1.3, tr, k * 0.2, 10.0);
		alb *= mix(1.0, 0.8 + 0.4 * s1, fd) * mix(1.0, 0.7 + 0.6 * s2, fd2);
		pert = vec3(0.0, (s1 - 0.5) * 0.35 * fd + (s2 - 0.5) * 0.5 * fd2, 0.0);
		float gl = v_surf.x > 0.0 ? v_surf.x : (v_surf.x < 0.0 ? 0.0 : 0.6);
		float matte = clamp(-v_surf.x, 0.0, 1.0);
		rough = mix(mix(0.55, 0.15, gl), 0.85, matte);
		spec = 0.4;
		gloss = gl * (1.0 - matte);
		wrap = 0.15;
	} else if (mat < 6.5) {
		// Scales along the comb: rows of domed plates with dark gaps (belly scutes on snakes).
		float sz = v_surf.y > 0.0 ? v_surf.y : 0.004;
		float fd = detail_fade(v_rest, 1.0 / sz * 1.5);
		ScaleCell s = scale_cells(v_rest, tr, br, sz * 0.62);
		float rim = smoothstep(0.78, 0.98, s.edge);
		alb *= mix(1.0, (0.85 + 0.3 * s.id) * (1.0 - 0.55 * rim) * mix(0.75, 1.05, s.along), fd);
		pert = vec3(-0.3 * (s.along - 0.5), -s.across * 0.4, 0.0) * fd;
		float gl = v_surf.x > 0.0 ? v_surf.x : 0.45;
		rough = mix(0.6, 0.2, gl);
		spec = 0.45;
		gloss = gl;
		wrap = 0.1;
		ao = 1.0 - 0.35 * rim * fd;
	} else if (mat < 9.5) {
		// Feathers (contour shingles; 7 and 8 are not used by our species).
		float sz = v_surf.y > 0.0 ? v_surf.y : 0.012;
		float fd = detail_fade(v_rest, 1.0 / sz * 2.0);
		ScaleCell s = scale_cells(v_rest, tr, br, sz * 0.55);
		float rachis = smoothstep(0.06, 0.0, abs(s.across)) * smoothstep(1.0, 0.2, s.along);
		alb *= mix(1.0, (0.85 + 0.25 * s.id) * (1.0 - 0.3 * smoothstep(0.75, 1.0, s.edge)), fd);
		alb = mix(alb, alb * 1.25 + 0.02, rachis * 0.5 * fd);
		pert = vec3(-0.2 * (s.along - 0.5), -s.across * 0.25, 0.0) * fd;
		rough = mix(0.8, 0.45, v_surf.x);
		spec = 0.35;
		gloss = 0.35 + 0.4 * v_surf.w;
		hair = 0.5;
		wrap = 0.3;
	} else {
		// Flight-feather vanes: barbs leaving the rachis toward the tip.
		float across = v_surf.z;
		float along = v_surf.w;
		float rach = smoothstep(0.07, 0.02, abs(across)) * (1.0 - smoothstep(0.8, 1.0, along));
		float bc = (dot(v_rest, tr) - abs(UV.x) * 1.5) / 0.00032;
		float barb = 0.5 + 0.5 * sin(bc * 6.2831) * detail_fade(v_rest, 1.0 / 0.00032);
		alb = COLOR.rgb * (0.9 + 0.15 * barb);
		alb = mix(alb, alb * 1.4 + 0.02, rach * 0.6);
		rough = 0.5;
		spec = 0.35;
		gloss = 0.4 + 0.4 * v_surf.y;
		hair = 0.5;
		wrap = 0.35;
	}

	alb *= realistic ? realistic_tone : painterly_tone;
	ALBEDO = clamp(alb, 0.0, 1.0);
	AO = ao;
	AO_LIGHT_AFFECT = 0.0;
	if (realistic) {
		ROUGHNESS = rough;
		SPECULAR = spec;
		// Small normal relief from the detail, in the view-space tangent frame.
		vec3 t = normalize(TANGENT);
		vec3 b = normalize(BINORMAL);
		NORMAL = normalize(NORMAL + t * pert.x + b * pert.y);
	} else {
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	}
	l_hair = hair;
	l_wrap = wrap;
	l_gloss = realistic ? gloss : 0.0;
	l_tangent = normalize(TANGENT);
	l_albedo = ALBEDO;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	if (!realistic) {
		float soft = max(paint_band_softness, 0.001);
		float shadow = smoothstep(0.5 - soft * 3.0, 0.5 + soft * 3.0, ATTENUATION);
		float lit = smoothstep(-soft, soft, ndl) * shadow;
		float band = lit * mix(0.62, 1.0, smoothstep(0.38 - soft, 0.38 + soft, ndl));
		DIFFUSE_LIGHT += LIGHT_COLOR * band / PI;
	} else {
		// Wrapped diffuse: light soaks through the coat past the terminator.
		float w = l_wrap;
		float d = max((ndl + w) / (1.0 + w), 0.0);
		d *= d * (3.0 - 2.0 * d) * 0.35 + 0.65 * d;
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * d / PI;
		vec3 h = normalize(LIGHT + VIEW);
		float facing = smoothstep(-0.1, 0.3, ndl);
		if (l_hair > 0.0) {
			// Two hair lobes along the comb: a pale primary shifted toward the root, a tinted
			// secondary shifted toward the tip (Kajiya-Kay).
			vec3 t1 = normalize(l_tangent + NORMAL * 0.12);
			vec3 t2 = normalize(l_tangent - NORMAL * 0.18);
			float th1 = dot(t1, h);
			float th2 = dot(t2, h);
			float s1 = pow(sqrt(max(1.0 - th1 * th1, 0.0)), 80.0) * 0.012;
			float s2 = pow(sqrt(max(1.0 - th2 * th2, 0.0)), 20.0) * 0.03;
			vec3 sheen = vec3(s1) + l_albedo * s2;
			SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sheen * facing * l_hair;
			// Back-lit rims: light through the thin hair of the silhouette.
			float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			float back = clamp(dot(-VIEW, LIGHT), 0.0, 1.0);
			DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * rim * back * 0.25 * l_hair / PI;
		}
		if (l_gloss > 0.0) {
			float r = mix(0.6, 0.12, l_gloss);
			float n = 2.0 / (r * r * r * r) - 2.0;
			float s = pow(max(dot(NORMAL, h), 0.0), n) * (n + 8.0) / (8.0 * PI);
			SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * s * 0.04 * facing * l_gloss;
		}
	}
}
