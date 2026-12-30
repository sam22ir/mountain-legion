shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// The sky, only in film scenes: the game itself never looks up.
#include "sky.gdshaderinc"
uniform vec3 low : source_color = vec3(0.80, 0.74, 0.64);
uniform vec3 high : source_color = vec3(0.36, 0.47, 0.60);
uniform vec3 glow : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 to_sun = vec3(0.6, 0.3, 0.5);
uniform float clouds = 0.6;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	float up = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(low, high, pow(up, 0.55));
	float s = max(dot(d, normalize(to_sun)), 0.0);
	c = mix(c, glow, 0.55 * pow(s, 5.0) * (1.0 - up * 0.6));
	c += glow * (0.5 * pow(s, 40.0) + 1.6 * smoothstep(0.9993, 0.9997, s));
	// Long thin clouds that crowd toward the horizon.
	vec2 p = d.xz / (up + 0.16);
	float n = textureLod(cloud_map, p * vec2(0.055, 0.10) + TIME * 0.0007, 0.0).r * 0.62 + textureLod(cloud_map, p.yx * vec2(0.21, 0.13) - TIME * 0.0011, 0.0).r * 0.38;
	float k = smoothstep(0.44, 0.72, n) * clouds * smoothstep(0.0, 0.12, d.y);
	c = mix(c, mix(low * 1.18, glow * 1.12, 0.35 + 0.65 * pow(s, 2.0)), k * 0.75);
	ALBEDO = shown(c);
}
