shader_type spatial;
// The hammer's head catching the light at the top of its swing (fence_mend.gd): drawn over the clay, on the head alone.
render_mode blend_add, unshaded, shadows_disabled, depth_draw_never;
uniform float shine = 0.0;
varying float head;

void vertex() {
	head = smoothstep(0.168, 0.182, VERTEX.y);
	VERTEX += NORMAL * 0.0016;   // off the clay, or the two fight for the same depth
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = vec3(1.0, 0.72, 0.30) * (0.30 + 0.9 * rim) * shine * head;
}
