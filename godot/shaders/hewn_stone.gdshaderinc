// Hewn stone laid over a rock face from three sides, sharp however near you stand: the fishing village's cliffs (vista.gdshader) and the road's cuts (rock_cut.gdshader).
uniform sampler2D stone_tex : repeat_enable, filter_linear_mipmap_anisotropic;   // build_cliff_rock.py: RG its tilt, B how light it is

// The cliffs' stone, from three sides: p the world point, g the way the wall faces there, n its normal (comes back with the stone's tilt in it)
void hewn_stone(vec3 p, vec3 g, inout vec3 n, inout vec3 c, float amount) {
	if (amount <= 0.0) {
		return;
	}
	vec3 q = p / 6.5;
	vec3 qx = dFdx(q), qy = dFdy(q);
	vec3 w = pow(abs(g), vec3(10.0));   // a narrow seam: wide ones show two stones through each other
	w /= w.x + w.y + w.z;
	vec3 tilt = vec3(0.0);
	float light = 0.0;
	if (w.x > 0.03) {
		vec3 t = textureGrad(stone_tex, vec2(q.z, -q.y) + 0.31, vec2(qx.z, -qx.y), vec2(qy.z, -qy.y)).rgb - 0.5;
		tilt.zy += t.xy * w.x;
		light += t.z * w.x;
	}
	if (w.y > 0.03) {
		vec3 t = textureGrad(stone_tex, vec2(q.x, -q.z) + 0.57, vec2(qx.x, -qx.z), vec2(qy.x, -qy.z)).rgb - 0.5;
		tilt.xz += t.xy * w.y;
		light += t.z * w.y;
	}
	if (w.z > 0.03) {
		vec3 t = textureGrad(stone_tex, vec2(q.x, -q.y), vec2(qx.x, -qx.y), vec2(qy.x, -qy.y)).rgb - 0.5;
		tilt.xy += t.xy * w.z;
		light += t.z * w.z;
	}
	n = normalize(n + tilt * 1.9 * amount);
	c *= exp(light * 3.2 * amount);
}
