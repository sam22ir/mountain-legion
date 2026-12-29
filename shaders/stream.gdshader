shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
#include "sky.gdshaderinc"
// What the summer left of the river.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	float a = texture(noise, vec2(world.x * 0.075 - TIME * 0.030, world.z * 0.26)).r;
	float b = texture(noise, vec2(world.x * 0.33 - TIME * 0.110, world.z * 0.95 + 0.4), -1.0).r;
	float c = texture(noise, vec2(world.x * 0.52 - TIME * 0.150, world.z * 1.30 + 0.1), -1.0).r;
	// Fine threads of light on brown-green water, never whole patches of white.
	float glint = smoothstep(0.055, 0.0, abs(b - c)) * smoothstep(0.42, 0.62, a);
	ALBEDO = shown(mix(vec3(0.020, 0.040, 0.036), vec3(0.075, 0.110, 0.090), a) + vec3(0.85, 0.80, 0.68) * glint * 0.35);
	EMISSION = vec3(0.05, 0.085, 0.10) * (0.35 + 0.6 * a);
	ROUGHNESS = 0.10;
	SPECULAR = 0.5;
	ALPHA = smoothstep(0.06, 0.60, edge + (a - 0.5) * 0.7) * 0.86;
}
