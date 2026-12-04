extends Node
## Autoload: what the spike saves (coins and what was bought), the key bindings, and whether a menu has the mouse.

var save_path := "user://save.json"   ## the --check run points this at a scratch file

var coins := 40
var bought: Array = []
var trip_from := ""   ## "road" or "town" while arriving by car in the other scene; the new scene clears it
var ui_open := false   ## true while a panel is up: the player stops walking and looking


func _ready() -> void:
	_bind_keys()
	load_game()


func _bind_keys() -> void:
	var keys := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "interact": KEY_E, "trip": KEY_F}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[action]
		InputMap.action_add_event(action, ev)


func save_game() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"coins": coins, "bought": bought}))


func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is Dictionary:
		coins = int(data.get("coins", coins))
		bought = data.get("bought", [])
	else:
		push_warning("Save file unreadable, starting fresh")


## Drive on to another scene: fade out, change, fade in. `from` says where we came from so the new scene can park the car.
func travel(scene: String, from: String) -> void:
	trip_from = from
	var layer := CanvasLayer.new()
	layer.layer = 100
	var fade := ColorRect.new()
	fade.color = Color(0.05, 0.06, 0.1, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	add_child(layer)
	var t := create_tween()
	t.tween_property(fade, "color:a", 1.0, 0.6)
	await t.finished
	get_tree().change_scene_to_file(scene)
	t = create_tween()
	t.tween_property(fade, "color:a", 0.0, 0.8)
	await t.finished
	layer.queue_free()
