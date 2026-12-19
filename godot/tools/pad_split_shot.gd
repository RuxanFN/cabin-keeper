extends SceneTree
## The axe pad through a whole chop, as the game draws it (CozyAxe over PadArt's timing): looking, raised, the fall, and the
## split, saved as one sheet per kind of log, screenshots/pads/axe_<kind>.png. The halves are drawn on the GPU, so it needs a
## window: godot --path godot --audio-driver Dummy --screen 1 --script tools/pad_split_shot.gd

const OUT := "res://screenshots/pads/"
const DT := 1.0 / 60.0
const CELL := Vector2i(448, 320)
const COLS := 4
const KEEP := [10, 40, 50, 53, 55, 56, 58, 61, 65, 71, 80, 100]   ## frames kept; the blow lands near frame 53
const LOGS := {
	"pine": {"kind": null, "a": -0.13, "off": 5.0, "radii": [4.8, 10.5]},
	"birch": {"kind": "birch", "a": -0.26, "off": -10.0, "radii": [7.68, 16.8]},
	"knot": {"kind": "knot", "a": 0.0, "off": -5.0, "radii": [4.8, 10.5]},
}
var cv := Control.new()
var cozy: CozyAxe
var art: PadArt
var S := {}
var A := {}
var T := {}
var log_: Dictionary
var t := 3.0
var _lh := 19.0


func _initialize() -> void:
	root.size = Vector2i(1280, 800)
	var bg := ColorRect.new()
	bg.color = Color(0.23, 0.2, 0.22)
	bg.size = Vector2(1280, 800)
	root.add_child(bg)
	cv.size = Vector2(1280, 800)
	cv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cv.draw.connect(_draw_pad)
	root.add_child(cv)
	_run()


func _draw_pad() -> void:
	if cozy == null:
		return
	S.hold = maxf(0.0, S.hold - DT)
	art.draw_axe(DT, S, A, T, Vector2.ZERO, {}, log_.kind, 2, log_.radii, t)
	if S.split != null:
		_lh = cozy.present_split(cv, DT, art, S.split, 2, t, "", _lh)
	else:
		cozy.paint(DT, art, S, A, T, log_.kind, log_.radii, 2, t)
		_lh = cozy.present(cv, DT, "", _lh)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await process_frame
	for name in LOGS:
		log_ = LOGS[name]
		var ca := cos(log_.a)
		var sa := sin(log_.a)
		T = {"a": log_.a, "x": 56 + ca * log_.off, "y": 40 + sa * log_.off * 0.85, "knot": Vector2(67, 45) if name == "knot" else null}
		S = {"split": null, "hold": 0.0, "sw": null, "draw": null}
		A = {}
		art = PadArt.new()
		art.gpu = PadSplitGpu.new()
		root.add_child(art.gpu)
		cozy = CozyAxe.new()
		cozy.warm()
		var sheet := Image.create(COLS * (CELL.x + 4), ceili(KEEP.size() / float(COLS)) * (CELL.y + 4), false, Image.FORMAT_RGBA8)
		var n := 0
		for i in KEEP[-1] + 1:
			t += DT
			if i == 20:
				A = {"t": 0.0, "x": 56.0, "y": 40.0, "by_key": true}
			if not A.is_empty():
				A.t += DT
				A.x = lerpf(A.x, T.x, 0.15)
				A.y = lerpf(A.y, T.y, 0.15)
			if i == 41:
				A = {}
				S.hold = 0.55
				S.sw = {"t": 0.0, "hitT": null, "x": T.x, "y": T.y, "grade": "perfect", "T": T}
			if S.sw != null and S.sw.hitT != null and S.split == null and i < 60:
				S.split = {"t": 0.0, "T": T, "kind": log_.kind, "fall": null}
				S.hold = 1.15
				art.kind = "axe"
			cv.queue_redraw()
			await RenderingServer.frame_post_draw
			if i in KEEP:
				var im := root.get_texture().get_image().get_region(Rect2i(cozy.last_rect))
				im.convert(Image.FORMAT_RGBA8)
				im.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
				sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i((n % COLS) * (CELL.x + 4), (n / COLS) * (CELL.y + 4)))
				n += 1
		sheet.save_png(OUT + "axe_" + name + ".png")
		print("saved axe_", name)
		art.gpu.queue_free()
	quit()
