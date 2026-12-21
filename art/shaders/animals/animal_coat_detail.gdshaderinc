// Procedural surface detail for the animal coat shader (animal_coat.gdshader): value noise, hair
// streaks stretched along the comb, scale and feather cells, and the fade that drops any detail
// smaller than a pixel so nothing shimmers at a distance. Coordinates are rest-pose positions in
// metres.

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

vec3 oct_decode(vec2 e) {
	vec3 n = vec3(e.x, e.y, 1.0 - abs(e.x) - abs(e.y));
	if (n.z < 0.0) {
		n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(n);
}

// 1 while a detail of `k` cycles per metre is larger than a pixel, fading to 0 below that.
float detail_fade(vec3 rest, float k) {
	return 1.0 - smoothstep(0.35, 0.9, length(fwidth(rest)) * k);
}

float edge_dist(vec3 f) {
	f = min(f, 1.0 - f);
	return min(min(f.x, f.y), f.z);
}

// Noise of `k` cycles per metre stretched `s` times along the direction `tr`. The along-flow
// coordinate is measured from anchors snapped to 4 cm cells, cross-faded between two lattices,
// so curving flow lines do not shear the pattern.
float streak(vec3 p, vec3 tr, float k, float s) {
	vec3 g = p * 25.0;
	float ea = edge_dist(fract(g));
	float eb = edge_dist(fract(g + 0.5));
	vec3 aa = floor(g) * 0.04;
	vec3 ab = (floor(g + 0.5) - 0.5) * 0.04;
	float st = k * (1.0 - 1.0 / s);
	float na = vnoise(p * k - tr * (dot(p - aa, tr) * st));
	float nb = vnoise(p * k - tr * (dot(p - ab, tr) * st) + 17.3);
	float w = ea * ea / (ea * ea + eb * eb + 1e-6);
	return (mix(nb, na, w) - 0.5) / sqrt(w * w + (1.0 - w) * (1.0 - w)) + 0.5;
}

struct ScaleCell {
	float along;
	float across;
	float edge;
	float id;
};

// Overlapping cells (scales, contour feathers) in rows along the comb `tr`, offset every other
// row: along 0 at the covered base .. 1 at the free edge; across -1..1; edge 0 inside .. 1 at the rim.
ScaleCell scale_cells(vec3 p, vec3 tr, vec3 br, float size) {
	float u = dot(p, tr) / size;
	float v = dot(p, br) / (size * 0.85);
	float row = floor(u);
	v += mod(row, 2.0) * 0.5;
	float col = floor(v);
	float fu = fract(u);
	float fv = fract(v) * 2.0 - 1.0;
	ScaleCell c;
	c.along = fu;
	c.across = fv;
	c.edge = clamp(max(abs(fv), 0.0) * 0.6 + fu * fu * 0.5, 0.0, 1.0);
	c.id = hash13(vec3(row, col, 3.7));
	return c;
}
