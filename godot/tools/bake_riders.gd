extends Node
## The made-up people at the wheel of the road's and the town's cars (CarRider.made_up): each Tripo body in Guests.TRIPO_*
## posed in the seat and saved as one still mesh, assets/models/riders/<key>.scn (its textures stay the body's own files).
## The taxi's driver (CarRider.CABBIE) too, the valley train's (ValleyTrain.DRIVER) and its passengers, hands in their laps (Arrival.RIDERS). Run (not headless: that has no skeletons to read) after a body in assets/models/tripo changes: godot_console --path . --audio-driver Dummy res://tools/bake_riders.tscn [-- keys]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/riders"))
	var only := OS.get_cmdline_user_args()
	for file: String in Guests.TRIPO_FEMALE + Guests.TRIPO_MALE + ["cabbie", "driver"] + Arrival.RIDERS.map(func(q): return "lap_" + q[0]):
		if not only.is_empty() and file not in only:
			continue
		var key := "mailman" if file == "driver" else file.trim_prefix("lap_")
		var g := Guest.new()
		g.data = {"look": {"tripo": key, "coat": 0x8E3B35}, "key": key, "name": key}
		add_child(g)
		g.build()
		await get_tree().process_frame   # its skin is tied to the skeleton at the end of a frame
		var r := CarRider.of(g, not file.begins_with("lap_"))
		if key == "cabbie":   # both hands on the wheel, measured at the size he is drawn in the car
			var s0 := minf(1.0, CarRider.ROOM.taxi / CarRider.top(r))
			r.free()
			r = CarRider.of(g, true, CarRider.CABBIE_GRIP / s0)
		for c in r.get_children():
			c.owner = r
		var s := PackedScene.new()
		s.pack(r)
		var path := "res://assets/models/riders/%s.scn" % file
		var err := ResourceSaver.save(s, path, ResourceSaver.FLAG_COMPRESS)
		print("rider %s: %s, %d KB, %.2f m tall" % [file, error_string(err), FileAccess.get_file_as_bytes(path).size() / 1024, CarRider.top(r)])
		r.free()
		g.free()
	get_tree().quit()
