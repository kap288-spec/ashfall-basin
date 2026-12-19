// The game's colour grade, drawn over the 3D view and under the UI.
// Mutes greens, cools the shadows, adds contrast, a vignette, film grain
// and slight lens fringing. `dread` (0 calm, 1 an animal is charging)
// drains colour, closes the vignette and pulses it like a heartbeat.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float dread : hint_range(0.0, 1.0) = 0.0;
uniform float desaturation : hint_range(0.0, 1.0) = 0.18;
uniform float green_mute : hint_range(0.0, 1.0) = 0.5;
uniform vec3 shadow_tint : source_color = vec3(0.16, 0.24, 0.27);
uniform float shadow_tint_strength : hint_range(0.0, 1.0) = 0.22;
uniform vec3 highlight_tint : source_color = vec3(1.0, 0.95, 0.86);
uniform float contrast : hint_range(0.0, 1.0) = 0.28;
uniform float vignette : hint_range(0.0, 1.5) = 0.55;
uniform float grain : hint_range(0.0, 0.2) = 0.035;
uniform float fringe : hint_range(0.0, 0.01) = 0.0018;


float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}


// Two quick beats, then a rest, about 70 beats a minute.
float heartbeat(float t) {
	float phase = fract(t * 1.15);
	return exp(-pow((phase - 0.05) * 22.0, 2.0)) + 0.7 * exp(-pow((phase - 0.23) * 22.0, 2.0));
}


void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centred = uv - 0.5;
	float r2 = dot(centred, centred);
	float spread = fringe * (1.0 + dread * 2.5) * r2 * 4.0;
	vec3 col = vec3(
		texture(screen_tex, uv + centred * spread).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - centred * spread).b);

	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	// Greens and yellow-greens lose most of their colour; the rest a little.
	float green_excess = col.g - max(col.r, col.b);
	float greenness = smoothstep(0.0, 0.12, green_excess);
	col = mix(col, vec3(luma) * vec3(0.98, 1.0, 0.97), greenness * green_mute);
	col = mix(col, vec3(luma), clamp(desaturation + dread * 0.45, 0.0, 1.0));

	// Cold shadows, faintly warm highlights.
	float shade = 1.0 - smoothstep(0.0, 0.55, luma);
	col = mix(col, col * (shadow_tint / max(dot(shadow_tint, vec3(0.3333)), 0.001)), shade * shadow_tint_strength);
	col *= mix(vec3(1.0), highlight_tint, smoothstep(0.45, 1.0, luma) * 0.6);

	// S-curve contrast.
	vec3 curved = col * col * (3.0 - 2.0 * col);
	col = mix(col, curved, contrast + dread * 0.15);

	// Vignette, closing in and beating with the threat.
	float edge = smoothstep(0.18, 0.75, sqrt(r2) * 1.25);
	float beat = dread * (0.35 + 0.25 * heartbeat(TIME));
	col *= 1.0 - edge * clamp(vignette + beat, 0.0, 1.0);
	col = mix(col, col * vec3(0.75, 0.55, 0.55), edge * dread * 0.5);

	// Film grain, stronger in the dark.
	float n = hash(FRAGCOORD.xy + fract(TIME * 13.7) * 311.0) - 0.5;
	col += n * grain * (1.2 - luma * 0.6);

	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
