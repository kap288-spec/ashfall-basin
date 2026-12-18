shader_type canvas_item;

// Darkens the screen edges. Driven by StaminaVignette.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.02, 0.01, 0.01, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	float d = length(uv * vec2(1.0, 0.8));
	COLOR = vec4(tint.rgb, smoothstep(0.3, 0.8, d) * intensity);
}
