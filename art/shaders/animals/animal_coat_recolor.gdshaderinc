// Recolouring of a baked coat at run time (animal_coat.gdshader), for animals that share one baked
// body but wear their own coats: June's farm goats on the mountain goat's body (FarmGoatLook). Off
// unless `recolor` is set, so every other animal keeps its baked colours.
//
// The baked colour's brightness is kept as shading (countershading, darker joints) and the hue
// comes from `coat_main`, with `coat_second` laid over chosen areas of the body: patches (a pied
// coat), the lower legs, the head and neck, a stripe down the back, the belly. Areas are found from
// the rest-pose position (metres, the model's own space: +Y up, -Z forward), so they stay on the
// skin as the animal moves. Needs vnoise() from animal_coat_detail.gdshaderinc.

uniform bool recolor = false;
// Linear colours of the coat and its markings.
uniform vec3 coat_main = vec3(0.8);
uniform vec3 coat_second = vec3(0.02);
// How much of each area takes coat_second: lower legs, head and neck, back stripe, belly.
uniform vec4 coat_areas = vec4(0.0);
// Pied patches: share of the coat (0..1), size (cycles per metre), seed.
uniform vec3 coat_patches = vec3(0.0, 5.0, 0.0);
// Brightness of the baked coat that counts as the unshaded colour.
uniform float coat_reference = 0.72;
// Linear colours of the horns, the hooves and the bare skin (nose, lips), and how much of each
// they take.
uniform vec4 horn_tint = vec4(0.0);
uniform vec4 hoof_tint = vec4(0.0);
uniform vec4 skin_tint = vec4(0.0);

vec3 recolor_coat(vec3 baked, vec3 rest) {
	float lum = dot(baked, vec3(0.2126, 0.7152, 0.0722));
	float shade = clamp(lum / coat_reference, 0.55, 1.25);
	float y = rest.y;
	float z = rest.z;
	float legs = 1.0 - smoothstep(0.31, 0.39, y);
	float head = smoothstep(-0.42, -0.52, z) * smoothstep(0.66, 0.78, y);
	float stripe = (1.0 - smoothstep(0.018, 0.034, abs(rest.x))) * smoothstep(0.8, 0.86, y)
		* (1.0 - smoothstep(0.38, 0.5, abs(z + 0.02)));
	float belly = (1.0 - smoothstep(0.44, 0.52, y)) * smoothstep(0.3, 0.36, y)
		* (1.0 - smoothstep(0.3, 0.42, abs(z)));
	float second = max(max(legs * coat_areas.x, head * coat_areas.y), max(stripe * coat_areas.z, belly * coat_areas.w));
	if (coat_patches.x > 0.0) {
		vec3 p = rest * coat_patches.y + vec3(coat_patches.z * 7.31, coat_patches.z * 3.17, coat_patches.z * 5.53);
		float n = vnoise(p) * 0.62 + vnoise(p * 2.3 + 11.7) * 0.38;
		float edge = mix(0.72, 0.28, coat_patches.x);
		float w = max(fwidth(n), 0.004);
		second = max(second, smoothstep(edge - w, edge + w, n));
	}
	return mix(coat_main, coat_second, clamp(second, 0.0, 1.0)) * shade;
}

// The recoloured base colour of one part: fur (material 0), bare skin (4), keratin (5: horns
// above 0.9 m, hooves below 0.25 m). Other parts keep their baked colour.
vec3 recolor_part(vec3 baked, float mat, vec3 rest) {
	if (mat < 0.5) {
		return recolor_coat(baked, rest);
	} else if (mat > 3.5 && mat < 4.5) {
		return mix(baked, skin_tint.rgb, skin_tint.a);
	} else if (mat > 4.5 && mat < 5.5) {
		if (rest.y > 0.9) {
			return mix(baked, horn_tint.rgb, horn_tint.a);
		} else if (rest.y < 0.25) {
			return mix(baked, hoof_tint.rgb, hoof_tint.a);
		}
	}
	return baked;
}
