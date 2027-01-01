shader_type spatial;
render_mode cull_disabled;
// The keeper's quilt, and the throw at its foot, over whoever is under them (bed_climb.gd). Past the crease the quilt is cut away: that part is quilt_flap.gdshader's.
#include "res://shaders/quilt.gdshaderinc"
#include "res://shaders/decor_cloth.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_col : source_color = vec4(1.0);
uniform float normal_depth = 1.0;
uniform float rough = 0.9;
uniform bool folds = true;
uniform bool clean = false;    // the sheet, plain: under the quilt it was baked in its shade

uniform float least = 0.0;     // the throw: its ends were baked dark against the quilt it lies on, and are seen once it is over your feet

uniform vec3 origin = vec3(0.0);   // as in decor.gdshader: a bought fabric is laid out in the inn's space

varying float past;
varying vec3 flat_w;           // where it lies with nobody under it, so the pattern moves with the cloth
varying vec3 flat_n;

vec3 lie(vec3 p) {
	float hem = folds ? smoothstep(-0.38, -0.47, p.z) : 0.0;
	if (folds) {
		p.z -= pull * smoothstep(0.35, -0.45, p.z);
	}
	float lip = least > 0.0 ? max(smoothstep(0.46, 0.41, p.z), smoothstep(-0.53, -0.59, p.x)) : 0.0;   // the throw's ends sink onto the quilt over your feet
	p.y -= 0.024 * legs * lip;
	float over = you(p.xz);
	p.y += over - min(over, 0.035 * hem);   // its hem sinks onto you, by its own weight (REST)
	return p;
}

void vertex() {
	flat_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	flat_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	past = folds ? dot(vec2(flat_x(VERTEX), VERTEX.z), WAY) - crease : -1.0;
	vec3 t = normalize(TANGENT);
	vec3 b = normalize(cross(NORMAL, t));
	const float STEP = 0.004;
	vec3 dt = lie(VERTEX + t * STEP) - lie(VERTEX - t * STEP);
	vec3 db = lie(VERTEX + b * STEP) - lie(VERTEX - b * STEP);
	VERTEX = lie(VERTEX);
	vec3 n = cross(dt, db);
	if (dot(n, n) > 1e-12) {
		NORMAL = normalize(n);
		if (least > 0.0) {   // thick wool: its ends are not left dark
			NORMAL = normalize(NORMAL + vec3(0.0, 0.8 * legs, 0.0));
		}
		TANGENT = normalize(dt);
		BINORMAL = normalize(cross(NORMAL, TANGENT) * sign(dot(BINORMAL, b) + 1e-6));
	}
}

void fragment() {
	if (past > 0.0) {
		discard;
	}
	vec3 ax = mat3(MODEL_MATRIX) * vec3(1.0, 0.0, 0.0);
	vec3 col = cloth(albedo_col.rgb, sec.rgb, abs(flat_n.y) > 0.6 ? flat_w.xz : vec2(dot(flat_w, normalize(vec3(ax.x, 0.0, ax.z) + vec3(1e-4, 0.0, 0.0))), flat_w.y));
	ALBEDO = clean ? albedo_col.rgb : max(texture(albedo_tex, UV).rgb * col, col * least);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = rough;
}
