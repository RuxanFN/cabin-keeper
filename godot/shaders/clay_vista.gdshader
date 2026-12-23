shader_type spatial;
// The fishing village's clay (fishing_village.gd): the baked colour and normal map lit like any other clay, but drawn after the night
// fog's quad and hazed on its own, like vista.gdshader, so the village still shows from the lookout.
render_mode cull_back, depth_draw_always;
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "clay_detail.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rough = 0.8;
uniform float haze_k = 0.18;
uniform float haze_max = 0.7;
varying vec3 cp;   // the model's own space, in metres
varying vec3 cn;

void vertex() {
	cp = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	cn = NORMAL;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	vec3 n = normalize(cn);
	vec3 was = n;
	clay_detail(cp, n, col, length(VERTEX), 1.0);
	ALBEDO = col;
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	vec3 add = normalize(MODEL_NORMAL_MATRIX * n) - normalize(MODEL_NORMAL_MATRIX * was);
	NORMAL = normalize(normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z) + (VIEW_MATRIX * vec4(add, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	FOG = vec4(fogc, min(1.0 - exp(-k * k), haze_max));
}
