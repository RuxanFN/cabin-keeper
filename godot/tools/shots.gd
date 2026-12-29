extends Node
## Dev helper: `godot --path godot -- --shots <dir>` saves preview screenshots from a few fixed cameras, then quits.
## It also writes sheet.png with all of them at half size.
## main.gd adds it when the flag is given. Each shot: [file, camera position, point to look at, seconds into the run].

const SHOTS := [
	["top.png", Vector3(0.5, 30, 6.0), Vector3(0, 0, 3.0), 2.0],
	["top_far.png", Vector3(-25, 28, 16), Vector3(0, 0, 0), 3.0],
	["street.png", Vector3(-1, 3.2, -3.5), Vector3(-6, 1, 5), 5.0],
	["parked.png", Vector3(4, 1.7, 0.2), Vector3(-2, 0.8, 3), 11.0],
	["walk.png", Vector3(-2, 1.7, 1.5), Vector3(-8, 0.9, 6.5), 15.0],
	["bays.png", Vector3(0, 7, -9), Vector3(0, 0.3, 3.0), 16.0],
	["shop.png", Vector3(5, 1.6, 7.2), Vector3(3.6, 1.0, 9.0), 22.0],
]

var dir := ""
var shots: Array = SHOTS   ## the road scene brings its own list; a null camera position means "keep the scene's camera"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--event" in args:   # tonight's weather, e.g. `--event fog`
		var ev: String = args[args.find("--event") + 1]
		for t in [0.0, 0.5, 1.5]:   # and again after the night has set up its own
			get_tree().create_timer(t).timeout.connect(func(): GameState.n["event"] = ev)
	var cam := Camera3D.new()
	cam.fov = 70
	get_parent().add_child.call_deferred(cam)
	var t0 := 0.0
	var sheet := Image.create(1280, 360 * ceili(shots.size() / 2.0), false, Image.FORMAT_RGBA8)   # all shots at half size on one sheet
	for s in shots:
		await get_tree().create_timer(s[3] - t0).timeout
		t0 = s[3]
		if s[1] == null:
			get_tree().call_group("chase_cam", "make_current")
		else:
			cam.current = true
			cam.look_at_from_position(s[1], s[2])
			if s.size() > 4:
				await s[4].call()   # a staged shot (road wildlife)
		await RenderingServer.frame_post_draw
		for k in 3:
			if s[1] != null:
				cam.make_current()   # the car's chase cam takes the view when the keeper gets in (any frame): take it back
			await RenderingServer.frame_post_draw
		if "--nohud" in OS.get_cmdline_user_args():   # the scene alone: HUD, tutorial card and hints hidden
			for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
				c.visible = false
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir.path_join(s[0]))
		img.convert(Image.FORMAT_RGBA8)
		img.resize(640, 360)
		var i := shots.find(s)
		sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((i % 2) * 640, (i / 2) * 360))
		print("saved ", s[0])
	sheet.save_png(dir.path_join("sheet.png"))
	get_tree().quit()
