shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_back;
// Fog that lies on the land like a cloth and creeps with the wind. How thick it is comes with the corners (alpha).
#include "fade.gdshaderinc"

global uniform float veil;
global uniform float night;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.80, 0.81, 0.80);
uniform float lift = 0.45;
uniform float thick = 0.40;
uniform vec2 shift = vec2(0.0);
varying vec3 world;
varying float amount;

void vertex() {
	VERTEX.y += lift + 0.18 * sin(TIME * 0.35 + VERTEX.x * 0.21 + VERTEX.z * 0.16);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// It thins out round the hero, so he is never lost in it.
	amount = COLOR.a * thick * mix(0.40, 1.0, smoothstep(1.5, 6.0, distance(world.xz, hero_at.xz)));
}

void fragment() {
	float a = texture(noise, world.xz * 0.034 + shift - TIME * vec2(0.010, 0.0035)).r;
	float b = texture(noise, world.xz * 0.013 - shift + TIME * vec2(-0.0045, 0.0020)).r;
	ALBEDO = mix(tint, tint * vec3(0.17, 0.23, 0.33), night);
	ALPHA = veil * amount * smoothstep(0.36, 0.74, a * 0.55 + b * 0.55);
}
