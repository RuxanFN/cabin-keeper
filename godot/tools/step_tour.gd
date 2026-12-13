extends Node
## Dev helper: `godot --path godot --write-movie <file.avi> --fixed-fps 30 --resolution 960x540 -- --inn --step-tour`
## walks the keeper (the real "forward" action, the player's own steps) across each footstep surface, with its name on
## screen, so the sounds can be heard one after another; then quits. Not --qa-*, which mutes the game. Prints
## `STEP TOUR START <frame>` (where the movie's tour begins) and, for each leg, which step sounds played.

const INN := [   # [name, position, yaw] in the inn's own space; yaw 0 walks toward -z
	["Wood floor", Vector3(2.4, 0.05, 2.2), 0.0],
	["Rug (a guest's gift)", Vector3(-0.45, 0.05, -1.15), -PI / 2],
	["Porch boards", Vector3(-3.6, 0.15, 4.3), -PI / 2],
	["Snow", Vector3(7.0, 0.1, 10.0), -PI / 2],
]
const TOWN := [   # [name, position, yaw] in the town's own space (town_map.py)
	["Road", Vector3(-2.0, 0.1, 0.0), -PI / 2],
	["Sidewalk", Vector3(1.0, 0.25, 9.8), -PI / 2],
	["Tile (diner)", "diner_door_in", 0.0],
	["Tile (bakery)", "bakery_door_in", PI],
	["Wood (hardware store)", "hardware_door_in", PI],
	["Rug (post office)", "post_door_in", PI],
]
const WALK := 2.6   ## seconds a leg

var label: Label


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
	while w.town == null:
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	var player: CharacterBody3D = get_tree().get_first_node_in_group("player")
	GameState.ui_open = false
	GameState.g["gifts"] = {"rug": true}   # the rug only lies by the hearth once a guest has given it
	root.get_node("Inn").dress.refresh()
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the HUD and the hands' overlay, as qa_town.gd
		c.visible = false
	var ui := CanvasLayer.new()
	ui.layer = 100
	add_child(ui)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 40)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("outline_size", 8)
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.offset_top = 60
	label.offset_bottom = 130
	ui.add_child(label)
	var inn: Node3D = root.get_node("Inn")
	var t: Transform3D = w.road.town_at
	var legs := []
	for l in INN:
		legs.append([l[0], inn.to_global(l[1]), inn.global_rotation.y + l[2]])
	for l in TOWN:
		if l[1] is String:   # a shop: from just inside the door toward the clerk
			var a: Vector3 = t * TownPlaces.PLACES[l[1]].pos
			var d: Vector3 = t * TownPlaces.PLACES[String(l[1]).replace("_door_in", "_clerk")].pos - a
			legs.append([l[0], a, atan2(-d.x, -d.z)])
		else:
			legs.append([l[0], t * l[1], t.basis.get_euler().y + l[2]])
	print("STEP TOUR START %d" % Engine.get_frames_drawn())
	for l in legs:
		label.text = l[0]
		player.global_position = l[1] + Vector3.UP * 0.05
		player.velocity = Vector3.ZERO
		player.rotation = Vector3(0, l[2], 0)
		await get_tree().create_timer(0.6).timeout
		Sfx.played.clear()
		if String(l[0]).begins_with("Rug ("):   # a rug is a metre across: pace back and forth on it
			for i in 6:
				var a := "forward" if i % 2 == 0 else "back"
				Input.action_press(a)
				await get_tree().create_timer(WALK / 6.0).timeout
				Input.action_release(a)
		else:
			Input.action_press("forward")
			await get_tree().create_timer(WALK).timeout
			Input.action_release("forward")
		var heard := []
		for k in Sfx.played:
			if String(k).begins_with("step_"):
				heard.append("%s x%d" % [k, Sfx.played[k]])
		print("STEP TOUR %s: %s" % [l[0], ", ".join(heard)])
		await get_tree().create_timer(0.5).timeout
	print("STEP TOUR END %d" % Engine.get_frames_drawn())
	get_tree().quit(0)

