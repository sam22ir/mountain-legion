shader_type spatial;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D burnt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_n : hint_normal, filter_linear_mipmap, repeat_enable;
// r path, g grass, b burnt, a stones of the river bed
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D blotch : filter_linear_mipmap, repeat_enable;
uniform vec2 origin;
uniform vec2 extent;
varying vec3 world;
varying vec3 wn;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

vec3 grey(vec3 c, float k) {
	return mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), k);
}

void fragment() {
	vec4 s = texture(splat, (world.xz - origin) / extent);
	vec2 uv = world.xz;
	float big = texture(blotch, uv * 0.017).r;
	float mid = texture(blotch, uv * 0.11 + 0.3).r;
	vec3 dirt = grey(texture(dirt_tex, uv * 0.21).rgb, 0.30) * 0.92;
	vec3 grass = texture(grass_tex, uv * 0.26).rgb;
	grass = grey(grass, 0.55) * vec3(0.88, 0.80, 0.60);
	vec3 path = texture(path_tex, uv * 0.25).rgb;
	path = grey(path, 0.38) * vec3(1.06, 0.98, 0.88);
	vec3 burnt = texture(burnt_tex, uv * 0.2).rgb * 0.62;
	vec3 c = dirt * mix(0.82, 1.12, big);
	float g = smoothstep(0.35, 0.65, s.g + (mid - 0.5) * 0.7);
	c = mix(c, grass * mix(0.7, 1.1, mid), g * 0.88);
	// The river bed: pale washed stones.
	vec3 stone = texture(cliff_tex, uv * 0.33).rgb * vec3(1.0, 0.95, 0.88);
	c = mix(c, stone * 0.92, smoothstep(0.3, 0.7, s.a + (mid - 0.5) * 0.4) * 0.75);
	c = mix(c, path, smoothstep(0.25, 0.75, s.r + (mid - 0.5) * 0.45));
	c = mix(c, burnt, smoothstep(0.2, 0.85, s.b + (mid - 0.5) * 0.5));
	// Bare rock wherever it is too steep for soil; seen from the side, laid on from the side.
	vec3 n = normalize(wn);
	float steep = smoothstep(0.80, 0.66, n.y + (mid - 0.5) * 0.10);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	if (steep > 0.01) {
		vec3 r = texture(cliff_tex, world.zy * 0.14).rgb * w.x + texture(cliff_tex, uv * 0.14).rgb * w.y + texture(cliff_tex, world.xy * 0.14).rgb * w.z;
		float strata = texture(blotch, vec2(world.y * 0.13, big * 0.4)).r;
		c = mix(c, r * vec3(0.98, 0.86, 0.72) * mix(0.72, 1.08, strata), steep);
	}
	ALBEDO = c;
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
	vec3 dn = texture(dirt_n, uv * 0.21).rgb;
	vec3 cn = texture(cliff_n, uv * 0.14).rgb;
	NORMAL_MAP = mix(dn, cn, steep);
	NORMAL_MAP_DEPTH = 1.1;
	TANGENT = normalize((VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}
