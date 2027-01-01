shader_type spatial;
render_mode unshaded, cull_disabled;
// A miniature on the car's 3D minimap (minimap_world.gd, build_minimap.py): one of the tourist map's inks a patch, lit flat by a sun that never
// moves, its dark side the same ink gone violet, as the map's are painted.
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : filter_linear_mipmap;   // the real building's own faces
uniform vec3 sun = vec3(0.50, 0.76, -0.42);
const vec3 DUSK = vec3(0.50, 0.42, 0.88);
varying vec3 own;

// A pine that would stand before the car ducks: `seat` is the car (x, z) and the way to the camera; none for what never does.
uniform vec4 seat = vec4(0.0);
float duck(vec2 foot) {
	vec2 r = foot - seat.xy;
	float back = dot(r, seat.zw);
	float side = abs(dot(r, vec2(-seat.w, seat.z)));
	return 1.0 - 0.85 * dot(seat.zw, seat.zw) * (1.0 - smoothstep(7.0, 12.0, side)) * smoothstep(-6.0, 0.0, back) * (1.0 - smoothstep(20.0, 28.0, back));
}

void vertex() {
	VERTEX *= duck(MODEL_MATRIX[3].xz);
	own = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 n = texture(relief, UV).rgb * 2.0 - 1.0;
	n = length(n) < 0.4 ? normalize(own) : normalize(mat3(MODEL_MATRIX) * vec3(n.x, n.z, -n.y));   // baked with z up
	ALBEDO = texture(ink, UV, -0.7).rgb * mix(DUSK, vec3(1.0), smoothstep(0.10, 0.26, dot(n, sun)));
}
