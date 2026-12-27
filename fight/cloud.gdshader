// Dust, smoke and the mist of blood: a card that always faces the lens. The sun falls on it from wherever it stands, out of
// six pictures of the same puff each lit from one side (art/air), and it is soft where it meets anything solid.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, skip_vertex_transform, specular_disabled, shadows_disabled;

uniform sampler2D puff_a : filter_linear_mipmap, repeat_disable;       // lit from the right, from above, from behind
uniform sampler2D puff_b : filter_linear_mipmap, repeat_disable;       // from the left, from below, from the front
uniform sampler2D puff_c : filter_linear_mipmap, repeat_disable;       // how thick, and what goes first as it thins
uniform sampler2D beyond : hint_depth_texture, filter_nearest, repeat_disable;

uniform float now = 0.0;           // the battle's own time
uniform float share = 1.0;         // so many of the puffs are drawn, each the thicker for it (quality.gd)

varying vec2 at;
varying flat vec3 side;            // the card's own axes
varying flat vec3 top;
varying flat float soft;
varying flat float age;
varying vec3 got_a;
varying vec3 got_b;

const vec3 WIND = vec3(0.860, 0.0, 0.510);
// dust, smoke, mist: how soon the air stops it, how fast it rises once it hangs there, how much of the wind it takes
const vec3 KIND[3] = vec3[3](vec3(1.9, 0.10, 0.50), vec3(0.9, 0.85, 0.80), vec3(4.4, -0.35, 0.40));

void vertex() {
	// thrown by fx.gd: a transform with its speed, then how big it begins, how big it ends and how long it lasts, then its kind
	vec4 own = INSTANCE_CUSTOM;    // which way up, which of the sixteen puffs, when it was thrown
	vec3 far = MODEL_MATRIX[1].xyz;
	float t = now - own.z;
	age = far.z > 0.0 ? t / far.z : 1.0;
	if (age <= 0.0 || age >= 1.0 || fract(own.x * 43.7) > share) {
		VERTEX = vec3(0.0, 0.0, 9000.0);
	} else {
		vec3 k = KIND[int(MODEL_MATRIX[2].x + 0.5)];
		float slow = (1.0 - exp(-k.x * t)) / k.x;
		vec3 place = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * slow + (WIND * k.z + vec3(0.0, k.y, 0.0)) * (t - slow);
		float size = mix(far.x, far.y, 1.0 - (1.0 - age) * (1.0 - age));
		vec3 mid = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
		float a = own.x + MODEL_MATRIX[2].y * t;
		side = vec3(cos(a), sin(a), 0.0);
		top = vec3(-sin(a), cos(a), 0.0);
		soft = size * 0.40;
		COLOR.a *= smoothstep(0.0, 0.09, age) * (1.0 - smoothstep(0.40, 1.0, age));
		COLOR.a *= int(MODEL_MATRIX[2].x + 0.5) == 0 ? mix(0.15, 1.0, smoothstep(1.0, 9.0, length(mid))) : 1.0;     // who stands in the dust sees through it
		COLOR.a = 1.0 - pow(1.0 - clamp(COLOR.a, 0.0, 0.98), 1.0 / share);
		at = (vec2(mod(own.y, 4.0), floor(own.y * 0.25)) + 0.01 + UV * 0.98) * 0.25;
		// a little towards the lens, so the ground does not cut it in half
		VERTEX = mid * (1.0 - min(size * 0.30 / max(length(mid), 0.1), 0.5)) + (side * VERTEX.x + top * VERTEX.y) * size * 2.0;
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.6));
	}
}

void fragment() {
	vec2 body = texture(puff_c, at).rg;
	float thin = smoothstep(age * 1.30 - 0.55, age * 1.30 + 0.12, body.g);
	if (body.r * thin * COLOR.a < 0.005) {
		discard;                   // nearly half of a card is bare air, and light is worked out for the rest only
	}
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(beyond, SCREEN_UV, 0.0).r, 1.0);
	float room = -p.z / p.w + VERTEX.z;
	ALPHA = clamp(body.r * thin * COLOR.a, 0.0, 1.0) * smoothstep(0.0, soft, room) * smoothstep(0.35, 1.3, -VERTEX.z);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	got_a = texture(puff_a, at).rgb;
	got_b = texture(puff_b, at).rgb;
}

void light() {
	vec3 l = vec3(dot(LIGHT, side), dot(LIGHT, top), LIGHT.z);
	vec3 w = l * l;
	float got = (l.x > 0.0 ? got_a.x : got_b.x) * w.x + (l.y > 0.0 ? got_a.y : got_b.y) * w.y + (l.z > 0.0 ? got_b.z : got_a.z) * w.z;
	DIFFUSE_LIGHT += got * ATTENUATION * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? 1.0 : 0.16);       // a fire lights its smoke from inside, but not much
}
