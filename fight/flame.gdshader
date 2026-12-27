// Fire: upright cards, each playing the same fire (art/air/flame.jpg) from a moment of its own. Thin flame is red and
// clear, thick flame is yellow and hides what is behind it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform, fog_disabled, shadows_disabled;

uniform sampler2D heat : filter_linear_mipmap, repeat_disable;
uniform sampler2D beyond : hint_depth_texture, filter_nearest, repeat_disable;
uniform float fast = 17.0;
instance uniform float fierce = 1.0;         // it leaps up and sinks again

varying vec2 now;
varying vec2 next;
varying float between;
varying float high;
varying flat vec2 much;

vec2 place(float frame, vec2 uv) {
	frame = mod(frame, 36.0);
	return (vec2(mod(frame, 6.0), floor(frame / 6.0 + 0.001)) + vec2(0.02, 0.006) + uv * vec2(0.96, 0.985)) / 6.0;
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;    // its moment, which way round, how hot, how soft it meets things
	vec3 foot = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 rise = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	rise = normalize(rise + vec3(0.0, 0.55, 0.0));                    // seen from above it leans back, or there is nothing to see
	vec3 wide = normalize(cross(rise, vec3(0.0, 0.0, 1.0)));
	float frame = TIME * fast + own.x * 36.0;
	between = fract(frame);
	vec2 uv = vec2(own.y > 0.5 ? 1.0 - UV.x : UV.x, UV.y);
	now = place(floor(frame), uv);
	next = place(floor(frame) + 1.0, uv);
	high = 1.0 - UV.y;
	float tall = length(MODEL_MATRIX[1].xyz) * mix(0.25, 1.0, fierce);
	much = own.zw * vec2(smoothstep(0.0, 0.5, fierce), 1.0);
	float sway = sin(TIME * 2.3 + own.x * 40.0) * 0.10 + 0.10;
	VERTEX = foot + wide * (VERTEX.x * length(MODEL_MATRIX[0].xyz) + sway * high * high * tall) + rise * VERTEX.y * tall;
}

void fragment() {
	float h = mix(texture(heat, now).r, texture(heat, next).r, between);
	h *= smoothstep(0.0, 0.10, high) * much.x;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(beyond, SCREEN_UV, 0.0).r, 1.0);
	h *= smoothstep(0.0, much.y, -p.z / p.w + VERTEX.z);
	// from a dull red through orange to straw
	vec3 glow = mix(vec3(0.80, 0.060, 0.002), vec3(1.55, 0.36, 0.020), smoothstep(0.12, 0.60, h));
	glow = mix(glow, vec3(2.3, 0.92, 0.115), smoothstep(0.62, 1.0, h));
	ALBEDO = glow * smoothstep(0.0, 0.30, h);
	ALPHA = clamp(h * 0.75, 0.0, 0.85);
}
