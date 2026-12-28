extends Control
## Dev helper: the first night's list alone, its whole animation saved ten pictures a second (check_helper.gd plays it).
## `godot --path godot res://tools/helper_strip.tscn -- --qa-strip <out dir>`

func _ready() -> void:
	var back := ColorRect.new()
	back.color = Color("4a5a78")
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var a := OS.get_cmdline_user_args()
	var c: Node = load("res://scripts/check_helper.gd").new()
	c.dir = a[a.find("--qa-strip") + 1]
	print("STRIP: ", await c.run(self))
	get_tree().quit()
