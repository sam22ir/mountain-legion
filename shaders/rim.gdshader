shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A thin red light along the edge of the man the gun is locked on.

void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	ALBEDO = vec3(1.0, 0.16, 0.08) * (edge * 1.1 + 0.06);
}
