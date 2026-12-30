shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
#include "sky.gdshaderinc"
// What the summer left of the river.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// 0: the river of the valley, which runs east to west. 1: water that follows its own bed, UV.x metres along.
uniform float runs = 0.0;
// Falling water: white threads.
uniform float foam = 0.0;
// How much light plays on it: a wide river shows too many threads.
uniform float play = 1.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	vec2 w = mix(world.xz, vec2(-UV.x, UV.y * 3.0), runs);
	float a = texture(noise, vec2(w.x * 0.075 - TIME * 0.030, w.y * 0.26)).r;
	float b = texture(noise, vec2(w.x * 0.33 - TIME * 0.110, w.y * 0.95 + 0.4), -1.0).r;
	float c = texture(noise, vec2(w.x * 0.52 - TIME * 0.150, w.y * 1.30 + 0.1), -1.0).r;
	// Fine threads of light on brown-green water, never whole patches of white.
	float glint = smoothstep(0.055, 0.0, abs(b - c)) * smoothstep(0.42, 0.62, a) * play;
	ALBEDO = shown(mix(vec3(0.020, 0.040, 0.036), vec3(0.075, 0.110, 0.090), a) + vec3(0.85, 0.80, 0.68) * glint * 0.35);
	EMISSION = mix(vec3(0.05, 0.085, 0.10), vec3(0.012, 0.022, 0.034), night) * (0.35 + 0.6 * a) + vec3(0.30, 0.40, 0.55) * glint * 0.10 * night;
	if (foam > 0.0) {
		float f = smoothstep(0.42, 0.78, texture(noise, vec2(w.x * 0.10 - TIME * 0.55, w.y * 0.45)).r * 0.55 + texture(noise, vec2(w.x * 0.23 - TIME * 0.80, w.y * 1.15 + 0.3)).r * 0.5) * 0.85 * foam;
		ALBEDO = mix(ALBEDO, shown(vec3(0.75, 0.80, 0.85)), f);
		EMISSION += vec3(0.10, 0.135, 0.18) * f;
	}
	float ends = 1.0;
	if (foam > 0.0) {
		ends = smoothstep(0.0, 0.7, UV.x) * smoothstep(6.0, 4.9, UV.x + (c - 0.5) * 1.6);
		edge *= 0.75;
	}
	ROUGHNESS = 0.10;
	SPECULAR = 0.5;
	ALPHA = smoothstep(0.06, 0.60, edge + (a - 0.5) * 0.7) * 0.86 * ends;
}
