extends SceneTree
## Renders the PadArt pads as 1.0 drew them (left) and through the cozy shader (right), over a dim scene-like backdrop, and
## saves screenshots/pads/cozy_<scene>.png. Needs a window (not --headless):
## godot --path godot --audio-driver Dummy --screen 1 --script tools/pad_cozy_shots.gd

const OUT := "res://screenshots/pads/"
const COOKIE := {
	"choc": {"dough": 0xE9C690, "gold": 0xD49A55, "burnt": 0x6B3E1E},
	"sugar": {"dough": 0xF6E5C2, "gold": 0xEFD39C, "burnt": 0x7A4A26},
	"snick": {"dough": 0xE7C089, "gold": 0xD9A866, "burnt": 0x6E4020},
	"ginger": {"dough": 0xC98A52, "gold": 0xA8642E, "burnt": 0x5A3018},
}

var art := PadArt.new()
var cv := Control.new()
var raw := TextureRect.new()


func _initialize() -> void:
	root.size = Vector2i(1280, 520)
	var bg := ColorRect.new()
	bg.color = Color(0.23, 0.2, 0.22)
	bg.size = Vector2(1280, 520)
	root.add_child(bg)
	raw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	raw.position = Vector2(40, 60)
	raw.size = Vector2(560, 400)
	raw.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(raw)
	cv.size = Vector2(1280, 520)
	cv.draw.connect(func() -> void: art.present(cv, 1.0, "", 0.0))
	root.add_child(cv)
	_run.call_deferred()


func _pad(o: Vector2) -> void:
	# present() lays the pad out from the viewport; shift our control so the cozy pad lands on the right half
	var lay := PadFrame.layout(Vector2(root.size), 0.0)
	cv.scale = Vector2.ONE * (560.0 / float(lay.cw))
	cv.position = o - cv.scale * lay.o


func shot(name: String) -> void:
	raw.texture = ImageTexture.create_from_image(art.img)
	_pad(Vector2(680, 60))
	cv.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + "cozy_" + name + ".png")
	print("saved cozy_", name)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var t := 3.0
	var soup := Color(0xC9792EFF)
	var T0 := {"a": -0.13, "x": 56 + cos(-0.13) * 5, "y": 40 + sin(-0.13) * 5 * 0.85, "knot": null}
	var S := {"split": null, "hold": 0.0, "sw": null, "draw": null}
	art.draw_axe(0, S, {"t": 1.0, "by_key": true, "x": 60.0, "y": 42.0}, T0, Vector2(1, 1), {}, null, 2, [4.8, 10.5], t)
	await shot("axe")
	art.draw_stir(0, {"cx": 15.0, "cy": 10.0, "w": 1.0, "spin": 2.0, "by_key": true}, Vector2(0.5, 1.55), false, soup, 2, t)
	await shot("stir")
	art.draw_season(0, {"t": 1.0, "kind": "salt", "c": 0.6, "sd": 1.0, "fall": null}, soup, 1, 0.55, t)
	await shot("season")
	art.draw_pour(0, {"fill": 0.5, "tilt": 0.5, "by_key": false, "stop": false, "c": 0.7, "brim": false, "g": Vector2(0.6, 0.8), "p": Vector2(0.67, 0.73)}, true, t)
	await shot("pour")
	art.draw_oven(0, "ready", 0.5, "ginger", 6, COOKIE, t)
	await shot("oven")
	var DD := {"phase": "scoop", "kinds": ["choc"], "sel": 0, "t": 0.5, "placed": [{"x": 31.0, "y": 34, "grade": "perfect"}], "sd": 1.0, "done": false}
	art.draw_dough(0, DD, true, "choc", COOKIE, 60.0, t)
	await shot("dough")
	quit()
