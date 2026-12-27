// Masonry, oak, plaster and thatch: photographs laid on every face by what it is made of, then left out in the rain. Damp and
// moss climb from the grass, rain runs down in streaks, nothing stands quite true.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://gore.gdshaderinc"

uniform sampler2DArray look : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shape_n : filter_linear_mipmap_anisotropic, repeat_enable;     // slope
uniform sampler2DArray shape_t : filter_linear_mipmap_anisotropic, repeat_enable;     // height
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform vec4 nature[17];           // metres across, how rough, how deep its relief, how gladly moss takes to it
uniform float courses[8];
instance uniform float crooked = 1.0;

const int ASHLAR = 0;
const int PLASTER = 4;
const int THATCH = 7;
const int CLOTH = 9;
const int IRON = 10;
const int END = 11;

varying flat int what;
varying vec3 at;
varying vec3 up;
varying vec2 wet;                  // damp, height above the grass

float dice(float n) {
	return fract(sin(n * 91.345 + 4.17) * 47453.55);
}

// slow waves through the whole house, so what is nailed together stays together
vec3 lean(vec3 p) {
	return vec3(sin(p.y * 1.3 + p.z * 0.9) + 0.5 * sin(p.y * 2.9 - p.z * 1.7 + 1.0),
			0.8 * sin(p.x * 1.1 + p.z * 1.4 + 2.0) + 0.3 * sin(p.x * 2.6 - p.z * 2.1),
			sin(p.y * 1.5 + p.x * 0.8 + 4.0) + 0.5 * sin(p.x * 2.3 + p.y * 2.1)) * 0.013;
}

void vertex() {
	what = int(UV2.x + 0.25);
	wet = vec2((UV2.x - float(what)) * 2.0, UV2.y);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (what == CLOTH && wet.x > 0.004) {     // it flies: all of it goes to and fro across the wind, front and back alike
		const vec3 WIND = vec3(0.860, 0.0, 0.510);
		vec3 over = vec3(-WIND.z, 0.0, WIND.x);
		mat3 back = transpose(mat3(MODEL_MATRIX));
		float far = wet.x;
		float t = TIME * 5.2 + dot(NODE_POSITION_WORLD, vec3(1.7, 0.6, 2.3)) + at.y * 0.8;
		float a = far * 7.5 - t;
		float b = far * 14.0 - t * 1.63 + 1.0;
		float loose = smoothstep(0.0, 0.35, far) * (0.5 + 0.5 * far);
		VERTEX += back * (over * (sin(a) * 0.17 + sin(b) * 0.06) * loose + vec3(0.0, sin(a * 0.7 + 1.0) * 0.04 * far, 0.0));
		up = normalize(up - WIND * (cos(a) * 0.95 + cos(b) * 0.62) * loose * dot(up, over));
		NORMAL = normalize(back * up);
	} else if (crooked > 0.0) {
		mat3 back = transpose(mat3(MODEL_MATRIX));
		vec3 d = lean(at);
		vec3 bend = vec3(dot(lean(at + vec3(0.2, 0.0, 0.0)) - d, up), dot(lean(at + vec3(0.0, 0.2, 0.0)) - d, up), dot(lean(at + vec3(0.0, 0.0, 0.2)) - d, up)) * 5.0;
		VERTEX += back * d * crooked;
		NORMAL = normalize(back * (up - bend * crooked));
	} else {
		at = VERTEX;               // it moves about, and its weather goes with it
	}
}

void fragment() {
	vec4 k = nature[what];
	vec2 uv = UV / k.x;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	if (what == ASHLAR) {          // no course keeps step with another, so a long wall never repeats
		float row = floor(uv.y);
		int c = 0;
		for (int i = 0; i < 8; i++) {
			c += int(uv.y - row > courses[i]);
		}
		float n = row * 9.0 + float(c);
		float pull = 0.84 + 0.34 * dice(n);
		uv.x = uv.x * pull + dice(n + 0.5);
		dx.x *= pull;
		dy.x *= pull;
	}
	vec3 p = vec3(uv, float(what));
	vec3 c = textureGrad(look, p, dx, dy).rgb;
	vec2 s = textureGrad(shape_n, p, dx, dy).rg * 2.0 - 1.0;
	float h = textureGrad(shape_t, p, dx, dy).r;

	vec3 broad = texture(drift, at.xz * 0.047 + at.y * vec2(0.031, -0.057)).rgb;
	vec3 blot = texture(drift, at.xz * 0.23 + at.y * vec2(0.14, 0.11)).rgb;
	vec3 fine = texture(drift, at.xz * 1.4 + at.y * vec2(0.74, 0.99)).rgb;
	float wall = 1.0 - smoothstep(0.2, 0.6, abs(up.y));
	float lit = smoothstep(0.02, 0.07, COLOR.g);                    // nothing grows on a dark doorway
	float stone = float(what < 4) * lit;

	c *= COLOR.rgb * 2.0 * (0.72 + 0.32 * broad.r + 0.26 * blot.r);
	if (what == THATCH) {          // laid coat over coat, and worn in gullies where the rain runs
		float gully = texture(drift, vec2(UV.x * 0.41, UV.y * 0.07)).r;
		float coat = fract(UV.y / 0.46 + texture(drift, UV * 0.19).g * 1.1);
		c *= (0.50 + 0.75 * gully) * (0.80 + 0.26 * smoothstep(0.0, 0.7, coat));
		c = mix(c, vec3(dot(c, vec3(0.36))), 0.35 * broad.b + 0.15);
	}
	c *= mix(vec3(1.0), mix(vec3(1.06, 1.0, 0.90), vec3(0.93, 1.0, 1.02), broad.g), what == CLOTH || what == IRON ? 0.2 : 1.0);
	// rain washes soot and lichen down a wall
	vec2 face = normalize(vec2(-up.z, up.x) + 1e-4);
	float run = texture(drift, vec2(dot(at.xz, face) * 0.62, at.y * 0.035 + 0.3)).g;
	run = smoothstep(0.52, 0.80, run + (fine.r - 0.5) * 0.3) * wall * smoothstep(0.25, 0.65, broad.g) * (what == PLASTER ? 0.20 : 0.30 * stone);
	c *= 1.0 - run * vec3(0.72, 0.76, 0.84);
	// pale lichen on stone that has stood for long
	c = mix(c, vec3(0.30, 0.29, 0.22), smoothstep(0.70, 0.80, fine.g + (blot.b - 0.5) * 0.5) * 0.38 * stone);
	// splashed and damp near the ground
	float foot = smoothstep(0.85, 0.0, wet.y + (blot.g - 0.5) * 0.7 + (fine.r - 0.5) * 0.2);
	c *= 1.0 - foot * vec3(0.38, 0.42, 0.50);
	c = mix(c, vec3(0.062, 0.050, 0.033), smoothstep(0.20, 0.0, wet.y + (fine.r - 0.5) * 0.16) * 0.7 * lit);
	float moss = k.w * float(what != CLOTH) * lit * smoothstep(0.52, 0.80, fine.g * 0.45 + blot.r * 0.35 + foot * 0.30 + smoothstep(0.3, 0.9, up.y) * 0.24 + wet.x * 0.45 - (h - 0.5) * 0.30);
	c = mix(c, vec3(0.050, 0.064, 0.020) * (0.55 + 0.9 * fine.b), moss * 0.85);

	if (what == END) {             // a cut end greys sooner than anything
		c = mix(c, vec3(dot(c, vec3(0.42))) * vec3(1.0, 0.96, 0.90), 0.55);
	}

	// floors, planks and wall-walks drink less than the ground does: here it lies, and fills the joints
	float lies_wet = 0.0;
	float soak = 0.0;
	if (crooked > 0.0 && up.y > 0.6 && what != THATCH) {
		vec2 spilt = spilt_at(at.xz);
		if (spilt.r + spilt.g > 0.004) {
			float b = spilt.r + ((blot.r - 0.5) * 0.5 + (fine.g - 0.5) * 0.5) * smoothstep(0.0, 0.25, spilt.r);
			soak = smoothstep(0.24, 0.34, b);
			lies_wet = smoothstep(0.46, 0.56, b - (h - 0.5) * 0.45);
			c = mix(c, c * vec3(0.34, 0.045, 0.034) + vec3(0.010, 0.0004, 0.0003), soak * 0.92);
			c = mix(c, WET, lies_wet);
			c = mix(c, CHAR, smoothstep(0.25, 0.65, spilt.g + (blot.g - 0.5) * 0.6 * smoothstep(0.0, 0.3, spilt.g)) * 0.9);
			s *= 1.0 - 0.85 * lies_wet;
		}
	}

	ALBEDO = c;
	NORMAL = normalize(NORMAL + (TANGENT * s.x + BINORMAL * s.y) * k.z * mix(1.0, 0.5, moss));
	ROUGHNESS = mix(mix(mix(k.y, 0.97, moss), 0.42, soak), 0.12, lies_wet);
	SPECULAR = mix(mix(0.35, 0.12, moss), 0.28, lies_wet);
	METALLIC = what == IRON ? 0.55 : 0.0;
	AO = COLOR.a * mix(0.62, 1.0, smoothstep(0.0, 0.55, h)) * mix(1.0, 0.6, foot * foot);
	AO_LIGHT_AFFECT = 0.25;
	if (what == CLOTH) {           // the sun comes through it: what looks away from the sun is lit as its other side is
		const vec3 SUN = vec3(-0.599, 0.682, -0.419);
		BACKLIGHT = c * mix(vec3(0.55), c / max(max(c.r, max(c.g, c.b)), 0.02), 0.5) * 0.9;
		LIGHT_VERTEX = VERTEX - normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz) * 0.25 * step(dot(up, SUN), 0.0);
	}
}
