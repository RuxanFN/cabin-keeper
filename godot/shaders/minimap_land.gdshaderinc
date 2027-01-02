// The lie of the land on the car's 3D minimap, for every shader of it (minimap_world.gd). The valley stands at its real heights, so what rises
// between the camera and the truck would hide it: `fold` lowers that, and only that, and lets it up again as the truck moves on.
uniform sampler2D heights : filter_linear, repeat_disable;   // metres, a pixel every `land.zw`
uniform vec4 land = vec4(-480.0, -260.0, 2.0, 2.0);
uniform vec3 truck = vec3(0.0);
uniform vec2 behind = vec2(0.0, 1.0);   // from the truck to the camera
uniform float wide = 74.0;              // m across the picture

float high(vec2 p) {
	return textureLod(heights, ((p - land.xy) / land.zw + 0.5) / vec2(textureSize(heights, 0)), 0.0).r;
}

float fold(float y, vec2 p) {
	vec2 d = p - truck.xz;
	float s = dot(d, behind);
	float aside = max(abs(dot(d, vec2(-behind.y, behind.x))) - 5.0, 0.0);
	float over = y - truck.y - 2.0 - aside * 1.5 - (s > 0.0 ? 0.5 * s + max(s - 0.42 * wide, 0.0) * 1.1 : -4.0 * s);
	return y - max(over, 0.0) * 0.97;
}

// `view` (camera space) drawn in front of whatever is less than `by` metres nearer.
vec4 before(mat4 projection, vec3 view, float by) {
	vec4 c = projection * vec4(view, 1.0);
	vec4 n = projection * vec4(view * (1.0 - by / length(view)), 1.0);
	c.z = n.z / n.w * c.w;
	return c;
}
