// A tree far off: a picture turned to the lens, taken from the side the lens is on. art/make/bake_far.gd took them from
// eight sides at two heights; between two of them, every other point comes from the one and the rest from the other.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, specular_disabled, shadows_disabled;

#include "res://tree.gdshaderinc"

uniform sampler2DArray look : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray shape_n : filter_linear_mipmap, repeat_disable;      // which way it faces: right and up
uniform sampler2DArray shape_t : filter_linear_mipmap, repeat_disable;      // tree or air

varying flat float layer;
varying flat vec3 side;        // which picture round the tree, how far to the next, how far to the higher row
varying flat vec3 tint;        // and what the grey of the twigs took away from the leaves' green in the picture
varying flat vec3 right;
varying flat vec3 over;
varying float tall;             // how high above its foot
varying flat float cut;              // looked down on: how much of it is open here
varying float clump;            // how light this bit of the crown is beside what is round it
varying float bole;             // trunk and boughs, not leaves

void vertex() {
	layer = INSTANCE_CUSTOM.x;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	share = weight_share(root, eye);
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 mid = root + vec3(0.0, INSTANCE_CUSTOM.z * size, 0.0);
	vec3 to = normalize(eye - mid);
	right = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	over = cross(to, right);
	vec3 p = mid + (right * VERTEX.x + over * VERTEX.y) * INSTANCE_CUSTOM.y * size;
	place = p;
	vec3 l = normalize(transpose(mat3(MODEL_MATRIX)) * to);
	float round = fract(atan(l.x, l.z) / TAU) * 8.0;
	side = vec3(floor(round), smoothstep(0.25, 0.75, fract(round)), smoothstep(0.16, 0.58, asin(clamp(l.y, -1.0, 1.0))));
	bool needles = layer >= 7.0 && layer <= 12.0;
	tint = own_green(root, 0.5, needles) * (needles ? vec3(1.35, 1.38, 1.20) : vec3(1.0, 1.02, 0.75));
	gone = aside(root, vec2(INSTANCE_CUSTOM.z * 2.0, INSTANCE_CUSTOM.w) * size, eye);
	tall = p.y - root.y;
	cut = opened(root, eye);
	VERTEX = (VIEW_MATRIX * vec4(share == 0.0 || gone >= 1.0 ? vec3(0.0, -1e5, 0.0) : p, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(to, 0.0)).xyz;
}

void fragment() {
	if (hidden(FRAGCOORD.xy, -1.0)) {
		discard;
	}
	float g = grain(FRAGCOORD.xy + 23.0);
	float col = mod(side.x + step(g, side.y), 8.0);
	float row = step(fract(g + 0.5), side.z);
	vec3 at = vec3((vec2(col, row) + UV) / vec2(8.0, 2.0), layer);
	// neighbouring points may come from different pictures, so how fine a copy to read is worked out beforehand
	vec2 gx = dFdx(UV) / vec2(8.0, 2.0);
	vec2 gy = dFdy(UV) / vec2(8.0, 2.0);
	vec2 page = vec2(textureSize(shape_t, 0).xy);
	float level = 0.5 * log2(max(dot(gx * page, gx * page), dot(gy * page, gy * page)));
	float a = textureGrad(shape_t, at, gx, gy).r * (1.0 + 0.22 * clamp(level, 0.0, 4.0));
	if (a < 0.45) {
		discard;
	}
	vec2 s = textureGrad(shape_n, at, gx, gy).rg * 2.0 - 1.0;
	vec3 n = right * s.x + over * s.y + cross(right, over) * sqrt(max(1.0 - dot(s, s), 0.02));
	vec3 c = textureGrad(look, at, gx, gy).rgb;
	// trunks are redder than any leaf, and stand in the shade of their own crowns
	float wood = smoothstep(0.92, 1.0, c.r / max(c.g, 0.004));
	if (fract(grain(FRAGCOORD.xy) + 0.61) < cut * smoothstep(0.6, 1.4, tall) * mix(0.97, 0.35, wood * (1.0 - smoothstep(2.5, 5.0, tall)))) {
		discard;
	}
	const vec3 EYE = vec3(0.30, 0.59, 0.11);
	clump = dot(c, EYE) / max(dot(textureLod(look, at, 4.0).rgb, EYE), 0.004);
	if (layer >= 7.0 && layer <= 12.0) {
		clump = mix(1.0, clump, 0.4);      // needles let the sun in further than leaves do
	}
	bole = wood;
	// a fir hides its trunk better than its picture shows
	c = mix(c * tint, mix(c, vec3(dot(c, EYE)), 0.35) * (layer >= 10.0 && layer <= 12.0 ? 0.30 : 0.62), wood);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.0;                // or the sky would lie on it like a blue haze
	AO = mix(0.62, 1.0, smoothstep(0.5, 1.6, clump));
	AO_LIGHT_AFFECT = 0.25;
}

// a crown is a cloud of leaves that shade each other: even where it faces the sun about half of those one sees are in the
// shade, and those that hang furthest out catch the light; a leaf lit from behind shines through
void light() {
	float to = dot(NORMAL, LIGHT);
	float sunny = smoothstep(-0.25, 0.35, (clump - 1.0) * 0.6 + to * 0.16 - 0.10);
	vec3 leaf = max(to, 0.0) * 0.42 + vec3(0.44, 0.54, 0.20);
	vec3 trunk = vec3(clamp(to, 0.0, 1.0));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * mix(sunny * leaf, trunk, bole);
}
