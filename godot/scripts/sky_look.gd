class_name SkyLook
extends Node
## What the loading screen needs of the sky and the weather. NightSky is built on it, so `NightSky.sun_direction` and `three_look` are these.
## The curtain draws that screen in a process of its own, which must start fast: naming NightSky or Fire there compiled the whole cabin (boot.gd).

const SNOW_LAYER := 1 << 18   ## Fire.SNOW_LAYER
static var wind := Vector2(1, 0)   ## Snowfall.wind, as it blows now
static var squall := 0.0           ## a blizzard's gusts: 0 between them, 1 when you can hardly see your own boots (snowfall.gd)
static var aurora := 0.0           ## how bright the northern lights are, 0 to 1 (sky.gd)
static var sheltered := false      ## you are in the car or under a town roof: out of the wind (snowfall.gd)


## 1.0's renderer: ACES at exposure .9, UnrealBloomPass (strength .34, radius .55, threshold .9), no environment reflections.
## Godot's ACES scales by 1.8 where three's divides by .6, and divides by its white point, so exposure 1.5 / 1.8 with a far white
## gives three's curve (tools/render_calib.gd). Every light's specular is three's full one, not Godot's default half.
static func three_look(e: Environment) -> void:
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.5 / 1.8
	e.tonemap_white = 16.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.ssao_enabled = false
	e.ssil_enabled = false
	e.sdfgi_enabled = false
	e.glow_enabled = true
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.glow_hdr_threshold = 0.9
	e.glow_hdr_scale = 0.01
	e.glow_bloom = 0.0
	e.glow_strength = 1.0
	e.glow_normalized = false
	for i in 7:   # three's five mips start at a quarter of the screen (bloom.setSize(w / 2) halves again)
		e.set_glow_level(i, 1.0 if i >= 1 and i <= 6 else 0.0)   # 2.0: one more, wider level, so the glow falls off smoothly
	e.glow_intensity = 0.34 * 0.6


static func sun_direction(h: float) -> Vector3:   # up at 6 on the left (east) of the yard, down at 6 on the right
	var a := (h - 12.0) / 24.0 * TAU
	return Vector3(sin(a), cos(a) * 0.9 + 0.02, 0.15).normalized()


## 1.0 baseStorm() / storm(): how hard it blows tonight (0-1).
static func storm() -> float:
	var night: int = GameState.g.night
	var b := 0.25 if night == 1 else clampf(0.3 + minf(night, GameState.FINAL_NIGHT) * 0.025 + sin(night * 1.7) * 0.14, 0.25, 0.95)
	match GameState.n.get("event", ""):
		"blizzard": return maxf(0.9, b)
		"calm": return minf(0.3, b)
		"clear": return minf(0.2, b)
		"fog": return minf(0.45, b)
		"wind": return maxf(0.65, b)
		"outage": return maxf(0.7, b)
	return b
