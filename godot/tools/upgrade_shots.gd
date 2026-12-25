extends Node
## Dev helper: `godot --path godot -- --inn --all-up --upgrade-shots <existing dir>` saves close-ups of the remodelled pieces
## (blender/upgrades.py) in their places, by the fire and with the fire out, and the rod in the hand. Added by mountain_inn.gd.

var dir := ""
var inn: Node3D
var cam: Camera3D

const VIEWS := [   # [file, from, to]
	["bed", Vector3(1.55, 1.9, 2.1), Vector3(3.35, 0.5, 0.5)], ["bed_foot", Vector3(2.3, 1.1, 2.4), Vector3(3.2, 0.5, 1.2)], ["bed_pillows", Vector3(2.6, 1.35, 0.3), Vector3(3.4, 0.6, -0.4)],
	["kettle", Vector3(-0.75, 0.65, -1.4), Vector3(-1.02, 0.28, -2.18)], ["stove", Vector3(1.6, 0.9, -1.35), Vector3(1.86, 0.42, -2.5)], ["clock", Vector3(-1.7, 1.9, -1.75), Vector3(-1.86, 1.98, -2.94)],
	["gramophone", Vector3(2.75, 1.45, -1.25), Vector3(3.5, 0.85, -2.3)], ["armchair", Vector3(0.2, 1.3, -1.9), Vector3(1.45, 0.55, -0.85)], ["armchair_side", Vector3(1.9, 1.2, -2.2), Vector3(1.45, 0.55, -0.85)],
	["rocker", Vector3(-0.75, 1.3, -1.75), Vector3(-1.8, 0.55, -0.7)], ["rocker_back", Vector3(-3.05, 1.3, 0.35), Vector3(-1.8, 0.65, -0.7)],
	["tree", Vector3(1.0, 1.6, 0.6), Vector3(3.3, 1.05, 2.35)], ["tree_close", Vector3(2.35, 1.5, 1.35), Vector3(3.3, 1.15, 2.35)], ["tree_low", Vector3(2.0, 0.6, 1.6), Vector3(3.3, 0.3, 2.35)],
	["room_door", Vector3(2.0, 1.65, 2.6), Vector3(-0.7, 0.6, -0.6)], ["room_top", Vector3(-0.3, 2.35, 2.5), Vector3(-0.4, 0.0, -0.6)],
	["washstand", Vector3(2.5, 1.45, -1.1), Vector3(3.74, 0.6, -1.02)], ["washstand_side", Vector3(2.75, 1.35, -1.75), Vector3(3.8, 0.65, -0.95)],
	["checkin", Vector3(-1.75, 1.35, 2.5), Vector3(-2.4, 0.92, 1.95)], ["checkin_top", Vector3(-2.35, 1.75, 2.3), Vector3(-2.4, 0.82, 1.8)]]


func _ready() -> void:
	await get_tree().create_timer(4.0).timeout
	inn = get_parent().get_node("Inn")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for h in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if h.layer > 0:
			h.visible = false
	GameState.n["fire"] = 95.0
	player.global_position = inn.to_global(Vector3(0.6, 0.1, 2.0))
	player.rotation.y = 0.0
	GameState.g["hasRod"] = true
	GameState.n["sel"] = "rod"
	GameState.n["handsFree"] = false
	await get_tree().create_timer(1.2).timeout
	await _snap("rod_held")
	GameState.n["handsFree"] = true
	player.hands.set_shown(false)
	cam = Camera3D.new()
	cam.fov = 50
	cam.near = 0.03
	add_child(cam)
	cam.make_current()
	for v in VIEWS:
		await _view(v[0], v[1], v[2])
	GameState.g.up["kettle2"] = 1   # copper
	inn.dress.refresh()
	await _view("kettle_copper", VIEWS[3][1], VIEWS[3][2])
	GameState.n["fire"] = 0.0
	await get_tree().create_timer(3.0).timeout
	for v in VIEWS:
		if v[0] in ["tree", "stove"]:
			await _view(v[0] + "_fire_out", v[1], v[2])
	get_tree().quit()


func _view(file: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(inn.to_global(from), inn.to_global(to))
	await get_tree().create_timer(0.5).timeout
	await _snap(file)


func _snap(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file + ".png"))
