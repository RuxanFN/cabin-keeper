extends Node
## Dev helper: `godot --path godot -- --inn --nb-shots <dir>` raises the notebook and saves a screenshot of every tab, a page
## mid-turn and the closed book coming up, then quits. mountain_inn.gd adds it. Needs `dir` set before it enters the tree.
## Add `--nb-busy` for a crowded night (guests with wishes, a challenge, a full pail, quests, the logbook filled in).

var dir := ""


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
	var nb: Notebook = get_parent().get_node("Inn/Notebook")
	nb.open_book()
	await get_tree().create_timer(0.25).timeout
	await _snap("nb_rising")
	await get_tree().create_timer(0.8).timeout
	for t in NbContent.TABS.size():
		nb.go_tab(t)
		await get_tree().create_timer(1.4).timeout
		await _snap("nb_tab%d_%s" % [t, NbContent.TABS[t].to_lower()])
	for i in 3:   # the rest of the Collection
		nb.go(nb.spread + 1)
		await get_tree().create_timer(1.4).timeout
		await _snap("nb_collection_%d" % (i + 2))
	nb.go_tab(0)
	await get_tree().create_timer(1.4).timeout
	nb.go(1)
	await get_tree().create_timer(0.3).timeout
	await _snap("nb_turn_1")
	await get_tree().create_timer(0.2).timeout
	await _snap("nb_turn_2")
	await get_tree().create_timer(1.0).timeout
	nb.go_tab(1)
	await get_tree().create_timer(1.4).timeout
	await _snap("nb_recipes")
	get_tree().quit(0)
