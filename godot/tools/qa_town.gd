extends Node
## Dev helper: `godot_console --path godot -- --inn --qa-town <dir>` streams Maplewood Falls in at once (no drive), then
## saves views of it (entrance, square, shops, parking, inn, signs) at 5 PM and 9 PM as town_<view>_<hour>.png.

var dir := ""
const VIEWS := {   # name -> [eye, look-at], in the town's own space
	"entrance": [Vector3(-27, 2.0, 1.6), Vector3(0, 1, -8)],
	"square": [Vector3(-4, 12, 12), Vector3(0, 0, -20)],
	"shops": [Vector3(-1, 1.7, -21), Vector3(-1, 2.2, -34)],
	"parking": [Vector3(15, 4, -23), Vector3(-6, 0, -30)],
	"inn": [Vector3(9, 2.4, -6), Vector3(24, 2.8, -14)],
	"forsale": [Vector3(18.6, 1.5, -5.0), Vector3(21.6, 1.3, -6.6)],
	"welcome": [Vector3(-23.5, 1.6, 6.4), Vector3(-18.4, 1.5, 9.2)],
	"aerial": [Vector3(2, 48, 14), Vector3(6, 0, -16)],
}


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
			cam.look_at_from_position(w.town.to_global(VIEWS[k][0]), w.town.to_global(VIEWS[k][1]), Vector3.UP)
			for i in 30:
				await get_tree().process_frame
			var path := "%s/town_%s_%d.png" % [dir, k, int(h)]
			get_viewport().get_texture().get_image().save_png(path)
			print("QA TOWN saved ", path)
	get_tree().quit(0)
