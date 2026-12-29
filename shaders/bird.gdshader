shader_type spatial;
render_mode cull_back;
uniform vec3 tint : source_color = vec3(0.03, 0.03, 0.035);
uniform float phase = 0.0;
uniform float rate = 17.0;
uniform float reach = 0.85;

void vertex() {
	float out_x = max(abs(VERTEX.x) - 0.04, 0.0);
	float s = sin(TIME * rate + phase);
	VERTEX.y += out_x * s * reach + max(out_x - 0.18, 0.0) * sin(TIME * rate + phase - 0.9) * reach * 0.7;
}

void fragment() {
	ALBEDO = tint * COLOR.rgb;
	ROUGHNESS = 0.7;
}
