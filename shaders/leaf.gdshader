shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "fade.gdshaderinc"
#include "sky.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 dry = vec3(1.0);
uniform float sway = 0.05;
uniform float cut = 0.42;
uniform bool fades = true;
uniform bool grass = false;
varying vec3 world;
varying float mixdry;
varying vec3 sunny;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = max(world.y - root.y, 0.0);
	sunny = cloud_light(root.xz, TIME);
	// The wind comes in waves that can be seen running through the grass.
	float front = sin(TIME * 0.9 + root.x * 0.16 + root.z * 0.07);
	float gust = 0.55 + 1.35 * front * front * step(0.0, front);
	float w = sin(TIME * 2.1 + world.x * 0.9 + world.z * 0.7) + 0.5 * sin(TIME * 3.7 + world.x * 2.3);
	vec3 push = vec3(w, 0.0, w * 0.6) * sway * gust * h;
	if (grass) {
		// Grass gives way under the hero.
		vec2 away = world.xz - hero_at.xz;
		float d = length(away);
		push.xz += normalize(away + 0.001) * smoothstep(0.9, 0.1, d) * h * 0.8;
	}
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	mixdry = fract(sin(dot(floor(root.xz * 3.0), vec2(12.99, 78.23))) * 43758.5);
}

void fragment() {
	// Thin leaves melt into blobs in the smaller copies, so a slightly bigger one is taken.
	vec4 t = texture(albedo_tex, UV, grass ? -1.6 : -0.8);
	if (t.a < cut) {
		discard;
	}
	if (fades && !IN_SHADOW_PASS && hides_hero(world, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) {
		discard;
	}
	vec3 base = grass ? vec3(dot(t.rgb, vec3(0.3, 0.59, 0.11))) : t.rgb;
	ALBEDO = base * mix(tint, dry, mixdry) * COLOR.rgb * sunny;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz + vec3(0.0, 0.3, 0.0)), 0.0)).xyz);
	BACKLIGHT = ALBEDO * 0.22;
}
