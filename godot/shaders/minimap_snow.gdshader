shader_type spatial;
render_mode unshaded, cull_disabled;
#include "minimap_land.gdshaderinc"
// The snow of the car's minimap: the valley's real ground, its sun and its shadows laid flat in three inks (build_minimap_land.py).
uniform sampler2D light : filter_linear_mipmap, repeat_disable;
uniform vec3 snow : source_color = vec3(0.953, 0.965, 0.988);
uniform vec3 shade : source_color = vec3(0.57, 0.65, 0.87);
uniform vec3 hour : source_color = vec3(1.0);   // the hour (MinimapWorld.light)
varying vec3 at;

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at.x, fold(at.y, at.xz), at.z, 1.0);
}

void fragment() {
	float l = texture(light, (at.xz - land.xy) / land.zw / vec2(textureSize(heights, 0))).r;
	ALBEDO = mix(shade, snow, l) * (0.975 + 0.05 * grain(at.xz * 2.2)) * hour;
}
