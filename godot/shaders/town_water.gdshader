shader_type spatial;
render_mode cull_back;
// Maplewood Falls' open water (town.gd, models from town_map.py): the river, the plunge pool, the open patch of the lake
// and the stream above the falls; with `falls` on, the falls' curtain. Lit by the engine, so the sky and the lamps show in
// it. The river flows along its UV v (metres / 6 down the stream), so its ripples run downstream; still water (no UVs)
// ripples slowly in world space. The falls are white streaks pouring down over a pale blue sheet.

uniform vec4 deep : source_color = vec4(0.08, 0.16, 0.21, 1.0);
uniform vec4 shallow : source_color = vec4(0.32, 0.46, 0.52, 1.0);
uniform float flow = 0.0;    // UV v per second: 0 still water (world-space ripples)
uniform float falls = 0.0;   // 1: the falls' curtain
varying vec3 wp;

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (falls > 0.5) {
		float t = TIME;
		float s = vn(vec2(UV.x * 16.0, UV.y * 2.5 - t * 3.2)) * 0.6 + vn(vec2(UV.x * 37.0, UV.y * 6.0 - t * 5.0)) * 0.4;
		float foam = smoothstep(0.75, 1.0, UV.y);   // churned white where it lands
		ALBEDO = mix(vec3(0.62, 0.76, 0.84), vec3(0.96, 0.98, 1.0), clamp(smoothstep(0.38, 0.72, s) + foam, 0.0, 1.0));
		ROUGHNESS = 0.3;
		NORMAL_MAP = vec3(0.5 + (s - 0.5) * 0.5, 0.5, 1.0);
		EMISSION = ALBEDO * 0.04;   // keeps it readable at night
	} else {
		vec2 p = flow > 0.0 ? vec2(UV.x * 3.0, UV.y * 6.0 - TIME * flow * 6.0) : wp.xz * 0.6 + vec2(TIME * 0.05, TIME * 0.03);
		float a = vn(p * vec2(1.0, 1.6));
		float b = vn(p * 2.3 + vec2(3.1, -TIME * 0.2));
		ALBEDO = mix(deep.rgb, shallow.rgb, (a * 0.6 + b * 0.4) * 0.35);
		ROUGHNESS = 0.05;
		SPECULAR = 0.6;
		NORMAL_MAP = normalize(vec3((a - 0.5) * 0.7, (b - 0.5) * 0.7, 1.0)) * 0.5 + 0.5;
	}
}
