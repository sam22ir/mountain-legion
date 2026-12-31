shader_type spatial;
render_mode specular_schlick_ggx;
#include "sky.gdshaderinc"
// Made from ground.gdshader for the open land: the same ground, but its shape comes out of one picture of heights, so a flat
// sheet of 32 by 32 metres serves everywhere; streets are paved where the valley is burnt, and the sea has sand.
// Photographs of ground, no more than three or four of them at one spot. Their pebbles are already lit by the valley's own sun (tools/blender/fetch_ground.py),
// their alpha says how high each dot stands, and where two meet the higher one shows.
uniform sampler2D soil_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stones_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D meadow_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D needles_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D red_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D straw_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bed_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform highp sampler2D high : filter_nearest, repeat_disable;
uniform sampler2D pave_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap, repeat_enable;
// r path, g grass, b paved, a stones of the river bed
uniform sampler2D splat : filter_linear, repeat_disable;
// r how much sky reaches this spot, g wet, b pressed by wheels and feet
uniform sampler2D detail : filter_linear_mipmap, repeat_disable;
// What kind of land it is: r needles under pines, g red earth, b dead grass, a sand
uniform sampler2D kinds : filter_linear, repeat_disable;
uniform sampler2D blotch : filter_linear_mipmap, repeat_enable;
uniform vec2 origin;
uniform vec2 extent;
varying vec3 world;
varying vec3 wn;
varying vec3 sunny;
varying float spots;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ivec2 i = ivec2(round(world.xz - origin));
	ivec2 most = textureSize(high, 0) - 1;
	VERTEX.y = texelFetch(high, clamp(i, ivec2(0), most), 0).r;
	world.y = VERTEX.y;
	float l = texelFetch(high, clamp(i - ivec2(1, 0), ivec2(0), most), 0).r;
	float r = texelFetch(high, clamp(i + ivec2(1, 0), ivec2(0), most), 0).r;
	float u = texelFetch(high, clamp(i - ivec2(0, 1), ivec2(0), most), 0).r;
	float d = texelFetch(high, clamp(i + ivec2(0, 1), ivec2(0), most), 0).r;
	NORMAL = normalize(vec3(l - r, 2.0, u - d));
	wn = NORMAL;
	sunny = cloud_light(world.xz, TIME);
	// Wide patches change so slowly that one look per corner is enough. The smaller ones are read for every dot below:
	// told only from corner to corner they had square edges.
	spots = textureLod(blotch, world.xz * 0.0125, 2.0).r;
}

void fragment() {
	vec2 at = (world.xz - origin) / extent;
	vec4 s = texture(splat, at);
	vec3 d = texture(detail, at).rgb;
	vec2 uv = world.xz;
	float big = spots;
	float mid = texture(blotch, mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * world.xz * 0.047 + 0.3).r;
	vec4 land = texture(kinds, at);
	// A layer that does not show here is not read: this covers the whole screen, every frame.
	float dry = smoothstep(0.40, 0.60, land.g + (mid - 0.5) * 0.45);
	vec4 c = vec4(0.0);
	if (dry < 0.99) {
		c = texture(soil_tex, uv * 0.24);
		c.rgb = seen(c.rgb);
		// The heights of this photograph rise and fall once in its four metres: told in full, everything laid over it repeats in rows.
		c.a = mix(0.5, c.a, 0.3);
	}
	if (dry > 0.01) {
		vec4 t = texture(red_tex, uv.yx * 0.19);
		t.rgb = seen(t.rgb) * mix(vec3(1.06, 0.98, 0.90), vec3(0.94, 1.0, 1.02), big);
		c = mix(c, t, dry);
	}
	vec3 n = normalize(wn);
	// Stones: in patches of their own, and everywhere under a rock face.
	float k = (smoothstep(0.50, 0.62, big + (mid - 0.5) * 0.45) + smoothstep(0.93, 0.80, n.y) * 0.8) * (1.0 - s.r) * (1.0 - land.a);
	if (k > 0.01) {
		vec4 t = texture(stones_tex, uv.yx * 0.17);
		t.rgb = seen(t.rgb) * mix(vec3(1.0), vec3(1.16, 0.98, 0.82), land.g);
		c = mix(c, t, smoothstep(0.35, 0.65, k + (t.a - c.a) * 0.5));
	}
	k = s.g + (mid - 0.5) * 0.75;
	if (k > 0.30) {
		vec4 t = texture(meadow_tex, uv * 0.23);
		t.rgb = seen(t.rgb) * mix(vec3(1.16, 1.02, 0.78), vec3(0.82, 1.0, 0.86), smoothstep(0.35, 0.65, big + (s.g - 0.6) * 0.6));
		c = mix(c, t, smoothstep(0.42, 0.62, k + (t.a - c.a) * 0.30) * 0.97);
	}
	k = land.b + (big - 0.5) * 0.9 - (mid - 0.5) * 0.45;
	if (k > 0.36) {
		vec4 t = texture(straw_tex, uv * 0.21);
		t.rgb = seen(t.rgb);
		c = mix(c, t, smoothstep(0.42, 0.70, k + (t.a - c.a) * 0.30) * 0.92);
	}
	k = land.r + (mid - 0.5) * 0.65;
	if (k > 0.25) {
		vec4 t = texture(needles_tex, uv.yx * 0.22);
		t.rgb = seen(t.rgb) * mix(1.75, 1.35, big);
		c = mix(c, t, smoothstep(0.34, 0.66, k + (t.a - c.a) * 0.30) * 0.95);
	}
	k = s.a + (mid - 0.5) * 0.3;
	if (k > 0.2 && land.a < 0.95) {
		vec4 t = texture(bed_tex, uv * 0.31);
		t.rgb = seen(t.rgb);
		c = mix(c, t, smoothstep(0.36, 0.56, k + (t.a - 0.5) * 0.30));
	}
	k = land.a + (mid - 0.5) * 0.6;
	if (k > 0.25) {
		vec4 t = texture(sand_tex, uv * 0.20);
		// Wind has laid it in small waves.
		float wave = sin(world.x * 1.1 + world.z * 7.5 + mid * 9.0);
		t.rgb = seen(t.rgb) * (1.0 + 0.07 * wave) * mix(vec3(0.94, 0.95, 0.96), vec3(1.08, 1.03, 0.94), big);
		c = mix(c, t, smoothstep(0.34, 0.60, k + (t.a - c.a) * 0.2));
	}
	k = s.r + (mid - 0.5) * 0.30;
	if (k > 0.15) {
		vec4 t = texture(path_tex, uv * 0.27);
		t.rgb = seen(t.rgb);
		// Fewer stones lie in the middle of the way than at its edge.
		t.rgb = mix(t.rgb, vec3(0.232, 0.186, 0.145), (0.18 + 0.42 * mid) * smoothstep(0.55, 1.0, s.r));
		t.rgb *= mix(vec3(0.90, 0.93, 0.98), vec3(1.10, 1.02, 0.90), mid);
		c = mix(c, t, smoothstep(0.34, 0.60, k + (t.a - c.a) * 0.25));
	}
	if (s.b > 0.05) {
		vec4 t = texture(pave_tex, uv * 0.30);
		t.rgb = seen(t.rgb) * mix(0.80, 1.12, mid);
		// Dirt has blown over the stones here and there.
		float over = smoothstep(0.62, 0.80, big + mid * 0.45 - t.a * 0.25);
		c = mix(c, t, smoothstep(0.35, 0.65, s.b + (t.a - 0.5) * 0.35) * (1.0 - over * 0.75));
	}
	// Bare rock wherever it is too steep for soil; seen from the side, laid on from the side.
	float steep = smoothstep(0.80, 0.68, n.y + (mid - 0.5) * 0.12 + (c.a - 0.5) * 0.06);
	if (steep > 0.01) {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		// Twice, coarse and fine: one alone is a blur from close by.
		vec2 side = mix(world.zy, world.xy, step(w.x, w.z));
		vec3 r = mix(texture(cliff_tex, side * 0.13).rgb, texture(cliff_tex, uv * 0.13).rgb, w.y) * 1.7;
		r *= mix(texture(cliff_tex, side * 0.41 + 0.37).rgb, texture(cliff_tex, uv * 0.41).rgb, w.y) + 0.12;
		// Beds of stone, one above the other: lighter and darker, with a crack here and there.
		float line = world.y * 1.15 + mid * 2.6 + big * 2.2 + r.g * 0.9;
		float bed = abs(fract(line) - 0.5) * 2.0;
		r *= mix(mix(0.62, 0.95, smoothstep(0.35, 0.65, mid)), 1.0, smoothstep(0.0, 0.22, bed)) * (0.72 + 0.34 * fract(floor(line) * 0.618));
		c.rgb = mix(c.rgb, seen(r) * mix(vec3(0.62, 0.62, 0.61), vec3(0.76, 0.60, 0.46), land.g), steep);
	}
	// Wide patches of warmer and cooler land.
	c.rgb *= mix(vec3(0.86, 0.90, 0.94), vec3(1.14, 1.07, 0.98), smoothstep(0.3, 0.7, big * 0.6 + mid * 0.4));
	// Wheels and boots press the stones into dark smooth earth.
	c.rgb = mix(c.rgb, vec3(0.262, 0.208, 0.150) * (0.70 + 0.45 * c.a) * mix(0.85, 1.12, mid), smoothstep(0.0, 0.75, d.b) * 0.80);
	c.rgb *= 1.0 - 0.64 * d.b * smoothstep(0.7, 1.0, s.r);
	c.rgb *= 1.0 - 0.60 * d.g;
	c.rgb *= mix(vec3(0.20, 0.21, 0.25), vec3(1.0), d.r);
	ALBEDO = shown(c.rgb * sunny);
	EMISSION = ALBEDO * sky_fill(n.y) * d.r + vec3(0.10, 0.13, 0.17) * d.g * d.g * 0.35;
	ROUGHNESS = mix(0.95, 0.32, d.g * d.g);
	SPECULAR = mix(0.12, 0.5, d.g);
}
