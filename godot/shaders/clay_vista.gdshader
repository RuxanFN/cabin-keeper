shader_type spatial;
// The fishing village's clay (fishing_village.gd): the baked colour and normal map lit like any other clay, but drawn after the night
// fog's quad and hazed on its own, like vista.gdshader, so the village still shows from the lookout.
render_mode cull_back, depth_draw_always;
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "clay_detail.gdshaderinc"
#include "clay_snow.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rough = 0.8;
uniform float shine = 0.0;   // 1: car paint that mirrors the sky (highway_traffic.gd, car_shine.gd), but not the snow on it
uniform float haze_k = 0.18;
uniform float haze_max = 0.7;
uniform float haze_from = 0.0;   // m from the eye that stay clear
uniform vec3 lamp_color : source_color = vec3(1.0, 0.74, 0.36);
uniform float lamplight = 0.0;   // the bridge's string lights on its stone, baked in UV2.x (build_viaduct.py lit); 0 for everything else
uniform float turned = 0.0;   // the least light on a face turned from the sun or moon, thrown back by the snow all round, as vista.gdshader's rock has: without it the highway's stone, always in its own shade, was black
varying vec3 cp;   // the model's own space, in metres
varying vec3 cn;
varying vec3 w_at;
varying float v_snow;   // how much of this pixel is snow, for light()

void vertex() {
	cp = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	cn = NORMAL;
	w_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (cp.y < LOW) {
		float dy = clay_dent(albedo_tex, UV, w_at);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, dy, 0.0);
		w_at.y += dy;
	}
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	float k = clay_snow(col);
	vec3 n = normalize(cn);
	vec3 was = n;
	clay_detail(cp, n, col, length(VERTEX), 1.0 - k);
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	vec3 add = normalize(MODEL_NORMAL_MATRIX * n) - normalize(MODEL_NORMAL_MATRIX * was);
	NORMAL = normalize(normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z) + (VIEW_MATRIX * vec4(add, 0.0)).xyz);
	float r = rough;
	v_snow = k;
	if (k > 0.0) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		vec3 glow;
		clay_to_snow(k, w_at, cp.y < LOW, CAMERA_POSITION_WORLD, col, wn, r, glow);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		EMISSION = glow;
	}
	EMISSION += col * lamp_color * (UV2.x * lamplight);
	ALBEDO = col;
	ROUGHNESS = mix(r, 0.3, shine * (1.0 - k));
	SPECULAR = mix(0.35, 0.6, shine * (1.0 - k));
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float haze = ck_fog.a * ck_fog_drive.x * haze_k * max(length(VERTEX) - haze_from, 0.0);
	FOG = vec4(fogc, min(1.0 - exp(-haze * haze), haze_max));
}

void light() {
	vec3 d, f;
	float dg;
	clay_light(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, METALLIC, 0.0196, d, dg, f);
	d = max(d * ATTENUATION, LIGHT_IS_DIRECTIONAL ? vec3(0.76, 0.88, 1.12) * turned / PI : vec3(0.0));   // cool in the shade, like the rock
	DIFFUSE_LIGHT += mix(d * LIGHT_COLOR, snow_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR), v_snow);
	SPECULAR_LIGHT += dg * f * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR * (1.0 - v_snow);
}
