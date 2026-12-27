extends Node
## Dev helper: `godot --path godot --audio-driver Dummy -- --inn --snow-melt <dir>` saves the snow round the bonfire, the chimney and an ice
## lantern before and after the warmth has melted it, at noon and at 11 PM, close enough to see anything float, then quits.

const PIT := Bonfire.AT
const VIEWS := [["pit", PIT + Vector3(-2.2, 1.6, 2.2), PIT], ["pit_low", PIT + Vector3(0.6, 0.35, -2.3), PIT + Vector3(0.2, 0.0, 0)],
	["pit_side", PIT + Vector3(2.0, 0.35, 0.8), PIT], ["chimney", Vector3(1.9, 5.9, -1.3), Vector3(0.1, 3.9, -3.1)],
	["chimney_yard", Vector3(-1.9, 4.9, -4.6), Vector3(0, 3.9, -3.2)], ["lantern", Vector3(2.3, 0.7, 13.0), Vector3(1.28, 0.05, 11.75)]]
var dir := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(7.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	var fire := inn.get_node("Bonfire") as Bonfire
	var look := get_parent().get_children().filter(func(n): return n is SnowLook)[0] as SnowLook
	print("inn turned: ", not inn.global_basis.is_equal_approx(Basis.IDENTITY))
	GameState.g["night"] = 6
	GameState.n["fire"] = 90.0
	await get_tree().create_timer(1.5).timeout
	var cam := Camera3D.new()
	cam.fov = 55
	get_tree().root.add_child(cam)
	cam.make_current()
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for lit in [false, true]:
		GameState.n["pit"] = lit
		if lit:
			fire._melt(60.0, true)
			look.settle()
		for hour in [12.0, 23.0]:
			NightClock.hold = hour
			await get_tree().create_timer(1.0).timeout
			for v in VIEWS:
				cam.global_position = inn.to_global(v[1])
				cam.look_at(inn.to_global(v[2]))
				for f in 5:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				if v == VIEWS[0]:
					print("melt %.2f wet %.2f at %s, stack %.2f, set to %s, ring %s" % [fire.melt, fire.wet, fire.global_position, look._stack, RenderingServer.global_shader_parameter_get("snow_fire"), SnowTrails.inst.ring.visible])
				img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
				img.save_png(dir.path_join("%s_%02d_%s.png" % [v[0], int(hour), "lit" if lit else "cold"]))
	NightClock.hold = -1.0
	get_tree().quit()
