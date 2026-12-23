shader_type spatial;
// The fishing village's clay (fishing_village.gd): the baked colour and normal map lit like any other clay, but drawn after the night
// fog's quad and hazed on its own, like vista.gdshader, so the village still shows from the lookout.
render_mode cull_back, depth_draw_always;
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rough = 0.8;
uniform float haze_k = 0.18;
uniform float haze_max = 0.7;

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	FOG = vec4(fogc, min(1.0 - exp(-k * k), haze_max));
}
