extends Node
## Dev helper: `godot --path godot --audio-driver Dummy -- --inn --snow-heap <dir>` saves the snow lying on things at the start and at the
## end of a snowy night, at noon and at 11 PM, close enough to see anything float or poke through, then quits. `--night <n>` picks the night.

const PIT := Bonfire.AT
const PILE := InnDress.WOODPILE_AT
const VIEWS := [["front", Vector3(-1.5, 2.2, 13.5), Vector3(0.3, 2.0, 4.0)], ["eave", Vector3(-1.2, 3.1, 7.4), Vector3(-2.6, 2.85, 5.3)],
	["sill", Vector3(-5.6, 1.7, 1.0), Vector3(-4.3, 1.25, 0.3)], ["fence", Vector3(-1.9, 1.25, 12.3), Vector3(-2.7, 0.75, 11.2)],
	["gate", Vector3(2.4, 1.7, 14.0), Vector3(2.4, 0.9, 11.2)], ["pile_top", Vector3(-4.6, 2.3, 7.0), PILE + Vector3(0, 1.1, 0)],
	["seats", PIT + Vector3(-2.4, 1.5, 2.0), PIT + Vector3(0, 0.2, 0)], ["seat", PIT + Vector3(-1.75, 0.95, -0.4), PIT + Vector3(-0.75, 0.38, -1.3)],
	["bay", Vector3(4.6, 1.8, 13.2), Vector3(7.5, 0.9, 10.0)]]
var dir := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var args := OS.get_cmdline_user_args()
	await get_tree().create_timer(7.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	if "--night" in args:
		GameState.g["night"] = int(args[args.find("--night") + 1])
		await get_tree().create_timer(1.5).timeout
	var cam := Camera3D.new()
	cam.fov = 50
	get_tree().root.add_child(cam)
	cam.make_current()
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var car := get_tree().root.find_child("CarBrush", true, false)
	for mi: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.is_visible_in_tree() and (mi.global_transform * mi.get_aabb()).size.length() < 6.0 and (mi.global_transform * mi.get_aabb()).intersects(AABB(inn.to_global(PILE + Vector3(-0.1, 1.15, -0.1)), Vector3(0.2, 0.2, 0.2))):
			print("AT PILE ", mi.get_path(), " ", mi.mesh.get_surface_count(), " ", mi.get_active_material(0), " ", inn.to_local(mi.global_position))
	for heap in [0.0, 1.0]:
		var w := get_tree().get_first_node_in_group("winter")
		if w.has_method("set_heap"):
			w.set_heap(heap)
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
				img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
				img.save_png(dir.path_join("%s_%02d_%d.png" % [v[0], int(hour), int(heap)]))
	NightClock.hold = -1.0
	get_tree().quit()
