// One surface for every man, near or far: cloth, mail, steel, hide, hair and skin, told apart by what each point
// carries. men.gd reads the pictures. A man is one row of the palette, plus what he has lost and how he has fared.

render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray page_n : filter_linear_mipmap_anisotropic, repeat_disable;     // folds, seams and rivets the light meshes left out
uniform sampler2DArray page_t : filter_linear_mipmap_anisotropic, repeat_disable;     // how much sky each point sees
uniform sampler2DArray tile_n : filter_linear_mipmap_anisotropic, repeat_enable;      // weave, rings, grain
uniform sampler2DArray tile_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray skins : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform sampler2D palette : filter_nearest, repeat_disable;

#ifdef FAR
uniform sampler2D poses : filter_nearest, repeat_disable;
varying flat vec4 state;
#else
instance uniform vec4 state = vec4(0.0);      // palette row, parts he has lost, blood, unused
#endif

varying flat vec4 kind;       // surface, page, colour slot, part
varying vec3 more;            // height when standing, tone, sway

const int SKIN = 0;
const int LINEN = 1;
const int WOOL = 2;
const int MAIL = 3;
const int STEEL = 4;
const int LEATHER = 5;
const int WOOD = 6;
const int FUR = 7;
const int HAIR = 8;
const int STRAW = 9;
const int HIDE = 10;
const int SLOT_HAIR = 1;
const int SLOT_ARMS = 12;
const int SLOT_BLADE = 13;
const int PART_SHIELD = 4;
const int PART_ARM = 5;
const int PART_LINEN = 12;    // the medics' bandage
const int PART_LEGS = 8;      // a horse's: right hind, right fore, left hind, left fore
const int CHARGE = 15;
const int LOOKS = 16;
const int USE = 17;

// metres one picture covers, how strong its relief is, roughness when smooth and when hollow
const vec4 SURF[11] = vec4[11](
	vec4(1.0, 0.0, 0.55, 0.62), vec4(0.24, 0.9, 0.86, 0.95), vec4(0.30, 1.0, 0.90, 0.98), vec4(0.19, 1.0, 0.36, 0.70), vec4(0.40, 0.8, 0.22, 0.46),
	vec4(0.30, 1.2, 0.50, 0.78), vec4(0.50, 1.0, 0.60, 0.85), vec4(0.30, 1.0, 0.85, 0.98), vec4(0.20, 1.0, 0.55, 0.80), vec4(0.16, 1.2, 0.72, 0.95), vec4(0.25, 0.8, 0.50, 0.74));
const float MID[11] = float[11](1.0, 0.72, 0.70, 0.34, 0.69, 0.60, 0.47, 0.253, 0.355, 0.355, 0.513);

vec4 dye(int column) {
	vec4 c = texelFetch(palette, ivec2(column, int(state.x + 0.5)), 0);
	// the picture holds colours as the eye sees them, and plain numbers beside them
	c.rgb = mix(c.rgb / 12.92, pow((c.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, c.rgb));
	return c;
}

vec4 note(int column) {
	return texelFetch(palette, ivec2(column, int(state.x + 0.5)), 0);
}

bool lost(float part) {
	return (int(state.y + 0.5) >> int(part + 0.5) & 1) == 1;
}

// a coat of arms: where the charge lies on the field. p in metres, u to the right and v up as you face it
float arms(vec2 p, int style) {
	float d = 1.0;
	switch (style) {
		case 1: d = abs(p.x) - 0.060; break;                                             // a pale
		case 2: d = abs(p.y) - 0.055; break;                                             // a fess
		case 3: d = min(abs(p.x) - 0.036, abs(p.y - 0.03) - 0.036); break;               // a cross
		case 4: d = abs(p.x + p.y) * 0.707 - 0.052; break;                               // a bend
		case 5: d = abs(p.y + abs(p.x) * 0.85 - 0.035) * 0.76 - 0.040; break;            // a chevron
		case 6: d = 0.115 - p.y; break;                                                  // a chief
		case 7: d = -p.x; break;                                                         // half and half
		case 8: d = -sign(p.x * p.y) * min(abs(p.x), abs(p.y)); break;                   // quarterly
		case 9: d = min(abs(p.x + p.y), abs(p.x - p.y)) * 0.707 - 0.034; break;          // a saltire
		case 10: d = (abs(fract(p.y / 0.13 + 0.25) - 0.5) - 0.25) * 0.13; break;         // bars
		case 11: d = min(min(length(p - vec2(-0.095, 0.10)), length(p - vec2(0.095, 0.10))), length(p + vec2(0.0, 0.085))) - 0.045; break;   // three roundels
		case 12: d = abs(p.x) * 0.9 - (p.y + 0.24) * 0.30; break;                        // a pile, point down
		case 13: d = (p.x + p.y) * 0.707; break;                                         // parted slantwise
		case 14: { vec2 q = abs(fract(vec2(p.x / 0.11, p.y / 0.16)) - 0.5); d = (q.x + q.y - 0.36) * 0.09; break; }      // lozenges
		case 15: d = max(abs(length(p - vec2(0.0, 0.02)) - 0.095) - 0.020, -1.0); break; // an annulet
	}
	float w = max(fwidth(d), 0.0004);
	return clamp(0.5 - d / w, 0.0, 1.0);
}

#ifdef FAR
mat4 joint(int row, int which) {
	vec4 a = texelFetch(poses, ivec2(which * 3, row), 0);
	vec4 b = texelFetch(poses, ivec2(which * 3 + 1, row), 0);
	vec4 c = texelFetch(poses, ivec2(which * 3 + 2, row), 0);
	return mat4(a, b, c, vec4(0.0, 0.0, 0.0, 1.0));       // rows of the joint, so it multiplies from the right
}

mat4 pose_at(int row, ivec4 bone, vec4 share) {
	return joint(row, bone.x) * share.x + joint(row, bone.y) * share.y + joint(row, bone.z) * share.z + joint(row, bone.w) * share.w;
}
#endif

void vertex() {
	kind = floor(CUSTOM0 * 255.0 + 0.5);
	more = CUSTOM1.xyz;
#ifdef FAR
	// two poses out of the book, and how far he is from the one to the other
	float pack = INSTANCE_CUSTOM.w;
	state.x = mod(pack, 1024.0);
	state.y = mod(floor(pack / 1024.0), 256.0);
	state.z = floor(pack / 262144.0) / 31.0;
	state.w = 0.0;
	ivec4 bone = ivec4(CUSTOM2 * 255.0 + 0.5);
	vec4 share = CUSTOM3 / dot(CUSTOM3, vec4(1.0));
	mat4 m = pose_at(int(INSTANCE_CUSTOM.x + 0.5), bone, share);
	if (INSTANCE_CUSTOM.z > 0.002) {
		m = m * (1.0 - INSTANCE_CUSTOM.z) + pose_at(int(INSTANCE_CUSTOM.y + 0.5), bone, share) * INSTANCE_CUSTOM.z;
	}
	VERTEX = (vec4(VERTEX, 1.0) * m).xyz;
	NORMAL = normalize((vec4(NORMAL, 0.0) * m).xyz);
	TANGENT = normalize((vec4(TANGENT, 0.0) * m).xyz);
	BINORMAL = normalize((vec4(BINORMAL, 0.0) * m).xyz);
#endif
	if (more.z > 0.004) {
		float t = TIME * 3.1 + NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z;
		VERTEX += vec3(sin(t + more.z * 7.0) + 0.5 * sin(t * 2.3 + more.z * 11.0), 0.3 * sin(t * 1.7 + more.z * 5.0), 0.4 * cos(t * 1.3 + more.z * 6.0)) * 0.035 * more.z;
	}
	if (lost(kind.w)) {
		VERTEX = vec3(0.0, 1.0, 0.0);       // nothing left of it but a point
	}
	if (PROJECTION_MATRIX[3][3] < 0.5 && int(kind.x) == WOOD && int(kind.w) == PART_ARM) {
		// a shaft thinner than a point of the picture would break up into beads: far off it is drawn a little thicker
		float point = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * 2.0 / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;
		VERTEX += NORMAL * clamp(point * 0.80 - 0.014, 0.0, 0.03);
	}
	// clothes lie close: what is worn further out is drawn as if a hair nearer the eye, more so far off where meshes are coarse
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		float off = length(seen);
		seen *= 1.0 - CUSTOM1.a * 0.040 * clamp(off / 9.0, 1.0, 3.0) / max(off, 0.3);
	}
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	int t = int(kind.x);
	int slot = int(kind.z);
	int part = int(kind.w);
	vec4 looks = note(LOOKS);       // skin, stubble, chance, arms
	vec4 use = note(USE);           // dirt, wear, blood he came with, size of the arms on cloth
	vec4 s = SURF[t];
#ifdef WISPS
	// a ribbon cut to strands: whole at the root, thinning to the edges and the tip
	float hair = texture(tile_t, vec3(UV2 / s.x, float(t))).r / MID[t];
	float left = (1.0 - pow(abs(UV.x * 2.0 - 1.0), 3.0)) * (1.0 - smoothstep(0.45, 1.0, UV.y));
	if (left * 1.9 < 1.75 - hair) {
		discard;
	}
	vec2 bend = vec2(0.0);
	float open = mix(0.42, 1.0, smoothstep(0.0, 0.55, UV.y));
#else
	vec2 bend = texture(page_n, vec3(UV, kind.y)).rg * 2.0 - 1.0;
	float open = texture(page_t, vec3(UV, kind.y)).r;
#endif
	vec4 dyed = part == PART_LINEN ? vec4(0.27, 0.235, 0.18, 1.0) : dye(slot);
	// an army's colour is plain cloth close by and speaks up from far off
	float off = smoothstep(10.0, 55.0, length(VERTEX)) * step(dyed.a, 0.99);
	vec3 c = dyed.rgb * (1.0 + (1.0 - dyed.a) * off);
	float rough;
	float metal = 0.0;
	float shine = 0.5;
	vec2 small = vec2(0.0);
	float worn;
	if (t == SKIN) {
		vec3 bare = texture(skins, vec3(UV2, floor(looks.r * 8.0 + 0.5))).rgb;
		vec3 grow = texture(skins, vec3(UV2, 3.0)).rgb;
		c = mix(bare * c, dye(SLOT_HAIR).rgb * 0.55, clamp(grow.g * 0.85 + grow.b * 1.6 + grow.r * looks.g, 0.0, 0.92));
		// sweat and dirt settle where the skin folds
		worn = texture(grime, UV2 * 2.3 + looks.b * 5.0).r - 0.5;
		c = mix(c, c * vec3(0.56, 0.47, 0.40), clamp((use.r - 0.25 + worn * 1.3) * 1.1 + (1.0 - open) * use.r, 0.0, 0.7));
		rough = 0.47 + worn * 0.2;
		shine = 0.40;
		if (UV2.x < 0.29 && UV2.y > 0.85) {
			c = bare * smoothstep(0.1, 0.7, open);      // his eyes, wet and always clean
			rough = 0.12;
		}
	} else if (t == HIDE) {
		// a horse. The picture says where he goes black at the ends, where a blaze or a hoof is, and how light he is there
		vec3 m = texture(skins, vec3(UV, 4.0)).rgb;
		int marks = int(looks.r * 255.0 + 0.5);                 // white legs, one bit each, then how broad his blaze is
		vec2 uv = UV2 / s.x;
		float tone = texture(tile_t, vec3(uv, float(t))).r / MID[t];
#ifndef FAR
		small = (texture(tile_n, vec3(uv, float(t))).rg * 2.0 - 1.0) * s.y;
#endif
		float h = more.x * 2.2;
		vec3 g1 = texture(grime, UV2 * 0.7 + looks.b * 5.0).rgb;
		vec3 g2 = texture(grime, UV2 * 2.9 + looks.b * 3.0).rgb;
		worn = (g1.r - 0.5) * 0.6 + (g2.r - 0.5) * 0.4;
		float light = m.b * 2.0 - 1.0;
		if (h > 0.5 && h < 1.44 && part < PART_LEGS) {
			// his dapples: plain on a grey, hardly there on a brown horse
			float most = max(c.r, max(c.g, c.b));
			float grey = 1.0 - smoothstep(0.12, 0.40, (most - min(c.r, min(c.g, c.b))) / max(most, 0.001));
			light += (m.g - 0.5) * mix(0.10, 0.50, grey * smoothstep(0.05, 0.20, most));
		}
		c *= 1.0 + light * mix(0.85, 1.25, smoothstep(0.10, 0.35, c.g)) + worn * 0.16;
		c = mix(c, c * vec3(0.10, 0.09, 0.10) + vec3(0.006, 0.005, 0.0045), clamp(m.r * looks.g * 1.25, 0.0, 1.0));
		int leg = part - PART_LEGS;
		float white = 0.0;
		if (leg >= 0) {
			float high = 0.20 + 0.24 * fract(looks.b * (7.0 + float(leg) * 3.7));
			white = float(marks >> leg & 1) * smoothstep(high + 0.025, high - 0.025, h + (g2.r - 0.5) * 0.12);
		} else if (h > 1.44) {
			white = smoothstep(0.0, 0.10, m.g - 1.0 + float(marks >> 4) * 0.075 + (g2.r - 0.5) * 0.05);
		}
		c = mix(c, vec3(0.60, 0.55, 0.48) * (0.85 + light * 0.3), white);
		c *= mix(1.0, tone, 0.55);
		rough = mix(s.z, s.w, clamp(0.9 - tone * 0.5 + worn * 0.8 + use.r * 0.3, 0.0, 1.0));
		shine = 0.26;
		// the short coat shines along the edge
		c *= 1.0 + pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.45;
		if (h < 0.16 && m.g > 0.35) {
			float horn = smoothstep(0.35, 0.65, m.g);
			c = mix(c, mix(vec3(0.050, 0.042, 0.036), vec3(0.30, 0.235, 0.165), leg >= 0 ? float(marks >> leg & 1) : 0.0) * (0.8 + worn), horn);
			rough = mix(rough, 0.55, horn);
			small *= 1.0 - horn;
		}
		c = mix(c, c * vec3(0.72, 0.62, 0.50), clamp(use.r * 0.55 + worn * 0.8, 0.0, 0.7));      // dust and sweat
		if (more.y > 0.98) {
			c = vec3(0.009, 0.0055, 0.004);      // his eye
			rough = 0.13;
			shine = 0.35;
			small = vec2(0.0);
		}
	} else {
		vec2 uv = UV2 / s.x;
		float tone = texture(tile_t, vec3(uv, float(t))).r / MID[t];
#ifndef FAR
		small = (texture(tile_n, vec3(uv, float(t))).rg * 2.0 - 1.0) * s.y;
#endif
		// the same cloth is never the same twice: broad stains and fading, laid over at two sizes
		vec3 g1 = texture(grime, UV2 * 0.9 + more.y * 7.0 + looks.b * 5.0).rgb;
		vec3 g2 = texture(grime, UV2 * 2.7 + more.y * 3.0).rgb;
		worn = (g1.r - 0.5) * 0.55 + (g2.r - 0.5) * 0.35 + (g1.b - 0.5) * 0.25;
		if (slot == SLOT_ARMS) {
			vec2 p = UV2 / (part == PART_SHIELD ? 1.0 : (part == PART_ARM ? 0.55 : (more.y > 0.9 ? 2.3 : mix(0.4, 1.4, use.a))));      // shield, pennon, banner, coat
			c = mix(c, dye(CHARGE).rgb, arms(p, int(looks.a * 32.0 + 0.5)));
			if (part == PART_SHIELD) {
				// sun and rain have bleached the paint, and it is knocked off to the wood along cuts and at the edge
				c = mix(c, vec3(dot(c, vec3(0.35, 0.5, 0.15))), 0.12 + 0.25 * g1.g) * (0.72 + 0.5 * g1.r);
				vec2 cuts = vec2(texture(grime, vec2(UV2.x * 0.7 + UV2.y * 1.1, UV2.y * 7.0 - UV2.x * 4.5) + looks.b * 3.0).g, texture(grime, vec2(UV2.y * 0.8 - UV2.x, UV2.x * 7.5 + UV2.y * 4.0) + looks.b * 7.0).g);
				float chip = max(smoothstep(0.58, 0.74, g2.g + (1.0 - open) * 0.55 + use.g * 0.18), smoothstep(0.70, 0.80, max(cuts.x, cuts.y) + use.g * 0.10));
				c = mix(c, vec3(0.13, 0.075, 0.036), chip * 0.8);
			}
		}
		if (slot == SLOT_BLADE) {
			// bright where it is ground, black from the forge elsewhere
			float ground = smoothstep(0.66, 0.92, open);
			s.zw = mix(vec2(0.42, 0.66), vec2(0.20, 0.40), ground);
			c *= mix(0.26 + 0.3 * open, 1.0, ground);
			worn *= 0.6;
		}
		c *= tone * (1.0 + worn * 0.6);
		if (t == LINEN || t == WOOL) {
			// sun and rain have bleached what stands out, and the dust of the road hangs in the lower part
			float faded = clamp(0.5 + worn * 1.9, 0.0, 1.0);
			c = mix(c * 0.80, mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.20) * 1.20, faded);
			float dust = smoothstep(1.25, 0.30, more.x * 2.2 + (g2.g - 0.5) * 0.7) * (0.10 + use.r * 0.40) * (0.60 + 0.65 * g1.g);
			c = mix(c, vec3(0.165, 0.130, 0.088) * (0.75 + 0.5 * tone), clamp(part == PART_SHIELD ? dust * 0.4 : dust, 0.0, 0.6) * (1.0 - off * 0.7));
		}
		if (t == MAIL) {
			c *= 0.55;      // half of it is holes
		}
		rough = mix(s.z, s.w, clamp(1.0 - tone * 0.7 + worn, 0.0, 1.0));
		if (t == MAIL || t == STEEL) {
			// rust gathers in the hollows
			float rust = clamp((worn - 0.19 + use.g * 0.24) * 1.8 * (0.35 + 1.3 * g2.g) + (1.0 - open) * 0.30, 0.0, 0.7);
			metal = 1.0 - rust * 0.8;
			c = mix(c, c * vec3(0.30, 0.165, 0.09), rust);
			rough = mix(rough, 0.78, rust);
		} else if (t == LEATHER || t == WOOD) {
			shine = 0.40;
		} else {
			// nap catches the light along the edge
			float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			c *= 1.0 + rim * (t == WOOL || t == FUR ? 0.9 : 0.5);
			shine = 0.22;
		}
		if (t != MAIL && t != STEEL) {
			c = mix(c, c * vec3(0.70, 0.60, 0.48), clamp(use.r * 0.7 + worn * 0.9, 0.0, 0.8) * (1.0 - off * 0.7));      // dirt
		}
	}
	if (part != PART_SHIELD && part != PART_ARM) {
		// mud from the ground up, thrown higher in some places than others
		float h = more.x * 2.2;
		float splash = texture(grime, UV2 * 1.9 + looks.b * 3.0).r - 0.5;
		float low = smoothstep(0.16 + use.r * 0.42, 0.015, h + splash * 0.55) * (0.5 + use.r * 0.5);
		c = mix(c, vec3(0.052, 0.036, 0.022) * (0.8 + splash * 0.7), low * 0.86);
		rough = mix(rough, 0.86, low);
		metal *= 1.0 - low * 0.9;
		shine = mix(shine, 0.35, low);
	}
	float blood = part == PART_LINEN ? 0.62 : state.z * 0.85 + use.b;
	if (blood > 0.01) {
		vec2 g = texture(grime, UV2 * 1.6 + vec2(looks.b * 9.0, more.x * 2.0)).rg;
		float wet = smoothstep(1.05 - blood * 0.62, 1.12 - blood * 0.62, g.r * 0.85 + g.g * 0.12 + 0.16 * smoothstep(0.35, 0.62, more.x));
		c = mix(c, c * 0.10 + vec3(0.066, 0.0034, 0.0025), wet * 0.92);
		// it soaks into cloth and stands on skin and steel
		float soaks = t == SKIN || t == MAIL || t == STEEL ? 0.0 : 1.0;
		rough = mix(rough, mix(0.30, 0.58, soaks), wet * 0.8);
		metal *= 1.0 - wet * 0.8;
		shine = mix(shine, mix(0.42, 0.24, soaks), wet);
	}
	// holes, eye slits and the depth under a hem let no light back out
	c *= smoothstep(0.0, 0.24, open) * mix(0.66, 1.0, open);
	// where a surface turns within one point of the picture its shine spreads, or steel far off would glitter
	vec3 dx = dFdx(NORMAL);
	vec3 dy = dFdy(NORMAL);
	rough *= rough;
	rough = pow(rough * rough + min((dot(dx, dx) + dot(dy, dy)) * 0.5, 0.18), 0.25);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = shine;
	// steel is a mirror: only what leans back shows the sky, the rest shows trees, trampled ground and other men
	float sky = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).y;
	ALBEDO = c * mix(1.0, mix(0.25, 1.0, smoothstep(-0.10, 0.60, sky)), metal);
#ifdef WISPS
	BACKLIGHT = c * 0.8;        // light gets through a lock: its back is nearly as bright as its face
#endif
	AO = open;
	AO_LIGHT_AFFECT = 0.30;
	NORMAL_MAP = vec3((bend + small) * 0.5 + 0.5, 1.0);
}
