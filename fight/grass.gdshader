// Grass close by, blade by blade.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, diffuse_burley, specular_schlick_ggx;

#include "res://sward.gdshaderinc"
#include "res://sun.gdshaderinc"

varying vec3 tone;
varying vec3 way;
varying float t;

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;
	Tuft o = tuft_at(MODEL_MATRIX[3].xz, luck, CAMERA_POSITION_WORLD, -INV_VIEW_MATRIX[2].xz);
	t = UV.y;
	if (o.grown > 0.01) {
		mat3 turned = mat3(MODEL_MATRIX);
		vec3 local = turned * VERTEX;
		local.y *= o.tall;
		local *= o.grown;
		local.xz += breeze(o.foot.xz, luck.w) * t * t * o.tall;
		// never thinner than a fair share of a pixel
		float pixel = o.off * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		vec3 side = turned * CUSTOM0.xyz;
		local += side / max(length(side), 0.0001) * UV.x * max(length(side) * mix(0.8, 1.15, luck.w), pixel * 0.42 * (1.0 - t * 0.7));
		tone = green_at(o, (UV2.x - 0.5) * 0.5 + step(0.93, UV2.y) * 0.7, luck.z);
		way = (VIEW_MATRIX * vec4(normalize(mix(turned * NORMAL, vec3(0.0, 1.0, 0.0), 0.62)), 0.0)).xyz;
		VERTEX = (VIEW_MATRIX * vec4(o.foot + local - vec3(0.0, 0.012, 0.0), 1.0)).xyz;
	} else {
		VERTEX = vec3(0.0, 0.0, 9000.0);
	}
}

void fragment() {
	ALBEDO = tone * mix(0.55, 1.45, t);
	NORMAL = normalize(way);
	ROUGHNESS = 0.72;
	SPECULAR = 0.22;
	BACKLIGHT = vec3(1.20, 1.30, 0.40) * t * into_sun(VIEW, VIEW_MATRIX);
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.7, t));
	AO_LIGHT_AFFECT = 0.45;
}
