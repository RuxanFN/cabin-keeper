shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// A cobweb (scripts/cobwebs.gd). COLOR: r how free a spot is to sway, g the thread's own number, b how far from the corner.
uniform float own = 0.0;
uniform float torn = 0.0;     // 0 whole .. 1 gone
uniform vec3 to;              // where it is pulled as it tears, in its own space
varying float bit;

void vertex() {
	float t = TIME * 0.9 + own;
	VERTEX += COLOR.r * vec3(sin(t + VERTEX.z * 5.0), 0.6 * sin(t * 1.3 + VERTEX.x * 6.0), cos(t * 0.8 + VERTEX.x * 5.0)) * 0.012;
	// the outer threads let go first and gather on the straw
	float k = smoothstep(0.0, 0.55, torn * 1.5 - (1.0 - COLOR.b) * 0.5 - COLOR.g * 0.12);
	VERTEX = mix(VERTEX, to + (VERTEX - to) * 0.16, k * 0.9);
	VERTEX.y -= torn * torn * 0.22;
	bit = COLOR.g;
}

void fragment() {
	if (torn > 0.55 + 0.45 * bit) {
		discard;
	}
	ALBEDO = vec3(0.86, 0.83, 0.78);
	EMISSION = vec3(0.15, 0.13, 0.105);   // thin threads catch what light there is
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
