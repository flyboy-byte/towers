// Sparks off steel and embers off a fire: a streak as long as it flies while a shutter is open, never thinner than a pixel.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, skip_vertex_transform, fog_disabled, shadows_disabled;

uniform float now = 0.0;

varying vec2 at;
varying float thin;

void vertex() {
	// thrown by fx.gd: a transform with its speed, then how wide it is, how long it lasts and how fast it falls, then its own chance
	vec3 how = MODEL_MATRIX[1].xyz;
	float t = now - INSTANCE_CUSTOM.x;
	float age = how.y > 0.0 ? t / how.y : 1.0;
	if (age <= 0.0 || age >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 9000.0);
	} else {
		float slow = exp(-1.4 * t);
		vec3 fall = vec3(0.0, -how.z / 1.4, 0.0);
		vec3 v = MODEL_MATRIX[0].xyz * slow + fall * (1.0 - slow);
		vec3 p = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - slow) / 1.4 + fall * (t - (1.0 - slow) / 1.4);
		if (how.z < 0.0) {             // an ember dances on the hot air
			float a = MODEL_MATRIX[2].x;
			vec3 stray = vec3(sin(t * 6.1 + a), 0.0, cos(t * 5.3 + a * 1.7));
			p += stray * 0.16 * age + vec3(0.86, 0.0, 0.51) * 0.5 * t * age;
			v += stray.zyx * 0.9;
		}
		vec3 mid = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		vec3 along = (VIEW_MATRIX * vec4(v / 45.0, 0.0)).xyz;
		vec3 way = normalize(along + vec3(0.0, 1e-5, 0.0));
		vec3 over = cross(normalize(mid), way);
		float pixel = -mid.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float wide = max(how.x, pixel * 0.9);
		thin = min(how.x / (pixel * 0.9), 1.0);
		COLOR.rgb *= pow(1.0 - age, 1.3);
		at = UV * 2.0 - 1.0;
		VERTEX = mid + over / max(length(over), 0.01) * VERTEX.x * wide * 2.0 + along * VERTEX.y + way * VERTEX.y * wide * 2.0;
	}
}

void fragment() {
	float d = 1.0 - at.x * at.x;
	ALBEDO = COLOR.rgb;
	ALPHA = d * d * smoothstep(1.0, 0.6, abs(at.y)) * thin * COLOR.a;
}
