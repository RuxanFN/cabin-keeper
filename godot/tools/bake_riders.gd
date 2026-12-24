extends Node
## The made-up people at the wheel of the road's and the town's cars (CarRider.made_up): each Tripo body in Guests.TRIPO_*
## posed in the seat and saved as one still mesh, assets/models/riders/<key>.scn (its textures stay the body's own files).
## Run (not headless: that has no skeletons to read) after a body in assets/models/tripo changes: godot_console --path . --audio-driver Dummy res://tools/bake_riders.tscn


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/riders"))
	for key: String in Guests.TRIPO_FEMALE + Guests.TRIPO_MALE:
		var g := Guest.new()
		g.data = {"look": {"tripo": key, "coat": 0x8E3B35}, "key": key, "name": key}
		add_child(g)
		g.build()
		await get_tree().process_frame   # its skin is tied to the skeleton at the end of a frame
		var r := CarRider.of(g)
		for c in r.get_children():
			c.owner = r
		var s := PackedScene.new()
		s.pack(r)
		var path := "res://assets/models/riders/%s.scn" % key
		var err := ResourceSaver.save(s, path, ResourceSaver.FLAG_COMPRESS)
		print("rider %s: %s, %d KB, %.2f m tall" % [key, error_string(err), FileAccess.get_file_as_bytes(path).size() / 1024, CarRider.top(r)])
		r.free()
		g.free()
	get_tree().quit()
