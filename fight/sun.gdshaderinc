// Where the lamp stands (world.gd, _setup_environment), for those that have to know it outside of light().
const vec3 TO_SUN = vec3(-0.599, 0.682, -0.419);

// how far a lens looks into the sun, through whatever is lit from behind: 0 with the sun at its back, 1 straight at it
float into_sun(vec3 view, mat4 view_matrix) {
	return smoothstep(0.10, -0.85, dot(view, (view_matrix * vec4(TO_SUN, 0.0)).xyz));
}
