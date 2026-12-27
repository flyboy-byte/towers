// Where grass stands, how high and how green: one patch of tufts moves with the camera, each tuft jumping to its nearest
// repeat. The battle's thread never touches it.

#include "res://ground.gdshaderinc"
#include "res://gore.gdshaderinc"

uniform sampler2D heights : filter_linear, repeat_disable;       // laid out as the plans are
uniform float tile = 30.0;
uniform float inner = 0.0;        // leave this much round the middle to the finer patch
uniform float reach = 16.0;       // by here it has thinned to half

struct Tuft {
	vec3 foot;
	float grown;                  // 0: none here
	float tall;
	float lush;
	float dry;
	float clump;                  // 1 where a clump stands high
	float off;                    // metres from the lens
	float red;                    // bled on
	float burnt;
};

float height_at(vec2 p) {
	return textureLod(heights, plan_at(p), 0.0).r;
}

// Who looks down on a pasture sees turf, darker here and paler there (ground.gdshader), and only the rankest plants on it.
float from_above(vec3 eye, vec3 foot, float off) {
	return smoothstep(0.12, 0.36, (eye.y - foot.y) / max(distance(eye.xz, foot.xz), 0.1)) * smoothstep(10.0, 24.0, off);
}

Tuft tuft_at(vec2 home, vec4 luck, vec3 eye, vec2 ahead) {
	Tuft o;
	ahead /= max(length(ahead), 0.35);
	vec2 mid = eye.xz + ahead * tile * 0.42;
	vec2 p = home + tile * round((mid - home) / tile);
	float far = max(abs(p.x - mid.x), abs(p.y - mid.y)) / (tile * 0.5);
	o.grown = 1.0 - smoothstep(0.80, 1.0, far + luck.x * 0.12);
	if (inner > 0.0) {
		vec2 fine = eye.xz + ahead * inner * 0.42;
		o.grown *= smoothstep(0.62, 0.95, max(abs(p.x - fine.x), abs(p.y - fine.y)) / (inner * 0.5) + luck.y * 0.2);
	}
	o.foot = vec3(p.x, height_at(p), p.y);
	o.off = distance(eye, o.foot);
	o.grown *= smoothstep(0.0, 0.18, 1.0 / (1.0 + pow(o.off / reach, 2.0)) * 1.12 - luck.x);
	if (o.grown > 0.01) {
		Shares w;
		float room;
		float trod;
		lies(p, w, room, o.lush, trod);
		float may = room * (w.TURF + w.DRY * 0.9 + w.LITTER * 0.42 + w.NEEDLES * 0.15 + w.EARTH * 0.05 + w.STUBBLE) - trod * 1.6;
		o.grown *= smoothstep(luck.y * 0.75, luck.y * 0.75 + 0.22, may) * (1.0 - 0.48 * w.STUBBLE);
		o.dry = (w.DRY + w.STUBBLE) / max(w.TURF + w.DRY + w.STUBBLE, 0.01);
		vec3 lump = textureLod(drift, p * 0.055 + 0.5, 0.0).rgb;
		o.clump = smoothstep(0.58, 0.90, lump.b + (lump.g - 0.5) * 0.7) * smoothstep(0.15, 0.5, o.lush);
		o.grown *= 1.0 - from_above(eye, o.foot, o.off) * smoothstep(0.05, 0.18, luck.x - 0.10 * o.clump);
		vec2 spilt = spilt_at(p);
		o.red = smoothstep(0.16, 0.60, spilt.r + (luck.y - 0.5) * 0.35 * step(0.01, spilt.r));
		o.burnt = smoothstep(0.25, 0.60, spilt.g + (luck.z - 0.5) * 0.35 * step(0.01, spilt.g));
		o.tall = mix(0.50, 0.95, o.lush) * (0.75 + 0.5 * luck.z) * (1.0 + 0.9 * o.clump) * (1.0 - 0.6 * clamp(trod * 2.0, 0.0, 1.0)) * (1.0 - 0.72 * o.burnt);
	}
	return o;
}

vec2 breeze(vec2 p, float luck) {
	float gust = sin(TIME * 1.4 + p.x * 0.22 + p.y * 0.17) + 0.6 * sin(TIME * 2.6 + p.x * 0.75 - p.y * 0.4) + 0.25 * sin(TIME * 6.0 + luck * 40.0);
	return vec2(0.86, 0.51) * (gust * 0.030 + 0.025);
}

vec3 green_at(Tuft o, float mix_in, float luck) {
	vec3 green = mix(vec3(0.066, 0.083, 0.028), vec3(0.150, 0.130, 0.060), clamp(o.dry * 0.8 + mix_in, 0.0, 1.0));
	green *= mix(vec3(1.30, 1.13, 0.98), vec3(0.82, 0.95, 0.84), o.lush) * (0.92 + 0.42 * luck) * (1.0 - 0.15 * o.clump);
	green = mix(green, vec3(0.027, 0.0014, 0.0011) * (0.45 + 0.95 * luck), o.red * 0.95);
	return mix(green, CHAR, o.burnt * 0.95);
}
