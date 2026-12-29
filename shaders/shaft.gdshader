shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Low sun coming through the crowns of the pines. The strip always turns its flat side to the eye.
#include "sky.gdshaderinc"

uniform vec3 toward_sun = vec3(0.0, 1.0, 0.0);
varying float light;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - o);
	vec3 side = normalize(cross(toward_sun, view));
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 w = o + side * (UV.x - 0.5) * 1.5 * size * (0.7 + 0.5 * (1.0 - UV.y)) + toward_sun * (1.0 - UV.y) * 8.5 * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	light = (cloud_shade(o.xz, TIME) - 0.50) * (0.75 + 0.25 * sin(TIME * 0.6 + o.x * 1.7));
}

void fragment() {
	float x = 1.0 - abs(UV.x * 2.0 - 1.0);
	float y = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.72, UV.y);
	ALBEDO = vec3(1.0, 0.80, 0.50) * x * x * y * light * 0.85;
}
