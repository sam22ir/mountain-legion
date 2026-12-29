shader_type spatial;
render_mode cull_disabled, world_vertex_coords, skip_vertex_transform;
// Grass made of real blades. No picture and no holes, only corners with their own colour: the cheapest thing on the screen.
#include "sky.gdshaderinc"

global uniform vec3 hero_at;
uniform float sway = 0.14;
uniform vec3 tint = vec3(1.0);
uniform vec3 dry = vec3(1.25, 1.02, 0.62);
varying vec3 paint;
varying vec3 up_;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(world.y - root.y, 0.0);
	// The wind comes in waves that can be seen running through the grass.
	float front = sin(TIME * 0.9 + root.x * 0.16 + root.z * 0.07);
	float gust = 0.55 + 1.35 * front * front * step(0.0, front);
	float w = sin(TIME * 2.1 + world.x * 0.9 + world.z * 0.7) + 0.5 * sin(TIME * 3.7 + world.x * 2.3);
	vec3 push = vec3(w, 0.0, w * 0.6) * sway * gust * h;
	// Grass gives way under the hero.
	vec2 away = world.xz - hero_at.xz;
	float d = length(away);
	push.xz += normalize(away + 0.001) * smoothstep(0.9, 0.1, d) * h * 0.8;
	push.y -= smoothstep(0.7, 0.1, d) * h * 0.5;
	world += push;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	// Lit like the ground it grows on, a little rounder: single blades turned every way would only flicker.
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(away.x * 0.0 + (world.x - root.x) * 0.8, 1.0, (world.z - root.z) * 0.8)), 0.0)).xyz);
	up_ = NORMAL;
	// Whole patches are greener or drier than others.
	float patch_ = textureLod(cloud_map, root.xz * 0.031, 0.0).r;
	float one = fract(sin(dot(floor(root.xz * 7.0), vec2(12.99, 78.23))) * 43758.5);
	vec3 c = COLOR.rgb * 1.45 * mix(tint, dry, clamp((patch_ - 0.32) * 1.7 + (one - 0.5) * 0.5, 0.0, 1.0));
	// The wave lightens the blades it bends.
	c *= 1.0 + 0.16 * (gust - 0.9);
	paint = c * cloud_light(root.xz, TIME);
}

void fragment() {
	// Both sides of a blade are lit alike.
	NORMAL = normalize(up_);
	ALBEDO = shown(paint);
	ROUGHNESS = 0.85;
	EMISSION = ALBEDO * sky_fill(1.0);
	SPECULAR = 0.15;
}
