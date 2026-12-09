extends Node
## Dev helper: `godot_console --path godot -- --inn --qa-town <dir>` streams Maplewood Falls in at once (no drive), then
## saves views of it (entrance, the square, the bridges, the falls, the lake...) at 5 PM and 9 PM as town_<view>_<hour>.png.

var dir := ""
const VIEWS := {   # name -> [eye, look-at], in the town's own space (town_map.py)
	"entrance": [Vector3(-27, 2.0, 1.6), Vector3(10, 1.5, -6)],
	"cafe": [Vector3(-11, 1.7, -1.5), Vector3(-5, 2.6, -10)],
	"maple": [Vector3(5.5, 1.8, -12), Vector3(2, 2.2, -30)],
	"bridge": [Vector3(22, 2.2, 5), Vector3(40, 1.0, -4)],
	"square": [Vector3(50, 9, -1), Vector3(66, 0, -20)],
	"gazebo": [Vector3(60, 1.7, -10), Vector3(66, 2.5, -24)],
	"townhall": [Vector3(68, 1.8, -14), Vector3(70, 5, -38)],
	"covered": [Vector3(27, 2.0, -33), Vector3(38, 2.0, -42)],
	"falls": [Vector3(57, 2.6, -64), Vector3(50, 3.0, -81)],
	"mill": [Vector3(48, 2.2, -55), Vector3(38, 2.0, -66)],
	"lake": [Vector3(63, 3.0, 9), Vector3(58, 0.0, 30)],
	"chapel": [Vector3(94, 2.0, -27), Vector3(101, 6.0, -50)],
	"aerial": [Vector3(45, 70, 45), Vector3(45, 0, -25)],
	"squaretop": [Vector3(64, 30, 6), Vector3(64, 0, -17)],
	"mainjoin": [Vector3(38, 4.0, 4), Vector3(54, 0.5, -10)],
	"lakeloop": [Vector3(71, 7, 1), Vector3(62, 0, 15)],
	"diner": [Vector3(3.5, 1.7, -3.6), Vector3(8.5, 3.0, 8.5)],
	"sign": [Vector3(-22.6, 1.55, 6.4), Vector3(-18.4, 1.7, 9.2)],
	"signclose": [Vector3(-21.0, 1.9, 7.4), Vector3(-18.4, 1.9, 9.2)],
	"dinersign": [Vector3(5.0, 2.4, -2.0), Vector3(8.5, 4.4, 8.5)],
	"dinerleaf": [Vector3(5.5, 4.6, 1.2), Vector3(8.3, 4.6, 8.5)],
	"sidewalk": [Vector3(57.5, 1.5, 0.8), Vector3(61, 0, -3.5)],
	"nwcorner": [Vector3(50.0, 2.4, -22), Vector3(49, 0, -33)],
	"eastjoin": [Vector3(83, 2.2, -11), Vector3(77, 0, -18.5)],
	"fallsjoin": [Vector3(42, 2.4, -33), Vector3(49, 0, -42)],
}
const ONLY_ENV := "QA_TOWN_ONLY"   ## comma list of views to save (all when unset)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var root := get_parent()
	while root.get_node_or_null("World") == null:
		await get_tree().process_frame
	var w: World = root.get_node("World")
	while w.road == null:
		await get_tree().process_frame
	w.keep_town = true
	w._stream(World.TOWN)
	var t0 := Time.get_ticks_msec()
	while w.town == null:
		if Time.get_ticks_msec() - t0 > 90000:
			push_error("QA TOWN: the town never streamed in")
			get_tree().quit(1)
			return
		await get_tree().process_frame
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the HUD, tutorial card and the hands' overlay
		c.visible = false
	var cam := Camera3D.new()
	cam.fov = 70.0
	w.town.add_child(cam)
	cam.current = true
	for h in [17.0, 21.0]:
		NightClock.hold = h
		for k in VIEWS:
			if OS.get_environment(ONLY_ENV) != "" and not (k in OS.get_environment(ONLY_ENV).split(",")):
				continue
			cam.look_at_from_position(w.town.to_global(VIEWS[k][0]), w.town.to_global(VIEWS[k][1]), Vector3.UP)
			for i in 30:
				await get_tree().process_frame
			var path := "%s/town_%s_%d.png" % [dir, k, int(h)]
			get_viewport().get_texture().get_image().save_png(path)
			print("QA TOWN saved ", path)
	get_tree().quit(0)
