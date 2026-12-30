// The ground: up to ten photographed surfaces, each breaking through the next where it stands higher, with water lying
// in the mud. terrain.gd reads the pictures and draws the plans.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://ground.gdshaderinc"
#include "res://gore.gdshaderinc"

uniform sampler2DArray look : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // the fourth colour is height
uniform sampler2DArray shape_n : filter_linear_mipmap_anisotropic, repeat_enable;                 // slope
uniform bool twice = true;        // lay each picture twice, so no pattern shows
uniform float water_level = -1000.0;

varying vec3 at;
varying vec3 up;

// metres one picture covers, roughness, how far it stands up when two meet, shine
const vec4 KIND[10] = vec4[10](
	vec4(2.6, 0.92, 0.55, 0.12), vec4(2.0, 0.93, 0.45, 0.12), vec4(2.2, 0.86, 0.50, 0.25), vec4(2.4, 0.84, 0.45, 0.25), vec4(2.4, 0.92, 0.30, 0.30),
	vec4(3.0, 0.80, 0.20, 0.28), vec4(2.2, 0.80, 0.70, 0.40), vec4(3.0, 0.88, 0.35, 0.35), vec4(3.2, 0.78, 0.85, 0.40), vec4(2.6, 0.88, 0.60, 0.25));
// how much of the height a picture has shows as relief
const float DEEP[10] = float[10](0.9, 1.0, 1.1, 1.1, 1.0, 1.15, 1.2, 1.0, 1.0, 0.9);

// and which way round it lies: 0.7 of a turn's radius more each time, so that no two run alike
const vec2 ASKEW[10] = vec2[10](
	vec2(0.9394, 0.3429), vec2(0.4976, 0.8674), vec2(-0.1782, 0.9840), vec2(-0.7702, 0.6378), vec2(-1.0000, -0.0084),
	vec2(-0.7594, -0.6506), vec2(-0.1617, -0.9868), vec2(0.5121, -0.8589), vec2(0.9450, -0.3271), vec2(0.9335, 0.3586));

struct Soil {
	vec3 color;
	float high;
	vec2 slope;
	float rough;
	float shine;
	float all;
};

// the three grounds that have most of a place. What is left would not show
void rank(float w, int kind, inout vec3 most, inout ivec3 which) {
	if (w > most.x) {
		most = vec3(w, most.xy);
		which = ivec3(kind, which.xy);
	} else if (w > most.y) {
		most = vec3(most.x, w, most.y);
		which = ivec3(which.x, kind, which.y);
	} else if (w > most.z) {
		most.z = w;
		which.z = kind;
	}
}

// here: where, and how fast that changes from one point of the picture to the next. from: the corner this place takes its
// pictures from and the next one, turn: how far it is from the one to the other
void lay(inout Soil o, float w, int kind, vec2 here, vec2 dx, vec2 dy, vec4 from, float turn) {
	vec4 k = KIND[kind];
	mat2 r = mat2(ASKEW[kind], vec2(-ASKEW[kind].y, ASKEW[kind].x));
	vec2 uv = r * here / k.x;
	vec2 gx = r * dx / k.x;
	vec2 gy = r * dy / k.x;
	vec3 one = vec3(uv + (turn < 0.5 ? from.xy : from.zw), float(kind));
	vec4 c = textureGrad(look, one, gx, gy);
	vec2 n = textureGrad(shape_n, one, gx, gy).rg;
	float other = min(turn, 1.0 - turn);
	if (twice && other > 0.004) {
		vec3 two = vec3(uv + (turn < 0.5 ? from.zw : from.xy), float(kind));
		c = mix(c, textureGrad(look, two, gx, gy), other);
		n = mix(n, textureGrad(shape_n, two, gx, gy).rg, other);
	}
	n = (n * 2.0 - 1.0) * DEEP[kind];
	n /= sqrt(max(1.0 - dot(n, n), 0.12));
	// where two grounds meet, whatever stands higher shows
	float share = max(w + (c.a - 0.45) * k.z * min(w * 4.0, 1.0), 0.0001);
	share *= share * share * share * share;
	o.color += c.rgb * share;
	o.slope += n * r * share;           // turned back with its picture
	o.high += c.a * share;
	o.rough += k.y * share;
	o.shine += k.w * share;
	o.all += share;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

void fragment() {
#ifdef DUG
	if (textureLod(wear, at.zx / (wear_span.yx * 2.0) + 0.5, 0.0).g > 0.52) {
		discard;
	}
#endif
	Shares w;
	float room;
	float lush;
	float trod;
	lies(at.xz, w, room, lush, trod);
	float off = length(CAMERA_POSITION_WORLD - at);
	vec2 dx = dFdx(at.xz);
	vec2 dy = dFdy(at.xz);
	// each place takes its pictures from one of a few corners of them, and drifts from one to the next
	float where = textureLod(drift, at.xz * 0.021, 0.0).g * 9.0;
	float piece = floor(where);
	float turn = smoothstep(0.30, 0.70, where - piece);
	vec4 from = vec4(hash2(vec2(piece, 3.0)), hash2(vec2(piece + 1.0, 3.0)));
	vec3 most = vec3(0.0);
	ivec3 which = ivec3(0);
	rank(w.a.x, 0, most, which);
	rank(w.a.y, 1, most, which);
	rank(w.a.z, 2, most, which);
	rank(w.a.w, 3, most, which);
	rank(w.b.x, 4, most, which);
	rank(w.b.y, 5, most, which);
	rank(w.b.z, 6, most, which);
	rank(w.b.w, 7, most, which);
	rank(w.c.x, 8, most, which);
	rank(w.c.y, 9, most, which);
	Soil soil;
	soil.color = vec3(0.0);
	soil.high = 0.0;
	soil.slope = vec2(0.0);
	soil.rough = 0.0;
	soil.shine = 0.0;
	soil.all = 0.0;
	lay(soil, most.x, which.x, at.xz, dx, dy, from, turn);
	if (most.y > 0.07) {
		lay(soil, most.y, which.y, at.xz, dx, dy, from, turn);
		if (most.z > 0.07) {
			lay(soil, most.z, which.z, at.xz, dx, dy, from, turn);
		}
	}
	vec3 color = soil.color / soil.all;
	vec2 slope = soil.slope / soil.all;
	float high = soil.high / soil.all;
	float rough = soil.rough / soil.all;
	float shine = soil.shine / soil.all;
	float grown = w.TURF + w.DRY + w.LITTER * 0.5;
	// parched here, rank there
	vec3 tint = mix(vec3(1.22, 1.08, 0.94), vec3(0.78, 0.92, 0.80), lush);
	color *= mix(vec3(1.0), tint, grown);
	// blades stand in each other's shade, which no picture taken from straight above knows; whoever looks down on them from
	// a height sees less of it
	vec3 to = CAMERA_POSITION_WORLD - at;
	float above = smoothstep(0.15, 0.50, to.y / max(length(to.xz), 0.1)) * smoothstep(6.0, 22.0, off);
	float blades = max(above, 0.65 * smoothstep(30.0, 80.0, off));         // far off, the lit tips are part of the ground
	color *= mix(vec3(1.0), mix(vec3(0.60, 0.67, 0.98), vec3(0.78, 0.87, 1.0), blades), w.TURF + w.DRY * 0.4);
	if (w.STUBBLE > 0.01) {       // as the reapers went, swath by swath
		float angle = floor(plot_at(at.xz).r * 32.0) * 2.4;
		vec2 along = vec2(cos(angle), sin(angle));
		vec2 across = vec2(-along.y, along.x);
		float swath = textureLod(drift, vec2(dot(at.xz, along) * 0.006, dot(at.xz, across) * 0.11), 0.0).b * 0.6 + textureLod(drift, vec2(dot(at.xz, along) * 0.03, dot(at.xz, across) * 0.55), 0.0).g * 0.4;
		color *= mix(vec3(1.0), mix(vec3(0.62, 0.70, 0.44), vec3(1.02, 0.98, 0.66), smoothstep(0.30, 0.70, swath)), w.STUBBLE);
	}
	color *= 0.86 + 0.30 * textureLod(drift, at.xz * 0.037 + 0.6, 0.0).b;
	// tussocks, which from a distance are all one sees of grass
	float tussock = textureLod(drift, at.xz * 0.055 + 0.5, 0.0).b;
	color *= mix(1.0, 0.70 + 0.62 * tussock, grown * smoothstep(12.0, 60.0, off));
	if (grown * above > 0.01) {
		float mottled = textureGrad(drift, at.xz * 0.27 + 0.37, dx * 0.27, dy * 0.27).r * 0.5 + textureGrad(drift, at.zx * 0.83 + 0.11, dx.yx * 0.83, dy.yx * 0.83).g * 0.5;
		color *= mix(1.0, mix(1.08, 0.78, smoothstep(0.40, 0.66, mottled)), grown * above);
	}
	// what light comes down through leaves is no longer the blue of the sky, and where the trees are too far off to throw a
	// shade it is laid on here, with a patch of sun now and then
	float under = clamp(w.LITTER + w.NEEDLES, 0.0, 1.0);
	color *= mix(vec3(1.0), vec3(1.06, 1.05, 0.80), under);
	color *= 1.0 - (0.68 - 0.30 * smoothstep(0.55, 0.80, tussock)) * under * smoothstep(40.0, 90.0, off);
	// water in the hollows of the mud
	float water = 0.0;
	float wet = smoothstep(0.25, 0.75, w.MUD);
	float over_stream = river.x > 0.5 ? at.y - water_level : 1000.0;
	if (wet > 0.0 || over_stream < 0.5) {
		float pool = textureLod(drift, at.xz * 0.043 + 0.17, 0.0).g;
		float level = (pool - 0.66) * 2.4;
		water = wet * smoothstep(0.0, 0.15, level - high * 0.8 + 0.25);
		color *= mix(1.0, 0.62, wet * smoothstep(0.3, 0.7, pool + 0.15));
		color = mix(color, vec3(0.075, 0.058, 0.036), water * 0.85);
		rough = mix(rough, 0.60, wet * smoothstep(0.35, 0.7, pool + 0.1) * (1.0 - high));
		rough = mix(rough, 0.22, water);
		shine = mix(shine, 0.18, water);
		slope *= 1.0 - water * 0.65;
		// a stream wets its bed and as much of the bank as it splashes
		float soaked = smoothstep(3.5, 1.5, abs(at.z - stream_z(at.x)) - river.z) * smoothstep(0.24, 0.05, over_stream + (pool - 0.5) * 0.35 + (high - 0.5) * 0.12);
		color *= mix(1.0, 0.50, soaked);
		rough = mix(rough, 0.52, soaked);
		shine = mix(shine, 0.34, soaked);
	}
	// what has been spilt here soaks in and lies wet in the hollows, and what has been burnt is ash
	vec2 spilt = spilt_at(at.xz);
	if (spilt.r + spilt.g > 0.004) {
		vec3 rag = texture(drift, at.xz * 0.9 + 0.2).rgb;
		vec3 fleck = texture(drift, at.xz * 3.7 + 0.6).rgb;
		float b = spilt.r + ((rag.r - 0.5) * 0.55 + (fleck.g - 0.5) * 0.45) * smoothstep(0.0, 0.25, spilt.r);
		float soak = smoothstep(0.20, 0.52, b - (high - 0.5) * 0.15) * (1.0 - water * 0.7);
		float lies_wet = smoothstep(0.60, 0.74, b - (high - 0.5) * 0.55) * (1.0 - water);
		color = mix(color, color * vec3(0.24, 0.032, 0.016) + vec3(0.014, 0.0008, 0.0003), soak * 0.94);
		color = mix(color, WET, lies_wet);
		rough = mix(rough, 0.74, soak);
		rough = mix(rough, 0.40, lies_wet);
		shine = mix(mix(shine, 0.13, soak), 0.15, lies_wet);
		slope *= 1.0 - 0.45 * lies_wet;
		float burnt = smoothstep(0.28, 0.62, spilt.g + ((rag.g - 0.5) * 0.7 + (fleck.r - 0.5) * 0.35) * smoothstep(0.0, 0.3, spilt.g));
		color = mix(color, CHAR + vec3(0.085, 0.080, 0.074) * smoothstep(0.62, 0.86, fleck.b * 0.6 + rag.b * 0.5) * high, burnt * 0.93);
		rough = mix(rough, 0.96, burnt);
		shine = mix(shine, 0.15, burnt);
	}
	// far off, the small slopes only make noise
	slope *= 1.0 - 0.65 * smoothstep(25.0, 110.0, off);
	ALBEDO = color;
	vec3 n = normalize(up);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x / n.y + slope.x, 1.0, n.z / n.y + slope.y)), 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = shine;
	AO = mix(0.62 + 0.38 * smoothstep(0.0, 0.5, high), 1.0, water);
	AO_LIGHT_AFFECT = 0.35;
}
