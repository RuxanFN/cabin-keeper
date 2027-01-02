shader_type spatial;
render_mode cull_back, shadows_disabled;
// Shop and house windows you see through (scripts/reflections.gd glass): the room stays, with a faint mirror of the street and sky over it,
// more the more you look along the pane. Lit by the engine, so the street lamps still spark in it.
#include "res://shaders/water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;
#include "res://shaders/mirror.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.81, 0.89, 0.92, 1.0);

void fragment() {
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 r = reflect(-v, n);
	float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
	ALPHA = 0.08 + 0.18 * f;
	EMISSION = mirror_sky(r * vec3(1.0, 2.2, 1.0)) * (0.17 + 0.45 * f) / ALPHA;   // over ALPHA: the glass is thin, its shine is not
}
