shader_type spatial;
render_mode unshaded, cull_disabled;
// The snow, roads and water of the car's minimap: flat inks (the corners' colours) with the map's paper grain in them.
uniform vec3 hour : source_color = vec3(1.0);   // the hour (MinimapWorld.light)
varying vec3 at;

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb * (0.975 + 0.05 * grain(at.xz * 2.2)) * hour;
}
