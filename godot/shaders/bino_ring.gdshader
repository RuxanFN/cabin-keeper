shader_type canvas_item;
// The lookout tower's binoculars (lookout_tower.gd): two big overlapping round lenses filling most of the screen, pinched
// where they meet top and bottom, a soft darkening toward each rim, black outside (Kevin's reference, 2026-12-13).
uniform float uOn : hint_range(0.0, 1.0) = 0.0;
uniform vec2 uSize = vec2(1280.0, 720.0);   // the viewport in pixels, set by lookout_tower.gd

const float R = 46.0;      // each lens's radius, in vmin
const float OFF = 33.0;    // each lens's centre, this far left and right of the middle

void fragment() {
	vec2 px = (UV - 0.5) * uSize / (min(uSize.x, uSize.y) / 100.0);   // in vmin from the middle
	float d = min(length(px - vec2(-OFF, 0.0)), length(px - vec2(OFF, 0.0)));
	float rim = smoothstep(R - 16.0, R - 1.0, d) * 0.45;   // the glass darkens toward its edge
	float a = mix(rim, 1.0, smoothstep(R - 2.5, R + 1.5, d));
	COLOR = vec4(0.0, 0.0, 0.0, a * uOn);
}
