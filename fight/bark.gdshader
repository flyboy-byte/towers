shader_type spatial;
render_mode specular_schlick_ggx;

#include "res://tree.gdshaderinc"

uniform sampler2DArray bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float high = 12.0;

varying flat float layer;
varying float ao;
varying float pale;
varying float up;
varying float foot;
varying float cut;             // where its trunk ends, for whoever looks down into the wood

void vertex() {
	layer = floor(COLOR.b * 255.0 + 0.5);
	ao = COLOR.r;
	pale = COLOR.g;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	share = shadow_only ? 1.0 : weight_share(root, eye);
	foot = VERTEX.y;
	VERTEX = sway(VERTEX, root, high);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	gone = shadow_only ? 0.0 : aside(root, crown * length(MODEL_MATRIX[1].xyz), eye);
	cut = shadow_only ? 0.0 : opened(root, eye) * smoothstep(2.0, 4.0, place.y - root.y);
	if (gone >= 1.0) {
		VERTEX = vec3(0.0, -1e5, 0.0);
	}
}

void fragment() {
	if (!shadow_only && (hidden(FRAGCOORD.xy, -1.0) || fract(grain(FRAGCOORD.xy) + 0.61) < cut * 0.94)) {
		discard;
	}
	vec3 at = vec3(UV, layer);
	vec3 c = texture(bark, at).rgb;
	vec2 s = texture(rough_n, at).rg * 2.0 - 1.0;
	float tone = texture(rough_t, at).r;
	vec3 blot = texture(drift, place.xz * 0.21 + place.y * vec2(0.13, 0.09)).rgb;
	if (layer > 2.5) {             // a pine: grey at the foot, going red further up
		c = mix(c, vec3(dot(c, vec3(0.40, 0.45, 0.15))) * vec3(1.02, 0.98, 0.92), 0.62 - 0.34 * pale);
	}
	c = mix(c, c * vec3(1.22, 0.97, 0.78), pale * 0.6);
	// moss on the foot and on whatever lies level
	float moss = smoothstep(0.35, 0.75, blot.g + up * 0.35 + 0.28 * exp(-max(foot, 0.0) * 1.4) - 0.12) * (0.4 + 0.6 * tone);
	c = mix(c, vec3(0.050, 0.066, 0.018) * (0.6 + 0.8 * tone), moss * 0.62 * (1.0 - pale));
	c *= mix(0.55, 1.0, smoothstep(-0.1, 0.5, foot));
	NORMAL = normalize(NORMAL + (TANGENT * s.x + BINORMAL * s.y) * 1.15);
	ALBEDO = c * mix(0.7, 1.0, ao);
	AO = ao * (0.45 + 0.55 * tone);
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
}
