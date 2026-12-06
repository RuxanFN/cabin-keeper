shader_type spatial;
// The drive's far scenery (road_vista.glb: the valley's lake, the layered ridges, the fog bands; and the far village). The
// night fog (sky.gd's fog quad, ck_fog) hides everything past about 60 m, so these draw after that quad (in the transparent
// pass, alpha 1) and haze themselves toward the same colour at haze_k of its density, capped so the peaks always read.
// band > 0 makes a soft fog band instead: the fog colour, fading in and out between band_lo and band_hi (world height).
render_mode cull_disabled, depth_draw_always, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float sky_glow = 0.0;   // snow: a glow that follows the sky's brightness (reads backlit by day, dark at night)
uniform float facet = 0.0;   // ridges: toon facet light, and how much light a face turned away still gets (see light())
uniform float haze_k = 0.3;
uniform float haze_max = 0.85;
uniform float band = 0.0;
uniform float band_lo = 0.0;
uniform float band_hi = 1.0;
// massif > 0: a range of 3D mountains. Snow on the faces that look up, bare rock on the steep ones, under a jagged snow line
// (snow_line, world height, with noise); no night fog, only a thin haze low at the feet (foot_lo..foot_hi) and a fixed
// aerial-perspective tint toward the sky's horizon colour (far_tint, the far rings).
uniform float massif = 0.0;
uniform vec3 snow_col : source_color = vec3(0.95, 0.97, 1.0);
uniform float snow_line = 60.0;
uniform float snow_jag = 40.0;
uniform float foot_lo = -20.0;
uniform float foot_hi = 40.0;
uniform float far_tint = 0.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	float haze = min(1.0 - exp(-k * k), haze_max);
	if (band > 0.0) {
		float t = clamp((wp.y - band_lo) / (band_hi - band_lo), 0.0, 1.0);
		ALBEDO = vec3(0.0);
		EMISSION = ck_fog.rgb * 1.08;
		ALPHA = band * smoothstep(0.0, 0.4, t) * smoothstep(1.0, 0.5, t);
	} else if (massif > 0.0) {
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float nz = vnoise(wp.xz * 0.011) * 0.65 + vnoise(wp.xz * 0.045) * 0.35;
		float line = snow_line + (nz - 0.5) * snow_jag * 2.0;
		// above the line most faces hold snow, below it only the near-flat ledges; a steep face stays rock either way
		float need = mix(0.88, 0.5, smoothstep(line - 10.0, line + 10.0, wp.y)) + (nz - 0.5) * 0.12;
		float snow = step(need, wn.y);
		vec3 rock = albedo.rgb * (0.85 + 0.25 * vnoise(wp.xz * 0.03));
		ALBEDO = mix(rock, snow_col, snow);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		EMISSION = snow_col * snow * 0.035;   // moonlit snow glows softly; nothing by day next to the sun
		ALPHA = 1.0;
		float feet = 1.0 - smoothstep(foot_lo, foot_hi, wp.y + (vnoise(wp.xz * 0.02) - 0.5) * (foot_hi - foot_lo) * 0.5);
		FOG = vec4(ck_fog.rgb, clamp(feet + far_tint, 0.0, 1.0));   // feet melt into the near fog
	} else {
		ALBEDO = albedo.rgb;
		if (facet > 0.0) {   // facets keep their shape in shade too: tops and one side a little paler
			vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			ALBEDO *= 0.74 + 0.28 * wn.y + 0.12 * wn.x;
		}
		EMISSION = emission * emission_energy + albedo.rgb * sky_glow * dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11));
		ALPHA = 1.0;
		FOG = vec4(ck_fog.rgb, haze);
	}
}

// Faceted, a little toon: a face turned to the sun (or moon) is lit almost fully, one turned away falls off fast, so every
// peak reads as a lit flank and a shaded one even when the light is high or behind the range.
void light() {
	float nl = dot(NORMAL, LIGHT);
	float lo = massif > 0.0 ? (ALBEDO.b > 0.8 ? 0.5 : 0.3) : facet;   // shaded snow stays pale blue, shaded rock dark
	float k = (facet > 0.0 || massif > 0.0) ? mix(lo, 1.0, smoothstep(-0.05, 0.3, nl)) : max(nl, 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * k / PI;
}
