shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, cull_disabled;
// Thin cloud that passes between the eye and the ground.

global uniform float veil;
global uniform float night;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 middle;
uniform float strength = 0.10;
varying float seen;
varying vec2 at;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	at = o.xz * 0.05;
	seen = smoothstep(27.0, 15.0, distance(o.xz, middle.xz));
}

void fragment() {
	float n = texture(noise, UV * vec2(0.42, 0.26) + at * 0.35 + TIME * 0.004).r;
	vec2 c = UV * 2.0 - 1.0;
	float round_off = smoothstep(1.0, 0.25, length(c));
	ALBEDO = mix(vec3(0.84, 0.84, 0.82), vec3(0.10, 0.14, 0.21), night);
	ALPHA = veil * strength * seen * round_off * smoothstep(0.38, 0.72, n);
}
