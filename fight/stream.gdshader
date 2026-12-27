// A stream: what lies under it seen through water that takes the light away with depth, the sky and the banks on top of it,
// and the sun broken up on its ripples. Shallow water over stones runs white.
shader_type spatial;
render_mode cull_back, depth_draw_never, specular_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D beyond : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D ripple : filter_linear_mipmap_anisotropic, repeat_enable;       // slope, height
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform sampler2D photo : source_color, filter_linear_mipmap, repeat_enable;      // the sky
uniform float turn = -0.2525;
uniform float half_wide = 4.2;
uniform float ford_x = 0.0;
uniform float ford_hw = 0.0;       // 0: no ford
uniform bool two_fords = false;
uniform bool mirrors = true;       // look for the banks in it, not only for the sky

varying vec3 at;
varying vec3 right_way;            // downstream, and across
varying vec3 over;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	right_way = TANGENT;
	over = BINORMAL;
}

vec3 heaven(vec3 d) {
	d.y = max(abs(d.y), 0.02);
	vec2 uv = vec2(atan(d.x, -d.z) / TAU + turn, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 c = textureLod(photo, uv, 2.5).rgb;
	return c / max(1.0 - c, vec3(0.05));
}

float far_there(vec2 uv, mat4 back) {
	vec4 p = back * vec4(uv * 2.0 - 1.0, textureLod(beyond, uv, 0.0).r, 1.0);
	return -p.z / p.w;
}

void fragment() {
	float off = length(VERTEX);
	float fd = two_fords ? min(abs(at.x + ford_x), abs(at.x - ford_x)) : abs(at.x - ford_x);
	float bank = abs(UV.y) / half_wide;
	float quick = ford_hw > 0.0 ? 1.0 - smoothstep(ford_hw - 2.0, ford_hw + 2.5, fd) : 0.0;
	// three sheets of ripples, one over another, all going downstream but none quite straight
	vec2 p = UV;
	float t = TIME;
	vec3 a = texture(ripple, vec2(p.x - t * 0.55, p.y + p.x * 0.06) / vec2(4.6, 3.7)).rgb;
	vec3 b = texture(ripple, vec2(p.x - t * 0.82, p.y - p.x * 0.11) / vec2(1.7, 1.31) + 0.37).rgb;
	vec3 c = texture(ripple, vec2(p.x - t * 1.25, p.y + p.x * 0.17) / vec2(0.83, 0.61) + 0.71).rgb;
	float gust = texture(drift, at.xz * 0.031 + t * 0.004).r;
	float rough = mix(0.10, 0.20, gust) * mix(1.0, 2.7, quick);
	vec2 s = ((a.rg * 2.0 - 1.0) * 0.9 + (b.rg * 2.0 - 1.0) * 0.8 + (c.rg * 2.0 - 1.0) * mix(0.35, 0.9, quick)) * rough;
	vec3 n = normalize(vec3(0.0, 1.0, 0.0) - right_way * s.x - over * s.y);
	vec3 nv = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = nv;

	// what lies under it
	float here = -VERTEX.z;
	float depth = far_there(SCREEN_UV, INV_PROJECTION_MATRIX) - here;
	vec2 bent = SCREEN_UV + nv.xy * vec2(1.0, -1.0) * vec2(0.040, 0.060) * clamp(depth, 0.0, 1.0) / max(1.0, off * 0.12);
	float deeper = far_there(bent, INV_PROJECTION_MATRIX) - here;
	if (deeper < 0.0) {
		bent = SCREEN_UV;
		deeper = depth;
	}
	float through = deeper * off / here;                   // metres of water along the line of sight
	vec3 left = exp(-through * vec3(1.55, 0.95, 1.35));
	vec3 bed = textureLod(screen, bent, 0.0).rgb * left;
	vec3 murk = vec3(0.036, 0.042, 0.020) * (1.0 - left);

	// what lies on it
	vec3 view = normalize(at - CAMERA_POSITION_WORLD);
	vec3 up = reflect(view, n);
	vec3 seen = heaven(up);
	if (mirrors && off < 90.0) {
		vec3 way = normalize((VIEW_MATRIX * vec4(up.x, max(up.y, 0.01), up.z, 0.0)).xyz);
		float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float gone = 0.0;
		float stride = 0.35 + off * 0.012;
		float back = 0.0;
		for (int i = 0; i < 26; i++) {
			back = gone;
			gone += stride * (i == 0 ? 0.4 + 0.6 * grain : 1.0);
			stride *= 1.17;
			vec3 q = VERTEX + way * gone;
			vec4 clip = PROJECTION_MATRIX * vec4(q, 1.0);
			vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
			if (q.z > -0.1 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
				break;
			}
			float behind = -q.z - far_there(uv, INV_PROJECTION_MATRIX);
			if (behind > 0.0 && behind < stride * 2.2 + 0.5) {
				for (int k = 0; k < 4; k++) {              // and nearer
					float mid = (back + gone) * 0.5;
					q = VERTEX + way * mid;
					clip = PROJECTION_MATRIX * vec4(q, 1.0);
					uv = clip.xy / clip.w * 0.5 + 0.5;
					if (-q.z > far_there(uv, INV_PROJECTION_MATRIX)) {
						gone = mid;
					} else {
						back = mid;
					}
				}
				vec2 rim = smoothstep(vec2(0.0), vec2(0.08), uv) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - uv);
				seen = mix(seen, textureLod(screen, uv, 1.6).rgb, rim.x * rim.y * smoothstep(90.0, 60.0, off));
				break;
			}
		}
	}
	float glance = 0.02 + 0.98 * pow(1.0 - clamp(dot(-view, n), 0.0, 1.0), 5.0);
	glance = min(glance, 0.75);                            // ripples never let all of it by

	// white water over the stones of a ford, in streaks that trail downstream, and flecks along the banks
	vec2 torn = vec2(p.x, p.y + (b.b - 0.5) * 0.25);
	float streak = texture(drift, (torn - vec2(t * 1.0, 0.0)) * vec2(0.13, 0.42)).g * 0.45 + texture(drift, (torn - vec2(t * 1.3, 0.0)) * vec2(0.45, 1.35) + 0.5).b * 0.35
			+ texture(drift, (torn - vec2(t * 1.5, 0.0)) * vec2(1.4, 3.6) + 0.2).r * 0.20;
	float stony = 1.0 - smoothstep(0.10, 0.55, depth);
	float froth = smoothstep(0.62, 0.86, streak + (c.b - 0.5) * 0.30 + quick * stony * 0.10);
	froth *= max(quick * (0.35 + 0.45 * stony), 0.35 * smoothstep(0.6, 0.95, bank)) * smoothstep(0.02, 0.10, depth);

	ALBEDO = mix(murk, vec3(0.50, 0.52, 0.49), froth);
	EMISSION = bed * (1.0 - glance) * (1.0 - froth) + seen * glance * (1.0 - 0.7 * froth);
	ALPHA = smoothstep(0.0, 0.05, depth) * smoothstep(1.35, 1.2, bank);
	ROUGHNESS = mix(0.10, 0.30, smoothstep(5.0, 90.0, off)) + froth * 0.4;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 mid = normalize(LIGHT + VIEW);
	float a = ROUGHNESS * ROUGHNESS;
	float nh = max(dot(NORMAL, mid), 0.0);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	float glance = 0.02 + 0.98 * pow(1.0 - max(dot(VIEW, mid), 0.0), 5.0);
	SPECULAR_LIGHT += min(a * a / (PI * d * d) * glance * 0.25, 4.0) * ATTENUATION * LIGHT_COLOR;
}
