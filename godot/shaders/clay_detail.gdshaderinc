// The clay's own surface near the camera (cabin-keeper/blender/build_clay_detail.py): thumb dents, prints, grain, laid on from the three sides
// so it needs no UVs. A building's own map runs to about 5 mm a pixel; this carries on below that. Christian, 2026-12-22.
global uniform sampler2D ck_clay : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float ck_cheap;   // 1 on the Low quality preset (Quality.renderer): the close surface is skipped
const float CLAY_TILE = 1.25;    // one over the tile's 0.8 m
const float CLAY_FAR = 11.0;     // metres: past this there is nothing of it to see, and nothing is read

// p, n: the point and its normal in the model's own space, in metres. n comes back with the surface's tilt in it.
void clay_detail(vec3 p, inout vec3 n, inout vec3 albedo, float dist, float amount) {
	vec3 q = p * CLAY_TILE;
	vec3 qx = dFdx(q), qy = dFdy(q);
	float near = (1.0 - smoothstep(CLAY_FAR * 0.2, CLAY_FAR, dist)) * amount * (1.0 - ck_cheap);
	if (near <= 0.0) {
		return;
	}
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec3 tilt = vec3(0.0);
	float light = 0.0;
	if (w.x > 0.04) {
		vec3 t = textureGrad(ck_clay, q.yz + 0.31, qx.yz, qy.yz).rgb - 0.5;
		tilt.yz += t.xy * w.x;
		light += t.z * w.x;
	}
	if (w.y > 0.04) {
		vec3 t = textureGrad(ck_clay, q.xz + 0.57, qx.xz, qy.xz).rgb - 0.5;
		tilt.xz += t.xy * w.y;
		light += t.z * w.y;
	}
	if (w.z > 0.04) {
		vec3 t = textureGrad(ck_clay, q.xy, qx.xy, qy.xy).rgb - 0.5;
		tilt.xy += t.xy * w.z;
		light += t.z * w.z;
	}
	n = normalize(n + tilt * 1.5 * near);
	albedo *= 1.0 + light * 0.9 * near;
}
