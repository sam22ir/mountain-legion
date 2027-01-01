shader_type spatial;
render_mode specular_disabled, shadows_disabled;
#include "sky.gdshaderinc"
// The open land as one sees it from far off, only for the view over the shoulder: one coarse sheet under a colour for each kind of
// ground, with dark patches for woods. Where the real ground lies it is not drawn.
uniform sampler2D kinds : filter_linear, repeat_disable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D blotch : filter_linear_mipmap, repeat_enable;
uniform vec2 origin;
uniform vec2 extent;
// The ground that is really there: from, to.
uniform vec4 near_rect;
varying vec3 world;
varying vec3 sunny;
varying vec3 up_;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sunny = cloud_light(world.xz, TIME);
	up_ = NORMAL;
}

void fragment() {
	if (world.x > near_rect.x && world.z > near_rect.y && world.x < near_rect.z && world.z < near_rect.w) {
		discard;
	}
	vec2 at = (world.xz - origin) / extent;
	vec4 k = texture(kinds, at);
	float way = texture(splat, at).r;
	float a = texture(blotch, world.xz * 0.011).r;
	float b = texture(blotch, world.xz * 0.063 + 0.3).r;
	vec3 c = mix(vec3(0.105, 0.098, 0.052), vec3(0.070, 0.082, 0.036), smoothstep(0.35, 0.65, a));
	c = mix(c, vec3(0.175, 0.098, 0.060), k.g * 0.8);
	c = mix(c, vec3(0.215, 0.170, 0.088), k.b * 0.8);
	c = mix(c, vec3(0.330, 0.280, 0.200), k.a);
	c = mix(c, vec3(0.240, 0.215, 0.185), smoothstep(0.86, 0.66, normalize(up_).y));
	c = mix(c, vec3(0.240, 0.195, 0.135), way * 0.6);
	// Woods: thicker where the ground is full of needles.
	float wood = smoothstep(0.60 - 0.22 * k.r, 0.72 - 0.20 * k.r, b * 0.75 + a * 0.25) * (1.0 - k.a) * (1.0 - way);
	c = mix(c, vec3(0.022, 0.034, 0.020), wood * 0.8);
	ALBEDO = shown(c * sunny);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * sky_fill(0.8);
}
