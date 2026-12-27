// What the battle has spilt and what it has burnt, as gore.gd draws it.

uniform sampler2D gore : filter_linear, repeat_disable;
uniform vec2 gore_span = vec2(1.0);

// how much blood lies here, and how black it is burnt
vec2 spilt_at(vec2 p) {
	vec2 at = p.yx / (gore_span.yx * 2.0) + 0.5;
	return textureLod(gore, at, 0.0).rg * step(max(abs(at.x - 0.5), abs(at.y - 0.5)), 0.499);
}

const vec3 WET = vec3(0.050, 0.0022, 0.0016);         // blood lying deep
const vec3 CHAR = vec3(0.011, 0.0098, 0.0088);
