extends SceneTree
## Renders the repainted pads (CozyPad) at a few moments, each beside 1.0's pad, and saves screenshots/pads/revamp_<n>.png.
## Needs a window (not --headless): godot --path godot --audio-driver Dummy --screen 1 --script tools/cozy_pad_shots.gd

const OUT := "res://screenshots/pads/"
var old := PadArt.new()
var pad: CozyPad
var cv := Control.new()
var raw := TextureRect.new()


func _initialize() -> void:
	root.size = Vector2i(1240, 480)
	var bg := ColorRect.new()
	bg.color = Color(0.23, 0.2, 0.22)
	bg.size = Vector2(1240, 480)
	root.add_child(bg)
	raw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	raw.position = Vector2(20, 20)
	raw.size = Vector2(560, 400)
	raw.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(raw)
	cv.size = Vector2(1240, 480)
	cv.draw.connect(func() -> void: pad.present(cv, 1.0, "", 0.0))
	root.add_child(cv)
	_run.call_deferred()


func shot(name: String) -> void:
	raw.texture = ImageTexture.create_from_image(old.img)
	var lay := PadFrame.layout(Vector2(root.size), 0.0)
	cv.scale = Vector2.ONE * (560.0 / float(lay.cw))
	cv.position = Vector2(640, 20) - cv.scale * lay.o
	cv.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + "revamp_" + name + ".png")
	print("saved revamp_", name)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var st := CozyStir.new()
	pad = st
	var dishes := [["soup", 0xC9792EFF, ["potato", "carrot", "onion"]], ["stew", 0x7A4A2AFF, ["turnip", "barley", "mushroom"]],
		["chowder", 0xEFD27AFF, ["corn", "potato", "cream"]], ["porridge", 0xE8D6A8FF, ["oats", "honey", "milk"]],
		["fishstew", 0xD8B48AFF, ["fish", "potato", "onion"]]]
	for i in dishes.size():
		var D: Array = dishes[i]
		var S := {"cx": 15.0 - i * 9.0, "cy": 10.0 - i * 4.0, "w": 1.0 + i * 0.3, "spin": 2.0 + i, "by_key": true}
		old.draw_stir(0, S, Vector2(0.5, 1.55), i == 1, Color(D[1]), 2, 3.0 + i)
		if i == 2:
			st.burst(140, 80, "perfect")
		st.draw(0.15, S, Vector2(0.5, 1.55), i == 1, Color(D[1]), 2, 3.0 + i, D[2])
		await shot("stir_" + D[0])
	var fp := CozyFish.new()
	pad = fp
	var kinds := ["perch", "trout", "grayling", "pike", "golden", "sturgeon", "burbot", "char", "smelt", "whitefish"]
	for i in kinds.size():
		var F := {"fx": 50.0 + (i % 3) * 8.0, "fy": 36.0 + (i % 2) * 6.0, "cx": 46.0 + i, "cy": 40.0, "vx": 1.0 if i % 2 else -1.0,
			"run": 0.5 if i == 4 else 0.0, "tension": [0.5, 0.9, 0.3][i % 3], "prog": i / 10.0, "fish": kinds[i]}
		old.open("x")
		fp.draw(0.2, F, Vector2(0.22, 0.76), 2.0 + i)
		await shot("fish_" + kinds[i])
	var ax := CozyAxe.new()
	pad = ax
	var T0 := {"a": -0.13, "x": 56 + cos(-0.13) * 5, "y": 40 + sin(-0.13) * 5 * 0.85, "knot": null}
	var cases := [["idle", {}, T0, null], ["raised", {"t": 1.0, "by_key": true, "x": 60.0, "y": 42.0}, T0, null],
		["knot", {"t": 2.0, "by_key": true, "x": 50.0, "y": 38.0}, {"a": 0.0, "x": 46.0, "y": 40.0, "knot": Vector2(67, 40 + 6 * 0.85)}, "knot"],
		["birch", {"t": 4.0, "by_key": true, "x": 54.0, "y": 40.0}, {"a": -0.26, "x": 56 + cos(-0.26) * 10, "y": 40 + sin(-0.26) * 10 * 0.85, "knot": null}, "birch"]]
	for C in cases:
		var S := {"split": null, "hold": 0.0, "sw": null, "draw": null}
		old.draw_axe(0, S, C[1], C[2], Vector2(1, 1), {}, C[3], 3, [4.8, 10.5] if C[3] != "birch" else [7.68, 16.8], 3.0)
		ax.paint(0.016, old, S, C[1], C[2], C[3], [4.8, 10.5] if C[3] != "birch" else [7.68, 16.8], 3, 3.0)
		await shot("axe_" + C[0])
	quit()
