shader_type spatial;
// People: woven cloth, the dark that gathers toward the ground, and a line of sky light round the edge that lifts them off the land.
#include "sky.gdshaderinc"
global uniform float fine;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float folds = 3.0;
uniform float depth = 0.55;
varying float low;

void vertex() {
	// Boots stand in the shade of the coat.
	low = mix(0.62, 1.0, smoothstep(0.0, 0.85, VERTEX.y));
}

void fragment() {
	vec3 c = seen(texture(albedo_tex, UV).rgb);
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = shown(c * low);
	NORMAL_MAP = texture(weave, UV * folds).rgb;
	// The upper left quarter of every picture is skin (tools/blender/build_characters.py): no weave there, and a little shine.
	float skin = step(UV.x, 0.5) * step(UV.y, 0.5);
	NORMAL_MAP_DEPTH = depth * (1.0 - skin);
	ROUGHNESS = mix(mix(0.62, 0.92, smoothstep(0.02, 0.16, g)), 0.58, skin);
	SPECULAR = 0.35;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// From above only: a rim of light under the chin would look like a lamp.
	float tall = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float up = clamp(tall * 0.6 + 0.6, 0.0, 1.0);
	EMISSION = ALBEDO * sky_fill(tall) + (vec3(0.34, 0.42, 0.52) * 0.55 + c * 0.7) * edge * up * 0.85 * fine;
}
