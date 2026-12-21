// Eyes of the baked animals: a sphere per eye in eye space (UV = x, y across the eye, UV2.x = z
// along the gaze; 1 at the front pole). Iris and pupil (round, slit or bar, UV2.y = 0, 1, 2) on
// the front cap, sclera around it, a wet glint in both art styles.
shader_type spatial;
render_mode cull_back;

global uniform float paint_band_softness;

uniform bool realistic = false;

varying vec4 v_sclera;

void vertex() {
	v_sclera = CUSTOM0;
}

void fragment() {
	vec2 q = UV;
	float front = UV2.x;
	float r = length(q);
	// The iris covers the cap z > 0.6 (radius 0.8 of the eye).
	float iris = smoothstep(0.82, 0.76, r) * step(0.0, front);
	vec3 iris_col = COLOR.rgb * (0.75 + 0.5 * smoothstep(0.75, 0.2, r));
	float pupil_size = v_sclera.w;
	float pupil;
	if (UV2.y < 0.5) {
		pupil = smoothstep(pupil_size * 0.8 + 0.03, pupil_size * 0.8, r);
	} else if (UV2.y < 1.5) {
		pupil = smoothstep(0.03, 0.0, abs(q.x) - pupil_size * 0.25) * step(r, 0.78);
	} else {
		pupil = smoothstep(0.03, 0.0, abs(q.y) - pupil_size * 0.25) * step(r, 0.78);
	}
	vec3 col = mix(v_sclera.rgb, iris_col, iris);
	col = mix(col, vec3(0.004), pupil * step(0.0, front));
	ALBEDO = col;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	CLEARCOAT = realistic ? 1.0 : 0.0;
	CLEARCOAT_ROUGHNESS = 0.05;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	if (!realistic) {
		float soft = max(paint_band_softness, 0.001);
		float shadow = smoothstep(0.5 - soft * 3.0, 0.5 + soft * 3.0, ATTENUATION);
		DIFFUSE_LIGHT += LIGHT_COLOR * smoothstep(-soft, soft, ndl) * shadow / PI;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(ndl, 0.0) / PI;
	}
	// A small hard glint keeps the eye alive in either style.
	vec3 h = normalize(LIGHT + VIEW);
	float g = pow(max(dot(NORMAL, h), 0.0), 400.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * smoothstep(0.3, 0.6, g) * 0.6;
}
