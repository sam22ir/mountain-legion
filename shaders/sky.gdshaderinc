// Shadows of clouds going over the valley. Worked out per corner, not per dot: it costs the phone almost nothing.
global uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;

float cloud_shade(vec2 xz, float time) {
	float n = textureLod(cloud_map, xz * 0.0105 - time * vec2(0.017, 0.006), 0.0).r;
	return 1.0 - 0.38 * smoothstep(0.50, 0.70, n);
}

// The same as light: what is left under a cloud comes from the sky and is cooler.
vec3 cloud_light(vec2 xz, float time) {
	return mix(vec3(0.52, 0.58, 0.68), vec3(1.0), (cloud_shade(xz, time) - 0.62) / 0.38);
}
