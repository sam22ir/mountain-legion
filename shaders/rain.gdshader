shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "sky.gdshaderinc"

// A streak that is thin at both ends; at night only a little of it shows.
void fragment() {
	float a = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.65, UV.y);
	ALBEDO = shown(mix(vec3(0.62, 0.68, 0.74), vec3(0.16, 0.20, 0.27), night));
	ALPHA = a * mix(0.42, 0.30, night);
}
