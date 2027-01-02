shader_type spatial;
// Road paint: thin strips a little over the asphalt, worn off its high stones and in patches, down to the very road under it.
#include "res://shaders/road_surface.gdshaderinc"
uniform vec4 paint : source_color = vec4(1.0);

varying vec3 at;
varying vec3 w;

void vertex() {
	at = VERTEX;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float px = max(length(dFdx(w.xz)), length(dFdy(w.xz)));
	vec3 alb;
	vec2 slope;
	float rgh, height, d;
	road_surface(w.xz, at.xz, vec2(0.0), false, px, alb, slope, rgh, height, d);
	float left = 0.74 + wq_noise(w.xz * 0.8 + 3.0).x * 0.7 + wq_noise(w.xz * 5.0).x * 0.55 + wq_noise(w.xz * 17.0).x * 0.3;
	float k = smoothstep(0.0, 0.22, left - height * 0.45) * 0.93;
	alb = mix(alb, paint.rgb * (0.86 + (texture(grain_tex, w.xz * GRAIN).b - 0.5) * 0.5), k);
	slope *= 1.0 - 0.45 * k;
	rgh = mix(rgh, 0.72, k);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz - vec3(slope.x, 0.0, slope.y));
	v_snow = 0.0;
	if (!town) {
		vec3 glow;
		v_snow = lay_snow(w, d, height, CAMERA_POSITION_WORLD, alb, n, rgh, glow);
		EMISSION = glow;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = alb;
	ROUGHNESS = rgh;
	SPECULAR = 0.4;
}
