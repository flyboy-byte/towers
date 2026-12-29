// What bark and leaf have in common: the wind, the change from a heavy tree to a light one, and stepping aside for the lens.

#include "res://sun.gdshaderinc"

uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform float range_from = -1.0;       // metres from the lens at which this weight comes in
uniform float range_to = 100000.0;     // and at which it goes
uniform vec3 seen = vec3(0.0);         // what the lens is looking at
uniform float wind = 1.0;
uniform bool shadow_only = false;
uniform vec2 crown = vec2(12.0, 4.0);  // how tall the tree is, and how far its boughs reach

uniform vec2 field = vec2(0.0);        // the battlefield, from its middle to its sides: trees on it open up for whoever looks down

varying flat float share;              // how much of this weight is drawn, while two weights change places
varying flat float gone;               // how much of it has stepped aside for the lens
varying vec3 place;

const float TURNOVER = 2.5;

// near the edge of its range a weight gives up one point of the picture after another, and its neighbour takes the same
// points on. positive: it draws the points whose number is below this; negative: those above
float weight_share(vec3 at, vec3 eye) {
	float d = distance(at, eye);
	if (d > range_to - TURNOVER) {
		return smoothstep(range_to - TURNOVER, range_to + TURNOVER, d) - 1.001;
	}
	return range_from > 0.0 ? smoothstep(range_from - TURNOVER, range_from + TURNOVER, d) : 1.0;
}

// the whole tree leans and comes back, and leans further in a gust. root: where it stands
vec3 sway(vec3 p, vec3 root, float high) {
	float t = TIME * 0.5;
	float gust = textureLod(drift, root.xz * 0.004 - vec2(t * 0.03, t * 0.011), 0.0).r;
	float bend = max(p.y, 0.0) / max(high, 1.0);
	float k = bend * bend * (0.05 + 0.20 * gust) * wind;
	float phase = root.x * 0.13 + root.z * 0.17;
	return p + vec3(sin(t * 2.3 + phase) + 0.8, 0.0, cos(t * 1.9 + phase * 1.3) * 0.6) * k;
}

float grain(vec2 at) {
	return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
}

// a tree that stands between the lens and the fight steps aside, the whole of it: 0 when it is there, 1 when it is gone.
// size: how tall it is and how far its boughs reach
float aside(vec3 root, vec2 size, vec3 eye) {
	vec3 line = seen - eye;
	float far = length(line);
	float level = dot(line.xz, line.xz);
	if (far < 0.5) {
		return 0.0;
	}
	// where the line of sight passes the stem, and how high
	float t = level < 0.01 ? 1.0 : clamp(dot(root.xz - eye.xz, line.xz) / level, 0.0, 1.0);
	vec3 pass = eye + line * t;
	float h = (pass.y - root.y) / size.x;
	float room = 0.6 + far * t * 0.09;
	float reach = room + 0.4 + size.y * smoothstep(0.0, 0.30, h) * (1.0 - 0.7 * smoothstep(0.55, 1.0, h));
	return (1.0 - smoothstep(reach * 0.85, reach * 1.08, distance(pass.xz, root.xz)))
			* (1.0 - smoothstep(room * 0.4, room * 1.2, pass.y - root.y - size.x)) * smoothstep(0.96, 0.88, t);
}

// Seen from above, a wood on the battlefield shows who is in it: its crowns thin out and trunks and shade stay. It goes by
// the place and the lens alone, never by who stands there, or it would give away an ambush. From low down the wood is whole
float opened(vec3 root, vec3 eye) {
	vec2 out_of = abs(root.xz) - field;
	return field.x > 0.0 && max(out_of.x, out_of.y) < 0.0 ? smoothstep(5.5, 10.0, eye.y - root.y) : 0.0;
}

// two weights share the points of the picture between them; and a tree that steps aside goes twig by twig, each by its own
// chance, or point by point where own is below 0
bool hidden(vec2 at, float own) {
	float g = grain(at);
	return (share > 0.0 ? g > share : g < 1.0 + share) || (own < 0.0 ? fract(g + 0.37) : own) < gone;
}

// no two trees, and no two twigs, are quite the same green
vec3 own_green(vec3 root, float chance, bool needles) {
	vec3 own = textureLod(drift, root.xz * 0.013 + 0.2, 0.0).rgb;
	float h = fract(sin(dot(root.xz, vec2(12.9, 78.2))) * 43758.5);
	float warm = clamp((own.r - 0.5) * 1.1 + (h - 0.45) * 0.6 + (chance - 0.5) * 0.35, -0.18, 0.55) * (needles ? 0.35 : 1.0);
	return vec3(1.0 + warm * 0.55, 1.0 + warm * 0.12, 1.0 - warm * 0.35) * (0.94 + 0.22 * (fract(h * 7.7) - 0.5) + 0.12 * (chance - 0.5));
}
