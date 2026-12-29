// How the low sun falls on the far scenery, which gets no shadow maps: shared by vista.gdshader (the rock) and falls_water.gdshader (the water on it),
// so the falls darken with the mountain behind them. Whoever includes it declares ck_alpen (sky.gd: xyz the sun's direction).

// 1 while the sun stands low over the hills, 0 by day and by moonlight
float low_sun() {
	return smoothstep(-0.03, 0.03, ck_alpen.y) * (1.0 - smoothstep(0.2, 0.42, ck_alpen.y));
}

// The far range's shadow climbing a mountain as the sun goes down: warm tops over cold blue feet. `up` is how high on it, 0 to 1.
float ridge_shadow(float up) {
	float edge = 0.62 - 1.7 * ck_alpen.y;
	return mix(1.0, mix(0.12, 1.0, smoothstep(edge - 0.2, edge + 0.2, clamp(up, 0.0, 1.0))), low_sun());
}
