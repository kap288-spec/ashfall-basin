// Painted sky: a big three-color gradient, a glowing sun disc with a wide
// halo, and flat two-tone clouds with hard, brushy edges. DayNight sets the
// colors from the active palette.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.3, 0.55, 0.8);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.7, 0.5);
uniform vec3 ground_color : source_color = vec3(0.3, 0.3, 0.35);
// How quickly the horizon color gives way to the top color going up.
uniform float gradient_height = 0.35;
uniform vec3 sun_color : source_color = vec3(1.0, 0.8, 0.5);
// Angular radius of the sun disc and of its halo, in degrees.
uniform float sun_size = 2.2;
uniform float halo_size = 28.0;
uniform float halo_strength = 0.6;
// Brightness of the disc; above 1 it feeds the bloom.
uniform float sun_energy = 4.0;
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.85, 0.7);
uniform vec3 cloud_shade_color : source_color = vec3(0.6, 0.5, 0.65);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.38;
uniform float cloud_scale = 0.35;
uniform float cloud_speed = 0.004;
// Width of the cloud edge and of the lit rim: small is crisp cel clouds,
// large is a soft overcast.
uniform float cloud_softness = 0.025;
uniform float cloud_light_softness = 0.01;
// Fine wisps on top of the cloud shapes.
uniform float cloud_detail = 0.0;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, gradient_height, pow(up, 0.8)));
	col = mix(col, ground_color, smoothstep(0.0, 0.12, -d.y));

	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, -1.0, 0.0);
	float cos_angle = dot(d, sun_dir);
	float angle = degrees(acos(clamp(cos_angle, -1.0, 1.0)));
	float halo = pow(clamp(1.0 - angle / halo_size, 0.0, 1.0), 2.5) * halo_strength;
	col = mix(col, sun_color, clamp(halo, 0.0, 1.0));

	if (!AT_CUBEMAP_PASS && d.y > 0.0) {
		// Clouds on a flat layer above the valley, fading toward the horizon.
		vec2 uv = d.xz / (d.y + 0.12) * cloud_scale * vec2(0.45, 1.0) + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n = texture(cloud_noise, uv).r * 0.75 + texture(cloud_noise, uv * 2.7 + 0.3).r * 0.25;
		n += (texture(cloud_noise, uv * 7.3 + 0.61).r - 0.5) * cloud_detail;
		float edge = 1.0 - cloud_cover;
		float cloud = smoothstep(edge, edge + cloud_softness, n) * smoothstep(0.02, 0.18, d.y);
		// Lit where the cloud thins toward the sun, shaded in its core.
		vec2 toward_sun = normalize(sun_dir.xz + vec2(0.0001)) * 0.03;
		float n_sun = texture(cloud_noise, uv + toward_sun).r * 0.75 + texture(cloud_noise, (uv + toward_sun) * 2.7 + 0.3).r * 0.25;
		float lit = smoothstep(-cloud_light_softness, cloud_light_softness, n - n_sun);
		vec3 cloud_col = mix(cloud_shade_color, cloud_lit_color, lit);
		cloud_col = mix(cloud_col, sun_color * 1.2, clamp(halo, 0.0, 1.0) * 0.5);
		col = mix(col, cloud_col, cloud);
		halo *= 1.0 - cloud;
	}

	float disc = smoothstep(sun_size, sun_size * 0.85, angle);
	if (!AT_CUBEMAP_PASS) {
		col = mix(col, sun_color * sun_energy, disc * float(LIGHT0_ENABLED));
	}
	COLOR = col;
}
