shader_type spatial;
#include "sky.gdshaderinc"

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D burnt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap, repeat_enable;
// r path, g grass, b burnt, a stones of the river bed
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D blotch : filter_linear_mipmap, repeat_enable;
uniform vec2 origin;
uniform vec2 extent;
varying vec3 world;
varying vec3 wn;
varying vec3 sunny;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	sunny = cloud_light(world.xz, TIME);
}

vec3 grey(vec3 c, float k) {
	return mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), k);
}

void fragment() {
	vec4 s = texture(splat, (world.xz - origin) / extent);
	vec2 uv = world.xz;
	float big = texture(blotch, uv * 0.017).r;
	float mid = texture(blotch, uv * 0.11 + 0.3).r;
	vec3 c = grey(texture(dirt_tex, uv * 0.21).rgb, 0.30) * 0.92 * mix(0.82, 1.12, big);
	// A layer that does not show here is not read: this covers the whole screen, every frame.
	float g = smoothstep(0.35, 0.65, s.g + (mid - 0.5) * 0.7) * 0.88;
	if (g > 0.004) {
		c = mix(c, grey(texture(grass_tex, uv * 0.26).rgb, 0.55) * vec3(0.88, 0.80, 0.60) * mix(0.7, 1.1, mid), g);
	}
	// The river bed: pale washed stones.
	float bed = smoothstep(0.3, 0.7, s.a + (mid - 0.5) * 0.4) * 0.75;
	if (bed > 0.004) {
		c = mix(c, texture(cliff_tex, uv * 0.33).rgb * vec3(0.92, 0.874, 0.81), bed);
	}
	float road = smoothstep(0.25, 0.75, s.r + (mid - 0.5) * 0.45);
	if (road > 0.004) {
		c = mix(c, grey(texture(path_tex, uv * 0.25).rgb, 0.38) * vec3(1.06, 0.98, 0.88), road);
	}
	float ash = smoothstep(0.2, 0.85, s.b + (mid - 0.5) * 0.5);
	if (ash > 0.004) {
		c = mix(c, texture(burnt_tex, uv * 0.2).rgb * 0.62, ash);
	}
	// Bare rock wherever it is too steep for soil; seen from the side, laid on from the side.
	vec3 n = normalize(wn);
	float steep = smoothstep(0.80, 0.66, n.y + (mid - 0.5) * 0.10);
	if (steep > 0.01) {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 r = texture(cliff_tex, world.zy * 0.14).rgb * w.x + texture(cliff_tex, uv * 0.14).rgb * w.y + texture(cliff_tex, world.xy * 0.14).rgb * w.z;
		float strata = texture(blotch, vec2(world.y * 0.13, big * 0.4)).r;
		c = mix(c, r * vec3(0.98, 0.86, 0.72) * mix(0.72, 1.08, strata), steep);
	}
	ALBEDO = c * sunny;
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
	NORMAL_MAP = texture(dirt_n, uv * 0.21).rgb;
	NORMAL_MAP_DEPTH = 1.1;
	TANGENT = normalize((VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}
