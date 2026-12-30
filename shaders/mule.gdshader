shader_type spatial;
render_mode cull_disabled;
#include "sky.gdshaderinc"
// The legs step and the neck goes down to the grass; no skeleton needed for an animal this small on the screen.
uniform vec3 tint : source_color = vec3(0.2, 0.15, 0.1);
uniform float stride = 0.0;
uniform float walk = 0.0;
uniform float graze = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	if (VERTEX.y < 0.9 && abs(VERTEX.x) > 0.06) {
		float k = (0.92 - VERTEX.y) / 0.92;
		VERTEX.z += sin(stride + (VERTEX.x * VERTEX.z > 0.0 ? 0.0 : PI)) * walk * 0.30 * k;
	}
	float neck = smoothstep(0.40, 0.72, -VERTEX.z) * step(0.95, VERTEX.y);
	float a = -graze * 1.05 * neck;
	vec2 p = VERTEX.yz - vec2(1.05, -0.46);
	VERTEX.yz = vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)) + vec2(1.05, -0.46);
	VERTEX.y += abs(sin(stride)) * 0.02 * walk;
}

void fragment() {
	// A coat of short hair: streaks along the body, lighter where it catches the sky.
	float hair = sin(at.x * 190.0 + sin(at.z * 23.0) * 3.0) * sin(at.z * 61.0 + at.y * 47.0) * 0.5 + sin(at.y * 143.0 + at.z * 37.0) * 0.3;
	float patch_ = sin(at.z * 9.0 + 1.0) * sin(at.y * 13.0) * 0.12;
	ALBEDO = shown(seen(tint) * COLOR.rgb * (1.0 + hair * 0.20 + patch_));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * vec3(0.05, 0.08, 0.13) + (vec3(0.12, 0.14, 0.17) + tint * 0.5) * edge * 0.5;
}
