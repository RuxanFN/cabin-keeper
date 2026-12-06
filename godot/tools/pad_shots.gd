extends SceneTree
## Draws the pad scenes of tools/pad_scenes.js with PadArt, saves gd_<scene>.png beside pad_ref.mjs's ref_<scene>.png and a
## side-by-side cmp_<scene>.png (1.0 | Godot | differing pixels in red, 4x), and prints how many pixels differ.
## node godot/tools/pad_ref.mjs, then: godot_console --headless --path godot --script tools/pad_shots.gd

const OUT := "res://screenshots/pads/"
const COOKIE := {   # cocoa.gd COOKIE (its colours only; this tool runs without the game's autoloads)
	"choc": {"dough": 0xE9C690, "gold": 0xD49A55, "burnt": 0x6B3E1E},
	"sugar": {"dough": 0xF6E5C2, "gold": 0xEFD39C, "burnt": 0x7A4A26},
	"snick": {"dough": 0xE7C089, "gold": 0xD9A866, "burnt": 0x6E4020},
	"ginger": {"dough": 0xC98A52, "gold": 0xA8642E, "burnt": 0x5A3018},
}
var bad := 0


func sway(t: float, knot: bool) -> Vector2:   # 1.0 axeSway with MG.axeSeed = 1
	var k := (1.9 if knot else 1.0) * (1.2 + t * 1.7)
	var s := 1.0
	return Vector2(k * (sin(t * 2.1 + s) + 0.5 * sin(t * 4.7 + s * 2.0)), k * 0.8 * (sin(t * 1.6 + s * 3.0) + 0.5 * sin(t * 5.3 + s)))


func shot(art: PadArt, name: String) -> void:
	art.img.save_png(OUT + "gd_" + name + ".png")
	var ref := Image.load_from_file(ProjectSettings.globalize_path(OUT + "ref_" + name + ".png"))
	if ref == null:
		print("%-12s no reference" % name)
		return
	ref.convert(Image.FORMAT_RGBA8)
	var cmp := Image.create(112 * 3, 80, false, Image.FORMAT_RGBA8)
	cmp.fill(Color(0.1, 0.1, 0.12))
	var n := 0
	for y in 80:
		for x in 112:
			var a := ref.get_pixel(x, y)
			var b := art.img.get_pixel(x, y)
			cmp.set_pixel(x, y, a)
			cmp.set_pixel(112 + x, y, b)
			var d := maxf(maxf(absf(a.r * a.a - b.r * b.a), absf(a.g * a.a - b.g * b.a)), maxf(absf(a.b * a.a - b.b * b.a), absf(a.a - b.a)))
			if d > 6.0 / 255.0:
				n += 1
				cmp.set_pixel(224 + x, y, Color(1, 0.2, 0.2))
			else:
				cmp.set_pixel(224 + x, y, b.darkened(0.6))
	cmp.resize(112 * 3 * 4, 80 * 4, Image.INTERPOLATE_NEAREST)
	cmp.save_png(OUT + "cmp_" + name + ".png")
	print("%-12s %4d px differ" % [name, n])
	bad += n


func _init() -> void:
	var t := 3.0
	var art := PadArt.new()
	var T0 := {"a": -0.13, "x": 56 + cos(-0.13) * 5, "y": 40 + sin(-0.13) * 5 * 0.85, "knot": null}
	var S := {"split": null, "hold": 0.0, "sw": null, "draw": null}
	var radii := [4.8, 10.5]
	art.draw_axe(0, S, {}, T0, Vector2.ZERO, {}, null, 2, radii, t)
	shot(art, "axe_idle")
	S.draw = null
	var A := {"t": 1.0, "by_key": true, "x": 60.0, "y": 42.0}
	art.draw_axe(0, S, A, T0, sway(1.0, false), {}, null, 2, radii, t)
	shot(art, "axe_raised")
	S.draw = null
	A = {"t": 2.0, "by_key": true, "x": 50.0, "y": 38.0}
	art.draw_axe(0, S, A, {"a": 0.0, "x": 46.0, "y": 40.0, "knot": Vector2(67, 40 + 6 * 0.85)}, sway(2.0, true), {}, "knot", 2, radii, t)
	shot(art, "axe_knot")
	S.draw = null
	art.draw_axe(0, S, {}, {"a": -0.26, "x": 56 + cos(-0.26) * 10, "y": 40 + sin(-0.26) * 10 * 0.85, "knot": null}, Vector2.ZERO, {}, "birch", 2, [7.68, 16.8], t)
	shot(art, "axe_birch")
	S.draw = null
	S.hold = 1.0
	S.split = {"t": 0.25, "T": T0, "birch": false, "model": null, "fall": null, "chips": null}
	art.draw_axe(0, S, {}, T0, Vector2.ZERO, {}, null, 2, radii, t)
	shot(art, "split_25")
	S.split = {"t": 0.6, "T": T0, "birch": false, "model": null, "fall": null, "chips": null}
	art.draw_axe(0, S, {}, T0, Vector2.ZERO, {}, null, 2, radii, t)
	shot(art, "split_60")
	var soup := Color(0xC9792EFF)
	art.draw_stir(0, {"cx": 15.0, "cy": 10.0, "w": 1.0, "spin": 2.0, "by_key": true}, Vector2(0.5, 1.55), false, soup, 2, t)
	shot(art, "stir")
	art.draw_stir(0, {}, Vector2(0.5, 1.55), false, soup, 2, t)
	shot(art, "stir_idle")
	var se := {"t": 1.0, "kind": "salt", "c": 0.6, "sd": 1.0, "fall": null}
	art.draw_season(0, se, soup, 1, clampf(0.5 + 0.36 * sin(1.0 * 1.35 + 1.0) + 0.1 * sin(1.0 * 3.7 + 2.0), 0.02, 0.98), t)
	shot(art, "season")
	art.draw_season(0, {"t": 1.0, "kind": "herbs", "c": 0.55, "sd": 1.0, "fall": {"t": 0.2, "v": 0.4, "grade": "good"}}, soup, 1, 0.0, t)
	shot(art, "season_fall")
	art.draw_pour(0, {"fill": 0.5, "tilt": 0.5, "by_key": false, "stop": false, "c": 0.7, "brim": false, "g": Vector2(0.6, 0.8), "p": Vector2(0.67, 0.73)}, true, t)
	shot(art, "pour")
	var D := {"t": 1.0, "hx": 40.0, "left": 2, "fall": [{"x": 50.0, "y": 30.0, "gold": false}], "in_mug": [{"off": 2.0, "gold": false}], "gold": true, "sd": 1.0, "wob": false}
	art.draw_drop(0, D, true, 56.0 + 30.0 * sin(1.0 * 1.25 + 1.0), t)
	shot(art, "drop")
	art.draw_dough_pick(0, {"phase": "pick", "kinds": ["choc", "sugar", "snick", "ginger"], "sel": 1, "t": 0.0, "placed": [], "sd": 1.0}, COOKIE, t)
	shot(art, "dough_pick")
	var DD := {"phase": "scoop", "kinds": ["choc"], "sel": 0, "t": 0.5, "placed": [{"x": 31.0, "y": 34, "grade": "perfect"}, {"x": 66.0, "y": 34, "grade": "miss"}], "sd": 1.0, "done": false}
	art.draw_dough(0, DD, true, "choc", COOKIE, 56.0 + 38.0 * sin(0.5 * (1.6 + 2 * 0.08) + 1.0), t)
	shot(art, "dough")
	art.draw_oven(0, "ready", 0.5, "ginger", 6, COOKIE, t)
	shot(art, "oven_ginger")
	art.draw_oven(0, "ready", 1.1, "snick", 6, COOKIE, t)
	shot(art, "oven_burnt")
	art.draw_oven(0, "ready", 0.45, "sugar", 5, COOKIE, t)
	shot(art, "oven_sugar")
	print("total differing px: ", bad)
	quit()
