shader_type spatial;
render_mode cull_back;
#include "fade.gdshaderinc"
#include "sky.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile = 1.0;
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform float bump = 1.0;
uniform float dust = 0.18;
uniform bool fades = true;
varying vec3 world;
varying vec3 world_n;
varying vec3 sunny;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sunny = cloud_light(world.xz, TIME);
	world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	if (fades && !IN_SHADOW_PASS && hides_hero(world, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) {
		discard;
	}
	vec2 uv = UV * tile;
	vec3 c = texture(albedo_tex, uv).rgb * tint.rgb * COLOR.rgb;
	// Dust settles on whatever faces the sky.
	c = mix(c, vec3(0.46, 0.36, 0.24), dust * smoothstep(0.3, 1.0, world_n.y));
	ALBEDO = c * sunny;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = 0.25;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = bump;
}
