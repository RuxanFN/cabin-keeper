extends Node
## Dev helper: `godot --path godot -- --inn --nb-shots <dir>` raises the notebook with three guests in and saves a screenshot
## of every spread, a page mid-turn, and the first spread in each kind of light (LIGHTS), then quits. mountain_inn.gd adds it.
## Needs `dir` set before it enters the tree.

var dir := ""
const LIGHTS := {"fire_behind_you": [Vector3(0, 0, -0.6), 1.0], "fire_ahead": [Vector3(0, 0, -0.6), -1.0], "far_corner": [Vector3(3.2, 0, 2.2), -1.0], "outside": [Vector3(0, 0, 8), 1.0]}   ## [stand, 1: back to the hearth / -1: facing it]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var g := GameState.g
	g.night = 7
	g["hasRod"] = true
	g["fish"] = {"caught": {"perch": 4, "trout": 1, "golden": 1}, "total": 6, "sold": 3, "soldCoins": 11}
	g["fishBag"] = ["perch", "perch", "trout"]
	g["recipe"] = "soup"
	var lb := {}
	for r in NbContent.roster().slice(0, 9):
		lb[r.key] = 3
	g["logbook"] = lb
	g["quests"] = {"bram": {"s": 1, "st": "active", "prog": 2, "night": 4}, "saga": {"s": 3, "st": "done", "prog": 0, "night": 5}}
	g["consts"] = {"kettle": 3, "cat": 5, "lantern": 6}
	g["visitGifts"] = {NbCollection.SD.SHELF_ORDER[0]: 4, NbCollection.SD.SHELF_ORDER[1]: 5}
	g["gifts"] = {"rug": true, "record": true}
	g["keepsakes"] = [{"kind": "cone", "from": "Wren", "night": 3}, {"kind": "star", "from": "Opal", "night": 5}]
	g["ski"] = {"found": ["key"], "fitted": [], "chair": true, "runs": false, "read": true}
	var n := GameState.n
	n["time"] = 120.0
	n["open"] = true
	n["chores"]["fire"] = true
	n["chores"]["door"] = true
	n["challenge"] = "needs"
	n["nbNotes"] = [
		{"text": "Bram Holloway has come in from the cold.", "clock": "8:42"},
		{"text": "The fire is getting low. Add a log.", "clock": "8:31"},
		{"text": "Night 7. A real blizzard tonight.", "clock": "8:00"}]
	get_tree().create_timer(2.0).timeout.connect(_go)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _go() -> void:
	var inn: Node3D = get_parent().get_node("Inn")
	var nb: Notebook = inn.get_node("Notebook")
	for i in 3:
		var gs := NbContent.guests.add_guest(NbContent.guests.traveler(i), i)
		gs.state = "sitting"
		gs.set_process(false)
	NbContent.guests.guests[-1].needs.values()[0].done = true
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var hearth := get_tree().current_scene.find_child("Hearth", true, false) as Node3D
	nb.open_book()
	await get_tree().create_timer(0.25).timeout
	await _snap("nb_rising")
	await get_tree().create_timer(2.0).timeout
	for spot in LIGHTS:
		player.global_position = LIGHTS[spot][0] + Vector3(0, player.global_position.y, 0)
		var to: Vector3 = (hearth.global_position - player.global_position) * -LIGHTS[spot][1]
		player.rotation.y = atan2(-to.x, -to.z)
		await get_tree().create_timer(0.6).timeout
		await _snap("light_" + spot)
	player.global_position = LIGHTS.fire_behind_you[0] + Vector3(0, player.global_position.y, 0)
	for i in NbContent.spreads():
		nb.go(i)
		await get_tree().create_timer(2.6).timeout   # the turn, and the photos being taken
		var p: Dictionary = NbContent.book_pages()[i * 2]
		await _snap("spread_%02d_%s" % [i, p.kind])
	var ski := NbContent.book_pages().find_custom(func(p): return p.kind == "ski") / 2   # the lift with every part found, then a route on
	GameState.g.ski.found = ["key", "belt", "gear"]
	nb.go(ski)
	await get_tree().create_timer(2.0).timeout
	await _snap("ski_all_found")
	GameState.g.ski.found = []
	if DriveMap.of(get_tree()):
		nb.lead_to("Crystal Mine")
	await get_tree().create_timer(1.0).timeout
	await _snap("ski_route")
	nb.go(1)
	await get_tree().create_timer(0.4).timeout
	await _snap("nb_turn")
	get_tree().quit(0)
