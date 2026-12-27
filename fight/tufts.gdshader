// Grass further off: tufts photographed blade by blade, on two crossed cards.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, diffuse_burley, specular_schlick_ggx;

#include "res://sward.gdshaderinc"
#include "res://sun.gdshaderinc"

uniform sampler2D tufts : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tufts_r : filter_linear_mipmap, repeat_disable;             // slope, and grass or air
uniform float size = 0.62;

varying vec3 tone;
varying vec3 way;
varying vec3 along;
varying float t;
varying vec2 at;
varying float above;

// low grass, rank grass, grass gone to seed, herbs: how much of its square each fills
const float HIGH[4] = float[4](0.47, 0.92, 0.86, 0.36);

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;
	Tuft o = tuft_at(MODEL_MATRIX[3].xz, luck, CAMERA_POSITION_WORLD, -INV_VIEW_MATRIX[2].xz);
	t = 0.0;
	at = vec2(0.0);
	above = 0.0;
	if (o.grown > 0.01) {
		int kind = o.dry + (luck.w - 0.5) * 0.7 > 0.55 ? 2 : (o.clump > 0.25 + luck.w * 0.6 ? 1 : (luck.w < 0.10 ? 3 : 0));
		float high = HIGH[kind];
		// a picture of rank grass is already tall
		vec3 local = VERTEX * vec3(0.85, high * 0.8, 0.85) * size * (0.7 + 0.5 * luck.y) * (kind == 0 ? mix(0.8, 1.15, o.lush) : kind == 1 ? 0.55 + 0.35 * o.clump : 0.72);
		t = VERTEX.y * high;
		mat3 turned = mat3(MODEL_MATRIX);
		// from above a card is a line and two crossed ones an X: there each leans back to face the eye, taller and narrower,
		// and one that still shows its edge lies down
		vec3 to = o.foot - CAMERA_POSITION_WORLD;
		float steep = clamp(-to.y / max(length(to.xz), 0.1), 0.0, 1.3);
		vec2 off = normalize(to.xz + 0.0001);
		float faces = abs(dot(normalize((turned * NORMAL).xz + 0.0001), off));
		above = smoothstep(0.22, 0.60, steep);
		local *= 1.0 + (luck.x - 0.5) * 0.9 * above;
		local.xz *= 1.0 - 0.36 * above;
		local.y *= mix(1.0, smoothstep(0.35, 0.75, faces) * (kind == 0 || kind == 3 ? 1.25 : 1.0), above);
		local = turned * local * o.grown;
		local.xz += off * local.y * steep;
		local.xz += breeze(o.foot.xz, luck.w) * t * t * 1.4 * o.tall;
		at = (vec2(float(kind % 2), float(kind / 2)) + vec2(UV.x, 1.0 - VERTEX.y * high)) * 0.5;
		tone = green_at(o, 0.0, luck.z) / mix(vec3(0.085, 0.120, 0.034), vec3(0.185, 0.160, 0.075), kind == 2 ? 1.0 : 0.0);
		tone = mix(vec3(dot(tone, vec3(0.3333))), tone, kind == 2 ? 0.75 : 0.9);
		way = (VIEW_MATRIX * vec4(normalize(mix(turned * NORMAL, vec3(0.0, 1.0, 0.0), 0.72)), 0.0)).xyz;
		along = (VIEW_MATRIX * vec4(turned * TANGENT, 0.0)).xyz;
		VERTEX = (VIEW_MATRIX * vec4(o.foot + local - vec3(0.0, 0.015, 0.0), 1.0)).xyz;
	} else {
		VERTEX = vec3(0.0, 0.0, 9000.0);
	}
}

void fragment() {
	vec3 r = texture(tufts_r, at).rgb;
	float a = r.b * (1.0 + 0.30 * clamp(textureQueryLod(tufts_r, at).x, 0.0, 5.0));
	a -= above * smoothstep(0.30, 0.0, t) * (0.30 + 0.45 * fract(at.x * 57.0 + at.y * 3.0));       // no straight edge where it meets the ground
	if (a < 0.40) {
		discard;
	}
	vec3 c = texture(tufts, at).rgb * tone;
	float far = smoothstep(18.0, 55.0, length(VERTEX));                  // there a tuft is part of the turf
	ALBEDO = c * mix(mix(mix(0.80, 1.15, t), mix(0.64, 0.88, t), above), 0.88, far * 0.7);     // and no lighter than what lies between
	NORMAL = normalize(way + normalize(along) * (r.r * 2.0 - 1.0) * 0.6);
	ROUGHNESS = 0.75;
	SPECULAR = 0.18;
	BACKLIGHT = vec3(1.20, 1.30, 0.40) * (0.25 + 0.75 * t) * (1.0 - 0.9 * above) * into_sun(VIEW, VIEW_MATRIX);
	AO = mix(mix(0.45, 1.0, max(above * 0.8, far)), 1.0, smoothstep(0.0, 0.35, t));
	AO_LIGHT_AFFECT = 0.4;
}
