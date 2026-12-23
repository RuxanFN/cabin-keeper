shader_type spatial;
render_mode cull_back;
// Maplewood Falls' open water (town.gd, models from town_map.py): the river, the plunge pool, the open patch of the lake
// and the stream above the falls; with `falls` on, the falls' curtain. Lit by the engine, so the sky and the lamps show in
// it. Every open water ripples with the weather's wind (water.gdshaderinc). The river flows along its UV v (metres / 6 down the stream), so its ripples run downstream; still water (no UVs)
// ripples slowly in world space. All of it is clay: thick bands, foam pressed along the banks, falls in ropes (clay_water.gdshaderinc).

#include "res://shaders/water.gdshaderinc"
#include "res://shaders/clay_water.gdshaderinc"
uniform float wide = 8.8;    // the strip's width in metres, and how much of it each bank's ice covers
uniform float bank = 2.3;
uniform vec3 centre = vec3(0.0);   // still water: where the falls land (world x, z), and how far the rings go
uniform float flow = 0.0;    // UV v per second: 0 still water (world-space ripples)
uniform float falls = 0.0;   // 1: the falls' curtain
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (falls > 0.5) {
		vec4 c = cw_falls(vec2(UV.x * 5.0, UV.y * 5.6) * 1.3, TIME, 5.0);
		float foam = smoothstep(0.78, 0.98, UV.y + 0.12 * (c.a - 0.5));   // churned white where it lands
		ALBEDO = mix(c.rgb, CW_FOAM, foam);
		ROUGHNESS = 0.35;
		NORMAL_MAP = vec3(0.5 + (c.a - 0.5) * 0.6, 0.5, 1.0);
		EMISSION = ALBEDO * 0.04;   // keeps it readable at night
	} else {
		// the wind's ripples on every water (water.gdshaderinc); the river adds its own current running down its UV v
		vec3 r = wq_ripples(wp.xz, TIME, 0.6, length(fwidth(wp.xz)));
		float wk = wq_wind_k();
		vec2 g = r.yz * (0.08 + 0.14 * wk);
		vec4 c;
		if (flow > 0.0) {
			vec2 p = vec2(UV.x * 3.0, UV.y * 6.0 - TIME * flow * 6.0);
			vec3 a = wq_noise(p * vec2(1.0, 1.6));
			vec3 b = wq_noise(p * 2.3 + vec2(3.1, -TIME * 0.2));
			c = cw_river(UV, wide, bank, TIME, flow * 6.0);
			NORMAL_MAP = normalize(vec3(-(a.yz * 0.06 + b.yz * 0.05 + g), 1.0)) * 0.5 + 0.5;
		} else {
			c = cw_still(wp.xz, centre, TIME);
			vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
			NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		}
		ALBEDO = c.rgb;
		ROUGHNESS = 0.22 + 0.05 * wk;
		SPECULAR = 0.5;
	}
}
