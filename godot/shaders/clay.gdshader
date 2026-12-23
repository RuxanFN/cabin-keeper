shader_type spatial;
// A baked clay model (cabin-keeper/blender/clay_kit.py): its own colour and normal maps, as its StandardMaterial3D drew them, with the clay's
// close surface on top. clay_look.gd puts it on every material named ...Clay.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "clay_detail.gdshaderinc"
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.78;
uniform float metal = 0.0;
uniform bool vertex_tint = false;
varying vec3 cp;   // the model's own space, in metres
varying vec3 cn;

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	cp = VERTEX * s;
	cn = NORMAL / s;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * tint.rgb * (vertex_tint ? COLOR.rgb : vec3(1.0));
	vec3 n = normalize(cn);
	vec3 was = n;
	clay_detail(cp, n, col, length(VERTEX), 1.0);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	// the baked normal first, then the tilt the close surface adds, turned from the model's space to the view's
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	vec3 vn = normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
	vec3 add = normalize(MODEL_NORMAL_MATRIX * n) - normalize(MODEL_NORMAL_MATRIX * was);
	NORMAL = normalize(vn + (VIEW_MATRIX * vec4(add, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0));
}
