// River and lake water shared by both art styles. Reads the depth and colour
// of what is under the surface, so shallow water shows the stones of the bed,
// deep water goes dark, and froth gathers where water meets banks and rocks.
// Ripples, streaks and froth drift downstream; sky and sun reflect on top.
//
// UV.x runs across the river (0 to 1 over its width), UV.y along it,
// increasing downstream. `flow` (per instance) is 1 for the river and 0 for
// still lakes, which use world XZ and only a slow wind drift instead.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_noise : hint_default_white, filter_linear_mipmap, repeat_enable;

uniform vec3 deep_color : source_color = vec3(0.02, 0.055, 0.055);
uniform vec3 bed_tint : source_color = vec3(0.72, 0.82, 0.74);
uniform vec3 foam_color : source_color = vec3(0.8, 0.84, 0.8);
// How much of the bed shows through the shallowest water.
uniform float clarity : hint_range(0.0, 1.0) = 0.85;
// How quickly the view through the water darkens, per metre crossed.
uniform float absorb = 1.1;
// Metres per UV unit: the river mesh's width.
uniform float uv_metres = 8.4;
// Surface speed in metres per second.
uniform float flow_speed = 1.3;
uniform float ripple_strength = 0.9;
uniform float refraction = 0.03;
// Water thinner than this (in metres, along the view) froths.
uniform float foam_width = 0.18;
uniform float streak_amount = 0.55;
uniform float water_roughness = 0.03;
// How strongly the sky (DayNight's horizon colour) shows on the surface.
uniform float sky_reflect = 0.9;
// A tint over the whole body, so even shallow water reads as water.
uniform vec3 body_tint : source_color = vec3(0.1, 0.2, 0.19);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.3;

global uniform vec3 water_sky_color;

// Waves: height in metres mid-stream, and the length of the main swell.
uniform float wave_height = 0.2;
uniform float wave_length = 2.2;
// How much white water breaks on the wave crests.
uniform float whitecaps = 0.8;

instance uniform float flow = 1.0;

varying vec3 world_pos;
// The surface's normal from the waves, in world space.
varying vec3 wave_normal;
// The wave's height here, about -1.5 (trough) to 1.5 (crest).
varying float crest;

// Wave height at m (metres across, along the current) and time `run`.
// Waves roll downstream; a cross chop and a slower standing ripple (water
// piling over rocks on the bed) break up the rows.
float wave(vec2 m, float run, float t) {
	float k = 6.2832 / wave_length;
	float h = sin((m.y - run) * k + sin(m.x * 0.8 + m.y * 0.13) * 1.4) * 0.55;
	h += sin((m.y - run * 1.25) * k * 1.83 - m.x * 1.6) * 0.28;
	h += sin(m.y * k * 0.61 + m.x * 2.1 + t * 1.9) * sin(m.x * 1.3 - t * 1.1 + m.y * 0.4) * 0.3;
	// Rough chop on top.
	h += sin((m.y - run * 1.1) * k * 3.7 + m.x * 3.3) * 0.16;
	h += sin(m.x * 4.1 - m.y * k * 2.9 + t * 3.1) * 0.13;
	return h;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool river = flow > 0.5;
	vec2 m = river ? UV * uv_metres : world_pos.xz;
	float run = TIME * flow_speed * flow;
	// Full height mid-stream, calming toward the banks; lakes get a light chop.
	float amp = wave_height * (river ? mix(0.25, 1.0, sin(clamp(UV.x, 0.0, 1.0) * 3.1416)) : 0.3);
	float e = 0.15;
	float h = wave(m, run, TIME);
	float h_across = wave(m + vec2(e, 0.0), run, TIME);
	float h_along = wave(m + vec2(0.0, e), run, TIME);
	VERTEX.y += h * amp;
	crest = h * (river ? mix(0.4, 1.0, sin(clamp(UV.x, 0.0, 1.0) * 3.1416)) : 0.3);
	// Downstream and across the river in world space (world axes for lakes).
	vec3 down = river && length(TANGENT) > 0.5 ? normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz) : vec3(0.0, 0.0, 1.0);
	vec3 side = vec3(down.z, 0.0, -down.x);
	if (!river) {
		down = vec3(0.0, 0.0, 1.0);
		side = vec3(1.0, 0.0, 0.0);
	}
	vec3 n = vec3(0.0, 1.0, 0.0) - side * (h_across - h) / e * amp - down * (h_along - h) / e * amp;
	wave_normal = normalize(n);
	world_pos.y += h * amp;
}

float view_distance(vec2 suv, mat4 inv_projection) {
	float raw = texture(depth_tex, suv).r;
	vec4 v = inv_projection * vec4(suv * 2.0 - 1.0, raw, 1.0);
	return -v.z / v.w;
}

void fragment() {
	// Metres across (x) and along (y) the river, or world XZ for lakes.
	vec2 m = mix(world_pos.xz, UV * uv_metres, step(0.5, flow));
	float run = TIME * flow_speed * flow;
	vec2 wind = TIME * vec2(0.05, 0.03) * (1.0 - flow);
	vec3 n1 = texture(ripple_normal, m * vec2(0.09, 0.06) - vec2(0.0, run * 0.06) + wind).rgb;
	vec3 n2 = texture(ripple_normal, m * vec2(0.19, 0.13) + vec2(0.37, 0.0) - vec2(0.0, run * 0.17) - wind).rgb;
	vec3 n3 = texture(detail_normal, m * vec2(0.55, 0.42) - vec2(0.0, run * 0.5) + wind * 2.0).rgb;
	vec3 nm = n1 * 0.4 + n2 * 0.35 + n3 * 0.25;
	// The surface always faces up (the mesh may be wound either way and has
	// no tangents), tilted by the ripples.
	vec2 tilt = (nm.xy - 0.5) * 2.0 * ripple_strength * 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wave_normal + vec3(tilt.x, 0.0, tilt.y)), 0.0)).xyz);

	// How far the view travels through water before reaching the bed.
	float here = -VERTEX.z;
	float behind = view_distance(SCREEN_UV, INV_PROJECTION_MATRIX);
	float thick = max(behind - here, 0.0);
	vec2 bent = SCREEN_UV + (nm.xy - 0.5) * refraction * smoothstep(0.0, 1.5, thick);
	float behind_bent = view_distance(bent, INV_PROJECTION_MATRIX);
	if (behind_bent < here) {
		bent = SCREEN_UV;
		behind_bent = behind;
	}
	float through_thick = max(behind_bent - here, 0.0);
	float through = exp(-through_thick * absorb) * clarity;
#ifdef PAINTED_WATER
	// Painted: the depth falls off in a few soft bands.
	float banded = through * 3.0;
	through = (floor(banded) + smoothstep(0.35, 0.65, fract(banded))) / 3.0;
#endif
	vec3 bed = textureLod(screen_tex, bent, 0.0).rgb * bed_tint;
	vec3 body = mix(deep_color, bed, through);
	body = mix(body, body_tint * (0.4 + dot(bed, vec3(0.33))), tint_amount);

	// Froth where the water thins out against banks and rocks, and streaks
	// of bubbles drawn out along the current.
	float fn = texture(foam_noise, m * vec2(0.45, 0.3) - vec2(0.0, run * 0.3)).r;
	float edge = 1.0 - smoothstep(0.0, foam_width, thick + (fn - 0.5) * foam_width);
	edge *= mix(0.35, 0.75, flow);
	float sn = texture(foam_noise, m * vec2(0.3, 0.035) - vec2(0.0, run * 0.035)).r;
	float streak = smoothstep(0.6, 0.68, sn * 0.75 + fn * 0.25) * streak_amount * flow;
	float cap = smoothstep(0.55, 1.0, crest + (fn - 0.5) * 0.5) * whitecaps * flow;
	float foam = clamp(max(max(edge, streak), cap), 0.0, 1.0);
#ifdef PAINTED_WATER
	foam = smoothstep(0.4, 0.55, foam);
#endif

	// Less of the water body shows at grazing angles: the sky takes over,
	// broken up by the ripples so the surface visibly moves.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.04 + 0.56 * pow(1.0 - facing, 4.0);
#ifdef PAINTED_WATER
	fresnel = smoothstep(0.12, 0.4, fresnel) * 0.5 + 0.04;
#endif
	vec3 sky = water_sky_color * sky_reflect * fresnel;
	ALBEDO = foam_color * foam;
	EMISSION = (body * (1.0 - fresnel) + sky) * (1.0 - foam);
	ROUGHNESS = mix(water_roughness, 0.85, foam);
	SPECULAR = mix(0.25, 0.1, foam);
	METALLIC = 0.0;
	// Soften the line where the surface meets the bank.
	ALPHA = clamp(thick * 30.0, 0.0, 1.0);
}
