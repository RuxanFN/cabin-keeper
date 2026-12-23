shader_type spatial;
render_mode cull_back;
// Maplewood Falls' open water (town.gd, models from town_map.py): the river, the plunge pool, the open patch of the lake
// and the stream above the falls; with `falls` on, the falls' curtain. Lit by the engine, so the sky and the lamps show in
// it. Every open water ripples with the weather's wind (water.gdshaderinc). The river flows downstream (run_water.gdshaderinc), so its ripples run downstream; still water (no UVs)
// ripples slowly in world space. The falls are white streaks pouring down over a pale blue sheet.

#include "res://shaders/run_water.gdshaderinc"
uniform vec4 deep : source_color = vec4(0.08, 0.16, 0.21, 1.0);
uniform vec4 shallow : source_color = vec4(0.32, 0.46, 0.52, 1.0);
uniform float flow = 0.0;    // UV v per second: 0 still water (world-space ripples)
uniform float falls = 0.0;   // 1: the falls' curtain
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (falls > 0.5) {
		float down = rw_down(UV);   // 0 at the lip, 2 where it lands
		vec4 c = rw_falls(vec2(UV.x, down), TIME * 1.28, smoothstep(1.75, 2.0, down));   // churned white where it lands
		ALBEDO = c.rgb;
		ROUGHNESS = 0.3;
		NORMAL_MAP = vec3(0.5 + (c.a - 0.5) * 0.5, 0.5, 1.0);
		EMISSION = ALBEDO * 0.04;   // keeps it readable at night
	} else {
		// the wind's ripples on every water (water.gdshaderinc); the river adds its own current running down its UV v
		vec3 r = wq_ripples(wp.xz, TIME, 0.6, length(fwidth(wp.xz)));
		float wk = wq_wind_k();
		vec2 g = r.yz * (0.08 + 0.14 * wk);
		float tone = r.x + 0.5;
		if (flow > 0.0) {
			vec3 w = rw_river(vec2(UV.x, rw_down(UV)), TIME * flow, TIME);
			tone = w.x;
			NORMAL_MAP = normalize(vec3(-(vec2(w.y, -w.z) + g), 1.0)) * 0.5 + 0.5;
		} else {
			vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
			NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		}
		ALBEDO = mix(deep.rgb, shallow.rgb, tone * 0.35);
		ROUGHNESS = 0.05 + 0.05 * wk;
		SPECULAR = 0.6;
	}
}
