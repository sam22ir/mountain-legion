shader_type canvas_item;
// The sheet of the open land. TEXTURE is what everybody knows; what he has seen himself is inked in. Danger is hatched in red.

uniform sampler2D inked : filter_linear_mipmap;
uniform sampler2D known : filter_linear;
uniform sampler2D danger : filter_linear;
uniform float hatch = 0.0;

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float k = texture(known, UV).r + sin(UV.x * 410.0) * sin(UV.y * 370.0) * 0.07;
	c = mix(c, texture(inked, UV).rgb, smoothstep(0.30, 0.66, k));
	if (hatch > 0.0) {
		float d = texture(danger, UV).r;
		float s = abs(fract((UV.x + UV.y) * 116.0) - 0.5) * 2.0;
		float wide = 0.10 + 0.52 * d;
		float line = smoothstep(1.0 - wide - 0.07, 1.0 - wide + 0.07, s) * smoothstep(0.06, 0.16, d);
		c = mix(c, vec3(0.80, 0.17, 0.10), (line * 0.60 + 0.12 * d) * hatch);
	}
	COLOR = vec4(c, COLOR.a);
}
