shader_type canvas_item;
// The minimap's picture in its round frame: cut to the circle, a soft shade where it goes under the rim.

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float w = fwidth(r);
	vec3 c = texture(TEXTURE, UV).rgb;
	c = mix(c, c * vec3(0.62, 0.60, 0.86), smoothstep(0.86, 1.0, r + (UV.x + UV.y - 1.0) * -0.10) * 0.75);
	COLOR = vec4(c, 1.0 - smoothstep(1.0 - w, 1.0, r));
}
