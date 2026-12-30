shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Lamp light hanging in the night air: a hollow cone, thick where it leaves the lamp, thin at its rims.
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.60);
uniform float strength = 0.16;
varying float rim;

void vertex() {
	// Lit where the cone is seen face on, gone where it turns away: no hard outline.
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	rim = pow(abs(dot(n, to_eye)), 1.6);
}

void fragment() {
	float along = UV.y;
	ALBEDO = tint;
	ALPHA = strength * rim * pow(1.0 - along, 1.7) * smoothstep(0.0, 0.03, along);
}
