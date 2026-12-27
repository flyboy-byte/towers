// Reeds, flowers, nettles, brambles and ferns: plants from the page of pictures art/land/herbs.jpg, as Herbs sets them out.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, diffuse_burley, specular_schlick_ggx;

#include "res://sward.gdshaderinc"
#include "res://sun.gdshaderinc"

uniform sampler2D herbs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D herbs_r : filter_linear_mipmap_anisotropic, repeat_disable;            // slope, and plant or air

varying vec2 at;
varying vec3 way;
varying vec3 along;
varying float tone;
varying float t;
varying float red;
varying flat float keep;               // how much a picture gains as it shrinks, or thin things would melt away

const int DAISY = 4;                   // the kinds are numbered as in herbs.gd
const int DOCK = 9;
const int IVY = 14;

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;                   // which picture, how bright, its own chance, how far off it is seen
	int kind = int(luck.x + 0.5);
	vec3 foot = MODEL_MATRIX[3].xyz;
	float off = distance(CAMERA_POSITION_WORLD, foot);
	float grown = 1.0 - smoothstep(luck.w * (0.72 + 0.12 * luck.z), luck.w * (0.88 + 0.12 * luck.z), off);
	vec2 on = foot.zx / (wear_span.yx * 2.0) + 0.5;
	vec2 worn = textureLod(wear, on, 0.0).rg * step(max(abs(on.x - 0.5), abs(on.y - 0.5)), 0.499);
	vec2 spilt = spilt_at(foot.xz);
	red = smoothstep(0.2, 0.6, spilt.r) * 0.8;
	grown *= step(worn.g, 0.47) * (1.0 - smoothstep(0.25, 0.5, spilt.g));
	if (kind >= DAISY && kind <= DOCK) {           // what stands scattered over the pasture
		grown *= 1.0 - from_above(CAMERA_POSITION_WORLD, foot, off) * smoothstep(0.22, 0.34, luck.z);
	}
	if (grown > 0.01) {
		mat3 turned = mat3(MODEL_MATRIX);
		vec3 local = turned * VERTEX * mix(0.4, 1.0, grown);
		float laid = smoothstep(0.06, 0.40, worn.r + (luck.z - 0.5) * 0.12);
		t = clamp(VERTEX.y, 0.0, 1.0);
		if (kind == IVY) {
			vec2 p = foot.xz + local.xz;
			local.y += height_at(p) + 0.030 + 0.03 * luck.z - foot.y;
			t = 1.0;
		} else {
			local.xz *= 1.0 + laid * 0.35;
			local.xz += vec2(sin(luck.z * 40.0), cos(luck.z * 40.0)) * local.y * laid * 0.9;
			local.xz += breeze(foot.xz, luck.z) * pow(max(local.y, 0.0), 1.5) * 1.15;
			local.y *= 1.0 - 0.86 * laid;
		}
		at = (vec2(float(kind % 4), float(kind / 4)) + clamp(UV, 0.004, 0.996)) * 0.25;
		vec3 n = normalize(turned * NORMAL);
		way = (VIEW_MATRIX * vec4(normalize(mix(n, vec3(0.0, 1.0, 0.0), kind < 12 || kind == 15 ? 0.60 : 0.25)), 0.0)).xyz;
		along = (VIEW_MATRIX * vec4(normalize(turned * TANGENT), 0.0)).xyz;
		tone = luck.y * mix(1.0, 0.75, laid);
		keep = kind == 6 ? 0.05 : (kind == 12 || kind == 13 ? 0.10 : (kind >= 4 && kind <= 7 ? 0.16 : 0.30));
		VERTEX = (VIEW_MATRIX * vec4(foot + local, 1.0)).xyz;
	} else {
		VERTEX = vec3(0.0, 0.0, 9000.0);
	}
}

void fragment() {
	vec3 r = texture(herbs_r, at).rgb;
	float a = r.b * (1.0 + keep * clamp(textureQueryLod(herbs_r, at).x, 0.0, 5.0));
	if (a < 0.42) {
		discard;
	}
	vec3 c = texture(herbs, at).rgb * tone;
	c *= 1.0 - 0.58 * smoothstep(0.18, 0.55, min(c.r, c.b));       // white petals are no lamps
	c = mix(c, dot(c, vec3(0.4)) * vec3(1.15, 0.07, 0.05), red * (1.0 - 0.5 * t));
	ALBEDO = c;
	NORMAL = normalize(way + normalize(along) * (r.r * 2.0 - 1.0) * 0.7);
	ROUGHNESS = 0.68;
	SPECULAR = 0.14;
	BACKLIGHT = vec3(1.00, 1.05, 0.45) * (0.35 + 0.65 * t) * into_sun(VIEW, VIEW_MATRIX);
	AO = mix(0.42, 1.0, smoothstep(0.0, 0.40, t));
	AO_LIGHT_AFFECT = 0.4;
}
