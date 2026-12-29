shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// The soft dark patch under a man, where neither sun nor sky gets in.
uniform float strength = 0.62;

void vertex() {
	// Pulled a hand's breadth toward the eye, so a slope does not cut it.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz -= normalize(v.xyz) * 0.22;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = clamp(1.0 - length(p), 0.0, 1.0);
	ALBEDO = vec3(0.012, 0.014, 0.020);
	ALPHA = d * d * (3.0 - 2.0 * d) * strength;
}
