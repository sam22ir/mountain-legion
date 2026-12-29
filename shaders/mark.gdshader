shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Marks that stay: bullet holes, one picture in four for each copy.
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	UV = (UV + vec2(float(INSTANCE_ID % 2), float((INSTANCE_ID / 2) % 2))) * 0.5;
}

void fragment() {
	vec4 t = texture(sheet, UV);
	ALBEDO = t.rgb;
	ALPHA = t.a;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
