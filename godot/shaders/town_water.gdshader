shader_type spatial;
render_mode cull_back;
// Maplewood Falls' open water (town.gd, models from town_map.py): the river, the plunge pool, the open patch of the lake
// and the stream above the falls (the falls themselves: falls_water.gdshader). Lit by the engine, so the sky and the lamps show in
// it. Every open water ripples with the weather's wind (water.gdshaderinc). The river flows downstream (run_water.gdshaderinc), so its ripples run downstream; still water (no UVs)
// ripples slowly in world space.

#include "res://shaders/run_water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;
#include "res://shaders/mirror.gdshaderinc"
uniform vec4 deep : source_color = vec4(0.08, 0.16, 0.21, 1.0);
uniform vec4 shallow : source_color = vec4(0.32, 0.46, 0.52, 1.0);
uniform float flow = 0.0;    // UV v per second: 0 still water (world-space ripples)
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// the wind's ripples on every water (water.gdshaderinc); the river adds its own current running down its UV v
	vec3 r = wq_ripples(wp.xz, TIME, 0.6, length(fwidth(wp.xz)));
	float wk = wq_wind_k();
	vec2 g = r.yz * (0.08 + 0.14 * wk);
	float tone = r.x + 0.5;
	if (flow > 0.0) {
		vec3 w = rw_river(vec2(UV.x, rw_down(UV)), TIME * flow, TIME);
		tone = w.x;
		g += vec2(w.y, -w.z);
		NORMAL_MAP = normalize(vec3(-g, 1.0)) * 0.5 + 0.5;
	} else {
		vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
	ALBEDO = mix(deep.rgb, shallow.rgb, tone * 0.35);
	ROUGHNESS = 0.05 + 0.05 * wk;
	SPECULAR = 0.6;
	EMISSION = mirror_at(wp, normalize(CAMERA_POSITION_WORLD - wp), normalize(vec3(-g.x, 1.0, -g.y)));
}
