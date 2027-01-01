shader_type spatial;
render_mode blend_add, depth_draw_never, shadows_disabled;
// Polished steel over the clay knife (Kitchen_knife, build_clay_props.py), laid on by cooking.gd: only what the room's own lights throw back, so it
// never glows in the dark. The blade is x > -0.004 of the model; its edge runs along +z and rises to the point.
varying vec3 at;
varying vec3 along;
varying vec3 own;

void vertex() {
	at = VERTEX;
	own = NORMAL;
	along = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
}

void fragment() {
	if (at.x < -0.004) {
		discard;
	}
	// its sides are ground flat, whatever dents the clay under them has
	vec3 flat_ = normalize(vec3(0.0, sign(own.y), 0.06));
	vec3 n = normalize(mix(normalize(own), flat_, smoothstep(0.45, 0.60, abs(normalize(cross(dFdx(at), dFdy(at))).y))));
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * n, 0.0)).xyz);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	ROUGHNESS = 0.2;
}

void light() {
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0), th = dot(normalize(along), h);
	float up = 0.0202 - 0.0240 * pow(clamp((at.x - 0.070) / 0.088, 0.0, 1.0), 2.3) - at.z;   // from the edge
	float honed = 1.0 - smoothstep(0.0036, 0.0050, up);
	float streak = pow(sqrt(max(1.0 - th * th, 0.0)), 90.0) * smoothstep(0.0, 0.5, nh);   // drawn along the blade: one bright bar across it, moving as it moves
	vec3 cool = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.333))) * vec3(0.92, 1.0, 1.12), 0.55);
	float shine = pow(nh, 160.0) * 1.2 + streak * 0.45 + pow(nh, 8.0) * 0.08 + honed * (0.25 + 1.0 * pow(nh, 6.0));
	SPECULAR_LIGHT += cool * ATTENUATION * min(shine, 1.1) * 0.55;
}
