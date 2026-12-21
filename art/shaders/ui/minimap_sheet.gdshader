shader_type canvas_item;
// The minimap's piece of the field map: samples the map image around Cal
// (plain paper past the map's edge), with rounded corners, an inked edge
// and a soft shade inside it, and "dim" for when there is no map to show.

uniform sampler2D map_image : source_color, filter_linear, repeat_disable;
uniform bool has_map = true;
// The view's middle and width as fractions of the map image.
uniform vec2 center_uv = vec2(0.5);
uniform float span_uv = 0.1;
// The sheet's size in UI units, for the corners and the edge.
uniform vec2 size_px = vec2(184.0);
uniform float corner_px = 6.0;
uniform float dim : hint_range(0.0, 1.0) = 0.0;
uniform vec4 paper : source_color = vec4(0.886, 0.827, 0.694, 1.0);
uniform vec4 ink : source_color = vec4(0.184, 0.165, 0.137, 1.0);

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 uv = center_uv + (UV - 0.5) * span_uv;
	vec3 col = paper.rgb;
	if (has_map) {
		// Zoomed in, the map's 2 m texels would show as steps: soften them a
		// little, like ink bleeding into paper.
		vec2 texel = 0.55 / vec2(textureSize(map_image, 0));
		vec3 ink_wash = texture(map_image, uv).rgb * 0.4
			+ (texture(map_image, uv + texel).rgb + texture(map_image, uv - texel).rgb
			+ texture(map_image, uv + vec2(texel.x, -texel.y)).rgb
			+ texture(map_image, uv + vec2(-texel.x, texel.y)).rgb) * 0.15;
		vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
		col = mix(paper.rgb, ink_wash, inside.x * inside.y);
	}
	vec2 p = (UV - 0.5) * size_px;
	float d = rounded_box(p, size_px * 0.5, corner_px);
	// Shade toward the frame, then a thin inked line just inside it.
	col *= 1.0 - 0.2 * smoothstep(-18.0, 0.0, d);
	col = mix(col, ink.rgb, 0.6 * (1.0 - smoothstep(0.4, 1.4, abs(d + 1.4))));
	// No map: faded, darker paper.
	vec3 faded = mix(paper.rgb * 0.6, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * 0.55, 0.3);
	col = mix(col, faded, dim);
	// COLOR comes in as the node's modulate: keep it, so the HUD can dim the map.
	COLOR *= vec4(col, clamp(0.5 - d, 0.0, 1.0));
}
