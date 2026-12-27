// A photographed sky (art/land/sky.jpg). Its sun was put out, since a lamp shines in its place; `turn` brings the bright
// part of the sky round to the lamp.
shader_type sky;

uniform sampler2D photo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform float turn = 0.0;
uniform float light = 1.0;
// What the sky gives to things in the shade, and what a sunlit field throws up at them from below: a photograph's own
// numbers are flattened, so both are lifted here to a fourth or a fifth of what stands in the sun.
uniform float fill = 1.5;
uniform float bounce = 2.0;

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + turn, acos(EYEDIR.y) / PI);
	if (!AT_CUBEMAP_PASS && EYEDIR.y > 0.0) {
		// the photograph is coarser than the screen: fray the clouds' edges a little
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.25);
		vec2 a = textureLod(drift, p * 1.7, 0.0).rg - 0.5;
		vec2 b = textureLod(drift, p * 5.3 + 0.4, 0.0).gb - 0.5;
		uv += (a * 0.6 + b * 0.5) * vec2(0.0030, 0.0042);
	}
	vec3 c = textureLod(photo, uv, 0.0).rgb;
	COLOR = c / max(1.0 - c, vec3(0.05)) * light;
	if (AT_CUBEMAP_PASS) {
		COLOR *= mix(bounce, fill, smoothstep(-0.06, 0.06, EYEDIR.y));
	}
}
