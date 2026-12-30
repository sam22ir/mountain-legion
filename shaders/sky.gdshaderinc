// Vulkan works with real light; the old engine wants its colours the way a screen shows them. All sums here are done with
// real light: colours go through seen() when they come out of a picture and through shown() on their way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 seen(vec3 c) { return c * c; }
vec3 shown(vec3 c) { return sqrt(max(c, vec3(0.0))); }
#else
vec3 seen(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

// Shadows of clouds going over the valley. Worked out per corner, not per dot: it costs the phone almost nothing.
global uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;

// 0 by day, 1 in the middle of the night.
global uniform float night;

float cloud_shade(vec2 xz, float time) {
	float n = textureLod(cloud_map, xz * 0.0105 - time * vec2(0.017, 0.006), 0.0).r;
	return 1.0 - 0.38 * smoothstep(0.50, 0.70, n);
}

// The same as light: what is left under a cloud comes from the sky and is cooler.
vec3 cloud_light(vec2 xz, float time) {
	return mix(vec3(0.52, 0.58, 0.68), vec3(1.0), (cloud_shade(xz, time) - 0.62) / 0.38);
}

// What the sky adds to the shade: blue on whatever faces up, nothing on what faces down, which keeps the warm light off the earth
// (the flat ambient colour in Stage._light). A real sky picture did the same for a third of all the drawing time.
vec3 sky_fill(float up) {
	return mix(vec3(0.125, 0.190, 0.290), vec3(0.060, 0.100, 0.165), night) * (up * 0.5 + 0.5);
}

// What polished steel and still water show of it.
vec3 sky_mirror(float up) {
	return mix(1.0, 0.35, night) * mix(vec3(0.16, 0.13, 0.10), mix(vec3(0.62, 0.60, 0.55), vec3(0.20, 0.32, 0.52), clamp(up, 0.0, 1.0)), smoothstep(-0.12, 0.10, up));
}
