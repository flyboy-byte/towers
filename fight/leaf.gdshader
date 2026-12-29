shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// twigs of real leaves on bent strips; trees.py hung them

#include "res://tree.gdshaderinc"

uniform sampler2DArray leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray shape_n : filter_linear_mipmap_anisotropic, repeat_disable;     // slope
uniform sampler2DArray shape_t : filter_linear_mipmap_anisotropic, repeat_disable;     // leaf or air
const float THIN = 0.95;
uniform float high = 12.0;

varying flat float layer;
varying float ao;
varying flat vec3 tint;
varying flat float chance;

void vertex() {
	layer = floor(COLOR.a * 255.0 + 0.5);
	chance = fract(COLOR.b * 37.3 + layer * 0.17);
	ao = COLOR.r;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	share = shadow_only ? 1.0 : weight_share(root, eye);
	vec3 v = sway(VERTEX, root, high);
	float flutter = COLOR.g * COLOR.g * wind;
	float ph = COLOR.b * 40.0 + root.x;
	v += vec3(sin(TIME * 2.7 + ph), sin(TIME * 3.4 + ph * 1.7) * 0.7, cos(TIME * 2.2 + ph)) * flutter * 0.035;
	if (shadow_only) {
		// what casts the shade is moved down the sun's rays: the shade falls where it did, but the outer leaves are in the sun
		v -= transpose(mat3(MODEL_MATRIX)) * TO_SUN * (0.8 / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz));
	}
	VERTEX = v;
	place = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	gone = shadow_only ? 0.0 : aside(root, crown * length(MODEL_MATRIX[1].xyz), eye);
	if (!shadow_only) {
		gone = max(gone, opened(root, eye) * THIN * smoothstep(0.5, 1.1, place.y - root.y));
	}
	if (gone >= 1.0) {
		VERTEX = vec3(0.0, -1e5, 0.0);
	}
	tint = own_green(root, COLOR.b, layer == 5.0 || layer == 6.0 || layer == 12.0 || layer == 13.0);
}

void fragment() {
	vec3 at = vec3(UV, layer);
	float a = texture(shape_t, at, -1.0).r;
	float level = textureQueryLod(shape_t, UV).x;
	vec2 s = texture(shape_n, at, -1.0).rg * 2.0 - 1.0;
	// as the picture shrinks leaves would run together into one lump, so those that lean one way are left out; needles are
	// so thin that they would fade away, and are drawn stronger instead
	a *= 1.0 + clamp(level - 1.0, 0.0, 5.0) * (layer == 6.0 ? 0.16 : layer == 5.0 ? 0.05 : 0.10);
	if (layer < 5.0) {
		a -= clamp(level - 0.8, 0.0, 1.5) * max(s.x * 0.8 + s.y * 0.6, 0.0) * 0.9;
	}
	if (a < 0.45 || !shadow_only && hidden(FRAGCOORD.xy, chance)) {
		discard;
	}
	vec3 c = texture(leaves, at).rgb * tint;
	vec3 n = normalize(NORMAL);
	NORMAL = normalize(n + (TANGENT * s.x + BINORMAL * s.y) * 0.55);
	ALBEDO = c * mix(0.75, 1.05, ao);
	AO = mix(0.35, 1.0, ao);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = 0.68;
	SPECULAR = 0.20 * ao * ao;                     // deep in a crown there is no sky left to shine on it
	BACKLIGHT = vec3(0.42, 0.58, 0.16) * (0.3 + 0.7 * ao);        // a leaf lets through about what it throws back
}
