// Scanned stones. Moss lies where rain and dirt can settle, and soil clings to the foot.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://gore.gdshaderinc"

uniform sampler2DArray look : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shape_n : filter_linear_mipmap_anisotropic, repeat_enable;     // slope
uniform sampler2DArray shape_t : filter_linear_mipmap_anisotropic, repeat_enable;     // how open to the sky
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;

varying flat vec4 own;        // which stone, height of the ground under it, how mossy, tone
varying vec3 at;
varying vec3 up;

void vertex() {
	own = INSTANCE_CUSTOM;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 uv = vec3(UV, own.x);
	vec3 c = texture(look, uv).rgb;
	vec2 s = texture(shape_n, uv).rg * 2.0 - 1.0;
	float open = texture(shape_t, uv).r;
	vec3 blot = texture(drift, at.xz * 0.31 + at.y * vec2(0.17, 0.11)).rgb;
	vec3 fine = texture(drift, at.xz * 1.9 + at.y * vec2(0.9, 0.6)).rgb;
	c = mix(vec3(dot(c, vec3(0.333))), c, 1.5) * mix(vec3(0.33, 0.32, 0.29), vec3(0.44, 0.41, 0.35), own.w) * (0.75 + 0.5 * blot.r);
	c = mix(c, vec3(0.30, 0.30, 0.24), smoothstep(0.70, 0.80, fine.g + (blot.b - 0.5) * 0.4) * 0.45);       // lichen
	float moss = smoothstep(0.52, 0.86, up.y * 0.45 + blot.g * 0.55 + (fine.r - 0.5) * 0.45 + (own.z - 0.5) * 0.7);
	c = mix(c, vec3(0.055, 0.072, 0.022) * (0.55 + 0.9 * fine.b), moss * 0.85);
	float foot = smoothstep(0.16, 0.0, at.y - own.y + (fine.r - 0.5) * 0.12);
	c = mix(c, vec3(0.060, 0.049, 0.032), foot * 0.75);
	vec2 spilt = spilt_at(at.xz) * smoothstep(-0.1, 0.5, up.y);
	c = mix(c, c * vec3(0.32, 0.045, 0.034) + vec3(0.010, 0.0004, 0.0003), smoothstep(0.22, 0.40, spilt.r + (fine.r - 0.5) * 0.6 * step(0.01, spilt.r)) * 0.9);
	c = mix(c, CHAR, smoothstep(0.2, 0.7, spilt.g) * 0.85);
	ALBEDO = c;
	NORMAL = normalize(NORMAL + (TANGENT * s.x + BINORMAL * s.y) * mix(1.1, 0.5, moss));
	ROUGHNESS = mix(0.84, 0.97, moss);
	SPECULAR = mix(0.35, 0.12, moss);
	AO = mix(0.55, 1.0, open) * mix(1.0, 0.55, foot);
	AO_LIGHT_AFFECT = 0.3;
}
