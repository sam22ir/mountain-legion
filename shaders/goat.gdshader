shader_type spatial;
render_mode cull_disabled;
// The legs step and the neck goes down to the grass; no skeleton needed for an animal this small on the screen.
uniform vec3 tint : source_color = vec3(0.2, 0.15, 0.1);
uniform float stride = 0.0;
uniform float walk = 0.0;
uniform float graze = 0.0;

void vertex() {
	if (VERTEX.y < 0.5 && abs(VERTEX.x) > 0.04) {
		float k = (0.55 - VERTEX.y) / 0.55;
		VERTEX.z += sin(stride + (VERTEX.x * VERTEX.z > 0.0 ? 0.0 : PI)) * walk * 0.20 * k;
	}
	float neck = smoothstep(0.26, 0.42, -VERTEX.z) * step(0.58, VERTEX.y);
	float a = -graze * 1.25 * neck;
	vec2 p = VERTEX.yz - vec2(0.66, -0.30);
	VERTEX.yz = vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)) + vec2(0.66, -0.30);
	VERTEX.y += abs(sin(stride)) * 0.02 * walk;
}

void fragment() {
	ALBEDO = tint * COLOR.rgb;
	ROUGHNESS = 0.95;
}
