// What lies where: turf, mud, gravel and the rest, as shares that add up to one. The ground draws it and the grass
// grows by it, so they always agree. terrain.gd draws the plans.

// the shares of the ten grounds, in the order terrain.gd names them. Not a list: one that is asked by number lives in slow
// memory, and this is asked at every point of the picture
struct Shares {
	vec4 a;
	vec4 b;
	vec2 c;
};
#define TURF a.x
#define DRY a.y
#define LITTER a.z
#define NEEDLES a.w
#define EARTH b.x
#define MUD b.y
#define GRAVEL b.z
#define SAND b.w
#define ROCK c.x
#define STUBBLE c.y
// lays one ground over all the others
#define OVER(what, much) { float t_ = clamp(much, 0.0, 1.0); w.a *= 1.0 - t_; w.b *= 1.0 - t_; w.c *= 1.0 - t_; w.what += t_; }

uniform sampler2D plan_a : filter_linear, repeat_disable;     // metres from a road / 8, from the shore / 16 + a half, wood, bare rock
uniform sampler2D plan_b : filter_linear, repeat_disable;     // bare earth, mud, gravel, room for grass
uniform float plan_span = 150.0;                              // metres from the middle to the edge of the plans
uniform float plan_cells = 300.0;
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear : filter_linear, repeat_disable;       // where men have trodden, and how deep inside a ditch
uniform vec2 wear_span = vec2(1.0);
uniform vec2 field = vec2(55.0, 45.0);                        // the fighting ground
uniform float conifers = 0.0;                                 // how much of the wood is pine
uniform sampler2D country : filter_linear, repeat_enable;     // the fields, hedges and woods beyond
uniform vec2 country_shift = vec2(0.0);
uniform float wooded = 0.6875;                                // fields whose number is above this are woods
uniform float farmed = 1.0;                                   // is the land round about ploughed?
uniform vec4 river = vec4(0.0);                               // beyond the plans: 0 none, 1 it winds, 2 it is all but straight; its middle; half its width; where it begins to bend

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// the land round about: red says which field a place is in, green how far from its hedge / 16, blue a number of its own
vec3 plot_at(vec2 p) {
	return textureLod(country, (p + country_shift) / 2048.0, 0.0).rgb;
}

// as World.stream_z has it
float stream_z(float x) {
	if (river.x > 1.5) {
		float out_ = max(0.0, abs(x) - river.w);
		return sin(out_ * 0.05) * min(out_ * 0.08, 2.8);
	}
	return river.y + sin(x * 0.042 + 0.45) * 4.2 + clamp(x * 0.055, -3.5, 4.5);
}

vec2 plan_at(vec2 p) {
	return (p / (2.0 * plan_span) + 0.5) * ((plan_cells - 1.0) / plan_cells) + 0.5 / plan_cells;
}

// p: x and z in the world. room: may grass stand here. lush: 0 parched to 1 rank
void lies(vec2 p, out Shares w, out float room, out float lush, out float trod) {
	vec3 broad = textureLod(drift, p * 0.0097, 0.0).rgb;
	vec3 close = textureLod(drift, p.yx * 0.083 + 0.31, 0.0).rgb;
	vec3 fine = textureLod(drift, p * 0.47 + 0.13, 0.0).rgb;       // frays every edge
	vec2 q = p + (close.gb - 0.5) * 1.2 + (fine.rg - 0.5) * 0.7;
	float inside = step(max(abs(p.x), abs(p.y)), plan_span);
	vec4 a = mix(vec4(1.0, 1.0, 0.0, 0.0), textureLod(plan_a, plan_at(q), 0.0), inside);
	vec4 b = mix(vec4(0.0, 0.0, 0.0, 1.0), textureLod(plan_b, plan_at(q), 0.0), inside);
	float road = a.r * 8.0;
	float shore = (a.g - 0.5) * 16.0;
	if (river.x > 0.5 && inside < 0.5) {
		shore = min(shore, abs(q.y - stream_z(q.x)) - river.z);
	}
	lush = clamp(0.5 + (broad.r - 0.5) * 1.1 + (close.r - 0.5) * 0.5, 0.0, 1.0);
	room = b.a;
	w.a = vec4(1.0, 0.0, 0.0, 0.0);
	w.b = vec4(0.0);
	w.c = vec2(0.0);
	OVER(DRY, smoothstep(0.50, 0.12, lush + (close.b - 0.5) * 0.4 + (fine.b - 0.5) * 0.35) * 0.8)
	// fields and woods round about, never where they fight
	vec2 out_by = abs(p) - field;
	float away = smoothstep(4.0, 9.0, max(out_by.x, out_by.y) + (close.r - 0.5) * 4.0);
	float grove = 0.0;
	if (away > 0.0) {
		vec3 plot = plot_at(p);
		float hedge = plot.g * 16.0 + (close.g - 0.5) * 1.2;
		float edge = smoothstep(1.6, 2.8, hedge);
		grove = away * step(wooded, plot.r) * smoothstep(-0.5, 1.5, hedge);
		float crop = away * edge * farmed * (1.0 - step(wooded, plot.r)) * (1.0 - smoothstep(0.05, 0.3, a.b)) * smoothstep(3.0, 7.0, shore);
		crop *= step(0.625, plot.b);
		if (crop > 0.0) {
			// a field lies in strips, each some man's own: corn cut, or fallow, with a balk of grass between
			float number = floor(plot.r * 32.0);
			float angle = number * 2.4;
			float across = dot(p, vec2(-sin(angle), cos(angle))) / 9.0 + (broad.g - 0.5) * 0.5;
			float own = hash2(vec2(floor(across), number)).x;
			float balk = smoothstep(0.88, 0.97, abs(fract(across) - 0.5) * 2.0 + (close.r - 0.5) * 0.16);
			crop *= (1.0 - balk) * step(own, 0.64);
			OVER(STUBBLE, crop)
			room *= 1.0 - crop * 0.4;
			lush = mix(mix(lush, own * 1.3 - 0.4, step(0.64, own)), -0.1, crop);
		}
		lush = mix(lush, 0.25 + 0.9 * fract(plot.r * 7.7), away * edge * 0.6);
	}
	float wood = max(a.b, grove);
	float pines = smoothstep(0.35, 0.65, conifers + (broad.g - 0.5) * 0.9);
	OVER(LITTER, smoothstep(0.12, 0.55, wood + (close.g - 0.5) * 0.35) * (1.0 - pines))
	OVER(NEEDLES, smoothstep(0.12, 0.55, wood + (close.g - 0.5) * 0.35) * pines)
	OVER(ROCK, smoothstep(0.35, 0.62, a.a + (close.b - 0.5) * 0.5))
	OVER(EARTH, smoothstep(0.25, 0.75, b.r + (close.b - 0.5) * 0.7))
	// a cart road: two ruts, and grass that hangs on between them
	float ragged = (close.r - 0.5) * 0.7 + (fine.r - 0.5) * 1.1;
	float bed = 1.0 - smoothstep(1.15, 2.35, road + ragged);
	float crown = (1.0 - smoothstep(0.12, 0.50, road + ragged * 0.35)) * smoothstep(0.40, 0.62, lush + close.g * 0.2);
	OVER(EARTH, bed * (1.0 - crown * 0.8))
	float rut = 1.0 - smoothstep(0.12, 0.40, abs(road - 0.80 + (fine.g - 0.5) * 0.3));
	OVER(GRAVEL, bed * (1.0 - crown) * smoothstep(0.50, 0.95, fine.b * 0.6 + close.b * 0.5) * 0.55)
	OVER(MUD, bed * rut * smoothstep(0.74, 1.06, close.g + broad.b * 0.35) * 0.8)
	// what grows beside it is trodden and cropped
	lush *= 1.0 - 0.45 * (1.0 - smoothstep(2.0, 5.0, road + ragged));
	OVER(MUD, smoothstep(0.30, 0.70, b.g + (close.r - 0.5) * 0.6))
	OVER(GRAVEL, smoothstep(0.30, 0.70, b.b + (close.r - 0.5) * 0.6))
	// the river's edge: mud, then sand and pebbles under water
	OVER(MUD, 1.0 - smoothstep(0.35, 1.5, shore + (close.b - 0.5) * 1.6))
	OVER(SAND, (1.0 - smoothstep(-0.5, 0.35, shore + (close.b - 0.5) * 1.4)) * (1.0 - smoothstep(0.30, 0.70, b.b)))
	room *= smoothstep(0.4, 1.3, shore) * (1.0 - bed * (1.0 - crown * 0.6)) * (0.55 + 0.45 * smoothstep(1.8, 4.0, road + ragged));
	// and what the battle has done
	vec2 at = p.yx / (wear_span.yx * 2.0) + 0.5;
	vec2 worn = textureLod(wear, at, 0.0).rg * step(max(abs(at.x - 0.5), abs(at.y - 0.5)), 0.499);
	trod = max(worn.r, smoothstep(0.12, 0.45, worn.g + (close.r - 0.5) * 0.3) * 0.42);      // the diggers' own feet
	room *= step(worn.g, 0.47);
	float churned = trod + (close.b - 0.5) * 0.45 * smoothstep(0.02, 0.2, trod);
	OVER(EARTH, smoothstep(0.16, 0.42, churned) * 0.75 * (1.0 - w.MUD))
	OVER(MUD, smoothstep(0.34, 0.72, churned))
}
