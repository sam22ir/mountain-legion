shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
#include "sky.gdshaderinc"
// The sea: deep blue-green, clear over the sand, and foam that comes and goes where it meets the land.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform highp sampler2D high : filter_nearest, repeat_disable;
uniform vec2 origin;
varying vec3 world;
varying float deep;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ivec2 i = clamp(ivec2(round(world.xz - origin)), ivec2(0), textureSize(high, 0) - 1);
	deep = -texelFetch(high, i, 0).r;
	VERTEX.y += sin(TIME * 0.8 + world.x * 0.11 + world.z * 0.23) * 0.05;
}

void fragment() {
	vec2 w = world.xz;
	float a = texture(noise, w * vec2(0.020, 0.045) + TIME * vec2(0.004, -0.010)).r;
	float b = texture(noise, w * vec2(0.13, 0.24) + TIME * vec2(0.016, -0.034), -1.0).r;
	float c = texture(noise, w * vec2(0.21, 0.31) + TIME * vec2(-0.021, -0.028) + 0.4, -1.0).r;
	float glint = smoothstep(0.035, 0.0, abs(b - c)) * smoothstep(0.50, 0.70, a);
	float d = clamp(deep / 2.2, 0.0, 1.0);
	vec3 col = mix(vec3(0.070, 0.115, 0.098), vec3(0.014, 0.036, 0.048), d) * mix(0.8, 1.25, a);
	// Two lines of surf walk up the beach.
	float line = fract(deep * 0.95 + TIME * 0.10 + (b - 0.5) * 0.35);
	float surf = smoothstep(0.80, 0.97, line) * smoothstep(1.7, 0.2, deep) + smoothstep(0.16, 0.0, deep + (c - 0.5) * 0.16);
	surf = clamp(surf * smoothstep(0.30, 0.62, c * 0.6 + b * 0.5), 0.0, 1.0);
	ALBEDO = shown(mix(col + vec3(0.8, 0.76, 0.65) * glint * 0.22, vec3(0.72, 0.74, 0.72), surf));
	EMISSION = mix(vec3(0.035, 0.058, 0.070), vec3(0.010, 0.020, 0.032), night) * (0.5 + 0.5 * a) + mix(vec3(0.10), vec3(0.02, 0.03, 0.04), night) * surf;
	ROUGHNESS = 0.14;
	SPECULAR = 0.5;
	ALPHA = max(smoothstep(-0.02, 0.9, deep) * 0.90, surf * 0.9) * smoothstep(-0.06, 0.02, deep);
}
