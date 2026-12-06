shader_type spatial;
// The drive's far scenery (road_vista.glb: the valley's lake, the layered ridges, the fog bands; and the far village). The
// night fog (sky.gd's fog quad, ck_fog) hides everything past about 60 m, so these draw after that quad (in the transparent
// pass, alpha 1) and haze themselves toward the same colour at haze_k of its density, capped so the peaks always read.
// band > 0 makes a soft fog band instead: the fog colour, fading in and out between band_lo and band_hi (world height).
render_mode cull_disabled, depth_draw_always, shadows_disabled;

global uniform vec4 ck_fog;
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
varying float wy;

void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float k = ck_fog.a * haze_k * length(VERTEX);
	float haze = min(1.0 - exp(-k * k), haze_max);
	if (band > 0.0) {
		float t = clamp((wy - band_lo) / (band_hi - band_lo), 0.0, 1.0);
		ALBEDO = vec3(0.0);
		EMISSION = ck_fog.rgb * 1.08;
		ALPHA = band * smoothstep(0.0, 0.4, t) * smoothstep(1.0, 0.5, t);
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
	float k = facet > 0.0 ? mix(facet, 1.0, smoothstep(-0.05, 0.3, nl)) : max(nl, 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * k / PI;
}
