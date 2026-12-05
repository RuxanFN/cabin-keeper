shader_type canvas_item;
// 1.0 #scopeRing: radial-gradient(circle at 50% 50%, transparent 0 31vmin, rgba(10,8,8,.55) 33vmin, #0a0808 36vmin)
uniform float uOn : hint_range(0.0, 1.0) = 0.0;
uniform vec2 uSize = vec2(1280.0, 720.0);   // the viewport in pixels, set by scope.gd

void fragment() {
	vec2 px = (UV - 0.5) * uSize;
	float d = length(px) / (min(uSize.x, uSize.y) / 100.0);   // in vmin
	float a = d < 33.0 ? mix(0.0, 0.55, smoothstep(31.0, 33.0, d)) : mix(0.55, 1.0, smoothstep(33.0, 36.0, d));
	COLOR = vec4(10.0 / 255.0, 8.0 / 255.0, 8.0 / 255.0, a * uOn);
}
