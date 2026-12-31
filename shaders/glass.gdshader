shader_type canvas_item;
// Two round openings side by side, as one sees through binoculars. Everything outside them is dark.
uniform vec2 size = vec2(1600.0, 720.0);
uniform float open : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float r = size.y * 0.52 * mix(0.55, 1.0, open);
	float side = min(size.y * 0.42, size.x * 0.25);
	float d = min(length(p - vec2(side, 0.0)), length(p + vec2(side, 0.0)));
	float dark = smoothstep(r - size.y * 0.055, r + size.y * 0.012, d);
	float soft = smoothstep(r * 0.55, r, d) * 0.34;
	COLOR = vec4(0.018, 0.020, 0.024, max(dark * 0.94, soft) * open);
}
