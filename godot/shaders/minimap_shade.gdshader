shader_type spatial;
render_mode unshaded, cull_disabled;
// The shadow of a miniature (minimap_mini.gdshader's next pass): itself laid flat on the snow, away from the same sun.
uniform vec3 sun = vec3(0.50, 0.76, -0.42);
uniform vec3 tone : source_color = vec3(0.66, 0.74, 0.91);

// A pine that would stand before the car ducks: `seat` is the car (x, z) and the way to the camera; none for what never does.
uniform vec4 seat = vec4(0.0);
float duck(vec2 foot) {
	vec2 r = foot - seat.xy;
	float back = dot(r, seat.zw);
	float side = abs(dot(r, vec2(-seat.w, seat.z)));
	return 1.0 - 0.85 * dot(seat.zw, seat.zw) * (1.0 - smoothstep(7.0, 12.0, side)) * smoothstep(-6.0, 0.0, back) * (1.0 - smoothstep(20.0, 28.0, back));
}

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX * duck(MODEL_MATRIX[3].xz), 1.0)).xyz;
	p.xz -= sun.xz / sun.y * max(p.y, 0.0);
	p.y = 0.36;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	ALBEDO = tone;
}
