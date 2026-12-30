shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "fade.gdshaderinc"
#include "sky.gdshaderinc"
// Palm leaves: real blades, seen from both sides, light coming through them.
uniform vec3 tint : source_color = vec3(0.30, 0.34, 0.17);
varying vec3 world;
varying vec3 sunny;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float out_ = length(VERTEX.xz);
	VERTEX.y += sin(TIME * 1.7 + world.x * 0.9 + world.z * 0.6 + out_) * 0.035 * out_;
	sunny = cloud_light(world.xz, TIME);
	NORMAL = normalize(NORMAL * sign(NORMAL.y + 0.0001) + vec3(0.0, 0.6, 0.0));
}

void fragment() {
	if (!IN_SHADOW_PASS && hides_hero(world, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = shown(seen(tint) * COLOR.rgb * sunny);
	ROUGHNESS = 0.8;
	EMISSION = ALBEDO * (sky_fill(1.0) + vec3(0.05, 0.06, 0.015) * (1.0 - night));
}
